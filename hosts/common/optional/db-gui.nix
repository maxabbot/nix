{ pkgs, ... }:
let
  palette = import ../../../config/stylix/palette.nix;

  # Antares has only its own dark/light themes and no custom-theme hook, but
  # nixpkgs builds it from source and its dark UI is a handful of SCSS
  # variables plus some literals in dark-theme.scss — so recolour those from
  # the palette before the build. Only the dark theme is touched (the light one
  # stays stock); the editor defaults to Ace's `gruvbox` unless one was picked
  # in Settings. Literals not listed (white/black tints, connection label
  # colours) are left alone.
  antares-gruvbox = pkgs.antares.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace src/renderer/scss/_variables.scss \
        --replace-fail '$body-bg-dark: #1d1d1d' '$body-bg-dark: ${palette.bg0}' \
        --replace-fail '$body-font-color-dark: #fff' '$body-font-color-dark: ${palette.fg}' \
        --replace-fail '$bg-color-dark: #1d1d1d' '$bg-color-dark: ${palette.bg0}' \
        --replace-fail '$bg-color-light-dark: #3f3f3f' '$bg-color-light-dark: ${palette.bg1}' \
        --replace-fail '$bg-color-gray: #272727' '$bg-color-gray: ${palette.bgAlt}' \
        --replace-fail '$light-color: #fdfdfd' '$light-color: ${palette.fg}' \
        --replace-fail '$primary-color: #e36929' '$primary-color: ${palette.yellow}' \
        --replace-fail '$success-color: #32b643' '$success-color: ${palette.green}' \
        --replace-fail '$error-color: #de3b28' '$error-color: ${palette.red}' \
        --replace-fail '$warning-color: #e0a40c' '$warning-color: ${palette.orange}' \
        --replace-fail '$string-color: seagreen' '$string-color: ${palette.green}' \
        --replace-fail '$number-color: cornflowerblue' '$number-color: ${palette.purple}' \
        --replace-fail '$date-color: coral' '$date-color: ${palette.orange}' \
        --replace-fail '$bit-color: lightskyblue' '$bit-color: ${palette.blue}' \
        --replace-fail '$blob-color: darkorchid' '$blob-color: ${palette.brown}' \
        --replace-fail '$array-color: yellowgreen' '$array-color: ${palette.aqua}' \
        --replace-fail '$enum-color: goldenrod' '$enum-color: ${palette.yellow}' \
        --replace-fail '$unknown-color: gray' '$unknown-color: ${palette.gray}'

      sed -i \
        -e 's/#151515/${palette.bg0Hard}/g; s/#111;/${palette.bg0Hard};/g' \
        -e 's/#1d1d1d/${palette.bg0}/g; s/#272727/${palette.bgAlt}/g' \
        -e 's/#3f3f3f/${palette.bg1}/g; s/#333 /${palette.bg1} /g; s/#444/${palette.bg2}/g' \
        -e 's/color: #fff;/color: ${palette.fg};/g' \
        -e 's|rgb(48 55 66 / 95%)|${palette.bg1}|' \
        -e 's/#c9561a99/${palette.accentBg}/; s/#c9571a33/${palette.accentBg}80/; s/#e0d00c/${palette.yellow}/' \
        src/renderer/scss/themes/dark-theme.scss

      # Sidebar table-size pies: lime on white → green on a dim grey.
      substituteInPlace src/renderer/components/WorkspaceExploreBarSchema.vue \
        --replace-fail 'conic-gradient(lime ''${perc}%, white 0)' 'conic-gradient(${palette.green} ''${perc}%, ${palette.bg3} 0)'

      substituteInPlace src/renderer/stores/settings.ts \
        --replace-fail "isDarkTheme.matches ? 'twilight'" "isDarkTheme.matches ? 'gruvbox'"
    '';
  });
in
{
  environment.systemPackages = with pkgs; [
    beekeeper-studio
    antares-gruvbox # trialling as a Beekeeper replacement (MySQL/Postgres/SQLite)
    mycli
    litecli
    postgresql_18 # psql, pg_dump, pg_restore (the client tools; no server runs)
  ];
}
