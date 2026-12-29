# Firefox: made from the packages of Alpine Linux in firefox.list, which firefox-list.py writes
#
# Everything is in /usr/lib/firefox, also the libraries that only Firefox needs, so nothing gets
# into the way of the rest of the system. packages/firefox/ has the program that starts it.

FIREFOX_LIST = build_scripts/firefox.list
FIREFOX_RELEASE := $(shell sed -n 's/^\# release //p' $(FIREFOX_LIST))
VERSION_firefox := $(shell sed -n 's/^\# version \([0-9]\)/\1/p' $(FIREFOX_LIST))
FIREFOX = /usr/lib/firefox

$(call done,firefox): SRC = $(BUILD)/src/firefox
$(call done,firefox): DEST = $(BUILD)/ports/firefox
$(call done,firefox): LOG = >>$(BUILD)/logs/firefox.log 2>&1 || { tail -30 $(BUILD)/logs/firefox.log; exit 1; }
# Runs a program of Alpine here
$(call done,firefox): RUN = $(SYSROOT)/usr/lib/libc.so --library-path $(SRC)/usr/lib:$(SYSROOT)/usr/lib

downloads/firefox/.$(VERSION_firefox): $(FIREFOX_LIST)
	@mkdir -p $(@D)
	@echo "  GET       firefox-$(VERSION_firefox) (120 MB)"
	@grep -v '^#' $< | xargs -P 8 -L 1 sh -c 'file=downloads/firefox/$${1##*/}; \
		echo "$$0  $$file" | sha256sum -c --status 2>/dev/null && exit; \
		curl -fsSL --retry 3 -o $$file.tmp https://dl-cdn.alpinelinux.org/alpine/$(FIREFOX_RELEASE)/$$1 && \
		echo "$$0  $$file.tmp" | sha256sum -c --quiet && mv $$file.tmp $$file' || \
		{ echo "Alpine probably has newer versions. Run: python3 build_scripts/firefox-list.py"; exit 1; }
	@touch $@

$(call done,firefox): downloads/firefox/.$(VERSION_firefox) $(call done,gcc) build_scripts/firefox.mk
	$(begin)
	@rm -rf $(SRC) && mkdir -p $(SRC) $(DEST)$(FIREFOX)/lib $(DEST)$(FIREFOX)/share
	@grep -v '^#' $(FIREFOX_LIST) | while read -r sum file; do \
		tar -xzf downloads/firefox/$${file##*/} -C $(SRC) --exclude='.*' --warning=no-unknown-keyword || exit 1; done $(LOG)
	@# Databases, which Alpine makes when it installs something
	@cd $(SRC)/usr && $(RUN) bin/glib-compile-schemas share/glib-2.0/schemas $(LOG)
	@cd $(SRC)/usr && $(RUN) bin/update-mime-database share/mime $(LOG)
	@cd $(SRC)/usr/lib/gdk-pixbuf-2.0/2.10.0 && GDK_PIXBUF_MODULEDIR=$$PWD/loaders $(RUN) $(SRC)/usr/bin/gdk-pixbuf-query-loaders \
		2>>$(BUILD)/logs/firefox.log | sed "s#$(SRC)/usr/lib#$(FIREFOX)/lib#" >loaders.cache
	@grep -q svg $(SRC)/usr/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache
	@cd $(SRC)/usr && cp -dR lib/firefox-esr/. $(DEST)$(FIREFOX)/ && rm -rf lib/firefox-esr
	@cd $(SRC)/usr/lib && cp -dR *.so* gdk-pixbuf-2.0 $(DEST)$(FIREFOX)/lib/
	@cd $(SRC)/usr/share && cp -dR icu $(DEST)$(FIREFOX)/share/
	@mkdir -p $(DEST)$(FIREFOX)/share/glib-2.0/schemas $(DEST)$(FIREFOX)/share/mime
	@cp $(SRC)/usr/share/glib-2.0/schemas/gschemas.compiled $(DEST)$(FIREFOX)/share/glib-2.0/schemas/
	@cp $(SRC)/usr/share/mime/mime.cache $(DEST)$(FIREFOX)/share/mime/
	@cp $(SRC)/usr/bin/dbus-daemon $(DEST)$(FIREFOX)/
	@# Reports of crashes and usage, and tests for graphics cards
	@cd $(DEST)$(FIREFOX) && rm -rf crashhelper crashreporter pingsender vaapitest removed-files distribution
	@rm -f $(DEST)$(FIREFOX)/lib/libgtk-3.so.0.*.debug
	@mkdir -p $(DEST)/usr/share/pixmaps
	@ln -s $(FIREFOX)/browser/chrome/icons/default/default48.png $(DEST)/usr/share/pixmaps/firefox.png
	@rmdir $(DEST)/bin 2>/dev/null || true
	@touch $@
