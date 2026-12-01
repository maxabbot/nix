    // A daytime force hands over to the schedule at sunset, which keeps it
    // warm through the night: from the user's side it lasts until sunrise.
    readonly property string _nextSunrise: {
        let t = Date.parse(NightModeService.gammaSunriseTime) || 0;
        while (t > 0 && t <= Date.now())
            t += 86400000;
        return t > 0 ? Qt.formatTime(new Date(t), SettingsData.use24HourClock ? "HH:mm" : "h:mm AP") : "";
    }
    readonly property string _overrideTime: Qt.formatTime(new Date(NightModeService.nightModeOverrideUntil || Date.parse(NightModeService.gammaNextTransition)), SettingsData.use24HourClock ? "HH:mm" : "h:mm AP")

    iconName: NightModeService.nightModeWarmNow ? "nightlight" : "dark_mode"
    title: I18n.tr("Night mode")
    subtitle: {
        if (!NightModeService.nightModeEnabled)
            return I18n.tr("Off");
        if (!SessionData.nightModeAutoEnabled)
            return SessionData.nightModeTemperature + "K";
        if (NightModeService.nightModeForced)
            return _nextSunrise ? "On until " + _nextSunrise : I18n.tr("On");
        if (NightModeService.nightModeSuppressed)
            return "Off until " + _overrideTime;
        return (NightModeService.gammaIsDay ? "From " : "Until ") + _overrideTime;
    }
    active: NightModeService.nightModeWarmNow
    available: NightModeService.automationAvailable

    onClicked: NightModeService.toggleNightModeNow()
