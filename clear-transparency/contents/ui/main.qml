/*
 * Clear Transparency — KWin declarative entry (Plasma 6)
 *
 * Shell commands must not contain absolute filesystem paths: Plasma's
 * executable DataSource rewrites them into invalid file:// URLs.
 */

import QtQuick
import org.kde.kwin 3.0
import org.kde.plasma.plasma5support as Plasma5Support
import "../code/floatlogic.js" as Logic

Item {
    id: root

    Plasma5Support.DataSource {
        id: shell
        engine: "executable"
        connectedSources: []

        function run(cmd) {
            if (!cmd || cmd.length === 0)
                return
            connectSource(cmd)
        }

        onNewData: function (sourceName, data) {
            var out = data["stdout"] !== undefined ? String(data["stdout"]).trim() : ""
            var err = data["stderr"] !== undefined ? String(data["stderr"]).trim() : ""
            if (out.length)
                console.info("clear-transparency shell: " + out)
            if (err.length)
                console.info("clear-transparency shell: " + err)
            disconnectSource(sourceName)
        }
    }

    ShortcutHandler {
        name: "ClearTransparencyIncreaseOpacity"
        text: "Clear Transparency: Increase Opacity"
        sequence: "Meta+Alt+Page_Up"
        onActivated: Logic.CT.stepOpacity(5)
    }
    ShortcutHandler {
        name: "ClearTransparencyDecreaseOpacity"
        text: "Clear Transparency: Decrease Opacity"
        sequence: "Meta+Alt+Page_Down"
        onActivated: Logic.CT.stepOpacity(-5)
    }
    ShortcutHandler {
        name: "ClearTransparencyToggle"
        text: "Clear Transparency: Toggle"
        sequence: "Meta+Alt+T"
        onActivated: Logic.CT.toggleEnabled()
    }
    ShortcutHandler {
        name: "ClearTransparencyToggleBlur"
        text: "Clear Transparency: Toggle Blur"
        sequence: "Meta+Alt+B"
        onActivated: Logic.CT.toggleBlur()
    }

    // Windows may appear after KWin finishes starting; rescan a few times.
    Timer {
        id: rescanTimer
        interval: 800
        repeat: true
        property int ticks: 0
        onTriggered: {
            Logic.CT.rescanWindows()
            ticks += 1
            if (ticks >= 5)
                stop()
        }
    }

    Component.onCompleted: {
        console.info("clear-transparency: starting (skip-float)")

        Logic.CT.init({
            "workspace": Workspace,
            "KWin": KWin,
            "readConfig": function (key, def) {
                return KWin.readConfig(key, def)
            },
            "shellRun": function (cmd) {
                shell.run(cmd)
            }
        })

        rescanTimer.start()
    }
}
