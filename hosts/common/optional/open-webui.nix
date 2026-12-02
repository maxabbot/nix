# Open WebUI — a ChatGPT-style chat page for home-desktop's Ollama
# (ollama.nix). http://home-desktop:8080, opened as the "AI Chat" app
# (pwas.nix) from either workstation; tailnet-only, like Ollama.
#
# Single-user, no login (WEBUI_AUTH off): the tailnet is the access control,
# as for Ollama and ComfyUI. Open WebUI can't switch to multi-user later
# without starting from a fresh data dir (/var/lib/open-webui).
#
# The package is pkgs.unstableCuda's (flake.nix) only because Open WebUI is
# unfree, so cache.nixos.org doesn't carry it and cache.nixos-cuda.org does —
# without that, every bump builds its frontend locally. The module's sandbox
# closes /dev, so it runs on the CPU either way; the LLMs run in Ollama.
# Chats, settings and the embedding model for document chat (downloaded on
# first use) live in /var/lib/open-webui.
{ config, pkgs, ... }:
{
  assertions = [
    {
      assertion = config.services.ollama.enable;
      message = "open-webui.nix is a front end for ollama.nix; import that too.";
    }
  ];

  services.open-webui = {
    enable = true;
    package = pkgs.unstableCuda.open-webui;
    host = "0.0.0.0";
    port = 8080;
    # Replaces the module's default set, so its three no-telemetry flags are
    # restated here.
    environment = {
      SCARF_NO_ANALYTICS = "True";
      DO_NOT_TRACK = "True";
      ANONYMIZED_TELEMETRY = "False";
      OLLAMA_BASE_URL = "http://127.0.0.1:${toString config.services.ollama.port}";
      # No OpenAI-compatible API is configured; don't show its errors.
      ENABLE_OPENAI_API = "False";
      WEBUI_AUTH = "False";
      WEBUI_URL = "http://home-desktop:8080";
    };
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ config.services.open-webui.port ];
}
