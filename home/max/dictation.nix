# Voice dictation — voxtype (whisper.cpp on the GPU via Vulkan) types what you
# say at the cursor. Enabled per host by the `dictation` hmArg (flake.nix):
# home-desktop runs it on the RTX 4070, framework on its Arc iGPU — local on
# both, so the laptop doesn't need the desktop on or the tailnet up.
#
# Super+Z starts recording, Super+Z again stops it: the speech is
# transcribed and typed into the focused window with wtype (clipboard if that
# fails). Super+Shift+Z throws a recording away. Binds in
# config/hypr/hyprland.lua; on a host without this they do nothing.
#
# A toggle, not hold-to-talk: a Hyprland release bind only fires if the
# modifiers at release match, so letting go of Super before Z would leave it
# recording (an ignore_mods release bind on bare Z would eat every typed z).
# For hold-to-talk, give it a modifier-free key (e.g. F13 from the Sofle via
# Vial) and bind `voxtype record start` on press / `stop` with release = true.
#
# The model loads onto the GPU only for each transcription (on_demand_loading)
# so it doesn't hold ~1 GB of VRAM that games, Ollama and ComfyUI share.
{
  lib,
  pkgs,
  osConfig,
  # Defaulted in flake.nix sharedHmArgs (like lanMouse).
  dictation,
  ...
}:
let
  voxtype = pkgs.unstable.voxtype-vulkan;

  # Whisper large-v3-turbo, 8-bit: near the full model's accuracy at half its
  # size. Pinned to a whisper.cpp HF revision; the hash is the LFS sha256.
  model = pkgs.fetchurl {
    name = "ggml-large-v3-turbo-q8_0.bin";
    url = "https://huggingface.co/ggerganov/whisper.cpp/resolve/5359861c739e955e79d9a303bcbc70fb988958b1/ggml-large-v3-turbo-q8_0.bin";
    hash = "sha256-MX62nBFnPJ3h4fDUWbJTmZgE7HGsTCPBfs9fviTiWaE=";
  };

  settings = {
    state_file = "auto"; # `voxtype record toggle` needs it
    # The compositor drives it (binds above); evdev would need the input group.
    hotkey.enabled = false;
    audio = {
      device = "default"; # ALSA name; PipeWire's default source
      max_duration_secs = 120;
      # No beeps: with feedback on, the daemon holds a playback stream open
      # for good, so the speaker sink never idles (PipeWire ~8% CPU, the
      # audio codec never suspends).
      feedback.enabled = false;
    };
    whisper = {
      model = "${model}";
      language = "en";
      on_demand_loading = true;
      flash_attention = true;
      # Spelling and the proper nouns that come up here.
      initial_prompt = "New Zealand English spelling. NixOS, Hyprland, Tailscale, Ollama, opencode, ComfyUI.";
    };
    output = {
      mode = "type";
      fallback_to_clipboard = true;
    };
  };
  configFile = (pkgs.formats.toml { }).generate "voxtype-config.toml" settings;
in
{
  config = lib.mkIf dictation {
    home.packages = [ voxtype ];

    xdg.configFile."voxtype/config.toml".source = configFile;

    systemd.user.services.voxtype = {
      Unit = {
        Description = "Voxtype voice dictation daemon";
        Documentation = "https://voxtype.io";
        After = [
          "graphical-session.target"
          "pipewire.service"
        ];
        PartOf = [ "graphical-session.target" ];
        X-Restart-Triggers = [ "${configFile}" ];
      };
      Service = {
        ExecStart = "${lib.getExe voxtype} -q daemon";
        # whisper.cpp's Vulkan backend may pick an iGPU (the 13700K's) as
        # device 0; on an NVIDIA host point it at the card. framework has only
        # the Arc, which is device 0 anyway.
        Environment = lib.optional (lib.elem "nvidia" osConfig.services.xserver.videoDrivers) "VOXTYPE_VULKAN_DEVICE=nvidia";
        Restart = "on-failure";
        RestartSec = 5;
        Slice = "app.slice";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
