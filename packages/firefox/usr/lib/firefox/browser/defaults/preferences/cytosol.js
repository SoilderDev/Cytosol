// Defaults for Cytosol. Change them in about:config, not here.

// There are no drivers for graphics cards, so do not look for them at each start
pref("gfx.webrender.software", true);
pref("webgl.disabled", true);
pref("media.hardware-video-decoding.enabled", false);

// These need services that Cytosol does not have
pref("accessibility.force_disabled", 1);
pref("network.manage-offline-status", false);
pref("widget.use-xdg-desktop-portal.file-picker", 0);
pref("widget.use-xdg-desktop-portal.mime-handler", 0);
pref("widget.use-xdg-desktop-portal.settings", 0);
