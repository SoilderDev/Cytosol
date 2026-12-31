# The graphical desktop: Xorg, IceWM and everything they need
#
# In contrast to the other ports, these programs share their libraries: Xorg loads its drivers
# while it runs, which static programs cannot do. All of them are installed into build/sysroot
# as well, where the next one finds them, and end up in six packages:
#
#   xlibs    libraries, with their headers
#   mesa     OpenGL and Vulkan (mesa.mk)
#   xorg     the server with its drivers, keymaps, and startx
#   xterm, icewm, dejavu (the font)
#
# This needs meson, ninja and cmake.

X11_URL = https://www.x.org/releases/individual

# A compiler of its own, with C++ --------------------------------------------------------------

# IceWM is written in C++, and the library for that has to be built for musl. It is the version
# that the kernel uses, too.
gcc_VERSION = 15.3.0
gcc_URL = https://ftp.gnu.org/gnu/gcc/gcc-$(gcc_VERSION)/gcc-$(gcc_VERSION).tar.xz
gcc_SHA256 = fa59c1beef8995f27c4d71c1df227587189315d3e6faff1bb4306e61b0c530eb
$(eval $(call port,gcc,gcc))

SYSROOT = $(BUILD)/sysroot
CROSS = $(BUILD)/cross
MUSL_TARGET = x86_64-linux-musl
TOOLS_FOR_TARGET = AR_FOR_TARGET=ar AS_FOR_TARGET=as LD_FOR_TARGET=ld NM_FOR_TARGET=nm OBJDUMP_FOR_TARGET=objdump \
	RANLIB_FOR_TARGET=ranlib READELF_FOR_TARGET=readelf STRIP_FOR_TARGET=strip

$(BUILD)/ports/.gcc: $(CC_DONE)
	$(begin)
	@rm -rf $(SYSROOT) $(CROSS) $(SRC)/build
	@mkdir -p $(SYSROOT) $(CROSS)/bin $(SRC)/build
	@cp -dR $(BUILD)/ports/musl/usr $(SYSROOT)/
	@cp -RL $(BUILD)/linux-headers/. $(SYSROOT)/usr/include/
	@# The programs of this machine for everything but compiling
	@for tool in ar as ld nm objcopy objdump ranlib readelf strip; do \
		ln -s $$(command -v $$tool) $(CROSS)/bin/$(MUSL_TARGET)-$$tool; done
	@cd $(SRC)/build && PATH=$(CROSS)/bin:$$PATH $(TOOLS_FOR_TARGET) ../configure --prefix=$(CROSS) --target=$(MUSL_TARGET) \
		--with-sysroot=$(SYSROOT) --enable-languages=c,c++ --disable-bootstrap --disable-multilib --disable-nls \
		--disable-shared --disable-libgomp --disable-libitm --disable-libquadmath --disable-libsanitizer \
		--disable-libssp --disable-libvtv --disable-lto --disable-gcov --with-as=$$(command -v as) \
		--with-ld=$$(command -v ld) $(LOG)
	@PATH=$(CROSS)/bin:$$PATH $(MAKE) -C $(SRC)/build $(LOG)
	@PATH=$(CROSS)/bin:$$PATH $(MAKE) -C $(SRC)/build install-strip $(LOG)
	@rm -rf $(SRC)/build
	$(end)

# How to build ----------------------------------------------------------------------------------

# pkg-config must only find what is in the sysroot
X11_ENV = PATH=$(CROSS)/bin:$$PATH PKG_CONFIG_LIBDIR=$(SYSROOT)/usr/lib/pkgconfig:$(SYSROOT)/usr/share/pkgconfig \
	PKG_CONFIG_SYSROOT_DIR=$(SYSROOT) PKG_CONFIG_PATH=
X11_CONFIGURE = ./configure --build=x86_64-pc-linux-gnu --host=$(MUSL_TARGET) --prefix=/usr --sysconfdir=/etc --localstatedir=/var \
	CFLAGS=-O2 LDFLAGS="-Wl,-rpath-link=$(SYSROOT)/usr/lib"

$(BUILD)/meson.cross:
	@mkdir -p $(@D)
	@printf '%s\n' "[binaries]" "c = '$(CROSS)/bin/$(MUSL_TARGET)-gcc'" "cpp = '$(CROSS)/bin/$(MUSL_TARGET)-g++'" "ar = 'ar'" \
		"strip = 'strip'" "pkg-config = 'pkg-config'" "[properties]" "sys_root = '$(SYSROOT)'" \
		"pkg_config_libdir = ['$(SYSROOT)/usr/lib/pkgconfig', '$(SYSROOT)/usr/share/pkgconfig']" "[host_machine]" \
		"system = 'linux'" "cpu_family = 'x86_64'" "cpu = 'x86_64'" "endian = 'little'" >$@

$(BUILD)/toolchain.cmake:
	@mkdir -p $(@D)
	@printf '%s\n' "set(CMAKE_SYSTEM_NAME Linux)" "set(CMAKE_SYSTEM_PROCESSOR x86_64)" "set(CMAKE_SYSROOT $(SYSROOT))" \
		"set(CMAKE_C_COMPILER $(CROSS)/bin/$(MUSL_TARGET)-gcc)" "set(CMAKE_CXX_COMPILER $(CROSS)/bin/$(MUSL_TARGET)-g++)" \
		"set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)" "set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)" \
		"set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)" >$@

# Also into the sysroot. The .la files have paths that are only right in the finished system.
define x11_end
	@rm -rf $(DEST)/usr/share/man $(DEST)/usr/share/doc $(DEST)/usr/share/gtk-doc
	@find $(DEST) -name '*.la' -delete
	@rmdir $(DEST)/bin
	@cp -dR $(DEST)/. $(SYSROOT)/
	@touch $@
endef

done = $(foreach port,$(1),$(BUILD)/ports/.$(port))

# $(call x11_auto,name,ports that it needs,options), and the same for meson and cmake
define x11_auto
$(call port,$(1),$(1))
$(BUILD)/ports/.$(1): $(call done,gcc $(2))
	$$(begin)
	@cd $$(SRC) && $$(X11_ENV) $$(X11_CONFIGURE) $(3) $$(LOG)
	@$$(X11_ENV) $$(MAKE) -C $$(SRC) $$(LOG)
	@$$(X11_ENV) $$(MAKE) -C $$(SRC) install DESTDIR=$$(DEST) $$(LOG)
	$$(x11_end)
endef

define x11_meson
$(call port,$(1),$(1))
$(BUILD)/ports/.$(1): $(call done,gcc $(2)) $(BUILD)/meson.cross
	$$(begin)
	@rm -rf $$(SRC)/build
	@cd $$(SRC) && $$(X11_ENV) meson setup build --cross-file $(BUILD)/meson.cross --prefix=/usr --libdir=lib --sysconfdir=/etc \
		--buildtype=release --wrap-mode=nodownload $(3) $$(LOG)
	@$$(X11_ENV) ninja -C $$(SRC)/build $$(LOG)
	@DESTDIR=$$(DEST) meson install -C $$(SRC)/build --no-rebuild $$(LOG)
	$$(x11_end)
endef

define x11_cmake
$(call port,$(1),$(1))
$(BUILD)/ports/.$(1): $(call done,gcc $(2)) $(BUILD)/toolchain.cmake
	$$(begin)
	@rm -rf $$(SRC)/build
	@$$(X11_ENV) cmake -S $$(SRC) -B $$(SRC)/build -DCMAKE_TOOLCHAIN_FILE=$(BUILD)/toolchain.cmake -DCMAKE_BUILD_TYPE=Release \
		-DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib $(3) $$(LOG)
	@$$(X11_ENV) $$(MAKE) -C $$(SRC)/build $$(LOG)
	@$$(MAKE) -C $$(SRC)/build install DESTDIR=$$(DEST) $$(LOG)
	$$(x11_end)
endef

# Images and fonts -----------------------------------------------------------------------

zlib_VERSION = 1.4
zlib_URL = https://github.com/madler/zlib/releases/download/v$(zlib_VERSION)/zlib-$(zlib_VERSION).tar.xz
zlib_SHA256 = 4f11c512053d7bab8d9e9b89bde3575add3e4c50a383b42ef6cb837035fc5a7c
$(eval $(call port,zlib,zlib))

# Its configure script is not like the others
$(call done,zlib): $(call done,gcc)
	$(begin)
	@cd $(SRC) && $(X11_ENV) CHOST=$(MUSL_TARGET) CFLAGS=-O2 ./configure --prefix=/usr $(LOG)
	@$(X11_ENV) $(MAKE) -C $(SRC) $(LOG)
	@$(X11_ENV) $(MAKE) -C $(SRC) install DESTDIR=$(DEST) $(LOG)
	$(x11_end)

libpng_VERSION = 1.6.59
libpng_URL = https://download.sourceforge.net/libpng/libpng-$(libpng_VERSION).tar.xz
libpng_SHA256 = d80dd2a38a37f803cb9b6ac7b14bd6e74ddc3b654780a8380bdf93523fdb4389
$(eval $(call x11_auto,libpng,zlib,))

libjpeg-turbo_VERSION = 3.2.2
libjpeg-turbo_URL = https://github.com/libjpeg-turbo/libjpeg-turbo/releases/download/$(libjpeg-turbo_VERSION)/libjpeg-turbo-$(libjpeg-turbo_VERSION).tar.gz
libjpeg-turbo_SHA256 = 6d47c2b56790451c118a7a5d6a905c7a0f0ca51ba7adeaf5321f576d95ed385a
$(eval $(call x11_cmake,libjpeg-turbo,,-DENABLE_STATIC=OFF -DWITH_TURBOJPEG=OFF -DWITH_SIMD=OFF))

expat_VERSION = 2.11.0
expat_URL = https://github.com/libexpat/libexpat/releases/download/R_$(subst .,_,$(expat_VERSION))/expat-$(expat_VERSION).tar.xz
expat_SHA256 = 61e7614b602201c28a189dafee78f5bceaee192bbde46a930752ff09cf5542fa
$(eval $(call x11_auto,expat,,--without-docbook --without-examples --without-tests --without-xmlwf))

freetype_VERSION = 2.15.0
freetype_URL = https://download.savannah.gnu.org/releases/freetype/freetype-$(freetype_VERSION).tar.xz
freetype_SHA256 = 93cd47eb719c325107f2d3cf087d06299e944c3b48a40b55537302304dea1dd5
$(eval $(call x11_auto,freetype,zlib libpng,--with-zlib=yes --with-png=yes --with-bzip2=no --with-brotli=no --with-harfbuzz=no))

gperf_VERSION = 3.3
gperf_URL = https://ftp.gnu.org/gnu/gperf/gperf-$(gperf_VERSION).tar.gz
gperf_SHA256 = fd87e0aba7e43ae054837afd6cd4db03a3f2693deb3619085e6ed9d8d9604ad8
$(eval $(call port,gperf,gperf))

# A program that the next one needs while it is built, so it is for this machine
$(call done,gperf): $(call done,gcc)
	$(begin)
	@cd $(SRC) && ./configure --prefix=/usr $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@cp $(SRC)/src/gperf $(CROSS)/bin/
	@touch $@

fontconfig_VERSION = 2.16.0
fontconfig_URL = https://www.freedesktop.org/software/fontconfig/release/fontconfig-$(fontconfig_VERSION).tar.xz
fontconfig_SHA256 = 6a33dc555cc9ba8b10caf7695878ef134eeb36d0af366041f639b1da9b6ed220
$(eval $(call x11_auto,fontconfig,freetype expat gperf,--disable-docs --disable-nls --disable-cache-build --with-default-fonts=/usr/share/fonts))

fribidi_VERSION = 1.0.18
fribidi_URL = https://github.com/fribidi/fribidi/releases/download/v$(fribidi_VERSION)/fribidi-$(fribidi_VERSION).tar.xz
fribidi_SHA256 = 1de5e8073d035388b71d0b2d452b1da1f8caeea8a7702997b401fe1b6250727f
$(eval $(call x11_meson,fribidi,,-Ddocs=false -Dbin=false -Dtests=false))

pixman_VERSION = 0.46.4
pixman_URL = $(X11_URL)/lib/pixman-$(pixman_VERSION).tar.xz
pixman_SHA256 = a098c33924754ad43f981b740f6d576c70f9ed1006e12221b1845431ebce1239
$(eval $(call x11_meson,pixman,,-Dtests=disabled -Ddemos=disabled -Dlibpng=disabled -Dgtk=disabled -Dopenmp=disabled))

# Libraries for programs -----------------------------------------------------------------

xorgproto_VERSION = 2026.1
xorgproto_URL = $(X11_URL)/proto/xorgproto-$(xorgproto_VERSION).tar.xz
xorgproto_SHA256 = f9bfe4a9ed8c8ab9d2a3b0d49797f046052dadd06b7a8b45dbffaffb137e8290
$(eval $(call x11_auto,xorgproto,,))

xcb-proto_VERSION = 1.17.0
xcb-proto_URL = https://xcb.freedesktop.org/dist/xcb-proto-$(xcb-proto_VERSION).tar.xz
xcb-proto_SHA256 = 2c1bacd2110f4799f74de6ebb714b94cf6f80fb112316b1219480fd22562148c
$(eval $(call x11_auto,xcb-proto,,))

xtrans_VERSION = 1.6.0
xtrans_URL = $(X11_URL)/lib/xtrans-$(xtrans_VERSION).tar.xz
xtrans_SHA256 = faafea166bf2451a173d9d593352940ec6404145c5d1da5c213423ce4d359e92
$(eval $(call x11_auto,xtrans,,))

libXau_VERSION = 1.0.12
libXau_URL = $(X11_URL)/lib/libXau-$(libXau_VERSION).tar.xz
libXau_SHA256 = 74d0e4dfa3d39ad8939e99bda37f5967aba528211076828464d2777d477fc0fb
$(eval $(call x11_auto,libXau,xorgproto,))

libXdmcp_VERSION = 1.1.5
libXdmcp_URL = $(X11_URL)/lib/libXdmcp-$(libXdmcp_VERSION).tar.xz
libXdmcp_SHA256 = d8a5222828c3adab70adf69a5583f1d32eb5ece04304f7f8392b6a353aa2228c
$(eval $(call x11_auto,libXdmcp,xorgproto,--without-libbsd))

libxcb_VERSION = 1.17.0
libxcb_URL = https://xcb.freedesktop.org/dist/libxcb-$(libxcb_VERSION).tar.xz
libxcb_SHA256 = 599ebf9996710fea71622e6e184f3a8ad5b43d0e5fa8c4e407123c88a59a6d55
$(eval $(call x11_auto,libxcb,xcb-proto libXau libXdmcp,--disable-devel-docs --without-doxygen))

libX11_VERSION = 1.8.14
libX11_URL = $(X11_URL)/lib/libX11-$(libX11_VERSION).tar.xz
libX11_SHA256 = bbc78c46217174655c2b32b138ad119f3ac15f50808b4d0b3a2677a4b1afc950
$(eval $(call x11_auto,libX11,xtrans libxcb,--disable-specs --enable-malloc0returnsnull))

libXext_VERSION = 1.3.7
libXext_URL = $(X11_URL)/lib/libXext-$(libXext_VERSION).tar.xz
libXext_SHA256 = 6c643c7035cdacf67afd68f25d01b90ef889d546c9fcd7c0adf7c2cf91e3a32d
$(eval $(call x11_auto,libXext,libX11,--disable-specs --enable-malloc0returnsnull))

libXrender_VERSION = 0.9.13
libXrender_URL = $(X11_URL)/lib/libXrender-$(libXrender_VERSION).tar.xz
libXrender_SHA256 = 3fe88c609df6782e1e7af2e4de36b2563d70cd70ff7dcb1cda561ad64912bb64
$(eval $(call x11_auto,libXrender,libX11,--enable-malloc0returnsnull))

libXfixes_VERSION = 6.0.2
libXfixes_URL = $(X11_URL)/lib/libXfixes-$(libXfixes_VERSION).tar.xz
libXfixes_SHA256 = 39f115d72d9c5f8111e4684164d3d68cc1fd21f9b27ff2401b08fddfc0f409ba
$(eval $(call x11_auto,libXfixes,libX11,))

libXrandr_VERSION = 1.5.5
libXrandr_URL = $(X11_URL)/lib/libXrandr-$(libXrandr_VERSION).tar.xz
libXrandr_SHA256 = 72b922c2e765434e9e9f0960148070bd4504b288263e2868a4ccce1b7cf2767a
$(eval $(call x11_auto,libXrandr,libXext libXrender,--enable-malloc0returnsnull))

libXinerama_VERSION = 1.1.6
libXinerama_URL = $(X11_URL)/lib/libXinerama-$(libXinerama_VERSION).tar.xz
libXinerama_SHA256 = d00fc1599c303dc5cbc122b8068bdc7405d6fcb19060f4597fc51bd3a8be51d7
$(eval $(call x11_auto,libXinerama,libXext,--enable-malloc0returnsnull))

libXcomposite_VERSION = 0.4.7
libXcomposite_URL = $(X11_URL)/lib/libXcomposite-$(libXcomposite_VERSION).tar.xz
libXcomposite_SHA256 = 8bdf310967f484503fa51714cf97bff0723d9b673e0eecbf92b3f97c060c8ccb
$(eval $(call x11_auto,libXcomposite,libXfixes,))

libXdamage_VERSION = 1.1.7
libXdamage_URL = $(X11_URL)/lib/libXdamage-$(libXdamage_VERSION).tar.xz
libXdamage_SHA256 = 127067f521d3ee467b97bcb145aeba1078e2454d448e8748eb984d5b397bde24
$(eval $(call x11_auto,libXdamage,libXfixes,))

libXres_VERSION = 1.2.3
libXres_URL = $(X11_URL)/lib/libXres-$(libXres_VERSION).tar.xz
libXres_SHA256 = d2de8f5401d6c86a8992791654547eb8def585dfdc0c08cc16e24ef6aeeb69dc
$(eval $(call x11_auto,libXres,libXext,--enable-malloc0returnsnull))

libXcursor_VERSION = 1.2.3
libXcursor_URL = $(X11_URL)/lib/libXcursor-$(libXcursor_VERSION).tar.xz
libXcursor_SHA256 = fde9402dd4cfe79da71e2d96bb980afc5e6ff4f8a7d74c159e1966afb2b2c2c0
$(eval $(call x11_auto,libXcursor,libXfixes libXrender,))

libXft_VERSION = 2.3.9
libXft_URL = $(X11_URL)/lib/libXft-$(libXft_VERSION).tar.xz
libXft_SHA256 = 60a25b78945ed6932635b3bb1899a517d31df7456e69867ffba27f89ff3976f5
$(eval $(call x11_auto,libXft,libXrender fontconfig,))

libXpm_VERSION = 3.5.20
libXpm_URL = $(X11_URL)/lib/libXpm-$(libXpm_VERSION).tar.xz
libXpm_SHA256 = c064ead03e4dde78afdeb121fe0b644d25c550444cf903fbdc537f1a78f3ef74
$(eval $(call x11_auto,libXpm,libXext,--disable-open-zfile))

libICE_VERSION = 1.1.2
libICE_URL = $(X11_URL)/lib/libICE-$(libICE_VERSION).tar.xz
libICE_SHA256 = 974e4ed414225eb3c716985df9709f4da8d22a67a2890066bc6dfc89ad298625
$(eval $(call x11_auto,libICE,xtrans xorgproto,--disable-docs --disable-specs))

libSM_VERSION = 1.2.6
libSM_URL = $(X11_URL)/lib/libSM-$(libSM_VERSION).tar.xz
libSM_SHA256 = be7c0abdb15cbfd29ac62573c1c82e877f9d4047ad15321e7ea97d1e43d835be
$(eval $(call x11_auto,libSM,libICE,--disable-docs --without-libuuid))

libXt_VERSION = 1.3.1
libXt_URL = $(X11_URL)/lib/libXt-$(libXt_VERSION).tar.xz
libXt_SHA256 = e0a774b33324f4d4c05b199ea45050f87206586d81655f8bef4dba434d931288
$(eval $(call x11_auto,libXt,libSM libX11,--disable-docs --disable-specs --enable-malloc0returnsnull))

libXmu_VERSION = 1.3.1
libXmu_URL = $(X11_URL)/lib/libXmu-$(libXmu_VERSION).tar.xz
libXmu_SHA256 = 81a99e94c4501e81c427cbaa4a11748b584933e94b7a156830c3621256857bc4
$(eval $(call x11_auto,libXmu,libXt libXext,--disable-docs))

libXaw_VERSION = 1.0.16
libXaw_URL = $(X11_URL)/lib/libXaw-$(libXaw_VERSION).tar.xz
libXaw_SHA256 = 731d572b54c708f81e197a6afa8016918e2e06dfd3025e066ca642a5b8c39c8f
$(eval $(call x11_auto,libXaw,libXmu libXpm,--disable-docs --disable-specs --disable-xaw6))

libxkbfile_VERSION = 1.2.0
libxkbfile_URL = $(X11_URL)/lib/libxkbfile-$(libxkbfile_VERSION).tar.xz
libxkbfile_SHA256 = 7f71884e5faf56fb0e823f3848599cf9b5a9afce51c90982baeb64f635233ebf
$(eval $(call x11_meson,libxkbfile,libX11,))

# The server -----------------------------------------------------------------------------

libmd_VERSION = 1.3.0
libmd_URL = https://archive.hadrons.org/software/libmd/libmd-$(libmd_VERSION).tar.xz
libmd_SHA256 = fc0f1eb6b6766470326f2c014693809190e67dba84274a6fbae9d4912d066706
$(eval $(call x11_auto,libmd,,))

font-util_VERSION = 1.4.2
font-util_URL = $(X11_URL)/font/font-util-$(font-util_VERSION).tar.xz
font-util_SHA256 = 02e4f8afdcf03cc8372ca9c37aa104b1e36b47722dbc79531be08f0a4c622999
$(eval $(call x11_auto,font-util,,))

libfontenc_VERSION = 1.1.10
libfontenc_URL = $(X11_URL)/lib/libfontenc-$(libfontenc_VERSION).tar.xz
libfontenc_SHA256 = daa186a49e3cc2b6fc585ca09971351e6f010f618abc6a164eda82e42e4aa4d6
$(eval $(call x11_auto,libfontenc,zlib xorgproto font-util,))

libXfont2_VERSION = 2.0.10
libXfont2_URL = $(X11_URL)/lib/libXfont2-$(libXfont2_VERSION).tar.xz
libXfont2_SHA256 = cef1f4ad9cd69f439bb1ac484bdc8f9d7f8e70215b92d8ca86b96e31513e5f9c
$(eval $(call x11_auto,libXfont2,libfontenc freetype xtrans,--disable-devel-docs))

libxcvt_VERSION = 0.1.3
libxcvt_URL = $(X11_URL)/lib/libxcvt-$(libxcvt_VERSION).tar.xz
libxcvt_SHA256 = a929998a8767de7dfa36d6da4751cdbeef34ed630714f2f4a767b351f2442e01
$(eval $(call x11_meson,libxcvt,,))

libpciaccess_VERSION = 0.19.1
libpciaccess_URL = $(X11_URL)/lib/libpciaccess-$(libpciaccess_VERSION).tar.xz
libpciaccess_SHA256 = 4fe577ca49bc019a6a7d2250ce17c1b9be50d8e3035959dd51f8c2cf900ebe49
$(eval $(call x11_meson,libpciaccess,,-Dzlib=disabled))

mtdev_VERSION = 1.1.7
mtdev_URL = https://bitmath.org/code/mtdev/mtdev-$(mtdev_VERSION).tar.bz2
mtdev_SHA256 = a107adad2101fecac54ac7f9f0e0a0dd155d954193da55c2340c97f2ff1d814e
$(eval $(call x11_auto,mtdev,,))

libevdev_VERSION = 1.14.0
libevdev_URL = https://www.freedesktop.org/software/libevdev/libevdev-$(libevdev_VERSION).tar.xz
libevdev_SHA256 = 5a0966c7110648665983848bad696c7acba614a2160d2865d535397101007332
$(eval $(call x11_auto,libevdev,,--disable-static))

libudev-zero_VERSION = 1.0.5
libudev-zero_URL = https://github.com/illiliti/libudev-zero/archive/refs/tags/$(libudev-zero_VERSION).tar.gz
libudev-zero_SHA256 = bf4372f79ddbe6b0e266a3d2994ffac7018a7edf4f87632aecb5176565d96138
$(eval $(call port,libudev-zero,libudev-zero))

# Finds devices for Xorg. Usually this library belongs to udevd; this one asks the kernel, and
# listens to its messages (group 1) instead of those from udevd.
$(call done,libudev-zero): $(call done,gcc) build_scripts/udev-sound.c build_scripts/udev-scan.c
	$(begin)
	@grep -q SOUND_INITIALIZED $(SRC)/udev_device.c || sed -i -e '/^static void set_properties_from_evdev/{' \
		-e 'r build_scripts/udev-sound.c' -e 'N' -e '}' \
		-e 's/^    set_properties_from_evdev(udev_device);/&\n    set_properties_of_sound(udev_device);/' $(SRC)/udev_device.c
	@grep -q scan_directories $(SRC)/udev_enumerate.c || sed -i -e '/^int udev_enumerate_scan_devices/{' \
		-e 'r build_scripts/udev-scan.c' -e 'N' -e '}' -e '1i #include <unistd.h>' $(SRC)/udev_enumerate.c
	@grep -q '"/sys/class", ""' $(SRC)/udev_enumerate.c || sed -i '/^    for (i = 0; path\[i\]; i++) {/i\
		scan_directories(udev_enumerate, "/sys/class", "");\n    scan_directories(udev_enumerate, "/sys/bus", "/devices");\n' \
		$(SRC)/udev_enumerate.c
	@$(X11_ENV) $(MAKE) -C $(SRC) install CC=$(MUSL_TARGET)-gcc AR=ar CFLAGS="-O2 -DUDEV_MONITOR_NLGRP=1" \
		PREFIX=/usr DESTDIR=$(DEST) $(LOG)
	$(x11_end)


xorg-server_VERSION = 21.1.26
xorg-server_URL = $(X11_URL)/xserver/xorg-server-$(xorg-server_VERSION).tar.xz
xorg-server_SHA256 = c8609f9cdafde14de7ec7cb406dac9507add1d536df8d3c3e3d3d9c1cd864066
$(eval $(call port,xorg-server,xorg-server))

# The driver "modesetting" is a part of it, and draws with OpenGL. The rule of the package lets it
# run as root for everybody, because only root may use the screen directly.
$(call done,xorg-server): $(call done,xorgproto xtrans pixman libXfont2 libXau libXdmcp libxkbfile libxcvt libmd libudev-zero \
		font-util libpciaccess libXext libdrm libxshmfence mesa3d libepoxy)
	$(begin)
	@# softpipe draws slower than the server does without OpenGL
	@sed -i -e '/strstr((const char \*)renderer/s/llvmpipe/softpipe/' \
		-e 's/Refusing to try glamor on llvmpipe/There is no card that can draw/' $(SRC)/glamor/glamor_egl.c
	@grep -q '"softpipe"' $(SRC)/glamor/glamor_egl.c
	@cd $(SRC) && $(X11_ENV) $(X11_CONFIGURE) --enable-xorg --enable-config-udev --with-sha1=libmd \
		--enable-config-udev-kms --disable-config-hal --disable-docs --disable-devel-docs --disable-unit-tests \
		--enable-glx --disable-dri --enable-dri2 --enable-dri3 --enable-glamor --enable-libdrm --enable-xshmfence \
		--disable-vgahw --disable-int10-module --enable-mitshm --disable-xvfb --disable-xnest --disable-xephyr \
		--disable-xwin --disable-xquartz --disable-systemd-logind --disable-suid-wrapper --disable-linux-acpi \
		--disable-linux-apm --disable-libunwind --disable-xselinux --disable-secure-rpc \
		--with-xkb-path=/usr/share/X11/xkb --with-xkb-output=/var/lib/xkb --with-xkb-bin-directory=/bin \
		--with-fontrootdir=/usr/share/fonts --with-default-font-path=built-ins --with-log-dir=/var/log $(LOG)
	@# Mesa's file for pkg-config has the folder of this build in front
	@sed -i 's|define DRI_DRIVER_PATH .*|define DRI_DRIVER_PATH "/usr/lib/dri"|' $(SRC)/include/dix-config.h
	@$(X11_ENV) $(MAKE) -C $(SRC) $(LOG)
	@$(X11_ENV) $(MAKE) -C $(SRC) install DESTDIR=$(DEST) $(LOG)
	$(x11_end)

xf86-video-fbdev_VERSION = 0.5.1
xf86-video-fbdev_URL = $(X11_URL)/driver/xf86-video-fbdev-$(xf86-video-fbdev_VERSION).tar.xz
xf86-video-fbdev_SHA256 = 9c2bc0fb9af092804138e8d5cb5627cabf2919ef60f0d1544a95c4ac2047f387
$(eval $(call x11_auto,xf86-video-fbdev,xorg-server,--enable-pciaccess))

xf86-input-evdev_VERSION = 2.11.0
xf86-input-evdev_URL = $(X11_URL)/driver/xf86-input-evdev-$(xf86-input-evdev_VERSION).tar.xz
xf86-input-evdev_SHA256 = 730022de934cc366bb12439daf202a7bfff52a028cf4573e457642e25a071315
$(eval $(call x11_auto,xf86-input-evdev,xorg-server,))

xkbcomp_VERSION = 1.5.0
xkbcomp_URL = $(X11_URL)/app/xkbcomp-$(xkbcomp_VERSION).tar.xz
xkbcomp_SHA256 = 2ac31f26600776db6d9cd79b3fcd272263faebac7eb85fb2f33c7141b8486060
$(eval $(call x11_auto,xkbcomp,libxkbfile,))

xkeyboard-config_VERSION = 2.48
xkeyboard-config_URL = $(X11_URL)/data/xkeyboard-config/xkeyboard-config-$(xkeyboard-config_VERSION).tar.xz
xkeyboard-config_SHA256 = b77041324f0109f77161ee43743fe04baa485866af8460d31e476ad3f7648fd5
$(eval $(call x11_meson,xkeyboard-config,,))

setxkbmap_VERSION = 1.3.5
setxkbmap_URL = $(X11_URL)/app/setxkbmap-$(setxkbmap_VERSION).tar.xz
setxkbmap_SHA256 = 360193cecc93f906d8383a8fb5c1f3a7eed35e6ced0e118a64ee56ae13c88cac
$(eval $(call x11_auto,setxkbmap,libxkbfile libXrandr,))

xauth_VERSION = 1.1.5
xauth_URL = $(X11_URL)/app/xauth-$(xauth_VERSION).tar.xz
xauth_SHA256 = a4000e2f441facebf569026bedecc23ba262cc6927be52070abe0002625cfbe0
$(eval $(call x11_auto,xauth,libXmu,))

xinit_VERSION = 1.4.4
xinit_URL = $(X11_URL)/app/xinit-$(xinit_VERSION).tar.xz
xinit_SHA256 = 40a47c7a164c7f981ce3787b4b37f7e411fb43231dcde543d70094075dacfef9
$(eval $(call x11_auto,xinit,libX11,MCOOKIE=/bin/mcookie --with-xinitdir=/etc/X11/xinit --with-xinit=/bin/xinit --with-xauth=/bin/xauth --with-xserver=/bin/X --with-xterm=xterm))

xset_VERSION = 1.2.6
xset_URL = $(X11_URL)/app/xset-$(xset_VERSION).tar.xz
xset_SHA256 = 623837349ea887bc003f01ee2e4b6b8ddd9c2774f632c6d70eead1b56306b695
$(eval $(call x11_auto,xset,libXmu,--without-fontcache --without-xf86misc))

xrandr_VERSION = 1.5.4
xrandr_URL = $(X11_URL)/app/xrandr-$(xrandr_VERSION).tar.xz
xrandr_SHA256 = 2cafccb2aaf2491a4068676117a0d4f90ab307724b96fffc54cd1da953779400
$(eval $(call x11_auto,xrandr,libXrandr,))

xterm_VERSION = 415
xterm_URL = https://invisible-island.net/archives/xterm/xterm-$(xterm_VERSION).tgz
xterm_SHA256 = e49e735169ce84f1f9e389f5e84862740f0cc98711bb81f6b9260e41990bd989
$(eval $(call port,xterm,xterm))

XTERM_CURSES = -I$(NCURSES)/include -I$(NCURSES)/include/ncursesw

$(call done,xterm): $(call done,gcc libXaw libXft ncurses)
	$(begin)
	@cd $(SRC) && $(X11_ENV) CPPFLAGS="$(XTERM_CURSES)" $(X11_CONFIGURE) LDFLAGS="-L$(NCURSES)/lib -Wl,-rpath-link=$(SYSROOT)/usr/lib" \
		--bindir=/bin --with-app-defaults=/usr/share/X11/app-defaults --with-icondir=/usr/share/pixmaps \
		--enable-freetype --enable-256-color --disable-desktop --disable-setuid --disable-setgid --with-tty-group=no \
		--with-utempter=no $(LOG)
	@$(X11_ENV) $(MAKE) -C $(SRC) xterm $(LOG)
	@$(X11_ENV) $(MAKE) -C $(SRC) install-bin install-app DESTDIR=$(DEST) $(LOG)
	@printf '%s\n' "" "! Settings of Cytosol. Your own ones go into ~/.Xdefaults, for example: XTerm*faceSize: 14" \
		"*faceName: DejaVu Sans Mono" "*faceSize: 11" "*background: #1c1c1c" "*foreground: #d8d8d8" "*saveLines: 5000" \
		"*metaSendsEscape: true" "*selectToClipboard: true" "*termName: xterm-256color" \
		>>$(DEST)/usr/share/X11/app-defaults/XTerm
	@strip $(DEST)/bin/xterm
	@touch $@

dejavu_VERSION = 2.37
dejavu_URL = https://github.com/dejavu-fonts/dejavu-fonts/releases/download/version_$(subst .,_,$(dejavu_VERSION))/dejavu-fonts-ttf-$(dejavu_VERSION).tar.bz2
dejavu_SHA256 = fa9ca4d13871dd122f61258a80d01751d603b4d3ee14095d65453b4e846e17d7
$(eval $(call port,dejavu,dejavu))

$(call done,dejavu):
	$(begin)
	@rmdir $(DEST)/bin
	@mkdir -p $(DEST)/usr/share/fonts/dejavu
	@cp $(addprefix $(SRC)/ttf/DejaVu,Sans.ttf Sans-Bold.ttf Sans-Oblique.ttf Sans-BoldOblique.ttf SansMono.ttf \
		SansMono-Bold.ttf SansMono-Oblique.ttf SansMono-BoldOblique.ttf Serif.ttf Serif-Bold.ttf) $(DEST)/usr/share/fonts/dejavu/
	@touch $@

icewm_VERSION = 4.2.0
icewm_URL = https://github.com/ice-wm/icewm/archive/refs/tags/$(icewm_VERSION).tar.gz
icewm_SHA256 = 8f807a87ea6c14633c12738e586da3eac2190700760ae9319037097cf6f98f75
$(eval $(call port,icewm,icewm))

$(call done,icewm): $(call done,gcc libXcomposite libXcursor libXdamage libXft libXinerama libXpm libXrandr libXres libSM fribidi libpng \
		libjpeg-turbo) $(BUILD)/toolchain.cmake
	$(begin)
	@rm -rf $(SRC)/build
	@# Makes pointers from pictures, and needs another library for that
	@sed -i '/icecursor/d' $(SRC)/src/CMakeLists.txt
	@$(X11_ENV) cmake -S $(SRC) -B $(SRC)/build -DCMAKE_TOOLCHAIN_FILE=$(BUILD)/toolchain.cmake -DCMAKE_BUILD_TYPE=Release \
		-DCMAKE_INSTALL_PREFIX=/usr -DCFGDIR=/etc/icewm -DLIBDIR=/usr/share/icewm \
		-DCONFIG_DEFAULT_THEME=Cytosol/default.theme \
		-DCONFIG_IMLIB2=OFF -DCONFIG_LIBPNG=ON -DCONFIG_LIBJPEG=ON -DCONFIG_XPM=ON -DENABLE_NLS=OFF $(LOG)
	@$(X11_ENV) $(MAKE) -C $(SRC)/build $(LOG)
	@$(MAKE) -C $(SRC)/build install DESTDIR=$(DEST) $(LOG)
	@# The list of all settings, which is not made when cross-compiling
	@$(SYSROOT)/usr/lib/libc.so --library-path $(SYSROOT)/usr/lib $(SRC)/build/genpref -s \
		-o $(DEST)/usr/share/icewm/preferences $(LOG)
	@cd $(DEST) && mv usr/bin/* bin/ && rm -rf home usr/bin bin/icewm-set-gnomewm usr/share/doc usr/share/locale \
		usr/share/man usr/share/xsessions
	@strip $(DEST)/bin/* 2>/dev/null || true
	@# Most themes have no picture for the desktop, so they get one that fits to their colors
	@for pair in CrystalBlue:mountains Helix:silk Infadel2:aurora icedesert:dunes metal2:silk motif:facets win95:lagoon; do \
		for theme in $(DEST)/usr/share/icewm/themes/$${pair%:*}/*.theme; do \
			sed -i '/^ *DesktopBackground/d' $$theme; \
			printf '\n%s\n%s\n' "DesktopBackgroundImage=\"/usr/share/wallpapers/$${pair#*:}.jpg\"" \
				DesktopBackgroundScaled=1 >>$$theme; done; done
	@touch $@

# Packages ----------------------------------------------------------------------------------------

XLIBS_VERSION = 1.0.0
XLIBS = zlib libpng libjpeg-turbo expat freetype fontconfig fribidi pixman xorgproto libXau libXdmcp libxcb libX11 libXext \
	libXrender libXfixes libXrandr libXinerama libXcomposite libXdamage libXcursor libXres libXft libXpm libICE libSM libXt \
	libXmu libXaw libxkbfile
XORG = libmd libfontenc libXfont2 libxcvt libpciaccess mtdev libevdev libudev-zero xorg-server xf86-video-fbdev xf86-input-evdev \
	xkbcomp xkeyboard-config setxkbmap xauth xinit xset xrandr
MESA = libdrm libxshmfence libXxf86vm vulkan-headers vulkan-loader mesa3d libepoxy mesa-demos
XORG_PROGRAMS = Xorg X xkbcomp setxkbmap xauth xinit startx xset xrandr

# Puts the ports $(1) into one folder. All programs are in /bin.
define gather
	@for port in $(1); do cp -dR $(BUILD)/ports/$$port/. $(DEST); done
	@[ ! -d $(DEST)/usr/bin ] || mv $(DEST)/usr/bin/* $(DEST)/bin/
	@rm -rf $(DEST)/usr/bin $(DEST)/usr/lib/*.a $(DEST)/usr/lib/pkgconfig $(DEST)/usr/lib/cmake
	@cd $(DEST)/usr/share && rm -rf aclocal bash-completion gettext locale man pkgconfig util-macros xcb
	@find $(DEST)/usr/lib -name '*.so*' -type f -exec strip --strip-unneeded {} +
endef

# With headers, so that TinyCC can build programs for the desktop
$(call done,xlibs): DEST = $(BUILD)/ports/xlibs
$(call done,xlibs): $(call done,$(XLIBS))
	$(begin)
	$(call gather,$(XLIBS))
	@mv $(DEST)/bin/fc-list $(DEST)/bin/fc-match $(DEST)/bin/fc-cache $(DEST)/
	@rm -rf $(DEST)/bin/* && mv $(DEST)/fc-* $(DEST)/bin/
	@strip $(DEST)/bin/*
	@touch $@

$(call done,mesa): DEST = $(BUILD)/ports/mesa
$(call done,mesa): $(call done,$(MESA))
	$(begin)
	$(call gather,$(MESA))
	@# TinyCC only knows C
	@rm -rf $(DEST)/usr/share/cmake $(DEST)/usr/include/vulkan/*.hpp $(DEST)/usr/include/vulkan/*.cppm
	@strip $(DEST)/bin/*
	@touch $@

$(call done,xorg): DEST = $(BUILD)/ports/xorg
$(call done,xorg): $(call done,$(XORG) util-linux)
	$(begin)
	$(call gather,$(XORG))
	@cd $(DEST)/bin && for name in *; do case " $(XORG_PROGRAMS) " in *" $$name "*) ;; *) rm $$name;; esac; done
	@rm -rf $(DEST)/usr/include
	@# startx makes passwords with it
	@cp $(BLKID)/mcookie $(DEST)/bin/
	@strip $(DEST)/bin/* 2>/dev/null || true
	@# strip takes this away
	@chmod 4755 $(DEST)/bin/Xorg
	@touch $@
