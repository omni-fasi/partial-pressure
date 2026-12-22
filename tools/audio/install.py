#!/usr/bin/env python3
"""Moves staged sounds into assets/audio at the loudness of the sound each one replaces.
The game's volumes were tuned against the original set (git commit 4ee8c4c), so matching it keeps the mix."""
import os, re, subprocess, sys, tempfile
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); sys.path.insert(0, os.path.join(ROOT, "tools"))
import elevenlabs as E
ST = os.path.join(ROOT, "assets", "audio_src", "staged"); DST = os.path.join(ROOT, "assets", "audio"); BASE = "4ee8c4c"
# Sounds made after that set have no older version: their level (LUFS) is chosen to sit with their neighbours
# (machine loops -26 like the other hums, put-down and fitting sounds near "build", boat near "hatch").
LEVELS = {**{f"fit_{t}": -19.0 for t in ("motor", "gearbox", "propeller", "pump", "board", "cells", "rotor", "gauges")},
    "frame_down": -19.0, "casing_shut": -18.0, "part_out": -21.0, "unbolt": -22.0, "stow": -21.0, "boat_start": -20.0, "thruster_cough": -21.0,
    "trial_ok": -21.0, "trial_bad": -21.0, "scooter_loop": -25.0, "rov_loop": -26.0, "tape_loop": -28.0, "mast_loop": -27.0, "fab_loop": -26.0,
    "lift_fill": -25.0, "detector_tick": -26.0, "reel_click": -25.0}
only = set(sys.argv[1:])               # sound ids; none = everything staged
tmp = tempfile.mkdtemp()
for r, _, fs in os.walk(ST):
    for f in sorted(fs):
        if not f.endswith(".ogg"): continue
        if only and re.sub(r"_v[0-9]+", "", f[:-4]) not in only: continue
        src = os.path.join(r, f); rel = os.path.relpath(src, ST); gain = 0.0
        base = re.sub(r"_v[0-9]+", "", rel)[:-4]
        now = E.loudness(src)
        old = None if base in LEVELS else subprocess.run(["git", "-C", ROOT, "show", f"{BASE}:assets/audio/{base}.ogg"], capture_output=True)
        if old is None:
            gain = max(-24.0, min(14.0, LEVELS[base] - now["lufs"]))
        elif old.returncode == 0:
            o = os.path.join(tmp, "o.ogg"); open(o, "wb").write(old.stdout); was = E.loudness(o)
            gain = max(-24.0, min(14.0, was["lufs"] - now["lufs"]))
        out = os.path.join(tmp, "n.ogg"); final = os.path.join(DST, rel); os.makedirs(os.path.dirname(final), exist_ok=True)
        E.ff("-i", src, "-af", f"volume={gain:.2f}dB,alimiter=limit=0.84:level=false", "-c:a", "libvorbis", "-q:a", "6", out)
        part = final + ".part"; subprocess.run(["cp", out, part], check=True); os.replace(part, final)
        print(f"{rel}: {now['lufs']:.1f} {gain:+.1f} dB")
