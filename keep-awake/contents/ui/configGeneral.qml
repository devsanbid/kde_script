import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_restoreOnStart: restoreOnStart.checked
    property alias cfg_inhibitSleep: inhibitSleep.checked
    property alias cfg_inhibitScreen: inhibitScreen.checked
    property alias cfg_nudgeIntervalSec: nudgeInterval.value

    Kirigami.FormLayout {
        QQC2.CheckBox {
            id: restoreOnStart
            Kirigami.FormData.label: i18n("Session")
            text: i18n("Restore keep-awake after login if it was on")
        }
        QQC2.CheckBox {
            id: inhibitSleep
            Kirigami.FormData.label: i18n("Inhibit")
            text: i18n("Prevent system sleep / suspend")
        }
        QQC2.CheckBox {
            id: inhibitScreen
            text: i18n("Prevent screen blanking / turn-off")
        }
        QQC2.SpinBox {
            id: nudgeInterval
            Kirigami.FormData.label: i18n("Activity nudge (sec)")
            from: 0
            to: 600
            stepSize: 5
            editable: true
            // 0 disables periodic SimulateUserActivity
        }
        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("When enabled from the panel, Keep Awake blocks sleep and/or screen power saving until you toggle it off.")
            opacity: 0.8
        }
    }
}
