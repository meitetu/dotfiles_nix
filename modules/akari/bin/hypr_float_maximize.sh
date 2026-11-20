#!/usr/bin/env bash
# ============================================================================
# hypr_float_maximize: Toggle the active window between tiled and a
# near-fullscreen floating "window mode" (Super + F).
#
#   tiled    -> float, resize to ~92% of the monitor, center
#   floating -> back to tiling, clearing fullscreen/maximize first
#
# Hyprland 0.57 exposes the Lua dispatchers via `hyprctl dispatch
# "hl.dsp.window.…"`. The legacy `hyprctl dispatch togglefloating` form is
# gone, so everything goes through `hl.dsp.*` here.
# ============================================================================
set -uo pipefail

command -v hyprctl >/dev/null 2>&1 || exit 0
command -v jq >/dev/null 2>&1 || exit 0

state=$(hyprctl activewindow -j 2>/dev/null) || exit 0
[ -n "${state:-}" ] || exit 0

# Layer surfaces / empty desktop have address 0x0 or no address at all.
address=$(printf '%s' "$state" | jq -r '.address // empty')
case "$address" in
    "" | "0x0") exit 0 ;;
esac

floating=$(printf '%s' "$state" | jq -r '.floating // false')
fullscreen=$(printf '%s' "$state" | jq -r '.fullscreen // 0')
monitor=$(printf '%s' "$state" | jq -r '.monitor // 0')

# Leaving fullscreen / maximized first keeps the geometry predictable.
if [ "$fullscreen" != "0" ]; then
    hyprctl dispatch "hl.dsp.window.fullscreen({ action = 'toggle' })" >/dev/null 2>&1
fi

if [ "$floating" = "true" ]; then
    hyprctl dispatch "hl.dsp.window.float({ action = 'toggle' })" >/dev/null 2>&1
    exit 0
fi

# Monitor geometry, minus a margin so the bar stays visible.
geo=$(hyprctl monitors -j 2>/dev/null | jq -r --argjson m "$monitor" '
    map(select(.id == $m)) | .[0] | "\(.width) \(.height)"' 2>/dev/null)
read -r mon_w mon_h <<<"${geo:-1920 1080}"
[ -n "${mon_w:-}" ] && [ -n "${mon_h:-}" ] || exit 0

width=$(( mon_w * 92 / 100 ))
height=$(( mon_h * 92 / 100 ))

hyprctl dispatch "hl.dsp.window.float({ action = 'toggle' })" >/dev/null 2>&1
hyprctl dispatch "hl.dsp.window.resize({ x = $width, y = $height })" >/dev/null 2>&1
hyprctl dispatch "hl.dsp.window.center({})" >/dev/null 2>&1
