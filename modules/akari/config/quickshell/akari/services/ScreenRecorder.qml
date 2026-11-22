pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================================
// ScreenRecorder — wl-screenrec の開始/停止と経過時間の管理。
//
//   start()      : ~/Videos/Recordings に mp4 を書き出す
//   startRegion(): slurp で範囲を選んでから録画
//   stop()       : SIGINT で正常終了させる (ファイルを壊さない)
//   toggle()     : 状態に応じて開始/停止
//
// 音声は既定で無効。音も録りたい場合は --audio を足す。
// ============================================================================
QtObject {
    id: root

    property bool recording: false
    property string outputPath: ""
    property int elapsedSec: 0
    property string lastError: ""

    readonly property string dir: Quickshell.env("HOME") + "/Videos/Recordings"

    readonly property string elapsedText: {
        var m = Math.floor(elapsedSec / 60)
        var s = elapsedSec % 60
        return m + ":" + (s < 10 ? "0" + s : s)
    }

    function timestamp() {
        var d = new Date()
        var p = n => (n < 10 ? "0" : "") + n
        return d.getFullYear() + p(d.getMonth() + 1) + p(d.getDate())
            + "-" + p(d.getHours()) + p(d.getMinutes()) + p(d.getSeconds())
    }

    function toggle() {
        if (recording) stop()
        else start()
    }

    function start() {
        if (recording) return
        lastError = ""
        var file = dir + "/rec-" + timestamp() + ".mp4"
        outputPath = file
        elapsedSec = 0
        // モニタが複数あると wl-screenrec は -o/-g 必須で落ちる。
        // フォーカス中のモニタ名を hyprctl から取って -o に渡す。
        recProc.command = [
            "bash", "-c",
            "mkdir -p " + JSON.stringify(dir) + " && "
            + "mon=$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name' | head -n1); "
            + "[ -n \"$mon\" ] || mon=$(hyprctl monitors -j | jq -r '.[0].name'); "
            + "exec wl-screenrec -o \"$mon\" -f " + JSON.stringify(file)
        ]
        recProc.running = true
    }

    // 範囲指定録画。slurp がキャンセルされたら何もしない。
    function startRegion() {
        if (recording) return
        lastError = ""
        elapsedSec = 0
        slurpProc.running = true
    }

    function stop() {
        if (!recording) return
        // SIGINT で wl-screenrec を正常終了させる (mp4 の moov を書き切る)
        recProc.signal(2)
        recording = false
        elapsedTimer.stop()
    }

    property Process recProc: Process {
        onStarted: {
            root.recording = true
            root.elapsedTimer.start()
        }
        onExited: (code, status) => {
            root.recording = false
            root.elapsedTimer.stop()
            if (code !== 0 && code !== 130 && root.lastError === "") {
                root.lastError = "wl-screenrec が終了コード " + code + " で停止しました"
            }
        }
    }

    property Process slurpProc: Process {
        command: ["bash", "-c", "slurp -f '%wx%h+%x+%y'"]
        stdout: SplitParser {
            onRead: line => {
                var geo = line.trim()
                if (geo === "") return
                var file = root.dir + "/rec-" + root.timestamp() + ".mp4"
                root.outputPath = file
                root.elapsedSec = 0
                root.recProc.command = [
                    "bash", "-c",
                    "mkdir -p " + JSON.stringify(root.dir)
                        + " && exec wl-screenrec -g " + JSON.stringify(geo)
                        + " -f " + JSON.stringify(file)
                ]
                root.recProc.running = true
            }
        }
    }

    property Timer elapsedTimer: Timer {
        interval: 1000
        repeat: true
        onTriggered: root.elapsedSec++
    }
}
