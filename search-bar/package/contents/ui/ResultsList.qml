import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

import "../code/util.js" as Util

// List of provider result items (see docs/ARCHITECTURE.md). Selection is driven
// by the core through `currentIndex`; the view is not interactive by itself so
// that it can be stacked with the KRunner result views in one scroll area.
ListView {
    id: list

    property var items: []
    property string pattern: ""
    property bool showHeaders: true
    property bool highlightMatches: true
    property bool showActions: true
    property bool selected: false

    signal itemClicked(int index)
    signal actionClicked(int index, int actionIndex)

    model: items
    interactive: false
    implicitHeight: contentHeight
    currentIndex: -1

    delegate: Item {
        id: row

        required property var modelData
        required property int index

        readonly property bool isCurrent: ListView.isCurrentItem && list.selected
        readonly property bool hovered: content.containsMouse
        // Header only where a new category starts (guarded: the model may be ahead of the view)
        readonly property bool headerVisible: list.showHeaders && !!modelData.category
            && (index === 0 || !list.items[index - 1] || list.items[index - 1].category !== modelData.category)
        readonly property var actions: list.showActions && modelData.actions ? modelData.actions : []
        readonly property color textColor: isCurrent ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor

        width: ListView.view ? ListView.view.width : list.width
        height: (headerVisible ? header.implicitHeight : 0) + content.height

        PlasmaExtras.Heading {
            id: header
            visible: row.headerVisible
            level: 5
            opacity: 0.7
            text: row.modelData.category || ""
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Kirigami.Units.largeSpacing
            topPadding: row.index === 0 ? Kirigami.Units.smallSpacing : Kirigami.Units.largeSpacing
            bottomPadding: Kirigami.Units.smallSpacing
        }

        MouseArea {
            id: content
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: Kirigami.Units.smallSpacing
            anchors.rightMargin: Kirigami.Units.smallSpacing
            height: Math.max(layout.implicitHeight + Kirigami.Units.smallSpacing * 2,
                             Kirigami.Units.iconSizes.medium + Kirigami.Units.smallSpacing * 2)
            hoverEnabled: true
            onClicked: list.itemClicked(row.index)

            // Drawn per row (not as ListView.highlight) so it does not cover the category header.
            // The selected row uses the highlight style; hover is a lighter variant of it.
            PlasmaExtras.Highlight {
                anchors.fill: parent
                visible: row.isCurrent || content.containsMouse
                hovered: content.containsMouse && !row.isCurrent
                pressed: content.pressed
            }

            RowLayout {
                id: layout
                anchors.fill: parent
                anchors.leftMargin: Kirigami.Units.largeSpacing
                anchors.rightMargin: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.largeSpacing

                Kirigami.Icon {
                    source: row.modelData.icon || ""
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    // Overflowing titles are elided at rest and scroll in an infinite,
                    // seamless loop while hovered (a cloned segment placed right after the
                    // original, looped back to x:0). The loop starts after a short rest.
                    Item {
                        id: titleClip
                        Layout.fillWidth: true
                        implicitHeight: titleLabel.implicitHeight
                        clip: true

                        readonly property int titleFormat: list.highlightMatches ? Text.StyledText : Text.PlainText
                        readonly property string titleText: list.highlightMatches
                            ? Util.highlight(row.modelData.text || "",
                                             row.modelData.highlight !== undefined ? row.modelData.highlight : list.pattern)
                            : (row.modelData.text || "")
                        readonly property bool overflowing: titleLabel.implicitWidth > titleClip.width
                        property bool hoverReady: false
                        readonly property bool marquee: hoverReady && overflowing

                        // One-shot: fires once after the pointer has rested on an overflowing row
                        Timer {
                            interval: 250
                            running: content.containsMouse && titleClip.overflowing && !titleClip.hoverReady
                            onTriggered: titleClip.hoverReady = true
                        }

                        Connections {
                            target: content
                            function onContainsMouseChanged() {
                                if (!content.containsMouse) {
                                    titleClip.hoverReady = false
                                }
                            }
                        }

                        onMarqueeChanged: if (!marquee) marqueeRow.x = 0

                        PlasmaComponents3.Label {
                            anchors.fill: parent
                            visible: !titleClip.marquee
                            elide: Text.ElideRight
                            textFormat: titleClip.titleFormat
                            text: titleClip.titleText
                            color: row.textColor
                        }

                        Row {
                            id: marqueeRow
                            visible: titleClip.marquee
                            spacing: Kirigami.Units.largeSpacing * 1.5

                            PlasmaComponents3.Label {
                                id: titleLabel
                                textFormat: titleClip.titleFormat
                                text: titleClip.titleText
                                wrapMode: Text.NoWrap
                                color: row.textColor
                            }
                            PlasmaComponents3.Label {
                                textFormat: titleClip.titleFormat
                                text: titleClip.titleText
                                wrapMode: Text.NoWrap
                                color: row.textColor
                            }

                            NumberAnimation on x {
                                running: titleClip.marquee
                                loops: Animation.Infinite
                                from: 0
                                to: -(titleLabel.implicitWidth + marqueeRow.spacing)
                                duration: Math.max(3200, Math.min(18000,
                                    (titleLabel.implicitWidth + marqueeRow.spacing) * 1000 / 16))
                            }
                        }
                    }

                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        visible: text.length > 0
                        elide: Text.ElideMiddle
                        font: Kirigami.Theme.smallFont
                        opacity: 0.7
                        color: row.textColor
                        text: row.modelData.subtext || ""
                    }
                }

                Repeater {
                    model: row.actions
                    PlasmaComponents3.ToolButton {
                        required property var modelData
                        required property int index
                        visible: row.isCurrent || content.containsMouse
                        icon.name: modelData.icon || ""
                        display: PlasmaComponents3.AbstractButton.IconOnly
                        text: modelData.text || ""
                        Layout.alignment: Qt.AlignVCenter
                        PlasmaComponents3.ToolTip.text: text + (index === 0 ? "  (Shift+Enter)" : index === 1 ? "  (Alt+Enter)" : "")
                        PlasmaComponents3.ToolTip.visible: hovered
                        PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                        onClicked: list.actionClicked(row.index, index)
                    }
                }
            }
        }
    }
}
