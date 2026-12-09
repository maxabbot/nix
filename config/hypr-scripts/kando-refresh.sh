#!/usr/bin/env bash
#
# kando-refresh.sh — restart Kando once monitor hotplug settles.
#
# Kando (Electron) reads the display layout at startup and doesn't follow
# hotplug: started undocked, it keeps sizing its fullscreen overlay to eDP-1's
# logical 1440x960 on a docked 2560x1440 screen, clipping the wheel. A restart
# is cheap (it idles until a shortcut), so hyprland.lua runs this on every
# monitor.added/removed/layout_changed and only the last run of a burst acts,
# after kanshi has had time to apply its scale. try-restart: a no-op wherever
# kando.service isn't running.

set -euo pipefail

SETTLE=3
STAMP="${XDG_RUNTIME_DIR:-/tmp}/hypr/kando-refresh"
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

newest_wins "$STAMP" "$SETTLE" || exit 0
systemctl --user try-restart kando.service
