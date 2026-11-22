pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

QtObject {
    id: root

    property bool locked: false
    property string wallpaperUrl: ""
    property string inputText: ""
    property string errorText: ""
    property bool hasError: false
    property bool authenticating: false
    property bool faceScanning: false
    // 顔認証を諦めてパスワード入力に切り替わったか。
    // LockScreen.qml がこれを見て入力欄にフォーカスを移す。
    property bool passwordFallback: false
    property string _pendingPassword: ""

    // 顔認証に失敗したとき、パスワード入力へ確実に切り替える。
    // これが無いと「顔認証だけが失敗して何も入力できない」状態になる。
    function fallbackToPassword() {
        if (!locked) return
        faceScanning = false
        passwordFallback = true
        if (pwPam.active) {
            pwPam.abort()
        }
        pwRestartTimer.restart()
    }

    function refreshWallpaper() {
        if (!wallProc.running) wallProc.running = true
    }

    property Process wallProc: Process {
        command: [
            "bash", "-c",
            "p=$(awww query 2>/dev/null | sed -n 's/.*image: //p' | head -n 1); " +
            "if [ -n \"$p\" ] && [ -f \"$p\" ]; then echo \"$p\"; exit 0; fi; " +
            "if [ -f \"$HOME/.local/state/akari-theme/wallpaper\" ]; then " +
            "  s=$(head -n 1 \"$HOME/.local/state/akari-theme/wallpaper\"); " +
            "  [ -f \"$s\" ] && echo \"$s\" && exit 0; " +
            "fi; " +
            "[ -f \"$HOME/.local/share/wallpapers/akari.jpg\" ] && echo \"$HOME/.local/share/wallpapers/akari.jpg\""
        ]
        stdout: SplitParser {
            onRead: line => {
                var clean = line.trim()
                if (clean !== "") {
                    root.wallpaperUrl = clean.startsWith("file://") ? clean : ("file://" + clean)
                }
            }
        }
    }

    function activate() {
        if (locked) return
        ShellState.closeAllModals()
        refreshWallpaper()
        inputText = ""
        _pendingPassword = ""
        errorText = ""
        hasError = false
        authenticating = false
        faceScanning = true
        passwordFallback = false
        locked = true

        if (!pwPam.active) pwPam.start()
        if (!facePam.active) facePam.start()
    }

    function unlock() {
        if (facePam.active) facePam.abort()
        if (pwPam.active) pwPam.abort()
        _pendingPassword = ""
        inputText = ""
        errorText = ""
        hasError = false
        authenticating = false
        faceScanning = false
        passwordFallback = false
        locked = false
    }

    function retryFace() {
        if (!locked) return
        if (facePam.active) facePam.abort()
        hasError = false
        errorText = ""
        faceScanning = true
        passwordFallback = false
        faceRestartTimer.restart()
    }

    property Timer faceRestartTimer: Timer {
        interval: 80
        repeat: false
        onTriggered: {
            if (root.locked && !facePam.active) {
                facePam.start()
            }
        }
    }

    function submit() {
        if (!locked) return
        if (inputText === "") {
            retryFace()
            return
        }

        hasError = false
        errorText = ""
        authenticating = true
        _pendingPassword = inputText

        if (pwPam.active && pwPam.responseRequired) {
            var pw = _pendingPassword
            _pendingPassword = ""
            pwPam.respond(pw)
        } else if (!pwPam.active) {
            pwPam.start()
        }
    }

    // 1. Gaze Face Authentication
    //
    // 注意: /etc/pam.d/hyprlock は security.pam.services.hyprlock.gaze で
    // 「simultaneous」に設定されている。つまり 1 つの PAM スタックで
    // 顔認証 (pam_gaze) とパスワード (pam_unix) の両方が走る。
    // そのため "hyprlock-gaze" という別の PAM ファイルは存在しない。
    // ここを hyprlock-gaze にすると
    //   "Cannot start PamContext ... is not a file"
    // となり、顔認証もパスワード入力へのフォールバックも機能しなくなる。
    property PamContext facePam: PamContext {
        configDirectory: "/etc/pam.d"
        config: "hyprlock"

        onMessageChanged: {
            var msg = (message || "").toLowerCase()
            if (msg.indexOf("look at the camera") >= 0 || msg.indexOf("カメラ") >= 0) {
                root.faceScanning = true
            } else if (msg.indexOf("not recognized") >= 0 || msg.indexOf("not detected") >= 0 || msg.indexOf("timed out") >= 0 || msg.indexOf("too dark") >= 0 || msg.indexOf("認識") >= 0) {
                root.faceScanning = false
            }
        }

        // simultaneous 構成では、パスワード要求が来た時点で
        // 顔認証は並行して走り続けている。ここで abort すると
        // パスワード入力しかできなくなるので、止めない。
        onResponseRequiredChanged: {
            if (responseRequired) {
                root.fallbackToPassword()
            }
        }

        onCompleted: result => {
            root.faceScanning = false
            if (result === PamResult.Success) {
                if (pwPam.active) pwPam.abort()
                root._pendingPassword = ""
                root.inputText = ""
                root.errorText = ""
                root.hasError = false
                root.authenticating = false
                root.locked = false
            }
        }

        onError: err => {
            root.faceScanning = false
            root.fallbackToPassword()
        }
    }

    // 2. Instant Password Authentication
    property PamContext pwPam: PamContext {
        configDirectory: "/etc/pam.d"
        config: "hyprlock"

        onResponseRequiredChanged: {
            if (responseRequired && root._pendingPassword !== "") {
                var pw = root._pendingPassword
                root._pendingPassword = ""
                pwPam.respond(pw)
            }
        }

        onCompleted: result => {
            root.authenticating = false
            if (result === PamResult.Success) {
                if (facePam.active) facePam.abort()
                root._pendingPassword = ""
                root.inputText = ""
                root.errorText = ""
                root.hasError = false
                root.faceScanning = false
                root.locked = false
            } else {
                root._pendingPassword = ""
                root.inputText = ""
                root.hasError = true
                root.errorText = "パスワードが正しくありません"
                pwRestartTimer.restart()
            }
        }

        onError: err => {
            root.authenticating = false
            root._pendingPassword = ""
            root.hasError = true
            root.errorText = "認証エラーが発生しました"
            pwRestartTimer.restart()
        }
    }

    property Timer pwRestartTimer: Timer {
        interval: 120
        repeat: false
        onTriggered: {
            if (root.locked && !pwPam.active) {
                pwPam.start()
            }
        }
    }

    Component.onCompleted: refreshWallpaper()
}
