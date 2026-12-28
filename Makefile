# Cytosol: the Nucleus kernel with a userspace, as a bootable image
#
#   make             out/cytosol.iso
#   make run         the same, and starts it in QEMU
#   make clean       removes the apps and the image; keeps the ports, which take long
#   make distclean   removes everything except the downloads and the cross-compiler

.DEFAULT_GOAL := all

BUILD = $(CURDIR)/build
OUT = $(CURDIR)/out
ROOT = $(BUILD)/root
ISO = $(OUT)/cytosol.iso

# As many jobs as there are CPUs, unless -j says something else
ifeq ($(filter -j%,$(MAKEFLAGS)),)
MAKEFLAGS += -j$(shell nproc)
endif

# A failed command must not leave a file behind that looks finished
.DELETE_ON_ERROR:

ifeq ($(wildcard kernel/Makefile),)
$(error kernel/ is empty. Run: git submodule update --init)
endif

include build_scripts/ports.mk
include build_scripts/apps.mk
include build_scripts/packages.mk

all: $(ISO)
	@echo "Ready: out/cytosol.iso"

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
	@$(MAKE) --no-print-directory -C kernel kernel >$(BUILD)/logs/kernel.log 2>&1 || { tail -30 $(BUILD)/logs/kernel.log; exit 1; }

# Root filesystem -------------------------------------------------------------------------

# The image is installed by packs, like a system on a disk, so it knows its packages; only the
# kernel is beside it. After that come the settings that only the image has, and the
# packages for installing another system.
root: $(PACKAGES_DONE)
	@echo "  ROOT      $(words $(PACKAGES)) packages"
	@rm -rf $(ROOT)
	@mkdir -p $(ROOT)
	@$(BUILD)/apps/packs -p $(BUILD)/packages strap $(ROOT) $(filter-out nucleus,$(PACKAGES)) >$(BUILD)/logs/root.log 2>&1 || \
		{ tail -30 $(BUILD)/logs/root.log; exit 1; }
	@cp -dR --remove-destination --preserve=mode live/. $(ROOT)
	@mkdir $(ROOT)/packages
	@cp $(foreach package,$(PACKAGES),$(BUILD)/packages/$(package)-[0-9]*.tar.gz) $(ROOT)/packages/

# Image -----------------------------------------------------------------------------------

$(ISO): kernel root
	@echo "  ISO       out/cytosol.iso"
	@rm -rf $(BUILD)/iso
	@mkdir -p $(OUT) $(BUILD)/iso
	@cp -r iso/. $(BUILD)/iso
	@cp kernel/out/Image $(BUILD)/iso/Image
	@cd $(ROOT) && find . | LC_ALL=C sort | cpio -o -H newc -R 0:0 --quiet >$(BUILD)/iso/initramfs.cpio
	@xorriso -as mkisofs -R -r -J -V CYTOSOL \
		-b limine-bios-cd.bin -no-emul-boot -boot-load-size 4 -boot-info-table \
		--protective-msdos-label \
		--efi-boot limine-uefi-cd.bin -efi-boot-part --efi-boot-image \
		$(BUILD)/iso -o $@ >$(BUILD)/logs/iso.log 2>&1 || { cat $(BUILD)/logs/iso.log; exit 1; }

# QEMUFLAGS="..." adds options. HOSTFWD=tcp::8080-:80 leads port 8080 here to port 80 there.
comma = ,
run: $(ISO)
	qemu-system-x86_64 -machine q35 -accel kvm -accel tcg -cpu max -m 1G -smp 4 \
		-debugcon file:$(BUILD)/kernel.log -cdrom $(ISO) -boot d \
		-nic user,model=virtio-net-pci$(if $(HOSTFWD),$(comma)hostfwd=$(HOSTFWD)) $(QEMUFLAGS)

clean:
	@rm -rf $(OUT) $(ROOT) $(BUILD)/iso $(BUILD)/apps $(BUILD)/packages $(BUILD)/stage
	@$(MAKE) --no-print-directory -C kernel clean

distclean: clean
	@rm -rf $(BUILD)

.PHONY: all kernel root run clean distclean
