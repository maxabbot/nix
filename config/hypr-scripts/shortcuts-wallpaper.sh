#!/usr/bin/env bash
# shortcuts-wallpaper.sh — render ~/.config/hypr/shortcuts.md into a portrait
# Gruvbox cheat-sheet PNG and set it as the wallpaper on the given output
# (used for the rotated 4K secondary monitor).
#
# Usage: shortcuts-wallpaper.sh <connector>     e.g. shortcuts-wallpaper.sh DP-2
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

OUTPUT="${1:?usage: shortcuts-wallpaper.sh <connector>}"

SRC="$HOME/.config/hypr/shortcuts.md"
CSS="$HOME/.config/hypr/shortcuts.css"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/hypr"
HTML="$CACHE/shortcuts.html"
PNG="$CACHE/shortcuts-wallpaper.png"

# Need pandoc (md->html), Chrome (html->png) and awww (set wallpaper). If any
# is missing, bail quietly so Hyprland startup is never blocked.
for bin in pandoc google-chrome-stable awww; do
  if ! command -v "$bin" >/dev/null 2>&1; then
    echo "shortcuts-wallpaper: '$bin' not found, skipping" >&2
    exit 0
  fi
done

mkdir -p "$CACHE"

# Reuse the last render when neither source has changed. Every Nix store file
# carries mtime 1970, so -nt/-ot can't see an edit — but the resolved store
# paths can: a nixup that touches shortcuts.md or the palette-rendered .css
# repoints the symlink. Makes hotplug redress (wallpaper-redress.sh) and login
# a single awww call instead of a headless Chrome run.
STAMP="$PNG.src"
want_stamp=$(readlink -f "$SRC" "$CSS")
if [[ -s "$PNG" && -f "$STAMP" && "$(cat "$STAMP")" == "$want_stamp" ]]; then
  exec awww img "$PNG" --outputs "$OUTPUT" "${AWWW_FX[@]}"
fi

# Three parts of the markdown, each rendered to HTML: the header (the H1 and
# intro, before the first ## section), the left column (from there to
# ## Zsh: Window Manager, Tmux) and the right column (## Zsh onwards).
part_html() {
  awk -v want="$1" '
    /^## /    { sections = 1 }
    /^## Zsh/ { right = 1 }
    { part = !sections ? "header" : right ? "right" : "left" }
    part == want
  ' "$SRC" | pandoc -f gfm -t html
}
HEADER_HTML=$(part_html header)
LEFT_HTML=$(part_html left)
RIGHT_HTML=$(part_html right)

# Build a self-contained page with explicit flexbox columns — avoids
# headless-Chrome CSS multi-column rendering bugs.
{
  printf '<!DOCTYPE html><html><head><meta charset="utf-8">'
  printf '<link rel="stylesheet" href="file://%s"></head><body>' "$CSS"
  printf '<div class="header">%s</div>' "$HEADER_HTML"
  printf '<div class="cols">'
  printf '<div class="col">%s</div>' "$LEFT_HTML"
  printf '<div class="col-rule"></div>'
  printf '<div class="col">%s</div>' "$RIGHT_HTML"
  printf '</div>'
  printf '</body></html>'
} >"$HTML"

# Render at the monitor's portrait resolution. Isolated profile so this never
# touches the user's real Chrome session.
google-chrome-stable \
  --headless=new --disable-gpu --hide-scrollbars \
  --user-data-dir="$CACHE/chrome-shot" \
  --window-size=2160,3840 \
  --screenshot="$PNG" "file://$HTML" >/dev/null 2>&1

printf '%s\n' "$want_stamp" >"$STAMP"

# Image is already 2160x3840, so crop is an exact 1:1 fit on the rotated output.
awww img "$PNG" --outputs "$OUTPUT" "${AWWW_FX[@]}"
