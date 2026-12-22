#!/usr/bin/env python3
"""Moves staged sounds into assets/audio at the loudness of the sound each one replaces.
The game's volumes were tuned against the original set (git commit 4ee8c4c), so matching it keeps the mix."""
import os, re, subprocess, sys, tempfile
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); sys.path.insert(0, os.path.join(ROOT, "tools"))
import elevenlabs as E
ST = os.path.join(ROOT, "assets", "audio_src", "staged"); DST = os.path.join(ROOT, "assets", "audio"); BASE = "4ee8c4c"
only = set(sys.argv[1:])               # sound ids; none = everything staged
tmp = tempfile.mkdtemp()
for r, _, fs in os.walk(ST):
    for f in sorted(fs):
        if not f.endswith(".ogg"): continue
        if only and re.sub(r"_v[0-9]+", "", f[:-4]) not in only: continue
        src = os.path.join(r, f); rel = os.path.relpath(src, ST); gain = 0.0
        old = subprocess.run(["git", "-C", ROOT, "show", f"{BASE}:assets/audio/{re.sub(r'_v[0-9]+', '', rel)}"], capture_output=True)
        now = E.loudness(src)
        if old.returncode == 0:
            o = os.path.join(tmp, "o.ogg"); open(o, "wb").write(old.stdout); was = E.loudness(o)
            gain = max(-24.0, min(14.0, was["lufs"] - now["lufs"]))
        out = os.path.join(tmp, "n.ogg"); final = os.path.join(DST, rel); os.makedirs(os.path.dirname(final), exist_ok=True)
        E.ff("-i", src, "-af", f"volume={gain:.2f}dB,alimiter=limit=0.84:level=false", "-c:a", "libvorbis", "-q:a", "6", out)
        part = final + ".part"; subprocess.run(["cp", out, part], check=True); os.replace(part, final)
        print(f"{rel}: {now['lufs']:.1f} {gain:+.1f} dB")
