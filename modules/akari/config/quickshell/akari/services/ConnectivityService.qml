pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    property bool netConnected: true
    property string netKind: "wifi"       // "wifi" | "ethernet" | "offline"
    property string netTitle: "Wi-Fi"
    property string netSubtitle: "接続済"

    property bool hasBattery: false
    property int batteryPercent: 100
    property bool batteryCharging: false

    // HyperX Pulsefire Dart (dartctl 経由)。
    // ラップトップの BAT* とは別系統なので独立したプロパティにしている。
    property bool hasDart: false
    property int dartPercent: 100
    property bool dartCharging: false

    // 低残量通知の制御。
    // state は「通知を出したか」ではなく「どの帯域にいるか」を持つ:
    //   ""        … 通知済みでない (10% 超)
    //   "warned"  … 10% 以下で 1 回通知した
    //   "critical"… 5% 以下で追加通知した
    // 充電が始まる / 残量が戻ると "" に戻すので、次に減ったときまた鳴る。
    property string dartAlertState: ""
    readonly property int dartWarnPercent: 10
    readonly property int dartCriticalPercent: 5

    function notifyDart(summary, body, urgency) {
        // アイコンは指定しない。
        // NotifToasts.qml は通知の付属アイコンを使わず、常に "notifications"
        // (critical のときは赤地) を描くため、-i を渡しても効果がない。
        Quickshell.execDetached([
            "notify-send",
            "-a", "Pulsefire Dart",
            "-u", urgency,
            // 同じ同期キーで上書きし、通知が積み重ならないようにする
            "-h", "string:x-canonical-private-synchronous:dart-battery",
            summary, body
        ])
    }

    function refresh() {
        if (!probeProc.running) probeProc.running = true
    }

    function openNetworkSettings() {
        Quickshell.execDetached(["bash", "-c", "command -v nm-connection-editor >/dev/null && nm-connection-editor || kcmshell6 kcm_networkmanagement"])
    }

    property Process probeProc: Process {
        command: [
            "bash", "-c",
            "nmcli -t -f TYPE,STATE,CONNECTION dev 2>/dev/null | head -n 8; " +
            "echo '---BAT---'; for b in /sys/class/power_supply/BAT*; do [ -f \"$b/capacity\" ] && echo \"$(cat \"$b/capacity\"):$(cat \"$b/status\" 2>/dev/null)\"; done"
        ]
        property string _buf: ""
        stdout: SplitParser {
            onRead: line => { probeProc._buf += line + "\n" }
        }
        onExited: {
            var raw = probeProc._buf
            probeProc._buf = ""

            var batSplit = raw.split("---BAT---")
            var netPart = (batSplit[0] || "").trim()
            var batPart = (batSplit[1] || "").trim()

            // Parse Network
            var foundWifi = ""
            var foundEth = ""
            var netLines = netPart.split("\n")
            for (var i = 0; i < netLines.length; i++) {
                var cols = netLines[i].split(":")
                if (cols.length >= 3 && cols[1] === "connected") {
                    if (cols[0] === "wifi") foundWifi = cols.slice(2).join(":")
                    else if (cols[0] === "ethernet") foundEth = cols.slice(2).join(":")
                }
            }
            if (foundWifi !== "") {
                root.netConnected = true
                root.netKind = "wifi"
                root.netTitle = "Wi-Fi"
                root.netSubtitle = foundWifi + " · 接続済"
            } else if (foundEth !== "") {
                root.netConnected = true
                root.netKind = "ethernet"
                root.netTitle = "有線 LAN"
                root.netSubtitle = foundEth + " · 接続済"
            } else {
                root.netConnected = false
                root.netKind = "offline"
                root.netTitle = "ネットワーク"
                root.netSubtitle = "未接続"
            }

            // Parse Battery
            if (batPart !== "") {
                var firstBat = batPart.split("\n")[0].split(":")
                var cap = parseInt(firstBat[0])
                if (!isNaN(cap)) {
                    root.hasBattery = true
                    root.batteryPercent = Math.max(0, Math.min(100, cap))
                    root.batteryCharging = (firstBat[1] || "").indexOf("Charging") >= 0
                }
            } else {
                root.hasBattery = false
            }
        }
    }

    property Timer pollTimer: Timer {
        interval: 5000
        repeat: true
        running: true
        onTriggered: root.refresh()
    }

    // --- HyperX Pulsefire Dart ------------------------------------------------
    // `dartctl info` を叩いて battery 行だけ拾う。HID へ直接アクセスするので
    // ネットワークと分けた独立プロセスにしている (失敗しても他へ影響しない)。
    //
    // 出力例:
    //   battery   : 65% (on battery)
    //   battery   : 42% (charging)
    //
    // ドングルが刺さっていない / 電池が切れていると失敗するので、
    // 失敗時は hasDart = false にして行ごと消す。
    property Process dartProc: Process {
        command: [ "bash", "-c", "dartctl info 2>/dev/null | sed -n 's/^battery *: //p' | head -n 1" ]
        property string _buf: ""
        stdout: SplitParser {
            onRead: line => { dartProc._buf += line + "\n" }
        }
        onExited: {
            var raw = dartProc._buf.trim()
            dartProc._buf = ""
            var m = raw.match(/^(\d+)%\s*\((.+)\)$/)
            if (!m) {
                root.hasDart = false
                return
            }
            root.hasDart = true
            root.dartPercent = Math.max(0, Math.min(100, parseInt(m[1])))
            root.dartCharging = (m[2] || "").toLowerCase().indexOf("charging") >= 0

            // --- 低残量通知 ---------------------------------------------------
            // 充電中は鳴らさない。充電が始まったら state を戻すので、
            // 放電し直して 10% を割ったときにまた通知される。
            if (root.dartCharging || root.dartPercent > root.dartWarnPercent) {
                root.dartAlertState = ""
                return
            }

            if (root.dartPercent <= root.dartCriticalPercent) {
                if (root.dartAlertState !== "critical") {
                    root.dartAlertState = "critical"
                    root.notifyDart(
                        "マウスの電池が残りわずかです",
                        "HyperX Pulsefire Dart: " + root.dartPercent + "% — 充電してください。",
                        "critical")
                }
            } else if (root.dartAlertState === "") {
                root.dartAlertState = "warned"
                root.notifyDart(
                    "マウスの電池が少なくなっています",
                    "HyperX Pulsefire Dart: " + root.dartPercent + "% — 充電ケーブルを繋いでください。",
                    "normal")
            }
        }
    }

    // 電池残量は急変しないので、ネットワーク (5s) より緩い周期にする。
    // HID を 5 秒ごとに叩き続けると無線ドングルの場合に無駄な wake が増える。
    //
    // ただし低残量域では通知の遅れが気になるので 20 秒に詰める。
    // (残量表示の更新頻度も上がるが、この帯域にいる時間は短い)
    property Timer dartTimer: Timer {
        interval: root.dartPercent <= root.dartWarnPercent ? 20000 : 60000
        repeat: true
        running: true
        onTriggered: if (!dartProc.running) dartProc.running = true
    }

    Component.onCompleted: {
        refresh()
        dartProc.running = true
    }
}
