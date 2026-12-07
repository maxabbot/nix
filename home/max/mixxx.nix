# Mixxx's Pioneer DDJ-400 mapping with Rekordbox's default behaviour, as an
# extra mapping "Pioneer DDJ-400 (Rekordbox defaults)" (the stock mapping
# stays available beside it), plus the settings that make a machine ready to
# DJ: that mapping on the DDJ's MIDI port, the BEAT FX effect list, and the
# DDJ as main + headphones output. Mixxx rewrites its own files, so the
# settings are written into them on activation — only after Mixxx's first run
# and only while it's closed (otherwise: quit it, rebuild). Changing them in
# Preferences reverts on the next rebuild, except the sound setup, which is
# only written while it doesn't use the DDJ at all.
#
# Built from the stock files in pkgs.mixxx, so Mixxx updates carry through:
# the XML gets a new name, a second script file
# (config/mixxx/Pioneer-DDJ-400-rekordbox.js, which overrides stock functions)
# and its LOAD buttons rebound to that script for instant doubles. Mixxx
# (hosts/common/optional/dj.nix) reads user mappings from ~/.mixxx/controllers.
{
  pkgs,
  lib,
  config,
  ...
}:
let
  stock = "${pkgs.mixxx}/share/mixxx/controllers";
  mapping = pkgs.runCommand "mixxx-ddj-400-rekordbox" { nativeBuildInputs = [ pkgs.perl ]; } ''
    mkdir $out
    cp ${stock}/Pioneer-DDJ-400-script.js $out/
    cp ${../../config/mixxx/Pioneer-DDJ-400-rekordbox.js} $out/Pioneer-DDJ-400-rekordbox.js

    perl -0pe '
      s{<name>Pioneer DDJ-400</name>}{<name>Pioneer DDJ-400 (Rekordbox defaults)</name>};
      s{(<file functionprefix="PioneerDDJ400" filename="Pioneer-DDJ-400-script.js"/>)}
       {$1\n            <file functionprefix="" filename="Pioneer-DDJ-400-rekordbox.js"/>};
      s{<key>LoadSelectedTrack</key>(\s*<status>0x96</status>\s*<midino>0x4[67]</midino>\s*<options>\s*)<Normal/>}
       {<key>PioneerDDJ400.loadPressed</key>$1<Script-Binding/>}g;
    ' ${stock}/Pioneer-DDJ-400.midi.xml > $out/Pioneer-DDJ-400-rekordbox.midi.xml

    # Fail the build if an upstream change stops a substitution from matching.
    x=$out/Pioneer-DDJ-400-rekordbox.midi.xml
    grep -q 'Rekordbox defaults' $x
    grep -q 'filename="Pioneer-DDJ-400-rekordbox.js"' $x
    test "$(grep -c 'PioneerDDJ400.loadPressed' $x)" -eq 2
    ! grep -q LoadSelectedTrack $x
  '';

  controller = "DDJ-400_MIDI_1"; # Mixxx's key for the "DDJ-400 MIDI 1" port

  # Written into Mixxx's own files on activation by
  # config/mixxx/apply-settings.py (see its header for when it skips).
  settings = {
    cfg = {
      ControllerPreset.${controller} =
        "${config.home.homeDirectory}/.mixxx/controllers/Pioneer-DDJ-400-rekordbox.midi.xml";
      Controller.${controller} = "1";
      Controls = {
        CueDefault = "1"; # cue mode: Pioneer (CDJ/Rekordbox behaviour and lights)
        RateRangePercent = "10"; # Rekordbox's default tempo range
        # Playing-deck protection on: a single LOAD press can't replace the live
        # track (Rekordbox defaults Load Lock off). Double-press doubles still work.
        LoadWhenDeckPlaying = "0";
      };
    };

    # BEAT FX SELECT steps through these, in this order; the mapping loads the
    # first into an empty slot at start-up. Every other built-in is hidden —
    # allEffects is Mixxx 2.5's full built-in list, so one Mixxx adds later
    # shows up as visible until it's listed here.
    visibleEffects = map (e: "org.mixxx.effects.${e}") [
      "echo"
      "reverb"
      "flanger"
      "phaser"
      "tremolo"
      "pitchshift"
      "glitch"
      "autopan"
      "filter"
      "moogladder4filter"
      "bitcrusher"
      "whitenoise"
    ];
    allEffects = map (e: "org.mixxx.effects.${e}") [
      "autopan"
      "balance"
      "bessel4lvmixeq"
      "bessel8lvmixeq"
      "biquadfullkilleq"
      "bitcrusher"
      "compressor"
      "distortion"
      "echo"
      "filter"
      "flanger"
      "glitch"
      "graphiceq"
      "linkwitzrileyeq"
      "loudnesscontour"
      "metronome"
      "moogladder4filter"
      "parametriceq"
      "phaser"
      "pitchshift"
      "reverb"
      "threebandbiquadeq"
      "tremolo"
      "whitenoise"
    ];

    # PipeWire's JACK, main out on the DDJ's channels 1-2 and headphones on
    # 3-4 (channel numbers count from 0). The device name is PipeWire's for
    # the DDJ-400's default "Analog Surround 4.0" profile.
    sound = {
      api = "JACK Audio Connection Kit";
      device = "DDJ-400 Analog Surround 4.0";
      samplerate = 48000;
      latency = 5;
      outputs = [
        {
          type = "Master";
          channel = 0;
        }
        {
          type = "Headphones";
          channel = 2;
        }
      ];
    };
  };
in
lib.mkIf (config.custom.hm.compositor != "none") {
  home.file.".mixxx/controllers" = {
    source = mapping;
    recursive = true;
  };

  home.activation.mixxxSettings = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    if [ -z "''${DRY_RUN:-}" ]; then
      ${pkgs.python3.interpreter} ${../../config/mixxx/apply-settings.py} \
        ${pkgs.writeText "mixxx-settings.json" (builtins.toJSON settings)}
    fi
  '';
}
