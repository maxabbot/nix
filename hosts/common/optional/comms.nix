{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    # Discord isn't here: home/max/discord.nix installs it, with Vencord, from
    # Nixcord's pinned upstream build.
    zoom-us
  ];
}
