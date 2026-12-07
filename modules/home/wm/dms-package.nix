# modules/home/wm/dms-package.nix — DMS (dux-shell) with this config's patches.
#
# A plain function, not a module: dms.nix calls it and installs the result.
# Every patch is a --replace-fail substitution on the installed QML (see
# patchQml), so a DMS bump that reworded a patched line fails the build
# instead of silently dropping the fix. CI builds this package whenever a
# file it's built from changes (flake checks).
{ lib, pkgs }:
let
  # substituteInPlace on the installed QML rather than a .patch file: it is
  # plain text at a stable path, and --replace-fail turns a version bump that
  # reworded a patched line into a BUILD failure rather than a silent loss of
  # the fix. `file` is relative to the package's share/quickshell/dms/.
  # Long replacement bodies live in config/dms/patches/ (the whole `to` text,
  # the matched line included), read with builtins.readFile.
  patchQml =
    pkg: subs:
    pkg.overrideAttrs (old: {
      postInstall =
        (old.postInstall or "")
        + lib.concatMapStrings (s: ''
          substituteInPlace "$out/share/quickshell/dms/${s.file}" \
            --replace-fail ${lib.escapeShellArg s.from} ${lib.escapeShellArg s.to}
        '') subs;
    });

  dms-shell =
    (patchQml pkgs.dms-shell (
      let
        hs = "Services/HyprlandService.qml";
      in
      # ── Lua dispatch: window targets ──────────────────────────────────────
      # DMS routes every Hyprland dispatch through HyprlandService.qml and
      # speaks Lua when the compositor is on it (luaConfigActive). One gap:
      # window targets. It passes `window = "address:0x…"` as a bare string,
      # which Hyprland accepts and ignores; they have to go through
      # hl.get_window() (see the hyprland-lua-dispatch notes). Overview clicks,
      # drags and closes, and the window switcher's focus, all go through
      # these three functions. Every group after this one is a behaviour or
      # look change, not a dispatch fix.
      [
        {
          file = hs;
          from = "Hyprland.dispatch(`hl.dsp.focus({ window = \${luaString(selector)} })`);";
          to = "Hyprland.dispatch(`hl.dsp.focus({ window = hl.get_window(\${luaString(selector)}) })`);";
        }
        {
          file = hs;
          from = "Hyprland.dispatch(`hl.dsp.window.close({ window = \${luaString(selector)} })`);";
          to = "Hyprland.dispatch(`hl.dsp.window.close({ window = hl.get_window(\${luaString(selector)}) })`);";
        }
        {
          file = hs;
          from = "window = \${luaString(selector)}, follow = ";
          to = "window = hl.get_window(\${luaString(selector)}), follow = ";
        }
        # Left as upstream: dpmsOff/dpmsOn send hl.dsp.dpms({ action = … }), but
        # hl.dsp.dpms has been seen to ignore its argument and toggle. Only
        # DMS's own monitor-off timeouts call them, and those are 0 (off) —
        # hypridle owns screen blanking here.
      ]
      # The keybinds viewer (Super+/, the Control Center tile) draws modifiers
      # and a few keys as Mac glyphs (⌘ ⇧ ⌃ ⌥ ⏎ ⇥ ⌫ ␣ ⇞ ⇟); spell them out to
      # match SHORTCUTS.md. Arrows, Esc and the media icons stay as they are.
      ++
        lib.mapAttrsToList
          (key: v: {
            file = "Common/KeyUtils.js";
            from = ''"${key}": "${v.from}",'';
            to = ''"${key}": "${v.to}",'';
          })
          (
            let
              m = from: to: { inherit from to; };
            in
            {
              shift = m "⇧" "Shift";
              ctrl = m "⌃" "Ctrl";
              control = m "⌃" "Ctrl";
              alt = m "⌥" "Alt";
              super = m "⌘" "Super";
              meta = m "⌘" "Super";
              win = m "⌘" "Super";
              shift_l = m "⇧ L" "Left Shift";
              shift_r = m "⇧ R" "Right Shift";
              control_l = m "⌃ L" "Left Ctrl";
              control_r = m "⌃ R" "Right Ctrl";
              alt_l = m "⌥ L" "Left Alt";
              alt_r = m "⌥ R" "Right Alt";
              super_l = m "⌘ L" "Left Super";
              super_r = m "⌘ R" "Right Super";
              return = m "⏎" "Enter";
              enter = m "⏎" "Enter";
              tab = m "⇥" "Tab";
              backspace = m "⌫" "Backspace";
              space = m "␣" "Space";
              page_up = m "⇞" "PgUp";
              pageup = m "⇞" "PgUp";
              page_down = m "⇟" "PgDn";
              pagedown = m "⇟" "PgDn";
            }
          )
      # The idle inhibitor's icon used to be a motion sensor and was patched to
      # coffee cups here; DMS 2.1 draws `local_cafe` itself (filled while
      # inhibiting), so those patches are gone.
      ++ [
        {
          # The Dynamic Island's surface takes the bar strip's alpha, which is
          # 0 here (bars.barAlpha), so the expanded island had no background
          # at all: the windows behind showed between its cards, unblurred
          # (below hyprland.lua's ignore_alpha 0.5). Give it the popouts'
          # alpha instead, so it reads like every other DMS panel.
          file = "Modules/DIsland/IslandBarHost.qml";
          from = "transparency: SettingsData.barTransparency(root.barConfig)";
          to = "transparency: SettingsData.popupTransparency";
        }
        {
          # DMS picks one island per screen for volume/brightness OSDs, so
          # each monitor still showed its own copy. The island's notifications already
          # honour "focused monitor only" (notificationFocusedMonitor, set
          # below); give its OSDs the same check, so one change pops one
          # island, on the output you're working on.
          file = "Modules/DIsland/IslandBarHost.qml";
          from = "enabled: SettingsData.islandSystemOsdHost(root.screen)?.id === root.barId";
          to = "enabled: SettingsData.islandSystemOsdHost(root.screen)?.id === root.barId && NotificationService.isFocusedScreen(root.screen)";
        }
        {
          # …and it only reads that alpha with its own chrome. In a normal bar
          # DMS draws it as "band" chrome, an extension of the bar strip that
          # paints the strip's colour, which is fully transparent here. Own
          # chrome, as on island-layout bars, draws its own surface at the
          # alpha above. Frame-hosted bars keep their connected "none" chrome.
          file = "Modules/DBar/DBarBody.qml";
          from = ''usesConnectedFrameChrome && frameHosted ? "none" : "band"'';
          to = ''usesConnectedFrameChrome && frameHosted ? "none" : "own"'';
        }
        {
          # A bar hosting the island hops from the Top layer to Overlay while
          # the island is open, and back on close. Each hop blanks the whole
          # bar for a frame on Hyprland, so every open and close flickered.
          # Keep it on Top: the open island still sits above every window,
          # it just no longer draws over fullscreen ones, which hide the bar
          # anyway.
          file = "Modules/DBar/DBarWindow.qml";
          from = "barWindow.usesOverlayLayer || (!isIsland && islandChrome.sheetOut) ? WlrLayer.Overlay";
          to = "barWindow.usesOverlayLayer ? WlrLayer.Overlay";
        }
        {
          # The same bar also grows its layer surface to the open island's
          # height and shrinks it back on close, and Hyprland shows some of
          # those resizes as one empty frame of bar. Size it for the island
          # for good instead (islandHost.hostThickness is a constant: the
          # tallest island panel). Clicks are unaffected: the input mask
          # (DBarWindow.qml) is the bar strip plus the island, not the window.
          file = "Modules/DBar/DBarBody.qml";
          from = "Math.max(barSurfaceThickness, islandRoomHeld || islandReservesSheet ? islandHost?.hostThickness ?? 0 : 0)";
          to = "Math.max(barSurfaceThickness, islandHost?.hostThickness ?? 0)";
        }
        {
          # No brightness OSD for changes DMS didn't make. Clight
          # (clight.nix) moves the panel every few seconds, and each move
          # popped the island's brightness face. The brightness keys go
          # through `dms ipc call brightness` (hyprland.lua), which DMS marks
          # as its own (pendingOsdDevices), so they keep their OSD. Still
          # emitted, with showOsd false, for anything else listening.
          file = "Services/BrightnessService.qml";
          from = "        if (suppressOsd) {\n            return;\n        }\n        brightnessChanged(true);\n    }";
          to = "        brightnessChanged(false);\n    }";
        }
      ]
      # Chrome (and its PWAs) labels every notification's default action
      # "Activate": that's the click-the-notification action (focus the app,
      # open the item), listed as a button for servers that need it. Show it
      # as "Open", DMS's own label for an unlabelled action. Both places that
      # draw action buttons: the card (popups, center) and the island's face.
      ++ [
        {
          file = "Modules/Notifications/NotificationCard.qml";
          from = ''text: (modelData.text || I18n.tr("Open"))'';
          to = ''text: ((modelData.identifier === "default" ? "" : modelData.text) || I18n.tr("Open"))'';
        }
        {
          file = "Modules/DIsland/IslandNotificationSource.qml";
          from = "(actions[0].text || I18n.tr(";
          to = ''((actions[0].identifier === "default" ? "" : actions[0].text) || I18n.tr('';
        }
        {
          # Clicking the island's notification face did nothing; only its
          # Open button invoked the action. A MouseArea behind the content
          # (declared first, so the close/Dismiss/Open buttons stay on top)
          # makes a click anywhere else do what Open does. Paired with
          # focus_on_activate in hyprland.lua, that jumps to the app's window.
          file = "Modules/DIsland/Activities/NotificationExpanded.qml";
          from = "    required property var notificationModel\n";
          to = lib.concatStringsSep "\n" [
            "    required property var notificationModel"
            ""
            "    MouseArea {"
            "        anchors.fill: parent"
            "        enabled: root.notificationModel.hasAction"
            "        cursorShape: Qt.PointingHandCursor"
            "        onClicked: root.notificationModel.activate()"
            "    }"
            ""
          ];
        }
      ]
      ++ [
        {
          # Media auto-switch (islandMediaAutoSwitch) fires when media becomes
          # "available", and a paused player already is (only Stopped isn't),
          # so pausing and resuming Spotify never switched the island; only a
          # newly launched player did. Follow playback instead: playing turns
          # the closed island to the track, pausing turns it back to the
          # clock (otherwise a paused player left open keeps the track up).
          # The source also feeds the controller whether anything is playing,
          # so DMS's own trigger (a player appearing, e.g. the shell starting
          # or Spotify opening paused) only switches for actual playback.
          file = "Modules/DIsland/IslandMediaSource.qml";
          from = "    Component.onCompleted: controller.updateMediaAvailability(available)\n    onAvailableChanged: controller.updateMediaAvailability(available)\n";
          to = lib.concatMapStrings (l: "    ${l}\n") [
            "Component.onCompleted: {"
            "    controller.mediaPlaying = playing;"
            "    controller.updateMediaAvailability(available);"
            "}"
            "onAvailableChanged: controller.updateMediaAvailability(available)"
            "onPlayingChanged: {"
            "    controller.mediaPlaying = playing;"
            "    if (!controller.mediaAutoSwitch)"
            "        return;"
            "    if (playing) {"
            "        controller.autoSwitchToMedia();"
            "    } else if (controller.activeActivity === \"media\" && !controller.expanded) {"
            "        controller.activeActivity = \"home\";"
            "        controller.mediaPreferred = false;"
            "    }"
            "}"
          ];
        }
        {
          file = "Modules/DIsland/IslandController.qml";
          from = "    property bool mediaAutoSwitch: false\n";
          to = "    property bool mediaAutoSwitch: false\n    property bool mediaPlaying: false\n";
        }
        {
          file = "Modules/DIsland/IslandController.qml";
          from = "if (started && mediaAutoSwitch)";
          to = "if (started && mediaAutoSwitch && mediaPlaying)";
        }
        {
          # With no player, DMS turns the closed island's media group into a
          # search icon that opens the launcher. Hide the group instead, like
          # weather, notifications and privacy when they've nothing to show;
          # Super still opens the launcher.
          file = "Modules/DIsland/Activities/HomeCompact.qml";
          from = "    function groupShown(id) {\n        switch (id) {\n";
          to = "    function groupShown(id) {\n        switch (id) {\n        case \"media\":\n            return root.controller.mediaAvailable;\n";
        }
        {
          # The panel's floor matches Clight's curves (clight.nix) and the
          # old brightnessctl binding: 3% of the hardware range. DMS's scale
          # is offset (raw = (pct - 1) / 99 * max, measured), so its own
          # floor of 1% is raw 0, a black panel, and 4% is raw 3.03%.
          # Applies to the DMS slider too.
          file = "Services/BrightnessService.qml";
          from = "    function brightnessMinimum(deviceInfo) {\n        if (!deviceInfo";
          to = "    function brightnessMinimum(deviceInfo) {\n        if (deviceInfo?.class === \"backlight\")\n            return 4;\n        if (!deviceInfo";
        }
        {
          # No edit pencil in the Control Center: its layout is declared in
          # this file. DMS re-adds the tile to any saved list without it
          # (ensureEditButton), so it stays in the list and is never shown.
          file = "Modules/ControlCenter/utils/widgets.js";
          from = "function isShown(widget) {\n    switch (widget?.id) {\n";
          to = "function isShown(widget) {\n    switch (widget?.id) {\n    case EDIT_ID:\n        return false;\n";
        }
        # Night Mode's tile on top of its sunset schedule (session.json, below):
        # a daytime tap forces it warm until sunset, a night-time tap turns it
        # off until sunrise, a second tap cancels either. Upstream's tile only
        # toggles the master switch, which under the schedule does nothing
        # visible by day. The overrides are in-memory; the service re-asserts
        # them after resume (startAutomation, the gamma re-enable) and the
        # excluded-app pause leaves a suppressed night alone.
        {
          file = "Services/NightModeService.qml";
          from = "    property bool nightModePaused: false\n";
          to = builtins.readFile ../../../config/dms/patches/NightModeService-overrides.qml;
        }
        {
          file = "Services/NightModeService.qml";
          from = "    function startAutomation() {\n        if (!automationAvailable) {\n            return;\n        }\n";
          to = "    function startAutomation() {\n        if (!automationAvailable) {\n            return;\n        }\n        if (nightModeForced) {\n            applyNightModeDirectly();\n            return;\n        }\n";
        }
        {
          file = "Services/NightModeService.qml";
          from = "    function handleNightModeExceptions() {\n        if (!nightModeEnabled)\n            return;\n";
          to = "    function handleNightModeExceptions() {\n        if (!nightModeEnabled || nightModeSuppressed)\n            return;\n";
        }
        {
          file = "Services/NightModeService.qml";
          from = "_setNightModeEnabled(!nightModePaused, true, success => {\n                    if (!success)\n                        return;\n                    evaluateNightMode();";
          to = "_setNightModeEnabled(!nightModePaused && !nightModeSuppressed, true, success => {\n                    if (!success)\n                        return;\n                    evaluateNightMode();";
        }
        {
          file = "Modules/ControlCenter/Widgets/NightModeTile.qml";
          from = "    iconName: NightModeService.nightModeEnabled ? \"nightlight\" : \"dark_mode\"\n    title: I18n.tr(\"Night mode\")\n    active: NightModeService.nightModeEnabled || false\n    available: NightModeService.automationAvailable\n\n    onClicked: NightModeService.toggleNightMode()\n";
          to = builtins.readFile ../../../config/dms/patches/NightModeTile-subtitle.qml;
        }
      ]
      # Noctalia-style hover tooltips on the bar. DMS only
      # has bar tooltips for vertical bars, and only on disk/focused-app.
      # BarPill (every bar widget's base) gains a tooltipText property and an
      # instance of config/dms/BarPillTooltip.qml, installed below. Empty = no
      # tooltip; config/dms/BarSystemMonitor.qml is the one widget that sets it.
      ++ [
        {
          file = "Modules/SurfaceWidgets/BarPill.qml";
          from = "    readonly property bool isMouseHovered: mouseArea.containsMouse || visualContent.hovered || edgeHovered\n";
          to = "    readonly property bool isMouseHovered: mouseArea.containsMouse || visualContent.hovered || edgeHovered\n    property string tooltipText: \"\"\n";
        }
        {
          file = "Modules/SurfaceWidgets/BarPill.qml";
          from = "    property var _blurRegisteredWindow: null";
          to = "    BarPillTooltip {\n        pill: root\n    }\n\n    property var _blurRegisteredWindow: null";
        }
        {
          # The tray as a drawer, as in Noctalia. DMS
          # already has an overflow popup behind a chevron for icons hidden
          # one by one (SessionData's hidden tray ids); treating every item as
          # hidden leaves only the chevron on the bar. Hiding/unhiding single
          # icons from DMS's tray menu, and DMS's automatic overflow limit
          # (trayMaxVisibleItems, which can't go below 1), stop mattering.
          file = "Modules/DBar/Widgets/SystemTrayBar.qml";
          from = "readonly property var mainBarItemsRaw: visibleSortedTrayItems.slice(0, automaticVisibleItemLimit)";
          to = "readonly property var mainBarItemsRaw: []";
        }
        {
          file = "Modules/DBar/Widgets/SystemTrayBar.qml";
          from = "readonly property var hiddenBarItems: allSortedTrayItems.filter(item => hiddenBarItemKeys.indexOf(root.getTrayItemKey(item)) !== -1)";
          to = "readonly property var hiddenBarItems: allSortedTrayItems";
        }
        {
          # With only the chevron on the bar, its slot is the whole pill:
          # upstream sizes it icon + 6px, but the expand_more glyph fills only
          # the middle half of its box. 70 percent of the icon size keeps the
          # glyph whole and the hover highlight with it (horizontal bars only).
          file = "Modules/DBar/Widgets/SystemTrayBar.qml";
          from = "            Item {\n                width: root.trayItemSize\n                height: root.barThickness\n                visible: root.hasHiddenItems\n\n                BarPillSurface {\n                    id: caretButton\n                    width: root.trayItemSize\n";
          to = builtins.readFile ../../../config/dms/patches/SystemTrayBar-drawer-item.qml;
        }
        {
          # The drawer behaves as one button, like any other pill: the whole
          # pill opens it, with the pill's own hover highlight, cursor and
          # ripple (BasePill's MouseArea, whose clicked signal upstream leaves
          # unhandled here). The chevron's own MouseArea is disabled so clicks
          # and hover fall through to it, and its separate highlight is gone.
          # The handler mirrors the chevron's: the overflow popup has to be
          # positioned and requested, not just flagged open. It anchors on the
          # pill itself: since 2.0 the chevrons live in Loader-built components,
          # out of reach by id (and the chevron is the whole pill anyway).
          file = "Modules/DBar/Widgets/SystemTrayBar.qml";
          from = "    enableBackgroundHover: false\n    enableCursor: false\n";
          to = builtins.readFile ../../../config/dms/patches/SystemTrayBar-drawer-click.qml;
        }
      ]
      ++
        lib.concatMap
          (area: [
            {
              file = "Modules/DBar/Widgets/SystemTrayBar.qml";
              from = "color: Theme.withAlpha(Theme.onSurface, ${area}.pressed ? Theme.stateLayerPressed : ${area}.containsMouse ? Theme.stateLayerHover : 0)";
              to = "color: \"transparent\"";
            }
            {
              file = "Modules/DBar/Widgets/SystemTrayBar.qml";
              from = "                        id: ${area}\n                        anchors.fill: parent\n";
              to = "                        id: ${area}\n                        enabled: false\n                        anchors.fill: parent\n";
            }
          ])
          [
            "caretArea"
            "caretAreaVert"
          ]
      ++ [
        {
          # The focused window pill is app icon + title on
          # horizontal bars. DMS draws the icon itself (focusedWindowShowIcon),
          # but keeps the app name beside it; the name only shows now when no
          # icon resolved. The • separator follows it.
          file = "Modules/DBar/Widgets/FocusedApp.qml";
          from = "                        visible: text.length > 0\n                    }\n\n                    StyledText {\n                        id: appSeparator\n";
          to = "                        visible: text.length > 0 && !horizontalAppIcon.visible && !horizontalSteamIcon.visible\n                    }\n\n                    StyledText {\n                        id: appSeparator\n";
        }
        {
          file = "Modules/DBar/Widgets/FocusedApp.qml";
          from = "                        visible: !compactMode && appText.text && titleText.text\n";
          to = "                        visible: !compactMode && appText.visible && titleText.text\n";
        }
        {
          # Make DMS's Settings → Displays → Configuration
          # page actually do something here. Upstream writes DMS's outputs.lua
          # and reloads Hyprland, but hyprland.lua (read-only, from
          # monitors.lua) never loads that file, so every Apply snapped back.
          # Apply and revert now go live over wlr-output-management —
          # session-only, which is what's wanted; the permanent layout stays in
          # monitors.lua. It reuses DMS's own wlr-output-management helper
          # (WlrOutputService.outputsConfigHeads), with VRR added on top.
          # The Hyprland-only extras (bit depth, HDR, colour management) still
          # go nowhere.
          file = "Modules/Settings/DisplayConfig/DisplayConfigState.qml";
          from = "    function backendWriteOutputsConfig(outputsData, settingsOrCallback, maybeCallback) {\n";
          to = builtins.readFile ../../../config/dms/patches/DisplayConfigState-applyLive.qml;
        }
        {
          file = "Modules/Settings/DisplayConfig/DisplayConfigState.qml";
          from = "                const hyprlandSettings = hasExplicitSettings ? settings : buildMergedHyprlandSettings();\n                HyprlandService.generateOutputsConfig(outputsData, hyprlandSettings, finish);\n";
          to = "                applyOutputsLive(outputsData, finish);\n";
        }
        {
          # The include banner offers to splice a require of outputs.lua into
          # hyprland.lua, which is a store file here and doesn't need it now.
          # (2.0 shares the banner across tabs; only this instance is hidden.)
          file = "Modules/Settings/DisplayConfigTab.qml";
          from = "            include: DisplayConfigState.include\n            visibleCondition: DisplayConfigState.hasOutputBackend\n";
          to = "            include: DisplayConfigState.include\n            visibleCondition: false\n";
        }
      ]
      # The Compositor tab's Hyprland Layout Overrides, the
      # same story as the Displays page. Upstream writes
      # ~/.config/hypr/dms/layout.lua, which hyprland.lua never loads, and then
      # runs `hyprctl reload` — so the page changed nothing, and every
      # regeneration (bar spacing, corner radius, startup) reloaded Hyprland
      # and dropped the session's live state, the Displays page's included.
      # Now only explicit overrides (Custom gaps, the radius and border
      # toggles, resize-on-border) apply, live over `hyprctl eval`; Auto and Off
      # keep hyprland.lua's values. Turning an override off reloads once to
      # restore them. Session-only, like the Displays page. The Xray toggles
      # are hidden: their layer rules can't be undone live, and hyprland.lua
      # owns the dms:* blur rules.
      ++ (
        let
          hs = "Services/HyprlandService.qml";
          tab = "Modules/Settings/CompositorLayoutTab.qml";
          # '' strings drop their common indent; the service's members sit at 4.
          indent =
            s:
            lib.concatMapStringsSep "\n" (l: lib.optionalString (l != "") "    ${l}") (lib.splitString "\n" s);
        in
        [
          {
            file = hs;
            from = "    function doGenerateLayoutConfig() {\n";
            to = indent ''
              property var _liveLayoutApplied: ({})

              function applyLayoutLive(requestRevision) {
                  const finish = () => {
                      _layoutAppliedRevision = Math.max(_layoutAppliedRevision, requestRevision);
                      layoutGenerationRunning = false;
                      if (layoutGenerationPending)
                          layoutGenerationAction.schedule();
                  };
                  if (typeof SettingsData === "undefined") {
                      finish();
                      return;
                  }
                  const applied = {};
                  if (SettingsData.hyprlandLayoutGapsOverride >= 0) {
                      applied.gaps_in = SettingsData.hyprlandLayoutGapsOverride;
                      applied.gaps_out = SettingsData.hyprlandLayoutGapsOutOverride >= 0 ? SettingsData.hyprlandLayoutGapsOutOverride : SettingsData.hyprlandLayoutGapsOverride;
                  }
                  if (SettingsData.hyprlandLayoutBorderSize >= 0)
                      applied.border_size = SettingsData.hyprlandLayoutBorderSize;
                  if (SettingsData.hyprlandResizeOnBorder) {
                      applied.resize_on_border = true;
                      // Same default-skip as upstream's generator.
                      if (SettingsData.hyprlandBorderGrabArea !== 15)
                          applied.extend_border_grab_area = SettingsData.hyprlandBorderGrabArea;
                  }
                  if (SettingsData.hyprlandLayoutRadiusOverride >= 0)
                      applied.rounding = SettingsData.hyprlandLayoutRadiusOverride;
                  const dropped = Object.keys(_liveLayoutApplied).some(k => !(k in applied));
                  _liveLayoutApplied = applied;

                  const general = ["gaps_in", "gaps_out", "border_size", "resize_on_border", "extend_border_grab_area"].filter(k => k in applied).map(k => k + " = " + applied[k]);
                  const decoration = "rounding" in applied ? ["rounding = " + applied.rounding] : [];
                  const apply = () => {
                      if (general.length === 0 && decoration.length === 0) {
                          finish();
                          return;
                      }
                      const lua = "hl.config({ general = { " + general.join(", ") + " }, decoration = { " + decoration.join(", ") + " } })";
                      Proc.runCommand("hypr-live-layout", ["hyprctl", "eval", lua], (output, exitCode) => {
                          if (exitCode !== 0)
                              log.warn("Live layout apply failed:", output);
                          finish();
                      });
                  };
                  if (dropped)
                      reloadConfig(() => apply());
                  else
                      apply();
              }

              function doGenerateLayoutConfig() {
            '';
          }
          {
            # Hand over before the layout.lua write; the rest of the function
            # is left in place but no longer reached.
            file = hs;
            from = "        layoutGenerationRunning = true;\n";
            to = "        layoutGenerationRunning = true;\n        applyLayoutLive(requestRevision);\n        return;\n";
          }
          {
            file = tab;
            from = ''title: I18n.tr("Layout overrides")'';
            to = ''title: I18n.tr("Layout overrides") + " (this session)"'';
          }
          {
            file = tab;
            from = "                visible: CompositorService.isHyprland\n                tags: [\"hyprland\", \"xray\", \"blur\", \"background-effect\", \"performance\"]\n";
            to = "                visible: false\n                tags: [\"hyprland\", \"xray\", \"blur\", \"background-effect\", \"performance\"]\n";
          }
          {
            file = tab;
            from = "                visible: CompositorService.isHyprland && !SettingsData.connectedFrameModeActive\n                tags: [\"hyprland\", \"xray\", \"bar\", \"frame\", \"performance\"]\n";
            to = "                visible: false\n                tags: [\"hyprland\", \"xray\", \"bar\", \"frame\", \"performance\"]\n";
          }
          # 2.0's tiling-layout card (dwindle/master/scrolling and their
          # options) and window-opacity slider also only reach layout.lua;
          # hyprland.lua owns both, so they're hidden rather than left inert.
          {
            file = tab;
            from = "            visible: CompositorService.isHyprland\n\n            readonly property var layoutIds:";
            to = "            visible: false\n\n            readonly property var layoutIds:";
          }
          {
            file = tab;
            from = "                settingKey: \"hyprlandWindowOpacity\"\n";
            to = "                settingKey: \"hyprlandWindowOpacity\"\n                visible: false\n";
          }
          # The cursor page (Settings → Theme & Colors → Cursor) had the same
          # write-a-file-nobody-loads-then-reload shape. Its theme and size
          # are Stylix's (the session's XCURSOR_*) and its hide options would
          # be hyprland.lua's, so it follows the layout page: explicit
          # settings apply live — a theme or size through `hyprctl setcursor`,
          # the hide options through `hyprctl eval` — and going back to the
          # defaults restores the session's cursor, reloading only when a hide
          # option is turned off.
          {
            file = hs;
            from = "    function generateCursorConfig() {\n";
            to = indent ''
              property var _liveCursorApplied: ({})
              property string _liveCursorTheme: ""

              function applyCursorLive() {
                  const s = typeof SettingsData !== "undefined" ? SettingsData.cursorSettings : null;
                  const custom = s && s.theme && s.theme !== "System Default" ? s.theme : "";
                  const size = (s && s.size) || 24;
                  const sessionTheme = Quickshell.env("XCURSOR_THEME") || "";
                  const sessionSize = Quickshell.env("XCURSOR_SIZE") || "24";
                  // "" while the session's own cursor is in effect.
                  const themeKey = custom || size !== 24 ? (custom || sessionTheme) + ":" + size : "";
                  const cursor = {};
                  const h = s && s.hyprland;
                  if (h && h.hideOnKeyPress)
                      cursor.hide_on_key_press = true;
                  if (h && h.hideOnTouch)
                      cursor.hide_on_touch = true;
                  if (h && h.inactiveTimeout > 0)
                      cursor.inactive_timeout = h.inactiveTimeout;
                  const dropped = Object.keys(_liveCursorApplied).some(k => !(k in cursor));
                  const themeChanged = themeKey !== _liveCursorTheme;
                  _liveCursorApplied = cursor;
                  _liveCursorTheme = themeKey;

                  const setTheme = () => {
                      const name = themeKey ? (custom || sessionTheme) : sessionTheme;
                      if (name)
                          Proc.runCommand("hyprctl-setcursor", ["hyprctl", "setcursor", name, themeKey ? String(size) : sessionSize], () => {});
                  };
                  const apply = () => {
                      const keys = Object.keys(cursor);
                      if (keys.length === 0)
                          return;
                      const lua = "hl.config({ cursor = { " + keys.map(k => k + " = " + cursor[k]).join(", ") + " } })";
                      Proc.runCommand("hypr-live-cursor", ["hyprctl", "eval", lua], (output, exitCode) => {
                          if (exitCode !== 0)
                              log.warn("Live cursor apply failed:", output);
                      });
                  };
                  if (dropped) {
                      reloadConfig(() => {
                          apply();
                          if (themeKey)
                              setTheme();
                      });
                  } else {
                      apply();
                      if (themeChanged)
                          setTheme();
                  }
              }

              function generateCursorConfig() {
            '';
          }
          {
            # Hand over before the cursor.lua write.
            file = hs;
            from = "        if (!canWriteLuaConfig(\"cursor\"))\n            return;\n";
            to = "        if (!canWriteLuaConfig(\"cursor\"))\n            return;\n        applyCursorLive();\n        return;\n";
          }
        ]
      )
      ++ [
        {
          # Plugin popouts lagged on every open. DankPopout's
          # contentLoader is only active while the popout shows, so each click
          # rebuilt the plugin's whole popout from scratch, and PluginPopout
          # then rebinds its height to the freshly loaded content, so the
          # surface opened at the plugin's nominal height and snapped to the
          # real one. After the first open, keep the content loaded: later
          # opens reuse it at its settled size. Plugin popouts only — built-in
          # ones keep upstream's load-on-open.
          file = "Modules/Plugins/PluginPopout.qml";
          from = "    onBackgroundClicked: close()\n";
          to = ''
            onBackgroundClicked: close()

            property bool keepContentLoaded: false
            onShouldBeVisibleChanged: {
                if (shouldBeVisible)
                    keepContentLoaded = true;
            }
            Binding {
                target: root.contentLoader
                property: "active"
                value: true
                when: root.keepContentLoaded
            }
          '';
        }
      ]
      # Friendlier key names in the keybind overlay
      # (Super+/). 2.0 maps the wheel and the XF86 media keys to glyphs
      # itself (KeyUtils.js's KEY_GLYPH_MAP), but prints the mouse buttons
      # raw; they get words, as on the cheat-sheet wallpaper.
      ++ [
        {
          file = "Common/KeyUtils.js";
          from = "const KEY_GLYPH_MAP = {\n";
          to = "const KEY_GLYPH_MAP = {\n    \"mouse:272\": \"Drag\",\n    \"mouse:273\": \"Right-drag\",\n";
        }
      ]
      # Settings as a dropdown. Upstream's is a movable,
      # maximisable window; here Hyprland places it under the bar at the top
      # right (the dms-settings-dropdown rule in hyprland.lua) and it closes
      # once focus leaves DMS. It stays an xdg toplevel rather than a layer
      # panel on purpose: its theme/plugin/widget browsers and file pickers
      # are child windows, and Hyprland draws every layer surface above
      # windows, so a panel would bury them.
      ++ (
        let
          sm = "Modals/Settings/SettingsModal.qml";
          hdr = "DCommon/Widgets/DWindowHeader.qml";
        in
        [
          # No dragging it around, double-click maximise or maximise button.
          # 2.0 moved those into DCommon's shared DWindowHeader, so the header
          # gains an opt-in — a `pinned` flag on its controls object — that
          # only the Settings window's controls set.
          {
            file = hdr;
            from = "        enabled: root.controls !== null && !root.compositorDecorated\n";
            to = "        enabled: root.controls !== null && !root.compositorDecorated && !(root.controls?.pinned ?? false)\n";
          }
          {
            file = hdr;
            from = "            visible: !root.compositorDecorated && (root.controls?.canMaximize ?? false)\n";
            to = "            visible: !root.compositorDecorated && (root.controls?.canMaximize ?? false) && !(root.controls?.pinned ?? false)\n";
          }
          {
            file = sm;
            from = "        id: windowControls\n        targetWindow: settingsModal\n";
            to = "        id: windowControls\n        targetWindow: settingsModal\n        readonly property bool pinned: true\n";
          }
          {
            # Close on focus-out, keyed on the whole app rather than this
            # window: Settings' own child windows (and DMS popouts opened over
            # it) keep Qt's application state active, so they don't close it;
            # focusing another app, or clicking empty desktop, does. The short
            # delay rides out the focus hand-off while a child window maps.
            #
            # Armed only once Settings has actually held focus since it
            # opened. The Control Center's settings button opens it while the
            # popout still holds the keyboard, so it maps unfocused; when the
            # popout closes Hyprland refocuses the previous window, and an
            # unarmed focus-out would hide Settings within 200ms of opening.
            # Unarmed, the timer pulls focus to Settings instead.
            file = sm;
            # `from` skips the line's indent, which the '' string strips.
            from = "onClosed: hide()\n";
            to = ''
              onClosed: hide()

                  readonly property var ownToplevel: ToplevelManager.toplevels.values.find(t => t.appId === "dev.duxlabs.shell" && t.title === settingsModal.title) ?? null
                  readonly property bool ownActivated: ownToplevel?.activated ?? false
                  property bool focusOutArmed: false
                  onOwnActivatedChanged: {
                      if (ownActivated)
                          focusOutArmed = true;
                  }

                  Connections {
                      target: settingsModal
                      function onVisibleChanged() {
                          if (!settingsModal.visible)
                              settingsModal.focusOutArmed = false;
                      }
                  }

                  Connections {
                      target: Qt.application
                      function onStateChanged() {
                          if (settingsModal.visible && Qt.application.state !== Qt.ApplicationActive)
                              focusOutHide.restart();
                          else
                              focusOutHide.stop();
                      }
                  }

                  Timer {
                      id: focusOutHide
                      interval: 200
                      onTriggered: {
                          if (!settingsModal.visible || Qt.application.state === Qt.ApplicationActive)
                              return;
                          if (!settingsModal.focusOutArmed) {
                              if (settingsModal.ownToplevel)
                                  CompositorService.activateToplevel(settingsModal.ownToplevel);
                              return;
                          }
                          settingsModal.hide();
                      }
                  }
            '';
          }
          {
            # ToplevelManager, for the focus-out arming above.
            file = sm;
            from = "import Quickshell\n";
            to = "import Quickshell\nimport Quickshell.Wayland\n";
          }
        ]
      )
      # The lock screen blurs its wallpaper unconditionally
      # (no setting), which smears lockScreenWallpaperPath's logo into a glow.
      # The clock and password field already sit on their own surfaces.
      ++ [
        {
          file = "Modules/Lock/LockScreenBackground.qml";
          from = "blurEnabled: true\n            blur: Theme.lockScreenBlur";
          to = "blurEnabled: false\n            blur: Theme.lockScreenBlur";
        }
      ]
      # The Control Center's Bluetooth Scan button could
      # stop working for a whole session. It wrote quickshell's
      # adapter.discovering, whose setter no-ops StartDiscovery whenever its
      # cached Discovering flag is already true and sends StopDiscovery from a
      # D-Bus connection that never started one ("No discovery started"). Once
      # that flag went stale (or another client was scanning), the button showed
      # "Scanning…", found nothing, and a click couldn't recover it; only an
      # outside scan (bluetoothctl) resynced it. Scan through the DMS backend
      # instead, which holds its own BlueZ discovery session, and drive the UI
      # from what we asked for rather than the adapter-global flag. Without the
      # backend it falls back to upstream's behaviour.
      ++ (
        let
          detail = "Modules/ControlCenter/Details/BluetoothDetail.qml";
          closers = [
            "Modules/ControlCenter/ControlCenterPopout.qml"
            "Modules/DIsland/Activities/ControlCenterExpanded.qml"
          ];
        in
        [
          {
            file = "Services/BluetoothService.qml";
            from = "    readonly property bool discovering: (adapter && adapter.discovering) ?? false\n";
            to = ''
              readonly property bool discovering: (adapter && adapter.discovering) ?? false
              property bool scanRequested: false
              readonly property bool scanning: bluetoothBridgeAvailable ? scanRequested : discovering
              // The backend's discovery session dies with its D-Bus connection.
              onBluetoothBridgeAvailableChanged: if (!bluetoothBridgeAvailable) scanRequested = false

              function setScanning(on) {
                  if (!bluetoothBridgeAvailable) {
                      if (adapter)
                          adapter.discovering = on;
                      return;
                  }
                  scanRequested = on;
                  DMSService.sendRequest(on ? "bluetooth.startDiscovery" : "bluetooth.stopDiscovery", {
                      "adapter": adapter?.dbusPath ?? ""
                  }, response => {
                      // "In progress" / "No discovery started" mean we already have what we asked for.
                      if (!response.error || /progress|No discovery/i.test(response.error))
                          return;
                      log.warn("Failed to " + (on ? "start" : "stop") + " Bluetooth discovery:", response.error);
                      if (on)
                          scanRequested = false;
                  });
              }
            '';
          }
          # The page reads root.discovering everywhere (button, scan-only
          # device list, "Scanning…" placeholder), so rebinding it covers them.
          {
            file = detail;
            from = "readonly property bool discovering: adapter?.discovering ?? false";
            to = "readonly property bool discovering: BluetoothService.scanning";
          }
          {
            file = detail;
            from = "root.adapter.discovering = !root.adapter.discovering;";
            to = "BluetoothService.setScanning(!BluetoothService.scanning);";
          }
        ]
        ++ lib.concatMap (file: [
          {
            inherit file;
            from = "if (BluetoothService.adapter && BluetoothService.adapter.discovering)";
            to = "if (BluetoothService.scanning)";
          }
          {
            inherit file;
            from = "BluetoothService.adapter.discovering = false;";
            to = "BluetoothService.setScanning(false);";
          }
        ]) closers
      )
      # The Super+/ keybind overlay lists only Hyprland binds (parsed from
      # hyprland.lua). Merge the shell and tmux keys from
      # config/dms/cli-keybinds.json in as extra categories, baked in at build
      # time. Only the overlay's cheatsheet gets them, not KeybindsService's
      # editable binds, so they never appear in Settings → Keybinds. Their
      # empty action makes them display-only (canExecuteAction refuses it).
      # docs/SHORTCUTS.md carries the same keys for the cheat-sheet wallpaper:
      # change both.
      ++ [
        {
          file = "Services/KeybindsService.qml";
          from = "root.cheatsheet = JSON.parse(text);";
          to = ''
            root.cheatsheet = JSON.parse(text);
                                root.cheatsheet.binds = Object.assign(root.cheatsheet.binds || {}, ${builtins.toJSON (lib.importJSON ../../../config/dms/cli-keybinds.json)});'';
        }
      ]
    )).overrideAttrs
      (old: {
        postInstall = old.postInstall + ''
          chmod u+w "$out/share/quickshell/dms/Widgets"
          install -Dm444 ${../../../config/dms/BarPillTooltip.qml} \
            "$out/share/quickshell/dms/Widgets/BarPillTooltip.qml"
          # CPU + memory + GPU in one pill with usage gauges; replaces the
          # cpuUsage widget in place — see the header of the QML file.
          chmod u+w "$out/share/quickshell/dms/Modules/DBar/Widgets"
          install -Dm444 ${../../../config/dms/BarSystemMonitor.qml} \
            "$out/share/quickshell/dms/Modules/DBar/Widgets/CpuMonitor.qml"
          # Its GPU poll, one shared singleton rather than one per bar.
          chmod u+w "$out/share/quickshell/dms/Services"
          install -Dm444 ${../../../config/dms/GpuStatsService.qml} \
            "$out/share/quickshell/dms/Services/GpuStatsService.qml"
        '';
      });
in
dms-shell
