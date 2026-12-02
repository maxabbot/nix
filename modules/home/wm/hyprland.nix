# modules/home/wm/hyprland.nix — Hyprland window manager configuration.
{
  lib,
  config,
  osConfig,
  pkgs,
  machineType,
  ...
}:
let
  cfg = config.custom.hm;
  # $TERMINAL / $BROWSER for both shells and systemd user units (see config).
  sessionTools = {
    TERMINAL = cfg.terminal;
    BROWSER = cfg.browser;
  };
  renderTheme = import ../../../config/stylix/palette-subst.nix { inherit lib; };

  # The laptop's Intel iGPU gets the hardware cursor plane: a software cursor
  # recomposites the output on every pointer move, which costs battery.
  # NVIDIA (home-desktop) keeps the software cursor it has always run with.
  softwareCursor = machineType != "laptop";

  # Every wallpaper in the repo, by the name it gets in ~/Pictures/Wallpapers
  # (see wallpaperDir). The host's own picks are folded in by name, so one
  # that is already listed isn't copied twice.
  wallpaperSeeds = lib.listToAttrs (
    map (src: lib.nameValuePair (builtins.unsafeDiscardStringContext (baseNameOf src)) src) (
      map (name: ../../../config/wallpapers + "/${name}") (
        builtins.attrNames (builtins.readDir ../../../config/wallpapers)
      )
      ++ [
        "${pkgs.gruvbox-wallpapers}/rainbow-nix.png"
        "${pkgs.gruvbox-wallpapers}/rainbow-framework.png"
        cfg.wallpaper
      ]
      ++ lib.optional (cfg.wallpaperPortrait != null) cfg.wallpaperPortrait
      ++ lib.optional (cfg.wallpaperNight != null) cfg.wallpaperNight
    )
  );

  outputs = import ./outputs.nix { inherit lib; } cfg;

  # A rotated secondary carries its own portrait image or the cheat-sheet.
  secRotated = cfg.monitors.secondary != null && outputs.isPortrait cfg.monitors.secondary;

  # Every `awww img`: fill the output, wipe in. The hypr scripts share the same
  # flags (AWWW_FX in config/hypr-scripts/lib.sh).
  awwwFx = "--resize crop --transition-type wipe --transition-fps 60";

  # Sets the desktop wallpaper (day or night) on every output but a rotated
  # secondary. With wallpaperNight set, night is sunset to sunrise as DMS's
  # Night Mode schedule has them (`dms ipc call night getSchedule`, location
  # based), falling back to 20:30-06:30 while DMS isn't up. Without --force it
  # only acts when the phase changed since its last run, so the timer below
  # leaves a pick from DMS's wallpaper picker alone until the next sunset or
  # sunrise. Called by wallpaper.lua at login and by the nixup activation.
  hyprWallpaper = pkgs.writeShellApplication {
    name = "hypr-wallpaper";
    runtimeInputs = [
      pkgs.awww
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.gnused
    ];
    text = ''
      force=0
      [[ "''${1:-}" == --force ]] && force=1
      # dms lives in the per-user profile, which the activation's PATH lacks.
      PATH="$PATH:/etc/profiles/per-user/$(id -un)/bin"

      day=${lib.escapeShellArg "${config.xdg.configHome}/hypr/wallpaper.png"}
      night=${
        lib.escapeShellArg (
          lib.optionalString (cfg.wallpaperNight != null) "${config.xdg.configHome}/hypr/wallpaper-night.png"
        )
      }
      state="''${XDG_STATE_HOME:-$HOME/.local/state}/hypr-wallpaper-phase"

      awww query >/dev/null 2>&1 || exit 0

      # Seconds since local midnight for a time `date -d` understands.
      tod() { date -d "$1" '+%-H %-M' | { read -r h m; echo $((h * 3600 + m * 60)); }; }

      phase=day
      if [[ -n "$night" ]]; then
        sched=$(timeout 5 dms ipc call night getSchedule 2>/dev/null || true)
        sunrise=$(sed -n 's/^Sunrise: //p' <<<"$sched")
        sunset=$(sed -n 's/^Sunset: //p' <<<"$sched")
        [[ -n "$sunrise" ]] || sunrise=06:30
        [[ -n "$sunset" ]] || sunset=20:30
        now=$(tod now)
        if ((now < $(tod "$sunrise") || now >= $(tod "$sunset"))); then
          phase=night
        fi
      fi

      if ((!force)) && [[ "$(cat "$state" 2>/dev/null || true)" == "$phase" ]]; then
        exit 0
      fi

      img=$day
      [[ "$phase" == night ]] && img=$night

      args=()
      ${lib.optionalString secRotated ''
        mapfile -t outs < <(awww query | sed -n 's/^: \([^:]*\):.*/\1/p' | grep -vxF ${lib.escapeShellArg secName} || true)
        ((''${#outs[@]})) || exit 0
        args=(--outputs "$(IFS=,; echo "''${outs[*]}")")
      ''}
      awww img "$img" "''${args[@]}" ${awwwFx}

      mkdir -p "$(dirname "$state")"
      printf '%s' "$phase" > "$state"
    '';
  };

  # Hold the resume path until the GPU is back, then wake the outputs.
  #
  # logind emits PrepareForSleep(false) as soon as systemd-suspend.service
  # finishes, and nvidia-resume.service — which restores the preserved VRAM
  # allocations — is only ordered After= that same unit, so it has not even
  # started when hypridle acts on the signal. Waking and re-rendering inside
  # that window can wedge a lock screen that survived the suspend (it was
  # hyprlock then): it stops committing frames, and ext-session-lock then
  # obliges the compositor to paint black — screens lit, nothing on them, no
  # crash to show for it (seen 2026-09-03 16:25; the identical resume 70
  # minutes earlier was fine, hence a race).
  #
  # Two phases, because the job is still queued when the signal lands: up to 1 s
  # for it to reach "activating", then up to 10 s for it to leave. Both are
  # capped so a stuck unit can never strand the session on a black screen.
  #
  # `systemctl is-active` cannot express this — a Type=oneshot unit stays
  # "activating" for the whole of its ExecStart and never becomes "active", so
  # is-active returns non-zero throughout and the wait would be a no-op.
  # LoadState gates the whole thing at runtime instead of in Nix, so the
  # non-NVIDIA hosts skip it in one systemctl call and nothing here has to
  # duplicate the conditions under which NixOS emits the unit.
  waitForNvidiaResume =
    let
      state = "\"$(systemctl show -p ActiveState --value nvidia-resume.service)\"";
    in
    "if [ \"$(systemctl show -p LoadState --value nvidia-resume.service)\" = loaded ]; then "
    + "i=0; while [ $i -lt 10 ] && [ ${state} != activating ]; do i=$((i+1)); sleep 0.1; done; "
    + "i=0; while [ $i -lt 100 ] && [ ${state} = activating ]; do i=$((i+1)); sleep 0.1; done; "
    + "fi; ";

  # Snapshot the session across a resume into a file that survives the reboot.
  # setsid + backgrounded: it samples for 30s, and the wake must not wait on it.
  # stderr is left attached so hypridle journals it if the probe itself breaks.
  resumeProbe = "setsid bash ~/.config/hypr/scripts/resume-probe.sh </dev/null >/dev/null & ";

  # Blank both outputs before the machine goes down — an experiment against the
  # lit-but-black resume (see the semsurf notes; instrumentation in
  # resume-probe.sh). Every probe-captured failure so far was a *manual* suspend
  # with the screens still lit, and the one clean resume was the 900s idle path,
  # where idle-off had already blanked them 30s earlier. The theory: a DPMS-off
  # output has its CRTC torn down, so nothing is scanning out and no explicit-sync
  # fence is mid-wait when the GPU sleeps — and the wake has to build a full
  # modeset from scratch rather than restore state that did not survive.
  #
  # hold-off, not off: it disarms misc.{mouse_move,key_press}_enables_dpms first,
  # so a stray input event in the second between blanking and suspend entry can't
  # light the screens back up and undo the whole point. dpms.sh on re-arms input
  # wake on the far side once nothing is left blanked.
  #
  # The sleep gives the lock screen time to come up first: it renders on frame callbacks,
  # which a blanked output stops delivering, and a half-initialised lock screen on
  # resume would be a worse bug than the one being chased. On the idle path this
  # is a no-op anyway — idle-off blanked them at 330s and every dpms.sh verb only
  # toggles what actually differs.
  #
  # On a manual suspend the blank never lands before suspend entry. hypridle's
  # sleep delay-lock is released the moment the session reports locked, so the
  # machine sleeps inside the `sleep 1`, and the hold-off runs on the far side
  # racing after_sleep_cmd's `dpms.sh on`. `on` sees two lit outputs and skips;
  # hold-off then blanks both with input wake disarmed. Black screens that no
  # key will wake (every manual resume 2026-10-25..27). So the whole sequence
  # holds sleepBlankLock, and the resume path takes that lock before it wakes:
  # whatever is still pending finishes first, then `on` undoes it.
  blankBeforeSleep =
    "${flock} ${sleepBlankLock} sh -c "
    + "'loginctl lock-session; sleep 1; bash ~/.config/hypr/scripts/dpms.sh hold-off'";
  sleepBlankLock = "\"$XDG_RUNTIME_DIR/hypr-sleep-blank.lock\"";
  # -w caps the wait: a wedged hold-off must not keep the screens dark.
  awaitBlankBeforeSleep = "${flock} -w 5 ${sleepBlankLock} true; ";
  flock = "${pkgs.util-linux}/bin/flock";

  # Skip an idle action while DMS's caffeine is on. DMS inhibits idle through a
  # Wayland idle-inhibitor on its bar, and that inhibitor goes missing after a
  # resume. DMS rebuilds its bar surfaces twice on wake, and hypridle locked 5
  # min after both resumes on 2026-09-28 with `dms ipc inhibit status` still
  # reporting enabled. Asking DMS directly doesn't depend on the compositor
  # seeing the inhibitor. `timeout` so a wedged IPC call can't hang hypridle's
  # action; with DMS down (gaming mode) the call fails and the action runs.
  unlessCaffeine =
    cmd: "timeout 2 dms ipc inhibit status 2>/dev/null | grep -q 'is enabled' || ${cmd}";

  # Where closing the lid suspends then hibernates (framework), so do 15 idle
  # minutes; everywhere else, plain suspend. Only that one lid value is
  # followed: ignore or lock would make no sense as a systemctl verb.
  #
  # On AC it's plain suspend, as the lid is (HandleLidSwitchExternalPower).
  # HibernateOnACPower = false doesn't hold suspend-then-hibernate down on its
  # own: systemd 260 re-suspends at the first timer wake on AC, but after the
  # second it returns to the session, lock screen lit (tested 2026-11-02).
  # "AC" is a Mains supply online, as systemd counts it; the USB-C ucsi
  # supplies are type USB and don't count.
  idleSleep =
    if
      osConfig.services.logind.settings.Login.HandleLidSwitch or "suspend" == "suspend-then-hibernate"
    then
      ''{ for s in /sys/class/power_supply/*; do [ "$(cat "$s/type")" = Mains ] && [ "$(cat "$s/online")" = 1 ] && { systemctl suspend; exit; }; done; systemctl suspend-then-hibernate; }''
    else
      "systemctl suspend";

  # Parse a hyprlang monitor string "NAME,WxH@Hz,XxY,SCALE[,transform,N]"
  # into a Lua hl.monitor({}) call.
  monitorToLua =
    s:
    let
      parts = builtins.map lib.strings.trim (lib.splitString "," s);
      output = builtins.elemAt parts 0;
      mode = builtins.elemAt parts 1;
      position = builtins.elemAt parts 2;
      scale = builtins.elemAt parts 3;
      hasTransform = builtins.length parts >= 6;
      transformVal = if hasTransform then builtins.elemAt parts 5 else "";
      # "auto" is a string to Lua; a numeric scale stays a number.
      scaleVal = if builtins.match "[0-9.]+" scale != null then scale else ''"${scale}"'';
    in
    ''hl.monitor({ output = "${output}", mode = "${mode}", position = "${position}", scale = ${scaleVal}${lib.optionalString hasTransform ", transform = ${transformVal}"} })'';

  # Workspaces are intentionally NOT pinned to monitors: with no
  # hl.workspace_rule() monitor binds, all 1–9 are a shared dynamic pool,
  # freely movable between monitors. The *initial* placement (ws1→primary,
  # ws2→secondary) is instead set once at startup in
  # config/hypr/hyprland.lua's autostart, using the connector names exported
  # by monitors.lua below.
  secName =
    if cfg.monitors.secondary != null then
      lib.head (lib.splitString "," cfg.monitors.secondary)
    else
      "";

  # Steam's desktop client is X11, and xwayland.force_zero_scaling hands it raw
  # pixels, so on a scaled output it renders at 1x and comes out tiny. Steam
  # takes one global factor at startup, and only from Xft.dpi — it ignores
  # STEAM_FORCE_DESKTOPUI_SCALING and -forcedesktopscaling. Match the secondary,
  # where its main window is pinned (hyprland.lua); laptops with no secondary
  # match the internal panel instead (so Steam comes out oversized on a docked
  # 1x external until it restarts). Applies to every XWayland app that reads
  # Xft.dpi.
  # A scale of "auto" can't be known here; guess 1x (Steam starts small).
  monitorScale = s: lib.defaultTo 1 (outputs.scaleOf s);
  xScale =
    if cfg.monitors.secondary != null then
      monitorScale cfg.monitors.secondary
    else if cfg.monitors.primary != null then
      monitorScale cfg.monitors.primary
    else
      1;
  xresources = pkgs.writeText "xresources" "Xft.dpi: ${
    toString (builtins.floor (96 * xScale + 0.5))
  }\n";

  # The generated monitors.lua content
  monitorsLua = ''
    -- Auto-generated by Nix from modules/home/wm/hyprland.nix
    -- Do not edit manually.

    ${lib.optionalString (cfg.monitors.secondary != null) (monitorToLua cfg.monitors.secondary)}
    ${lib.optionalString (cfg.monitors.primary != null) (monitorToLua cfg.monitors.primary)}
    ${
      if cfg.monitors.fallback != null then
        monitorToLua cfg.monitors.fallback
      else
        lib.optionalString (
          cfg.monitors.primary == null
        ) ''hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })''
    }

    -- Consumed by hyprland.lua: cursor.default_monitor (spawn cursor on
    -- primary) and the startup workspace placement (primary/secondary).
    -- Absent monitors export "" so callers can skip them.
    return {
      primary = "${cfg.monitors.primaryName}",
      secondary = "${secName}",
    }
  '';

  # The cheat sheet is one shared document; only the subtitle is per-host.
  shortcutsMd = builtins.replaceStrings [ "@host@" ] [ osConfig.networking.hostName ] (
    builtins.readFile ../../../docs/SHORTCUTS.md
  );

  # The generated env.lua content — per-host env vars plus app choices.
  # Returns a table that hyprland.lua's keybinds and cursor settings consume
  # via require("env").
  envLua = ''
    -- Auto-generated by Nix from modules/home/wm/hyprland.nix
    -- Do not edit manually.
    hl.env("TERMINAL", "${cfg.terminal}")
    hl.env("BROWSER",  "${cfg.browser}")
    ${lib.optionalString cfg.nvidia ''
      hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
      hl.env("LIBVA_DRIVER_NAME",         "nvidia")
      hl.env("__GL_GSYNC_ALLOWED",        "1")
      hl.env("__GL_VRR_ALLOWED",          "1")''}
    ${lib.optionalString (xScale != 1) ''
      -- XWayland comes up with Hyprland, so it's there by hyprland.start.
      hl.on("hyprland.start", function()
          hl.exec_cmd("${lib.getExe pkgs.xrdb} -merge ${xresources}")
      end)''}

    return {
      terminal = "${cfg.terminal}",
      browser  = "${cfg.browser}",
      softwareCursor = ${lib.boolToString softwareCursor},
    }
  '';

  # The generated wallpaper.lua content — per-output awww invocations.
  # hypr-wallpaper sets the host wallpaper on every output but a rotated
  # secondary, which gets its own: wallpaperPortrait, else a rendered
  # SHORTCUTS.md cheat-sheet (config/hypr-scripts/shortcuts-wallpaper.sh).
  wallpaperLua =
    let
      # awww-daemon is exec'd just before this file is required, and exec_cmd
      # doesn't wait for it: an `awww img` that lands before the daemon's socket
      # is up fails, and the daemon then restores its per-output cache instead.
      # That's invisible while the cache already holds the configured image, but
      # a changed wallpaper option never took — the old one kept coming back.
      # exec_cmd runs through `sh -c`, so the wait can be inline.
      waitDaemon = "until awww query >/dev/null 2>&1; do sleep 0.1; done; ";
    in
    ''
      -- Auto-generated by Nix from modules/home/wm/hyprland.nix
      -- Do not edit manually.
      hl.exec_cmd("${waitDaemon}${lib.getExe hyprWallpaper} --force")
    ''
    + lib.optionalString (secRotated && cfg.wallpaperPortrait == null) ''
      hl.exec_cmd("${waitDaemon}bash ~/.config/hypr/scripts/shortcuts-wallpaper.sh ${secName}")
    ''
    + lib.optionalString (secRotated && cfg.wallpaperPortrait != null) ''
      hl.exec_cmd("${waitDaemon}awww img ~/.config/hypr/wallpaper-portrait.png --outputs ${secName} ${awwwFx}")
    '';
in
{
  options.custom.hm = {
    compositor = lib.mkOption {
      type = lib.types.enum [
        "hyprland"
        "none"
      ];
      default = "none";
      description = "Which Wayland compositor to configure for this user.";
    };

    nvidia = lib.mkOption {
      type = lib.types.bool;
      # The host's driver choice (hosts/common/optional/nvidia.nix), so it
      # can't drift from the system config.
      default = lib.elem "nvidia" (osConfig.services.xserver.videoDrivers or [ ]);
      defaultText = lib.literalExpression ''lib.elem "nvidia" osConfig.services.xserver.videoDrivers'';
      description = "Whether to set NVIDIA-specific Hyprland environment variables.";
    };

    terminal = lib.mkOption {
      type = lib.types.str;
      default = "kitty";
      description = "Terminal command — used by the Super+Return bind and exported as $TERMINAL.";
    };

    browser = lib.mkOption {
      type = lib.types.str;
      default = "firefox";
      description = "Browser command — used by the Super+B bind and exported as $BROWSER.";
    };

    wallpaper = lib.mkOption {
      type = lib.types.path;
      default = ../../../config/wallpapers/leaves-wall.png;
      description = "Desktop wallpaper image, deployed to ~/.config/hypr/wallpaper.png and set by awww.";
    };

    wallpaperNight = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "Night-time wallpaper (sunset to sunrise, per DMS's Night Mode schedule), deployed to ~/.config/hypr/wallpaper-night.png. null = no day/night switch.";
    };

    wallpaperEngine = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Install linux-wallpaperengine and the wallpaper-engine user service (modules/home/wm/wallpaper-engine.nix).";
    };

    wallpaperPortrait = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "Image for a rotated secondary monitor, deployed to ~/.config/hypr/wallpaper-portrait.png. When null the secondary shows the rendered SHORTCUTS.md cheat-sheet.";
    };

    monitors = {
      primary = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Primary monitor string, e.g. DP-3,2560x1440@165,2160x0,1";
      };
      primaryName = lib.mkOption {
        type = lib.types.str;
        default =
          if cfg.monitors.primary != null then lib.head (lib.splitString "," cfg.monitors.primary) else "";
        defaultText = lib.literalExpression ''"<connector of monitors.primary>"'';
        description = "Connector name of the primary (gaming) monitor, e.g. DP-3: games open there and it is the XWayland RANDR primary. \"\" = none.";
      };
      secondary = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Secondary monitor string, e.g. DP-2,3840x2160@60,0x0,1,transform,3";
      };
      fallback = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = ''
          Catch-all rule for outputs not named above, as a monitor string with an
          empty name, e.g. ",preferred,auto-center-up,auto". When null, only a
          host with no primary gets one (preferred, auto, 1); others leave
          unknown outputs to Hyprland's built-in default.
        '';
      };
    };
  };

  config = lib.mkIf (cfg.compositor == "hyprland") {

    # hl.env in env.lua only reaches Hyprland and what it spawns. Under UWSM
    # the systemd user units (shell-dms.service among them) take their
    # environment from environment.d, and without $TERMINAL DMS's launcher runs
    # Terminal=true entries (yazi, the terminal games) in xterm — not installed,
    # so they fail silently. home.sessionVariables alone isn't enough: it only
    # lands in hm-session-vars.sh, which zsh sources but the user manager never
    # sees, so the vars go to both (systemd.user.sessionVariables is set in the
    # systemd.user block below).
    home = {
      sessionVariables = sessionTools;
      # On PATH for the hypr scripts that put the host wallpaper back
      # (gaming-toggle.sh, wallpaper-fill.sh) — day or night, as at login.
      packages = [ hyprWallpaper ];
    };

    xdg.configFile = {
      # ── Store-symlinked scripts (gaming-toggle, dpms, wallpaper, …) ─────────
      "hypr/scripts".source = ../../../config/hypr-scripts;
      # ── Per-host monitor + workspace config (generated by Nix) ──────────────
      "hypr/monitors.lua".text = monitorsLua;
      # ── Per-host environment variables (generated by Nix) ────────────────────
      "hypr/env.lua".text = envLua;
      # ── Per-host wallpaper command(s) (generated by Nix) ─────────────────────
      "hypr/wallpaper.lua".text = wallpaperLua;
      # ── Wallpaper — deployed to ~/.config/hypr/wallpaper.png, set by awww ─────
      "hypr/wallpaper.png".source = cfg.wallpaper;
      "hypr/wallpaper-portrait.png" = lib.mkIf (cfg.wallpaperPortrait != null) {
        source = cfg.wallpaperPortrait;
      };
      "hypr/wallpaper-night.png" = lib.mkIf (cfg.wallpaperNight != null) {
        source = cfg.wallpaperNight;
      };
      # ── Shortcuts cheat-sheet source + style (rendered onto the 2nd monitor) ─
      # @host@ is substituted so the subtitle names the machine the sheet is
      # actually deployed on, rather than whichever host it was written for.
      "hypr/shortcuts.md".text = shortcutsMd;
      "hypr/shortcuts.css".text = renderTheme ../../../config/hypr/shortcuts.css;
    };

    home.activation = {
      # ── Wallpaper directory ──────────────────────────────────────────────────
      # DMS's wallpaper picker defaults here, and it didn't exist, so the picker
      # listed nothing. Seeded with real copies of every wallpaper in the repo
      # rather than HM symlinks, each once per machine: .seeded records what has
      # been offered, so an image deleted later isn't undone by the next nixup,
      # while one added to wallpaperSeeds still arrives.
      wallpaperDir = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        dir="${config.home.homeDirectory}/Pictures/Wallpapers"
        seeded="$dir/.seeded"
        run mkdir -p "$dir"
        ${lib.concatStrings (
          lib.mapAttrsToList (name: src: ''
            if ! grep -qxF ${lib.escapeShellArg name} "$seeded" 2>/dev/null; then
              [ -e "$dir/"${lib.escapeShellArg name} ] \
                || run install -m 0644 ${src} "$dir/"${lib.escapeShellArg name}
              [[ -v DRY_RUN ]] || printf '%s\n' ${lib.escapeShellArg name} >> "$seeded"
            fi
          '') wallpaperSeeds
        )}
      '';

      # ── Apply a changed wallpaper to the running session ─────────────────────
      # wallpaper.lua only runs at Hyprland start, so a new `wallpaper` used to
      # wait for the next login. When the configured images change, push them
      # to every running awww daemon (one socket per Wayland display). Keyed on
      # the image store paths, so a nixup that doesn't touch them leaves a pick
      # made in DMS's wallpaper picker alone. No session running: just record
      # the key — the next login applies it through wallpaper.lua anyway.
      wallpaperApply =
        let
          awww = lib.getExe' pkgs.awww "awww";
          # Store paths (interpolated), so editing an image in place counts.
          key = lib.concatMapStringsSep " " (x: lib.optionalString (x != null) "${x}") [
            cfg.wallpaper
            cfg.wallpaperPortrait
            cfg.wallpaperNight
          ];
        in
        lib.hm.dag.entryAfter [ "linkGeneration" ] ''
          state="${config.xdg.stateHome}/hypr-wallpaper-applied"
          key=${lib.escapeShellArg key}
          if [ "$(cat "$state" 2>/dev/null || true)" != "$key" ]; then
            rt="/run/user/$(id -u)"
            for sock in "$rt"/*-awww-daemon.sock; do
              [ -S "$sock" ] || continue
              wd=$(basename "$sock" -awww-daemon.sock)
              run env XDG_RUNTIME_DIR="$rt" WAYLAND_DISPLAY="$wd" \
                ${lib.getExe hyprWallpaper} --force || true
              ${lib.optionalString (cfg.wallpaperPortrait != null && secRotated) ''
                run env XDG_RUNTIME_DIR="$rt" WAYLAND_DISPLAY="$wd" ${awww} img \
                  "${config.xdg.configHome}/hypr/wallpaper-portrait.png" --outputs ${secName} \
                  ${awwwFx} || true
              ''}
            done
            run mkdir -p "$(dirname "$state")"
            [[ -v DRY_RUN ]] || printf '%s' "$key" > "$state"
          fi
        '';

      # ── Syncthing Tray connection ────────────────────────────────────────────
      # The tray rewrites syncthingtray.ini itself (window size, last tab), so
      # it can't be an HM symlink. Instead pin just the connection keys: the
      # local daemon's GUI address, auto-connect, and its API key — which the
      # daemon generates per machine, so it's read from config.xml here. On a
      # fresh install config.xml may not exist yet; the next nixup fills it in.
      # The running tray only reads the connection at startup, so restart it
      # when anything changed.
      syncthingtrayConnection = lib.mkIf osConfig.services.syncthing.enable (
        lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          ini="${config.xdg.configHome}/syncthingtray.ini"
          stConfig="${osConfig.services.syncthing.configDir}/config.xml"
          crudini="${pkgs.crudini}/bin/crudini --ini-options=nospace"
          if [ -r "$stConfig" ]; then
            apiKey=$(${pkgs.gnused}/bin/sed -n 's:.*<apikey>\(.*\)</apikey>.*:\1:p' "$stConfig")
            before=$(cat "$ini" 2>/dev/null || true)
            run $crudini --set "$ini" tray 'connections\size' 1
            run $crudini --set "$ini" tray 'connections\1\syncthingUrl' \
              'http://${osConfig.services.syncthing.guiAddress}'
            run $crudini --set "$ini" tray 'connections\1\apiKey' "@ByteArray($apiKey)"
            run $crudini --set "$ini" tray 'connections\1\autoConnect' true
            if [ "$before" != "$(cat "$ini" 2>/dev/null || true)" ]; then
              run ${pkgs.systemd}/bin/systemctl --user try-restart syncthingtray.service || true
            fi
          else
            echo "syncthingtray: $stConfig not readable yet; connection set on next activation"
          fi
        ''
      );
    };

    # ── Tray applets — systemd user services instead of sleep-raced exec-once ─
    # Both HM services bind to tray.target (declared by HM's wayland module).
    # nm-applet (SNI mode) re-registers once the DMS tray appears;
    # syncthingtray's default command already passes --wait.
    xsession.preferStatusNotifierItems = true; # nm-applet --indicator (SNI)

    systemd.user = {
      sessionVariables = sessionTools;

      # Day/night wallpaper switch (hyprWallpaper above). A realtime timer
      # also fires on resume when a slot passed during suspend, so waking
      # after sunset switches within seconds.
      timers.hypr-wallpaper = lib.mkIf (cfg.wallpaperNight != null) {
        Unit.Description = "Check the day/night wallpaper every 5 minutes";
        Timer = {
          OnCalendar = "*:0/5";
          AccuracySec = "30s";
        };
        Install.WantedBy = [ "timers.target" ];
      };

      services = {
        hypr-wallpaper = lib.mkIf (cfg.wallpaperNight != null) {
          Unit = {
            Description = "Switch the desktop wallpaper at sunset/sunrise";
            After = [ "graphical-session.target" ];
          };
          Service = {
            Type = "oneshot";
            ExecStart = lib.getExe hyprWallpaper;
          };
        };

        # Polkit authentication agent — GUI privilege prompts (gparted, virt-manager,
        # flatpak system installs). polkit_gnome's binary lives in libexec (never on
        # PATH), so it must be referenced by store path. DMS's built-in agent is
        # switched off (DMS_DISABLE_POLKIT in dms.nix) so this one is the only
        # agent, and it outlives a DMS stopped for gaming mode. Without an agent,
        # auth prompts silently never appear.
        polkit-gnome-agent = {
          Unit = {
            Description = "polkit-gnome authentication agent";
            After = [ "graphical-session.target" ];
            PartOf = [ "graphical-session.target" ];
          };
          Service = {
            ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
            Restart = "on-failure";
            RestartSec = 2;
          };
          Install.WantedBy = [ "graphical-session.target" ];
        };

        # Solaar tray — Logitech Unifying/Bolt device manager (MX Ergo S). Only on
        # hosts importing hosts/common/optional/logitech.nix; elsewhere the mkIf
        # discards the definition unevaluated, so solaar stays out of their closure.
        #
        # It has to be resident, not launched on demand: Solaar re-applies its stored
        # per-device settings (button remaps, pointer speed, rules) each time a device
        # wakes or re-pairs, and does nothing at all while it isn't running. `-w hide`
        # starts it into the tray rather than popping the window open at every login,
        # so it needs tray.target the same way the applets below do.
        #
        # --restart-on-wake-up: this box suspends on the 900s hypridle timer, and
        # Solaar routinely loses the receiver across a resume — after which it stops
        # re-applying anything, silently. Upstream still labels the flag experimental;
        # if it turns out to restart in a loop, this is the first thing to drop.
        solaar = lib.mkIf osConfig.hardware.logitech.wireless.enableGraphical {
          Unit = {
            Description = "Solaar Logitech device manager (tray)";
            Requires = [ "tray.target" ];
            After = [
              "graphical-session.target"
              "tray.target"
            ];
            PartOf = [ "graphical-session.target" ];
          };
          Service = {
            ExecStart = "${pkgs.solaar}/bin/solaar --window=hide --restart-on-wake-up";
            Restart = "on-failure";
            RestartSec = 2;
          };
          Install.WantedBy = [ "graphical-session.target" ];
        };
      };
    };

    # Solaar rule engine — see the file header for the diversion step each rule
    # needs and for what Wayland rules out. Only rules.yaml is declared: the
    # sibling config.yaml holds per-device state Solaar rewrites itself (DPI,
    # battery, which keys are diverted), so a read-only symlink there would just
    # fight the daemon. Declaring this file does mean Solaar's GUI rule editor
    # can't save over it — edit it here and rebuild instead.
    xdg.configFile."solaar/rules.yaml" = lib.mkIf osConfig.hardware.logitech.wireless.enableGraphical {
      source = ../../../config/solaar/rules.yaml;
    };

    services = {
      network-manager-applet.enable = true;
      syncthing.tray.enable = true;

      # ── Hypridle ────────────────────────────────────────────────────────────
      hypridle = {
        enable = true;
        settings = {
          general = {
            # No lock_cmd: the DMS lock answers logind's Lock signal itself
            # (loginctlLockIntegration, modules/home/wm/dms.nix), so the
            # `loginctl lock-session` calls here are what lock. A lock_cmd too
            # would race it for the session lock.
            before_sleep_cmd = blankBeforeSleep;
            # The lock taken before sleep is still up on resume; nothing to
            # relaunch. dpms.sh, not `hyprctl dispatch dpms on` — dispatch args are Lua, so
            # the bare `on` is a parse error and the screens stay black.
            #
            # waitForNvidiaResume is the ordering fix — see the comment on it.
            #
            # resumeProbe runs first and detached, so it brackets the whole
            # window (the nvidia wait included) without delaying the wake by the
            # 30s it spends sampling. See the script header for why a resume
            # that comes back lit-but-blank currently leaves no evidence behind.
            after_sleep_cmd =
              resumeProbe
              + waitForNvidiaResume
              + awaitBlankBeforeSleep
              + "bash ~/.config/hypr/scripts/dpms.sh on";
          };
          listener = [
            {
              timeout = 300;
              on-timeout = unlessCaffeine "loginctl lock-session";
            }
            # Blank the screens shortly after the lock rather than leaving them
            # lit until the 15-minute suspend. 30s of grace after the lock
            # appears, so the screen doesn't die out from under you mid-password.
            #
            # `idle-off`, not `off`: it no-ops while gaming mode owns the DPMS
            # state, and it leaves wake-on-input armed so a keypress lights them
            # back up. on-resume is the belt-and-braces path for the case where
            # something (a manual blank, gaming mode's exit) left that disarmed.
            {
              timeout = 330;
              on-timeout = unlessCaffeine "bash ~/.config/hypr/scripts/dpms.sh idle-off";
              on-resume = "bash ~/.config/hypr/scripts/dpms.sh idle-on";
            }
            {
              timeout = 900;
              on-timeout = unlessCaffeine idleSleep;
            }
          ];
        };
      };
    };

    # ── Hyprland WM — configType "lua" makes HM write hyprland.lua; extraConfig
    # is appended to it. nixpkgs' hyprland is used (the default), which avoids
    # the flake source-tarball evaluation-time fetch issue.
    wayland.windowManager.hyprland = {
      enable = true;
      xwayland.enable = true;
      configType = "lua";
      extraConfig = renderTheme ../../../config/hypr/hyprland.lua;
      systemd.enable = false; # UWSM handles session/systemd integration
    };
  };
}
