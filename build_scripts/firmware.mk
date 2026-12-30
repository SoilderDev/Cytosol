# Firmware: files of vendors that drivers load into their devices, from linux-firmware
#
# nvidia-firmware is for all cards from GTX 16xx to RTX 40xx, see kernel/docs/nvidia.md. The
# list has the checksum of each file. The kernel only knows this version of the firmware.

LINUX_FIRMWARE_VERSION = 20261224
LINUX_FIRMWARE_URL = https://gitlab.com/kernel-firmware/linux-firmware/-/raw/$(LINUX_FIRMWARE_VERSION)
NVIDIA_LIST = build_scripts/nvidia-firmware.list
VERSION_nvidia-firmware = 570.144

$(call done,nvidia-firmware): SRC = downloads/nvidia-firmware
$(call done,nvidia-firmware): DEST = $(BUILD)/ports/nvidia-firmware

downloads/nvidia-firmware/.$(VERSION_nvidia-firmware): $(NVIDIA_LIST)
	@mkdir -p $(@D)
	@echo "  GET       nvidia-firmware-$(VERSION_nvidia-firmware) (90 MB)"
	@cd $(@D) && grep -v '^#' $(CURDIR)/$< | xargs -P 8 -L 1 sh -c \
		'echo "$$0  $$1" | sha256sum -c --status 2>/dev/null && exit; \
		curl -fsSL --retry 3 --create-dirs -o $$1.tmp $(LINUX_FIRMWARE_URL)/$$1 && \
		echo "$$0  $$1.tmp" | sha256sum -c --quiet && mv $$1.tmp $$1'
	@touch $@

# Files that are the same for two generations are links, as in linux-firmware
$(call done,nvidia-firmware): downloads/nvidia-firmware/.$(VERSION_nvidia-firmware) build_scripts/firmware.mk
	$(begin)
	@rmdir $(DEST)/bin
	@mkdir -p $(DEST)/usr/lib/firmware $(DEST)/usr/share/licenses/nvidia-firmware
	@cd $(SRC) && grep -v '^#' $(CURDIR)/$(NVIDIA_LIST) | while read -r sum file; do \
		case $$file in nvidia/*) cp --parents $$file $(DEST)/usr/lib/firmware/;; esac || exit 1; done
	@cp $(SRC)/LICENSES/LICENCE.nvidia $(DEST)/usr/share/licenses/nvidia-firmware/
	@cd $(DEST)/usr/lib/firmware/nvidia && \
		ln -s ../../tu102/gsp/gsp-570.144.bin ../../tu102/gsp/bootloader-570.144.bin tu116/gsp/ && \
		ln -s ../../ga102/gsp/gsp-570.144.bin ad102/gsp/
	@touch $@
