    // Hyprland here is configured by a read-only hyprland.lua that never loads
    // DMS's outputs.lua, so the upstream path (write the file, reload) changes
    // nothing. Apply the layout live over wlr-output-management instead:
    // session-only, gone at the next reload/login. Revert goes through the
    // same function, so the confirmation dialog's countdown undoes a bad
    // layout live too.
    function applyOutputsLive(outputsData, finish) {
        const heads = WlrOutputService.outputsConfigHeads(outputsData, outputs);
        for (const head of heads) {
            const o = outputsData[head.name];
            if (head.enabled && o.vrr_supported)
                head.adaptiveSync = o.vrr_enabled ? 1 : 0;
        }
        WlrOutputService.applyConfiguration(heads, (ok, message) => {
            if (!ok)
                console.warn("DisplayConfig: live apply failed:", message);
            WlrOutputService.requestState();
            finish(ok);
        });
    }

    function backendWriteOutputsConfig(outputsData, settingsOrCallback, maybeCallback) {
