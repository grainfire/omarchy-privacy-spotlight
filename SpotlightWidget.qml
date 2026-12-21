import QtQuick
import QtQuick.Controls as Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
    id: root
    moduleName: "grainfire.privacy-spotlight"
    readonly property string pluginId: "grainfire.privacy-spotlight"
    readonly property bool lit: bar?.shell?.isPluginOpen(pluginId) ?? false
    readonly property string shape: setting("shape", "circle") === "band" ? "band" : "circle"
    readonly property real radius: clampRadius(setting("radius", defaultRadius(shape)), shape)
    readonly property var steps: shape === "band" ? [60, 100, 150, 200] : [120, 180, 240, 320]
    // The preset in use, or -1 for a size set by hand in shell.json.
    readonly property int preset: steps.indexOf(radius)
    readonly property string summary: t("size").arg(t(shape)).arg(Commons.I18n.formatNumber(radius))
    property int wheelRemainder: 0
    property bool editing: false
    implicitWidth: button.implicitWidth
    implicitHeight: button.implicitHeight
    function close() { editing = false }
    // Defaults: circle 120 (Small, S) and band 100 (Medium, M).
    function defaultRadius(forShape) { return forShape === "band" ? 100 : 120 }
    function clampRadius(value, forShape) {
        return Number.isFinite(value) ? Math.max(4, Math.min(2048, value)) : defaultRadius(forShape)
    }
    // The preset `count` steps from the current size (sign = direction).
    // A size between presets steps to the next preset in that direction.
    function stepTarget(count) {
        const ahead = count > 0 ? steps.filter(s => s > radius) : steps.filter(s => s < radius).reverse()
        return ahead.length ? ahead[Math.min(Math.abs(count), ahead.length) - 1] : NaN
    }
    // Tell the open overlay to dim rather than black out while the popup
    // is up; otherwise the overlay covers the popup itself.
    function sendPreview() {
        if (lit) bar?.shell?.summon(pluginId, JSON.stringify({preview: editing}))
    }
    onEditingChanged: sendPreview()
    onLitChanged: if (lit && editing) sendPreview()
    function save(key, value) { saveAll({[key]: value}) }
    function saveAll(changes) {
        bar?.shell?.updateEntryInline(pluginId, Object.assign({}, settings, changes))
    }
    // Each shape remembers its own size: park the current radius under the
    // shape being left and restore the one last used with the new shape.
    function switchShape(next) {
        if (next === shape) return
        const restored = clampRadius(setting(next + "Radius", defaultRadius(next)), next)
        saveAll({shape: next, [shape + "Radius"]: radius, radius: restored})
    }
    SpotlightLabels { id: labels }
    function t(key) {
        const locale = Commons.I18n.language
        return labels.catalogs[locale]?.[key] ?? labels.catalogs[locale.split("-")[0]]?.[key] ?? labels.catalogs.en[key]
    }
    Item {
        anchors.fill: parent
        opacity: root.lit ? 1 : 0.45
        WidgetButton {
            id: button
            anchors.fill: parent
            bar: root.bar
            // Keep the host's click target and tooltip; paint the glyph
            // directly so a theme change cannot start a color animation.
            text: "󰓈"
            foreground: "transparent"
            labelVisible: false
            fixedWidth: root.vertical ? -1 : Style.bar.iconSlot
            fixedHeight: root.vertical ? Style.bar.iconSlot : -1
            OpticalGlyph {
                anchors.centerIn: parent
                width: Style.bar.iconCanvas
                height: width
                text: button.text
                fontFamily: button.fontFamily
                fontSize: button.fontSize
                paintedSize: Style.bar.iconSize
                color: root.bar ? root.bar.barForeground : Commons.Color.foreground
            }
            pressFeedbackButtons: Qt.NoButton
            tooltipText: root.t(root.lit ? "on" : "off").arg(root.summary)
            // The bar shows the text captured on hover; refresh it in place
            // when scrolling, toggling or switching shape under the pointer.
            onTooltipTextChanged: if (tooltipHovered) root.bar?.showTooltip(button, tooltipText)
            onPressed: mouseButton => {
                if (mouseButton === Qt.RightButton) root.editing = !root.editing
                if (mouseButton === Qt.MiddleButton) root.switchShape(root.shape === "band" ? "circle" : "band")
                if (mouseButton === Qt.LeftButton) {
                    root.close()
                    root.bar?.shell?.toggle(root.pluginId, "{}")
                }
            }
            onWheelMoved: delta => {
                if (!delta) return
                const direction = Math.sign(delta)
                if (Math.sign(root.wheelRemainder) !== direction) root.wheelRemainder = 0
                const total = root.wheelRemainder + delta
                const notches = Math.floor(Math.abs(total) / 120)
                if (!notches) { root.wheelRemainder = total; return }
                const target = root.stepTarget(direction * notches)
                const limit = root.steps[direction > 0 ? root.steps.length - 1 : 0]
                root.wheelRemainder = !Number.isFinite(target) || target === limit ? 0 : total % 120
                if (Number.isFinite(target)) root.save("radius", target)
            }
        }
    }
    Loader {
        active: root.editing
        sourceComponent: PopupCard {
            id: card
            anchorItem: root
            bar: root.bar
            owner: root
            open: true
            Component.onCompleted: if (root.bar) root.bar.requestPopout(coordinatorKey)
            Component.onDestruction: if (root.bar?.activePopout === root) root.bar.releasePopout(root)
            contentWidth: fittedContentWidth(Math.max(Style.space(220), choices.implicitWidth, sizes.implicitWidth, caption.implicitWidth) + 2 * padding + Style.space(6))
            contentHeight: fittedContentHeight(column.implicitHeight)
            // The shell's ButtonGroup animates chip presses and selection.
            // These ordinary keyboard-accessible buttons switch immediately.
            component Choices: Row {
                id: group
                required property var options
                required property string value
                signal changed(string value)
                spacing: Style.spacing.md
                Repeater {
                    model: group.options
                    Controls.AbstractButton {
                        id: choice
                        required property var modelData
                        readonly property bool selected: modelData.value === group.value
                        text: modelData.label
                        Accessible.role: Accessible.RadioButton
                        Accessible.checked: selected
                        implicitWidth: Math.max(Style.space(34), contentItem.implicitWidth + 2 * Style.spacing.md)
                        implicitHeight: Style.spacing.controlHeight
                        hoverEnabled: true
                        onClicked: group.changed(modelData.value)
                        background: Rectangle {
                            radius: Style.cornerRadius
                            color: choice.selected ? Commons.Color.popups.text : Commons.Color.popups.background
                            border.color: Commons.Color.popups.border
                            border.width: choice.visualFocus || choice.hovered ? 2 : 1
                        }
                        contentItem: Text {
                            text: choice.text
                            textFormat: Text.PlainText
                            font.family: Style.font.family
                            font.pixelSize: Style.font.body
                            color: choice.selected ? Commons.Color.popups.background : Commons.Color.popups.text
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter
                        }
                    }
                }
            }
            Column {
                id: column
                spacing: Style.space(6)
                Choices {
                    id: choices
                    options: [{value: "circle", label: root.t("circle")}, {value: "band", label: root.t("band")}]
                    value: root.shape
                    onChanged: value => root.switchShape(value)
                }
                Text {
                    id: caption
                    textFormat: Text.PlainText
                    color: Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Style.font.body
                    text: root.t(root.shape === "band" ? "height" : "radius").arg(Commons.I18n.formatNumber(root.radius))
                }
                Choices {
                    id: sizes
                    options: ["S", "M", "L", "XL"].map((key, i) => ({value: String(i), label: root.t(key)}))
                    value: String(root.preset)
                    onChanged: value => root.save("radius", root.steps[Number(value)])
                }
            }
        }
    }
}
