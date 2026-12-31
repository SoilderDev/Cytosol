# Large packages, made from those of Alpine Linux: alpine.py has the details
#
# They are only in the repository, not in the images: the live system is in memory, and with
# them it would need several gigabytes.

EXTRAS = $(BUILD)/extras
EXTRA_FILES = $(EXTRAS)/*.tar.gz
OWN_FILES = $(filter-out $(BUILD)/packages/nucleus-%,$(PACKAGE_FILES))

extras: $(EXTRAS)/.done

$(EXTRAS)/.done: build_scripts/alpine.py build_scripts/alpine.list $(shell find build_scripts/alpine -type f) $(PACKAGES_DONE)
	@echo "  EXTRAS    $$(grep -vc '^#' build_scripts/alpine.list) packages of Alpine Linux"
	@mkdir -p $(BUILD)/logs
	@python3 -I build_scripts/alpine.py build $(EXTRAS) $(OWN_FILES) >$(BUILD)/logs/extras.log 2>&1 || \
		{ tail -30 $(BUILD)/logs/extras.log; echo "Alpine may have newer versions: make extras-list"; exit 1; }
	@touch $@

# After a download has failed, or for new versions: commit alpine.list then
extras-list: $(PACKAGES_DONE)
	@python3 -I build_scripts/alpine.py list $(OWN_FILES)

.PHONY: extras extras-list
