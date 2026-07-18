// Park keep-alive suite windows onto Private (by title markers)
(function () {
    var privateDesk = null;
    var desks = workspace.desktops;
    for (var i = 0; i < desks.length; i++) {
        if (String(desks[i].name || "").toLowerCase() === "private") {
            privateDesk = desks[i];
            break;
        }
    }
    if (!privateDesk) { print("repark: no Private"); return; }
    var wins = workspace.windowList();
    for (var i = 0; i < wins.length; i++) {
        var w = wins[i];
        var cap = String(w.caption || "");
        var rc = String(w.resourceClass || "").toLowerCase();
        var park = false;
        if (cap.indexOf("ChromiumPreload") !== -1) park = true;
        if (cap.indexOf("dolphin-keepalive") !== -1) park = true;
        if (cap.indexOf("code-keepalive") !== -1) park = true;
        // systemsettings keep-alive: park only plain "System Settings" / overview
        if (rc.indexOf("systemsettings") !== -1) park = true;
        if (!park) continue;
        try { w.desktops = [privateDesk]; } catch (e) {}
        try { w.minimized = false; } catch (e2) {}
        try { w.skipTaskbar = false; } catch (e3) {}
        print("repark: " + cap);
    }
})();
