# ComfyUI — image/video generation on the GPU (home-desktop, RTX 4070 12 GB).
# Web UI at http://home-desktop:8188, tailnet-only like Ollama (ollama.nix):
# ComfyUI has no authentication, and anyone reaching it can run arbitrary
# custom-node code. Listens everywhere, firewall opens tailscale0 alone.
#
# The service module is unstable's (26.05 has none), imported by path like
# productivity.nix's dux-greeter. The package is pkgs.unstableCuda's (flake.nix;
# pkgs.unstable's torch is CPU-only), prebuilt on cache.nixos-cuda.org, which
# ollama.nix adds.
#
# Models: `models` below are fixed-output fetches pinned to a Hugging Face
# revision, symlinked into /var/lib/comfyui/models. The first switch
# downloads them (~16 GB over WiFi, so it takes a while). Anything else —
# LTX-2.3, gated models like FLUX.1 dev or FLUX.3 klein (they need a Hugging
# Face login) — goes in /var/lib/comfyui/models/<dir>/ by hand, or through
# ComfyUI-Manager; the module leaves files it didn't link alone. The bundled
# workflow templates (Workflow → Browse Templates) name the files each needs.
#
# Custom nodes installed through the Manager land in custom_nodes/ but can't
# pip-install their dependencies into the Nix env: a node whose deps aren't
# in `extraPackages` fails to load (shown in the service log). gguf is there
# for ComfyUI-GGUF (quantised FLUX/Wan).
#
# VRAM is shared with Ollama, which keeps a model loaded for 5 minutes after
# its last request: `ollama stop <model>` (or wait) before a big generation.
{
  config,
  inputs,
  pkgs,
  ...
}:
let
  # Hugging Face file pinned to a commit; hash is the LFS sha256 (from the
  # API's tree listing, so no download is needed to fill it in).
  hf =
    {
      repo,
      rev,
      path,
      hash,
      installPaths,
    }:
    {
      name = baseNameOf path;
      url = "https://huggingface.co/${repo}/resolve/${rev}/${path}";
      inherit hash installPaths;
    };

  flux2Klein = {
    repo = "Comfy-Org/Flux-2-Klein-4B";
    rev = "5b3abca5c0dc1ecd4eaf3340868d09063fc1c965";
  };

  inherit (config.custom.base) username;
  comfyOutput = "${config.users.users.${username}.home}/Pictures/ComfyUI";
in
{
  imports = [ "${inputs.nixpkgs-unstable}/nixos/modules/services/misc/comfyui.nix" ];

  assertions = [
    {
      assertion = config.services.tailscale.enable;
      message = "comfyui.nix opens its port on tailscale0 only; import tailscale.nix as well.";
    }
    {
      assertion = config.services.ollama.enable;
      message = "comfyui.nix relies on ollama.nix's cache.nixos-cuda.org substituter for CUDA torch.";
    }
  ];

  services.comfyui = {
    enable = true;
    package = pkgs.unstableCuda.comfyui;
    listen = [
      "0.0.0.0"
      "::"
    ];
    extraPackages = ps: [
      ps.comfyui-manager
      ps.gguf
    ];
    extraArgs = [ "--enable-manager" ];

    # FLUX.2 klein 4B (Apache-2.0): the step-distilled model (fast, ~4
    # steps), its Qwen3 4B text encoder and the FLUX.2 VAE — the files the
    # "Flux.2 Klein text to image" template asks for. ComfyUI loads the
    # encoder and the model one at a time, so both fit in 12 GB.
    models = map hf [
      (
        flux2Klein
        // {
          path = "split_files/diffusion_models/flux-2-klein-4b.safetensors";
          hash = "sha256-7D1Oczp3H2HAUvtIVsSLM2xV6vLGVIfCofrrm72no0M=";
          installPaths = "diffusion_models";
        }
      )
      (
        flux2Klein
        // {
          path = "split_files/text_encoders/qwen_3_4b.safetensors";
          hash = "sha256-bGcUmFc6wvelUBUCzM6NKwjqbKL2YcRY5wjzazbt/Fo=";
          installPaths = "text_encoders";
        }
      )
      {
        repo = "Comfy-Org/Flux-2-Dev";
        rev = "9630c1b4b6e690497ae0c19bb6b1b35d4ebedcb7";
        path = "split_files/vae/flux2-vae.safetensors";
        hash = "sha256-1k86aOHMT59OKbbg2jigIE/ppJ8tQFPw7B+hygL5xLU=";
        installPaths = "vae";
      }
    ];
  };

  # Generated images land in ~/Pictures/ComfyUI rather than the root-only
  # /var/lib/comfyui (0700), bind-mounted over the service's output/ (the
  # bind is set up by systemd, so ProtectHome doesn't hide it). The folder
  # is the user's, group comfyui and setgid, so the service can write and
  # the user can browse and delete without sudo; restic backs it up.
  systemd.tmpfiles.rules = [
    "d ${comfyOutput} 2775 ${username} comfyui -"
  ];
  systemd.services.comfyui.serviceConfig.BindPaths = [ "${comfyOutput}:/var/lib/comfyui/output" ];

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ config.services.comfyui.port ];
}
