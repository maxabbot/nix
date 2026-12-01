# modules/home/wm/dms.nix — the desktop shell: DMS (DankMaterialShell).
#
# Installs DMS, patches the places where it doesn't fit this config (Lua
# dispatch, the read-only hyprland.lua, a few bar widgets) and runs it as
# shell-dms.service, started with the graphical session.
#
# DMS is themed from config/stylix/palette.nix like every other app here, via
# its own custom-scheme mechanism (see "Theming" below), and hands its
# wallpaper picks to awww so that stays the single wallpaper owner.
{
  lib,
  config,
  pkgs,
  machineType,
  osConfig,
  inputs,
  lanMouse,
  ...
}:
let
  cfg = config.custom.hm;

  renderTheme = import ../../../config/stylix/palette-subst.nix { inherit lib; };
  palette = import ../../../config/stylix/palette.nix;
  outputs = import ./outputs.nix { inherit lib; } cfg;
  isLaptop = machineType == "laptop";

  dmsPlugins = import ./dms-plugins.nix {
    inherit
      lib
      pkgs
      inputs
      osConfig
      isLaptop
      lanMouse
      ;
  };

  # Scripts here are deployed 0444 (see hyprland.nix), so invoke them through
  # bash rather than exec'ing directly — a direct exec dies with 126.
  scriptsDir = "${config.home.homeDirectory}/.config/hypr/scripts";

  dms-shell = import ./dms-package.nix { inherit lib pkgs; };

  # ── Bar layouts ─────────────────────────────────────────────────────────────
  # The main bar, and a trimmed one for portrait outputs. Declaring these means
  # widgets added, removed or reordered in DMS's own GUI revert on the next
  # nixup; per-widget options set there survive (keep() in the activation
  # script below). DMS has no volume/network/bluetooth
  # bar widgets (they live behind its control centre button), and camera + mic
  # fold into one privacyIndicator.
  #
  # DMS's own default barConfigs[0], copied verbatim from dux-shell 2.1.2's
  # Common/settings/SettingsSpec.js. Only used to seed a settings.json that has
  # no barConfigs yet — see the activation script below.
  #
  # It has to be the *complete* object, not just the keys we override:
  # SettingsStore.js `parse` assigns `root[k] = raw` wholesale and barConfigs has
  # no coerce, so any key missing from the seed stays undefined rather than
  # falling back to the spec default. An undefined `enabled` in particular means
  # SettingsData's `barConfigs.filter(cfg => cfg.enabled)` drops the bar and
  # nothing renders at all.
  #
  # Re-check this against SettingsSpec.js when bumping dms-shell: keys added
  # upstream after 2.1.2 would land undefined on a first-run seed.
  dmsDefaultBar = {
    id = "default";
    name = "Main Bar";
    enabled = true;
    position = 0;
    screenPreferences = [ "all" ];
    showOnLastDisplay = true;
    leftWidgets = [
      "launcherButton"
      "workspaceSwitcher"
      "focusedWindow"
    ];
    centerWidgets = [
      "music"
      "clock"
      "weather"
    ];
    rightWidgets = [
      "systemTray"
      "clipboard"
      "cpuUsage"
      "memUsage"
      "notificationButton"
      "battery"
      "controlCenterButton"
    ];
    spacing = 4;
    innerPadding = 2;
    barInsetPadding = -1;
    barLengthPadding = 0;
    barLengthMode = "full";
    barLengthPercent = 80;
    bottomGap = 0;
    attachToScreenEdge = false;
    followInterfaceStyle = true;
    transparency = 1.0;
    surfaceColor = "default";
    surfaceCustomColor = "#6750A4";
    widgetFollowInterfaceStyle = true;
    widgetTransparency = 1.0;
    squareCorners = false;
    noBackground = false;
    widgetStyle = "pills";
    maximizeWidgetIcons = false;
    maximizeWidgetText = false;
    widgetPadding = 8;
    batteryColorMode = "theme";
    gothCornersEnabled = false;
    gothCornerRadiusOverride = false;
    gothCornerRadiusValue = 12;
    borderEnabled = false;
    borderColor = "surfaceText";
    borderOpacity = 1.0;
    borderThickness = 1;
    widgetOutlineEnabled = false;
    widgetOutlineColor = "primary";
    widgetOutlineOpacity = 1.0;
    widgetOutlineThickness = 1;
    fontScale = 1.0;
    iconScale = 1.0;
    autoHide = false;
    autoHideStrict = false;
    autoHideDelay = 250;
    showOnWindowsOpen = false;
    openOnOverview = false;
    visible = true;
    popupGapsAuto = true;
    popupGapsManual = 4;
    maximizeDetection = true;
    useOverlayLayer = false;
    scrollEnabled = true;
    scrollXBehavior = "focusWindow";
    scrollYBehavior = "workspace";
    middleClickAction = "none";
    rightClickAction = "none";
    clickActionFollowMouse = false;
    shadowIntensity = 0;
    shadowOpacity = 60;
    shadowColorMode = "default";
    shadowCustomColor = "#000000";
    shadowDirectionMode = "inherit";
    shadowDirection = "top";
    clickThrough = false;
    hideOnFullscreen = false;
    hoverPopouts = false;
    hoverPopoutDelay = 150;
  };

  # DMS ships unlabelled dots; number the workspaces instead. A per-widget
  # option since 2.0 (the global showWorkspaceIndex is gone).
  workspaceSwitcher = {
    id = "workspaceSwitcher";
    enabled = true;
    showWorkspaceIndex = true;
  };

  # 2.0's Dynamic Island, the centre of both bars. Hosted in a normal bar it
  # leaves notification popups and OSDs to the bar by default; these hand
  # both to the island instead (IslandBarHost.qml). islandNotificationPopups
  # reads backwards: true keeps DMS's standalone popups, false routes them
  # through the island (SettingsData.dankIslandHandlesNotifications).
  island = {
    id = "island";
    enabled = true;
    islandNotificationPopups = false;
    islandSystemOsd = true;
    # A new notification bubbles out into the full card (title, body,
    # actions) instead of only swapping the pill to "app · summary".
    islandNotificationExpand = true;
    # The closed island turns to the playing track when playback starts
    # (not for music already playing), and back once it stops.
    islandMediaAutoSwitch = true;
    # "Size: Compact": less padding between the closed island's groups.
    islandHomeCompactTight = true;
    # With its own chrome (the DBarBody.qml patch) the island is placed by
    # its own edge gap, not the bar's spacing; DMS's 4 sat it 4px above the
    # other pills. 8 lines its top and bottom up with theirs (measured).
    islandOuterGap = 8;
    # Critically damped (2·√(stiffness·mass) ≈ 47.3 at DMS's default 560):
    # the stock 37 overshoots and wobbles as it settles. No overshoot, like
    # the Hyprland animations (hyprland.lua).
    islandSpringDamping = 48;
    # The compact face's groups, in order: those before the clock sit left of
    # it, the rest right. DMS's default (SettingsData._islandHomeLayoutDefault)
    # with weather switched on, right of the clock where the weather pill was.
    islandHomeLayout =
      map
        (id: {
          inherit id;
          enabled = true;
        })
        [
          "media"
          "clock"
          "weather"
          "notifications"
          "privacy"
        ]
      ++
        map
          (id: {
            inherit id;
            enabled = false;
          })
          [
            "workspaces"
            "status"
            "volume"
            "brightness"
            "tray"
          ];
  };

  # Control Center tile order, re-applied on every nixup: a drag in DMS's edit
  # mode lasts only until the next rebuild. The listed tiles are gathered into
  # one run, in this order, where the first of them sits; tiles before that
  # (the header row of user, settings, lock and power) stay put, and the rest
  # (tiles added in the GUI) follow the run in their own order. Listed ones a
  # host lacks are skipped. Its plugin_* tiles are also what controlCenterAdd
  # appends.
  controlCenterOrder = [
    "volumeSlider"
    "brightnessSlider"
    "wifi"
    "bluetooth"
    "audioOutput"
    "audioInput"
    "plugin_batteryPlus"
    "idleInhibitor"
    "nightMode"
    "plugin_dankscale"
    "plugin_nixMonitor"
    "plugin_quickCapture"
    "plugin_keybindsTile"
    "plugin_lanMouseTile"
    "plugin_dankClight"
  ];

  dmsDeclared = {
    barDefault = dmsDefaultBar;
    # Merged into session.json (DMS keeps Night Mode there, not in settings).
    # Night Mode is the night light (gammastep is gone): on, warming to 3500K
    # between sunset and sunrise at the system location (base.nix), 6500K by
    # day. Its Quick Settings tile is patched to override the schedule (the
    # NightModeService patch above); `dms ipc call night disable` is the
    # master off, until the next rebuild switches it back on.
    session = {
      nightModeEnabled = true;
      nightModeAutoEnabled = true;
      nightModeAutoMode = "location";
      nightModeUseIPLocation = false;
      inherit (osConfig.location) latitude longitude;
      nightModeTemperature = 3500;
      nightModeHighTemperature = 6500;
    };
    settings = {
      # Night Mode lifts for fullscreen windows (games, video) and for the
      # colour-critical apps (creative-apps.nix), matched by desktop id.
      nightModeExcludeFullscreen = true;
      nightModeExcludedApps = [
        "gimp"
        "org.kde.krita"
        "org.inkscape.Inkscape"
      ];
      currentThemeName = "custom";
      currentThemeCategory = "custom";
      # As above: DMS resolves and caches the coordinates into its own
      # SessionData once auto-location is on.
      useAutoLocation = true;
      weatherEnabled = true;
      # 2.0's Wellbeing (screen time) logs per-app usage; not wanted.
      wellbeingEnabled = false;
      # Notifications on the focused output's island only, not one copy per
      # output (every bar hosts an island). The OSDs follow the same setting
      # (IslandBarHost.qml patch above).
      notificationFocusedMonitor = true;
      # Events come from dcal (home/max/calendar.nix). "auto" would also probe
      # for khal, which isn't installed.
      calendarBackend = "dankcal";
      # Exactly what DMS's "Disable Built-in Wallpapers" toggle writes: no screen
      # renders its own wallpaper layer, so a pick can't stack over awww.
      # dms-wallpaper-bridge forwards picks to awww instead.
      screenPreferences.wallpaper = [ ];
      customThemeFile = "${config.xdg.configHome}/dms/gruvbox-material.json";

      # ── Match Hyprland's window styling (config/hypr/hyprland.lua) ──────────
      # Corners follow decoration.rounding (10). 2.0 sizes every radius from
      # one strength instead of a pixel value; 31 is what its own migration
      # makes of the old cornerRadius = 10, and gives 10px window corners.
      radiusStrength = 31;
      # Popouts, control center and the Settings window see-through like kitty.
      # DMS's own blur needs ext-background-effect-v1, which Hyprland 0.55
      # lacks (`dms blur check` → unsupported), so blurEnabled stays off and
      # Hyprland blurs instead: the dms:* layer rule for popouts, and window
      # blur for Settings, which is an ordinary toplevel.
      popupTransparency = 0.85;
      floatingWindowTransparency = 0.85;
      # Popout outline in the active-border yellow at its ee alpha. The blur*
      # names are legacy — DMS draws this border whether or not it blurs. It is
      # fixed at 1px (BlurService.borderWidth), against Hyprland's 2.
      blurBorderEnabled = true;
      blurBorderColor = "custom";
      blurBorderCustomColor = palette.yellow;
      blurBorderOpacity = 0.93;

      # ── Lock screen ─────────────────────────────────────────────────────────
      # DMS is the locker: it answers logind's Lock signal itself, so
      # `loginctl lock-session` (Super+L, hypridle, before sleep) is the one
      # way in. The wallpaper is lock-only; the desktop's stays awww's.
      loginctlLockIntegration = true;
      lockScreenWallpaperPath = cfg.lockWallpaper;
      # The greeter takes its background from this too (productivity.nix).
      lockScreenWallpaperFillMode = "Fill";
      # Finger and password side by side: DMS runs its own fprintd PAM stack
      # in parallel with the password one (/etc/pam.d/dankshell, which has
      # pam_fprintd turned off on fprintd hosts — hosts/framework/default.nix).
      enableFprint = osConfig.services.fprintd.enable;
    };
    # Control Center tiles to strip. Dark Mode would flip DMS off the fixed
    # Gruvbox Material Dark scheme. Filtered out of whatever list DMS has saved rather
    # than replacing it, so tiles added and per-tile tweaks made in its GUI
    # (the brightness slider's DDC device) survive.
    # Running apps goes too: the window list is the launcher's job. (The edit
    # pencil can't be dropped — DMS re-adds it — so it's hidden by a patch.)
    controlCenterDrop = [
      "darkMode"
      "runningApps"
    ];
    # DMS's own default list (dux-shell 2.1.2's SettingsSpec.js), the drops
    # above still in it. Only seeds a settings.json DMS hasn't saved one to:
    # until then it shows this list, and filtering needs something to filter.
    controlCenterDefault =
      let
        tile = id: w: {
          inherit id w;
          enabled = true;
          h = 1;
        };
        small = id: w: tile id w // { small = true; };
      in
      [
        (tile "user" 5)
        (small "settings" 1)
        (small "lock" 1)
        (small "power" 1)
        (small "brightnessSlider" 4)
        (small "volumeSlider" 4)
        (tile "wifi" 4)
        (tile "bluetooth" 4)
        (tile "audioOutput" 4)
        (tile "audioInput" 4)
        (tile "darkMode" 2)
        (tile "nightMode" 2)
        (tile "doNotDisturb" 2)
        (tile "idleInhibitor" 2)
        (tile "battery" 4)
        (tile "diskUsage" 4)
        (small "runningApps" 7)
        (small "edit" 1)
      ];
    # Output-picker entries to hide (custom.hm.dms.hiddenOutputs, below).
    inherit (cfg.dms) hiddenOutputs;
    # Tiles appended when missing: the plugin tiles in controlCenterOrder
    # (only on hosts with the plugin), plus the built-in idle inhibitor and
    # night mode, put back if they were removed in the GUI. Once there, their
    # size and other per-tile settings are DMS's to keep. Tiles sit on a grid
    # of cells: w = 4 is half the default 8 columns.
    controlCenterAdd =
      map
        (id: {
          inherit id;
          enabled = true;
          w = 4;
          h = 1;
        })
        (
          [
            "idleInhibitor"
            "nightMode"
          ]
          ++ map (id: "plugin_${id}") (
            lib.concatMap (
              id:
              lib.optionals (lib.hasPrefix "plugin_" id) (dmsPlugins.ifInstalled (lib.removePrefix "plugin_" id))
            ) controlCenterOrder
          )
        );
    inherit controlCenterOrder;
    bars = {
      # "all" when there is nothing to split, so single-output hosts still show a bar.
      mainScreens = if outputs.hasPortrait then outputs.landscapeOutputs else [ "all" ];
      portraitScreens = outputs.portraitOutputs;
      # Plugin pills (dms-plugins.nix) are each [ ] on a host without that
      # plugin. They fit on the right now that Claude is icon-sized;
      # at full size they ran the right section into the centre.
      left = [
        workspaceSwitcher
        "focusedWindow"
      ];
      # 2.0's Dynamic Island alone in the centre: its compact face is the
      # clock and switches to the playing track or a notification, and it
      # expands in place into the Dash (weather, media, …), so the music,
      # clock and weather pills it replaces would only duplicate it. Kept
      # the only entry so DMS's "index" centeringMode pins it to the exact
      # centre of the bar. It also takes notification popups and OSDs (see
      # `island` above).
      center = [ island ];
      # "cpuUsage" is config/dms/BarSystemMonitor.qml (installed over
      # CpuMonitor.qml above): CPU, memory and GPU in one pill, so cpuTemp,
      # memUsage and gpuTemp aren't listed.
      right = [
        "cpuUsage"
      ]
      ++ dmsPlugins.ifInstalled "dankKDEConnect"
      ++ dmsPlugins.ifInstalled "claudeUsage"
      # No privacyIndicator: the island's privacy group shows mic/camera/
      # screen-share use.
      ++ dmsPlugins.ifInstalled "deviceBatteries"
      ++ dmsPlugins.ifInstalled "batteryPlus"
      # No notificationButton: the island's notifications group shows the
      # unread count, and the notification center opens in the island.
      ++ [
        "systemTray"
        "controlCenterButton"
      ];
      # DBar/DBarWindow.qml reads barConfig.transparency straight into the
      # background alpha despite the name, so 0 is a fully transparent bar
      # strip. widgetTransparency is the pills' alpha (SurfaceWidgets/BarPill.qml), 0.85 to
      # match popupTransparency; the dms:* layer rule in hyprland.lua blurs
      # behind them (its ignore_alpha 0.5 keeps the empty strip unblurred).
      barAlpha = 0;
      widgetAlpha = 0.85;
      pLeft = [ workspaceSwitcher ];
      pCenter = [ island ];
      pRight = [ "controlCenterButton" ];
    };
  };

  dmsDecl = pkgs.writeText "dms-declared.json" (builtins.toJSON dmsDeclared);
  dmsPluginDecl = pkgs.writeText "dms-plugins-declared.json" (builtins.toJSON dmsPlugins.settings);

  shellUnit = {
    Unit = {
      Description = "Desktop shell: DankMaterialShell";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
      Wants = [
        # Watch for wallpaper picks, and apply any existing one once at start.
        "dms-wallpaper-bridge.path"
        "dms-wallpaper-bridge.service"
      ];
    };
    Service = {
      Type = "simple";
      # --session is upstream's own systemd invocation: stays in the
      # foreground and expects to be session-managed.
      ExecStart = "${dms-shell}/bin/dms run --session";
      # dms exits 143 on SIGTERM rather than dying by signal, so without this
      # every stop (gaming mode, a rebuild) leaves the unit in `failed` — which
      # then hides a genuine crash. Restart still covers the real thing.
      SuccessExitStatus = "143 SIGTERM";
      Restart = "on-failure";
      RestartSec = 2;
      Slice = "session.slice";
      # polkit-gnome is the session's agent (modules/home/wm/hyprland.nix):
      # it keeps prompting while gaming mode has DMS stopped. Without this,
      # DMS registers its own agent too, and whichever starts second fails.
      Environment = [ "DMS_DISABLE_POLKIT=1" ];
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
in
{
  options.custom.hm = {
    lockWallpaper = lib.mkOption {
      type = lib.types.path;
      description = "DMS lock-screen background. Set per host through the `lockWallpaper` hmArg (default in sharedHmArgs, flake.nix).";
    };

    dms.hiddenOutputs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Audio sink node names to hide from DMS's output picker, unioned into
        its session.json list so devices hidden in the GUI stay hidden. DMS
        lists every Audio/Sink node, so a WirePlumber smart filter's input
        shows up beside the card it feeds; picking it would move the volume
        keys off the card onto the filter. Set by the host that defines the
        filter, next to it.
      '';
    };
  };

  config = lib.mkIf (cfg.compositor == "hyprland") {
    home.packages = [
      dms-shell
      # DMS's CPU/memory/temperature/disk widgets and its process list all read
      # from dgop, which dms-shell doesn't depend on; without it they're blank.
      pkgs.dgop
      # The launcher's "paste" action types Ctrl+V into the focused window.
      pkgs.wtype
      # quickCapture (dms-plugins.nix): recording (gpu-screen-recorder comes
      # from streaming-tools.nix where a host has it; wf-recorder is the CPU
      # fallback), PDF export, OCR and QR scanning. Its ffmpeg and ImageMagick
      # are already in home/max/packages.nix.
      pkgs.wf-recorder
      pkgs.img2pdf
      pkgs.tesseract
      pkgs.zbar
      # The launcher's Files tab and `/` queries; DMS only probes for the binary
      # and pings the dsearch service below.
      pkgs.dsearch
    ]
    # batteryPlus (dms-plugins.nix, laptops) reads UPower's charge history with
    # `gdbus call`; without gdbus the call fails silently and the chart is empty.
    ++ lib.optional isLaptop pkgs.glib.bin;

    # ── Theming ───────────────────────────────────────────────────────────────
    # DMS reads a user-supplied scheme file that it never writes back to, so
    # unlike its settings.json this can be a plain store symlink rendered from
    # palette.nix.
    xdg.configFile = {
      "dms/gruvbox-material.json".text = renderTheme ../../../config/dms/gruvbox-material.json;
    }
    # DMS plugins: one store symlink per plugin directory — see dms-plugins.nix.
    // dmsPlugins.configFiles;

    # ── 2.0's directory rename ───────────────────────────────────────────────
    # DMS 2.0 moved its config/state/cache/data dirs from DankMaterialShell/
    # to dms/, migrating on its first start (rename, then a symlink at the old
    # path). That can't be left to it here: this activation writes into the
    # new dirs first (plugin links, gruvbox-material.json, the settings.json
    # merge below), and DMS's merge of two populated dirs leaves every
    # conflicting file behind in the old one — settings.json included.
    #
    # So move them here, before any link is checked or written, the way DMS
    # would. The moved tree's Home Manager links belong to the old generation
    # and are dropped (the new one relinks what's still declared). The old
    # path must not be a symlink while HM cleans the old generation: its
    # `rmdir -p` of emptied parents would hit it and fail the activation. So
    # the compat symlink DMS leaves for older plugins is only (re)made once
    # the new generation is linked. Drop all this once no machine has a
    # DankMaterialShell dir left.
    home.activation = {
      dmsLegacyDirsMove = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
        for base in "${config.xdg.configHome}" "${config.xdg.stateHome}" \
                    "${config.xdg.cacheHome}" "${config.xdg.dataHome}"; do
          old="$base/DankMaterialShell" new="$base/dms"
          if [[ -L "$old" ]]; then
            run rm "$old"
          elif [[ -d "$old" && ! -e "$new" ]]; then
            run mv "$old" "$new"
            run find "$new" -type l -lname '*-home-manager-files/*' -delete
          fi
        done
      '';
      dmsLegacyDirsLink = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        for base in "${config.xdg.configHome}" "${config.xdg.stateHome}" \
                    "${config.xdg.cacheHome}" "${config.xdg.dataHome}"; do
          if [[ -d "$base/dms" && ! -e "$base/DankMaterialShell" && ! -L "$base/DankMaterialShell" ]]; then
            run ln -s dms "$base/DankMaterialShell"
          fi
        done
      '';

      # Pointing DMS AT its scheme and layout has to be done differently:
      # settings.json is owned and rewritten by the shell itself, so it can't be a
      # store symlink (it would lose every setting it saves). Merge in only the
      # keys we declare and leave the rest alone.
      shellSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        apply() {
          local file="$1" decl="$2" prog="$3"
          # The merge ends in output redirects, which HM's `run` can't hold back
          # on a dry run, so a dry run only says what it would do.
          if [[ -v DRY_RUN ]]; then
            echo "would merge $decl into $file"
            return
          fi
          mkdir -p "$(dirname "$file")"
          # DMS loads JSON over its Store property defaults, so seeding an empty
          # object is enough when it has never run.
          [ -s "$file" ] || echo '{}' > "$file"
          ${pkgs.jq}/bin/jq --argjson d "$(cat "$decl")" "$prog" "$file" \
            > "$file.hm-tmp" && mv "$file.hm-tmp" "$file"
        }

        # Stale compiled QML: see `stamp` in dms-plugins.nix. Deleting the cache
        # under a running shell is safe; it recompiles on its next start.
        qmlStamp="${config.xdg.cacheHome}/quickshell/dms-plugins.stamp"
        if [ "$(cat "$qmlStamp" 2>/dev/null)" != "${dmsPlugins.stamp}" ]; then
          run rm -f "${config.xdg.cacheHome}"/quickshell/qmlcache/*.qmlc
          run mkdir -p "$(dirname "$qmlStamp")"
          [[ -v DRY_RUN ]] || echo ${dmsPlugins.stamp} > "$qmlStamp"
        fi

        # DMS plugin_settings.json: which plugins are on, plus a few settings.
        # Same plain merge — each plugin's other keys are whatever it saved.
        apply "${config.xdg.configHome}/dms/plugin_settings.json" \
          ${dmsPluginDecl} \
          '. * $d'

        # DMS session.json: the hidden output devices and Night Mode; the rest
        # is its state.
        apply "${config.xdg.stateHome}/dms/session.json" \
          ${dmsDecl} \
          '.hiddenOutputDeviceNames = ((.hiddenOutputDeviceNames // []) + $d.hiddenOutputs | unique)
           | . * $d.session'

        # DMS: the theme keys merge the same way, but its bars can't — a barConfig
        # carries styling (spacing, transparency, corners…) alongside its widget
        # arrays, and replacing the array wholesale would discard all of it. So
        # rewrite the widget lists in place, and clone bar 0 for the portrait
        # output rather than authoring a second bar from scratch.
        #
        # The widget lists are ours, but since 2.0 each entry can carry that
        # widget's options (clock format, tray layout, …, moved there from
        # global keys by DMS's own migration). keep() takes the declared list
        # and, for each widget already on the bar, its saved entry, with any
        # options declared here merged over it.
        #
        # The jq program is one single-quoted shell word: its # comments must
        # not contain an apostrophe.
        apply "${config.xdg.configHome}/dms/settings.json" \
          ${dmsDecl} \
          'def keep($old; $new):
             $new | map(. as $w
               | ($w | if type == "string" then {id: .} else . end) as $dw
               | ([($old // [])[] | select(type == "object" and .id == $dw.id)] | first) as $e
               | if $e == null then $w
                 elif ($w | type) == "string" then $e
                 else $e * $w end);
           ($d.settings) as $s
           | . * $s
           # Never run → DMS falls back to its stock list, which has the dropped
           # tiles in it, so seed that list before filtering.
           | .controlCenterWidgets = (
               (.controlCenterWidgets // $d.controlCenterDefault)
               | map(select(.id as $i | $d.controlCenterDrop | index($i) | not)))
           | reduce $d.controlCenterAdd[] as $w (.;
               if any(.controlCenterWidgets[]; .id == $w.id)
               then . else .controlCenterWidgets += [$w] end)
           | .controlCenterWidgets |= (. as $w
               | [ $d.controlCenterOrder[] as $id | $w[] | select(.id == $id) ] as $sorted
               | ([ range(0; $w | length)
                    | select($w[.].id as $i | $d.controlCenterOrder | index($i)) ] | first) as $p
               | if $p == null then $w
                 else $w[:$p] + $sorted
                   + [ $w[$p:][] | select(.id as $i | $d.controlCenterOrder | index($i) | not) ]
                 end)
           # barConfigs is written by DMS itself, not by the empty-object seed in
           # apply(), so on a machine where DMS has never run there was nothing
           # here to rewrite: the bar came up with stock widgets and the stock
           # transparency 1.0, i.e. opaque. Seed the default entry DMS would have
           # written so the overrides below always land on a complete barConfig.
           | if ((.barConfigs | type) == "array") and ((.barConfigs | length) > 0)
             then . else .barConfigs = [ $d.barDefault ] end
           | (.barConfigs[0] |= (
               # 2.0: without these off, the bar and its pills take the popup
               # and theme alphas instead of the two below.
                 .followInterfaceStyle       = false
               | .widgetFollowInterfaceStyle = false
               | .transparency       = $d.bars.barAlpha
               | .widgetTransparency = $d.bars.widgetAlpha
               | .screenPreferences = $d.bars.mainScreens
               | .leftWidgets       = keep(.leftWidgets; $d.bars.left)
               | .centerWidgets     = keep(.centerWidgets; $d.bars.center)
               | .rightWidgets      = keep(.rightWidgets; $d.bars.right)))
           | if ($d.bars.portraitScreens | length) > 0
             then
               (if any(.barConfigs[]; .id == "portrait")
                then . else .barConfigs += [.barConfigs[0] | .id = "portrait"] end)
               | .barConfigs |= map(
                   if .id == "portrait"
                   then ( .name             = "Portrait"
                        # Without this the portrait bar falls back onto the
                        # only remaining screen whenever the portrait output
                        # is unplugged, stacking two bars on one screen. The
                        # fallback is right for the main bar, not a second one.
                        | .showOnLastDisplay = false
                        | .screenPreferences = $d.bars.portraitScreens
                        | .leftWidgets       = keep(.leftWidgets; $d.bars.pLeft)
                        | .centerWidgets     = keep(.centerWidgets; $d.bars.pCenter)
                        | .rightWidgets      = keep(.rightWidgets; $d.bars.pRight) )
                   else . end)
             else . end'
      '';
    };

    systemd.user.paths.dms-wallpaper-bridge = {
      Unit = {
        Description = "Watch DMS session state for wallpaper picks";
        PartOf = [ "shell-dms.service" ];
      };
      Path = {
        PathChanged = "${config.xdg.stateHome}/dms/session.json";
        Unit = "dms-wallpaper-bridge.service";
      };
    };

    systemd.user.services = {
      shell-dms = shellUnit;

      # Applies wallpapers picked in DMS through awww; see the script header.
      dms-wallpaper-bridge = {
        Unit.Description = "Apply DMS wallpaper picks through awww";
        Service = {
          Type = "oneshot";
          Environment = [
            "PORTRAIT_OUTPUTS=${lib.concatStringsSep "," outputs.portraitOutputs}"
            # A user unit doesn't inherit the login shell's PATH.
            "PATH=${
              lib.makeBinPath [
                pkgs.jq
                pkgs.coreutils
                pkgs.gnugrep
              ]
            }:/run/current-system/sw/bin:${config.home.profileDirectory}/bin"
          ];
          ExecStart = "${pkgs.bash}/bin/bash ${scriptsDir}/dms-wallpaper-bridge.sh";
        };
      };

      # File index behind the DMS launcher's file search. Same unit dsearch
      # ships in lib/systemd/user (HM doesn't pick those up). It's idle
      # apart from inotify once the index is built.
      # Listens on a unix socket plus 127.0.0.1:43654.
      dsearch = {
        Unit = {
          Description = "dsearch filesystem search service";
          Documentation = "https://github.com/AvengeMedia/dsearch";
        };
        Service = {
          ExecStart = "${lib.getExe pkgs.dsearch} serve";
          Restart = "on-failure";
          RestartSec = 5;
        };
        Install.WantedBy = [ "default.target" ];
      };
    };
  };
}
