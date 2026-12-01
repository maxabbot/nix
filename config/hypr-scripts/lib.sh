#!/usr/bin/env bash
# lib.sh — shared by the hypr scripts; sourced, never run.
#
#   source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
#
# Defines variables and functions only (no options set), so it suits both the
# set -euo pipefail scripts and the ones that deliberately run without -e.

# shellcheck disable=SC2034 # used by the scripts that source this

# Present for as long as gaming mode is on (gaming-toggle.sh creates it).
GAMING_STATE_FILE="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/hyprland-gaming-mode"

# Every `awww img` here: fill the output, wipe in. The Nix-side calls use the
# same flags (awwwFx in modules/home/wm/hyprland.nix).
AWWW_FX=(--resize crop --transition-type wipe --transition-fps 60)

# newest_wins STAMP SECONDS — debounce a burst of events. Each run writes its
# own token to STAMP and sleeps; returns 0 only for the run whose token is
# still there afterwards, i.e. the last event of the burst.
newest_wins() {
    local stamp=$1 settle=$2 token
    mkdir -p "$(dirname "$stamp")"
    token="$$-$(date +%s%N)"
    printf '%s\n' "$token" >"$stamp"
    sleep "$settle"
    [[ "$(cat "$stamp" 2>/dev/null)" == "$token" ]]
}

# wait_kanshi_applied SINCE TENTHS — wait until kanshi logs an applied profile
# after epoch second SINCE, or give up after TENTHS tenths of a second (an
# event kanshi applied nothing for). Always returns 0.
wait_kanshi_applied() {
    local since=$1 tenths=$2
    for _ in $(seq "$tenths"); do
        journalctl --user -u kanshi --since "@$since" -o cat -q 2>/dev/null |
            grep -q '^configuration for profile .* applied' && return 0
        sleep 0.1
    done
    return 0
}
