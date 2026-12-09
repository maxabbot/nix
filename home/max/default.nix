# No `? default`s in this signature: HM resolves these args before signature
# defaults could apply, so every one must be set for every host — in
# sharedHmArgs (flake.nix), or in each host's hmArgs (compositor, monitors).
{
  compositor,
  monitors,
  inputs,
  wallpaper,
  wallpaperPortrait,
  wallpaperNight,
  wallpaperEngine,
  lockWallpaper,
  kanshi,
  ...
}:
{
  imports = [
    ../../modules/home/default.nix
    ./calendar.nix
    ./claude.nix
    ./dictation.nix
    ./opencode.nix
    ./git.nix
    ./cli.nix
    ./desktop.nix
    ./lan-mouse.nix
    ./luciole.nix
    ./mixxx.nix
    ./packages.nix
    ./pentest.nix
    ./spicetify.nix
    ./tauon.nix
    ./discord.nix
    ./terminal-toys.nix
    ./tui-themes.nix
    inputs.nix-index-database.homeModules.nix-index
  ];

  custom.hm = {
    inherit
      compositor
      monitors
      kanshi
      wallpaper
      wallpaperPortrait
      wallpaperNight
      wallpaperEngine
      lockWallpaper
      ;
  };

  home = {
    username = "max";
    homeDirectory = "/home/max";
    stateVersion = "24.11";
  };
}
