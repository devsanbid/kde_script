// Unminimize private-suite windows on the Private desktop
(function () {
    var privateDesk = null;
    var desks = workspace.desktops;
    for (var i = 0; i < desks.length; i++) {
        if (String(desks[i].name || "").toLowerCase() === "private") {
            privateDesk = desks[i];
            break;
        }
    }
    if (!privateDesk) { print("reveal: no Private"); return; }

    function isPrivateClass(w) {
        var rc = String(w.resourceClass || "").toLowerCase();
        var keys = ["chrom", "dolphin", "systemsettings", "codium", "vscodium", "code-oss", "code"];
        for (var i = 0; i < keys.length; i++)
            if (rc.indexOf(keys[i]) !== -1) return true;
        var cap = String(w.caption || "");
        if (cap.indexOf("ChromiumPreload") !== -1) return true;
        return false;
    }

    var wins = workspace.windowList();
    var first = null;
    for (var i = 0; i < wins.length; i++) {
        var w = wins[i];
        if (!isPrivateClass(w)) continue;
        var onPrivate = false;
        try {
            for (var j = 0; j < w.desktops.length; j++) {
                if (w.desktops[j].id === privateDesk.id || w.desktops[j] === privateDesk)
                    onPrivate = true;
            }
        } catch (e) {}
        if (!onPrivate && String(w.caption || "").indexOf("ChromiumPreload") === -1)
            continue;
        try { w.minimized = false; } catch (e1) {}
        try { w.skipTaskbar = false; } catch (e2) {}
        try { w.desktops = [privateDesk]; } catch (e3) {}
        if (!first) first = w;
        print("reveal: " + w.caption);
    }
    if (first) { try { workspace.activeWindow = first; } catch (e4) {} }
})();
