import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: root

    property alias cfg_fieldWidth: fieldWidthSpin.value
    property alias cfg_spacing: spacingSpin.value
    property alias cfg_popupMaxHeight: heightSpin.value
    property alias cfg_showShortcutHint: shortcutHintCheck.checked
    property alias cfg_showFooterHints: footerCheck.checked
    property alias cfg_highlightMatches: highlightCheck.checked
    property alias cfg_showCategoryHeaders: headersCheck.checked
    property alias cfg_actionsEnabled: actionsCheck.checked
    property alias cfg_ghostTextEnabled: ghostTextCheck.checked
    property alias cfg_escClearsFirst: escClearsCheck.checked

    property alias cfg_browserModeEnabled: browserModeCheck.checked
    property alias cfg_browserEngine: browserEngineField.text

    Kirigami.FormLayout {
        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Vzhled")
        }

        QQC2.SpinBox {
            id: fieldWidthSpin
            Kirigami.FormData.label: i18n("Šířka pole v panelu:")
            QQC2.ToolTip.text: i18n("V jednotkách mřížky (1 jednotka ≈ výška řádku textu)")
            QQC2.ToolTip.visible: hovered
            from: 12
            to: 60
            stepSize: 1
        }

        QQC2.SpinBox {
            id: spacingSpin
            Kirigami.FormData.label: i18n("Mezera okolo pole (px):")
            from: 0
            to: 32
            stepSize: 1
        }

        QQC2.SpinBox {
            id: heightSpin
            Kirigami.FormData.label: i18n("Max. výška výsledků (řádky):")
            from: 6
            to: 60
            stepSize: 1
        }

        QQC2.CheckBox {
            id: shortcutHintCheck
            Kirigami.FormData.label: i18n("Prázdné pole:")
            text: i18n("Zobrazovat klávesovou zkratku")
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Výsledky")
        }

        QQC2.CheckBox {
            id: headersCheck
            Kirigami.FormData.label: i18n("Zobrazení:")
            text: i18n("Nadpisy kategorií")
        }

        QQC2.CheckBox {
            id: highlightCheck
            text: i18n("Zvýrazňovat shodu s dotazem")
        }

        QQC2.CheckBox {
            id: footerCheck
            text: i18n("Nápověda klávesových zkratek pod výsledky")
        }

        QQC2.CheckBox {
            id: actionsCheck
            Kirigami.FormData.label: i18n("Akce:")
            text: i18n("Tlačítka akcí u výsledků a Shift/Alt+Enter")
        }

        QQC2.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: i18n("Akce jsou např. „Otevřít složku“, „Kopírovat cestu“ nebo „Spustit jako root“. Shift+Enter spustí první akci vybraného výsledku, Alt+Enter druhou.")
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Chování")
        }

        QQC2.CheckBox {
            id: ghostTextCheck
            Kirigami.FormData.label: i18n("Psaní:")
            text: i18n("Našeptávat dokončení z historie přímo v poli")
        }

        QQC2.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            enabled: ghostTextCheck.checked
            text: i18n("Návrh se zobrazí šedě za kurzorem; šipka → nebo End ho přijme.")
        }

        QQC2.CheckBox {
            id: escClearsCheck
            Kirigami.FormData.label: i18n("Klávesa Esc:")
            text: i18n("První Esc vymaže text, druhý zavře výsledky")
        }

        QQC2.CheckBox {
            id: browserModeCheck
            Kirigami.FormData.label: i18n("Aktivní prohlížeč:")
            text: i18n("Pole slouží jako adresní řádek prohlížeče")
        }

        QQC2.TextField {
            id: browserEngineField
            Kirigami.FormData.label: i18n("Vyhledávač v prohlížeči:")
            enabled: browserModeCheck.checked
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Klávesová zkratka")
        }

        QQC2.Label {
            Kirigami.FormData.label: i18n("Globální zkratka:")
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.WordWrap
            text: i18n("Výchozí je Ctrl+K. Změníte ji na stránce „Klávesové zkratky“ v tomto dialogu (v seznamu stránek vlevo).")
        }
    }
}
