/* Private Workspace — park keep-alive apps on dedicated desktop #Private */
var PW = {
    cfg: {
        privateDesktopName: "Private",
        matchTitle: "ChromiumPreload",
        // classes always considered for preload parking
        matchClasses: "chromium,dolphin,systemsettings,codium,vscodium,code-oss,code",
        minimizeParked: false,
        skipTaskbar: false,
        skipSwitcher: false
    },

    returnDesktop: null,
    privateDesktop: null,
    // After keepalive launches apps, park matching new windows for a few seconds
    preloadUntilMs: 0,

    log: function (msg) {
        console.info("private-workspace: " + msg);
    },

    init: function (cfg) {
        if (cfg) {
            for (var k in cfg) {
                if (cfg[k] !== undefined && cfg[k] !== null && cfg[k] !== "")
                    this.cfg[k] = cfg[k];
            }
        }
        this.log("init Private + multi-app park");
        this.ensurePrivateDesktop();
        this.rescan();
        // brief preload window so session-start apps get parked
        this.armPreload(20000);
    },

    armPreload: function (ms) {
        this.preloadUntilMs = Date.now() + (ms || 15000);
        this.log("preload arm " + ms + "ms");
    },

    sameDesktop: function (a, b) {
        if (!a || !b) return false;
        try {
            if (a.id !== undefined && b.id !== undefined)
                return String(a.id) === String(b.id);
        } catch (e) {}
        return a === b;
    },

    isOnPrivate: function () {
        if (!this.privateDesktop) this.ensurePrivateDesktop();
        if (!this.privateDesktop) return false;
        return this.sameDesktop(Workspace.currentDesktop, this.privateDesktop);
    },

    togglePrivateDesktop: function () {
        if (!this.privateDesktop) this.ensurePrivateDesktop();
        if (!this.privateDesktop) return;

        if (this.isOnPrivate()) {
            var back = this.returnDesktop;
            if (!back || this.sameDesktop(back, this.privateDesktop)) {
                var list = this.desktopList();
                for (var i = 0; i < list.length; i++) {
                    if (!this.sameDesktop(list[i], this.privateDesktop)) {
                        back = list[i];
                        break;
                    }
                }
            }
            if (!back) return;
            try { Workspace.currentDesktop = back; } catch (e) {}
            return;
        }

        try {
            this.returnDesktop = Workspace.currentDesktop;
            Workspace.currentDesktop = this.privateDesktop;
            this.revealPrivateApps();
        } catch (e2) {
            this.log("toggle failed: " + e2);
        }
    },

    classMatches: function (window) {
        var classes = String(this.cfg.matchClasses || "").split(",");
        var rc = "", rn = "";
        try { rc = String(window.resourceClass || "").toLowerCase(); } catch (e) {}
        try { rn = String(window.resourceName || "").toLowerCase(); } catch (e2) {}
        for (var i = 0; i < classes.length; i++) {
            var c = classes[i].trim().toLowerCase();
            if (!c) continue;
            if (rc === c || rn === c || rc.indexOf(c) !== -1 || rn.indexOf(c) !== -1)
                return true;
        }
        return false;
    },

    isKeepAliveWindow: function (window) {
        if (!window || window.deleted) return false;
        var cap = "";
        try { cap = String(window.caption || ""); } catch (e) {}
        var titleKey = String(this.cfg.matchTitle || "ChromiumPreload");
        if (titleKey.length && cap.indexOf(titleKey) !== -1)
            return true;
        // Keep-alive markers from folders we open
        if (cap.indexOf("dolphin-keepalive") !== -1)
            return true;
        if (cap.indexOf("code-keepalive") !== -1)
            return true;
        // During preload window, park private app classes
        if (Date.now() < this.preloadUntilMs && this.classMatches(window))
            return true;
        return false;
    },

    isPrivateAppClass: function (window) {
        return this.classMatches(window);
    },

    revealPrivateApps: function () {
        if (!this.privateDesktop) this.ensurePrivateDesktop();
        var wins = Workspace.windowList ? Workspace.windowList() : [];
        if (!wins) return;
        var n = wins.length !== undefined ? wins.length : 0;
        var first = null;
        for (var i = 0; i < n; i++) {
            var w = wins[i];
            if (!w || w.deleted) continue;
            var onPrivate = false;
            try {
                if (w.desktops && w.desktops.length) {
                    for (var j = 0; j < w.desktops.length; j++) {
                        if (this.sameDesktop(w.desktops[j], this.privateDesktop)) {
                            onPrivate = true;
                            break;
                        }
                    }
                }
            } catch (e) {}
            var cap = "";
            try { cap = String(w.caption || ""); } catch (e2) {}
            var keepTitle = cap.indexOf(this.cfg.matchTitle || "ChromiumPreload") !== -1;
            if (!onPrivate && !keepTitle && !this.isPrivateAppClass(w))
                continue;
            if (!onPrivate && !keepTitle)
                continue; // only reveal windows already on Private / keep-alive title

            try { w.minimized = false; } catch (e3) {}
            try { w.skipTaskbar = false; } catch (e4) {}
            try { w.skipSwitcher = false; } catch (e5) {}
            if (!first) first = w;
        }
        if (first) {
            try { Workspace.activeWindow = first; } catch (e6) {}
        }
    },

    // alias used by older reveal script name
    revealChromiumOnPrivate: function () { this.revealPrivateApps(); },

    desktopList: function () {
        var list = Workspace.desktops;
        var out = [];
        if (!list) return out;
        var n = list.length !== undefined ? list.length : 0;
        for (var i = 0; i < n; i++) out.push(list[i]);
        return out;
    },

    findDesktopByName: function (name) {
        var want = String(name).toLowerCase();
        var list = this.desktopList();
        for (var i = 0; i < list.length; i++) {
            var d = list[i];
            if (!d) continue;
            var n = (d.name !== undefined) ? String(d.name) : "";
            if (n.toLowerCase() === want) return d;
        }
        return null;
    },

    ensurePrivateDesktop: function () {
        var d = this.findDesktopByName(this.cfg.privateDesktopName);
        if (d) {
            this.privateDesktop = d;
            return d;
        }
        this.privateDesktop = null;
        return null;
    },

    park: function (window) {
        if (!window || window.deleted) return;
        if (!this.privateDesktop) this.ensurePrivateDesktop();
        if (!this.privateDesktop) return;

        try { window.desktops = [this.privateDesktop]; } catch (e) {
            this.log("park desktops failed: " + e);
        }
        try { window.skipTaskbar = !!this.cfg.skipTaskbar; } catch (e2) {}
        try { window.skipSwitcher = !!this.cfg.skipSwitcher; } catch (e3) {}
        try { window.skipPager = false; } catch (e4) {}
        if (this.cfg.minimizeParked) {
            try { window.minimized = true; } catch (e5) {}
        } else {
            try { window.minimized = false; } catch (e6) {}
        }
        this.log("parked " + (window.caption || window.resourceClass || "?"));
    },

    onWindowAdded: function (window) {
        if (this.isKeepAliveWindow(window))
            this.park(window);
    },

    onWindowCaptionChanged: function (window) {
        if (this.isKeepAliveWindow(window))
            this.park(window);
    },

    rescan: function () {
        var wins = Workspace.windowList ? Workspace.windowList() : [];
        if (!wins) return;
        var n = wins.length !== undefined ? wins.length : 0;
        for (var i = 0; i < n; i++) {
            if (this.isKeepAliveWindow(wins[i]))
                this.park(wins[i]);
        }
    }
};
