#!/usr/bin/env python3
"""ElevenLabs sound pipeline for PARTIAL PRESSURE.

The API key never enters the project: it is read from $ELEVENLABS_API_KEY or from the file named by
$ELEVENLABS_KEY_FILE (default ~/.config/partial-pressure/elevenlabs.key, mode 600). It is never printed.

  tools/elevenlabs.py quota                          credits used / left
  tools/elevenlabs.py voices [search]                premade voices (id, name, labels)
  tools/elevenlabs.py sfx  tools/audio/sfx.json [--only a,b] [--force]
  tools/elevenlabs.py tts  tools/audio/voice.json [--only a,b] [--force]
  tools/elevenlabs.py music tools/audio/music.json [--only a,b] [--force]
  tools/elevenlabs.py check                          loudness/length/silence report of assets/audio

Raw downloads are cached in assets/audio_src/ (ignored by Godot), so re-running only fetches what is missing.
Finished files go to assets/audio/<id>.ogg, <id>_v2.ogg ... (Sfx picks variants at random), voice/ and music/ below it.
"""
import json, os, subprocess, sys, time, urllib.request, urllib.error, re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "audio_src")
OUT = os.environ.get("PP_AUDIO_OUT") or os.path.join(ROOT, "assets", "audio")   # stage elsewhere while the engine is in use
API = "https://api.elevenlabs.io"

# Integrated loudness targets (LUFS) by kind: quiet beds, clear one-shots, UI under the world.
TARGET = {"ui": -24.0, "oneshot": -18.0, "loop": -22.0, "bed": -26.0, "big": -16.0, "voice": -19.0, "music": -23.0}


def key() -> str:
    k = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    if not k:
        p = os.path.expanduser(os.environ.get("ELEVENLABS_KEY_FILE", "~/.config/partial-pressure/elevenlabs.key"))
        if os.path.exists(p):
            k = open(p).read().strip()
    if not k:
        sys.exit("No ElevenLabs key: set ELEVENLABS_API_KEY or write it to ~/.config/partial-pressure/elevenlabs.key")
    return k


def call(method: str, path: str, body=None, query: str = "", tries: int = 4) -> tuple[bytes, dict]:
    url = API + path + (("?" + query) if query else "")
    data = json.dumps(body).encode() if body is not None else None
    for i in range(tries):
        req = urllib.request.Request(url, data=data, method=method, headers={"xi-api-key": key(), "Content-Type": "application/json", "Accept": "*/*"})
        try:
            with urllib.request.urlopen(req, timeout=180) as r:
                return r.read(), dict(r.headers)
        except urllib.error.HTTPError as e:
            msg = e.read().decode("utf-8", "replace")[:400]
            if e.code in (429, 500, 502, 503, 504) and i < tries - 1:
                time.sleep(4 * (i + 1)); continue
            raise SystemExit(f"HTTP {e.code} on {path}: {msg}")
        except urllib.error.URLError as e:
            if i < tries - 1:
                time.sleep(4 * (i + 1)); continue
            raise SystemExit(f"network error on {path}: {e}")
    raise SystemExit("unreachable")


def ff(*args: str) -> str:
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostdin", "-y", *args], capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit("ffmpeg failed: " + r.stderr[-600:])
    return r.stderr


def loudness(path: str) -> dict:
    err = subprocess.run(["ffmpeg", "-hide_banner", "-nostdin", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr
    i = re.findall(r"I:\s+(-?[\d.]+|-inf) LUFS", err); pk = re.findall(r"Peak:\s+(-?[\d.]+|-inf) dBFS", err)
    dur = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path], capture_output=True, text=True).stdout.strip()
    f = lambda v: -99.0 if v in ("-inf", "") else float(v)
    out = {"lufs": f(i[-1]) if i else -99.0, "peak": f(pk[-1]) if pk else -99.0, "dur": float(dur or 0)}
    if out["lufs"] < -60.0:
        # Clips shorter than a 400 ms gating block have no integrated loudness: use RMS of the sound itself instead.
        st = subprocess.run(["ffmpeg", "-hide_banner", "-nostdin", "-i", path, "-af", "astats=measure_overall=RMS_level+Peak_level:measure_perchannel=none", "-f", "null", "-"], capture_output=True, text=True).stderr
        rms = re.findall(r"RMS level dB:\s+(-?[\d.]+|-inf)", st)
        if rms and rms[-1] != "-inf": out["lufs"] = float(rms[-1]) - 1.0
    return out


def finish(raw: str, dest: str, kind: str, loop: bool, extra_filter: str = "", trim: bool = True) -> dict:
    """Trim silence (one-shots), apply a static gain to the kind's loudness target (static so loops stay seamless),
    limit peaks, encode Ogg Vorbis."""
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    pre = []
    if trim and not loop:
        pre.append("silenceremove=start_periods=1:start_threshold=-55dB:start_silence=0.01")
        pre.append("areverse,silenceremove=start_periods=1:start_threshold=-60dB:start_silence=0.05,areverse")
    if extra_filter:
        pre.append(extra_filter)
    chain = ",".join(pre) if pre else "anull"
    tmp = os.path.join(SRC, f"tmp_{os.getpid()}_{os.path.basename(dest)}.wav")   # outside the imported folder
    ff("-i", raw, "-af", chain, "-ar", "44100", tmp)
    m = loudness(tmp)
    gain = TARGET.get(kind, -18.0) - m["lufs"] if m["lufs"] > -70 else 0.0
    gain = max(-30.0, min(24.0, gain))
    ff("-i", tmp, "-af", f"volume={gain:.2f}dB,alimiter=limit=0.89:level=false", "-c:a", "libvorbis", "-q:a", "6", dest)
    os.remove(tmp)
    m2 = loudness(dest)
    return {"gain": round(gain, 1), **{k: round(v, 2) for k, v in m2.items()}}


def manifest(path: str) -> list:
    d = json.load(open(path))
    return d["items"] if isinstance(d, dict) else d


def pick(items: list, argv: list) -> list:
    if "--only" in argv:
        want = set(argv[argv.index("--only") + 1].split(","))
        items = [e for e in items if e["id"] in want]
    return items


def out_name(base_dir: str, id_: str, n: int) -> str:
    return os.path.join(base_dir, (id_ if n == 0 else f"{id_}_v{n + 1}") + ".ogg")


def cmd_sfx(argv: list) -> None:
    force = "--force" in argv
    for e in pick(manifest(argv[0]), argv):
        loop = bool(e.get("loop", False)); kind = e.get("kind", "loop" if loop else "oneshot")
        n = int(e.get("variants", 1))
        for v in range(n):
            raw = os.path.join(SRC, "sfx", f"{e['id']}__{v}.mp3")
            if force or not os.path.exists(raw):
                body = {"text": e["text"], "model_id": e.get("model", "eleven_text_to_sound_v3"), "prompt_influence": e.get("influence", 0.45), "loop": loop}
                if e.get("duration"): body["duration_seconds"] = max(0.5, min(30.0, float(e["duration"])))
                audio, _ = call("POST", "/v1/sound-generation", body, "output_format=mp3_44100_128")
                os.makedirs(os.path.dirname(raw), exist_ok=True); open(raw, "wb").write(audio)
            r = finish(raw, out_name(OUT, e["id"], v), kind, loop, e.get("filter", ""), e.get("trim", True))
            print(f"{e['id']}#{v + 1}: {r}", flush=True)


def cmd_tts(argv: list) -> None:
    force = "--force" in argv
    d = json.load(open(argv[0]))
    voices = d.get("voices", {})
    radio = d.get("radio_filter", "highpass=f=300,lowpass=f=3400,acompressor=threshold=-22dB:ratio=5:attack=4:release=90,asoftclip=type=tanh:param=1.3")
    for e in pick(d["items"], argv):
        v = voices[e.get("voice", "radio")]
        raw = os.path.join(SRC, "voice", f"{e['id']}.mp3")
        if force or not os.path.exists(raw):
            body = {"text": e["text"], "model_id": v.get("model", "eleven_multilingual_v2"),
                    "voice_settings": {"stability": v.get("stability", 0.55), "similarity_boost": v.get("similarity", 0.75), "style": v.get("style", 0.1), "speed": v.get("speed", 0.95)}}
            if "seed" in v: body["seed"] = v["seed"]
            audio, _ = call("POST", f"/v1/text-to-speech/{v['id']}", body, "output_format=mp3_44100_128")
            os.makedirs(os.path.dirname(raw), exist_ok=True); open(raw, "wb").write(audio)
        r = finish(raw, os.path.join(OUT, "voice", e["id"] + ".ogg"), "voice", False, e.get("filter", radio if e.get("radio", True) else ""))
        print(f"{e['id']}: {r}", flush=True)


def cmd_music(argv: list) -> None:
    force = "--force" in argv
    for e in pick(manifest(argv[0]), argv):
        raw = os.path.join(SRC, "music", f"{e['id']}.mp3")
        if force or not os.path.exists(raw):
            body = {"prompt": e["prompt"], "music_length_ms": int(e.get("ms", 60000)), "model_id": e.get("model", "music_v2_5"), "force_instrumental": e.get("instrumental", True)}
            audio, _ = call("POST", "/v1/music", body)
            os.makedirs(os.path.dirname(raw), exist_ok=True); open(raw, "wb").write(audio)
        r = finish(raw, os.path.join(OUT, "music", e["id"] + ".ogg"), "music", bool(e.get("loop", False)), e.get("filter", ""), False)
        print(f"{e['id']}: {r}", flush=True)


def cmd_quota(_argv: list) -> None:
    b, _ = call("GET", "/v1/user/subscription")
    d = json.loads(b)
    left = d["character_limit"] - d["character_count"]
    reset = d.get("next_character_count_reset_unix")
    print(f"tier {d.get('tier')} status {d.get('status')}: used {d['character_count']} of {d['character_limit']} credits, {left} left"
          + (f", resets {time.strftime('%Y-%m-%d', time.localtime(reset))}" if reset else ""))


def cmd_voices(argv: list) -> None:
    q = "page_size=100&category=premade" + (f"&search={urllib.request.quote(argv[0])}" if argv else "")
    b, _ = call("GET", "/v2/voices", query=q)
    for v in json.loads(b).get("voices", []):
        print(v["voice_id"], "|", v["name"], "|", json.dumps(v.get("labels", {})), "|", (v.get("description") or "")[:80])


def cmd_check(_argv: list) -> None:
    for root, _, files in os.walk(OUT):
        for f in sorted(files):
            if f.endswith(".ogg"):
                m = loudness(os.path.join(root, f))
                flag = "  SILENT?" if m["lufs"] < -50 else ("  HOT" if m["peak"] > -0.5 else "")
                print(f"{os.path.relpath(os.path.join(root, f), OUT):40s} {m['dur']:6.2f}s {m['lufs']:7.1f} LUFS peak {m['peak']:6.1f}{flag}")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print(__doc__); sys.exit(2)
    os.makedirs(SRC, exist_ok=True)
    {"sfx": cmd_sfx, "tts": cmd_tts, "music": cmd_music, "quota": cmd_quota, "voices": cmd_voices, "check": cmd_check}[sys.argv[1]](sys.argv[2:])
