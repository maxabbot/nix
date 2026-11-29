# home/max/discord.nix — Discord with Vencord, via Nixcord (flake input).
# Nixcord packages the Discord client itself from a pinned upstream build
# (bundled Electron, Discord's updater off), so `nix flake update nixcord` is
# how Discord updates — the plain package is gone from comms.nix.
#
# Plugins are declared here; toggling one in Discord's Vencord settings is
# overwritten on the next rebuild. Nixcord's option names can differ from the
# in-client names — copy them from https://4evy.github.io/nixcord/. Only
# plugins marked "Shared" or "Vencord-only" in its reference work here
# (the "Equicord-only" ones need `discord.equicord` instead).
#
# Theme: Stylix's nixcord target, from the base16 scheme (stylix.nix), left on.
{
  lib,
  config,
  inputs,
  ...
}:
let
  gui = config.custom.hm.compositor != "none";
in
{
  imports = [ inputs.nixcord.homeModules.nixcord ];

  config = lib.mkIf gui {
    programs.nixcord = {
      enable = true;
      discord.vencord.enable = true;

      config = {
        # Vencord updates with the flake, not from inside the client.
        autoUpdate = false;
        autoUpdateNotification = false;
        notifyAboutUpdates = false;

        plugins = {
          # Privacy
          clearUrls.enable = true; # strip tracking params from links you send

          # Quality of life
          betterSettings.enable = true; # faster settings menu, sections in a context menu
          crashHandler.enable = true; # recover from a renderer crash without restarting
          imageZoom.enable = true; # scroll to zoom images/GIFs in the viewer
          messageLinkEmbeds.enable = true; # preview the message a discord.com link points at
          reverseImageSearch.enable = true; # image context menu → search the web
          translate.enable = true; # translate button on messages
          whoReacted.enable = true; # avatars of who reacted
          volumeBooster.enable = true; # user/stream volume above 200%
          betterGifPicker.enable = true;

          # Server info
          memberCount.enable = true; # online/total members in the member list
          permissionsViewer.enable = true; # view a member's/channel's permissions

          # Pairs with Spicetify (spicetify.nix): Spotify controls above the
          # account panel. Needs the Spotify account linked under Connections.
          spotifyControls.enable = true;
          fixSpotifyEmbeds.enable = true; # embeds respect Discord's volume
        };
      };
    };
  };
}
