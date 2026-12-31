# OpenGL and Vulkan: Mesa and what it needs, for Xorg and programs
#
#   NVK          Vulkan on NVIDIA cards from GTX 16xx to RTX 40xx, with the kernel's nouveau interface
#   Zink         OpenGL on top of Vulkan
#   virgl        OpenGL in virtual machines whose window can do it
#   softpipe     OpenGL without a card. Correct, but slow.
#
# A part of NVK is written in Rust. This needs rustc with the standard library for
# x86_64-unknown-linux-musl, bindgen, cbindgen, the Python modules mako and yaml, glslang, flex
# and bison; and for the programs that compile shaders for NVK, which run on this machine: clang,
# LLVM, libclc, the SPIR-V tools and the translator between SPIR-V and LLVM.

MESA_URL = https://archive.mesa3d.org

# The compiler has the library of C++ only for programs, but Mesa consists of libraries
$(BUILD)/ports/.libstdc++: SRC = $(BUILD)/src/gcc
$(BUILD)/ports/.libstdc++: DEST = $(BUILD)/ports/libstdc++
$(BUILD)/ports/.libstdc++: LOG = >>$(BUILD)/logs/libstdc++.log 2>&1 || { tail -30 $(BUILD)/logs/libstdc++.log; exit 1; }
$(BUILD)/ports/.libstdc++: $(call done,gcc)
	$(begin)
	@rm -rf $(SRC)/build-pic && mkdir $(SRC)/build-pic
	@cd $(SRC)/build-pic && PATH=$(CROSS)/bin:$$PATH ../libstdc++-v3/configure --build=x86_64-pc-linux-gnu --host=$(MUSL_TARGET) \
		--prefix=/usr --disable-multilib --disable-nls --disable-shared --disable-libstdcxx-pch \
		CFLAGS="-O2 -fPIC" CXXFLAGS="-O2 -fPIC" $(LOG)
	@PATH=$(CROSS)/bin:$$PATH $(MAKE) -C $(SRC)/build-pic $(LOG)
	@PATH=$(CROSS)/bin:$$PATH $(MAKE) -C $(SRC)/build-pic install DESTDIR=$(DEST) $(LOG)
	@mkdir -p $(CROSS)/pic
	@cp $$(find $(DEST) -name libstdc++.a) $(CROSS)/pic/
	@# Rust asks for this one, which is a part of the compiler's own library here
	@echo "INPUT(-lgcc)" >$(CROSS)/pic/libgcc_s.a
	@rm -rf $(SRC)/build-pic $(DEST)
	@touch $@

libdrm_VERSION = 2.4.134
libdrm_URL = https://dri.freedesktop.org/libdrm/libdrm-$(libdrm_VERSION).tar.xz
libdrm_SHA256 = ac5e74d157830eb8bee44c6a6bf3ad49774ef0dd2a72bdad74a8f20308b52a95
$(eval $(call x11_meson,libdrm,libpciaccess,-Dnouveau=enabled -Dintel=disabled -Dradeon=disabled -Damdgpu=disabled \
	-Dvmwgfx=disabled -Dman-pages=disabled -Dvalgrind=disabled -Dcairo-tests=disabled -Dtests=false))

libxshmfence_VERSION = 1.3.3
libxshmfence_URL = $(X11_URL)/lib/libxshmfence-$(libxshmfence_VERSION).tar.xz
libxshmfence_SHA256 = d4a4df096aba96fea02c029ee3a44e11a47eb7f7213c1a729be83e85ec3fde10
$(eval $(call x11_auto,libxshmfence,xorgproto,))

libXxf86vm_VERSION = 1.1.7
libXxf86vm_URL = $(X11_URL)/lib/libXxf86vm-$(libXxf86vm_VERSION).tar.xz
libXxf86vm_SHA256 = ae50c0f669e0af5a67cc4cd0f54f21d64a64d2660af883e80e95d3fe51b945d8
$(eval $(call x11_auto,libXxf86vm,libXext,--enable-malloc0returnsnull))

VULKAN_VERSION = 1.4.370.0

vulkan-headers_VERSION = $(VULKAN_VERSION)
vulkan-headers_URL = https://github.com/KhronosGroup/Vulkan-Headers/archive/refs/tags/vulkan-sdk-$(VULKAN_VERSION).tar.gz
vulkan-headers_SHA256 = e5c30210ffe513138552c12f5e3cc98224c9982df6ed93a4b7c76e7a8524ac1e
$(eval $(call x11_cmake,vulkan-headers,,-DVULKAN_HEADERS_ENABLE_MODULE=OFF))

# Finds the driver for a program
vulkan-loader_VERSION = $(VULKAN_VERSION)
vulkan-loader_URL = https://github.com/KhronosGroup/Vulkan-Loader/archive/refs/tags/vulkan-sdk-$(VULKAN_VERSION).tar.gz
vulkan-loader_SHA256 = 9cee8f35624609197e5d9893867bd49b6be2c527099925bf782c916883abaff3
$(eval $(call x11_cmake,vulkan-loader,vulkan-headers libX11 libXrandr,-DBUILD_WSI_WAYLAND_SUPPORT=ON -DBUILD_TESTS=OFF \
	-DCMAKE_INSTALL_SYSCONFDIR=/etc -DCMAKE_ASM_COMPILER=$(CROSS)/bin/$(MUSL_TARGET)-gcc))

# Mesa ----------------------------------------------------------------------------------------------

mesa3d_VERSION = 26.3.3
mesa3d_URL = $(MESA_URL)/mesa-$(mesa3d_VERSION).tar.xz
mesa3d_SHA256 = 36d5dd6f96244ceb3ab27e93cd20da63c8c57800151d032955d4d7adc81df025
$(eval $(call port,mesa3d,mesa3d))

# Checked by meson, which knows their sums from Mesa
MESA_CRATES = $(addsuffix -rs,paste-1 proc-macro2-1 quote-1 rustc-hash-2 syn-2 unicode-ident-1)
MESA_OPTIONS = --prefix=/usr --libdir=lib --sysconfdir=/etc --buildtype=release -Dbuild-tests=false -Dvalgrind=disabled \
	-Dlibunwind=disabled -Dzstd=disabled -Dtools= -Dvideo-codecs=h264dec -Dgallium-va=disabled -Dlmsensors=disabled

$(BUILD)/meson.rust:
	@mkdir -p $(@D)
	@printf '%s\n' "[binaries]" "rust = ['rustc', '--target', 'x86_64-unknown-linux-musl', '-C', 'target-feature=-crt-static', \
	'-C', 'linker=$(CROSS)/bin/$(MUSL_TARGET)-gcc', '-C', 'link-arg=-L$(CROSS)/pic']" "[built-in options]" "c_link_args = ['-L$(CROSS)/pic']" \
		"cpp_link_args = ['-L$(CROSS)/pic']" >$@

# Two programs for this machine, that the build of NVK runs
$(BUILD)/ports/.mesa-tools: SRC = $(BUILD)/src/mesa3d
$(BUILD)/ports/.mesa-tools: DEST = $(BUILD)/ports/mesa-tools
$(BUILD)/ports/.mesa-tools: LOG = >>$(BUILD)/logs/mesa-tools.log 2>&1 || { tail -30 $(BUILD)/logs/mesa-tools.log; exit 1; }
$(BUILD)/ports/.mesa-tools: $(BUILD)/src/mesa3d/.unpacked
	$(begin)
	@rm -rf $(SRC)/build-tools
	@cd $(SRC) && meson subprojects download $(MESA_CRATES) $(LOG)
	@cd $(SRC) && meson setup build-tools $(MESA_OPTIONS) -Dplatforms= -Dgallium-drivers= -Dvulkan-drivers= -Dopengl=false \
		-Dglx=disabled -Degl=disabled -Dgbm=disabled -Dgles1=disabled -Dgles2=disabled -Dshader-cache=disabled \
		-Dllvm=enabled -Dmesa-clc=enabled -Dinstall-mesa-clc=true -Dprecomp-compiler=enabled \
		-Dinstall-precomp-compiler=true $(LOG)
	@ninja -C $(SRC)/build-tools $(LOG)
	@DESTDIR=$(DEST) meson install -C $(SRC)/build-tools --no-rebuild $(LOG)
	@rm -rf $(SRC)/build-tools
	@touch $@

$(call done,mesa3d): $(call done,mesa-tools libstdc++ zlib expat libdrm libxshmfence libXxf86vm libXfixes libXrandr vulkan-headers) \
		$(BUILD)/meson.cross $(BUILD)/meson.rust build_scripts/mesa-libelf.h
	$(begin)
	@rm -rf $(SRC)/build
	@cp build_scripts/mesa-libelf.h $(SRC)/src/nouveau/cubin/libelf.h
	@sed -i "s/error('NVK requires libelf')/message('libelf.h is in src\/nouveau\/cubin')/" $(SRC)/meson.build
	@# Decoding video: Nucleus has the channels for it, but the number of an older interface
	@sed -i 's/device->nouveau_version >= 0x01000403/device->nouveau_version >= 0x01000401/' $(SRC)/src/nouveau/winsys/nouveau_device.c
	@# FFmpeg asks for images that could also be encoded, although it only decodes into them
	@sed -i 's/if (video_usage & ~decode_usage)/if (video_usage \& ~(decode_usage | VK_IMAGE_USAGE_VIDEO_ENCODE_SRC_BIT_KHR))/' \
		$(SRC)/src/nouveau/vulkan/nvk_video_session.c
	@sed -i 's/return (instance->experimental_flags & NVK_EXPERIMENTAL_VIDEO) &&/return/' $(SRC)/src/nouveau/vulkan/nvk_physical_device.h
	@cd $(SRC) && $(X11_ENV) PATH=$(BUILD)/ports/mesa-tools/usr/bin:$(CROSS)/bin:$$PATH meson setup build \
		--cross-file $(BUILD)/meson.cross --cross-file $(BUILD)/meson.rust $(MESA_OPTIONS) -Dplatforms=x11 \
		-Dgallium-drivers=zink,virgl,softpipe -Dvulkan-drivers=nouveau -Dglx=dri -Degl=enabled -Dgbm=enabled \
		-Dgles1=enabled -Dgles2=enabled -Dglvnd=disabled -Dllvm=disabled -Dmesa-clc=system -Dprecomp-compiler=system $(LOG)
	@$(X11_ENV) PATH=$(BUILD)/ports/mesa-tools/usr/bin:$(CROSS)/bin:$$PATH ninja -k 0 -C $(SRC)/build $(LOG)
	@DESTDIR=$(DEST) meson install -C $(SRC)/build --no-rebuild $(LOG)
	$(x11_end)

# For the server
libepoxy_VERSION = 1.5.10
libepoxy_URL = https://github.com/anholt/libepoxy/archive/refs/tags/$(libepoxy_VERSION).tar.gz
libepoxy_SHA256 = a7ced37f4102b745ac86d6a70a9da399cc139ff168ba6b8002b4d8d43c900c15
$(eval $(call x11_meson,libepoxy,mesa3d,-Dtests=false -Dglx=yes -Degl=yes -Dx11=true))

# Shows whether it works: glxinfo and glxgears
mesa-demos_VERSION = 9.0.0
mesa-demos_URL = $(MESA_URL)/demos/mesa-demos-$(mesa-demos_VERSION).tar.xz
mesa-demos_SHA256 = 3046a3d26a7b051af7ebdd257a5f23bfeb160cad6ed952329cdff1e9f1ed496b
$(eval $(call port,mesa-demos,mesa-demos))

$(call done,mesa-demos): $(call done,mesa3d libXext)
	$(begin)
	@cd $(SRC)/src && gcc=$(CROSS)/bin/$(MUSL_TARGET)-gcc && libs="-Wl,-rpath-link=$(SYSROOT)/usr/lib -lGL -lX11 -lXext -lm" && \
		$$gcc -O2 -I util -I glad/include -o $(DEST)/bin/glxgears xdemos/glxgears.c $$libs $(LOG)
	@cd $(SRC)/src && gcc=$(CROSS)/bin/$(MUSL_TARGET)-gcc && libs="-Wl,-rpath-link=$(SYSROOT)/usr/lib -lGL -lX11" && \
		$$gcc -O2 -I util -I glad/include -o $(DEST)/bin/glxinfo xdemos/glxinfo.c util/glinfo_common.c glad/src/glad.c $$libs $(LOG)
	@touch $@
