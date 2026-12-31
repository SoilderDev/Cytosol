# Cytosol: the Nucleus kernel with a userspace, as a bootable image
#
#   make             out/cytosol.iso, with all packages
#   make net         out/cytosol-net.iso, smaller: gets packages from the internet
#   make run         out/cytosol.iso, and starts it in QEMU; "make run-net" for the other
#   make extras      the large packages that are only on the internet: Flatpak, Wine, GCC and so on
#   make repository  out/repository, a folder with all packages for a web server
#   make publish     the same, and puts it on GitHub
#   make clean       removes the apps and the image; keeps the ports, which take long
#   make distclean   removes everything except the downloads and the cross-compiler

.DEFAULT_GOAL := all

BUILD = $(CURDIR)/build
OUT = $(CURDIR)/out

# As many jobs as there are CPUs, unless -j says something else
ifeq ($(filter -j%,$(MAKEFLAGS)),)
MAKEFLAGS += -j$(shell nproc)
endif

# Not every file beside a .c file is a program made from it, such as bin/packs/manifest
%: %.c

# A failed command must not leave a file behind that looks finished
.DELETE_ON_ERROR:

ifeq ($(wildcard kernel/Makefile),)
$(error kernel/ is empty. Run: git submodule update --init)
endif

include build_scripts/ports.mk
include build_scripts/tools.mk
include build_scripts/x11.mk
include build_scripts/mesa.mk
include build_scripts/firefox.mk
include build_scripts/firmware.mk
include build_scripts/apps.mk
include build_scripts/packages.mk

all: $(OUT)/cytosol.iso
	@echo "Ready: out/cytosol.iso"

net: $(OUT)/cytosol-net.iso
	@echo "Ready: out/cytosol-net.iso"

# Kernel ----------------------------------------------------------------------------------

KERNEL_CC = kernel/toolchain/x86_64-elf/bin/x86_64-elf-gcc

$(KERNEL_CC):
	@mkdir -p $(BUILD)/logs
	@echo "  TOOLS     cross-compiler for the kernel, only once (see build/logs/toolchain.log)"
	@$(MAKE) -C kernel toolchain >$(BUILD)/logs/toolchain.log 2>&1 || { tail -30 $(BUILD)/logs/toolchain.log; exit 1; }

# Always asks the kernel's own Makefile, which knows what has changed
kernel: $(KERNEL_CC)
	@mkdir -p $(BUILD)/logs
	@echo "  KERNEL    Nucleus"
	@$(MAKE) --no-print-directory -C kernel kernel SOURCE_DATE_EPOCH=$$(git -C kernel log -1 --format=%ct) >$(BUILD)/logs/kernel.log 2>&1 || { tail -30 $(BUILD)/logs/kernel.log; exit 1; }

# Images ----------------------------------------------------------------------------------

# There are two: cytosol.iso has all packages, and cytosol-net.iso only what is needed to
# install a system, which gets its packages from the internet.
#
# An image is installed by packs, like a system on a disk, so it knows its packages; only the
# kernel is beside it. After that come the settings that only images have.
NET_PACKAGES = base docs $(APPS) dosfstools e2fsprogs exfatprogs limine nano pciutils util-linux

# $(1): name, $(2): packages, $(3): folders with settings, $(4): packages to put into /packages
define image
$(OUT)/$(1).iso: kernel $$(PACKAGES_DONE)
	@echo "  ISO       out/$(1).iso"
	@rm -rf $(BUILD)/$(1)
	@mkdir -p $(OUT) $(BUILD)/$(1)/root $(BUILD)/$(1)/iso
	@$(BUILD)/apps/packs -p $(BUILD)/packages strap $(BUILD)/$(1)/root $(2) >$(BUILD)/logs/$(1).log 2>&1 || \
		{ tail -30 $(BUILD)/logs/$(1).log; exit 1; }
	@# The live system is in memory, where these would take 400 MB. They can be installed there.
	@[ ! -e $(BUILD)/$(1)/root/bin/firefox ] || \
		$(BUILD)/apps/packs -R $(BUILD)/$(1)/root -f remove firefox nvidia-firmware >>$(BUILD)/logs/$(1).log 2>&1
	@for folder in $(3); do cp -dR --remove-destination --preserve=mode $$$$folder/. $(BUILD)/$(1)/root; done
	@$(if $(4),mkdir $(BUILD)/$(1)/root/packages && cp $(4) $(BUILD)/$(1)/root/packages/)
	@cp -r iso/. $(BUILD)/$(1)/iso
	@cp kernel/out/Image $(BUILD)/$(1)/iso/Image
	@cd $(BUILD)/$(1)/root && find . | LC_ALL=C sort | cpio -o -H newc -R 0:0 --quiet >$(BUILD)/$(1)/iso/initramfs.cpio
	@xorriso -as mkisofs -R -r -J -V CYTOSOL \
		-b limine-bios-cd.bin -no-emul-boot -boot-load-size 4 -boot-info-table \
		--protective-msdos-label \
		--efi-boot limine-uefi-cd.bin -efi-boot-part --efi-boot-image \
		$(BUILD)/$(1)/iso -o $$@ >$(BUILD)/logs/$(1).log 2>&1 || { cat $(BUILD)/logs/$(1).log; exit 1; }
endef

PACKAGE_FILES = $(foreach package,$(PACKAGES),$(BUILD)/packages/$(package)-[0-9]*.tar.gz)

$(eval $(call image,cytosol,$(filter-out nucleus,$(PACKAGES)),live,$(PACKAGE_FILES)))
$(eval $(call image,cytosol-net,$(NET_PACKAGES),live live-net))

# Packages on the internet ----------------------------------------------------------------

# The list of packages is signed, so systems only accept what comes from the owner of this
# key. It must never get into the repository, and cannot be replaced if it is lost.
KEY = $(HOME)/.config/cytosol/repository.key

# The release on GitHub that has the files, as in bin/packs/packs.conf
PUBLISH_REPO = SoilderDev/Cytosol
PUBLISH_TAG = packages

key:
	@[ ! -e $(KEY) ] || { echo "$(KEY) exists already"; exit 1; }
	@mkdir -p $(dir $(KEY))
	@umask 077 && openssl genpkey -algorithm ed25519 -out $(KEY)
	@echo "Created $(KEY). Keep a copy in a safe place."
	@echo "Its public half belongs behind the address in bin/packs/packs.conf:"
	@openssl pkey -in $(KEY) -pubout -outform DER | tail -c 32 | od -An -v -tx1 | tr -d ' \n'; echo

include build_scripts/alpine.mk

repository: $(PACKAGES_DONE) extras
	@echo "  INDEX     out/repository"
	@sh build_scripts/repository.sh $(KEY) bin/packs/packs.conf $(OUT)/repository $(PACKAGE_FILES) $(EXTRA_FILES)

publish: repository
	@sh build_scripts/publish.sh $(OUT)/repository $(PUBLISH_REPO) $(PUBLISH_TAG)

# QEMU ------------------------------------------------------------------------------------

# QEMUFLAGS="..." adds options. HOSTFWD=tcp::8080-:80 leads port 8080 here to port 80 there.
comma = ,
run: $(OUT)/cytosol.iso
run-net: $(OUT)/cytosol-net.iso
run run-net:
	qemu-system-x86_64 -machine q35 -accel kvm -accel tcg -cpu max -m 2G -smp 4 \
		-debugcon file:$(BUILD)/kernel.log -cdrom $< -boot d \
		-nic user,model=virtio-net-pci$(if $(HOSTFWD),$(comma)hostfwd=$(HOSTFWD)) $(QEMUFLAGS)

clean:
	@rm -rf $(OUT) $(BUILD)/cytosol $(BUILD)/cytosol-net $(BUILD)/apps $(BUILD)/packages $(BUILD)/stage
	@$(MAKE) --no-print-directory -C kernel clean

distclean: clean
	@rm -rf $(BUILD)

.PHONY: all net kernel key repository publish run run-net clean distclean
