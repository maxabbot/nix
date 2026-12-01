#!/usr/bin/env bash
#
# touchpad-toggle.sh — switch every touchpad off or back on (Super+Shift+T).
#
# Uses the kernel's per-device `inhibited` switch (made writable for the user
# by hosts/common/optional/touchpad-toggle.nix), never Hyprland's device
# `enabled`, which can't be undone within a session. The state is read back
# from the kernel each time, so nothing can go stale.
#
#   touchpad-toggle.sh        toggle (any touchpad on → all off; else all on)
#   touchpad-toggle.sh on     force on
#   touchpad-toggle.sh off    force off
#   touchpad-toggle.sh test   off for 5 s, then on again — a safe first try

set -euo pipefail

pads=()
for dev in /sys/class/input/input*; do
    if [[ "$(cat "$dev/name" 2>/dev/null)" == *Touchpad ]]; then
        pads+=("$dev")
    fi
done

notify() { notify-send -a Touchpad -i "$1" -t 1500 "$2" || true; }

if ((${#pads[@]} == 0)); then
    notify input-touchpad "No touchpad found"
    exit 0
fi

set_all() {
    local dev
    for dev in "${pads[@]}"; do
        if ! echo "$1" >"$dev/inhibited" 2>/dev/null; then
            notify dialog-error "Touchpad: no write access to $dev/inhibited"
            exit 1
        fi
    done
}

any_on() {
    local dev
    for dev in "${pads[@]}"; do
        [[ "$(cat "$dev/inhibited")" == 0 ]] && return 0
    done
    return 1
}

case "${1:-toggle}" in
on) set_all 0 ;;
off) set_all 1 ;;
test)
    set_all 1
    notify touchpad-disabled "Touchpad off for 5 s (test)"
    sleep 5
    set_all 0
    notify input-touchpad "Touchpad on (test over)"
    exit 0
    ;;
toggle) if any_on; then set_all 1; else set_all 0; fi ;;
*)
    echo "usage: ${0##*/} [toggle|on|off|test]" >&2
    exit 2
    ;;
esac

if any_on; then
    notify input-touchpad "Touchpad on"
else
    notify touchpad-disabled "Touchpad off"
fi
