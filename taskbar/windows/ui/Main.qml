/*
 * Icon-only task bar. The hovered icon grows into a pill with its label.
 * Motion and drawing are taken over from the Plasma widget
 * (svec-studio_taskbar/package/contents/ui/main.qml):
 *   - every icon sits in a fixed slot; the chip grows from the slot center
 *   - expand (0–1) drives width, label width and pill tint
 *   - an expanding chip nudges neighbors outward by half of its growth
 *   - targets come from the pointer distance to slot centers, currents chase
 *     targets per frame
 */
import QtQuick

import "legibility.js" as Legibility

Item {
    id: root

    required property var backend
    required property var tasks

    // Width the bar needs; the window follows it
    readonly property real mainLength: rail.mainLength
    onMainLengthChanged: backend.place()

    readonly property var cfg: backend.config
    readonly property color textColor: backend.theme.textColor
    readonly property color backgroundColor: backend.theme.backgroundColor
    readonly property color accentColor: backend.theme.accentColor

    // ---- geometry (web: slot 2.35rem, logo 1.85rem, gap 0.45rem) ------------

    readonly property int thickness: height
    readonly property int iconSize: cfg.iconSize > 0
        ? Math.min(cfg.iconSize, thickness)
        : Math.max(16, Math.round(thickness * 0.66))
    readonly property int slotSize: Math.min(thickness, Math.round(iconSize * 1.27))
    readonly property int spacing: Math.round(slotSize * ([0.1, 0.19, 0.32][cfg.iconSpacing] ?? 0.19))
    readonly property int labelGap: Math.round(slotSize * 0.19)
    readonly property int chipPadding: Math.round((slotSize - iconSize) / 2)
    readonly property int labelEndPadding: labelGap

    // 0 off, 1 contrast outline, 2 backdrop behind the label, 3 both
    readonly property bool useShadow: cfg.legibilityMode === 1 || cfg.legibilityMode === 3
    readonly property bool useBackdrop: cfg.legibilityMode === 2 || cfg.legibilityMode === 3
    readonly property color labelColor: cfg.accentLabels ? accentColor : textColor
    readonly property color outlineColor: Legibility.outlineColor(cfg.outlineColorMode, cfg.outlineCustomColor,
                                                                  labelColor, cfg.outlineOpacity)

    Item {
        id: rail
        width: parent.width
        height: parent.height

        // Auto-hide: slides in from the screen edge
        readonly property bool shown: root.backend.shown
        y: shown ? 0 : height
        opacity: shown ? 1 : 0
        onShownChanged: {
            clearTargets()
            // Animations stand still while hidden: start without leftovers of the last label
            if (shown) {
                for (const c of chips()) setExpand(c, 0)
                syncNudges()
            }
        }
        Behavior on y {
            enabled: !root.backend.theme.reducedMotion
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
            enabled: !root.backend.theme.reducedMotion
            NumberAnimation { duration: 140 }
        }

        readonly property int count: repeater.count
        readonly property real railLength: count * root.slotSize + Math.max(0, count - 1) * root.spacing
        // Free space on each side so a fully grown pill never leaves the bar
        readonly property int reserve: root.cfg.showLabels && count > 0
            ? Math.ceil((root.cfg.maxLabelWidth + root.labelGap + root.labelEndPadding) / 2) : 0
        readonly property real mainLength: railLength + 2 * reserve
        readonly property real offset: Math.max(0, (width - mainLength) * ([0, 0.5, 1][root.cfg.alignment] ?? 0.5))

        // Web values 56 / 110 / 28 px against a 37.6 px slot
        readonly property real fullRadius: root.slotSize * 1.5
        readonly property real fadeRadius: root.slotSize * 2.9
        // Equal hover zones: each icon owns one slot pitch of its resting position,
        // so a long label cannot swallow its neighbours
        readonly property bool equalZones: root.cfg.equalHoverZones
        readonly property real zoneHalf: (root.slotSize + root.spacing) / 2
        readonly property real stickyBias: root.slotSize * (equalZones ? 0.2 : 0.75)

        property int stickyIndex: -1

        function chips() {
            const list = []
            for (let i = 0; i < repeater.count; i++) {
                const c = repeater.itemAt(i)
                if (c) list.push(c)
            }
            return list
        }

        function chipAtPosition(position) {
            for (const c of chips()) {
                if (c.position === position) return c
            }
            return null
        }

        // Topmost chip whose (grown) area contains the point
        function chipUnder(px) {
            let best = null
            for (const c of chips()) {
                if (px >= c.x && px <= c.x + c.width && (!best || c.expand > best.expand)) best = c
            }
            return best
        }

        // Chip that clicks apply to: the hovered (expanded) one while the pointer
        // is in its zone, otherwise the chip under the pointer
        function chipAt(px) {
            if (!equalZones) return chipUnder(px)
            const list = chips()
            const sticky = stickyIndex >= 0 ? list[stickyIndex] : null
            if (sticky && Math.abs(px - sticky.slotCenter) <= zoneHalf + stickyBias) return sticky
            for (const c of list) {
                if (Math.abs(px - c.slotCenter) <= zoneHalf) return c
            }
            return chipUnder(px)
        }

        function setExpand(c, value) {
            const v = Math.max(0, Math.min(1, value))
            c.expand = v
            // Label fades in ahead of full width so text is readable sooner
            c.labelOpacity = v <= 0 ? 0 : Math.min(1, 0.25 + v * 0.9)
        }

        function syncNudges() {
            const list = chips()
            for (const target of list) {
                let nudge = 0
                for (const other of list) {
                    if (other === target) continue
                    const half = other.expand * other.grow * 0.5
                    nudge += other.position < target.position ? half : -half
                }
                target.nudge = nudge
            }
        }

        function tick(frameTime) {
            // Rates are tuned per 60 Hz frame on the web; scale to real frame time
            const frames = Math.max(0.25, Math.min(4, frameTime * 60))
            let needsMore = false
            for (const c of chips()) {
                const delta = c.target - c.expand
                if (Math.abs(delta) < 0.0015) {
                    setExpand(c, c.target)
                    continue
                }
                // Reach full readability quickly; ease out more slowly when leaving
                const base = Math.min(0.9, (delta > 0 ? 0.22 : 0.12) * root.cfg.hoverAnimationSpeed / 100)
                const rate = 1 - Math.pow(1 - base, frames)
                setExpand(c, c.expand + delta * rate)
                needsMore = true
            }
            syncNudges()
            if (!needsMore) ticker.stop()
        }

        function kick() {
            if (root.backend.theme.reducedMotion) {
                for (const c of chips()) setExpand(c, c.target)
                syncNudges()
                return
            }
            if (!ticker.running) ticker.start()
        }

        function pointAt(p) {
            const list = chips()
            const dists = []
            let nearest = -1
            let nearestDist = Infinity

            for (let i = 0; i < list.length; i++) {
                const d = Math.abs(p - list[i].slotCenter)
                dists[i] = d
                if (d < nearestDist) {
                    nearestDist = d
                    nearest = i
                }
            }

            // Keep the sticky item until another one is clearly closer
            if (stickyIndex >= 0 && stickyIndex < list.length && dists[stickyIndex] < fadeRadius) {
                const stickyDist = dists[stickyIndex]
                if (nearest !== stickyIndex && nearestDist > stickyDist - stickyBias) {
                    nearest = stickyIndex
                    nearestDist = stickyDist
                }
            }

            // Classic zones: prefer the chip under the cursor (covers the expanded label area)
            const under = equalZones ? null : chipUnder(p)
            if (under) {
                nearest = list.indexOf(under)
                nearestDist = Math.min(dists[nearest], fullRadius)
            }

            // Near the border of the hovered zone, hand over gradually: the hovered
            // pill shrinks while the neighbour on that side grows, meeting at 50/50
            let blendIndex = -1
            let blend = 0
            if (equalZones && root.cfg.hoverTransition && nearest >= 0 && nearestDist <= fullRadius) {
                const off = p - list[nearest].slotCenter
                const band = Math.max(0.05, root.cfg.hoverTransitionWidth / 100)
                const d = Math.max(0, Math.min(1, (Math.abs(off) / zoneHalf - (1 - band)) / band))
                const neighbour = d > 0 ? chipAtPosition(list[nearest].position + (off < 0 ? -1 : 1)) : null
                if (neighbour) {
                    blendIndex = list.indexOf(neighbour)
                    blend = 0.5 * d * d * (3 - 2 * d)
                }
            }

            for (let j = 0; j < list.length; j++) {
                if (j === blendIndex) {
                    list[j].target = blend
                } else if (j !== nearest || nearestDist >= fadeRadius) {
                    list[j].target = 0
                } else if (nearestDist <= fullRadius) {
                    list[j].target = 1 - blend
                } else {
                    const t = 1 - (nearestDist - fullRadius) / (fadeRadius - fullRadius)
                    list[j].target = t * t * (3 - 2 * t)
                }
            }

            stickyIndex = nearestDist < fadeRadius ? nearest : -1
            kick()
        }

        function clearTargets() {
            stickyIndex = -1
            for (const c of chips()) c.target = 0
            kick()
        }

        FrameAnimation {
            id: ticker
            onTriggered: rail.tick(frameTime)
        }

        Repeater {
            id: repeater
            model: root.tasks
            onItemAdded: {
                rail.stickyIndex = -1
                rail.syncNudges()
            }
            onItemRemoved: {
                rail.stickyIndex = -1
                rail.syncNudges()
            }

            delegate: Item {
                id: chip
                objectName: "chip"

                required property int index
                required property string title
                required property string appName
                required property bool isActive
                required property string iconSource

                property real target: 0
                property real expand: 0
                property real labelOpacity: 0
                property real nudge: 0

                readonly property int position: root.cfg.reverseMode ? rail.count - 1 - index : index
                readonly property string labelText: root.cfg.labelSource === 0 ? title : appName
                readonly property real labelWidth: Math.min(Math.ceil(metrics.advanceWidth), root.cfg.maxLabelWidth)
                readonly property real grow: root.cfg.showLabels && labelText.length > 0
                    ? labelWidth + root.labelGap + root.labelEndPadding : 0
                readonly property real slotCenter: rail.offset + rail.reserve
                    + position * (root.slotSize + root.spacing) + root.slotSize / 2

                onGrowChanged: rail.syncNudges()
                onPositionChanged: rail.syncNudges()

                width: root.slotSize + expand * grow
                height: root.slotSize
                x: slotCenter + nudge - width / 2
                y: (rail.height - root.slotSize) / 2
                z: 1 + expand * 20

                TextMetrics {
                    id: metrics
                    font: label.font
                    text: chip.labelText
                }

                // Pill tint mixed in by expand (web: color-mix(--bg-tint, expand%))
                Rectangle {
                    anchors.fill: parent
                    radius: Math.round(root.slotSize * 0.22)
                    color: root.textColor
                    opacity: root.cfg.showHoverPill ? chip.expand * 0.1 : 0
                    visible: opacity > 0
                }

                // Backdrop: theme-coloured pill behind the expanded label
                Rectangle {
                    anchors.fill: parent
                    radius: Math.round(root.slotSize * 0.22)
                    color: root.backgroundColor
                    border.width: 1
                    border.color: Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, 0.12)
                    opacity: root.useBackdrop ? chip.expand * root.cfg.backdropOpacity / 100 : 0
                    visible: opacity > 0
                }

                // Icon, label and indicator share one layer with a contrast outline
                Item {
                    id: content
                    anchors.fill: parent

                    layer.enabled: root.useShadow
                    layer.effect: OutlineEffect {
                        outlineColor: root.outlineColor
                        radius: root.cfg.outlineWidth
                        softness: root.cfg.outlineSoftness
                    }

                    Image {
                        id: icon
                        x: root.chipPadding
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.iconSize
                        height: root.iconSize
                        source: chip.iconSource
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                        cache: false
                    }

                    // Clip window: width grows with expand, the label itself stays full size
                    Item {
                        x: icon.x + icon.width + chip.expand * root.labelGap
                        anchors.verticalCenter: parent.verticalCenter
                        width: chip.expand * chip.labelWidth
                        height: label.implicitHeight
                        clip: true
                        visible: chip.expand > 0 && root.cfg.showLabels

                        Text {
                            id: label
                            x: (1 - chip.expand) * -6
                            width: chip.labelWidth
                            text: chip.labelText
                            textFormat: Text.PlainText
                            wrapMode: Text.NoWrap
                            maximumLineCount: 1
                            elide: Text.ElideRight
                            font.weight: Legibility.fontWeights[root.cfg.labelFontWeight] ?? Font.DemiBold
                            font.pointSize: root.cfg.labelFontSize > 0 ? root.cfg.labelFontSize
                                                                       : Application.font.pointSize
                            color: root.labelColor
                            opacity: chip.labelOpacity
                        }
                    }

                    // Running / active indicator at the screen edge
                    Rectangle {
                        parent: root.useShadow && root.cfg.indicatorOutline ? content : chip
                        z: 1
                        visible: root.cfg.showIndicators
                        width: chip.isActive ? Math.round(root.iconSize * 0.4) : 4
                        height: 3
                        radius: 1.5
                        x: icon.x + (icon.width - width) / 2
                        y: parent.height - height - 1
                        // 0 accent, 1 text color, 3 custom (2, from the app icon, is not ported)
                        color: root.cfg.indicatorColorMode === 3 ? root.cfg.indicatorCustomColor
                             : root.cfg.indicatorColorMode === 0 && chip.isActive ? root.accentColor
                             : root.textColor
                        opacity: chip.isActive ? 1 : 0.7

                        // Thin rim instead of the outline, so a white dot shows on a white window
                        Rectangle {
                            z: -1
                            anchors.fill: parent
                            anchors.margins: -1
                            radius: 2.5
                            color: root.backgroundColor
                            opacity: 0.6
                            visible: !root.useShadow
                        }

                        Behavior on width {
                            NumberAnimation { duration: 100 }
                        }
                    }
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            z: 1000
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton

            onPositionChanged: mouse => rail.pointAt(mouse.x)
            onEntered: rail.pointAt(mouseX)
            onExited: rail.clearTargets()
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    root.backend.showMenu()
                    return
                }
                const c = rail.chipAt(mouse.x)
                if (c) root.backend.activate(c.index)
            }
        }
    }
}
