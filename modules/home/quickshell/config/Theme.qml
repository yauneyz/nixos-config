pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    readonly property color background: resolve("base00", "@BASE00@", "#080c18")
    readonly property color surface: resolve("base01", "@BASE01@", "#0e1424")
    readonly property color surfaceRaised: resolve("base02", "@BASE02@", "#1a2238")
    readonly property color surfaceHover: resolve("base03", "@BASE03@", "#46557a")
    readonly property color text: resolve("base05", "@BASE05@", "#dce4f2")
    readonly property color textMuted: resolve("base04", "@BASE04@", "#93a3c6")
    readonly property color textDisabled: resolve("base03", "@BASE03@", "#46557a")
    readonly property color primary: resolve("base0D", "@BASE0D@", "#7cb8ff")
    readonly property color secondary: resolve("base0E", "@BASE0E@", "#e49ae0")
    readonly property color tertiary: resolve("base0C", "@BASE0C@", "#7fe0e0")
    readonly property color success: resolve("base0B", "@BASE0B@", "#8fe0b8")
    readonly property color warning: resolve("base0A", "@BASE0A@", "#f2d48a")
    readonly property color danger: resolve("base08", "@BASE08@", "#f2708a")
    readonly property color info: resolve("base0C", "@BASE0C@", "#7fe0e0")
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

    property var daily: ({})
    property FileView paletteFile: FileView {
        path: Quickshell.env("HOME") + "/.local/state/wallpaper-queue/palette.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: daily = JSON.parse(text())
    }

    function resolve(key, value, fallback) {
        if (daily[key]) return daily[key];
        return value.charAt(0) === "#" ? value : fallback;
    }
}
