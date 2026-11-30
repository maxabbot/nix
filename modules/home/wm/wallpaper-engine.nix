# modules/home/wm/wallpaper-engine.nix — Wallpaper Engine (Steam Workshop
# animated wallpapers) via linux-wallpaperengine, on hosts with
# custom.hm.wallpaperEngine (home-desktop).
#
# Needs Wallpaper Engine owned and installed in Steam (its assets folder,
# steamapps/common/wallpaper_engine/assets, which linux-wallpaperengine finds
# on its own; force Proton under Compatibility if Steam won't install it).
# Subscribe to wallpapers on the Workshop and Steam downloads them to
# steamapps/workshop/content/431960/<id>.
#
# Which wallpaper goes on which output is machine-local runtime state, like the
# Steam subscriptions it points at: ~/.config/wallpaper-engine/screens, one
# "<output> <workshop id>" per line, written by the `wallpaper-engine` helper:
#   wallpaper-engine list               downloaded Workshop wallpapers
#   wallpaper-engine set DP-3 <id>      play <id> on DP-3 (restarts the service)
#   wallpaper-engine off [DP-3]         stop one output, or all
#   wallpaper-engine status
#
# It draws on the layer-shell background layer over awww, so an output it
# isn't running on keeps its awww wallpaper, and `off` reveals awww again.
# The service waits for awww's daemon first: whichever maps later sits on
# top. Muted, 30 fps, paused while a window is fullscreen (games).
{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.custom.hm;
  screens = "${config.xdg.configHome}/wallpaper-engine/screens";
  workshop = "${config.xdg.dataHome}/Steam/steamapps/workshop/content/431960";

  run = pkgs.writeShellApplication {
    name = "wallpaper-engine-run";
    runtimeInputs = [
      pkgs.awww
      pkgs.coreutils
      pkgs.linux-wallpaperengine
    ];
    text = ''
      args=()
      if [[ -r ${lib.escapeShellArg screens} ]]; then
        while read -r output id _; do
          [[ -n "$output" && "$output" != \#* && -n "$id" ]] || continue
          args+=(--screen-root "$output" --bg "$id" --scaling fill)
        done < ${lib.escapeShellArg screens}
      fi
      if ((''${#args[@]} == 0)); then
        echo "wallpaper-engine: no screens set (wallpaper-engine set <output> <id>)"
        exit 0
      fi
      # Map after awww so this layer stacks above it.
      for _ in $(seq 100); do
        awww query >/dev/null 2>&1 && break
        sleep 0.2
      done
      exec linux-wallpaperengine --silent --fps 30 "''${args[@]}"
    '';
  };

  helper = pkgs.writeShellApplication {
    name = "wallpaper-engine";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.jq
      pkgs.systemd
      pkgs.util-linux
    ];
    text = ''
      screens=${lib.escapeShellArg screens}
      workshop=${lib.escapeShellArg workshop}
      restart() { systemctl --user restart wallpaper-engine.service; }

      case "''${1:-status}" in
        list)
          [[ -d "$workshop" ]] || { echo "No Workshop downloads in $workshop"; exit 0; }
          for d in "$workshop"/*/; do
            id=$(basename "$d")
            jq -r --arg id "$id" '"\($id)\t\(.type // "?")\t\(.title // "?")"' "$d/project.json" 2>/dev/null \
              || printf '%s\t?\t?\n' "$id"
          done | column -t -s $'\t'
          ;;
        set)
          output=''${2:?usage: wallpaper-engine set <output> <workshop id>}
          id=''${3:?usage: wallpaper-engine set <output> <workshop id>}
          [[ -d "$workshop/$id" ]] || echo "warning: $id isn't downloaded yet (subscribe in the Workshop)" >&2
          mkdir -p "$(dirname "$screens")"
          { grep -v "^$output " "$screens" 2>/dev/null || true; echo "$output $id"; } > "$screens.tmp"
          mv "$screens.tmp" "$screens"
          restart
          ;;
        off)
          if [[ -n "''${2:-}" ]]; then
            { grep -v "^$2 " "$screens" 2>/dev/null || true; } > "$screens.tmp"
            mv "$screens.tmp" "$screens"
          else
            : > "$screens"
          fi
          restart
          ;;
        status)
          cat "$screens" 2>/dev/null || echo "(no screens set)"
          systemctl --user --no-pager status wallpaper-engine.service | head -n 3 || true
          ;;
        *)
          echo "usage: wallpaper-engine list | set <output> <id> | off [output] | status" >&2
          exit 1
          ;;
      esac
    '';
  };
in
{
  config = lib.mkIf (cfg.compositor == "hyprland" && cfg.wallpaperEngine) {
    home.packages = [
      pkgs.linux-wallpaperengine
      helper
    ];

    systemd.user.services.wallpaper-engine = {
      Unit = {
        Description = "Wallpaper Engine (linux-wallpaperengine)";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = lib.getExe run;
        Restart = "on-failure";
        RestartSec = 5;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
