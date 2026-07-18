/*
 * Clear Transparency — shared logic for Plasma 6
 *
 * Blur is controlled with PATH-only commands (kwriteconfig6 / qdbus6).
 * Plasma's executable DataSource rewrites absolute paths into file:// URLs,
 * so we never pass /home/... or script paths through it.
 */

"use strict";

var CT = (function () {
    var config = {
        activeOpacity: 0.90,
        inactiveOpacity: 0.80,
        enableBlur: true,
        blurStrength: 10,
        noiseStrength: 3,
        preferForceBlur: true,
        forceBlurAll: true,
        applyToDialogs: false, // popups, dialogs, menus stay fully opaque
        skipFloating: true,    // Krohnkite floats stay fully opaque
        skipFullscreen: true,
        skipMaximized: false,
        excludeList: [],
        enabled: true,
        blurRuntimeEnabled: true
    };

    var managed = new Map();
    var workspaceApi = null;
    var kwinApi = null;
    var readConfigFn = null;
    var shellRun = null;
    var activeBlurBackend = "none";

    function log(msg) {
        console.info("clear-transparency: " + msg);
    }

    function clamp(value, min, max) {
        return Math.max(min, Math.min(max, value));
    }

    function parseExcludeList(raw) {
        if (!raw || typeof raw !== "string") {
            return [];
        }
        return raw
            .split(",")
            .map(function (s) { return s.trim().toLowerCase(); })
            .filter(function (s) { return s.length > 0; });
    }

    function readBool(key, defaultValue) {
        var v = readConfigFn(key, defaultValue);
        if (typeof v === "boolean") {
            return v;
        }
        if (typeof v === "number") {
            return v !== 0;
        }
        if (typeof v === "string") {
            var s = v.toLowerCase();
            if (s === "true" || s === "1" || s === "yes" || s === "on") {
                return true;
            }
            if (s === "false" || s === "0" || s === "no" || s === "off") {
                return false;
            }
        }
        return !!defaultValue;
    }

    function readInt(key, defaultValue) {
        var n = Number(readConfigFn(key, defaultValue));
        if (isNaN(n)) {
            return defaultValue;
        }
        return n;
    }

    function loadConfig() {
        var activePct = readInt("activeOpacity", 90);
        var inactivePct = readInt("inactiveOpacity", 80);

        config.activeOpacity = clamp(activePct / 100, 0.2, 1.0);
        config.inactiveOpacity = clamp(inactivePct / 100, 0.2, 1.0);
        config.enableBlur = readBool("enableBlur", true);
        config.blurStrength = clamp(readInt("blurStrength", 10), 0, 15);
        config.noiseStrength = clamp(readInt("noiseStrength", 3), 0, 15);
        config.preferForceBlur = readBool("preferForceBlur", true);
        config.forceBlurAll = readBool("forceBlurAll", true);
        // Default OFF: dialogs / popups / menus must stay solid
        config.applyToDialogs = readBool("applyToDialogs", false);
        // Krohnkite: floating windows stay solid; only tiled get transparency
        config.skipFloating = readBool("skipFloating", true);
        config.skipFullscreen = readBool("skipFullscreen", true);
        config.skipMaximized = readBool("skipMaximized", false);
        config.excludeList = parseExcludeList(String(readConfigFn("excludeList",
            "mpv,vlc,steam,org.kde.spectacle,org.kde.krunner")));
        config.blurRuntimeEnabled = config.enableBlur;

        if (config.inactiveOpacity > config.activeOpacity) {
            config.inactiveOpacity = config.activeOpacity;
        }

        log("config active=" + config.activeOpacity
            + " inactive=" + config.inactiveOpacity
            + " blur=" + config.enableBlur
            + " strength=" + config.blurStrength
            + " skipFloat=" + config.skipFloating
            + " preferForce=" + config.preferForceBlur);
    }

    function isExcludedClass(window) {
        var classes = [
            String(window.resourceClass || "").toLowerCase(),
            String(window.resourceName || "").toLowerCase(),
            String(window.desktopFileName || "").toLowerCase()
        ];

        for (var i = 0; i < config.excludeList.length; i++) {
            var needle = config.excludeList[i];
            for (var j = 0; j < classes.length; j++) {
                if (classes[j] && classes[j].indexOf(needle) !== -1) {
                    return true;
                }
            }
        }
        return false;
    }

    function isSpecialWindow(window) {
        if (!window) {
            return true;
        }
        if (window.specialWindow) {
            return true;
        }
        // Panels, chrome, menus, popups — never fade or force-blur via this script
        if (window.desktopWindow || window.dock || window.toolbar
            || window.menu || window.dropdownMenu || window.popupMenu
            || window.tooltip || window.notification || window.criticalNotification
            || window.onScreenDisplay || window.comboBox || window.dndIcon
            || window.splash || window.appletPopup) {
            return true;
        }
        if (window.popupWindow || window.inputMethod) {
            return true;
        }
        // Dialogs / utility / modal always stay solid unless applyToDialogs is on
        // (handled in shouldManage). Still treat pure menu-like transients as special.
        if (window.modal === true && window.dialog === true) {
            // modal dialogs are covered by applyToDialogs; not "special" by themselves
        }
        return false;
    }

    /** Menus, popups, and dialogs — no opacity / no xprop blur hint */
    function isPopupDialogOrMenu(window) {
        if (!window) {
            return true;
        }
        if (window.menu || window.dropdownMenu || window.popupMenu
            || window.popupWindow || window.tooltip || window.comboBox
            || window.appletPopup) {
            return true;
        }
        if (window.dialog === true || window.utility === true) {
            return true;
        }
        if (window.modal === true) {
            return true;
        }
        // Transient tool windows / context menus often report as non-normal
        try {
            if (window.transient && !window.normalWindow) {
                return true;
            }
        } catch (e) { /* ignore */ }
        return false;
    }

    /**
     * Detect Krohnkite floating windows.
     *
     * Krohnkite defaults:
     *   tiledWindowsLayer  = 0 → keepBelow = true
     *   floatedWindowsLayer = 1 → normal (keepAbove/Below false)
     *   floatedWindowsLayer = 2 → keepAbove = true
     * Maximized layout uses normal layer (not keepBelow) — still treated as non-float.
     */
    function isFloatingWindow(window) {
        if (!window || !config.skipFloating) {
            return false;
        }
        // Fullscreen / maximized: treat as non-float (can still get opacity)
        if (window.fullScreen) {
            return false;
        }
        if (isMaximized(window)) {
            return false;
        }

        // Explicit "on top" layer → Krohnkite float with floatedWindowsLayer=2
        if (window.keepAbove === true) {
            return true;
        }

        // Default Krohnkite tiled mark: keepBelow=true
        if (window.keepBelow === true) {
            return false; // tiled
        }

        // keepBelow false + keepAbove false + not maximized:
        // either floating (default float layer) or tiled with custom layer=1.
        // Prefer "no transparency" for floats; also skip if window has borders
        // while noTileBorder would strip them on tiles (optional signal).
        // Primary rule: not keepBelow → floating under default Krohnkite.
        return true;
    }

    function isMaximized(window) {
        try {
            if (typeof window.maximized === "boolean") {
                return window.maximized;
            }
        } catch (e) { /* ignore */ }

        try {
            var area = workspaceApi.clientArea(kwinApi.MaximizeArea, window);
            if (!area) {
                return false;
            }
            var g = window.frameGeometry;
            return Math.abs(g.width - area.width) < 8
                && Math.abs(g.height - area.height) < 8
                && Math.abs(g.x - area.x) < 8
                && Math.abs(g.y - area.y) < 8;
        } catch (e2) {
            return false;
        }
    }

    function shouldManage(window) {
        if (!window || window.deleted) {
            return false;
        }
        if (isSpecialWindow(window)) {
            return false;
        }
        if (isExcludedClass(window)) {
            return false;
        }

        // Never touch menus / popups. Dialogs only if user enables applyToDialogs.
        if (window.menu || window.dropdownMenu || window.popupMenu
            || window.popupWindow || window.tooltip || window.comboBox
            || window.appletPopup) {
            return false;
        }
        if (window.dialog === true || window.utility === true || window.modal === true) {
            return config.applyToDialogs === true;
        }

        // Only normal application windows
        if (window.normalWindow === true) {
            // Skip transient popups that still claim normalWindow
            try {
                if (window.transient && window.transientFor
                    && (window.skipTaskbar === true || window.noBorder === true)) {
                    // Likely a floating popup/tool — keep solid
                    return false;
                }
            } catch (e2) { /* ignore */ }
            // Krohnkite floats: no transparency / no blur hint
            if (isFloatingWindow(window)) {
                return false;
            }
            return true;
        }
        return false;
    }

    function targetOpacity(window) {
        if (!config.enabled) {
            return 1.0;
        }
        if (!shouldManage(window)) {
            return 1.0;
        }
        if (config.skipFullscreen && window.fullScreen) {
            return 1.0;
        }
        if (config.skipMaximized && isMaximized(window)) {
            return 1.0;
        }
        // Extra guard: floats always solid
        if (isFloatingWindow(window)) {
            return 1.0;
        }
        return window.active ? config.activeOpacity : config.inactiveOpacity;
    }

    function trySetX11BlurHint(window) {
        // xprop + hex id only (no absolute paths) — works for XWayland windows
        if (!shellRun || !config.blurRuntimeEnabled) {
            return;
        }
        try {
            if (typeof window.windowId === "number" && window.windowId > 0) {
                var hex = "0x" + window.windowId.toString(16);
                shellRun("xprop -f _KDE_NET_WM_BLUR_BEHIND_REGION 32c -set _KDE_NET_WM_BLUR_BEHIND_REGION 0 -id " + hex);
            }
        } catch (e) { /* Wayland-native */ }
    }

    function applyOpacity(window) {
        if (!window || window.deleted) {
            return;
        }

        // Always force full opacity on popups / dialogs / menus (no blur hint either)
        if (isPopupDialogOrMenu(window) && !config.applyToDialogs) {
            try {
                if (Math.abs((window.opacity || 1) - 1.0) > 0.001) {
                    window.opacity = 1.0;
                }
            } catch (e0) { /* ignore */ }
            return;
        }
        if (isPopupDialogOrMenu(window) && config.applyToDialogs
            && (window.menu || window.dropdownMenu || window.popupMenu
                || window.popupWindow || window.tooltip || window.comboBox)) {
            // Even if dialogs are allowed, menus/popups never get opacity
            try {
                if (Math.abs((window.opacity || 1) - 1.0) > 0.001) {
                    window.opacity = 1.0;
                }
            } catch (e1) { /* ignore */ }
            return;
        }

        // Krohnkite floating windows: always solid
        if (isFloatingWindow(window)) {
            try {
                if (Math.abs((window.opacity || 1) - 1.0) > 0.001) {
                    window.opacity = 1.0;
                }
            } catch (e2) { /* ignore */ }
            return;
        }

        var opacity = targetOpacity(window);
        try {
            if (Math.abs((window.opacity || 1) - opacity) > 0.001) {
                window.opacity = opacity;
            }
        } catch (e) {
            log("failed opacity " + (window.resourceClass || "?") + ": " + e);
        }
        // Blur region hint only on managed normal windows — never menus/dialogs
        if (shouldManage(window)) {
            trySetX11BlurHint(window);
        }
    }

    function applyAll() {
        var windows = workspaceApi.stackingOrder;
        for (var i = 0; i < windows.length; i++) {
            applyOpacity(windows[i]);
        }
    }

    function connectWindow(window) {
        if (!window || managed.has(window)) {
            return;
        }
        managed.set(window, true);

        window.activeChanged.connect(function () { applyOpacity(window); });
        window.fullScreenChanged.connect(function () { applyOpacity(window); });
        window.closed.connect(function () { managed.delete(window); });

        if (window.windowClassChanged) {
            window.windowClassChanged.connect(function () { applyOpacity(window); });
        }
        if (window.maximizedChanged) {
            window.maximizedChanged.connect(function () { applyOpacity(window); });
        }
        // Krohnkite toggles float by changing keepAbove / keepBelow layers
        if (window.keepAboveChanged) {
            window.keepAboveChanged.connect(function () { applyOpacity(window); });
        }
        if (window.keepBelowChanged) {
            window.keepBelowChanged.connect(function () { applyOpacity(window); });
        }
        if (window.frameGeometryChanged) {
            window.frameGeometryChanged.connect(function () {
                // Re-check float vs tile after Krohnkite layout / float toggle
                applyOpacity(window);
            });
        }

        applyOpacity(window);
    }

    function kw(group, key, value) {
        // kwriteconfig6 is on PATH; --file kwinrc is a relative config name (not a filesystem path)
        shellRun("kwriteconfig6 --file kwinrc --group " + group + " --key " + key + " " + value);
    }

    function setupBlur() {
        if (!shellRun) {
            log("blur: no shell runner");
            return;
        }

        if (!config.blurRuntimeEnabled) {
            shellRun("qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect forceblur");
            shellRun("qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect blur");
            kw("Plugins", "blurEnabled", "false");
            kw("Plugins", "forceblurEnabled", "false");
            activeBlurBackend = "none";
            log("blur disabled");
            return;
        }

        var strength = config.blurStrength;
        var noise = config.noiseStrength;

        // Stock blur
        kw("Effect-blur", "BlurStrength", String(strength));
        kw("Effect-blur", "NoiseStrength", String(noise));

        // Better Blur (forceblur) settings
        kw("Effect-blurplus", "BlurStrength", String(strength));
        kw("Effect-blurplus", "NoiseStrength", String(noise));
        kw("Effect-blurplus", "TransparentBlur", "true");
        kw("Effect-blurplus", "BlurDecorations", "true");
        // Force-blur all except exclude list (blacklist mode)
        kw("Effect-blurplus", "BlurMatching", "false");
        kw("Effect-blurplus", "BlurNonMatching", "true");
        // WindowClasses: newline-separated; pass as single arg carefully
        // kwriteconfig stores the string; use comma and let user edit for multiline if needed
        // Better Blur expects newlines — write via printf in a PATH-only bash -c without absolute paths
        if (config.excludeList.length > 0) {
            // Use $'a\nb' style without filesystem paths
            var classes = config.excludeList.join("\\n");
            shellRun("kwriteconfig6 --file kwinrc --group Effect-blurplus --key WindowClasses " + classes);
        }

        // Always enable stock Blur first (works without extra packages)
        kw("Plugins", "blurEnabled", "true");
        shellRun("qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect blur");
        shellRun("qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.reconfigureEffect blur");
        activeBlurBackend = "blur";

        if (config.preferForceBlur) {
            // If Better Blur is installed, switch to it (conflicts with stock blur)
            kw("Plugins", "forceblurEnabled", "true");
            shellRun("bash -c 'if qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.isEffectSupported forceblur 2>/dev/null | grep -qi true; then qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect blur; kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled false; qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect forceblur; qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.reconfigureEffect forceblur; else kwriteconfig6 --file kwinrc --group Plugins --key forceblurEnabled false; fi'");
            activeBlurBackend = "forceblur-or-blur";
            log("blur enabled strength=" + strength + " noise=" + noise + " (stock + optional forceblur)");
        } else {
            kw("Plugins", "forceblurEnabled", "false");
            log("blur enabled (stock) strength=" + strength + " noise=" + noise);
        }
    }

    function rescanWindows() {
        var windows = workspaceApi.stackingOrder;
        for (var i = 0; i < windows.length; i++) {
            connectWindow(windows[i]);
        }
        applyAll();
        log("rescan: managing " + managed.size + " windows");
    }

    function stepOpacity(deltaPct) {
        var activePct = Math.round(config.activeOpacity * 100) + deltaPct;
        var inactivePct = Math.round(config.inactiveOpacity * 100) + deltaPct;
        activePct = clamp(activePct, 20, 100);
        inactivePct = clamp(inactivePct, 20, 100);
        if (inactivePct > activePct) {
            inactivePct = activePct;
        }
        config.activeOpacity = activePct / 100;
        config.inactiveOpacity = inactivePct / 100;
        config.enabled = true;
        log("opacity step active=" + activePct + "% inactive=" + inactivePct + "%");
        applyAll();
    }

    function toggleEnabled() {
        config.enabled = !config.enabled;
        log("transparency enabled=" + config.enabled);
        if (config.enabled) {
            applyAll();
        } else {
            var windows = workspaceApi.stackingOrder;
            for (var i = 0; i < windows.length; i++) {
                var w = windows[i];
                if (!w || w.deleted || isSpecialWindow(w)) {
                    continue;
                }
                try { w.opacity = 1.0; } catch (e) { /* ignore */ }
            }
        }
    }

    function toggleBlur() {
        config.blurRuntimeEnabled = !config.blurRuntimeEnabled;
        log("blur runtime=" + config.blurRuntimeEnabled);
        setupBlur();
        applyAll();
    }

    function init(api) {
        workspaceApi = api.workspace;
        kwinApi = api.KWin;
        readConfigFn = api.readConfig;
        shellRun = api.shellRun || null;

        loadConfig();
        setupBlur();

        var windows = workspaceApi.stackingOrder;
        for (var i = 0; i < windows.length; i++) {
            connectWindow(windows[i]);
        }

        workspaceApi.windowAdded.connect(function (window) {
            connectWindow(window);
        });
        workspaceApi.windowActivated.connect(function () {
            applyAll();
        });

        log("started, managing " + managed.size + " windows");
    }

    return {
        init: init,
        stepOpacity: stepOpacity,
        toggleEnabled: toggleEnabled,
        toggleBlur: toggleBlur,
        setupBlur: setupBlur,
        rescanWindows: rescanWindows,
        config: config
    };
})();
