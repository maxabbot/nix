"""Write home/max/mixxx.nix's declared settings into Mixxx's own files.

Usage: apply-settings.py <settings.json>

Mixxx rewrites mixxx.cfg, effects.xml and soundconfig.xml when it quits, so
these are patched in place on activation rather than symlinked; every key not
named here stays Mixxx's. Nothing is touched while Mixxx is running (its exit
would write the old values back), and nothing is created before Mixxx's own
first run has made ~/.mixxx — a hand-made mixxx.cfg without Mixxx's version
key would be taken for a 1.x config and "upgraded".
"""

import json
import os
import re
import sys
from xml.sax.saxutils import escape


def mixxx_running():
    for pid in filter(str.isdigit, os.listdir("/proc")):
        try:
            with open(f"/proc/{pid}/comm") as f:
                # nixpkgs' wrapper runs the binary as .mixxx-wrapped
                if f.read().strip() in ("mixxx", ".mixxx-wrapped"):
                    return True
        except OSError:
            pass
    return False


def write_if_changed(path, text):
    try:
        with open(path) as f:
            if f.read() == text:
                return False
    except FileNotFoundError:
        pass
    with open(path, "w") as f:
        f.write(text)
    return True


def set_cfg_key(text, section, key, value):
    """mixxx.cfg: `[Section]` headers, then `Key Value` lines, blank-separated."""
    header = f"[{section}]\n"
    line = f"{key} {value}\n"
    start = text.find(header)
    if start == -1:
        return text.rstrip("\n") + f"\n\n{header}{line}"
    body_start = start + len(header)
    nxt = text.find("\n[", body_start)
    body_end = len(text) if nxt == -1 else nxt + 1
    body = text[body_start:body_end]
    pattern = re.compile(rf"^{re.escape(key)} .*\n?", re.M)
    if pattern.search(body):
        body = pattern.sub(line, body, count=1)
    else:
        body = line + body
    return text[:body_start] + body + text[body_end:]


def effect_list(tag, ids):
    if not ids:
        return f"<{tag}/>"
    items = "".join(
        f"  <Effect>\n   <Id>{escape(i)}</Id>\n   <BackendType>Built-In</BackendType>\n  </Effect>\n"
        for i in ids
    )
    return f"<{tag}>\n{items} </{tag}>"


def set_effect_list(text, tag, ids):
    pattern = re.compile(rf"<{tag}>.*?</{tag}>|<{tag}/>", re.S)
    if not pattern.search(text):
        raise SystemExit(f"mixxx: no <{tag}> in effects.xml — format changed?")
    return pattern.sub(lambda _: effect_list(tag, ids), text, count=1)


def sound_config(s):
    outputs = "".join(
        f'  <output channel="{o["channel"]}" channel_count="2" index="0" type="{o["type"]}"/>\n'
        for o in s["outputs"]
    )
    return (
        "<!DOCTYPE SoundManagerConfig>\n"
        f'<SoundManagerConfig api="{escape(s["api"])}" deck_count="4" force_network_clock="0"'
        f' latency="{s["latency"]}" samplerate="{s["samplerate"]}" sync_buffers="2">\n'
        f' <SoundDevice name="{escape(s["device"])}">\n'
        f"{outputs}"
        " </SoundDevice>\n"
        "</SoundManagerConfig>\n"
    )


def main():
    with open(sys.argv[1]) as f:
        settings = json.load(f)
    home = os.path.expanduser("~/.mixxx")
    cfg_path = os.path.join(home, "mixxx.cfg")

    if not os.path.exists(cfg_path):
        print("mixxx: no ~/.mixxx/mixxx.cfg yet — open and quit Mixxx once, then rebuild")
        return
    if mixxx_running():
        print("mixxx: running, settings not applied — quit Mixxx, then rebuild")
        return

    changed = []

    with open(cfg_path) as f:
        cfg = f.read()
    for section, keys in settings["cfg"].items():
        for key, value in keys.items():
            cfg = set_cfg_key(cfg, section, key, value)
    if write_if_changed(cfg_path, cfg):
        changed.append("mixxx.cfg")

    fx_path = os.path.join(home, "effects.xml")
    if os.path.exists(fx_path):
        with open(fx_path) as f:
            fx = f.read()
        visible = settings["visibleEffects"]
        hidden = [i for i in settings["allEffects"] if i not in visible]
        fx = set_effect_list(fx, "VisibleEffects", visible)
        fx = set_effect_list(fx, "HiddenEffects", hidden)
        if write_if_changed(fx_path, fx):
            changed.append("effects.xml")

    # Only replace a sound setup that doesn't use the controller at all (e.g.
    # Mixxx's first-run default), so a latency or output tweak made in
    # Preferences survives.
    snd = settings["sound"]
    snd_path = os.path.join(home, "soundconfig.xml")
    try:
        with open(snd_path) as f:
            current = f.read()
    except FileNotFoundError:
        current = ""
    if f'name="{snd["device"]}"' not in current:
        write_if_changed(snd_path, sound_config(snd))
        changed.append("soundconfig.xml")

    if changed:
        print("mixxx: updated " + ", ".join(changed))


main()
