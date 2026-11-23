-- ============================================================================
-- Environment Variables & Input Devices
-- ============================================================================

hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")

-- Cursor
hl.env("XCURSOR_THEME", "nanahira")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

-- Thunar plugins
-- Thunar は THUNARX_DIRS が未設定だと自分自身の store パス配下の
-- lib/thunarx-3 しか読まない。thunar-archive-plugin は別パッケージなので
-- そこに無く、右クリックの「展開」が出ない。
-- システムプロファイルの thunarx-3 には全プラグインがリンクされている。
hl.env("THUNARX_DIRS", "/run/current-system/sw/lib/thunarx-3")

-- Toolkit Backends
hl.env("GDK_BACKEND", "wayland,x11,*")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("SDL_VIDEODRIVER", "wayland")
hl.env("_JAVA_AWT_WM_NONREPARENTING", "1")

-- AMD GPU VA-API
hl.env("LIBVA_DRIVER_NAME", "radeonsi")
hl.env("VDPAU_DRIVER", "radeonsi")

-- Fcitx5 Input Method
-- Wayland ネイティブでは IM モジュール変数を設定しないのが正解。
-- 設定すると fcitx5 が「Wayland なのにレガシーな IM モジュールが有効」と
-- 診断通知を出し続ける (GTK_IM_MODULE=xim/fcitx は X11 用の経路)。
-- Wayland アプリは text-input-v3 で直接 fcitx5 と話す。
-- XWayland アプリ (Steam など) は各パッケージ側で個別に設定する。
hl.env("XMODIFIERS", "@im=fcitx")
hl.env("GLFW_IM_MODULE", "ibus")

-- Japanese Keyboard (jp106) & Input Behavior
hl.config({
    input = {
        kb_layout  = "jp",
        kb_variant = "",
        kb_model   = "jp106",
        kb_options = "terminate:ctrl_alt_bksp",
        kb_rules   = "",

        numlock_by_default = true,
        follow_mouse = 1,
        sensitivity = 0,

        touchpad = {
            natural_scroll = true,
            tap_to_click = true,
            disable_while_typing = true,
        },
    },

    cursor = {
        no_warps = false,
        hide_on_key_press = false,
        sync_gsettings_theme = true,
    },
})

hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})
