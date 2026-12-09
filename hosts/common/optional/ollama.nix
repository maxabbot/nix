# Ollama — local LLMs on the GPU (home-desktop, RTX 4070, 12 GB VRAM).
#
# Served to the tailnet only: Ollama has no authentication at all, so anyone
# who can reach the port can use the GPU and pull/delete models. It listens on
# every interface, but the firewall opens it on tailscale0 alone (the
# lan-mouse.nix pattern). Clients use http://home-desktop:11434 — opencode
# (home/max/opencode.nix) from either workstation, or
# `OLLAMA_HOST=home-desktop ollama run <model>`.
#
# Models in `loadModels` are pulled by ollama-model-loader.service after a
# switch (in the background; several GB over WiFi). Others can be pulled by
# hand (`ollama pull <tag>`) — syncModels is off, so those aren't deleted.
# They live in /var/lib/ollama.
#
# VRAM is shared with games: a model unloads after 5 minutes idle (Ollama's
# default OLLAMA_KEEP_ALIVE), so leave that alone rather than pinning one.
{ config, pkgs, ... }:
{
  assertions = [
    {
      assertion = config.services.tailscale.enable;
      message = "ollama.nix opens its port on tailscale0 only; import tailscale.nix as well.";
    }
  ];

  services.ollama = {
    enable = true;
    # The CUDA build. Unstable's: Ollama ships support for new model
    # architectures every few releases (stable 26.05 lags by weeks), and
    # the package is self-contained. Prebuilt on cache.nixos-cuda.org (below) —
    # without it this compiles CUDA kernels for an hour or more.
    package = pkgs.unstable.ollama-cuda;
    host = "0.0.0.0";
    port = 11434;
    loadModels = [
      "qwen3.5:9b" # opencode's default: fits with a long context
      # Writing quality. Google's quantisation-aware-trained checkpoint, not the
      # plain `12b` tag (a post-hoc Q4_K_M): the int4 loss was trained out, so
      # near-bf16 quality at 7.2 GB against 8.0.
      "gemma4:12b-it-qat"
      # Pentesting: abliterated (refusal direction removed) Qwen 3.5. Q8, not
      # Q4: in Purpleshift's local pentest benchmark (May 2026, stock models)
      # the 9B found 5/5 vulns at Q8, 4/5 at Q4. The 9B (10.7 GB) slightly
      # spills past 12 GB VRAM with 32k context; the 35B-A3B MoE (38.7 GB,
      # ~3B active) runs mostly from RAM — slower, stronger.
      "huihui_ai/qwen3.5-abliterated:9b-q8_0"
      "huihui_ai/qwen3.5-abliterated:35b-a3b-q8_0"
    ];
    environmentVariables = {
      # Ollama's default context is 4k tokens, which a coding agent's system
      # prompt and tool definitions alone nearly fill (opencode truncates and
      # tool calls start failing). 32k fits beside a 9–12B model in 12 GB
      # with flash attention and an 8-bit KV cache (half fp16's size, and
      # near-lossless). `ollama ps` shows the context a loaded model got.
      OLLAMA_CONTEXT_LENGTH = "32768";
      OLLAMA_FLASH_ATTENTION = "1";
      OLLAMA_KV_CACHE_TYPE = "q8_0";
    };
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ config.services.ollama.port ];

  # The NixOS CUDA team's cache: Hydra doesn't build unfree CUDA packages, so
  # cache.nixos.org has no ollama-cuda. nix.settings only reach nix-daemon
  # after a switch, so the first switch with this file would compile
  # ollama-cuda and cudnn (fetching ~900 MB archives from NVIDIA). Prebuild
  # the system once as root with the cache passed by hand (only root's
  # substituter options are trusted; nixup-safe's own `nix build` runs as
  # max), then run nixup-safe, which finds everything already in the store:
  #   sudo nix build --no-link \
  #     /etc/nixos#nixosConfigurations.home-desktop.config.system.build.toplevel \
  #     --option extra-substituters https://cache.nixos-cuda.org \
  #     --option extra-trusted-public-keys cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M=
  #   nixup-safe
  nix.settings = {
    substituters = [ "https://cache.nixos-cuda.org" ];
    trusted-public-keys = [ "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M=" ];
  };
}
