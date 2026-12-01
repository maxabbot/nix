# hosts/common/restic-common.nix — pieces shared by the two restic modules,
# optional/restic.nix (this host's backup) and optional/restic-maintenance.nix
# (the homelab repo's check/prune). A plain function, not a module:
#
#   common = import ../restic-common.nix { inherit lib pkgs; };
{ lib, pkgs }:
let
  curl = "${pkgs.curl}/bin/curl";
in
rec {
  # Both buckets live in B2's eu-central region, reached over its S3 API.
  endpointHost = "s3.eu-central-003.backblazeb2.com";
  endpoint = "https://${endpointHost}";

  # Shell line pinging the healthchecks.io check whose URL is in the file
  # `hcFile`, with `suffix` ("", "/start", "/fail"). A monitoring failure must
  # never become a job failure.
  ping = hcFile: suffix: ''
    ${curl} -fsS -m 20 --retry 3 --retry-delay 5 -o /dev/null \
      "$(cat ${lib.escapeShellArg hcFile})${suffix}" || true
  '';

  # A Persistent timer fires right after boot or resume, usually before the
  # network is up — and on the laptop, possibly before wifi has joined at all
  # (network-online.target means little on a workstation). Wait up to five
  # minutes for B2 to answer (any HTTP status counts) rather than fail and page
  # over a slow DHCP lease.
  waitForB2 = ''
    for _ in $(seq 1 20); do
      ${curl} -sS -m 10 -o /dev/null ${lib.escapeShellArg endpoint} && break
      sleep 15
    done
  '';

  # These are gaming machines as well: stay out of the way, at idle priority.
  # root, so it can read what it needs, but sandboxed to its cache and runtime
  # directories (each module sets ProtectHome to suit).
  quiet = {
    Nice = 19;
    CPUSchedulingPolicy = "idle";
    IOSchedulingClass = "idle";

    ProtectSystem = "strict";
    PrivateDevices = true;
    ProtectKernelTunables = true;
    ProtectKernelModules = true;
    ProtectControlGroups = true;
    RestrictNamespaces = true;
    RestrictRealtime = true;
    LockPersonality = true;
    NoNewPrivileges = true;
    RestrictAddressFamilies = [
      "AF_INET"
      "AF_INET6"
      "AF_UNIX"
    ];
  };
}
