# modules/home/theme.nix — Supplementary theming on top of Stylix.
# Stylix owns: GTK theme/font/cursor, Qt, base16 colours, pointer cursor, and
# the icon theme (stylix.icons in hosts/common/optional/stylix.nix — it feeds
# both the GTK setting and qt5ct/qt6ct's icon_theme, which a hand-rolled
# gtk.iconTheme here could not reach).
# We own: dark-mode prefs, Wayland/Electron env vars, MIME apps, Thunar's
# translucency.
# Everything here is GUI-only, so the whole module is gated on a compositor
# being configured.
{
  lib,
  config,
  ...
}:
let
  palette = import ../../config/stylix/palette.nix;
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
    "thunar.desktop" = [ "inode/directory" ];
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

    # ── Thunar defaults ──────────────────────────────────────────────────────────
    # Written into xfconf on activation (needs programs.xfconf, productivity.nix).
    # New windows open in list view (the default "void" means "last view used").
    xfconf.settings.thunar = {
      "default-view" = "ThunarDetailsView";
      # Fixed column widths. Auto-sizing ("expand columns as needed", the
      # default) stretched Name and Type to fill a wide window, leaving Date
      # Modified stranded at the far edge, and on a narrow one pushed it off
      # screen behind a horizontal scrollbar. Widths are indexed by Thunar
      # 4.20's column enum: [2] date modified, [8] name, [11] size, [13] type;
      # the 50s are hidden columns. Resizing a column by hand lasts until the
      # next nixup.
      "last-details-view-fixed-columns" = true;
      "last-details-view-column-widths" = "50,50,140,50,50,50,50,50,600,50,50,90,50,220";
    };

    # ── Translucent Thunar ───────────────────────────────────────────────────────
    # The window background carries the alpha (0.75, like kitty) and
    # every pane on top of it goes transparent, so the layers don't stack
    # back up to near-solid. GTK3 drops its Wayland opaque region once the
    # background has alpha, and Hyprland blurs behind it. Selected rows keep
    # their solid highlight via :not(:selected). User gtk.css outranks the
    # theme regardless of specificity, so :backdrop (unfocused) stays
    # translucent too. Stylix owns gtk.css, hence its extraCss hook rather
    # than gtk.gtk3.extraCss.
    stylix.targets.gtk.extraCss = ''
      window.thunar { background-color: alpha(${palette.bg0}, 0.75); }
      window.thunar .view:not(:selected),
      window.thunar iconview:not(:selected),
      window.thunar treeview:not(:selected),
      window.thunar row:not(:selected),
      window.thunar scrolledwindow,
      window.thunar viewport,
      window.thunar placessidebar,
      window.thunar .sidebar,
      window.thunar list,
      window.thunar toolbar,
      window.thunar .toolbar,
      window.thunar headerbar,
      window.thunar menubar,
      window.thunar statusbar,
      window.thunar paned,
      window.thunar notebook,
      window.thunar notebook > stack,
      window.thunar notebook > header {
        background-color: transparent;
        background-image: none;
      }
    '';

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
