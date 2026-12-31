# Ports: programs of others, built from source against musl for the root filesystem
#
# Each one is installed into build/ports/<name>, which is then copied into the image.
# The last ones have their rules in x11.mk, firefox.mk and firmware.mk.
# To add one: its version, URL and checksum, its name in PORTS, and a rule like below.

PORTS = musl coreutils binutils bash tcc lua shadow util-linux e2fsprogs dosfstools exfatprogs pciutils htop \
	nano tmux curl git limine sudo openssh rsync strace make tree jq ncdu nnn iperf3 fastfetch cmatrix \
	alsa-utils xlibs mesa xorg xterm dejavu icewm firefox nvidia-firmware
PORTS_DONE = $(foreach port,$(PORTS),$(BUILD)/ports/.$(port))

# Only for building the others: these do not get into the image
LIBS = ncurses libevent
LIBS_DONE = $(foreach lib,$(LIBS),$(BUILD)/ports/.$(lib))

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

UTIL_LINUX_VERSION = 2.42.4
UTIL_LINUX_URL = https://www.kernel.org/pub/linux/utils/util-linux/v2.42/util-linux-$(UTIL_LINUX_VERSION).tar.xz
UTIL_LINUX_SHA256 = fbd62a100ab7bb8746ba0661255c3c48185b1e9021507c624da01fbc696330ec

E2FSPROGS_VERSION = 1.47.4
E2FSPROGS_URL = https://www.kernel.org/pub/linux/kernel/people/tytso/e2fsprogs/v$(E2FSPROGS_VERSION)/e2fsprogs-$(E2FSPROGS_VERSION).tar.xz
E2FSPROGS_SHA256 = fd5bf388cbdbe006a3d3b318d983b2948382440acc85a87f1e7d108653e8db0b

DOSFSTOOLS_VERSION = 4.2
DOSFSTOOLS_URL = https://github.com/dosfstools/dosfstools/releases/download/v$(DOSFSTOOLS_VERSION)/dosfstools-$(DOSFSTOOLS_VERSION).tar.gz
DOSFSTOOLS_SHA256 = 64926eebf90092dca21b14259a5301b7b98e7b1943e8a201c7d726084809b527

EXFATPROGS_VERSION = 1.4.5
EXFATPROGS_URL = https://github.com/exfatprogs/exfatprogs/releases/download/$(EXFATPROGS_VERSION)/exfatprogs-$(EXFATPROGS_VERSION).tar.xz
EXFATPROGS_SHA256 = 68464a07d90e9fda5475df68800b88eac2bc76076d157fd13cd8d936e0c369b0

PCIUTILS_VERSION = 3.15.0
PCIUTILS_URL = https://www.kernel.org/pub/software/utils/pciutils/pciutils-$(PCIUTILS_VERSION).tar.xz
PCIUTILS_SHA256 = c02940f430841ecf158d5d9a50007afc4d5353c8678a2455003ca0b2c4e9f5ff

HTOP_VERSION = 3.5.3
HTOP_URL = https://github.com/htop-dev/htop/releases/download/$(HTOP_VERSION)/htop-$(HTOP_VERSION).tar.xz
HTOP_SHA256 = a8b164386494cb85bb255a415a3f5f80afe7a0c4491da5d113b3a0f951087e65

NCURSES_VERSION = 6.6
NCURSES_URL = https://ftp.gnu.org/gnu/ncurses/ncurses-$(NCURSES_VERSION).tar.gz
NCURSES_SHA256 = 355b4cbbed880b0381a04c46617b7656e362585d52e9cf84a67e2009b749ff11

LIBEVENT_VERSION = 2.1.13
LIBEVENT_URL = https://github.com/libevent/libevent/releases/download/release-$(LIBEVENT_VERSION)-stable/libevent-$(LIBEVENT_VERSION)-stable.tar.gz
LIBEVENT_SHA256 = f7e9383b8c0baa81b687e5b5eecc01beefaf1b19b64151d95ed61647fe7a315c

# For sound. The library is only needed to build the programs.
ALSA_LIB_VERSION = 1.2.16.1
ALSA_LIB_URL = https://www.alsa-project.org/files/pub/lib/alsa-lib-$(ALSA_LIB_VERSION).tar.bz2
ALSA_LIB_SHA256 = f740db7f488255944ffd4428416ee3390a96742856916433df468c281436480e

ALSA_UTILS_VERSION = 1.2.16
ALSA_UTILS_URL = https://www.alsa-project.org/files/pub/utils/alsa-utils-$(ALSA_UTILS_VERSION).tar.bz2
ALSA_UTILS_SHA256 = 092399d5e8749a1d5e188e393157521cec4b75693b60ebb79bbce728cff2232c

NANO_VERSION = 9.4
NANO_URL = https://ftp.gnu.org/gnu/nano/nano-$(NANO_VERSION).tar.xz
NANO_SHA256 = f3b688f50d7458cd6cfcea1200a8dad7405fe92da7036200eb7ecf42480c99be

TMUX_VERSION = 3.8a
TMUX_URL = https://github.com/tmux/tmux/releases/download/$(TMUX_VERSION)/tmux-$(TMUX_VERSION).tar.gz
TMUX_SHA256 = fabf29af2d69e2760f3d07aed912f281907290a25ec4459e31e4b8cff154d0c9

CURL_VERSION = 8.24.0
CURL_URL = https://curl.se/download/curl-$(CURL_VERSION).tar.xz
CURL_SHA256 = fc2186817a3966cc99567da5d7284bcd5ed0538d654a634f666ebeeeebe4b174

# Encryption for curl. 3.6 is the branch that gets fixes for a long time.
MBEDTLS_VERSION = 3.6.8
MBEDTLS_URL = https://github.com/Mbed-TLS/mbedtls/releases/download/mbedtls-$(MBEDTLS_VERSION)/mbedtls-$(MBEDTLS_VERSION).tar.bz2
MBEDTLS_SHA256 = bc54b818e87f49c0b3281dd85d24adaede0e63b4e822e3fbd49c005a38b9595b

# Whom curl trusts: the list of Mozilla
CACERT_VERSION = 2026-12-03
CACERT_URL = https://curl.se/ca/cacert-$(CACERT_VERSION).pem
CACERT_SHA256 = e356a5219f234da64b8589947e3a6f1ed9fc0906358c8d354d804bf3c0ff2f12
CACERT = downloads/cacert-$(CACERT_VERSION).pem

# The same version as in iso/
GIT_VERSION = 2.56.1
GIT_URL = https://www.kernel.org/pub/software/scm/git/git-$(GIT_VERSION).tar.xz
GIT_SHA256 = f0b0bf89264b9bd2e1c640363e7529643989da76281600473c50745cd34a607f

LIMINE_VERSION = 10.6.6
LIMINE_URL = https://github.com/limine-bootloader/limine/archive/refs/tags/v$(LIMINE_VERSION)-binary.tar.gz
LIMINE_SHA256 = 846af38b26711e285ec84ae45804f2a31d023eb40e009a0c73bb86af3982116b

SUDO_VERSION = 1.9.17p2
SUDO_URL = https://www.sudo.ws/dist/sudo-$(SUDO_VERSION).tar.gz
SUDO_SHA256 = 4a38a1ab3adb1199257edc2a7c4a2bd714665eb605b04368843b06dada2cfcfb

OPENSSH_VERSION = 10.7p2
OPENSSH_URL = https://cdn.openbsd.org/pub/OpenBSD/OpenSSH/portable/openssh-$(OPENSSH_VERSION).tar.gz
OPENSSH_SHA256 = 16f91007ae0b9730bafaa2d5f2ecf085e03e815d2c4283c325b4bfbb20d12460

RSYNC_VERSION = 3.5.3
RSYNC_URL = https://download.samba.org/pub/rsync/src/rsync-$(RSYNC_VERSION).tar.gz
RSYNC_SHA256 = 5e7bf581746e89bceb8f07ee0737e8e507ce8502a939354a24da1411c4dc8446

STRACE_VERSION = 7.4
STRACE_URL = https://github.com/strace/strace/releases/download/v$(STRACE_VERSION)/strace-$(STRACE_VERSION).tar.xz
STRACE_SHA256 = 0f25f761009ddf1da342570ee30ebcda48306a30a88c3689aa99f7ee8f4ec2b4

# make has a variable with the name that this would get
GNU_MAKE_VERSION = 4.4.1
GNU_MAKE_URL = https://ftp.gnu.org/gnu/make/make-$(GNU_MAKE_VERSION).tar.gz
GNU_MAKE_SHA256 = dd16fb1d67bfab79a72f5e8390735c49e3e8e70b4945a15ab1f81ddb78658fb3

TREE_VERSION = 2.3.2
TREE_URL = https://github.com/Old-Man-Programmer/tree/archive/refs/tags/$(TREE_VERSION).tar.gz
TREE_SHA256 = 22cf32e84e3eb508d97a9e991c2c3cc006b9dcf4afed201d96311c5c57d08fcf

JQ_VERSION = 1.8.2
JQ_URL = https://github.com/jqlang/jq/releases/download/jq-$(JQ_VERSION)/jq-$(JQ_VERSION).tar.gz
JQ_SHA256 = 71b8d6e8f5fe81f6c6d0d110e3892251f6ce76ed095abd315e26e6e1193af3af

NCDU_VERSION = 1.22
NCDU_URL = https://dev.yorhel.nl/download/ncdu-$(NCDU_VERSION).tar.gz
NCDU_SHA256 = 0ad6c096dc04d5120581104760c01b8f4e97d4191d6c9ef79654fa3c691a176b

NNN_VERSION = 5.3
NNN_URL = https://github.com/jarun/nnn/archive/refs/tags/v$(NNN_VERSION).tar.gz
NNN_SHA256 = 79ee69f3ced7c0778d207df76b4d4d680636975ccda002eeb19d0917fcba3d36

IPERF3_VERSION = 3.22.2
IPERF3_URL = https://github.com/esnet/iperf/releases/download/$(IPERF3_VERSION)/iperf-$(IPERF3_VERSION).tar.gz
IPERF3_SHA256 = b9c1cc6c7e16152e0fff7921bd3a88d9d242c4670edf4df6ef815e89d9b260a4

FASTFETCH_VERSION = 2.73.1
FASTFETCH_URL = https://github.com/fastfetch-cli/fastfetch/archive/refs/tags/$(FASTFETCH_VERSION).tar.gz
FASTFETCH_SHA256 = 56c00419319b5d5ea33c927da7977c08fcbf52e4a330d83cbd146d653482d71e

CMATRIX_VERSION = 2.0
CMATRIX_URL = https://github.com/abishekvashok/cmatrix/archive/refs/tags/v$(CMATRIX_VERSION).tar.gz
CMATRIX_SHA256 = ad93ba39acd383696ab6a9ebbed1259ecf2d3cf9f49d6b97038c66f80749e99a

# Not needed any more, but scripts may still ask for it. It adds links for the programs that no
# other package has. The same binary as in the tests of the kernel.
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

$(CACERT):
	$(call download,$@,$(CACERT_URL),$(CACERT_SHA256))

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
$(eval $(call port,util-linux,UTIL_LINUX))
$(eval $(call port,e2fsprogs,E2FSPROGS))
$(eval $(call port,dosfstools,DOSFSTOOLS))
$(eval $(call port,exfatprogs,EXFATPROGS))
$(eval $(call port,pciutils,PCIUTILS))
$(eval $(call port,htop,HTOP))
$(eval $(call port,ncurses,NCURSES))
$(eval $(call port,libevent,LIBEVENT))
$(eval $(call port,nano,NANO))
$(eval $(call port,tmux,TMUX))
$(eval $(call port,mbedtls,MBEDTLS))
$(eval $(call port,curl,CURL))
$(eval $(call port,git,GIT))
$(eval $(call port,limine,LIMINE))
$(eval $(call port,sudo,SUDO))
$(eval $(call port,openssh,OPENSSH))
$(eval $(call port,rsync,RSYNC))
$(eval $(call port,strace,STRACE))
$(eval $(call port,make,GNU_MAKE))
$(eval $(call port,tree,TREE))
$(eval $(call port,jq,JQ))
$(eval $(call port,ncdu,NCDU))
$(eval $(call port,nnn,NNN))
$(eval $(call port,iperf3,IPERF3))
$(eval $(call port,fastfetch,FASTFETCH))
$(eval $(call port,cmatrix,CMATRIX))
$(eval $(call port,alsa-lib,ALSA_LIB))
$(eval $(call port,alsa-utils,ALSA_UTILS))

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

$(filter-out $(CC_DONE),$(PORTS_DONE)) $(LIBS_DONE): $(CC_DONE)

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

# Full-screen programs. The descriptions of the usual terminals are part of the library, so
# that it needs no files.
NCURSES = $(BUILD)/ports/ncurses/usr

$(BUILD)/ports/.ncurses:
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" \
		./configure --prefix=/usr --enable-widec \
		--without-shared --without-cxx --without-cxx-binding --without-ada --without-progs --without-tests \
		--without-manpages --without-debug --disable-db-install --with-default-terminfo-dir=/etc/terminfo \
		--with-fallbacks=linux,vt100,vt102,vt220,ansi,screen,screen-256color,xterm,xterm-256color $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@$(MAKE) -C $(SRC) install.libs install.includes DESTDIR=$(DEST) $(LOG)
	@# tmux asks for it by this name
	@ln -s libncursesw.a $(DEST)/usr/lib/libncurses.a
	$(end)

# They must not find the ncurses of this machine
CURSES_FLAGS = PKG_CONFIG=false CPPFLAGS="-I$(NCURSES)/include -I$(NCURSES)/include/ncursesw" LDFLAGS="$(STATIC) -L$(NCURSES)/lib"

# All that make sense here. login, su and what else is about users belong to shadow.
UTIL_LINUX_PROGRAMS = lsblk findmnt blkid lscpu lsirq blockdev wipefs partx fdisk sfdisk cfdisk mkfs fsck column prlimit \
	uuidgen agetty blkdiscard cal chrt dmesg eject fallocate findfs flock fsfreeze fstrim getopt hardlink hexdump hwclock \
	ionice ipcmk ipcrm ipcs kill last logger look losetup lslocks lsmem lsns mesg mkswap more mount mountpoint nsenter \
	pivot_root rename renice rev rtcwake script scriptreplay setarch setsid setterm sulogin swaplabel swapoff \
	swapon switch_root taskset umount unshare wall whereis
BLKID = $(BUILD)/blkid

$(BUILD)/ports/.util-linux: $(LIBS_DONE)
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" $(CURSES_FLAGS) \
		./configure $(DIRS) --disable-shared --disable-nls --without-python --without-udev --without-systemd \
		--without-readline --without-tinfo --without-cap-ng $(LOG)
	@$(MAKE) -C $(SRC) LDFLAGS="-all-static -L$(NCURSES)/lib" $(UTIL_LINUX_PROGRAMS) mcookie $(LOG)
	@cp $(addprefix $(SRC)/,$(UTIL_LINUX_PROGRAMS)) $(DEST)/bin/
	@for name in linux32 linux64 x86_64 i386; do ln -s setarch $(DEST)/bin/$$name; done
	@# For exfatprogs, and mcookie for xorg
	@rm -rf $(BLKID)
	@mkdir -p $(BLKID)/include/blkid
	@cp $(SRC)/.libs/libblkid.a $(SRC)/mcookie $(BLKID)/
	@cp $(SRC)/libblkid/src/blkid.h $(BLKID)/include/blkid/
	@strip $(DEST)/bin/*
	$(end)

# ext2, ext3 and ext4: mkfs.ext4, e2fsck, tune2fs and so on
$(BUILD)/ports/.e2fsprogs:
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" LDFLAGS="$(STATIC)" \
		./configure $(DIRS) --sysconfdir=/etc --disable-nls --disable-fuse2fs --disable-uuidd --disable-e2initrd-helper \
		--without-libarchive --with-udev-rules-dir=no --with-crond-dir=no --with-systemd-unit-dir=no $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@$(MAKE) -C $(SRC) install DESTDIR=$(DEST) $(LOG)
	@# Some are in util-linux, too, the scripts are for LVM, and Nucleus cannot do what the last ones need
	@cd $(DEST)/bin && rm -f blkid findfs fsck uuidgen compile_et mk_cmds e2scrub e2scrub_all \
		filefrag e4defrag e4crypt
	@rm -rf $(DEST)/usr $(DEST)/etc/e2scrub.conf
	@strip $(DEST)/bin/* 2>/dev/null || true
	$(end)

$(BUILD)/ports/.dosfstools:
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" LDFLAGS="$(STATIC)" \
		./configure $(DIRS) --enable-compat-symlinks --without-iconv $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@$(MAKE) -C $(SRC) install-strip DESTDIR=$(DEST) $(LOG)
	$(end)

$(BUILD)/ports/.exfatprogs: $(BUILD)/ports/.util-linux
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" CPPFLAGS=-I$(BLKID)/include LDFLAGS="$(STATIC) -L$(BLKID)" \
		./configure $(DIRS) $(LOG)
	@$(MAKE) -C $(SRC) LDFLAGS="-all-static -L$(BLKID)" $(LOG)
	@$(MAKE) -C $(SRC) install-strip LDFLAGS="-all-static -L$(BLKID)" DESTDIR=$(DEST) $(LOG)
	@rm -f $(DEST)/bin/exfat-uctbl2bin*
	$(end)

# With the names of all devices, in a file that lspci looks for
PCIUTILS_FLAGS = CC=$(MUSL_CC) OPT="-O2 $(STATIC)" LDFLAGS="$(STATIC)" HOST=x86_64-linux PREFIX=/usr SBINDIR=/bin \
	LSPCIDIR=/bin IDSDIR=/usr/lib/hwdata SHARED=no ZLIB=no DNS=no LIBKMOD=no HWDB=no

$(BUILD)/ports/.pciutils:
	$(begin)
	@$(MAKE) -C $(SRC) $(PCIUTILS_FLAGS) lspci setpci pci.ids $(LOG)
	@mkdir -p $(DEST)/usr/lib/hwdata
	@cp $(SRC)/lspci $(SRC)/setpci $(DEST)/bin/
	@cp $(SRC)/pci.ids $(DEST)/usr/lib/hwdata/
	@strip $(DEST)/bin/*
	$(end)

$(BUILD)/ports/.htop: $(LIBS_DONE)
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" $(CURSES_FLAGS) \
		./configure $(DIRS) --sysconfdir=/etc --enable-static --enable-unicode --disable-hwloc --disable-sensors \
		--disable-capabilities --disable-delayacct $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@$(MAKE) -C $(SRC) install-strip DESTDIR=$(DEST) $(LOG)
	$(end)

$(BUILD)/ports/.nano: $(LIBS_DONE)
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" $(CURSES_FLAGS) \
		./configure $(DIRS) --sysconfdir=/etc --disable-nls --enable-utf8 --disable-libmagic $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@$(MAKE) -C $(SRC) install-strip DESTDIR=$(DEST) $(LOG)
	$(end)

# Several shells on one screen
$(BUILD)/ports/.libevent:
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" LDFLAGS="$(STATIC)" ./configure --prefix=/usr --disable-shared \
		--disable-openssl --disable-samples --disable-libevent-regress --disable-debug-mode $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@$(MAKE) -C $(SRC) install DESTDIR=$(DEST) $(LOG)
	$(end)

LIBEVENT = $(BUILD)/ports/libevent/usr

$(BUILD)/ports/.tmux: $(LIBS_DONE)
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" PKG_CONFIG=false \
		CPPFLAGS="-I$(NCURSES)/include -I$(NCURSES)/include/ncursesw -I$(LIBEVENT)/include" \
		LDFLAGS="$(STATIC) -L$(NCURSES)/lib -L$(LIBEVENT)/lib" \
		./configure $(DIRS) --sysconfdir=/etc --enable-static --disable-utf8proc $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@$(MAKE) -C $(SRC) install DESTDIR=$(DEST) $(LOG)
	@strip $(DEST)/bin/tmux
	$(end)

# Downloads over HTTPS. BusyBox has a wget, but that cannot talk to all servers, and does not
# check who they are.
MBEDTLS = $(BUILD)/ports/mbedtls/usr

$(BUILD)/ports/.mbedtls: $(CC_DONE)
	$(begin)
	@$(MAKE) -C $(SRC) lib CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" $(LOG)
	@mkdir -p $(DEST)/usr/lib
	@cp -R $(SRC)/include $(DEST)/usr/
	@cp $(SRC)/library/*.a $(DEST)/usr/lib/
	$(end)

$(BUILD)/ports/.curl: $(BUILD)/ports/.mbedtls $(CACERT)
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" LDFLAGS="$(STATIC)" PKG_CONFIG=false \
		./configure $(DIRS) --disable-shared --with-mbedtls=$(MBEDTLS) --with-ca-bundle=/etc/ssl/cert.pem \
		--without-ca-path --without-zlib --without-brotli --without-zstd --without-libpsl --without-libidn2 \
		--without-nghttp2 --without-libssh2 --disable-ldap --disable-manual --disable-docs $(LOG)
	@$(MAKE) -C $(SRC) LDFLAGS="-all-static -L$(MBEDTLS)/lib" $(LOG)
	@cp $(SRC)/src/curl $(DEST)/bin/
	@strip $(DEST)/bin/curl
	@mkdir -p $(DEST)/etc/ssl
	@cp $(CACERT) $(DEST)/etc/ssl/cert.pem
	$(end)

# With libcurl from above for https://, and its own copy of zlib. The parts that need Perl or
# Python are left out, such as git-send-email, git-svn and gitk.
GIT_ZLIB = $(BUILD)/src/git/own-zlib
GIT_FLAGS = CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC) -I$(GIT_ZLIB)" LDFLAGS="$(STATIC) -L$(GIT_ZLIB)" prefix=/usr bindir=/bin \
	gitexecdir=/usr/lib/git-core template_dir=/usr/lib/git-core/templates sysconfdir=/etc \
	CURL_CONFIG=false CURL_CFLAGS="-DCURL_STATICLIB -I$(BUILD)/src/curl/include" \
	CURL_LDFLAGS="-L$(BUILD)/src/curl/lib/.libs -lcurl -L$(MBEDTLS)/lib -lmbedtls -lmbedx509 -lmbedcrypto" \
	NO_OPENSSL=1 NO_EXPAT=1 NO_GETTEXT=1 NO_PERL=1 NO_PYTHON=1 NO_TCLTK=1 NO_RUST=1 NO_REGEX=NeedsStartEnd \
	INSTALL_SYMLINKS=1 SKIP_DASHED_BUILT_INS=1 SHELL_PATH=/bin/sh DEFAULT_PAGER=less DEFAULT_EDITOR=nano

$(BUILD)/ports/.git: $(BUILD)/ports/.curl $(BUILD)/src/zlib/.unpacked
	$(begin)
	@rm -rf $(GIT_ZLIB) && cp -r $(BUILD)/src/zlib $(GIT_ZLIB)
	@cd $(GIT_ZLIB) && { [ ! -e Makefile ] || $(MAKE) distclean; } $(LOG)
	@cd $(GIT_ZLIB) && CC=$(MUSL_CC) CFLAGS="-O2 -fno-pie" ./configure --static $(LOG)
	@$(MAKE) -C $(GIT_ZLIB) libz.a $(LOG)
	@$(MAKE) -C $(SRC) $(GIT_FLAGS) $(LOG)
	@$(MAKE) -C $(SRC) $(GIT_FLAGS) DESTDIR=$(DEST) install $(LOG)
	@# Servers, what sends patches by mail, and what only huge repositories need
	@cd $(DEST)/usr/lib/git-core && rm -f git-shell git-cvsserver git-http-backend git-http-fetch git-imap-send git-daemon git-instaweb scalar
	@rm -f $(DEST)/bin/git-shell $(DEST)/bin/scalar
	@# Only say that Perl or Python is missing
	@grep -rlE "built without support|NO_(PERL|PYTHON)" $(DEST) --include='git-*' | xargs rm -f
	@find $(DEST) -type f -perm -100 -size +100k -exec strip {} +
	$(end)

# The bootloader for installed systems, as it comes from its authors, and the program that
# writes it to the disk for PCs without UEFI
$(BUILD)/ports/.limine:
	$(begin)
	@$(MUSL_CC) -std=c99 -O2 $(STATIC) -o $(DEST)/bin/limine $(SRC)/limine.c $(LOG)
	@strip $(DEST)/bin/limine
	@mkdir -p $(DEST)/usr/lib/limine
	@cp $(SRC)/BOOTX64.EFI $(SRC)/limine-bios.sys $(DEST)/usr/lib/limine/
	$(end)

# Lets users run programs as root. The settings are in packages/sudo/etc.
$(BUILD)/ports/.sudo:
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" LDFLAGS="$(STATIC)" PKG_CONFIG=false \
		./configure $(DIRS) --sysconfdir=/etc --libexecdir=/usr/lib --with-rundir=/run/sudo --with-vardir=/var/lib/sudo \
		--disable-shared --enable-static-sudoers --disable-intercept --without-noexec --disable-log-server \
		--disable-log-client --disable-nls --disable-openssl --disable-zlib --without-pam --without-sendmail \
		--with-logging=file --with-logpath=/var/log/sudo.log --with-editor=/bin/nano:/bin/vi --with-env-editor $(LOG)
	@$(MAKE) -C $(SRC) SUDO_LDFLAGS="-all-static" LDFLAGS="-all-static" $(LOG)
	@cp $(SRC)/src/sudo $(SRC)/plugins/sudoers/visudo $(DEST)/bin/
	@ln -s sudo $(DEST)/bin/sudoedit
	@strip $(DEST)/bin/sudo $(DEST)/bin/visudo
	@chmod 4755 $(DEST)/bin/sudo
	$(end)

# Without OpenSSL it only has the modern keys and ciphers, which every current server knows.
# The kernel has no seccomp. The part of sshd that talks to strangers still runs as nobody, in
# an empty folder.
$(BUILD)/ports/.openssh:
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" LDFLAGS="$(STATIC)" PKG_CONFIG=false \
		./configure $(DIRS) --sysconfdir=/etc/ssh --libexecdir=/usr/lib/ssh --without-openssl --without-zlib \
		--without-pie --with-sandbox=no --with-privsep-user=nobody --with-privsep-path=/var/empty \
		--with-pid-dir=/run --with-default-path=/bin --with-superuser-path=/bin --with-xauth=/bin/xauth \
		--disable-pkcs11 --disable-security-key --disable-lastlog --disable-utmp --disable-utmpx --disable-wtmp \
		--disable-wtmpx --disable-libutil $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@$(MAKE) -C $(SRC) install-nokeys DESTDIR=$(DEST) $(LOG)
	@chmod 755 $(DEST)/var/empty
	@# For keys and methods that need OpenSSL, or devices that the kernel does not know
	@rm -f $(DEST)/etc/ssh/moduli $(DEST)/usr/lib/ssh/ssh-keysign $(DEST)/usr/lib/ssh/ssh-pkcs11-helper \
		$(DEST)/usr/lib/ssh/ssh-sk-helper
	$(end)

$(BUILD)/ports/.rsync:
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" LDFLAGS="$(STATIC)" PKG_CONFIG=false \
		./configure $(DIRS) --sysconfdir=/etc --disable-openssl --disable-xxhash --disable-zstd --disable-lz4 --disable-idn \
		--disable-md2man --disable-iconv --disable-iconv-open --disable-acl-support --disable-xattr-support \
		--with-included-popt --with-included-zlib $(LOG)
	@$(MAKE) -C $(SRC) rsync $(LOG)
	@cp $(SRC)/rsync $(DEST)/bin/
	@strip $(DEST)/bin/rsync
	$(end)

$(BUILD)/ports/.strace:
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" LDFLAGS="$(STATIC)" PKG_CONFIG=false \
		./configure $(DIRS) --enable-bundled=yes --enable-mpers=no --disable-gcc-Werror --without-libdw --without-libunwind \
		--without-libselinux $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@cp $(SRC)/src/strace $(DEST)/bin/
	@strip $(DEST)/bin/strace
	$(end)

$(BUILD)/ports/.make:
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 -std=gnu17 $(STATIC)" LDFLAGS="$(STATIC)" PKG_CONFIG=false \
		./configure $(DIRS) --disable-nls --disable-load --without-guile $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@cp $(SRC)/make $(DEST)/bin/
	@strip $(DEST)/bin/make
	$(end)

$(BUILD)/ports/.tree:
	$(begin)
	@$(MAKE) -C $(SRC) tree CC=$(MUSL_CC) CFLAGS="-O2 -std=c11 $(STATIC)" LDFLAGS="$(STATIC)" $(LOG)
	@cp $(SRC)/tree $(DEST)/bin/
	@strip $(DEST)/bin/tree
	$(end)

$(BUILD)/ports/.jq:
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" LDFLAGS="$(STATIC)" \
		./configure $(DIRS) --disable-shared --enable-all-static --disable-docs --with-oniguruma=builtin $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@cp $(SRC)/jq $(DEST)/bin/
	@strip $(DEST)/bin/jq
	$(end)

$(BUILD)/ports/.ncdu: $(LIBS_DONE)
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" $(CURSES_FLAGS) PKG_CONFIG=true \
		NCURSES_CFLAGS=-I$(NCURSES)/include/ncursesw NCURSES_LIBS=-lncursesw ./configure $(DIRS) $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@cp $(SRC)/ncdu $(DEST)/bin/
	@strip $(DEST)/bin/ncdu
	$(end)

ALSA = $(BUILD)/ports/alsa-lib/usr

$(BUILD)/ports/.alsa-lib: $(CC_DONE)
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" ./configure $(DIRS) --disable-shared --enable-static \
		--with-configdir=/usr/share/alsa --with-libdl=no --disable-python --disable-topology --disable-ucm $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@$(MAKE) -C $(SRC) install DESTDIR=$(DEST) $(LOG)
	@touch $@

$(BUILD)/ports/.alsa-utils: $(BUILD)/ports/.alsa-lib $(LIBS_DONE)
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" PKG_CONFIG=true \
		CPPFLAGS="-I$(ALSA)/include -I$(NCURSES)/include -I$(NCURSES)/include/ncursesw" \
		LDFLAGS="$(STATIC) -L$(ALSA)/lib -L$(NCURSES)/lib" \
		CURSES_CFLAGS="-DENABLE_WIDE" CURSES_LIBS="-lncursesw" ncursesw_CFLAGS=" " ncursesw_LIBS="-lncursesw" LIBS="-lncursesw" \
		./configure $(DIRS) --disable-nls --with-curses=ncursesw --disable-alsaconf --disable-xmlto --disable-rst2man \
		--disable-bat --disable-alsatest --disable-alsaucm --disable-topology $(LOG)
	@$(MAKE) -C $(SRC) LDFLAGS="-all-static -L$(ALSA)/lib -L$(NCURSES)/lib" $(LOG)
	@for program in aplay/aplay amixer/amixer alsamixer/alsamixer speaker-test/speaker-test; do \
		cp $(SRC)/$$program $(DEST)/bin/ && strip $(DEST)/bin/$${program##*/} || exit 1; done
	@ln -s aplay $(DEST)/bin/arecord
	$(end)
	@# The settings of the library
	@mkdir -p $(DEST)/usr/share
	@cp -R $(ALSA)/share/alsa $(DEST)/usr/share/

$(BUILD)/ports/.nnn: $(LIBS_DONE)
	$(begin)
	@# musl does not have this header, and nnn does not use it
	@sed -i '/include <fts.h>/d' $(SRC)/src/nnn.c
	@# The kernel has no inotify, so nnn does not see changes by itself. Ctrl+L looks for them.
	@sed -i 's/^#define LINUX_INOTIFY/#undef LINUX_INOTIFY/' $(SRC)/src/nnn.c
	@$(MAKE) -C $(SRC) nnn CC=$(MUSL_CC) O_NORL=1 O_NOMOUSE= CFLAGS_OPTIMIZATION=-O2 PKG_CONFIG=false \
		CFLAGS_CURSES="-I$(NCURSES)/include -I$(NCURSES)/include/ncursesw" \
		LDLIBS_CURSES="$(STATIC) -L$(NCURSES)/lib -lncursesw" $(LOG)
	@cp $(SRC)/nnn $(DEST)/bin/
	@strip $(DEST)/bin/nnn
	$(end)

$(BUILD)/ports/.iperf3:
	$(begin)
	@cd $(SRC) && CC=$(MUSL_CC) CFLAGS="-O2 $(STATIC)" LDFLAGS="$(STATIC)" \
		./configure $(DIRS) --disable-shared --enable-static-bin --without-openssl --without-sctp $(LOG)
	@$(MAKE) -C $(SRC) $(LOG)
	@cp $(SRC)/src/iperf3 $(DEST)/bin/
	@strip $(DEST)/bin/iperf3
	$(end)

# It would load libraries for graphics cards, desktops and so on, which are not here. Its
# picture of Cytosol is in packages/fastfetch/.
FASTFETCH_WITHOUT = VULKAN WAYLAND XCB_RANDR XRANDR DRM VADRM VAX11 VDPAU GIO DCONF EET DBUS SQLITE3 RPM EGL GLX OPENCL \
	FREETYPE ELF IMAGE_LOGO ZLIB LUA LIBZFS PULSE DDCUTIL

$(BUILD)/ports/.fastfetch:
	$(begin)
	@rm -rf $(SRC)/build
	@# After it has found the best route, it would wait for an answer that has come already
	@sed -i '/stopping further processing/{n;s/break;/goto exit;/}' $(SRC)/src/common/impl/netif_linux.c
	@cmake -S $(SRC) -B $(SRC)/build -DCMAKE_C_COMPILER=$(MUSL_CC) -DCMAKE_BUILD_TYPE=Release -DIS_MUSL=ON \
		-DCMAKE_C_FLAGS="$(STATIC)" -DCMAKE_EXE_LINKER_FLAGS="$(STATIC)" -DBINARY_LINK_TYPE=static -DSET_TWEAK=OFF \
		-DBUILD_FLASHFETCH=OFF -DENABLE_LTO=OFF -DCMAKE_DISABLE_FIND_PACKAGE_PkgConfig=ON -DCMAKE_INSTALL_PREFIX=/usr \
		-DCMAKE_INSTALL_SYSCONFDIR=/etc -DCUSTOM_PCI_IDS_PATH=/usr/lib/hwdata/pci.ids \
		$(foreach option,$(FASTFETCH_WITHOUT),-DENABLE_$(option)=OFF) $(LOG)
	@$(MAKE) -C $(SRC)/build fastfetch $(LOG)
	@cp $(SRC)/build/fastfetch $(DEST)/bin/
	@strip $(DEST)/bin/fastfetch
	$(end)

# One file, so its build system is not needed
$(BUILD)/ports/.cmatrix: $(LIBS_DONE)
	$(begin)
	@touch $(SRC)/config.h
	@$(MUSL_CC) -O2 $(STATIC) -I$(SRC) -DHAVE_NCURSES_H -DHAVE_USE_DEFAULT_COLORS -DHAVE_SYS_IOCTL_H -DHAVE_UNISTD_H \
		-DHAVE_FCNTL_H -DHAVE_TERMIOS_H -DHAVE_SETLOCALE -DVERSION='"$(CMATRIX_VERSION)"' \
		-I$(NCURSES)/include -I$(NCURSES)/include/ncursesw -o $(DEST)/bin/cmatrix $(SRC)/cmatrix.c \
		-L$(NCURSES)/lib -lncursesw $(LOG)
	@strip $(DEST)/bin/cmatrix
	$(end)
