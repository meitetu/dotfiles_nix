-- ============================================================================
-- Monitor Layout
-- Left:  DP-1 (Dell S2421HS, 1920x1080, Primary)
-- Right: DP-2 (Dell E1916H, 1366x768)
--
-- 2026-11 にケーブルを挿し替えて DP-3 -> DP-2 になった。
-- 解像度は接続順ではなく出力名で固定しているので、
-- 1920x1080 の S2421HS が DP-1、1366x768 の E1916H が DP-2。
-- ============================================================================

hl.monitor({
    output   = "DP-1",
    mode     = "1920x1080@60.00",
    position = "0x0",
    scale    = 1,
})

hl.monitor({
    output   = "DP-2",
    mode     = "1366x768@59.79",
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
