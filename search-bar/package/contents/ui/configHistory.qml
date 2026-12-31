import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasmoid

KCM.SimpleKCM {
    id: root

    property alias cfg_historyEnabled: enabledCheck.checked
    property alias cfg_historyShowOnFocus: showOnFocusCheck.checked
    property alias cfg_historyMax: maxSpin.value

    // "history" is deliberately not exposed as cfg_history: the widget keeps adding
    // entries while this dialog is open and Apply would write back the stale copy
    // taken when the page was opened. Clearing is applied in saveConfig() instead,
    // which the dialog calls before it copies the cfg_ properties.
    property bool clearPending: false
    readonly property bool unsavedChanges: clearPending

    readonly property int storedCount: {
        const config = typeof Plasmoid !== "undefined" && Plasmoid ? Plasmoid.configuration : null
        return config && config.history ? config.history.length : 0
    }

    function saveConfig() {
        if (clearPending && Plasmoid && Plasmoid.configuration) {
            Plasmoid.configuration.history = []
        }
        clearPending = false
    }

    Kirigami.FormLayout {
        QQC2.CheckBox {
            id: enabledCheck
            Kirigami.FormData.label: i18n("Historie:")
            text: i18n("Pamatovat si nedávno spuštěné položky")
        }

        QQC2.CheckBox {
            id: showOnFocusCheck
            enabled: enabledCheck.checked
            text: i18n("Zobrazit nedávné položky po kliknutí do prázdného pole")
        }

        QQC2.SpinBox {
            id: maxSpin
            Kirigami.FormData.label: i18n("Maximální počet položek:")
            enabled: enabledCheck.checked
            from: 1
            to: 100
            stepSize: 1
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Uložených položek:")
            spacing: Kirigami.Units.smallSpacing

            QQC2.Label {
                text: root.clearPending ? i18n("0 (po použití)") : String(root.storedCount)
            }

            QQC2.Button {
                icon.name: "edit-clear-history"
                text: i18n("Vymazat historii")
                enabled: !root.clearPending && root.storedCount > 0
                onClicked: root.clearPending = true
            }
        }
    }
}
