# modules/home/theme.nix — Supplementary theming on top of Stylix.
# Stylix owns: GTK theme/font/cursor, Qt, base16 colours, pointer cursor, and
# the icon theme (stylix.icons in hosts/common/optional/stylix.nix — it feeds
# both the GTK setting and qt5ct/qt6ct's icon_theme, which a hand-rolled
# gtk.iconTheme here could not reach).
# We own: dark-mode prefs, Wayland/Electron env vars, MIME apps.
# Everything here is GUI-only, so the whole module is gated on a compositor
# being configured.
{
  lib,
  config,
  ...
}:
let
  # Every type a default is declared for, grouped by app. Anything left out
  # goes to whichever installed .desktop happens to claim it — which is how
  # CSVs landed in Krita, archives in zathura's comic-book reader, and .docx
  # in Calibre's ebook editor.
  mimeDefaults = {
    "dev.zed.Zed.desktop" = [
      "text/plain"
      "application/json"
      "application/xml"
      "text/xml"
      "application/x-yaml"
      "application/yaml"
      "application/toml"
      "text/x-python"
      "text/x-csrc"
      "text/x-chdr"
      "text/x-log"
    ];
    # mdr in kitty — the entry is in home/max/packages.nix.
    "mdr.desktop" = [
      "text/markdown"
      "text/x-markdown"
    ];
    "firefox.desktop" = [
      "text/html"
      "x-scheme-handler/http"
      "x-scheme-handler/https"
    ];
    "org.pwmt.zathura.desktop" = [ "application/pdf" ];
    "imv.desktop" = [
      "image/png"
      "image/jpeg"
      "image/gif"
      "image/svg+xml"
      "image/webp"
      "image/avif"
      "image/bmp"
      "image/tiff"
      "image/heif"
      "image/heic"
    ];
    "mpv.desktop" = [
      "video/mp4"
      "video/x-matroska"
      "video/webm"
      "audio/mpeg"
      "audio/flac"
      "audio/x-flac"
    ];
    "onlyoffice-desktopeditors.desktop" = [
      # Krita's krita_csv.desktop (CSV as animation timing data) claims these.
      "text/csv"
      "text/tab-separated-values"
      "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
      "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
      "application/vnd.openxmlformats-officedocument.presentationml.presentation"
      "application/msword"
      "application/vnd.ms-excel"
      "application/vnd.ms-powerpoint"
      "application/vnd.oasis.opendocument.text"
      "application/vnd.oasis.opendocument.spreadsheet"
      "application/vnd.oasis.opendocument.presentation"
      "application/rtf"
    ];
    "org.gnome.FileRoller.desktop" = [
      "application/zip"
      "application/x-tar"
      "application/x-compressed-tar"
      "application/gzip"
      "application/x-7z-compressed"
      "application/vnd.rar"
    ];
    "dev.noctalia.luciole.desktop" = [ "inode/directory" ];
  };
  guiSessionVars = {
    QT_QPA_PLATFORM = "wayland;xcb";
    QT_WAYLAND_DISABLE_WINDOWDECORATION = "1";
    GDK_SCALE = "1";
    ELECTRON_OZONE_PLATFORM_HINT = "auto";
    _JAVA_AWT_WM_NONREPARENTING = "1";
  };
in
{
  config = lib.mkIf (config.custom.hm.compositor != "none") {
    gtk = {
      enable = true;

      gtk3.extraConfig = {
        gtk-application-prefer-dark-theme = 1;
        gtk-decoration-layout = "close,minimize,maximize:";
      };

      gtk4.extraConfig = {
        gtk-application-prefer-dark-theme = 1;
      };
    };

    # ── Session variables ─────────────────────────────────────────────────────────
    # Also exported to environment.d: apps launched from DMS inherit the
    # systemd user manager's environment, which never sees hm-session-vars.sh
    # (zsh-only). XCURSOR_THEME is Stylix's (via home.pointerCursor) and is
    # mirrored for the same reason.
    home.sessionVariables = guiSessionVars;
    systemd.user.sessionVariables = guiSessionVars // {
      inherit (config.home.sessionVariables) XCURSOR_THEME;
    };

    # ── XDG MIME defaults ─────────────────────────────────────────────────────────
    xdg.mimeApps = {
      enable = true;
      defaultApplications = lib.concatMapAttrs (app: types: lib.genAttrs types (_: [ app ])) mimeDefaults;
    };
  };
}
