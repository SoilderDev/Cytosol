# Packages: everything in the image is one, made for bin/packs
#
# The files of a package come from its port or app, and from packages/<name>/, which has
# settings and texts that belong to it. The result is build/packages/<name>-<version>.tar.gz.

PACKAGES = base busybox nucleus docs $(PORTS) $(APPS)
PACKAGES_DONE = $(foreach package,$(PACKAGES),$(BUILD)/packages/.$(package))

# Versions of the ports are in ports.mk
CYTOSOL_VERSION = 1.9.0
VERSION_base = $(CYTOSOL_VERSION)
VERSION_docs = $(CYTOSOL_VERSION)-1
VERSION_busybox = 1.35.0-1
# Counts what was given out with the same version of the kernel, and is empty after a new one
NUCLEUS_REVISION = -2
VERSION_nucleus := $(shell awk '$$2 == "=" { v[$$1] = $$3 } END { printf "%d.%d.%d%s", v["MAJOR"], v["MINOR"], v["PATCH"], \
	v["EXTRA"] ? "-" v["EXTRA"] : "" }' kernel/Makefile)$(NUCLEUS_REVISION)
$(foreach tool,$(TOOLS),$(eval VERSION_$(tool) = $($(tool)_VERSION)))
VERSION_openrc = $(openrc_VERSION)-1
VERSION_ncurses-progs = $(NCURSES_VERSION)
VERSION_musl = $(MUSL_VERSION)
VERSION_coreutils = $(COREUTILS_VERSION)
VERSION_binutils = $(BINUTILS_VERSION)
# The number behind the version counts changes that are only here
VERSION_bash = $(BASH_VERSION_)-1
# Without the name cc, which belongs to gcc now
VERSION_tcc = 0.9.28-1
VERSION_lua = $(LUA_VERSION)
VERSION_shadow = $(SHADOW_VERSION)
VERSION_util-linux = $(UTIL_LINUX_VERSION)-1
VERSION_e2fsprogs = $(E2FSPROGS_VERSION)
VERSION_dosfstools = $(DOSFSTOOLS_VERSION)
VERSION_exfatprogs = $(EXFATPROGS_VERSION)
VERSION_pciutils = $(PCIUTILS_VERSION)
VERSION_htop = $(HTOP_VERSION)
VERSION_nano = $(NANO_VERSION)
VERSION_tmux = $(TMUX_VERSION)
VERSION_curl = $(CURL_VERSION)
VERSION_git = $(GIT_VERSION)
VERSION_limine = $(LIMINE_VERSION)-1
VERSION_sudo = $(SUDO_VERSION)
VERSION_openssh = $(OPENSSH_VERSION)-1
VERSION_rsync = $(RSYNC_VERSION)
VERSION_strace = $(STRACE_VERSION)
VERSION_make = $(GNU_MAKE_VERSION)
VERSION_tree = $(TREE_VERSION)
VERSION_jq = $(JQ_VERSION)
VERSION_ncdu = $(NCDU_VERSION)
VERSION_nnn = $(NNN_VERSION)-1
VERSION_iperf3 = $(IPERF3_VERSION)
VERSION_fastfetch = $(FASTFETCH_VERSION)
VERSION_cmatrix = $(CMATRIX_VERSION)
VERSION_alsa-lib = $(ALSA_LIB_VERSION)
VERSION_alsa-utils = $(ALSA_UTILS_VERSION)-1
VERSION_xlibs = $(XLIBS_VERSION)
VERSION_mesa = $(mesa3d_VERSION)-1
VERSION_xorg = $(xorg-server_VERSION)-2
VERSION_xterm = $(xterm_VERSION)
VERSION_dejavu = $(dejavu_VERSION)
VERSION_icewm = $(icewm_VERSION)-3

# What does not work without another package. Most programs are static and need nothing.
DEPENDS_base = bash coreutils shadow util-linux git $(TOOLS)
DEPENDS_docs = base tmux
DEPENDS_git = curl
DEPENDS_lua = musl
DEPENDS_tcc = musl
DEPENDS_rsync = openssh
DEPENDS_alsa-lib = musl
DEPENDS_alsa-utils = alsa-lib
DEPENDS_xlibs = musl
DEPENDS_mesa = xlibs
DEPENDS_xorg = xlibs mesa
DEPENDS_xterm = xlibs dejavu
DEPENDS_icewm = xorg xterm dejavu firefox
DEPENDS_firefox = xorg dejavu

STAGE = $(BUILD)/stage/$*

# Begins and ends the rule of a package. In between, its files get into $(STAGE).
define package_begin
	@rm -rf $(STAGE)
	@mkdir -p $(STAGE) $(@D)
endef

define package_end
	@[ ! -d packages/$* ] || cp -dR --preserve=mode packages/$*/. $(STAGE)
	@# Git does not store this
	@[ ! -e $(STAGE)/etc/sudoers ] || chmod 440 $(STAGE)/etc/sudoers
	@rm -f $(@D)/$*-[0-9]*.tar.gz
	@sh build_scripts/package.sh $* "$(or $(VERSION_$*),0.1.0)" "$(DEPENDS_$*)" $(STAGE) \
		$(@D)/$*-$(if $(filter $*,$(APPS)),$$(sh -c 'sed -n s/^version=//p bin/$*/manifest 2>/dev/null || echo 0.1.0'),$(VERSION_$*)).tar.gz
	@rm -rf $(STAGE)
	@touch $@
endef

$(PACKAGES_DONE): build_scripts/package.sh build_scripts/packages.mk

# Changes when an app is added or removed, as apps replace other programs of the same name
$(shell mkdir -p $(BUILD)/packages; echo "$(APPS)" | cmp -s - $(BUILD)/packages/.apps || \
	echo "$(APPS)" >$(BUILD)/packages/.apps)

# Everything in packages/<name>/ is a source of that package
# (its links can lead to files that only exist in the system)
package_files = $(shell [ ! -d packages/$(1) ] || find packages/$(1) ! -type l)

$(foreach package,$(PORTS),$(BUILD)/packages/.$(package)): $(BUILD)/packages/.%: $(BUILD)/ports/.% $(BUILD)/packages/.apps $$(call package_files,$$*)
	$(package_begin)
	@cp -dR --preserve=mode,links $(BUILD)/ports/$*/. $(STAGE)
	@rm -f $(addprefix $(STAGE)/bin/,$(APPS))
	$(package_end)

# An app can have its own manifest and more files. Otherwise it is only the program.
$(foreach package,$(APPS),$(BUILD)/packages/.$(package)): $(BUILD)/packages/.%: $(BUILD)/apps/%
	$(package_begin)
	@if [ -e bin/$*/manifest ]; then cp -R bin/$*/. $(STAGE) && cp $< $(STAGE)/$*; \
	else mkdir $(STAGE)/bin && cp $< $(STAGE)/bin/$*; fi
	$(package_end)

$(BUILD)/packages/.docs: $(BUILD)/packages/.%: $$(call package_files,$$*)
	$(package_begin)
	$(package_end)

# The directories, and the settings in target/. All programs are in /bin.
$(BUILD)/packages/.base: $(BUILD)/packages/.%: $(shell find target)
	$(package_begin)
	@mkdir -p $(addprefix $(STAGE)/,bin boot dev etc home mnt opt proc root run sys tmp usr/lib usr/share var/lib var/log var/tmp)
	@ln -s ../run $(STAGE)/var/run
	@ln -s usr/lib $(STAGE)/lib
	@ln -s bin $(STAGE)/sbin
	@ln -s ../bin $(STAGE)/usr/bin
	@ln -s ../bin $(STAGE)/usr/sbin
	@cp -dR --preserve=mode target/. $(STAGE)
	@# Git does not store these permissions
	@chmod 600 $(STAGE)/etc/shadow $(STAGE)/etc/gshadow
	@chmod 700 $(STAGE)/root
	@chmod 1777 $(STAGE)/tmp $(STAGE)/var/tmp
	$(package_end)

# With the programs that no other package has, also none of those from Alpine Linux
BUSYBOX_WITHOUT = cc crond crontab dos2unix ed hdparm lsof lsusb man nc nslookup unix2dos

$(BUILD)/packages/.busybox: $(BUILD)/packages/.%: $(BUSYBOX) $(PORTS_DONE) $(BUILD)/packages/.apps
	$(package_begin)
	@mkdir $(STAGE)/bin
	@cp $(BUSYBOX) $(STAGE)/bin/busybox
	@chmod 755 $(STAGE)/bin/busybox
	@for name in $$($(STAGE)/bin/busybox --list); do \
		case " $(APPS) $(BUSYBOX_WITHOUT) " in *" $$name "*) continue;; esac; \
		for other in $(foreach port,$(PORTS),$(BUILD)/ports/$(port)/bin packages/$(port)/bin) $(STAGE)/bin; do \
			[ ! -e $$other/$$name ] && [ ! -L $$other/$$name ] || continue 2; done; \
		ln -s busybox $(STAGE)/bin/$$name; done
	$(package_end)

$(BUILD)/packages/.nucleus: $(BUILD)/packages/.%: kernel iso/kfont.bdf
	@cmp -s kernel/out/Image $(BUILD)/packages/Image && [ -e $@ ] || $(MAKE) --no-print-directory nucleus-package

# Only if the kernel has changed
nucleus-package:
	@rm -rf $(BUILD)/stage/nucleus
	@mkdir -p $(BUILD)/stage/nucleus/boot $(BUILD)/packages
	@cp kernel/out/Image iso/kfont.bdf $(BUILD)/stage/nucleus/boot/
	@rm -f $(BUILD)/packages/nucleus-*.tar.gz
	@sh build_scripts/package.sh nucleus $(VERSION_nucleus) "" $(BUILD)/stage/nucleus \
		$(BUILD)/packages/nucleus-$(VERSION_nucleus).tar.gz
	@cp kernel/out/Image $(BUILD)/packages/Image
	@rm -rf $(BUILD)/stage/nucleus
	@touch $(BUILD)/packages/.nucleus

.PHONY: nucleus-package
