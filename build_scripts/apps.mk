# Apps: every folder in bin/ becomes the program /bin/<folder>
#
# By default all *.c files of the folder are compiled together. A folder with its own
# Makefile decides itself: it has to write the program to $(OUT), and gets CC and CFLAGS.

APPS = $(patsubst bin/%/,%,$(wildcard bin/*/))
APPS_DONE = $(addprefix $(BUILD)/apps/,$(APPS))
APP_CFLAGS = -std=gnu11 -O2 -Wall -Wextra $(STATIC)

.SECONDEXPANSION:

$(APPS_DONE): $(BUILD)/apps/%: $$(shell find bin/$$* -type f) bin/% $(CC_DONE) build_scripts/apps.mk
	@mkdir -p $(@D)
	@echo "  APP       $*"
	@rm -f $@
	@if [ -e bin/$*/Makefile ]; then \
		$(MAKE) --no-print-directory -C bin/$* OUT=$@ CC="$(MUSL_CC)" CFLAGS="$(APP_CFLAGS)"; \
	elif ls bin/$*/*.c >/dev/null 2>&1; then \
		$(MUSL_CC) $(APP_CFLAGS) -o $@ bin/$*/*.c; \
	else echo "bin/$* has neither C files nor a Makefile"; exit 1; fi
	@[ -f $@ ] || { echo "bin/$*/Makefile did not create $@"; exit 1; }
