pragma Singleton
import QtQuick

QtObject {
    // Matte Black / Minimal Monochrome palette
    readonly property color bg: "#0b0b0c"
    readonly property color bgTranslucent: "#ee0b0b0c"
    readonly property color surface: "#141416"
    readonly property color surfaceHover: "#1e1e22"
    readonly property color surfaceActive: "#28282e"
    readonly property color border: "#26262c"
    readonly property color borderActive: "#52525c"

    readonly property color text: "#ececef"
    readonly property color textMuted: "#8b8b96"
    readonly property color textDim: "#565660"

    readonly property color accent: "#f4f4f6"
    readonly property color accentText: "#0b0b0c"

    readonly property color ok: "#86efac"
    readonly property color warn: "#fcd34d"
    readonly property color danger: "#f87171"

    readonly property string fontFamily: "JetBrains Mono"
    readonly property int fontSize: 12
    readonly property int fontSizeSm: 11
    readonly property int fontSizeLg: 14

    readonly property int barHeight: 32
    readonly property int radius: 6
    readonly property int radiusSm: 4
}
