#!/usr/bin/env bash
# Claude Code PostToolUse hook (Edit|Write): nixfmt each .nix file as it's
# edited, with the flake's own formatter (nixfmt-tree), so formatting never
# waits for the pre-commit hook or CI.
#
# `nix fmt` re-evaluates the flake each time (~4 s); the formatter's store path
# is cached instead, keyed on flake.lock, so a lock bump picks up the new one.
# Never blocks the edit: any failure just leaves the file as written.
set -euo pipefail

root=${CLAUDE_PROJECT_DIR:-/etc/nixos}
file=$(jq -r '.tool_input.file_path // empty')
[[ $file == *.nix && $file == "$root"/* && -f $file ]] || exit 0

cache=${XDG_CACHE_HOME:-$HOME/.cache}/claude-nixfmt
key=$(sha256sum "$root/flake.lock" | cut -c1-16)
fmt=""
[[ -r $cache/$key ]] && fmt=$(<"$cache/$key")
if [[ ! -x $fmt ]]; then
  system=$(nix eval --impure --raw --expr builtins.currentSystem)
  out=$(nix build --no-link --print-out-paths "$root#formatter.$system" 2>/dev/null) || exit 0
  fmt=$out/bin/treefmt
  mkdir -p "$cache"
  printf '%s' "$fmt" >"$cache/$key"
fi

"$fmt" --tree-root "$root" --quiet "$file" >/dev/null 2>&1 || true
