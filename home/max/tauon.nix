# Tauon Music Box — the local music library player (~/SyncDrive/Music).
# mpv stays the default for opening single audio files (modules/home/theme.nix).
#
# Theme: config/tauon/gruvbox-material.ttheme, rendered from the palette into
# Tauon's user theme folder. The theme choice and the keys below live in
# tauon.conf, which Tauon rewrites on exit, so they're set on activation rather
# than symlinked; an in-app change to one of them reverts on the next rebuild,
# everything else in the file is Tauon's. Tauon only reads the file at
# startup, and if it's open during a rebuild it writes its old values back
# when it quits — restart it after the switch.
{
  pkgs,
  lib,
  config,
  ...
}:
let
  gui = config.custom.hm.compositor != "none";
  renderTheme = import ../../config/stylix/palette-subst.nix { inherit lib; };
  themeName = "Gruvbox Material";
  dataDir = "${config.xdg.dataHome}/TauonMusicBox";

  # Fonts are Pango descriptions ("Family Style"). Inter has no condensed cut,
  # so the condensed slots take the regular ones.
  font = config.stylix.fonts.sansSerif.name;
  settings = {
    theme-name = themeName;
    use-custom-fonts = true;
    font-main-standard = font;
    font-main-medium = "${font} Medium";
    font-main-bold = "${font} Bold";
    font-main-condensed = font;
    font-main-condensed-bold = "${font} Bold";
    # Tiled under Hyprland — a maximise button does nothing useful
    hide-maximize-button = true;
    # Tauon never watches folders: a folder playlist only picks up new files
    # on Menu → "Reload All Folders" (or a tab's "Rescan Folder"). With these
    # set, that same reload also imports any new .m3u8 under the library —
    # imported playlist files auto-import, so they re-read themselves when the
    # file changes (checked at startup and on switching to the tab).
    playlist_folder_path = "${config.home.homeDirectory}/SyncDrive/Music";
    autoscan_playlist_folder = true;
  };

  # tauon.conf lines are `key = value`, strings quoted, bools bare.
  confLine =
    key: value: "${key} = ${if lib.isBool value then lib.boolToString value else ''"${value}"''}";

  setKey = key: value: ''
    line=${lib.escapeShellArg (confLine key value)}
    if grep -q ${lib.escapeShellArg "^${key} *="} "$conf"; then
      ${pkgs.gnused}/bin/sed -i "s|^${key} *=.*|$line|" "$conf"
    else
      printf '%s\n' "$line" >> "$conf"
    fi
  '';
in
lib.mkIf gui {
  home.packages = [ pkgs.tauon ];

  xdg.dataFile."TauonMusicBox/theme/${themeName}.ttheme".text =
    renderTheme ../../config/tauon/gruvbox-material.ttheme;

  # A file holding only these keys is a valid seed — Tauon fills in every
  # other key with its default.
  home.activation.tauonSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ -z "''${DRY_RUN:-}" ]; then
      conf=${lib.escapeShellArg "${dataDir}/tauon.conf"}
      mkdir -p ${lib.escapeShellArg dataDir}
      touch "$conf"
      ${lib.concatStrings (lib.mapAttrsToList setKey settings)}
    fi
  '';
}
