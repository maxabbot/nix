#!/usr/bin/env bash
#
# touchpad-toggle.sh — turn every touchpad off or back on (Super+Shift+T).
#
# Per-device `enabled` through hl.device over `hyprctl eval` (the Lua config
# rejects `hyprctl keyword`). Hyprland doesn't report a device's enabled state,
# so the script remembers it in $XDG_RUNTIME_DIR. A config reload re-applies
# hyprland.lua, which has no device block, so every touchpad comes back on:
# hyprland.lua's config.reloaded handler runs `touchpad-toggle.sh reset` to
# forget the stale "off". Mice, the trackball and touchscreens are untouched.
#
#   touchpad-toggle.sh         toggle
#   touchpad-toggle.sh reset   forget the saved state (touchpads are on)

set -euo pipefail

STATE="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/hypr/touchpad-off"

if [[ "${1:-}" == reset ]]; then
    rm -f "$STATE"
    exit 0
fi

mapfile -t pads < <(hyprctl devices -j | jq -r '.mice[].name | select(test("touchpad"))')
if ((${#pads[@]} == 0)); then
    notify-send -a Touchpad -i input-touchpad "No touchpad found"
    exit 0
fi

if [[ -f "$STATE" ]]; then
    enabled=true
    rm -f "$STATE"
else
    enabled=false
    mkdir -p "$(dirname "$STATE")"
    touch "$STATE"
fi

for pad in "${pads[@]}"; do
    hyprctl eval "hl.device({ name = \"$pad\", enabled = $enabled })" >/dev/null
done

if [[ "$enabled" == true ]]; then
    notify-send -a Touchpad -i input-touchpad -t 1500 "Touchpad on"
else
    notify-send -a Touchpad -i touchpad-disabled -t 1500 "Touchpad off"
fi
