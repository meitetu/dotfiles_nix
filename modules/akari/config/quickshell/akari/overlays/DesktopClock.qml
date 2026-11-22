import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../services"

// ============================================================================
// DesktopClock — デスクトップ左下の常時表示ウィジェット。
//
//   23:12
//   11月22日 (日)
//   ☀ 快晴  5°C
//
// 時計・日付・天気を 1 枚のカードにまとめる。
// 壁紙の上、通常ウィンドウの下 (WlrLayer.Background) に置き、
// クリックは透過する。
//
// 天気は wttr.in (無料・APIキー不要) から 15 分ごとに取得する。
// ============================================================================
PanelWindow {
    id: clockWin
    required property var modelData

    screen: modelData
    visible: true
    color: "transparent"

    anchors {
        bottom: true
        left: true
    }
    implicitWidth: card.width + 72
    implicitHeight: card.height + 72
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "akari-clock"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // --- 時計 ---------------------------------------------------------------
    property string hmStr: "--:--"
    property string dateStr: ""

    function updateClock() {
        var d = new Date()
        var hh = ("0" + d.getHours()).slice(-2)
        var mm = ("0" + d.getMinutes()).slice(-2)
        hmStr = hh + ":" + mm

        var wd = ["日", "月", "火", "水", "木", "金", "土"][d.getDay()]
        dateStr = (d.getMonth() + 1) + "月" + d.getDate() + "日 (" + wd + ")"
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: clockWin.updateClock()
    }

    // --- 天気 ---------------------------------------------------------------
    // wttr.in は「都市名 + j1」で JSON、「lang=ja」で日本語説明を返す。
    property string weatherIcon: ""
    property string weatherDesc: ""
    property string weatherTemp: ""
    property bool weatherOk: false

    function refreshWeather() {
        if (!weatherProc.running) weatherProc.running = true
    }

    // https://github.com/chubin/wttr.in の weatherCode を絵文字に変換
    function iconFor(code) {
        var c = parseInt(code, 10)
        if (isNaN(c)) return "·"
        if (c === 113) return "☀"            // 快晴
        if (c === 116) return "⛅"           // 晴れ時々曇り
        if (c === 119 || c === 122) return "☁"  // 曇り
        if (c === 143 || c === 248 || c === 260) return "🌫"  // 霧
        if (c >= 179 && c <= 185) return "🌨"
        if (c >= 200 && c <= 232) return "⛈"
        if (c === 176 || c === 263 || c === 266 || c === 293 || c === 296) return "🌦"
        if (c >= 299 && c <= 308) return "🌧"
        if (c >= 311 && c <= 321) return "🌧"
        if (c >= 323 && c <= 338) return "🌨"
        if (c >= 350 && c <= 377) return "🌧"
        if (c >= 386 && c <= 395) return "⛈"
        return "·"
    }

    property Process weatherProc: Process {
        command: [
            "bash", "-c",
            "curl -sf --max-time 10 'https://wttr.in/Nagoya?format=j1&lang=ja'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var j = JSON.parse(text)
                    var cur = j.current_condition[0]
                    clockWin.weatherIcon = clockWin.iconFor(cur.weatherCode)
                    clockWin.weatherDesc = (cur.lang_ja && cur.lang_ja[0] && cur.lang_ja[0].value)
                        ? cur.lang_ja[0].value
                        : cur.weatherDesc[0].value
                    clockWin.weatherTemp = cur.temp_C + "°C"
                    clockWin.weatherOk = true
                } catch (e) {
                    clockWin.weatherOk = false
                }
            }
        }
        onExited: exitCode => {
            if (exitCode !== 0) clockWin.weatherOk = false
        }
    }

    Timer {
        // 15 分ごと。起動直後にも 1 回取る。
        interval: 15 * 60 * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: clockWin.refreshWeather()
    }

    // --- 見た目 -------------------------------------------------------------
    Rectangle {
        id: card
        anchors {
            left: parent.left
            bottom: parent.bottom
            leftMargin: 36
            bottomMargin: 40
        }
        width: clockCol.implicitWidth + 36
        height: clockCol.implicitHeight + 24
        radius: Theme.shapeMd
        color: Qt.rgba(
            Theme.m3SurfaceContainerLow.r,
            Theme.m3SurfaceContainerLow.g,
            Theme.m3SurfaceContainerLow.b,
            0.72
        )
        border.width: 1
        border.color: Theme.m3OutlineVariant

        Column {
            id: clockCol
            anchors.centerIn: parent
            spacing: 2

            Text {
                text: clockWin.hmStr
                font.family: Theme.fontMono
                font.pixelSize: 48
                font.weight: Font.Medium
                color: Theme.m3OnSurface
            }

            // 日付 + 天気を横に並べる
            Row {
                spacing: 10

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: clockWin.dateStr
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.typeBodyMedium
                    font.weight: Font.Medium
                    color: Theme.m3OnSurfaceVariant
                }

                // 区切り
                Rectangle {
                    visible: clockWin.weatherOk
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 10
                    color: Theme.m3OutlineVariant
                }

                // 天気。取得できるまでは隠す。
                Row {
                    visible: clockWin.weatherOk
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: clockWin.weatherIcon
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.typeBodyMedium
                        color: Theme.m3Tertiary
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: clockWin.weatherDesc
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.typeBodySmall
                        color: Theme.m3OnSurfaceVariant
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: clockWin.weatherTemp
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.typeBodySmall
                        font.weight: Font.Medium
                        color: Theme.m3OnSurface
                    }
                }
            }
        }
    }
}
