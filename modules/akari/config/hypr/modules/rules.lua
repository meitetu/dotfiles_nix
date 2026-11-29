-- ============================================================================
-- Window, Workspace & Layer Rules (Strict M3 — Solid Surfaces, Zero Blur)
-- ============================================================================

-- Primary workspaces anchored comfortably across monitors
-- DP-1 (Dell S2421HS, 1920x1080) がメイン (右)、
-- HDMI-A-1 (I-O DATA DIOS-MF241X, 1920x1080) がサブ (左)。
-- 2026-11-29 に DP-2 (1366x768) から HDMI-A-1 に置き換わった。
hl.workspace_rule({ workspace = "1", monitor = "DP-1", default = true, persistent = true })
hl.workspace_rule({ workspace = "2", monitor = "DP-1", persistent = true })
hl.workspace_rule({ workspace = "3", monitor = "DP-1" })
hl.workspace_rule({ workspace = "4", monitor = "HDMI-A-1", persistent = true })
hl.workspace_rule({ workspace = "5", monitor = "HDMI-A-1", default = true, persistent = true })

-- Standard usability fixes
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

-- Discord / Vesktop floating rule (preserved from user setup)
hl.window_rule({
    name   = "discord-floating",
    match  = { class = "^(vesktop|discord|com\\.discordapp\\.Discord)$" },
    float  = true,
    center = true,
    size   = "1120 780",
})

-- Media, utilities & audio mixers floating centered
-- The fcitx5 configuration tool runs with class `org.fcitx.fcitx5-config-qt`.
hl.window_rule({
    name   = "utility-floating",
    match  = { class = "^(pavucontrol|org\\.pulseaudio\\.pavucontrol|pavucontrol-qt|nm-connection-editor|org\\.gnome\\.Calculator|imv|mpv|org\\.fcitx\\.fcitx5-config-qt)$" },
    float  = true,
    center = true,
    size   = "900 620",
})

-- File picker / portal dialogs
hl.window_rule({
    name   = "portal-dialogs",
    match  = { class = "^(xdg-desktop-portal-gtk|xdg-desktop-portal-kde)$" },
    float  = true,
    center = true,
    size   = "920 640",
})

-- Prevent any XWayland/fallback Fcitx5 candidate window from ever being tiled
--
-- The class pattern must not include the configuration tool: fcitx5-config-qt
-- runs as `org.fcitx.fcitx5-config-qt`, so a broad `org\.fcitx\..*` match would
-- make the settings window unfocusable (no_focus) and impossible to edit.
-- Candidate windows are all wlr-layer-shell surfaces or class `fcitx`/`fcitx5`.
hl.window_rule({
    name  = "fcitx-popup-guard",
    match = { class = "^(fcitx|fcitx5)$" },
    float = true,
    no_focus = true,
    no_anim = true,
    pin = true,
})

hl.window_rule({
    name  = "fcitx-title-guard",
    match = { title = "^(Fcitx5 Input Window)$" },
    float = true,
    no_focus = true,
    no_anim = true,
    pin = true,
})

-- Picture-in-Picture
hl.window_rule({
    name  = "pip-floating",
    match = { title = "^(Picture-in-Picture|ピクチャーインピクチャー)$" },
    float = true,
    pin   = true,
})
