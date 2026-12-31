import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.milou as Milou

// Content of the results window: provider items on top, then KRunner results
// (one view for a runner prefix mode, or one view per runner when the runner
// filter is on). Keyboard selection spans all of them.
Item {
    id: pane

    property var core

    readonly property int providerCount: providerList.count
    readonly property int milouCount: {
        let n = singleView.shown ? singleView.count : 0
        for (let i = 0; i < mainRepeater.count; ++i) {
            const v = mainRepeater.itemAt(i)
            if (v && v.shown) n += v.count
        }
        return n
    }
    readonly property Item mainResults: mainRepeater.count > 0 ? mainRepeater.itemAt(0) : null
    readonly property bool hasResults: providerCount > 0 || milouCount > 0

    // True while an active KRunner view is still collecting matches
    readonly property bool milouQuerying: {
        if (singleView.modeActive && singleView.querying) return true
        for (let i = 0; i < mainRepeater.count; ++i) {
            const v = mainRepeater.itemAt(i)
            if (v && v.modeActive && v.querying) return true
        }
        return false
    }
    readonly property var provider: core.currentProvider && core.currentProvider.active ? core.currentProvider : null
    readonly property bool providerBusy: !!(provider && provider.busy)
    readonly property bool usesKRunner: core.mode.kind === "default" || core.mode.kind === "runner"

    // `settled` turns true a moment after the query stopped changing. Status texts
    // ("Searching…", "Nothing found") wait for it, so they do not flash between
    // key presses while results are still arriving.
    property bool settled: false
    Timer {
        id: settleTimer
        interval: 250
        onTriggered: pane.settled = true
    }
    function unsettle() {
        settled = false
        settleTimer.restart()
    }
    onMilouQueryingChanged: if (milouQuerying) unsettle()
    onProviderBusyChanged: if (providerBusy) unsettle()

    readonly property string statusText: {
        if (hasResults) return ""
        if (providerBusy || milouQuerying) return settled ? i18n("Hledám…") : ""
        if (provider && provider.emptyText) return provider.emptyText
        if (usesKRunner && core.modeQuery.length > 0 && settled) {
            return core.cfg.terminalEnabled && core.mode.kind === "default"
                ? i18n("Nic nenalezeno · Ctrl+Enter spustí text v terminálu")
                : i18n("Nic nenalezeno")
        }
        return ""
    }

    // Whether the results window should be open (main.qml adds root.active)
    readonly property bool wantsPopup: (core.query.length > 0 || (core.historyMode && providerCount > 0))
        && (hasResults || statusText.length > 0)

    // null = automatic selection (first suitable view)
    property Item selectedView: null
    readonly property Item currentView: (selectedView && selectedView.shown && selectedView.count > 0)
        ? selectedView : autoView()

    readonly property real maxHeight: Kirigami.Units.gridUnit * Math.max(6, core.cfg.popupMaxHeight)
    // Never 0: a visible Plasma dialog with an empty main item logs
    // "trying to show an empty dialog" and misbehaves.
    implicitHeight: Math.max(Kirigami.Units.gridUnit * 2,
                             Math.min((hasResults ? flick.contentHeight : 0)
                                      + (statusLabel.shown ? statusLabel.implicitHeight + Kirigami.Units.largeSpacing * 2 : 0)
                                      + (footer.shown ? footer.implicitHeight + Kirigami.Units.smallSpacing * 2 : 0),
                                      maxHeight))
    height: implicitHeight

    function views() {
        const list = [singleView]
        for (let i = 0; i < mainRepeater.count; ++i) {
            const v = mainRepeater.itemAt(i)
            if (v) list.push(v)
        }
        return list
    }

    function autoView() {
        const kind = core.mode.kind
        if (kind === "runner") {
            return singleView.shown ? singleView : null
        }
        if (kind === "default") {
            if (providerList.count > 0 && core.providerItems.length > 0 && core.providerItems[0].preselect) {
                return providerList
            }
            for (let i = 0; i < mainRepeater.count; ++i) {
                const v = mainRepeater.itemAt(i)
                if (v && v.shown) return v
            }
        }
        return providerList.count > 0 ? providerList : null
    }

    function orderedViews() {
        return [providerList].concat(views()).filter(v => v && v.shown && v.count > 0)
    }

    // Only the selected KRunner view may show its highlight
    function syncSelection() {
        for (const v of views()) {
            if (v !== currentView && v.currentIndex !== -1) {
                v.currentIndex = -1
            } else if (v === currentView && v.currentIndex < 0 && v.count > 0) {
                v.currentIndex = 0
            }
        }
    }
    onCurrentViewChanged: syncSelection()

    // Moves the selection by `delta` rows across all views. A single step wraps around
    // at the ends; larger steps (PageUp/PageDown) stop at the first/last row.
    function moveSelection(delta) {
        const vs = orderedViews()
        if (vs.length === 0) return
        let i = vs.indexOf(currentView)
        if (i < 0) {
            selectedView = vs[0]
            vs[0].currentIndex = 0
            syncSelection()
            ensureVisible()
            return
        }
        const step = delta > 0 ? 1 : -1
        for (let n = Math.abs(delta); n > 0; --n) {
            const v = vs[i]
            const next = v.currentIndex + step
            if (next >= 0 && next < v.count) {
                v.currentIndex = next
            } else {
                const ni = i + step
                if (ni < 0 || ni >= vs.length) {
                    if (Math.abs(delta) > 1) break
                }
                i = (ni + vs.length) % vs.length
                selectedView = vs[i]
                vs[i].currentIndex = step > 0 ? 0 : vs[i].count - 1
            }
        }
        syncSelection()
        ensureVisible()
    }

    function ensureVisible() {
        const v = currentView
        if (!v || !v.currentItem) return
        const top = v.y + v.currentItem.y
        const bottom = top + v.currentItem.height
        if (top < flick.contentY) {
            flick.contentY = top
        } else if (bottom > flick.contentY + flick.height) {
            flick.contentY = bottom - flick.height
        }
    }

    function currentProviderItem() {
        return currentView === providerList ? core.providerItems[providerList.currentIndex] : null
    }

    // Runs the first KRunner result as soon as it is available
    function queueRun() {
        if (core.mode.kind === "runner") {
            singleView.runCurrentIndex(null)
        } else if (core.mode.kind === "default" && mainResults) {
            mainResults.runCurrentIndex(null)
        }
    }

    function handleReturn(event) {
        const mods = event.modifiers
        event.accepted = true
        if (mods & Qt.ControlModifier) {
            core.runQueryInTerminal()
            return
        }
        const v = currentView
        if (v === providerList) {
            const index = providerList.currentIndex
            const item = core.providerItems[index]
            const provider = core.currentProvider
            if (!item || !provider) return
            const actions = core.cfg.actionsEnabled ? (item.actions || []) : []
            if ((mods & Qt.ShiftModifier) && actions.length > 0) {
                provider.runAction(index, 0)
            } else if ((mods & Qt.AltModifier) && actions.length > 1) {
                provider.runAction(index, 1)
            } else {
                provider.activate(index, mods)
            }
        } else if (v) {
            if ((mods & Qt.AltModifier) && v.currentItem && v.currentItem.actions && v.currentItem.actions.length > 1) {
                v.runAction(1)
            } else {
                v.runCurrentIndex(event)
            }
        } else if (usesKRunner) {
            queueRun()
        }
    }

    function recordMilou(view) {
        const item = view.currentItem
        let icon = ""
        try {
            if (item && typeof item.model.decoration === "string") icon = item.model.decoration
        } catch (e) {}
        core.addHistory({
            kind: "query",
            key: core.query,
            text: item && item.displayText ? item.displayText : core.query,
            subtext: core.query,
            icon: icon
        })
    }

    // A KRunner view that was hovered with the mouse becomes the selected one, so that
    // only one row in the window is highlighted.
    function takeSelection(view, hovered) {
        if (hovered && view.currentIndex >= 0 && currentView !== view) {
            selectedView = view
        }
    }

    Connections {
        target: pane.core
        function onQueryChanged() {
            pane.selectedView = null
            flick.contentY = 0
            pane.unsettle()
        }
    }

    Component.onCompleted: core.pane = pane
    Component.onDestruction: if (core.pane === pane) core.pane = null

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Flickable {
            id: flick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: column.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            visible: pane.hasResults

            PlasmaComponents3.ScrollBar.vertical: PlasmaComponents3.ScrollBar {}

            Column {
                id: column
                width: flick.width

                ResultsList {
                    id: providerList
                    width: parent.width
                    readonly property bool shown: count > 0
                    height: shown ? contentHeight : 0
                    visible: shown
                    items: pane.core.providerItems
                    pattern: pane.core.modeQuery
                    selected: pane.currentView === providerList
                    showHeaders: pane.core.cfg.showCategoryHeaders
                    highlightMatches: pane.core.cfg.highlightMatches
                    showActions: pane.core.cfg.actionsEnabled
                    onItemsChanged: currentIndex = items.length > 0 ? 0 : -1
                    onItemClicked: index => {
                        currentIndex = index
                        if (pane.core.currentProvider) pane.core.currentProvider.activate(index, 0)
                    }
                    onActionClicked: (index, actionIndex) => {
                        if (pane.core.currentProvider) pane.core.currentProvider.runAction(index, actionIndex)
                    }
                }

                Milou.ResultsView {
                    id: singleView
                    width: parent.width
                    height: shown ? contentHeight : 0
                    interactive: false
                    readonly property bool modeActive: pane.core.active && pane.core.mode.kind === "runner"
                    // Own flag instead of `visible`, which also depends on the (hidden) window
                    readonly property bool shown: modeActive && count > 0
                    visible: shown
                    singleRunner: pane.core.mode.kind === "runner" ? pane.core.mode.runner : ""
                    // The windows runner lists all windows only for its "window" keyword
                    queryString: !modeActive ? ""
                        : (pane.core.modeQuery.length === 0 && pane.core.mode.runner === "windows") ? "window"
                        : pane.core.modeQuery
                    onActivated: {
                        pane.recordMilou(singleView)
                        pane.core.reset()
                    }
                    onUpdateQueryString: (text, pos) => pane.core.setQuery(pane.core.mode.prefix + text)
                    onCountChanged: pane.syncSelection()
                    onCurrentIndexChanged: pane.takeSelection(singleView, singleHover.hovered)
                    HoverHandler { id: singleHover }
                }

                Repeater {
                    id: mainRepeater
                    // One view for all runners, or one per selected runner in the configured order
                    model: pane.core.cfg.runnerFilterEnabled && pane.core.cfg.runnerFilter.length > 0
                        ? pane.core.cfg.runnerFilter : [""]

                    Milou.ResultsView {
                        id: mainView
                        required property string modelData
                        width: column.width
                        height: shown ? contentHeight : 0
                        interactive: false
                        // With an active browser the web result comes first and KRunner results follow
                        readonly property bool modeActive: pane.core.active
                            && (pane.core.mode.kind === "default" || pane.core.mode.browser === true)
                        readonly property bool shown: modeActive && count > 0
                        visible: shown
                        singleRunner: modelData
                        queryString: modeActive ? pane.core.query : ""
                        onActivated: {
                            pane.recordMilou(mainView)
                            pane.core.reset()
                        }
                        onUpdateQueryString: (text, pos) => pane.core.setQuery(text)
                        onCountChanged: pane.syncSelection()
                        onCurrentIndexChanged: pane.takeSelection(mainView, mainHover.hovered)
                        HoverHandler { id: mainHover }
                    }
                }
            }
        }

        RowLayout {
            id: statusLabel
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.largeSpacing
            readonly property bool shown: !pane.hasResults && pane.statusText.length > 0
            visible: shown
            spacing: Kirigami.Units.smallSpacing

            Item { Layout.fillWidth: true }
            PlasmaComponents3.BusyIndicator {
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                visible: pane.providerBusy || pane.milouQuerying
                running: visible
            }
            PlasmaComponents3.Label {
                Layout.maximumWidth: pane.width - Kirigami.Units.gridUnit * 3
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                textFormat: Text.PlainText
                opacity: 0.7
                text: pane.statusText
            }
            Item { Layout.fillWidth: true }
        }

        // Keyboard hints relevant to the current selection
        Flow {
            id: footer
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.largeSpacing
            readonly property bool shown: pane.core.cfg.showFooterHints && pane.hasResults
            visible: shown

            readonly property var hints: {
                const item = pane.currentProviderItem()
                const list = [["↵", i18n("spustit")]]
                if (pane.core.cfg.actionsEnabled && ((item && item.actions && item.actions.length > 0)
                        || (pane.currentView && pane.currentView !== providerList))) {
                    list.push(["⇧↵", i18n("akce")])
                }
                if (pane.core.cfg.terminalEnabled) list.push(["Ctrl+↵", i18n("v terminálu")])
                if ((item && item.completion) || pane.core.ghostSuggestion.length > 0) list.push(["Tab", i18n("doplnit")])
                list.push(["↑↓", i18n("výběr")])
                list.push(["Esc", i18n("zavřít")])
                return list
            }

            Repeater {
                model: footer.hints
                RowLayout {
                    required property var modelData
                    spacing: Kirigami.Units.smallSpacing
                    Rectangle {
                        implicitWidth: keyLabel.implicitWidth + Kirigami.Units.smallSpacing * 2
                        implicitHeight: keyLabel.implicitHeight
                        radius: Kirigami.Units.smallSpacing * 0.75
                        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.1)
                        PlasmaComponents3.Label {
                            id: keyLabel
                            anchors.centerIn: parent
                            text: modelData[0]
                            font: Kirigami.Theme.smallFont
                        }
                    }
                    PlasmaComponents3.Label {
                        text: modelData[1]
                        font: Kirigami.Theme.smallFont
                        opacity: 0.7
                    }
                }
            }
        }
    }
}
