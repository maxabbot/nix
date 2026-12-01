    property bool nightModePaused: false
    // Tile overrides on top of the schedule (modules/home/wm/dms-package.nix):
    // forced = warm now until the next transition (sunset); suppressed = off
    // until the next transition (sunrise). Not persisted.
    property bool nightModeForced: false
    property bool nightModeSuppressed: false
    property real nightModeOverrideUntil: 0
    readonly property bool nightModeWarmNow: nightModeEnabled && (nightModeForced || (!gammaIsDay && !nightModeSuppressed))

    function toggleNightModeNow() {
        if (!nightModeEnabled || !SessionData.nightModeAutoEnabled) {
            toggleNightMode();
            return;
        }
        if (nightModeForced || nightModeSuppressed) {
            _clearNightModeOverride();
            return;
        }
        nightModeOverrideUntil = Date.parse(gammaNextTransition) || (Date.now() + 12 * 3600 * 1000);
        if (gammaIsDay) {
            nightModeForced = true;
            applyNightModeDirectly();
        } else {
            nightModeSuppressed = true;
            _setNightModeEnabled(false, true);
        }
    }

    function _clearNightModeOverride() {
        const wasSuppressed = nightModeSuppressed;
        nightModeForced = false;
        nightModeSuppressed = false;
        nightModeOverrideUntil = 0;
        if (!wasSuppressed) {
            startAutomation();
            return;
        }
        _setNightModeEnabled(!nightModePaused, true, success => {
            if (!success)
                return;
            startAutomation();
            handleNightModeExceptions();
        });
    }

    // Minute polling against the wall clock rather than one long Timer, whose
    // monotonic interval doesn't advance across suspend.
    Timer {
        interval: 60000
        repeat: true
        running: root.nightModeOverrideUntil > 0
        onTriggered: {
            if (Date.now() >= root.nightModeOverrideUntil)
                root._clearNightModeOverride();
        }
    }
