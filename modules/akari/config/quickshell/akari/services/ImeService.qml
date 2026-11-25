pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// IME (fcitx5) state for the bar / control center.
//
// The old implementation guessed the state from the StatusNotifierItem icon
// name, which only works for Mozc: it switches the tray icon between
// "input-keyboard-symbolic" and Japanese-specific icons. Sweet IME keeps a
// single icon name ("input-keyboard-symbolic") and only changes the tooltip,
// so the icon name says nothing about the active input method.
//
// Instead, ask fcitx5 directly:
//   fcitx5-remote          -> 0 closed, 1 inactive (English), 2 active (IME)
//   fcitx5-remote -n       -> current input method name (e.g. "sweetime")
QtObject {
    id: root

    // "sweetime" / "mozc" / "keyboard-us" ...
    property string currentIM: ""
    // 0 = closed, 1 = inactive (direct input), 2 = active
    property int state: 1
    property bool available: false
    // Kept for shell.qml's warm-up reference.
    property bool ready: false

    // Japanese input method names. Everything else counts as direct input.
    readonly property var japaneseIMs: ["sweetime", "mozc", "kana", "anthy"]

    readonly property bool isJapanese: {
        var im = (currentIM || "").toLowerCase()
        for (var i = 0; i < japaneseIMs.length; i++) {
            if (im === japaneseIMs[i] || im.indexOf(japaneseIMs[i]) === 0) return true
        }
        return false
    }

    // True while a Japanese IME is actually on (not just selected).
    readonly property bool active: isJapanese && state === 2

    // The bar badge: "あ" while Japanese input is on, "A" otherwise.
    readonly property string labelText: active ? "あ" : "A"
    readonly property string description: active ? "日本語入力" : "直接入力"

    function refresh() {
        if (!probeProc.running) probeProc.running = true
    }

    function toggle() {
        Quickshell.execDetached(["fcitx5-remote", "-t"])
        refreshLater.running = true
    }

    function openConfig() {
        // Sweet IME has its own settings app; Mozc uses the fcitx5 configtool.
        var im = (currentIM || "").toLowerCase()
        if (im.indexOf("sweetime") === 0) {
            Quickshell.execDetached(["sweet-settings"])
            return
        }
        Quickshell.execDetached(["fcitx5-configtool"])
    }

    property Process probeProc: Process {
        command: [
            "bash", "-c",
            "fcitx5-remote --check 2>/dev/null; " +
            "echo \"---STATE---\"; fcitx5-remote 2>/dev/null; " +
            "echo \"---IM---\"; fcitx5-remote -n 2>/dev/null"
        ]
        property string _buf: ""
        stdout: SplitParser {
            onRead: line => { probeProc._buf += line + "\n" }
        }
        onExited: {
            var raw = probeProc._buf
            probeProc._buf = ""

            var parts = raw.split("---IM---")
            var head = (parts[0] || "").split("---STATE---")
            var stateStr = (head[1] || "").trim()
            var imStr = (parts[1] || "").trim()

            root.available = stateStr !== ""
            var s = parseInt(stateStr)
            root.state = isNaN(s) ? 1 : s
            root.currentIM = imStr
            root.ready = true
        }
    }

    // fcitx5-remote -t is asynchronous; poll again shortly after toggling.
    property Timer refreshLater: Timer {
        interval: 200
        repeat: false
        onTriggered: root.refresh()
    }

    property Timer pollTimer: Timer {
        interval: 500
        repeat: true
        running: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: refresh()
}
