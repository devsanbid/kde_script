/*
 * Private Workspace — KWin declarative script (Plasma 6)
 * Parks Chromium keep-alive on "Private" desktop (visible there, not on others).
 */

import QtQuick
import org.kde.kwin 3.0
import "../code/private.js" as Logic

Item {
    id: root

    function readCfg() {
        var cfg = {
            privateDesktopName: "Private",
            matchTitle: "ChromiumPreload",
            matchClasses: "",
            minimizeParked: false,
            skipTaskbar: false,
            skipSwitcher: false
        }
        try {
            if (typeof KWIN !== "undefined" && KWIN.readConfig) {
                cfg.privateDesktopName = KWIN.readConfig("privateDesktopName", cfg.privateDesktopName)
                cfg.matchTitle = KWIN.readConfig("matchTitle", cfg.matchTitle)
                cfg.matchClasses = KWIN.readConfig("matchClasses", cfg.matchClasses)
                cfg.minimizeParked = KWIN.readConfig("minimizeParked", cfg.minimizeParked)
                cfg.skipTaskbar = KWIN.readConfig("skipTaskbar", cfg.skipTaskbar)
                cfg.skipSwitcher = KWIN.readConfig("skipSwitcher", cfg.skipSwitcher)
            }
        } catch (e) {
            console.info("private-workspace: config read fallback: " + e)
        }
        return cfg
    }

    ShortcutHandler {
        name: "PrivateWorkspaceToggle"
        text: "Private Workspace: Toggle Private Desktop"
        sequence: "Meta+Shift+P"
        onActivated: Logic.PW.togglePrivateDesktop()
    }

    Connections {
        target: Workspace
        function onWindowAdded(window) {
            Logic.PW.onWindowAdded(window)
            captionTimer.window = window
            captionTimer.restart()
        }
        function onCurrentDesktopChanged() {
            // When user lands on Private (any method), show Chromium there
            if (Logic.PW.isOnPrivate())
                Logic.PW.revealChromiumOnPrivate()
        }
    }

    Timer {
        id: captionTimer
        interval: 300
        repeat: false
        property var window: null
        onTriggered: {
            if (window)
                Logic.PW.onWindowCaptionChanged(window)
        }
    }

    Timer {
        id: ensureDesktopTimer
        interval: 500
        repeat: false
        onTriggered: {
            Logic.PW.ensurePrivateDesktop()
            Logic.PW.rescan()
        }
    }

    Timer {
        id: rescanTimer
        interval: 1000
        repeat: true
        property int ticks: 0
        onTriggered: {
            Logic.PW.ensurePrivateDesktop()
            Logic.PW.rescan()
            ticks += 1
            if (ticks >= 8)
                stop()
        }
    }

    Component.onCompleted: {
        console.info("private-workspace: starting v1.3")
        Logic.PW.init(readCfg())
        ensureDesktopTimer.start()
        rescanTimer.start()
    }
}
