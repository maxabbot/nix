# Kando — pie-menu app launcher (Super+A, bound in config/hypr/hyprland.lua).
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
  launch = id: {
    type = "command";
    data = {
      command = "systemd-run --user --scope --quiet --collect --slice=app.slice -- ${lib.getExe' pkgs.gtk3 "gtk-launch"} ${id}";
      detached = true;
      isolated = false;
      # Run after the overlay closes, so the new window takes focus.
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
              (app 90 "Firefox" "firefox" "firefox")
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
    ];
  };

  settings = {
    version = pkgs.kando.version;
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
