import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland

Item {
    id: root
    SettingsFile { id: config }
    IdleMonitor { id: idle; timeout: 10; respectInhibitors: false }
    CursorTracker { id: tracker; tracking: !idle.isIdle }
    readonly property point pointer: tracker.pointer
    readonly property real radius: config.radius
    readonly property real feather: config.feather
    readonly property real outer: radius + Math.max(0.01, feather)
    readonly property bool band: config.shape === "band"
    // While the bar popup is open the overlay would black out the popup too
    // (it sits on a lower layer). Dim instead, so the settings stay readable
    // and the clear area can be judged against the desktop.
    property bool preview: false
    readonly property color veil: preview ? Qt.rgba(0, 0, 0, 0.6) : "black"

    function open(payloadJson) {
        try {
            const message = JSON.parse(payloadJson || "{}")
            if (typeof message?.preview === "boolean") preview = message.preview
        } catch (error) {}
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "privacy-spotlight"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}
            readonly property real px: root.pointer.x - modelData.x
            readonly property real py: root.pointer.y - modelData.y
            readonly property bool hit: px >= 0 && py >= 0 && px < width && py < height
            color: "transparent"
            Rectangle { anchors.fill: parent; color: root.veil; visible: !win.hit }

            Shape {
                id: field
                anchors.fill: parent
                visible: win.hit
                ShapePath {
                    strokeWidth: -1
                    fillGradient: root.band ? strip : circle
                    property RadialGradient circle: RadialGradient {
                        centerX: win.px; centerY: win.py
                        focalX: centerX; focalY: centerY
                        centerRadius: root.outer
                        GradientStop { position: root.radius / root.outer; color: "transparent" }
                        GradientStop { position: 1; color: root.veil }
                    }
                    property LinearGradient strip: LinearGradient {
                        x1: 0; x2: 0
                        y1: win.py - root.outer; y2: win.py + root.outer
                        GradientStop { position: 0; color: root.veil }
                        GradientStop { position: (1 - root.radius / root.outer) / 2; color: "transparent" }
                        GradientStop { position: (1 + root.radius / root.outer) / 2; color: "transparent" }
                        GradientStop { position: 1; color: root.veil }
                    }
                    PathLine { x: field.width; y: 0 }
                    PathLine { x: field.width; y: field.height }
                    PathLine { x: 0; y: field.height }
                    PathLine { x: 0; y: 0 }
                }
            }
        }
    }
}
