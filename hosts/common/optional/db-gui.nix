{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    beekeeper-studio
    mycli
    litecli
    postgresql_18 # psql, pg_dump, pg_restore (the client tools; no server runs)
  ];
}
