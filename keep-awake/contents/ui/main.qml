/*
 * Keep Awake — Plasma 6 panel applet
 * Holds PowerDevil + ScreenSaver inhibitions while toggled on.
 */

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: root

    // PowerDevil PolicyAgent flags:
    //   InterruptSession (1)     = block sleep/suspend
    //   ChangeScreenSettings (4) = block screen energy saving / DPMS
    readonly property int flagSleep: 1
    readonly property int flagScreen: 4

    property bool keepAwake: false
    property var policyCookie: null   // uint from PolicyAgent
    property var screensaverCookie: null
    property string statusText: i18n("Off — system may sleep")
    property string lastError: ""

    preferredRepresentation: compactRepresentation
    toolTipMainText: i18n("Keep Awake")
    toolTipSubText: statusText
    Plasmoid.status: keepAwake ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.PassiveStatus

    switchWidth: Kirigami.Units.gridUnit * 10
    switchHeight: Kirigami.Units.gridUnit * 8

    function policyTypes() {
        var t = 0
        if (Plasmoid.configuration.inhibitSleep)
            t |= flagSleep
        if (Plasmoid.configuration.inhibitScreen)
            t |= flagScreen
        // Always inhibit something meaningful
        if (t === 0)
            t = flagSleep | flagScreen
        return t
    }

    function setEnabled(on) {
        if (on === keepAwake)
            return
        if (on)
            enableKeepAwake()
        else
            disableKeepAwake()
    }

    function makeMsg(service, path, iface, member, args, signature) {
        return {
            "service": service,
            "path": path,
            "iface": iface,
            "member": member,
            "arguments": args,
            "signature": signature
        }
    }

    function extractCookie(reply) {
        if (reply === null || reply === undefined)
            return null
        if (typeof reply === "number")
            return reply
        if (reply.values !== undefined && reply.values.length > 0)
            return reply.values[0]
        if (reply.value !== undefined)
            return reply.value
        return reply
    }

    function enableKeepAwake() {
        lastError = ""
        const types = policyTypes()

        // 1) PowerDevil PolicyAgent (sleep + screen energy saving)
        // Held by plasmashell's D-Bus connection until ReleaseInhibition
        var policyReply = DBus.SessionBus.asyncCall(makeMsg(
            "org.kde.Solid.PowerManagement",
            "/org/kde/Solid/PowerManagement/PolicyAgent",
            "org.kde.Solid.PowerManagement.PolicyAgent",
            "AddInhibition",
            [types, "Keep Awake", "User enabled Keep Awake from the panel"],
            "uss"
        ))
        if (policyReply && policyReply.finished) {
            policyReply.finished.connect(function () {
                if (policyReply.isError) {
                    root.lastError = policyReply.error ? policyReply.error.message : "PolicyAgent error"
                    console.warn("keep-awake: PolicyAgent failed:", root.lastError)
                    return
                }
                root.policyCookie = root.extractCookie(policyReply)
                console.info("keep-awake: policy cookie =", root.policyCookie)
            })
        }

        // 2) ScreenSaver inhibit
        var ssReply = DBus.SessionBus.asyncCall(makeMsg(
            "org.freedesktop.ScreenSaver",
            "/ScreenSaver",
            "org.freedesktop.ScreenSaver",
            "Inhibit",
            ["KeepAwake", "User enabled Keep Awake from the panel"],
            "ss"
        ))
        if (ssReply && ssReply.finished) {
            ssReply.finished.connect(function () {
                if (ssReply.isError) {
                    console.warn("keep-awake: ScreenSaver.Inhibit failed:", ssReply.error)
                    return
                }
                root.screensaverCookie = root.extractCookie(ssReply)
                console.info("keep-awake: screensaver cookie =", root.screensaverCookie)
            })
        }

        simulateActivity()

        keepAwake = true
        statusText = i18n("On — screen stays awake")
        Plasmoid.configuration.wasEnabled = true
        if (Plasmoid.configuration.nudgeIntervalSec > 0)
            nudgeTimer.restart()
        else
            nudgeTimer.stop()
    }

    function disableKeepAwake() {
        nudgeTimer.stop()

        if (policyCookie !== null && policyCookie !== undefined) {
            DBus.SessionBus.asyncCall(makeMsg(
                "org.kde.Solid.PowerManagement",
                "/org/kde/Solid/PowerManagement/PolicyAgent",
                "org.kde.Solid.PowerManagement.PolicyAgent",
                "ReleaseInhibition",
                [policyCookie],
                "u"
            ))
            policyCookie = null
        }

        if (screensaverCookie !== null && screensaverCookie !== undefined) {
            DBus.SessionBus.asyncCall(makeMsg(
                "org.freedesktop.ScreenSaver",
                "/ScreenSaver",
                "org.freedesktop.ScreenSaver",
                "UnInhibit",
                [screensaverCookie],
                "u"
            ))
            screensaverCookie = null
        }

        keepAwake = false
        statusText = i18n("Off — system may sleep")
        Plasmoid.configuration.wasEnabled = false
    }

    function simulateActivity() {
        DBus.SessionBus.asyncCall(makeMsg(
            "org.freedesktop.ScreenSaver",
            "/ScreenSaver",
            "org.freedesktop.ScreenSaver",
            "SimulateUserActivity",
            [],
            ""
        ))
    }

    function toggle() {
        setEnabled(!keepAwake)
    }

    Timer {
        id: nudgeTimer
        interval: Math.max(5, Plasmoid.configuration.nudgeIntervalSec) * 1000
        repeat: true
        onTriggered: {
            if (root.keepAwake)
                root.simulateActivity()
        }
    }

    // Compact: panel icon button
    compactRepresentation: PlasmaComponents3.ToolButton {
        id: compactBtn
        readonly property bool isOn: root.keepAwake

        icon.name: isOn ? "brightness-high" : "system-suspend"
        text: isOn ? i18n("Awake") : i18n("Sleep OK")
        display: QQC2.AbstractButton.IconOnly
        checkable: true
        checked: isOn
        Accessible.name: root.toolTipMainText
        Accessible.description: root.toolTipSubText
        PlasmaComponents3.ToolTip {
            text: root.toolTipMainText + "\n" + root.toolTipSubText
        }

        onClicked: root.toggle()

        Rectangle {
            anchors.fill: parent
            radius: Kirigami.Units.smallSpacing
            color: isOn ? Kirigami.Theme.highlightColor : "transparent"
            opacity: isOn ? 0.25 : 0
            z: -1
        }
    }

    // Expanded (desktop / large)
    fullRepresentation: ColumnLayout {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 12
        Layout.minimumHeight: Kirigami.Units.gridUnit * 8
        Layout.preferredWidth: Kirigami.Units.gridUnit * 14
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            Kirigami.Icon {
                source: root.keepAwake ? "brightness-high" : "system-suspend"
                Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                PlasmaComponents3.Label {
                    text: i18n("Keep Awake")
                    font.bold: true
                }
                PlasmaComponents3.Label {
                    text: root.statusText
                    opacity: 0.8
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }
        }

        PlasmaComponents3.Switch {
            Layout.fillWidth: true
            text: root.keepAwake ? i18n("Keeping screen awake") : i18n("Allow sleep / blank")
            checked: root.keepAwake
            onToggled: root.setEnabled(checked)
        }

        PlasmaComponents3.Label {
            visible: root.lastError.length > 0
            text: root.lastError
            color: Kirigami.Theme.negativeTextColor
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        PlasmaComponents3.Label {
            text: i18n("Tip: click the panel icon to toggle quickly.")
            opacity: 0.7
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
            font.pointSize: Kirigami.Theme.smallFont.pointSize
        }
    }

    Component.onCompleted: {
        // Restore previous state if configured
        if (Plasmoid.configuration.restoreOnStart && Plasmoid.configuration.wasEnabled)
            Qt.callLater(function () { root.enableKeepAwake() })
    }

    Component.onDestruction: {
        if (keepAwake)
            disableKeepAwake()
    }

    // If plasmoid is unloaded while on, try to release
    Connections {
        target: Plasmoid
        function onDestroyed() {
            if (root.keepAwake)
                root.disableKeepAwake()
        }
    }
}
