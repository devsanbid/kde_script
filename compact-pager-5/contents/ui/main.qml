/*
 * Compact Pager (1–5) — app icons without cross-desktop flash.
 *
 * Root cause of flash: TasksModel.filterByVirtualDesktop + empty/unset desktop
 * briefly lists ALL windows on every cell.
 *
 * Fix: one shared TasksModel (no VD filter). Each cell shows an icon only if
 * model.VirtualDesktops contains that cell's id. Empty VirtualDesktops → hide.
 */
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.plasma5support as Plasma5Support

PlasmoidItem {
    id: root

    readonly property int maxVisible: 5
    readonly property int maxIcons: 3

    preferredRepresentation: fullRepresentation
    toolTipMainText: i18n("Virtual Desktops")
    toolTipSubText: i18n("1–%1 · icons = apps · Private: Meta+Shift+P", maxVisible)

    Layout.preferredWidth: maxVisible * Kirigami.Units.gridUnit * 2.2 + 14
    Layout.minimumWidth: Layout.preferredWidth
    Layout.maximumWidth: Layout.preferredWidth

    TaskManager.VirtualDesktopInfo { id: vd }

    TaskManager.TasksModel {
        id: allTasks
        filterByVirtualDesktop: false
        filterByScreen: false
        filterByActivity: false
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortAlpha
        filterHidden: true
    }

    Plasma5Support.DataSource {
        id: shell
        engine: "executable"
        connectedSources: []
        onNewData: function (sourceName, data) { disconnectSource(sourceName) }
        function run(cmd) {
            if (cmd && cmd.length)
                connectSource(cmd)
        }
    }

    function deskId(index) {
        if (index < 0 || index >= vd.desktopIds.length)
            return ""
        return vd.desktopIds[index]
    }

    function deskName(index) {
        if (index < 0 || index >= vd.desktopNames.length)
            return i18n("Desktop %1", index + 1)
        return vd.desktopNames[index]
    }

    function isCurrent(index) {
        var id = deskId(index)
        if (id === "" || id === null || id === undefined)
            return false
        return String(vd.currentDesktop) === String(id)
    }

    function switchToIndex(index) {
        shell.run("qdbus6 org.kde.KWin /KWin org.kde.KWin.setCurrentDesktop " + (index + 1))
    }

    function onPrivateDesktop() {
        var ids = vd.desktopIds
        for (var i = 0; i < ids.length; i++) {
            if (String(ids[i]) === String(vd.currentDesktop))
                return i >= maxVisible
        }
        return false
    }

    /**
     * Does this task belong on deskId?
     * Empty / missing VirtualDesktops → false (no flash on all tiles).
     * On-all-desktops → false (same reason).
     */
    function isTaskOnDesktop(vds, onAll, deskId) {
        if (!deskId && deskId !== 0)
            return false
        if (onAll === true)
            return false
        if (vds === undefined || vds === null)
            return false

        var want = String(deskId)

        // Single value (some platforms)
        if (typeof vds === "string" || typeof vds === "number")
            return String(vds) === want

        // List
        if (vds.length === undefined)
            return String(vds) === want
        if (vds.length === 0)
            return false

        for (var i = 0; i < vds.length; i++) {
            if (String(vds[i]) === want)
                return true
        }
        return false
    }

    fullRepresentation: RowLayout {
        spacing: 2
        Layout.preferredHeight: Kirigami.Units.iconSizes.small + Kirigami.Units.gridUnit + 6
        Layout.minimumHeight: Layout.preferredHeight
        Layout.maximumHeight: Layout.preferredHeight

        Repeater {
            model: root.maxVisible

            Item {
                id: cell
                required property int index

                Layout.fillHeight: true
                Layout.preferredWidth: Kirigami.Units.gridUnit * 2.2
                Layout.minimumWidth: Layout.preferredWidth
                Layout.maximumWidth: Layout.preferredWidth

                readonly property var realDeskId: root.deskId(index)
                readonly property bool deskReady: realDeskId !== "" && realDeskId !== null && realDeskId !== undefined
                readonly property bool current: root.isCurrent(index)

                // Visible icon slots (bound to filtered delegates)
                property int shownCount: 0
                property int totalCount: 0

                function recount() {
                    var total = 0
                    var shown = 0
                    var n = iconRepeater.count
                    for (var i = 0; i < n; i++) {
                        var it = iconRepeater.itemAt(i)
                        if (!it || !it.belongs)
                            continue
                        total++
                        if (it.slotVisible)
                            shown++
                    }
                    cell.totalCount = total
                    cell.shownCount = shown
                }

                readonly property bool hasApps: totalCount > 0

                Rectangle {
                    anchors.fill: parent
                    radius: 4
                    color: {
                        if (cell.current) return Kirigami.Theme.highlightColor
                        if (mouse.containsMouse) return Kirigami.Theme.highlightColor
                        if (cell.hasApps) return Kirigami.Theme.alternateBackgroundColor
                        return "transparent"
                    }
                    opacity: {
                        if (cell.current) return 0.5
                        if (mouse.containsMouse) return 0.22
                        if (cell.hasApps) return 0.38
                        return 0
                    }
                    border.width: (!cell.current && cell.hasApps) ? 1 : 0
                    border.color: Kirigami.Theme.highlightColor
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 1
                    width: parent.width - 4

                    PlasmaComponents3.Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: (cell.index + 1).toString()
                        font.bold: cell.current || cell.hasApps
                        font.pointSize: Kirigami.Theme.smallFont.pointSize + 1
                        color: Kirigami.Theme.textColor
                    }

                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredHeight: Kirigami.Units.iconSizes.small
                        Layout.preferredWidth: parent.width
                        clip: true

                        Row {
                            id: iconsRow
                            anchors.centerIn: parent
                            spacing: 1

                            // Filter in the delegate — never use filterByVirtualDesktop
                            Repeater {
                                id: iconRepeater
                                model: allTasks

                                onCountChanged: Qt.callLater(cell.recount)

                                delegate: Item {
                                    id: del
                                    required property int index
                                    required property var model

                                    // Membership check — empty VDs => not belongs
                                    readonly property bool belongs: {
                                        if (!cell.deskReady)
                                            return false
                                        return root.isTaskOnDesktop(
                                            model.VirtualDesktops,
                                            model.IsOnAllVirtualDesktops,
                                            cell.realDeskId
                                        )
                                    }

                                    // Slot index among belonging tasks only — computed via parent recount is hard;
                                    // use sequential visible packing: width 0 if not in first maxIcons belonging.
                                    // Simpler: show all belonging but max maxIcons via cumulative.
                                    property bool slotVisible: false

                                    width: (belongs && slotVisible) ? Kirigami.Units.iconSizes.small : 0
                                    height: Kirigami.Units.iconSizes.small
                                    visible: width > 0
                                    clip: true

                                    Kirigami.Icon {
                                        anchors.fill: parent
                                        source: {
                                            if (del.model.decoration)
                                                return del.model.decoration
                                            if (del.model.AppIcon)
                                                return del.model.AppIcon
                                            return "window"
                                        }
                                        smooth: true
                                    }

                                    onBelongsChanged: cell.relayoutSlots()
                                    Component.onCompleted: cell.relayoutSlots()
                                }
                            }

                            PlasmaComponents3.Label {
                                visible: cell.totalCount > root.maxIcons
                                text: "+" + (cell.totalCount - root.maxIcons)
                                font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                                opacity: 0.9
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            visible: !cell.hasApps
                            width: 8
                            height: 2
                            radius: 1
                            color: Kirigami.Theme.textColor
                            opacity: cell.current ? 0.35 : 0.12
                        }
                    }
                }

                // Assign first maxIcons belonging delegates as slotVisible
                function relayoutSlots() {
                    var used = 0
                    var total = 0
                    var n = iconRepeater.count
                    for (var i = 0; i < n; i++) {
                        var it = iconRepeater.itemAt(i)
                        if (!it) continue
                        if (!it.belongs) {
                            it.slotVisible = false
                            continue
                        }
                        total++
                        if (used < root.maxIcons) {
                            it.slotVisible = true
                            used++
                        } else {
                            it.slotVisible = false
                        }
                    }
                    cell.totalCount = total
                    cell.shownCount = used
                }

                // Catch VirtualDesktops updates (often lag the first frames after map)
                Timer {
                    id: settleTimer
                    interval: 80
                    repeat: false
                    onTriggered: cell.relayoutSlots()
                }
                Connections {
                    target: allTasks
                    function onCountChanged() { settleTimer.restart(); cell.relayoutSlots() }
                    function onDataChanged() { settleTimer.restart() }
                    function onModelReset() { settleTimer.restart(); cell.relayoutSlots() }
                    function onRowsInserted() { settleTimer.restart() }
                    function onRowsRemoved() { settleTimer.restart(); cell.relayoutSlots() }
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.switchToIndex(cell.index)
                }

                PlasmaComponents3.ToolTip {
                    delay: 400
                    visible: mouse.containsMouse
                    text: {
                        var name = root.deskName(cell.index)
                        var n = cell.totalCount
                        if (n <= 0)
                            return name + "\n" + i18n("Empty — no apps")
                        var lines = [name, i18n("%1 running:", n)]
                        var shown = 0
                        var rcount = iconRepeater.count
                        for (var i = 0; i < rcount && shown < 8; i++) {
                            var it = iconRepeater.itemAt(i)
                            if (!it || !it.belongs)
                                continue
                            var nm = ""
                            if (it.model.display)
                                nm = String(it.model.display)
                            else if (it.model.AppName)
                                nm = String(it.model.AppName)
                            if (nm)
                                lines.push("• " + nm)
                            shown++
                        }
                        if (n > shown)
                            lines.push("…")
                        return lines.join("\n")
                    }
                }
            }
        }

        Rectangle {
            visible: root.onPrivateDesktop()
            Layout.preferredWidth: 8
            Layout.preferredHeight: 8
            Layout.alignment: Qt.AlignVCenter
            radius: 4
            color: Kirigami.Theme.positiveTextColor
            opacity: 0.85
            PlasmaComponents3.ToolTip {
                text: i18n("On Private — Meta+Shift+P to return")
            }
        }
    }
}
