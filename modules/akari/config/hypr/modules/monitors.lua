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
-- Upper-left: DP-1 (Dell S2421HS, 1920x1080, Primary)
-- Lower-left: DP-2 (Dell E1916H, 1366x768)
--
-- DP-2 を DP-1 の真下に置く (縦積みの左下)。
hl.monitor({
    output   = "DP-1",
    mode     = "1920x1080@60.00",
    position = "0x0",
    scale    = 1,
})

hl.monitor({
    output   = "DP-2",
    mode     = "1366x768@59.79",
    position = "0x1080",
    scale    = 1,
})

-- Fallback for any additional plugged displays
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})
