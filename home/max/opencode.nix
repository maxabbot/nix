# opencode — terminal coding agent, wired to home-desktop's Ollama
# (hosts/common/optional/ollama.nix) over the tailnet, so it works the same
# from either workstation. Needs home-desktop on and on the tailnet; when it
# isn't, requests fail and opencode retries — switch to a hosted provider
# (`opencode auth login`) with /models.
#
# `models` must name models home-desktop has pulled: its `loadModels`, or any
# pulled by hand. The limits tell opencode when to compact; keep `context` at
# or below OLLAMA_CONTEXT_LENGTH there, or Ollama silently truncates the
# prompt. Settings use the `providers` shape (opencode 2.x; the older
# `provider` key still works but is deprecated).
{ pkgs, ... }:
let
  ollamaModel = name: {
    inherit name;
    capabilities.tools = true;
    limit = {
      context = 32768;
      output = 8192;
    };
  };
in
{
  programs.opencode = {
    enable = true;
    # Unstable's: opencode moves fast, and 26.05 has the 1.x line.
    package = pkgs.unstable.opencode;
    settings = {
      providers.ollama = {
        name = "Ollama (home-desktop)";
        package = "@ai-sdk/openai-compatible";
        settings.baseURL = "http://home-desktop:11434/v1";
        models = {
          "qwen3.5:9b" = ollamaModel "Qwen 3.5 9B";
          "gemma4:12b-it-qat" = ollamaModel "Gemma 4 12B (QAT)";
          # Abliterated, for authorised pentesting (ollama.nix). The 35B-A3B
          # MoE is the stronger tool-caller — small models stumble on tool
          # calls, and agentic recon leans on them — so prefer it over the 9B
          # here. Runs mostly from RAM, so slower.
          "huihui_ai/qwen3.5-abliterated:35b-a3b-q8_0" = ollamaModel "Qwen 3.5 35B-A3B abliterated";
        };
      };
      model = "ollama/qwen3.5:9b";
      # Nix owns the version; and no session sharing links.
      update = "disable";
      share = "disabled";
    };
  };
}
