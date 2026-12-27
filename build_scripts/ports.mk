# Ports: programs of others, built from source against musl for the root filesystem
#
# Each one is installed into build/ports/<name>, which is then copied into the image.
# To add one: its version, URL and checksum, its name in PORTS, and a rule like below.

PORTS = musl coreutils binutils bash tcc lua shadow
PORTS_DONE = $(foreach port,$(PORTS),$(BUILD)/ports/.$(port))

MUSL_VERSION = 1.2.6
MUSL_URL = https://musl.libc.org/releases/musl-$(MUSL_VERSION).tar.gz
MUSL_SHA256 = d585fd3b613c66151fc3249e8ed44f77020cb5e6c1e635a616d3f9f82460512a

COREUTILS_VERSION = 9.13
COREUTILS_URL = https://ftp.gnu.org/gnu/coreutils/coreutils-$(COREUTILS_VERSION).tar.xz
COREUTILS_SHA256 = 10eecd69e248a3c78c8103acbedb28eaa40e8d411f0f2bc779ba1c016daa78f9

BINUTILS_VERSION = 2.46.1
BINUTILS_URL = https://ftp.gnu.org/gnu/binutils/binutils-$(BINUTILS_VERSION).tar.xz
BINUTILS_SHA256 = e127a709cba24c76de8936cb7083dd768f28cd37eb010492e2f19b71eb1294e4

BASH_VERSION_ = 5.3
BASH_URL = https://ftp.gnu.org/gnu/bash/bash-$(BASH_VERSION_).tar.gz
BASH_SHA256 = 0d5cd86965f869a26cf64f4b71be7b96f90a3ba8b3d74e27e8e9d9d5550f31ba

# The last release of TinyCC is from 2017, so this is a commit
TCC_VERSION = ec246b34fea6d0ff5851f954194a9cfa392067ce
TCC_URL = https://github.com/TinyCC/tinycc/archive/$(TCC_VERSION).tar.gz
TCC_SHA256 = 2ec0af349db3f884080e94e2a9819946ae5016bc423766a7d943394658a3af61

LUA_VERSION = 5.4.9
LUA_URL = https://www.lua.org/ftp/lua-$(LUA_VERSION).tar.gz
LUA_SHA256 = 2335b6c582a52654f94612bf10d2f4672805d05329aa6568b1d8cd9e5c6fb8e6

SHADOW_VERSION = 4.21.1
SHADOW_URL = https://github.com/shadow-maint/shadow/releases/download/$(SHADOW_VERSION)/shadow-$(SHADOW_VERSION).tar.gz
SHADOW_SHA256 = dd059558f688829ab536d865c88ef312ec583dfa41ef5c3550cbf14996ce720a

# Everything that is still missing: init, mount, ps, grep, vi and so on. The same
# binary as in the tests of the kernel.
BUSYBOX_URL = https://busybox.net/downloads/binaries/1.35.0-x86_64-linux-musl/busybox
BUSYBOX_SHA256 = 6e123e7f3202a8c1e9b1f94d8941580a25135382b99e8d3e34fb858bba311348
BUSYBOX = downloads/busybox-1.35.0

# $(1): file, $(2): URL, $(3): checksum
define download
	@mkdir -p $(dir $(1))
	@echo "  GET       $(notdir $(1))"
	@curl -fsSL --retry 3 -o $(1).tmp $(2)
	@echo "$(3)  $(1).tmp" | sha256sum -c --quiet
	@mv $(1).tmp $(1)
endef

$(BUSYBOX):
	$(call download,$@,$(BUSYBOX_URL),$(BUSYBOX_SHA256))
	@chmod 755 $@

# $(call port,name,NAME): downloads and unpacks it, and gives its rule these variables:
# SRC (where it is unpacked), DEST (where to install), LOG (put it behind each command)
define port
downloads/$(1)-$($(2)_VERSION$(3)).tar:
	$$(call download,$$@,$$($(2)_URL),$$($(2)_SHA256))

$(BUILD)/src/$(1)/.unpacked: downloads/$(1)-$($(2)_VERSION$(3)).tar
	@rm -rf $$(@D)
	@mkdir -p $$(@D)
	@tar -xf $$< -C $$(@D) --strip-components=1
	@touch $$@

$(BUILD)/ports/.$(1): SRC = $(BUILD)/src/$(1)
$(BUILD)/ports/.$(1): DEST = $(BUILD)/ports/$(1)
$(BUILD)/ports/.$(1): LOG = >>$(BUILD)/logs/$(1).log 2>&1 || { tail -30 $(BUILD)/logs/$(1).log; exit 1; }
$(BUILD)/ports/.$(1): $(BUILD)/src/$(1)/.unpacked
endef

$(eval $(call port,musl,MUSL))
$(eval $(call port,coreutils,COREUTILS))
$(eval $(call port,binutils,BINUTILS))
$(eval $(call port,bash,BASH,_))
$(eval $(call port,tcc,TCC))
$(eval $(call port,lua,LUA))
$(eval $(call port,shadow,SHADOW))

# Begins and ends the commands of a port
define begin
	@echo "  PORT      $(patsubst .%,%,$(@F))"
	@rm -rf $(DEST) $(BUILD)/logs/$(patsubst .%,%,$(@F)).log
	@mkdir -p $(DEST)/bin $(BUILD)/logs
endef

define end
	@rm -rf $(DEST)/usr/share $(DEST)/usr/man
	@touch $@
endef

# C library -------------------------------------------------------------------------------

# The compiler of this machine, with the headers and libraries of musl instead of its own
MUSL_CC = $(BUILD)/musl-cc
CC_DONE = $(BUILD)/ports/.musl
STATIC = -static -fno-pie -no-pie

$(BUILD)/ports/.musl:
	$(begin)
	@cd $(SRC) && CFLAGS=-O2 ./configure --prefix=/usr --syslibdir=/lib --disable-gcc-wrapper $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@$(MAKE) -C $(SRC) install DESTDIR=$(DEST) $(LOG)
	@# /lib is a link to /usr/lib in the image
	@rm -rf $(DEST)/lib
	@ln -s libc.so $(DEST)/usr/lib/ld-musl-x86_64.so.1
	@strip --strip-debug $(DEST)/usr/lib/libc.so $(DEST)/usr/lib/libc.a
	@sh $(SRC)/tools/musl-gcc.specs.sh $(DEST)/usr/include $(DEST)/usr/lib /lib/ld-musl-x86_64.so.1 >$(BUILD)/musl.specs
	@# musl has no headers for the interfaces of Linux, so those of this machine are used
	@rm -rf $(BUILD)/linux-headers
	@mkdir -p $(BUILD)/linux-headers
	@ln -s /usr/include/linux /usr/include/asm-generic $(BUILD)/linux-headers
	@for dir in /usr/include/asm /usr/include/x86_64-linux-gnu/asm; do \
		[ ! -e $$dir ] || ln -sfn $$dir $(BUILD)/linux-headers/asm; done
	@printf '#!/bin/sh\nexec gcc -specs=%s "$$@" -idirafter %s\n' $(BUILD)/musl.specs $(BUILD)/linux-headers >$(MUSL_CC)
	@chmod 755 $(MUSL_CC)
	$(end)

# Programs --------------------------------------------------------------------------------

DIRS = --prefix=/usr --bindir=/bin --sbindir=/bin

$(filter-out $(CC_DONE),$(PORTS_DONE)): $(CC_DONE)

# All in one program, with links to it
$(BUILD)/ports/.coreutils:
	$(begin)
	@cd $(SRC) && FORCE_UNSAFE_CONFIGURE=1 CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" LDFLAGS="$(STATIC)" \
		./configure $(DIRS) --disable-nls --enable-single-binary=symlinks \
		--enable-no-install-program=stdbuf $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@$(MAKE) -C $(SRC) install-exec DESTDIR=$(DEST) $(LOG)
	@strip $(DEST)/bin/coreutils
	$(end)

$(BUILD)/ports/.binutils:
	$(begin)
	@mkdir -p $(SRC)/build
	@cd $(SRC)/build && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" LDFLAGS="$(STATIC)" MAKEINFO=true \
		../configure $(DIRS) --build=x86_64-linux-musl --disable-nls --disable-werror --disable-plugins \
		--disable-gprof --disable-gprofng --without-zstd --disable-shared $(LOG)
	@# libtool needs its own word for static programs, which the configure scripts do not know
	@$(MAKE) -C $(SRC)/build configure-host $(LOG)
	@$(MAKE) -C $(SRC)/build MAKEINFO=true LDFLAGS=-all-static $(LOG)
	@$(MAKE) -C $(SRC)/build install-strip MAKEINFO=true DESTDIR=$(DEST) $(LOG)
	@rm -rf $(DEST)/usr/x86_64-linux-musl/bin $(DEST)/usr/include $(DEST)/usr/lib
	$(end)

$(BUILD)/ports/.bash:
	$(begin)
	@# Settings for all interactive shells, as in most distributions
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS='-O2 $(STATIC) -DSYS_BASHRC="\"/etc/bash.bashrc\""' \
		LDFLAGS="$(STATIC)" CC_FOR_BUILD=gcc \
		./configure $(DIRS) --disable-nls --enable-static-link --without-bash-malloc --without-curses $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@cp $(SRC)/bash $(DEST)/bin/bash
	@strip $(DEST)/bin/bash
	@ln -s bash $(DEST)/bin/sh
	$(end)

# Uses the shared C library, as `tcc -run` looks up its functions while it runs. The
# build runs some of its programs here, where there is no musl, so these are different.
$(BUILD)/ports/.tcc:
	$(begin)
	@cd $(SRC) && ./configure --prefix=/usr --bindir=/bin --cc=$(MUSL_CC) --extra-cflags=-O2 --config-musl \
		--config-bcheck=no --config-backtrace=no --sysincludepaths={B}/include:/usr/include \
		--libpaths={B}:/usr/lib --crtprefix=/usr/lib --elfinterp=/lib/ld-musl-x86_64.so.1 $(LOG)
	@$(MAKE) -C $(SRC) c2str.exe CC=gcc $(LOG)
	@$(MAKE) -C $(SRC) tcc libtcc1.a libtcc1-usegcc=yes LDFLAGS=-static $(LOG)
	@rm $(SRC)/tcc
	@$(MAKE) -C $(SRC) tcc $(LOG)
	@$(MAKE) -C $(SRC) install libtcc1-usegcc=yes DESTDIR=$(DEST) $(LOG)
	@strip $(DEST)/bin/tcc
	@ln -s tcc $(DEST)/bin/cc
	$(end)

# Also with the shared library, so that it can load modules written in C
$(BUILD)/ports/.lua:
	$(begin)
	@$(MAKE) -C $(SRC)/src all CC=$(MUSL_CC) SYSCFLAGS=-DLUA_USE_LINUX SYSLIBS="-Wl,-E" $(LOG)
	@$(MAKE) -C $(SRC) install INSTALL_TOP=$(DEST)/usr INSTALL_BIN=$(DEST)/bin $(LOG)
	@strip $(DEST)/bin/lua $(DEST)/bin/luac
	$(end)

# Users and groups: useradd, passwd, su, login and so on
$(BUILD)/ports/.shadow:
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" LDFLAGS="$(STATIC)" \
		./configure $(DIRS) --sysconfdir=/etc --disable-nls --disable-shared --disable-logind --disable-syslog \
		--disable-subordinate-ids --without-libpam --without-selinux --without-acl --without-audit \
		--without-btrfs --without-libbsd --without-nscd --without-sssd --without-tcb --with-su $(LOG)
	@$(MAKE) -C $(SRC) LDFLAGS=-all-static $(LOG)
	@$(MAKE) -C $(SRC)/src install DESTDIR=$(DEST) $(LOG)
	@# All programs are in /bin here, and the settings in target/etc
	@mv $(DEST)/usr/bin/* $(DEST)/usr/sbin/* $(DEST)/bin/
	@rm -rf $(DEST)/etc $(DEST)/usr
	@strip $(DEST)/bin/*
	$(end)
