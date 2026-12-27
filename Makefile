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

# Later layers replace files of earlier ones: ports, BusyBox for what is still missing,
# apps from bin/, and target/ at the end. All programs are in /bin.
root: $(PORTS_DONE) $(BUSYBOX) $(APPS_DONE)
	@echo "  ROOT      $(words $(PORTS)) ports, $(words $(APPS)) apps, target/"
	@rm -rf $(ROOT)
	@mkdir -p $(addprefix $(ROOT)/,bin dev etc home mnt proc root run sys tmp usr/lib var/log var/tmp)
	@chmod 1777 $(ROOT)/tmp $(ROOT)/var/tmp
	@ln -s ../run $(ROOT)/var/run
	@ln -s usr/lib $(ROOT)/lib
	@ln -s bin $(ROOT)/sbin
	@ln -s ../bin $(ROOT)/usr/bin
	@ln -s ../bin $(ROOT)/usr/sbin
	@for port in $(PORTS); do cp -dR --preserve=mode $(BUILD)/ports/$$port/. $(ROOT) || exit 1; done
	@cp $(BUSYBOX) $(ROOT)/bin/busybox
	@chmod 755 $(ROOT)/bin/busybox
	@for name in $$($(ROOT)/bin/busybox --list); do \
		[ -e $(ROOT)/bin/$$name ] || ln -s busybox $(ROOT)/bin/$$name; done
	@for app in $(APPS); do cp --remove-destination $(BUILD)/apps/$$app $(ROOT)/bin/$$app || exit 1; done
	@cp -dR --remove-destination --preserve=mode target/. $(ROOT)
	@# Git does not store these permissions
	@chmod 600 $(ROOT)/etc/shadow $(ROOT)/etc/gshadow
	@chmod 700 $(ROOT)/root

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

# QEMUFLAGS="..." adds options
run: $(ISO)
	qemu-system-x86_64 -machine q35 -accel kvm -accel tcg -cpu max -m 1G -smp 4 \
		-debugcon file:$(BUILD)/kernel.log -cdrom $(ISO) -boot d $(QEMUFLAGS)

clean:
	@rm -rf $(OUT) $(ROOT) $(BUILD)/iso $(BUILD)/apps
	@$(MAKE) --no-print-directory -C kernel clean

distclean: clean
	@rm -rf $(BUILD)

.PHONY: all kernel root run clean distclean
