pragma Singleton
import QtQuick

QtObject {
    readonly property color background: resolve("@BASE00@", "#080c18")
    readonly property color surface: resolve("@BASE01@", "#0e1424")
    readonly property color surfaceRaised: resolve("@BASE02@", "#1a2238")
    readonly property color surfaceHover: resolve("@BASE03@", "#46557a")
    readonly property color text: resolve("@BASE05@", "#dce4f2")
    readonly property color textMuted: resolve("@BASE04@", "#93a3c6")
    readonly property color textDisabled: resolve("@BASE03@", "#46557a")
    readonly property color primary: resolve("@BASE0D@", "#7cb8ff")
    readonly property color secondary: resolve("@BASE0E@", "#e49ae0")
    readonly property color tertiary: resolve("@BASE0C@", "#7fe0e0")
    readonly property color success: resolve("@BASE0B@", "#8fe0b8")
    readonly property color warning: resolve("@BASE0A@", "#f2d48a")
    readonly property color danger: resolve("@BASE08@", "#f2708a")
    readonly property color info: resolve("@BASE0C@", "#7fe0e0")
    readonly property color outline: alpha(surfaceHover, 0.72)
    readonly property color shadow: Qt.rgba(0, 0, 0, 0.42)
    readonly property color scrim: Qt.rgba(0, 0, 0, 0.36)
    readonly property color audio: primary
    readonly property color network: secondary
    readonly property color bluetooth: tertiary
    readonly property color battery: warning
    readonly property color workspace: primary

    function alpha(color, amount) {
        return Qt.rgba(color.r, color.g, color.b, amount);
    }

    function resolve(value, fallback) {
        return value.charAt(0) === "#" ? value : fallback;
    }
}
