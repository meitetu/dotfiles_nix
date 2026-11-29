-- ============================================================================
-- Monitor Layout
--
-- 優先順位:
--   1. ~/.config/hypr/user-monitors.lua  (nwg-displays の出力。あれば最優先)
--   2. このファイル末尾のハードコード (フォールバック)
--
-- nwg-displays で配置を変えたら、保存先を user-monitors.lua にしてね:
--   nwg-displays -m ~/.config/hypr/user-monitors.lua
-- そうすればこのファイルの既定値より後に適用される。
-- ============================================================================

local user_monitors = os.getenv("HOME") .. "/.config/hypr/user-monitors.lua"
local f = io.open(user_monitors, "r")
if f then
    f:close()
    -- nwg-displays の生成物は hl.monitor({...}) を並べた Lua。
    -- ここで先に適用し、下のフォールバックより優先させる。
    local ok, err = pcall(dofile, user_monitors)
    if not ok then
        print("akari: failed to load " .. user_monitors .. ": " .. tostring(err))
    end
    return
end

-- ---- フォールバック (user-monitors.lua が無いときだけ使う) ----------------
-- Left:  HDMI-A-1 (I-O DATA DIOS-MF241X, 1920x1080)
-- Right: DP-1     (Dell S2421HS, 1920x1080, Primary)
--
-- 2026-11-29 にモニタを入れ替えた。以前は DP-2 (Dell E1916H, 1366x768) を
-- 左に置いていたが、今は両方 1920x1080 で下端・上端とも揃う。
-- x を 0 から詰めることで、画面左に死んだ領域 (x=0..1366) が残らない。
hl.monitor({
    output   = "HDMI-A-1",
    mode     = "1920x1080@60.00",
    position = "0x0",
    scale    = 1,
})

hl.monitor({
    output   = "DP-1",
    mode     = "1920x1080@60.00",
    position = "1920x0",
    scale    = 1,
})

-- Fallback for any additional plugged displays
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})
