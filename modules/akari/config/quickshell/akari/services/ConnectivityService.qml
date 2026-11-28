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
        }
    }

    // 電池残量は急変しないので、ネットワーク (5s) より緩い周期にする。
    // HID を 5 秒ごとに叩き続けると無線ドングルの場合に無駄な wake が増える。
    property Timer dartTimer: Timer {
        interval: 60000
        repeat: true
        running: true
        onTriggered: if (!dartProc.running) dartProc.running = true
    }

    Component.onCompleted: {
        refresh()
        dartProc.running = true
    }
}
