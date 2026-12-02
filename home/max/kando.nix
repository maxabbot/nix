# Kando — pie-menu app launcher (Super+A, bound in config/hypr/hyprland.lua).
#
# Runs as a user service so the menu opens instantly; a Hyprland bind calls
# its global shortcut (Kando can't grab keys itself on Hyprland). The bind
# targets the shortcut ID "apps" — set that as the menu's "Shortcut ID" in
# Kando's menu editor.
#
# Menus and settings (~/.config/kando/{menus,config}.json) are deliberately
# not managed here: Kando's editor writes those files and hot-reloads them,
# so declaring them would revert every in-app edit on rebuild. Keyboard: each
# item's "Quick select key" (Up/Down/Left/Right, letters); unset items take
# 1–9 by position; Backspace = parent menu, Esc = close.
{
  config,
  lib,
  pkgs,
  ...
}:
{
  config = lib.mkIf (config.custom.hm.compositor != "none") {
    home.packages = [ pkgs.kando ];

    systemd.user.services.kando = {
      Unit = {
        Description = "Kando pie menu";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = lib.getExe pkgs.kando;
        # Same slice as launched apps, so systemd-oomd treats it as one.
        Slice = "app.slice";
        Restart = "on-failure";
        RestartSec = 2;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
