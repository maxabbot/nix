# Kando — pie menus: apps on Super+A, lock/suspend/reboot/logout on
# Super+Shift+A (both bound in config/hypr/hyprland.lua).
#
# Runs as a user service so the menu opens instantly; a Hyprland bind calls
# its global shortcut (Kando can't grab keys itself on Hyprland), by the
# menu's `shortcutID` below.
#
# Declarative: menus.json and config.json are store symlinks, so Kando's
# editor can't save (`ignoreWriteProtectedConfigFiles` keeps it quiet about
# that) — change the wheel here and `nixup`; the service restarts when either
# file changes. Kando's other state (achievements, session) stays writable.
#
# Keyboard: every item has an arrow quickSelectKey matching its side of the
# wheel (angles: 0 = up, 90 = right, 180 = down, 270 = left). A submenu's
# back-link sits opposite the side it opened from, so each submenu has three
# free sides. Backspace = parent menu, Esc = close.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Launch by desktop ID so PWAs etc. keep their .desktop Exec line, in a
  # scope under app.slice like hyprland.lua's app() — otherwise the app
  # lands in kando.service's cgroup and dies (or is OOM-killed) with it.
  launch =
    id:
    run "systemd-run --user --scope --quiet --collect --slice=app.slice -- ${lib.getExe' pkgs.gtk3 "gtk-launch"} ${id}";

  run = command: {
    type = "command";
    data = {
      inherit command;
      detached = true;
      isolated = false;
      # Run after the overlay closes, so the new window takes focus (and the
      # lock screen isn't drawn under a still-open menu).
      delayed = true;
    };
  };

  keyFor = {
    "0" = "Up";
    "90" = "Right";
    "180" = "Down";
    "270" = "Left";
  };

  # icon: a name from the system icon theme (Papirus), as in the .desktop file.
  item =
    angle: name: icon: rest:
    {
      inherit name icon angle;
      iconTheme = "system";
      quickSelectKey = keyFor.${toString angle};
    }
    // rest;

  app =
    angle: name: icon: id:
    item angle name icon (launch id);
  # A command item with a Material Symbols icon (no app icon to borrow).
  action =
    angle: name: icon: command:
    item angle name icon (run command) // { iconTheme = "material-symbols-rounded"; };
  # Submenu icons come from Kando's bundled Material Symbols.
  submenu =
    angle: name: icon: children:
    item angle name icon {
      type = "submenu";
      iconTheme = "material-symbols-rounded";
      inherit children;
    };

  menus = {
    version = pkgs.kando.version;
    collections = [ ];
    menus = [
      {
        shortcutID = "apps";
        shortcut = "";
        centered = false;
        anchored = false;
        hoverMode = false;
        tags = [ ];
        root = {
          type = "submenu";
          name = "Apps";
          icon = "apps";
          iconTheme = "material-symbols-rounded";
          children = [
            (app 0 "Chrome" "google-chrome" "google-chrome")
            (app 90 "Obsidian" "obsidian" "obsidian")
            # Opens downward: back-link is up.
            (submenu 180 "More" "more_horiz" [
              (app 270 "Spotify" "spotify-client" "spotify")
              (app 180 "Steam" "steam" "steam")
              (app 90 "Luciole" "dev.noctalia.luciole" "dev.noctalia.luciole")
            ])
            # Opens leftward: back-link is right.
            (submenu 270 "Work" "work" [
              (app 0 "Outlook" "ms-outlook" "pwa-outlook")
              (app 270 "Teams" "teams" "pwa-teams")
              (app 180 "Google Chat" "google-chat" "pwa-google-chat")
            ])
          ];
        };
      }
      # Super+Shift+A. Same commands as hyprland.lua's Super+L / Super+Shift+L;
      # the session runs under UWSM, so logout is `uwsm stop`. No confirmation,
      # like the binds — Super+Shift+E (DMS's power menu) is the careful route.
      {
        shortcutID = "system";
        shortcut = "";
        centered = true;
        anchored = false;
        hoverMode = false;
        tags = [ ];
        root = {
          type = "submenu";
          name = "System";
          icon = "power_settings_new";
          iconTheme = "material-symbols-rounded";
          children = [
            (action 0 "Lock" "lock" "loginctl lock-session")
            (action 90 "Suspend" "bedtime" "systemctl suspend")
            (action 180 "Reboot" "restart_alt" "systemctl reboot")
            (action 270 "Log out" "logout" "uwsm stop")
          ];
        };
      }
    ];
  };

  palette = import ../../config/stylix/palette.nix;

  settings = {
    version = pkgs.kando.version;
    # Bundled "default" theme, recoloured from the palette: Kando exposes a
    # theme's `colors` as CSS variables and takes per-theme overrides here
    # (dark-mode variants stay off, so only menuThemeColors applies).
    menuTheme = "default";
    menuThemeColors.default = with palette; {
      "background-color" = bg0;
      "text-color" = fg;
      "border-color" = bg3;
      # Selected-row tint, as in DMS; also the active connector.
      "hover-color" = accentBg;
      # Selection wedges: yellow under the hovered side, a dim veil elsewhere.
      "wedge-highlight-color" = "${yellow}33";
      "wedge-color" = "${bg0Hard}66";
    };
    ignoreWriteProtectedConfigFiles = true;
    showIntroductionDialog = false;
    # Updates come from nixpkgs, not Kando's own check.
    enableVersionCheck = false;
    enableAchievementNotifications = false;
    soundTheme = "none";
  };

  json = pkgs.formats.json { };
  menusFile = json.generate "kando-menus.json" menus;
  settingsFile = json.generate "kando-config.json" settings;
in
{
  config = lib.mkIf (config.custom.hm.compositor != "none") {
    home.packages = [ pkgs.kando ];

    xdg.configFile = {
      "kando/menus.json".source = menusFile;
      "kando/config.json".source = settingsFile;
    };

    systemd.user.services.kando = {
      Unit = {
        Description = "Kando pie menu";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
        X-Restart-Triggers = [
          "${menusFile}"
          "${settingsFile}"
        ];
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
