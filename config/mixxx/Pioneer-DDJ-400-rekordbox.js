// Pioneer-DDJ-400-rekordbox.js
// ****************************************************************************
// Rekordbox's default behaviour on top of Mixxx's stock DDJ-400 mapping.
// Loaded after Pioneer-DDJ-400-script.js (same JS engine, same global), so
// the functions below replace the stock ones of the same name. Installed by
// home/max/mixxx.nix as the "Pioneer DDJ-400 (Rekordbox defaults)" mapping.
//
//  * Start-up: the stock init sends its LED states and the "report your knob
//    and switch positions" SysEx before PortMidi's output is ready, so they
//    are dropped ("not open for output" in mixxx.log) and the BEAT FX CH
//    SELECT switch isn't known until it's moved. Both are re-sent shortly
//    after start-up.
//  * Decks start with a ±10% tempo range and quantize on.
//  * BEAT SYNC: press toggles sync (stays on, like Rekordbox); long press makes
//    the deck the sync leader (Rekordbox's master).
//  * LOAD: double-press clones the other deck (instant doubles), even onto a
//    playing deck. Single presses load onto a playing deck too, since
//    home/max/mixxx.nix turns Mixxx's playing-deck protection off (Rekordbox's
//    Load Lock defaults to unlocked).
//  * SHIFT + channel CUE: tap tempo; SHIFT + BEAT SYNC cycles ±6/10/16%/WIDE.
//  * BEAT FX: one effect at a time (slot 1 of effect unit 1), like Rekordbox.
//    BEAT FX SELECT (SHIFT: backwards) cycles Mixxx's visible effects;
//    BEAT < / > halve / double the effect's first parameter (the beat length
//    for Echo, Flanger, Phaser, Autopan and Glitch); LEVEL/DEPTH is the unit's
//    dry/wet mix.
// ****************************************************************************

PioneerDDJ400.rekordbox = {
    fxUnit: "[EffectRack1_EffectUnit1]",
    fxSlot: "[EffectRack1_EffectUnit1_Effect1]",
    doublePressMs: 500,
    lastLoadPress: {},
    startupResendMs: 500,
};

//
// Start-up
//

PioneerDDJ400.rekordbox.stockInit = PioneerDDJ400.init;

PioneerDDJ400.init = function() {
    const rb = PioneerDDJ400.rekordbox;
    rb.stockInit();

    ["[Channel1]", "[Channel2]"].forEach(function(deck) {
        engine.setValue(deck, "rateRange", 0.10);
        engine.setValue(deck, "quantize", 1);
    });

    // Rekordbox's Beat FX is a single effect: pin focus to slot 1 and make
    // sure something is loaded there (Mixxx starts with empty slots).
    engine.setValue(rb.fxUnit, "focused_effect", 1);
    if (!engine.getValue(rb.fxSlot, "loaded")) {
        engine.setValue(rb.fxSlot, "next_effect", 1);
    }

    engine.beginTimer(rb.startupResendMs, function() {
        // Ask the controller for its current knob/fader/switch positions.
        midi.sendSysexMsg([0xF0, 0x00, 0x40, 0x05, 0x00, 0x00, 0x02, 0x06, 0x00, 0x03, 0x01, 0xF7], 12);
        PioneerDDJ400.trackLoadedLED(engine.getValue("[Channel1]", "track_loaded"), "[Channel1]");
        PioneerDDJ400.trackLoadedLED(engine.getValue("[Channel2]", "track_loaded"), "[Channel2]");
        PioneerDDJ400.setLoopButtonLights(0x90, 0x7F);
        PioneerDDJ400.setLoopButtonLights(0x91, 0x7F);
        PioneerDDJ400.toggleFxLight();
    }, true);
};

//
// BEAT SYNC
//

PioneerDDJ400.syncPressed = function(_channel, _control, value, _status, group) {
    if (value) {
        script.toggleControl(group, "sync_enabled");
    }
};

PioneerDDJ400.syncLongPressed = function(_channel, _control, value, _status, group) {
    if (value) {
        engine.setValue(group, "sync_enabled", 1);
        engine.setValue(group, "sync_leader", 1);
    }
};

//
// LOAD (instant doubles)
//

PioneerDDJ400.loadPressed = function(_channel, _control, value, _status, group) {
    if (!value) {
        return;
    }
    const rb = PioneerDDJ400.rekordbox;
    const now = Date.now();
    const previous = rb.lastLoadPress[group];
    rb.lastLoadPress[group] = now;

    if (previous !== undefined && now - previous < rb.doublePressMs) {
        rb.lastLoadPress[group] = undefined;
        engine.setValue(group, "CloneFromDeck", group === "[Channel1]" ? 2 : 1);
        return;
    }
    engine.setValue(group, "LoadSelectedTrack", 1);
};

//
// BEAT FX
//

PioneerDDJ400.focusedFxGroup = function() {
    return PioneerDDJ400.rekordbox.fxSlot;
};

PioneerDDJ400.changeBeatFxLength = function(factor) {
    const slot = PioneerDDJ400.rekordbox.fxSlot;
    if (!engine.getValue(slot, "loaded")) {
        return;
    }
    // Parameter 1 is the beat length for the tempo-synced effects; for the
    // others it's their main character knob, so halving/doubling still does
    // something sensible. Mixxx clamps to the parameter's range.
    engine.setValue(slot, "parameter1", engine.getValue(slot, "parameter1") * factor);
};

PioneerDDJ400.beatFxLeftPressed = function(_channel, _control, value) {
    if (value) {
        PioneerDDJ400.changeBeatFxLength(0.5);
    }
};

PioneerDDJ400.beatFxRightPressed = function(_channel, _control, value) {
    if (value) {
        PioneerDDJ400.changeBeatFxLength(2);
    }
};

//
// SHIFT + channel CUE: tap tempo (stock: toggle quantize, which now starts on)
//

PioneerDDJ400.toggleQuantize = function(_channel, _control, value, _status, group) {
    if (value) {
        engine.setValue(group, "tempo_tap", 1);
    }
};

//
// SHIFT + BEAT SYNC tempo ranges: Rekordbox's ±6/10/16%/WIDE (stock ends at
// 25%). WIDE is Mixxx's widest range, ±90%.
//

PioneerDDJ400.tempoRanges = [0.06, 0.10, 0.16, 0.90];
