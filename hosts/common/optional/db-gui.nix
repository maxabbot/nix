{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    beekeeper-studio
    dbgate # trialling as a Beekeeper replacement
    mycli
    litecli
    postgresql_18 # psql, pg_dump, pg_restore (the client tools; no server runs)
  ];
}
