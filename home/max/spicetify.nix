# home/max/spicetify.nix — the Spotify client, patched by Spicetify
# (spicetify-nix flake input) with a Gruvbox Material theme, a few extensions
# and custom apps. programs.spicetify installs the patched client itself, so
# plain `spotify` is not in packages.nix.
#
# Everything is applied at build time: there's no `spicetify apply` to run, and
# Spotify's own auto-updates can't undo it (the store copy is read-only). A
# nixpkgs Spotify bump can occasionally break an extension until spicetify-nix
# catches up — drop it from the list if one stops loading.
#
# Stylix's spicetify target is off: its color.ini paints the player bar and
# every button base04 grey. This one is mapped from the palette by hand, with
# yellow as the accent, like the DMS theme (config/dms/gruvbox-material.json).
{
  pkgs,
  lib,
  config,
  inputs,
  ...
}:
let
  gui = config.custom.hm.compositor != "none";
  palette = import ../../config/stylix/palette.nix;
  spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  c = name: lib.removePrefix "#" palette.${name};
in
{
  imports = [ inputs.spicetify-nix.homeManagerModules.default ];

  config = lib.mkIf gui {
    stylix.targets.spicetify.enable = false;

    programs.spicetify = {
      enable = true;

      # A colour-only theme on top of Spotify's own layout: color.ini and
      # nothing else, so there's no theme CSS to break on a client update.
      theme = {
        name = "gruvbox-material";
        src = pkgs.writeTextDir "color.ini" ''
          [base]
          text               = ${c "fg"}
          subtext            = ${c "grayBright"}
          main               = ${c "bg0"}
          main-elevated      = ${c "bg1"}
          highlight          = ${c "bg1"}
          highlight-elevated = ${c "bg2"}
          sidebar            = ${c "bg0Hard"}
          player             = ${c "bg0Hard"}
          card               = ${c "bgAlt"}
          shadow             = ${c "bg0Hard"}
          selected-row       = ${c "fgBright"}
          button             = ${c "yellow"}
          button-active      = ${c "yellow"}
          button-disabled    = ${c "bg3"}
          tab-active         = ${c "bg2"}
          notification       = ${c "bg2"}
          notification-error = ${c "red"}
          equalizer          = ${c "green"}
          misc               = ${c "bg3"}
        '';
        # Spotify's sidebar layout predates the current navigation bar.
        sidebarConfig = false;
      };
      colorScheme = "base";

      enabledExtensions = with spicePkgs.extensions; [
        fullAppDisplay # full-screen cover + track view (click the cover art)
        shuffle # "Shuffle+": a true Fisher–Yates shuffle of the context
        keyboardShortcut # vim-style navigation (press ? for the list)
        hidePodcasts # music only: drops podcasts/audiobooks from Home and Browse
      ];

      # Small CSS tweaks, independent of the theme. Fewer moving parts than a
      # full theme, but each one still targets Spotify's class names — drop
      # any that stops matching after a client update.
      enabledSnippets = with spicePkgs.snippets; [
        removeGradient # flat page headers instead of the album-colour wash
        modernScrollbar # thin overlay scrollbars
        smoothProgressBar
        roundedButtons
        roundedImages
        hideWhatsNewButton
        hideAudiobooksButton
      ];

      enabledCustomApps = with spicePkgs.apps; [
        lyricsPlus # synced lyrics from several providers, in the sidebar
      ];
    };
  };
}
