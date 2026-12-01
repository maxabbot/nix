{ pkgs, ... }:
{
  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
    defaultNetwork.settings.dns_enabled = true;
  };

  # `podman compose` and the shell's `dc` alias both need a compose provider.
  environment.systemPackages = [ pkgs.podman-compose ];
}
