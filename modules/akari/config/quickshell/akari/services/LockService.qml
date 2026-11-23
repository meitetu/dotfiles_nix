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
    // gaze は同時実行を許さないので、パスワード用の会話は
    // facePam が完全に終わってから start する。
    function fallbackToPassword() {
        if (!locked) return
        faceScanning = false
        passwordFallback = true
        // パスワード入力欄にフォーカスが移るので、会話を開いておく。
        if (!pwPam.active) {
            pwRestartTimer.restart()
        }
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
        // まず顔認証だけを走らせる。/etc/pam.d/hyprlock は pam_gaze +
        // pam_unix の simultaneous 構成だが、pam_gaze は hyprlock を
        // TTY_CONVERSATION_SERVICES に含めないため concurrent = false になり、
        // 「顔認証が終わるまでパスワードプロンプトは出ない」順序で動く。
        // ここで pwPam も start すると 2 つの PAM コンテキストが同じ
        // サービスを取り合い、Sender vanished を繰り返す。
        faceScanning = true
        passwordFallback = false
        locked = true

        if (facePam.active) facePam.abort()
        facePam.start()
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
        if (pwPam.active) pwPam.abort()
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

        // パスワードを送る前に、走っている顔認証を止める。
        // 同じ PAM サービスに対して 2 つの会話を同時に走らせると
        // gaze 側が "Sender vanished" で片方を破棄してしまう。
        if (facePam.active) facePam.abort()
        faceScanning = false

        if (pwPam.active && pwPam.responseRequired) {
            var pw = _pendingPassword
            _pendingPassword = ""
            pwPam.respond(pw)
        } else {
            if (pwPam.active) pwPam.abort()
            pwRestartTimer.restart()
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
            if (msg === "") return

            // 顔認証の継続中メッセージ。
            if (msg.indexOf("look at the camera") >= 0 || msg.indexOf("hold still") >= 0
                    || msg.indexOf("center your face") >= 0 || msg.indexOf("come closer") >= 0
                    || msg.indexOf("back up") >= 0 || msg.indexOf("need more light") >= 0
                    || msg.indexOf("move back") >= 0) {
                root.faceScanning = true
                root.passwordFallback = false
                return
            }

            // 諦めてパスワードに切り替わるメッセージ。
            // gaze は "Face not recognized. Enter your password." などを返す。
            if (msg.indexOf("enter your password") >= 0 || msg.indexOf("password") >= 0
                    || msg.indexOf("not recognized") >= 0 || msg.indexOf("not detected") >= 0
                    || msg.indexOf("timed out") >= 0 || msg.indexOf("too dark") >= 0
                    || msg.indexOf("unavailable") >= 0) {
                root.fallbackToPassword()
            }
        }

        // この構成ではパスワードプロンプトは顔認証が終わってから来る。
        // ここに来た時点で顔認証は打ち切られているので、
        // 走っている facePam はそのまま完了を待つ (abort しない)。
        onResponseRequiredChanged: {
            if (responseRequired) {
                root.fallbackToPassword()
            }
        }

        onCompleted: result => {
            root.faceScanning = false
            if (result === PamResult.Success) {
                root._pendingPassword = ""
                root.inputText = ""
                root.errorText = ""
                root.hasError = false
                root.authenticating = false
                root.passwordFallback = false
                root.locked = false
            } else {
                // 顔認証失敗。パスワード入力に切り替える。
                root.fallbackToPassword()
            }
        }

        onError: err => {
            root.faceScanning = false
            root.fallbackToPassword()
        }
    }

    // 2. Password Authentication
    //
    // 顔認証を諦めたあとに使う。facePam を abort してから start するので、
    // 同じサービスに 2 つの会話が同時に存在することはない。
    // pam_gaze はこの会話でも走るが、顔認証の失敗が確定していれば
    // pam_unix のパスワード判定に進む。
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
                root._pendingPassword = ""
                root.inputText = ""
                root.errorText = ""
                root.hasError = false
                root.faceScanning = false
                root.passwordFallback = false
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
