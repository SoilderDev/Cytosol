# The usual tools of a Linux system, each from its own project, and the libraries they need

# $(call tool,name,version,URL with VERSION in it,checksum)
define tool
$(1)_VERSION = $(2)
$(1)_URL = $(subst VERSION,$(2),$(3))
$(1)_SHA256 = $(4)
$$(eval $$(call port,$(1),$(1)))
endef

GNU_URL = https://ftp.gnu.org/gnu
KERNEL_URL = https://www.kernel.org/pub/linux/utils

$(eval $(call tool,bc,1.08.2,$(GNU_URL)/bc/bc-VERSION.tar.gz, \
	ae470fec429775653e042015edc928d07c8c3b2fc59765172a330d3d87785f86))
$(eval $(call tool,bzip2,1.0.8,https://sourceware.org/pub/bzip2/bzip2-VERSION.tar.gz, \
	ab5a03176ee106d3f0fa90e381da478ddae405918153cca248e682cd0c4a2269))
$(eval $(call tool,cpio,2.15,$(GNU_URL)/cpio/cpio-VERSION.tar.gz, \
	efa50ef983137eefc0a02fdb51509d624b5e3295c980aa127ceee4183455499e))
$(eval $(call tool,dhcpcd,10.5.3,https://github.com/NetworkConfiguration/dhcpcd/releases/download/vVERSION/dhcpcd-VERSION.tar.xz, \
	d6ed68a8ab4abe8759c5ec35545d2b3e4abbb9bf3c184d2c7a88eb4cac887fe1))
$(eval $(call tool,diffutils,3.12,$(GNU_URL)/diffutils/diffutils-VERSION.tar.xz, \
	7c8b7f9fc8609141fdea9cece85249d308624391ff61dedaf528fcb337727dfd))
$(eval $(call tool,file,5.48,https://astron.com/pub/file/file-VERSION.tar.gz, \
	ed14656883b23a364b4057c05595d93252da9bc473d30106519519d0da141283))
$(eval $(call tool,findutils,4.11.0,$(GNU_URL)/findutils/findutils-VERSION.tar.xz, \
	bfd19cb06cc71f3352d567e90284d8cdac02ac89774bbeadf0b533b0c11432fd))
$(eval $(call tool,gawk,5.4.2,$(GNU_URL)/gawk/gawk-VERSION.tar.xz, \
	b95e4909533b5f988c6b5e5539b3b3ddf76e7d7df02ca2e5b5b7d6f62db78e6a))
$(eval $(call tool,grep,3.12,$(GNU_URL)/grep/grep-VERSION.tar.xz, \
	2649b27c0e90e632eadcd757be06c6e9a4f48d941de51e7c0f83ff76408a07b9))
$(eval $(call tool,gzip,1.15,$(GNU_URL)/gzip/gzip-VERSION.tar.xz, \
	9aa0cc780dec156b8282844833b342ab7cb08c25d2cd9a1869cdd0df31deff48))
$(eval $(call tool,inetutils,2.8,$(GNU_URL)/inetutils/inetutils-VERSION.tar.gz, \
	57b3cf4f77555992881e5ba2a09a63b05aa2c56342a60ed4305b5f45938390b5))
$(eval $(call tool,iproute2,7.4.0,$(KERNEL_URL)/net/iproute2/iproute2-VERSION.tar.xz, \
	4aeec92e1997e8a01ed67dd3677f243dd8c4342f972e82e7cd57dfdad92ec250))
$(eval $(call tool,iputils,20250605,https://github.com/iputils/iputils/archive/refs/tags/VERSION.tar.gz, \
	19e680c9eef8c079da4da37040b5f5453763205b4edfb1e2c114de77908927e4))
$(eval $(call tool,kbd,2.10.0,$(KERNEL_URL)/kbd/kbd-VERSION.tar.xz, \
	6e5ca4f8d76ee9e3a8db700b667f13e12aac9933828a64e1aaad93d26be9b479))
$(eval $(call tool,less,710,https://www.greenwoodsoftware.com/less/less-VERSION.tar.gz, \
	d1008fb78dcae1323ddab664bcb352a61f022b1b131bd8018548e021d975ec7a))
$(eval $(call tool,libarchive-tools,3.8.12,https://github.com/libarchive/libarchive/releases/download/vVERSION/libarchive-VERSION.tar.xz, \
	eee4c0cd98fd69ca77fa1d8aaca8fc5ecbb93551f3f577ab4fa81cee86faa950))
$(eval $(call tool,libcap,2.78,https://www.kernel.org/pub/linux/libs/security/linux-privs/libcap2/libcap-VERSION.tar.xz, \
	0d621e562fd932ccf67b9660fb018e468a683d7b827541df27813228c996bb11))
$(eval $(call tool,openrc,0.64.4,https://github.com/OpenRC/openrc/archive/refs/tags/VERSION.tar.gz, \
	98248166607003d06ecb8d323d2f2da3e29d90fad39b1ffa4799a9e3eb87205c))
$(eval $(call tool,openssl,3.5.10,https://github.com/openssl/openssl/releases/download/openssl-VERSION/openssl-VERSION.tar.gz, \
	809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03))
$(eval $(call tool,patch,2.8.1,$(GNU_URL)/patch/patch-VERSION.tar.xz, \
	3240c7959c5347c8ed347e3c4201c0337bf4240d5cf09d68889e58eeaba30e17))
$(eval $(call tool,procps-ng,4.0.8,https://downloads.sourceforge.net/project/procps-ng/Production/procps-ng-VERSION.tar.xz, \
	a809a371a568a35d7d827ab585061e0cea344b2967c3af864cfd3d3ba3c2d0b3))
$(eval $(call tool,psmisc,23.7,https://downloads.sourceforge.net/project/psmisc/psmisc/psmisc-VERSION.tar.xz, \
	58c55d9c1402474065adae669511c191de374b0871eec781239ab400b907c327))
$(eval $(call tool,sed,4.10,$(GNU_URL)/sed/sed-VERSION.tar.xz, \
	b8e72182b2ec96a3574e2998c47b7aaa64cc20ce000d8e9ac313cc07cecf28c7))
$(eval $(call tool,tar,1.35,$(GNU_URL)/tar/tar-VERSION.tar.xz, \
	4d62ff37342ec7aed748535323930c7cf94acf71c3591882b26a7ea50f3edc16))
$(eval $(call tool,vim,9.2.1638,https://github.com/vim/vim/archive/refs/tags/vVERSION.tar.gz, \
	1ecb4c349b7fe74c84c05c940dd6859cd604932997cdcae1c09dd76794e0b48e))
$(eval $(call tool,wget,1.25.0,$(GNU_URL)/wget/wget-VERSION.tar.gz, \
	766e48423e79359ea31e41db9e5c289675947a7fcf2efdcedb726ac9d0da3784))
$(eval $(call tool,which,2.26,$(GNU_URL)/which/which-VERSION.tar.gz, \
	758dc7d6fb44b9a2812a2884cacc6d19227dd3258d165357381a752cfa94f4b2))
$(eval $(call tool,xz,5.8.5,https://github.com/tukaani-project/xz/releases/download/vVERSION/xz-VERSION.tar.xz, \
	753b33d20371fc0765e202763ef7771000b255fcb0b73951cf8c2baa86be47d2))

TOOLS = grep sed gawk findutils diffutils tar gzip bzip2 xz patch cpio which bc less file wget vim libarchive-tools \
	ncurses-progs procps-ng psmisc kbd iproute2 iputils inetutils dhcpcd openrc
PORTS += $(TOOLS)
TOOLS_DONE = $(foreach tool,$(TOOLS),$(BUILD)/ports/.$(tool))
TOOL_LIBS_DONE = $(foreach lib,openssl libcap,$(BUILD)/ports/.$(lib))

$(TOOLS_DONE) $(TOOL_LIBS_DONE): $(CC_DONE)

TOOL_ENV = CC=$(MUSL_CC) CFLAGS="-O2 -std=gnu17 $(STATIC)" PKG_CONFIG=false MAKEINFO=true

# $(call tool_auto,name,options,libraries it needs,flags for them,variables for make)
define tool_auto
$(BUILD)/ports/.$(1): $(foreach lib,$(3),$(BUILD)/ports/.$(lib))
	$$(begin)
	@cd $$(SRC) && $$(TOOL_ENV) LDFLAGS="$$(STATIC)" $(4) ./configure $$(DIRS) --sysconfdir=/etc --localstatedir=/var \
		--disable-nls $(2) $$(LOG)
	@$$(MAKE) -C $$(SRC) MAKEINFO=true $(5) $$(LOG)
	@$$(MAKE) -C $$(SRC) install MAKEINFO=true $(5) DESTDIR=$$(DEST) $$(LOG)
	@rm -rf $$(DEST)/usr/include $$(DEST)/usr/lib $$(DEST)/usr/libexec
	@find $$(DEST)/bin -type f -size +20k -exec strip {} + 2>/dev/null || true
	$$(end)
endef

$(eval $(call tool_auto,grep,--disable-perl-regexp))
$(eval $(call tool_auto,sed,--disable-acl))
$(eval $(call tool_auto,gawk,--disable-extensions --disable-mpfr --without-readline --disable-pma))
$(eval $(call tool_auto,findutils))
$(eval $(call tool_auto,diffutils))
$(eval $(call tool_auto,tar,--without-posix-acls --without-selinux FORCE_UNSAFE_CONFIGURE=1))
$(eval $(call tool_auto,gzip))
$(eval $(call tool_auto,patch,--disable-xattr))
$(eval $(call tool_auto,cpio))
$(eval $(call tool_auto,which))
$(eval $(call tool_auto,bc,--without-readline))
$(eval $(call tool_auto,psmisc,--disable-harden-flags,ncurses,$$(CURSES_FLAGS)))
$(eval $(call tool_auto,less,,ncurses,$$(CURSES_FLAGS)))
$(eval $(call tool_auto,procps-ng,--disable-shared --without-systemd --disable-kill,ncurses,$$(CURSES_FLAGS) PKG_CONFIG=true \
	NCURSES_CFLAGS=-I$$(NCURSES)/include/ncursesw NCURSES_LIBS=-lncursesw,LDFLAGS="-all-static -L$$(NCURSES)/lib"))
# Clients, and the old names for what iproute2 does
$(eval $(call tool_auto,inetutils,--disable-servers --disable-ping --disable-ping6 --disable-logger --disable-rcp --disable-rexec \
	--disable-rlogin --disable-rsh --disable-talk --without-krb5 --without-idn --without-pam,ncurses,$$(CURSES_FLAGS)))

$(BUILD)/ports/.xz:
	$(begin)
	@cd $(SRC) && $(TOOL_ENV) LDFLAGS="$(STATIC)" ./configure --prefix=/usr --bindir=/bin --disable-shared --disable-nls \
		--disable-doc $(LOG)
	@$(MAKE) -C $(SRC) LDFLAGS=-all-static $(LOG)
	@$(MAKE) -C $(SRC) install-strip LDFLAGS=-all-static DESTDIR=$(DEST) $(LOG)
	@# libarchive needs the library, which is not a part of the package
	@rm -rf $(SRC)/installed && mkdir $(SRC)/installed && mv $(DEST)/usr/include $(DEST)/usr/lib $(SRC)/installed/
	$(end)

$(BUILD)/ports/.bzip2:
	$(begin)
	@$(MAKE) -C $(SRC) bzip2 bzip2recover CC=$(MUSL_CC) CFLAGS="-O2 -D_FILE_OFFSET_BITS=64 $(STATIC)" LDFLAGS="$(STATIC)" $(LOG)
	@cp $(SRC)/bzip2 $(SRC)/bzip2recover $(DEST)/bin/
	@strip $(DEST)/bin/*
	@ln -s bzip2 $(DEST)/bin/bunzip2 && ln -s bzip2 $(DEST)/bin/bzcat
	$(end)

# With a list of what the beginnings of files mean
$(BUILD)/ports/.file:
	$(begin)
	@cd $(SRC) && $(TOOL_ENV) LDFLAGS="$(STATIC)" ./configure $(DIRS) --datadir=/usr/lib --disable-shared --disable-zlib \
		--disable-bzlib --disable-xzlib --disable-zstdlib --disable-lzlib --disable-libseccomp $(LOG)
	@$(MAKE) -C $(SRC) LDFLAGS=-all-static $(LOG)
	@mkdir -p $(DEST)/usr/lib/misc
	@cp $(SRC)/src/file $(DEST)/bin/ && strip $(DEST)/bin/file
	@cp $(SRC)/magic/magic.mgc $(DEST)/usr/lib/misc/
	$(end)

# unzip, and a tar and cpio that know all formats, such as .7z and .iso
$(BUILD)/ports/.libarchive-tools: $(BUILD)/ports/.xz $(BUILD)/ports/.bzip2 $(BUILD)/ports/.git
	$(begin)
	@cd $(SRC) && $(TOOL_ENV) CPPFLAGS="-I$(BUILD)/src/xz/installed/usr/include -I$(BUILD)/src/bzip2 -I$(GIT_ZLIB)" \
		LDFLAGS="$(STATIC) -L$(BUILD)/src/xz/installed/usr/lib -L$(BUILD)/src/bzip2 -L$(GIT_ZLIB)" \
		./configure $(DIRS) --disable-shared --enable-bsdtar=static --enable-bsdcpio=static --enable-bsdunzip=static \
		--enable-bsdcat=static --without-openssl --without-xml2 --without-expat --without-iconv --without-zstd --without-lz4 \
		--without-libb2 --disable-acl --disable-xattr $(LOG)
	@$(MAKE) -C $(SRC) LDFLAGS="-all-static -L$(BUILD)/src/xz/installed/usr/lib -L$(BUILD)/src/bzip2 -L$(GIT_ZLIB)" $(LOG)
	@cd $(SRC) && cp bsdtar bsdcpio bsdcat bsdunzip $(DEST)/bin/
	@strip $(DEST)/bin/*
	@ln -s bsdunzip $(DEST)/bin/unzip
	$(end)

$(BUILD)/ports/.libarchive-tools: | $(BUILD)/ports/.libbz2
$(BUILD)/ports/.libbz2: $(BUILD)/ports/.bzip2
	@$(MAKE) -C $(BUILD)/src/bzip2 libbz2.a CC=$(MUSL_CC) CFLAGS="-O2 -D_FILE_OFFSET_BITS=64 $(STATIC)" >/dev/null
	@touch $@

$(BUILD)/ports/.openssl:
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) ./Configure linux-x86_64 --prefix=/usr --libdir=lib --openssldir=/etc/ssl no-shared no-tests \
		no-docs no-apps no-module no-engine no-legacy -static -fno-pie $(LOG)
	@$(MAKE) -C $(SRC) build_libs $(LOG)
	@touch $@

OPENSSL = $(BUILD)/src/openssl

$(BUILD)/ports/.wget: $(BUILD)/ports/.openssl
	$(begin)
	@cd $(SRC) && $(TOOL_ENV) LDFLAGS="$(STATIC)" OPENSSL_CFLAGS=-I$(OPENSSL)/include \
		OPENSSL_LIBS="-L$(OPENSSL) -lssl -lcrypto" ./configure $(DIRS) --sysconfdir=/etc --disable-nls --with-ssl=openssl \
		--without-zlib --disable-pcre --disable-pcre2 --without-libpsl --without-libuuid --without-metalink --disable-iri $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@cp $(SRC)/src/wget $(DEST)/bin/ && strip $(DEST)/bin/wget
	$(end)

# Without its manual in all languages. Colours for the usual kinds of files are there.
$(BUILD)/ports/.vim: $(LIBS_DONE)
	$(begin)
	@cd $(SRC) && $(TOOL_ENV) CPPFLAGS="-I$(NCURSES)/include -I$(NCURSES)/include/ncursesw" \
		LDFLAGS="$(STATIC) -L$(NCURSES)/lib" ./configure $(DIRS) --with-features=normal --disable-gui --without-x --disable-nls \
		--with-tlib=ncursesw --disable-gpm --disable-sysmouse --disable-acl --disable-selinux --disable-canberra \
		--disable-libsodium --disable-channel --with-compiledby=Cytosol $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@$(MAKE) -C $(SRC)/src installvimbin installrtbase installruntime installtools installlinks DESTDIR=$(DEST) $(LOG)
	@runtime=$$(echo $(DEST)/usr/share/vim/vim9*) && mkdir -p $(DEST)/usr/lib/vim && cd $$runtime && \
		rm -rf doc lang tutor spell print tools macros pack keymap compiler gvimrc_example.vim && \
		mv $(DEST)/usr/share/vim $(DEST)/usr/lib/vim-files && rmdir $(DEST)/usr/lib/vim
	@ln -s vim $(DEST)/bin/vi
	@strip $(DEST)/bin/vim $(DEST)/bin/xxd
	$(end)
	@mkdir -p $(DEST)/usr/share && mv $(DEST)/usr/lib/vim-files $(DEST)/usr/share/vim && rmdir $(DEST)/usr/lib

# clear, reset, tput and what makes descriptions of terminals
$(BUILD)/ports/.ncurses-progs: SRC = $(BUILD)/src/ncurses-progs
$(BUILD)/ports/.ncurses-progs: DEST = $(BUILD)/ports/ncurses-progs
$(BUILD)/ports/.ncurses-progs: LOG = >>$(BUILD)/logs/ncurses-progs.log 2>&1 || { tail -30 $(BUILD)/logs/ncurses-progs.log; exit 1; }
$(BUILD)/ports/.ncurses-progs: $(LIBS_DONE)
	$(begin)
	@rm -rf $(SRC) && mkdir -p $(SRC) && tar -xf downloads/ncurses-$(NCURSES_VERSION).tar -C $(SRC) --strip-components=1
	@cd $(SRC) && $(TOOL_ENV) LDFLAGS="$(STATIC)" ./configure $(DIRS) --enable-widec --without-shared --without-cxx \
		--without-cxx-binding --without-ada --without-tests --without-manpages --without-debug --disable-db-install \
		--with-default-terminfo-dir=/etc/terminfo \
		--with-fallbacks=linux,vt100,vt102,vt220,ansi,screen,screen-256color,xterm,xterm-256color $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@$(MAKE) -C $(SRC) install.progs DESTDIR=$(DEST) $(LOG)
	@find $(DEST)/bin -type f -exec strip {} + 2>/dev/null || true
	$(end)

# Keyboards and fonts of the console
$(BUILD)/ports/.kbd:
	$(begin)
	@cd $(SRC) && $(TOOL_ENV) PKG_CONFIG=true LDFLAGS="$(STATIC)" ./configure $(DIRS) --datadir=/usr/lib/kbd --disable-vlock --disable-nls \
		--disable-tests --disable-xkb --disable-shared --without-bzip2 --without-lzma --without-zstd --without-zlib $(LOG)
	@$(MAKE) -C $(SRC) LDFLAGS=-all-static $(LOG)
	@$(MAKE) -C $(SRC) install DESTDIR=$(DEST) $(LOG)
	@# For Ataris, Amigas, Macs and Suns
	@cd $(DEST)/usr/lib/kbd/keymaps && rm -rf amiga atari mac sun ppc
	@find $(DEST)/bin -type f -size +20k -exec strip {} + 2>/dev/null || true
	$(end)

$(BUILD)/ports/.iproute2:
	$(begin)
	@cd $(SRC) && $(TOOL_ENV) ./configure --prefix /usr --libbpf_force off $(LOG)
	@$(MAKE) -C $(SRC) CC=$(MUSL_CC) HOSTCC=gcc CCOPTS="-O2 -std=gnu17 $(STATIC)" LDFLAGS="$(STATIC)" SHARED_LIBS=n \
		SUBDIRS="lib ip tc bridge misc" SBINDIR=/bin CONFDIR=/usr/lib/iproute2 $(LOG)
	@cd $(SRC) && cp ip/ip tc/tc bridge/bridge misc/ss misc/nstat misc/rtacct misc/lnstat $(DEST)/bin/
	@mkdir -p $(DEST)/usr/lib/iproute2
	@cp $(SRC)/etc/iproute2/* $(DEST)/usr/lib/iproute2/ 2>/dev/null || true
	@strip $(DEST)/bin/*
	$(end)

$(BUILD)/ports/.libcap:
	$(begin)
	@$(MAKE) -C $(SRC)/libcap libcap.a libcap.pc CC=$(MUSL_CC) BUILD_CC=gcc COPTS=-O2 GPERF=false prefix=/usr lib=lib $(LOG)
	@mkdir -p $(DEST)/usr/lib/pkgconfig
	@cp $(SRC)/libcap/libcap.a $(DEST)/usr/lib/ && cp -r $(SRC)/libcap/include $(DEST)/usr/
	@printf '%s\n' 'Name: libcap' 'Description: capabilities' 'Version: $(libcap_VERSION)' \
		'Cflags: -I$(DEST)/usr/include' 'Libs: -L$(DEST)/usr/lib -lcap' >$(DEST)/usr/lib/pkgconfig/libcap.pc
	@touch $@

# For programs that are built with meson. The compiler makes everything static.
$(BUILD)/meson.static: $(BUILD)/ports/.libcap
	@printf '%s\n' "[binaries]" "c = '$(MUSL_CC)'" "ar = 'ar'" "strip = 'strip'" "pkg-config = 'pkg-config'" "[built-in options]" \
		"c_args = ['-static', '-fno-pie', '-no-pie', '-O2']" "c_link_args = ['-static', '-fno-pie', '-no-pie']" "[properties]" \
		"needs_exe_wrapper = false" "pkg_config_libdir = ['$(BUILD)/ports/libcap/usr/lib/pkgconfig']" "[host_machine]" "system = 'linux'" "cpu_family = 'x86_64'" "cpu = 'x86_64'" "endian = 'little'" >$@

# $(call tool_meson,name,options)
define tool_meson
$(BUILD)/ports/.$(1): $(BUILD)/meson.static
	$$(begin)
	@rm -rf $$(SRC)/build
	@# Nucleus is Linux for services
	@[ $(1) != openrc ] || sed -i 's/setenv("RC_UNAME", uts.sysname, 1)/setenv("RC_UNAME", "Linux", 1)/' $$(SRC)/src/shared/misc.c $$(SRC)/src/librc/librc-depend.c
	@cd $$(SRC) && meson setup build --cross-file $(BUILD)/meson.static --prefix=/usr --bindir=/bin --sbindir=/bin --libdir=lib \
		--libexecdir=lib --sysconfdir=/etc --localstatedir=/var --buildtype=plain --default-library=static -Db_pie=false $(2) $$(LOG)
	@ninja -C $$(SRC)/build $$(LOG)
	@DESTDIR=$$(DEST) meson install -C $$(SRC)/build --no-rebuild $$(LOG)
	@# Which services start is in packages/openrc/
	@rm -rf $$(DEST)/usr/include $$(DEST)/etc/runlevels
	@find $$(DEST) -name '*.a' -delete
	@find $$(DEST) -type f -perm -100 -size +20k -exec strip {} + 2>/dev/null || true
	$$(end)
endef

$(eval $(call tool_meson,iputils,-DUSE_CAP=false -DUSE_IDN=false -DUSE_GETTEXT=false -DBUILD_MANS=false -DSKIP_TESTS=true \
	-DNO_SETCAP_OR_SUID=true -DINSTALL_SYSTEMD_UNITS=false))

# Starts the system and its services. Which ones is in target/etc.
$(eval $(call tool_meson,openrc,-Dpam=false -Dselinux=disabled -Daudit=disabled -Dnewnet=false -Dsysvinit=false \
	-Duucp_group=root -Dbash-completions=false -Dzsh-completions=false -Dpkgconfig=false -Dbranding='"Cytosol"' -Dshell=/bin/sh))

# Addresses from a router. Settings and what it does with them are in target/etc.
$(BUILD)/ports/.dhcpcd:
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" LDFLAGS="$(STATIC)" ./configure --prefix=/usr --sbindir=/bin --sysconfdir=/etc \
		--libexecdir=/usr/lib/dhcpcd --dbdir=/var/lib/dhcpcd --rundir=/run/dhcpcd --without-dev --without-udev --disable-privsep $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@$(MAKE) -C $(SRC) install DESTDIR=$(DEST) $(LOG)
	@chmod 755 $(DEST)/bin/dhcpcd && strip $(DEST)/bin/dhcpcd
	$(end)
