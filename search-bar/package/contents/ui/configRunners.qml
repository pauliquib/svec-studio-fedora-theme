import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: root

    property alias cfg_runnerFilterEnabled: enabledCheck.checked
    property var cfg_runnerFilter: []

    // Plain JS array of ids; the saved StringList may arrive as a list type
    function ids() {
        return Array.prototype.slice.call(cfg_runnerFilter || []).map(String)
    }

    InstalledRunners {
        id: installedRunners
    }

    function nameOf(id) {
        for (const r of installedRunners.runners) {
            if (r.id === id) return r.name
        }
        return installedRunners.nameFor(id, id)
    }

    // Always assign a new array so the configuration dialog notices the change
    function move(index, delta) {
        const list = ids()
        const target = index + delta
        if (target < 0 || target >= list.length) return
        const item = list.splice(index, 1)[0]
        list.splice(target, 0, item)
        cfg_runnerFilter = list
    }

    function remove(index) {
        const list = ids()
        list.splice(index, 1)
        cfg_runnerFilter = list
    }

    function add(id) {
        const list = ids()
        if (!id || list.indexOf(id) >= 0) return
        cfg_runnerFilter = list.concat([id])
    }

    ColumnLayout {
        id: layout
        spacing: Kirigami.Units.largeSpacing

        QQC2.CheckBox {
            id: enabledCheck
            text: i18n("Používat jen vybrané runnery KRunneru v tomto pořadí")
        }

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: i18n("Když je volba vypnutá, použijí se všechny runnery povolené v Nastavení systému → Hledání. Když je zapnutá, výsledky se zobrazí jen z níže uvedených runnerů, seskupené v uvedeném pořadí.")
        }

        Repeater {
            model: root.ids()

            RowLayout {
                required property string modelData
                required property int index
                Layout.fillWidth: true
                enabled: enabledCheck.checked

                QQC2.Label {
                    text: (index + 1) + "."
                    opacity: 0.6
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 1.5
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: root.nameOf(modelData) + "  (" + modelData + ")"
                }
                QQC2.ToolButton {
                    icon.name: "arrow-up"
                    enabled: index > 0
                    onClicked: root.move(index, -1)
                    QQC2.ToolTip.text: i18n("Posunout nahoru")
                    QQC2.ToolTip.visible: hovered
                }
                QQC2.ToolButton {
                    icon.name: "arrow-down"
                    enabled: index < (root.cfg_runnerFilter || []).length - 1
                    onClicked: root.move(index, 1)
                    QQC2.ToolTip.text: i18n("Posunout dolů")
                    QQC2.ToolTip.visible: hovered
                }
                QQC2.ToolButton {
                    icon.name: "list-remove"
                    onClicked: root.remove(index)
                    QQC2.ToolTip.text: i18n("Odebrat")
                    QQC2.ToolTip.visible: hovered
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            enabled: enabledCheck.checked

            QQC2.ComboBox {
                id: addCombo
                Layout.fillWidth: true
                textRole: "text"
                valueRole: "value"
                model: {
                    const used = root.ids()
                    return installedRunners.runners
                        .filter(r => used.indexOf(r.id) < 0)
                        .map(r => ({ value: r.id, text: r.name + "  (" + r.id + ")" }))
                }
                displayText: count > 0 ? currentText
                    : !installedRunners.loaded ? i18n("Načítám seznam runnerů…")
                    : i18n("Žádné další runnery")
            }
            QQC2.Button {
                icon.name: "list-add"
                text: i18n("Přidat")
                enabled: addCombo.count > 0 && addCombo.currentIndex >= 0
                onClicked: root.add(addCombo.currentValue)
            }
        }
    }
}
