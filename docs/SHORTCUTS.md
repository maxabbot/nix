# Hyprland Shortcuts

Gruvbox Material Dark · @host@

¹ laptop hosts only · ² multi-monitor only

## Window Manager

| Key | Action |
|---|---|
| **Apps** | |
| Super + Return | Terminal (kitty) |
| Super + E | Files (luciole) |
| Super + B | Browser (firefox) |
| Super + D | Launcher |
| Super + Shift + C | Cava visualiser (workspace 4) |
| **Windows** | |
| Super + Q | Close window |
| Super + F | Fullscreen (apps keep their toolbars; F11 for full) |
| Super + Space | Toggle float |
| Super + P | Pseudo tile |
| Super + J | Toggle split |
| Super + Drag | Move window |
| Super + Right-drag | Resize window |
| **Focus** | |
| Super + ← ↑ ↓ → | Focus direction |
| Super + Shift + ← ↑ ↓ → | Move window |
| Super + Ctrl + ← ↑ ↓ → | Resize window |
| **Workspaces** | |
| Super + 1-0 | Switch workspace (1–10) |
| Super + Shift + 1-0 | Move window to workspace |
| Super + Scroll | Next / prev workspace |
| 3-finger swipe | Next / prev workspace ¹ |
| Super + Alt + ← → | Move workspace to monitor ² |
| Super + S | Toggle scratchpad |
| Super + Shift + S | Move to / from scratchpad |
| Super + Grave | Dropdown terminal |
| Super + Shift + Grave | btop panel |
| **System** | |
| Super + L | Lock screen |
| Super + Shift + L | Suspend |
| Super + Shift + E | Power menu |
| Super + I | Settings |
| Super + N | Toggle notifications |
| Super + Tab | Workspace overview |
| Super + V | Clipboard history |
| Super + W | Wallpaper picker |
| Super + / | Keybind cheat sheet |
| Super + Shift + P | Colour picker |
| Super + Shift + D | Wake all screens |
| Super + Shift + T | Toggle touchpad ¹ |
| Super + Shift + G | Toggle gaming mode |
| Super + Z | Dictation: start / stop and type |
| Super + Shift + Z | Dictation: cancel |
| **Screenshots** | |
| Print | Screenshot focused window (to clipboard) |
| Super + Print | Screenshot picker |

## Tmux

| Key | Action |
|---|---|
| **Prefix: Ctrl + A** | |
| Prefix + c | New window |
| Prefix + n / p | Next / prev window |
| Prefix + 1-9 | Switch window |
| Prefix + \| | Split vertical |
| Prefix + - | Split horizontal |
| Prefix + h j k l | Focus pane |
| Prefix + H J K L | Resize pane |
| Prefix + z | Zoom pane |
| Prefix + d | Detach |
| Prefix + s | Session list |
| Prefix + $ | Rename session |
| Prefix + [ | Copy mode |
| Prefix + f | Tmux sessionizer |
| Prefix + r | Reload config |

## Zsh / CLI

| Key | Action |
|---|---|
| Ctrl + R | History search (atuin) |
| Ctrl + T | File search (fzf) |
| Alt + C | cd into dir (fzf) |
| `**` Tab | Recursive file search (fzf) |
| Tab | Complete — several matches open fzf (fzf-tab) |
| Ctrl + Space / `/` | fzf-tab: multi-select / descend into dir |
| Ctrl + F | Tmux sessionizer |
| Esc Esc | Toggle sudo prefix |
| `cd <query>` | Jump to frecent dir (zoxide) |
| `nixup` | Rebuild NixOS (nh) |
| `nix shell nixpkgs#X` | Ephemeral package |
| `nix develop` | Enter dev shell |

## Media Keys

| Key | Action |
|---|---|
| XF86AudioRaiseVolume | Volume up |
| XF86AudioLowerVolume | Volume down |
| XF86AudioMute | Mute toggle |
| XF86AudioPlay | Play / pause |
| XF86AudioNext | Next track |
| XF86AudioPrev | Prev track |
| XF86MonBrightnessUp | Brightness up ¹ |
| XF86MonBrightnessDown | Brightness down ¹ |

## Power & Idle

| Trigger | Action |
|---|---|
| Idle 5 min | Lock screen |
| Idle 5½ min | Screens blank |
| Idle 15 min | Suspend |
| Before suspend | Lock screen |
| Lid close | Suspend; hibernate after 2 h on battery ¹ |
| Lid close (docked) | Internal panel off, no suspend ¹ |
