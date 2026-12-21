#!/usr/bin/env python3
"""Synthesises every sound of PARTIAL PRESSURE into assets/audio/*.ogg (44.1 kHz mono, numpy + ffmpeg only).

    python3 tools/make_audio.py              build everything, then verify numerically (writes tools/audio_report.txt)
    python3 tools/make_audio.py ui_click ... only these ids (plus verification of them)

Method: filtered noise (FFT shaping), resonant modes for metal, stick-slip pulse trains for creaks, rising-sine bubble
chirps, granular clicks, slow beating drones, and convolution with synthetic underwater impulse responses.
Loops are periodic by construction (circular FFT filters, integer-cycle oscillators, wrapped event placement), so the seam
is continuous before encoding; the verifier re-decodes the .ogg and measures the seam again.
"""
import os, sys, zlib, subprocess, time
import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
REG = {}        # id -> dict(fn, peak, loop, cent, variants)
rng = np.random.default_rng(1)


def snd(id_, peak=-6.0, loop=False, cent=(50, 8000), variants=1):
    def deco(fn):
        REG[id_] = dict(fn=fn, peak=peak, loop=loop, cent=cent, variants=variants)
        return fn
    return deco


# ----------------------------------------------------------------------------- building blocks
def grid(sec): return np.arange(int(sec * SR)) / SR
def noise(n): return rng.standard_normal(n)
def expd(t, tau): return np.exp(-t / tau)


def _fil(x, fn):
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    return np.fft.irfft(np.fft.rfft(x) * fn(f), len(x))


def lp(x, fc, order=2): return _fil(x, lambda f: 1.0 / np.sqrt(1.0 + (f / fc) ** (2 * order)))
def hp(x, fc, order=2):
    return _fil(x, lambda f: np.sqrt((f / fc) ** (2 * order) / (1.0 + (f / fc) ** (2 * order))))
def bp(x, lo, hi, order=2): return hp(lp(x, hi, order), lo, order)


def reso(x, fc, q):
    """Resonant peak (formant / body mode) with unit gain at fc."""
    return _fil(x, lambda f: 1.0 / np.sqrt(1.0 + (q * (f / fc - fc / np.maximum(f, 1e-3))) ** 2))


def tv_lp(x, fc):
    """Low-pass with a cutoff that changes over time (array fc), by blending fixed filters."""
    cs = np.geomspace(max(40.0, fc.min() * 0.9), min(20000.0, fc.max() * 1.1), 6)
    ys = np.stack([lp(x, c) for c in cs])
    pos = np.clip((np.log(np.clip(fc, cs[0], cs[-1])) - np.log(cs[0])) / (np.log(cs[-1]) - np.log(cs[0])) * 5, 0, 4.9999)
    i = pos.astype(int); w = pos - i; k = np.arange(len(x))
    return ys[i, k] * (1 - w) + ys[i + 1, k] * w


def lfo(n, rate):
    """Smooth random control signal, zero mean, unit std, circular."""
    x = lp(noise(n), rate, 2); return x / (x.std() + 1e-12)


def plfo(n, L, ks, amps=None):
    """Periodic control signal: sines with integer cycles per loop."""
    t = np.arange(n) / n; y = np.zeros(n)
    for j, k in enumerate(ks):
        y += (1.0 if amps is None else amps[j]) * np.sin(2 * np.pi * (k * t + rng.random()))
    return y / (np.abs(y).max() + 1e-12)


def swell(n, a, r, sr=SR):
    t = np.arange(n) / sr; T = n / sr
    ea = np.clip(t / max(a, 1e-4), 0, 1); er = np.clip((T - t) / max(r, 1e-4), 0, 1)
    return (ea * ea * (3 - 2 * ea)) * (er * er * (3 - 2 * er))


def ring(t, f, tau, ph=0.0): return np.sin(2 * np.pi * f * t + ph) * np.exp(-t / tau)


PLATE = [1.0, 2.76, 5.40, 8.93, 13.34, 18.64]   # free-bar mode ratios: metal that is not a bell


def clang(t, base, tau, amps=None, nm=6, spread=0.0):
    y = np.zeros_like(t)
    for i in range(nm):
        a = (0.7 ** i) if amps is None else amps[i]
        f = base * PLATE[i] * (1 + spread * (rng.random() - 0.5))
        y += a * ring(t, f, tau / (1 + 0.8 * i), rng.random() * 6.28)
    return y


def place(buf, chunk, pos, wrap=False):
    n = len(buf); m = len(chunk)
    if wrap:
        buf[(pos + np.arange(m)) % n] += chunk
    else:
        e = min(n, pos + m)
        if e > pos: buf[pos:e] += chunk[:e - pos]


def bubble(f0, amp=1.0):
    """Rising sine burst: the pitch of a bubble climbs as it pinches off and rings down."""
    tau = 0.0035 + 1.4 / f0; dur = 5 * tau; t = np.arange(int(dur * SR)) / SR
    ph = 2 * np.pi * f0 * (t + 0.5 * 2.0 * t * t / dur)
    return amp * np.sin(ph) * np.exp(-t / tau) * np.minimum(1.0, t / 0.0006)


def bubbles(n, rate, fmin=350, fmax=3200, amp=(0.2, 1.0), wrap=False, env=None, lowbias=2.0):
    """Granular bubble cloud: Poisson-ish onsets, small bubbles are quiet and high, big ones loud and low."""
    y = np.zeros(n); k = max(1, int(rate * n / SR))
    for pos in rng.integers(0, n, k):
        u = rng.random() ** lowbias
        f = fmin * (fmax / fmin) ** u
        a = rng.uniform(*amp) * (fmin / f) ** 0.3
        if env is not None: a *= env[pos]
        place(y, bubble(f, a), int(pos), wrap)
    return y


def clicks(n, rate, wrap=True, lo=2000, hi=7000, tau=0.0008):
    y = np.zeros(n); k = max(1, int(rate * n / SR)); c = np.arange(int(tau * 8 * SR)) / SR
    for pos in rng.integers(0, n, k):
        place(y, rng.uniform(0.2, 1.0) * rng.choice([-1, 1]) * np.exp(-c / tau) * np.sin(2 * np.pi * rng.uniform(lo, hi) * c), int(pos), wrap)
    return y


def ir_water(sec, rt60, bright=3500.0, seed=7, early=6):
    """Synthetic underwater impulse response: decaying noise that darkens with time, a few early reflections."""
    g = np.random.default_rng(seed); n = int(sec * SR); t = np.arange(n) / SR
    x = g.standard_normal(n)
    fc = bright * np.exp(-t / (rt60 * 0.35)) + 180.0
    global rng
    old = rng; rng = g
    x = tv_lp(x, fc); rng = old
    x *= np.exp(-6.9 * t / rt60) * np.minimum(1, t / 0.004)
    for i in range(early):
        p = int(g.uniform(0.004, 0.06) * SR); x[p] += g.uniform(0.5, 1.2) * x.std() * 18 * (1 if g.random() > .3 else -1)
    x /= np.sqrt((x ** 2).sum())
    return x


IR = {}
def room_ir(kind):
    if kind not in IR:
        IR[kind] = {"room": lambda: ir_water(0.45, 0.35, 4000, 11), "sea": lambda: ir_water(2.2, 1.6, 2600, 12),
                    "hall": lambda: ir_water(4.5, 3.4, 1800, 13), "tank": lambda: ir_water(1.0, 0.7, 5000, 14)}[kind]()
    return IR[kind]


def reverb(x, kind="sea", wet=0.4, pre=0.0):
    ir = room_ir(kind); n = len(x) + len(ir) + int(pre * SR); m = 1 << int(np.ceil(np.log2(n)))
    w = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)[:n]
    w = np.concatenate([np.zeros(int(pre * SR)), w])[:n]
    out = np.zeros(n); out[:len(x)] += x * (1 - wet * 0.5)
    out += wet * w * (x.std() / (w.std() + 1e-12)) * 1.0
    return out


def pad(x, sec): return np.concatenate([x, np.zeros(int(sec * SR))])


def voice(n, f0, formants, jit=0.01, sharp=2.0):
    """Glottal pulse train through formant resonators: throat sounds with no sample material."""
    f0 = np.broadcast_to(f0, (n,)).astype(float)
    f0 = f0 * (1 + jit * lfo(n, 30))
    ph = np.cumsum(f0) / SR; fr = ph % 1.0
    src = np.exp(-fr * 6.0 * sharp) - np.exp(-fr * 40.0)
    y = np.zeros(n)
    for f, q, a in formants: y += a * reso(src, f, q)
    return y


# ----------------------------------------------------------------------------- UI (dull, rubber and brass, never beeps)
@snd("ui_click", -10, cent=(500, 3200))
def _(v):
    t = grid(0.14); n = len(t)
    return lp(noise(n) * expd(t, .003), 3200) * 1.0 + 0.5 * ring(t, 620, .02) + 0.2 * ring(t, 1260, .01)

@snd("ui_hover", -14, cent=(800, 4500))
def _(v):
    t = grid(0.06); n = len(t)
    return lp(noise(n) * expd(t, .0015), 5000) * .6 + ring(t, 1500, .008) * .5

@snd("knock", -8, cent=(100, 1400), variants=2)
def _(v):
    """One blow on a steel hull from inside, heard through water: a dull thump over a short ring."""
    t = grid(1.4); n = len(t); f0 = 92.0 * (1.0 + .04 * v)
    y = np.sin(2 * np.pi * f0 * t) * expd(t, .038) * .9
    y += (.35 * ring(t, 431 * (1 + .03 * v), .11) + .18 * ring(t, 1187, .11) + .08 * ring(t, 2240, .08)) * .6
    y += lp(noise(n) * expd(t, .0025), 2500) * .4
    return reverb(pad(y, .4), "tank", .22)

@snd("ui_open", -10, cent=(300, 2400))
def _(v):
    t = grid(0.3); n = len(t); e = swell(n, .09, .2)
    sw = tv_lp(noise(n), 500 + 2500 * (t / t[-1]) ** 1.5) * e
    return sw * 0.8 + 0.5 * ring(t - 0.0, 330, .08) * np.minimum(1, t / .004) + 0.35 * ring(t, 495, .06)

@snd("ui_close", -11, cent=(250, 2000))
def _(v):
    t = grid(0.25); n = len(t); e = swell(n, .02, .2)
    sw = tv_lp(noise(n), 2800 - 2300 * (t / t[-1])) * e
    return sw * 0.7 + 0.5 * ring(t, 260, .07) + 0.3 * ring(t, 390, .05)

@snd("ui_error", -9, cent=(100, 1200))
def _(v):
    t = grid(0.5); y = np.zeros(len(t))
    for i, (f, t0) in enumerate([(190, 0.0), (140, 0.17)]):
        tt = np.clip(t - t0, 0, None); e = (t >= t0) * np.minimum(1, tt / .004)
        y += e * (ring(tt, f, .09) + 0.4 * ring(tt, f * 2.02, .05)
                  + 0.3 * lp(np.sign(np.sin(2 * np.pi * f * 0.5 * tt)), 450) * expd(tt, .1))
    return lp(y, 1400)

@snd("ui_good", -10, cent=(300, 2200))
def _(v):
    t = grid(0.9); y = np.zeros(len(t))
    for f, t0, a in [(392, 0, 1.0), (523, 0.11, 0.8)]:
        tt = np.clip(t - t0, 0, None); e = (t >= t0)
        y += a * e * clang(tt, f, .35, nm=3, amps=[1, .35, .1])
    return reverb(lp(y, 2400), "tank", 0.25)


# ----------------------------------------------------------------------------- player
@snd("breath_in", -9, cent=(400, 3200))
def _(v):
    t = grid(1.4); n = len(t); e = swell(n, .5, .45) ** 1.3
    x = noise(n)
    reg = bp(x, 300, 2400) * e + 0.1 * hp(noise(n), 3500) * e * e   # regulator hiss
    click = np.zeros(n)
    c = ring(grid(.03), 1300, .004); click[:len(c)] = c * 0.8
    return reg * 0.7 + click

@snd("breath_out", -9, cent=(300, 3000))
def _(v):
    t = grid(1.5); n = len(t); e = swell(n, .08, .85) ** 1.2
    y = bp(noise(n), 250, 2200) * e * 0.5
    y += bubbles(n, 55, 300, 1800, (.3, 1.0), env=e) * 0.8
    return y

@snd("breath_fast", -8, cent=(400, 3200))
def _(v):
    t = grid(0.7); n = len(t); e = swell(n, .2, .25) ** 1.1
    return bp(noise(n), 350, 2600) * e + 0.08 * hp(noise(n), 3500) * e

@snd("heartbeat", -10, cent=(45, 250))
def _(v):
    t = grid(1.0); y = np.zeros(len(t))
    for t0, a, f in [(0.0, 1.0, 78), (0.28, 0.7, 66)]:
        tt = np.clip(t - t0, 0, None)
        ph = 2 * np.pi * (f * tt - 40 * 0.04 * (1 - np.exp(-tt / 0.04)))      # pitch drops as the valve slams
        y += a * (t >= t0) * np.sin(ph) * expd(tt, .07) * np.minimum(1, tt / .006)
    return lp(y, 240) + 0.12 * lp(noise(len(t)), 320) * expd(np.clip(t, 0, None), .05)

@snd("swim", -14, cent=(150, 1800), variants=3)
def _(v):
    t = grid(1.1); n = len(t)
    e = swell(n, .25 + .05 * v, .5) ** 1.2
    sw = tv_lp(noise(n), 300 + 1500 * np.sin(np.pi * t / t[-1]) ** 1.3 + 100 * v) * e
    return sw + 0.5 * bubbles(n, 40, 250, 1400, (.2, .6), env=e) + 0.35 * lp(noise(n), 90) * e

@snd("splash", -6, cent=(200, 3000))
def _(v):
    t = grid(1.6); n = len(t)
    burst = tv_lp(noise(n), 6000 * expd(t, .12) + 500) * expd(t, .09)
    thump = np.sin(2 * np.pi * 70 * t * (1 - 0.5 * t)) * expd(t, .08)
    cloud = bubbles(n, 90, 300, 3000, (.3, 1.0), env=expd(t, .45) * np.minimum(1, t / .02))
    return burst * 0.9 + thump * 0.7 + cloud * 0.7

@snd("step_metal", -10, cent=(200, 2500), variants=4)
def _(v):
    t = grid(0.5); n = len(t); b = 1.0 + 0.08 * v
    thump = np.sin(2 * np.pi * 85 * b * t) * expd(t, .035)
    plate = clang(t, 210 * b * (1 + .04 * rng.standard_normal()), .09, amps=[.6, .5, .35, .2, .1, .05])
    scuff = lp(noise(n) * expd(t, .012), 2500)
    return lp(thump * 0.7 + plate * 0.9 + scuff * 0.6, 3500)

@snd("step_sand", -14, cent=(150, 1500), variants=4)
def _(v):
    t = grid(0.4); n = len(t)
    g = np.zeros(n)
    for k in range(rng.integers(20, 40)):
        place(g, rng.uniform(.2, 1) * rng.choice([-1, 1]) * np.exp(-np.arange(80) / 12.), int(rng.uniform(0, .13) * SR))
    return lp(g * 0.5 + noise(n) * expd(t, .04) * 0.3, 1800) + 0.5 * np.sin(2 * np.pi * 70 * t) * expd(t, .03)

@snd("hurt", -8, cent=(150, 1400))
def _(v):
    n = int(0.55 * SR); t = np.arange(n) / SR
    f0 = 135 - 40 * t / t[-1]
    y = voice(n, f0, [(520, 5, 1.0), (1000, 6, 0.6), (2300, 6, 0.2)], jit=.03)
    y += 0.25 * bp(noise(n), 500, 2500)
    y = y * swell(n, .03, .3) ** 0.8
    return lp(y, 2200)   # heard through water

@snd("gasp", -9, cent=(400, 2800))
def _(v):
    n = int(0.65 * SR); t = np.arange(n) / SR; e = swell(n, .22, .25)
    x = noise(n)
    y = reso(x, 700, 2.5) + .7 * reso(x, 1500, 3) + .3 * reso(x, 2600, 3)
    return y * e * (1 + 0.5 * lfo(n, 25).clip(-1, 1)) * 2.5 + 0.05 * hp(x, 3500) * e

@snd("helmet_on", -6, cent=(250, 3000))
def _(v):
    t = grid(1.4); n = len(t); y = np.zeros(n)
    place(y, clang(grid(.6), 330, .14) * 0.9, int(0.04 * SR))           # ring settles on the collar
    for i in range(5):                                                   # bayonet ratchet
        place(y, ring(grid(.04), 1700 + 90 * i, .006) * .6, int((.32 + .055 * i) * SR))
    place(y, np.sin(2 * np.pi * 110 * grid(.3)) * expd(grid(.3), .06) * 0.8, int(.62 * SR))      # lock thump
    h = bp(noise(n), 1200, 7000) * swell(n, .08, .55) * (t > .65)        # seal hiss
    return lp(y + 0.4 * h, 5000)

@snd("helmet_off", -6, cent=(250, 3000))
def _(v):
    t = grid(1.3); n = len(t); y = np.zeros(n)
    h = bp(noise(n), 1000, 6000) * swell(n, .02, .3) * (t < .35) * 0.6
    place(y, np.sin(2 * np.pi * 100 * grid(.25)) * expd(grid(.25), .05) * .7, int(.3 * SR))
    for i in range(5):
        place(y, ring(grid(.04), 1950 - 90 * i, .006) * .6, int((.36 + .05 * i) * SR))
    place(y, clang(grid(.6), 300, .12) * .8, int(.68 * SR))
    return lp(y + h, 5000)


# ----------------------------------------------------------------------------- tools
@snd("cutter_loop", -12, loop=True, cent=(300, 3500))
def _(v):
    L = 2.0; n = int(L * SR); t = np.arange(n) / SR
    jet = bp(noise(n), 1200, 7000) * (0.6 + 0.4 * plfo(n, L, [7, 13, 31]))
    buzz = np.zeros(n)
    for k in range(1, 9): buzz += np.sin(2 * np.pi * 120 * k * t + k) / k
    sput = clicks(n, 90, True, 1500, 6000, .0006)
    return jet * 0.7 + 0.35 * lp(buzz, 1400) * (1 + .3 * plfo(n, L, [4, 9])) + 0.5 * sput + 0.2 * bubbles(n, 25, 400, 2000, wrap=True)

@snd("weld_loop", -13, loop=True, cent=(500, 5000))
def _(v):
    L = 2.0; n = int(L * SR); t = np.arange(n) / SR
    arc = clicks(n, 400, True, 2500, 9000, .0004) * (0.6 + 0.4 * plfo(n, L, [5, 11]))
    fz = hp(noise(n), 3000) * 0.25 * (0.5 + 0.5 * np.abs(plfo(n, L, [17, 29])))
    hum = sum(np.sin(2 * np.pi * 100 * k * t) / k ** 1.3 for k in range(1, 7))
    return lp(arc * 0.5 + fz * .6 + 0.08 * lp(hum, 800) + 0.3 * bubbles(n, 30, 500, 2500, wrap=True), 4500)

@snd("scan", -11, cent=(300, 2500))
def _(v):
    t = grid(1.3); n = len(t); e = swell(n, .45, .6)
    f = 260 + 700 * (t / t[-1]) ** 1.4; ph = 2 * np.pi * np.cumsum(f) / SR
    tone = (np.sin(ph) + 0.3 * np.sin(2 * ph + .7)) * e * (0.75 + 0.25 * np.sin(2 * np.pi * 9 * t))
    air = tv_lp(noise(n), f * 2.5) * e * 0.35
    return reverb(pad(lp(tone * 0.5 + air, 2800), .8), "tank", .3)

@snd("build", -7, cent=(150, 2500))
def _(v):
    t = grid(1.0); n = len(t); y = np.zeros(n)
    thud = np.sin(2 * np.pi * 70 * t * (1 - 0.4 * t)) * expd(t, .09)
    place(y, thud * 1.0, 0)
    place(y, clang(grid(.6), 420, .14, nm=5) * .55, int(.01 * SR))
    for i in range(4): place(y, ring(grid(.04), 1500 + 100 * i, .006) * .45, int((.22 + .07 * i) * SR))
    place(y, lp(noise(2000) * expd(np.arange(2000) / SR, .01), 2500) * .6, 0)
    return reverb(pad(y, .5), "room", .25)

@snd("remove", -8, cent=(150, 2200))
def _(v):
    t = grid(0.9); n = len(t); y = np.zeros(n)
    for i in range(4): place(y, ring(grid(.04), 1700 - 120 * i, .006) * .45, int((.0 + .06 * i) * SR))
    place(y, clang(grid(.6), 250, .14, nm=5) * .6, int(.26 * SR))
    place(y, np.sin(2 * np.pi * 60 * grid(.3) * (1 - .3 * grid(.3))) * expd(grid(.3), .08), int(.26 * SR))
    y += bp(noise(n), 400, 3000) * swell(n, .01, .3) * (t < .3) * .15
    return reverb(pad(y, .5), "room", .25)

@snd("pickup", -12, cent=(500, 4000))
def _(v):
    t = grid(0.4); n = len(t)
    y = clang(t, 880, .09, nm=3, amps=[1, .5, .15]) * .5 + lp(noise(n) * expd(t, .02), 3500) * .4
    return lp(y, 4500)

@snd("craft_done", -8, cent=(200, 2200))
def _(v):
    t = grid(1.5); y = np.zeros(len(t))
    place(y, clang(grid(1.0), 290, .3, nm=4, amps=[1, .5, .2, .1]) * .8, 0)
    place(y, clang(grid(1.0), 435, .35, nm=4, amps=[1, .5, .2, .1]) * .8, int(.17 * SR))
    place(y, ring(grid(.05), 1900, .004) * .7, int(.45 * SR)); place(y, ring(grid(.05), 2400, .004) * .5, int(.47 * SR))
    return reverb(lp(y, 3500), "room", .3)

@snd("flare", -8, cent=(500, 4500))
def _(v):
    t = grid(3.5); n = len(t)
    ign = lp(noise(n) * expd(t, .05), 4000) + 0.8 * np.sin(2 * np.pi * 90 * t) * expd(t, .08)
    burn = tv_lp(noise(n), 5000 - 2000 * t / t[-1]) * (0.5 + 0.5 * np.minimum(1, t / .3)) * swell(n, .05, 1.6) * 0.45
    burn += 0.5 * clicks(n, 220, False, 2500, 8000, .0005) * swell(n, .05, 1.8)
    bub = bubbles(n, 55, 400, 2500, env=swell(n, .1, 1.5))
    return ign + burn + 0.5 * bub

@snd("spear", -7, cent=(100, 1800))
def _(v):
    t = grid(0.8); n = len(t); y = np.zeros(n)
    twang = np.sin(2 * np.pi * 150 * t * (1 + .2 * expd(t, .05))) * expd(t, .12) + .5 * ring(t, 300, .06) + .25 * ring(t, 460, .04)
    thump = np.sin(2 * np.pi * 55 * t) * expd(t, .06)
    whoosh = tv_lp(noise(n), 3000 * expd(t, .12) + 300) * swell(n, .005, .35)
    return lp(twang * .6 + thump * .9 + whoosh * .7, 3500)


# ----------------------------------------------------------------------------- structures
@snd("door", -7, cent=(200, 3000))
def _(v):
    t = grid(1.4); n = len(t); y = np.zeros(n)
    hiss = bp(noise(n), 800, 6000) * swell(n, .02, .22) * (t < .35) * .8
    f = 160 + 120 * np.minimum(1, t / .7); ph = 2 * np.pi * np.cumsum(f) / SR
    servo = (np.sin(ph) + .5 * np.sin(2 * ph + .3 * np.sin(2 * np.pi * 14 * t))) * swell(n, .08, .35) * (t < .8) * .35
    place(y, clang(grid(.6), 200, .12, nm=4) * .9, int(.78 * SR))
    place(y, np.sin(2 * np.pi * 70 * grid(.3)) * expd(grid(.3), .06), int(.78 * SR))
    return reverb(lp(hiss + servo + y, 5000), "room", .2)

@snd("hatch", -6, cent=(150, 2500))
def _(v):
    t = grid(2.2); n = len(t); y = np.zeros(n)
    for i in range(6):
        place(y, ring(grid(.3), 600 + 40 * (i % 2), .012) * .5 + clang(grid(.3), 140, .08, nm=3) * .4, int((.05 + .16 * i) * SR))
    place(y, np.sin(2 * np.pi * 52 * grid(.6) * (1 - .3 * grid(.6))) * expd(grid(.6), .12) * 1.2, int(1.1 * SR))
    place(y, clang(grid(1.0), 120, .3, nm=5) * .8, int(1.1 * SR))
    hiss = bp(noise(n), 500, 4500) * swell(n, .05, .5) * (t > 1.15) * (t < 1.9) * .5
    return reverb(lp(y + hiss, 4500), "room", .35)

def _creak(n_sec, f_lo, f_hi, res, depth, seed_off=0, rate=(9, 24), sub=70.0):
    n = int(n_sec * SR); t = np.arange(n) / SR
    r = rate[0] + (rate[1] - rate[0]) * (0.5 + 0.5 * np.sin(2 * np.pi * rng.uniform(.15, .4) * t + rng.random() * 6)) + 2 * lfo(n, 6)
    ph = np.cumsum(np.clip(r, 3, None)) / SR; fr = ph % 1.0
    teeth = np.exp(-fr * 7.0) * (1 + .5 * lfo(n, 40))                # stick-slip: sharp release each tooth
    y = np.zeros(n)
    for f, q, a in res: y += a * reso(teeth - teeth.mean(), f, q)
    fm = np.sin(2 * np.pi * np.cumsum(sub * (1 + .25 * lfo(n, 2))) / SR + depth * np.sin(2 * np.pi * np.cumsum(sub * 2.7 + 15 * lfo(n, 3)) / SR))
    y = y / (y.std() + 1e-9) * 0.5 + 0.45 * fm
    return y * swell(n, n_sec * .3, n_sec * .4) * (1 + .3 * lfo(n, 5))

@snd("creak_1", -8, cent=(70, 800), variants=2)
def _(v):
    y = _creak(2.4 + .3 * v, 0, 0, [(170 + 30 * v, 8, 1), (410, 10, .7), (880, 12, .3)], 1.5, sub=60 + 10 * v)
    return reverb(lp(pad(y, .8), 1800), "sea", .35)

@snd("creak_2", -8, cent=(70, 800), variants=2)
def _(v):
    y = _creak(3.1, 0, 0, [(120 + 20 * v, 10, 1), (330, 10, .8), (650, 12, .4), (1300, 14, .15)], 2.2, rate=(6, 17), sub=48 + 8 * v)
    return reverb(lp(pad(y, .8), 1500), "sea", .35)

@snd("creak_3", -8, cent=(70, 900), variants=2)
def _(v):
    y = _creak(1.7, 0, 0, [(260 + 40 * v, 9, 1), (540, 10, .8), (1050, 12, .4)], 1.0, rate=(14, 33), sub=85 + 10 * v)
    return reverb(lp(pad(y, .6), 2000), "sea", .3)

@snd("creak_big", -4, cent=(40, 700))
def _(v):
    sec = 6.0; n = int(sec * SR); t = np.arange(n) / SR
    g = _creak(sec, 0, 0, [(80, 12, 1), (190, 10, .9), (410, 12, .6), (780, 14, .3)], 2.5, rate=(4, 13), sub=34)
    rumble = lp(noise(n), 90) * (0.4 + 0.6 * np.abs(lfo(n, 1.2)).clip(0, 2) / 2)
    y = g + 1.3 * rumble / rumble.std() * 0.15
    # metal ringing as the plate lets go
    for tp in (1.4, 2.7, 4.0):
        place(y, clang(grid(1.4), rng.uniform(150, 260), .5, nm=4) * .45 * rng.uniform(.5, 1), int(tp * SR))
    return reverb(lp(pad(y, 3.0), 1400), "hall", .45)

@snd("breach", -4, cent=(250, 3500))
def _(v):
    t = grid(3.2); n = len(t); y = np.zeros(n)
    crack = lp(noise(n) * expd(t, .012), 6000) * 1.2 + clang(t, 240, .1, nm=5) * .8
    jet = tv_lp(noise(n), 700 + 3500 * (1 - expd(t, .5))) * np.minimum(1, t / .15) * swell(n, .1, 1.3) * .7
    bub = bubbles(n, 120, 300, 3000, env=swell(n, .1, 1.5))
    thump = np.sin(2 * np.pi * 60 * t) * expd(t, .12) * .9
    return reverb(pad(crack + jet + .6 * bub + thump, 1.2), "room", .25)

@snd("rupture", -2, cent=(60, 2200))
def _(v):
    t = grid(5.0); n = len(t); y = np.zeros(n)
    boom = np.sin(2 * np.pi * (28 * t + 60 * .08 * (1 - np.exp(-t / .08)))) * expd(t, .35) * 1.5
    boom += lp(noise(n), 200) * expd(t, .5) * 1.2
    tear = bp(noise(n), 300, 4000) * (0.5 + 0.5 * np.abs(lfo(n, 30)).clip(0, 2) / 2) * expd(t, .5) * np.minimum(1, t / .002) * .9
    tear += clang(t, 160, .3, nm=5) * expd(t, .4) * .5
    roar = tv_lp(noise(n), 2500 * expd(t, 1.6) + 300) * swell(n, .2, 3.5) * .9
    return reverb(pad(boom + tear + roar + .6 * bubbles(n, 150, 200, 2000, env=swell(n, .1, 3.5)), 2.0), "hall", .35)

@snd("water_rush", -7, loop=True, cent=(150, 2200))
def _(v):
    L = 3.5; n = int(L * SR); t = np.arange(n) / SR
    base = tv_lp(noise(n), 900 + 700 * plfo(n, L, [2, 3, 7]))
    slosh = lp(noise(n), 150) * (1 + .5 * plfo(n, L, [1, 2, 5]))
    foam = bp(noise(n), 1500, 6000) * (0.3 + 0.2 * np.abs(plfo(n, L, [6, 11])))
    return base * .8 + slosh * 1.0 + foam * .35 + 0.5 * bubbles(n, 90, 300, 2500, wrap=True)

@snd("drip", -14, cent=(500, 3500), variants=3)
def _(v):
    t = grid(0.9); n = len(t); f0 = [820, 1050, 690][v]
    y = bubble(f0, 1.0); y = np.concatenate([y, np.zeros(n - len(y))])
    tail = ring(t, f0 * 2.1, .015) * .12
    return reverb(pad(y + tail, .5), "tank", .45)

@snd("valve", -8, cent=(200, 3000))
def _(v):
    t = grid(1.0); n = len(t); y = np.zeros(n)
    for i in range(5): place(y, ring(np.arange(1500) / SR, 700 + 30 * i, .01) * .6 + lp(noise(1500) * expd(np.arange(1500) / SR, .004), 3000) * .5, int((.02 + .07 * i) * SR))
    place(y, clang(grid(.4), 180, .1, nm=4) * .7, int(.4 * SR))
    h = bp(noise(n), 1000, 6500) * swell(n, .02, .35) * (t > .4) * (t < .85) * .6
    return reverb(lp(y + h, 5500), "room", .2)

@snd("relay", -9, cent=(500, 4000))
def _(v):
    t = grid(0.25); y = np.zeros(len(t))
    place(y, ring(np.arange(900) / SR, 1900, .004) + 0.4 * lp(noise(900) * expd(np.arange(900) / SR, .002), 4000), 0)
    place(y, 0.7 * ring(grid(.06), 1350, .006) + 0.3 * ring(grid(.06), 2700, .003), int(.03 * SR))
    return lp(y, 5000)


# ----------------------------------------------------------------------------- machine loops (all periodic)
def _pt(L, f): return np.round(f * L) / L        # snap to an integer number of cycles per loop

@snd("hum_power", -14, loop=True, cent=(80, 450))
def _(v):
    L = 4.0; n = int(L * SR); t = np.arange(n) / SR; y = np.zeros(n)
    for k, a in [(1, .6), (2, 1.0), (3, .6), (4, .3), (6, .15)]:
        y += a * np.sin(2 * np.pi * _pt(L, 50 * k) * t + k) * (1 + .15 * np.sin(2 * np.pi * _pt(L, .5) * t + k))
        y += a * .5 * np.sin(2 * np.pi * _pt(L, 50 * k + .25 * k) * t)            # detuned partner beats slowly
    return lp(y + .08 * lp(noise(n), 400), 700)

@snd("hum_pump", -12, loop=True, cent=(60, 700))
def _(v):
    L = 4.0; n = int(L * SR); t = np.arange(n) / SR
    stroke = 0.65 + 0.35 * np.sin(2 * np.pi * _pt(L, 3) * t)
    motor = .6 * np.sin(2 * np.pi * _pt(L, 29.5) * t) + np.sin(2 * np.pi * _pt(L, 59) * t + 1) + .8 * np.sin(2 * np.pi * _pt(L, 118) * t) + .4 * np.sin(2 * np.pi * _pt(L, 177) * t)
    gurgle = bp(noise(n), 120, 900) * (.4 + .6 * np.abs(plfo(n, L, [3, 6, 10])))
    return (motor * .8 * stroke + gurgle * .5 + .15 * bubbles(n, 15, 300, 900, wrap=True))

@snd("hum_fan", -14, loop=True, cent=(150, 1500))
def _(v):
    L = 4.0; n = int(L * SR); t = np.arange(n) / SR
    blade = (1 + .6 * np.sin(2 * np.pi * _pt(L, 48) * t)) * bp(noise(n), 200, 2200)
    tone = np.sin(2 * np.pi * _pt(L, 96) * t) * .4 + np.sin(2 * np.pi * _pt(L, 960) * t) * .03 * (1 + np.sin(2 * np.pi * _pt(L, 2) * t))
    return blade * .5 + tone + .5 * lp(noise(n), 120)

@snd("hum_turbine", -11, loop=True, cent=(60, 800))
def _(v):
    L = 4.0; n = int(L * SR); t = np.arange(n) / SR
    y = sum(a * np.sin(2 * np.pi * _pt(L, f) * t + i) for i, (f, a) in enumerate([(24, .6), (48, 1), (72, .8), (96, .5), (144, .3)]))
    whirl = lp(noise(n), 500) * (0.5 + 0.5 * np.sin(2 * np.pi * _pt(L, 6) * t))
    whine = np.sin(2 * np.pi * _pt(L, 380) * t) * .06 + np.sin(2 * np.pi * _pt(L, 380.5) * t) * .06
    return y * .6 + whirl * .5 + whine

@snd("hum_reactor", -13, loop=True, cent=(40, 500))
def _(v):
    L = 6.0; n = int(L * SR); t = np.arange(n) / SR
    y = .7 * np.sin(2 * np.pi * _pt(L, 40) * t) + .9 * np.sin(2 * np.pi * _pt(L, 40.5) * t + 1) + .5 * np.sin(2 * np.pi * _pt(L, 80.33) * t)
    y += .3 * np.sin(2 * np.pi * _pt(L, 120) * t) * (.5 + .5 * np.sin(2 * np.pi * _pt(L, .5) * t))
    y += .5 * np.sin(2 * np.pi * _pt(L, 160.66) * t)
    sing = .03 * (np.sin(2 * np.pi * _pt(L, 1203) * t) + np.sin(2 * np.pi * _pt(L, 1207) * t)) * (.5 + .5 * np.sin(2 * np.pi * _pt(L, .333) * t))
    return y * .5 + sing + .15 * lp(noise(n), 250) + .2 * clicks(n, 5, True, 800, 2500, .001) * .3

@snd("electrolysis", -13, loop=True, cent=(300, 2500))
def _(v):
    L = 4.0; n = int(L * SR); t = np.arange(n) / SR
    fizz = bubbles(n, 260, 700, 4500, (.2, .8), wrap=True, lowbias=1.0)
    return fizz * .7 + .35 * np.sin(2 * np.pi * _pt(L, 100) * t) * (1 + .3 * np.sin(2 * np.pi * _pt(L, 3) * t)) + .15 * bp(noise(n), 1500, 6000)

@snd("smelter_loop", -11, loop=True, cent=(70, 900))
def _(v):
    L = 4.0; n = int(L * SR); t = np.arange(n) / SR
    roar = tv_lp(noise(n), 450 + 300 * plfo(n, L, [3, 7, 12])) * (0.7 + 0.3 * plfo(n, L, [2, 5]))
    rum = np.sin(2 * np.pi * _pt(L, 45) * t) * (1 + .4 * plfo(n, L, [1, 3]))
    crack = clicks(n, 40, True, 900, 4500, .002) * .8
    return roar * .9 + rum * .5 + crack * .5

@snd("bubbles", -12, loop=True, cent=(400, 2400))
def _(v):
    L = 4.0; n = int(L * SR)
    return bubbles(n, 55, 250, 2800, (.2, 1.0), wrap=True) + .1 * lp(noise(n), 400)

@snd("thruster", -10, loop=True, cent=(60, 700))
def _(v):
    L = 4.0; n = int(L * SR); t = np.arange(n) / SR
    blade = (1 + .7 * np.sin(2 * np.pi * _pt(L, 22) * t)) * lp(noise(n), 450)
    motor = np.sin(2 * np.pi * _pt(L, 61) * t) + .4 * np.sin(2 * np.pi * _pt(L, 122) * t + 1)
    cav = bubbles(n, 60, 300, 1500, (.1, .4), wrap=True)
    return blade * .8 + motor * .35 + cav * .3 + lp(noise(n), 100) * .5


# ----------------------------------------------------------------------------- ambience beds
@snd("ambience_shallow", -17, loop=True, cent=(150, 1400))
def _(v):
    L = 16.0; n = int(L * SR)
    w1 = lp(noise(n), 700) * (.5 + .5 * plfo(n, L, [2, 3, 5]).clip(-1, 1) * .8)
    w2 = bp(noise(n), 700, 2500) * (.2 + .15 * np.abs(plfo(n, L, [3, 5, 8])))
    shrimp = clicks(n, 28, True, 2500, 7500, .0005) * .08
    slap = bubbles(n, 3, 120, 600, (.3, .8), wrap=True) * .5
    sw = lp(noise(n), 60) * (.7 + .3 * plfo(n, L, [1, 2]))
    return w1 + w2 * .8 + shrimp + slap + sw * .7

@snd("ambience_deep", -16, loop=True, cent=(40, 400))
def _(v):
    L = 20.0; n = int(L * SR); t = np.arange(n) / SR
    d = sum(a * np.sin(2 * np.pi * _pt(L, f) * t + i * 2) for i, (f, a) in enumerate([(38, 1), (38.2, .8), (57.1, .35), (76.4, .25), (19.05, .6)]))
    d *= (.7 + .3 * plfo(n, L, [1, 2]))
    rum = lp(noise(n), 200) * (.5 + .5 * np.abs(plfo(n, L, [2, 3, 5])))
    far = lp(noise(n), 500) * (.15 + .15 * plfo(n, L, [3, 4]).clip(0, 1))
    return d * .5 + rum * .9 + far

@snd("ambience_trench", -15, loop=True, cent=(30, 350))
def _(v):
    L = 24.0; n = int(L * SR); t = np.arange(n) / SR
    d = sum(a * np.sin(2 * np.pi * _pt(L, f) * t + i * 1.3) for i, (f, a) in enumerate([(23.0, 1), (23.25, .9), (31.0, .5), (41.7, .35), (55.0, .3), (58.25, .3)]))
    d *= (.6 + .4 * plfo(n, L, [1, 3]))
    pressure = lp(noise(n), 90) * (.6 + .4 * plfo(n, L, [2, 5]))
    ghost = sum(.02 * np.sin(2 * np.pi * _pt(L, f) * t + i) * (.3 + .7 * (.5 + .5 * np.sin(2 * np.pi * _pt(L, .125 * (i + 1)) * t))) for i, f in enumerate([412, 617.5, 931]))
    wind = bp(noise(n), 200, 900) * (.06 + .08 * np.abs(plfo(n, L, [1, 2, 3])))
    return d * .5 + pressure * 1.2 + ghost + wind

@snd("ambience_room", -17, loop=True, cent=(80, 900))
def _(v):
    L = 16.0; n = int(L * SR); t = np.arange(n) / SR
    air = bp(noise(n), 160, 1400) * (.5 + .1 * plfo(n, L, [3, 7]))
    hum = np.sin(2 * np.pi * _pt(L, 50) * t) * .35 + np.sin(2 * np.pi * _pt(L, 100) * t) * .2 + np.sin(2 * np.pi * _pt(L, 150) * t) * .08
    tick = np.zeros(n)
    for _ in range(7):
        p = int(rng.integers(0, n)); place(tick, clang(grid(.5), rng.uniform(300, 700), .06, nm=3) * .1, p, True)
    sub = lp(noise(n), 70) * .5
    return air * .6 + hum * .5 + tick * .8 + sub * .5 + bubbles(n, .8, 300, 900, wrap=True) * .07


# ----------------------------------------------------------------------------- alerts
def _klaxon(t, f, sharp):
    ph = 2 * np.pi * np.cumsum(f * np.ones_like(t)) / SR
    return sum(np.sin(k * ph + k) / k ** sharp for k in range(1, 9))

@snd("alarm_caution", -9, cent=(250, 1500))
def _(v):
    t = grid(1.8); n = len(t); y = np.zeros(n)
    for t0 in (0.0, 0.55):
        seg = int(.4 * SR); e = swell(seg, .04, .15)
        place(y, _klaxon(np.arange(seg) / SR, 330, 1.2) * e, int(t0 * SR))
    return reverb(lp(pad(y, .8), 1500), "room", .35)

@snd("alarm_danger", -6, cent=(250, 1800))
def _(v):
    t = grid(2.6); n = len(t); y = np.zeros(n)
    for i in range(3):
        seg = int(.62 * SR); tt = np.arange(seg) / SR
        f = 260 + 220 * np.minimum(1, tt / .45)
        y_seg = _klaxon(tt, f, 1.0) * swell(seg, .05, .12)
        place(y, y_seg, int((.0 + .75 * i) * SR))
    return reverb(lp(pad(y, 1.0), 1900), "room", .4)

@snd("sonar_ping", -7, cent=(300, 1500))
def _(v):
    t = grid(0.5); n = len(t); f = 1050 * (1 - .01 * (1 - np.exp(-t / .05)))
    p = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.minimum(1, t / .004) * expd(t, .09)
    p += .2 * np.sin(2 * np.pi * np.cumsum(2 * f) / SR) * expd(t, .05)
    return reverb(pad(p, 2.4), "sea", .75)

@snd("radio_open", -10, cent=(500, 3500))
def _(v):
    t = grid(0.55); n = len(t); e = swell(n, .004, .18)
    st = bp(noise(n), 700, 3800) * e * (.5 + .5 * np.abs(lfo(n, 60)).clip(0, 2) / 2) * .8
    sq = ring(grid(.04), 1100, .006) * .6
    y = st; y[:len(sq)] += sq
    y += .25 * np.sin(2 * np.pi * 880 * t) * swell(n, .05, .2) * (t > .1) * (t < .28)
    return lp(y, 4000)


# ----------------------------------------------------------------------------- world
@snd("whale", -9, cent=(80, 1000))
def _(v):
    sec = 8.0; n = int(sec * SR); t = np.arange(n) / SR
    pts_t = [0, .12, .3, .45, .6, .8, 1.0]; pts_f = [62, 95, 150, 118, 170, 96, 70]
    f = np.interp(t / sec, pts_t, pts_f) * (1 + .015 * np.sin(2 * np.pi * 5 * t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = sum(a * np.sin(k * ph + 2 * np.sin(2 * np.pi * 1.7 * t) * .4 * k) for k, a in [(1, 1), (2, .6), (3, .35), (4, .2), (5, .12)])
    y = reso(y, 400, 1.2) * .6 + y * .5
    y *= swell(n, 1.6, 3.5) * (.85 + .15 * np.sin(2 * np.pi * 3.1 * t))
    return reverb(lp(pad(y, 3.0), 1100), "hall", .5)

@snd("far_boom", -4, cent=(25, 300))
def _(v):
    t = grid(3.5); n = len(t)
    y = np.sin(2 * np.pi * (24 * t + 46 * .25 * (1 - np.exp(-t / .25)))) * expd(t, .55) * np.minimum(1, t / .01)
    y += lp(noise(n), 220) * expd(t, .7) * 1.0
    return reverb(lp(pad(y, 2.0), 250), "hall", .5)

@snd("creature_click", -9, cent=(1500, 5500))
def _(v):
    t = grid(1.2); n = len(t); y = np.zeros(n)
    pos = .0
    for i in range(7):
        p = int(pos * SR); c = grid(.03)
        place(y, (ring(c, 3300, .0025) + .6 * ring(c, 5200, .0015)) * (1.0 - .08 * i), p)
        pos += .12 - .012 * i
    return reverb(pad(hp(y, 1200), .5), "sea", .35)

@snd("creature_roar", -4, cent=(60, 1500))
def _(v):
    n = int(2.6 * SR); t = np.arange(n) / SR
    f0 = (58 + 30 * np.sin(np.pi * np.minimum(1, t / 2.0))) * (1 + .1 * lfo(n, 12))
    y = voice(n, f0, [(180, 4, 1), (420, 5, .9), (850, 5, .5), (1700, 6, .2)], jit=.08, sharp=.8)
    y += .6 * lp(noise(n), 700) * (.5 + .5 * np.abs(lfo(n, 40)).clip(0, 2) / 2)
    y *= swell(n, .35, 1.2)
    sub = np.sin(2 * np.pi * np.cumsum(f0 * .5) / SR) * .25 * swell(n, .4, 1.2)
    return reverb(lp(pad(y + sub, 1.5), 1900), "sea", .4)

@snd("explosion", -2, cent=(60, 2200))
def _(v):
    t = grid(4.5); n = len(t)
    crack = lp(noise(n) * expd(t, .01), 9000) * 1.3
    thump = np.sin(2 * np.pi * (30 * t + 70 * .1 * (1 - np.exp(-t / .1)))) * expd(t, .3) * 1.6 * np.minimum(1, t / .002)
    body = tv_lp(noise(n), 3000 * expd(t, .3) + 150) * expd(t, .55) * 1.1
    cloud = bubbles(n, 160, 150, 1800, (.3, 1.0), env=expd(t, 1.2) * np.minimum(1, t / .05))
    return reverb(pad(crack + thump + body + .6 * cloud, 2.0), "hall", .35)

@snd("quake", -5, cent=(25, 250))
def _(v):
    sec = 7.0; n = int(sec * SR); t = np.arange(n) / SR
    rum = lp(noise(n), 70) * (.4 + .6 * np.abs(lfo(n, 4)).clip(0, 2) / 2) * swell(n, 1.2, 3.0)
    sub = np.sin(2 * np.pi * np.cumsum(24 + 8 * lfo(n, 1)) / SR) * swell(n, 1.0, 3.0)
    grind = bp(noise(n), 90, 500) * (np.abs(lfo(n, 14)).clip(0, 2) / 2) ** 2 * swell(n, 1.5, 3.0) * .6
    rocks = clicks(n, 14, False, 200, 900, .004) * swell(n, 1.5, 3.0) * 1.2
    return reverb(pad(rum * 1.2 + sub * .8 + grind + rocks, 1.5), "hall", .3)

@snd("storm", -14, loop=True, cent=(60, 1500))
def _(v):
    L = 12.0; n = int(L * SR); t = np.arange(n) / SR
    wash = tv_lp(noise(n), 500 + 350 * plfo(n, L, [2, 3, 5])) * (.6 + .4 * plfo(n, L, [1, 3, 4]))
    surge = lp(noise(n), 60) * (.8 + .5 * plfo(n, L, [1, 2]))
    thunder = np.zeros(n)
    for p, a in [(int(.2 * n), 1.0), (int(.63 * n), .7)]:
        k = lp(noise(int(3.5 * SR)), 90) * expd(np.arange(int(3.5 * SR)) / SR, .9) * np.minimum(1, np.arange(int(3.5 * SR)) / (.1 * SR))
        place(thunder, k * a, p, True)
    foam = hp(noise(n), 1200) * (.02 + .02 * np.abs(plfo(n, L, [5, 9])))
    return wash * .8 + surge * .9 + thunder * 2.0 + foam + .15 * bubbles(n, 12, 200, 900, wrap=True)


# ----------------------------------------------------------------------------- loudness (BS.1770 style K-weighting)
def _biquad_mag(b, a, f):
    z = np.exp(-1j * 2 * np.pi * f / SR)
    return np.abs((b[0] + b[1] * z + b[2] * z ** 2) / (1 + a[0] * z + a[1] * z ** 2))


def kweight(x):
    """Zero-phase K-weighting (high shelf +4 dB at 1.7 kHz, then 38 Hz high-pass) applied in the FFT domain."""
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    # stage 1: shelf, coefficients from the analog prototype at this sample rate (bilinear transform)
    K = np.tan(np.pi * 1681.974450955533 / SR); Vh = 10 ** (3.999843853973347 / 20); Vb = Vh ** 0.4996667741545416; q = 0.7071752369554196
    a0 = 1 + K / q + K * K
    b1 = [(Vh + Vb * K / q + K * K) / a0, 2 * (K * K - Vh) / a0, (Vh - Vb * K / q + K * K) / a0]; a1 = [2 * (K * K - 1) / a0, (1 - K / q + K * K) / a0]
    K = np.tan(np.pi * 38.13547087602444 / SR); q = 0.5003270373238773
    a0 = 1 + K / q + K * K
    b2 = [1, -2, 1]; a2 = [2 * (K * K - 1) / a0, (1 - K / q + K * K) / a0]
    return np.fft.irfft(np.fft.rfft(x) * _biquad_mag(b1, a1, f) * _biquad_mag(b2, a2, f), len(x))


def lufs(x):
    """Integrated loudness: K-weighted, 400 ms blocks at 75 % overlap, absolute gate -70 and relative gate -10 LU.
    Clips shorter than a second are measured whole (their silence is not part of the sound)."""
    y = kweight(np.asarray(x, dtype=np.float64)); blk = int(.4 * SR); hop = blk // 4
    if len(y) < 2.5 * blk:       # under a second: too few blocks for a stable gate, measure it whole
        ms = np.mean(y ** 2); return -0.691 + 10 * np.log10(ms + 1e-12)
    cs = np.concatenate([[0], np.cumsum(y ** 2)])
    st = np.arange(0, len(y) - blk + 1, hop); z = (cs[st + blk] - cs[st]) / blk
    l = -0.691 + 10 * np.log10(z + 1e-12); keep = l > -70
    if not keep.any(): return -70.0
    rel = -0.691 + 10 * np.log10(z[keep].mean() + 1e-12) - 10
    keep &= l > rel
    return -0.691 + 10 * np.log10(z[keep].mean() + 1e-12)


# Integrated loudness targets (LUFS, file as played at 1 m, before bus gains). Anything unlisted keeps its hand-set peak.
UI_IDS = ["ui_click", "ui_hover", "ui_open", "ui_close", "ui_error", "ui_good", "radio_open"]
STEP_TOOL_IDS = ["step_metal", "step_sand", "swim", "cutter_loop", "weld_loop", "scan", "build", "remove", "pickup", "spear", "craft_done"]
MACHINE_IDS = ["hum_power", "hum_pump", "hum_fan", "hum_turbine", "hum_reactor", "electrolysis", "smelter_loop", "bubbles", "thruster"]
BED_IDS = ["ambience_shallow", "ambience_deep", "ambience_trench", "ambience_room", "storm"]
ALARM_IDS = ["alarm_caution", "alarm_danger"]
VOICE_IDS = ["breath_in", "breath_out", "breath_fast", "heartbeat", "hurt", "gasp", "helmet_on", "helmet_off", "sonar_ping"]
WORLD_IDS = ["door", "hatch", "valve", "relay", "drip", "knock", "splash", "flare", "water_rush", "creak_1", "creak_2", "creak_3"]
BIG_IDS = ["creak_big", "breach", "rupture", "explosion", "quake", "far_boom", "whale", "creature_click", "creature_roar"]
TARGET_LUFS = {}
for _ids, _t in ((UI_IDS, -20.0), (STEP_TOOL_IDS, -18.0), (MACHINE_IDS, -26.0), (BED_IDS, -30.0), (ALARM_IDS, -16.0),
                 (VOICE_IDS, -22.0), (WORLD_IDS, -21.0), (BIG_IDS, -17.0)):
    for _i in _ids: TARGET_LUFS[_i] = _t
CEILING_DB = -3.0      # sample peak ceiling; a sound that would need more than this to reach its target stays quieter and is reported


# ----------------------------------------------------------------------------- finishing, encoding, verification
def finish(x, peak_db, loop, target=None):
    x = np.asarray(x, dtype=np.float64)
    x = x - x.mean()
    if not loop:
        env = np.abs(x); w = int(.01 * SR); m = len(x) // w * w
        blk = env[:m].reshape(-1, w).max(axis=1); top = blk.max()
        keep = np.nonzero(blk > top * 10 ** (-60 / 20))[0]
        end = min(len(x), (keep[-1] + 2) * w) if len(keep) else len(x)
        x = x[:end]
        start = np.nonzero(np.abs(x) > np.abs(x).max() * 10 ** (-50 / 20))[0]
        if len(start) and start[0] > int(.004 * SR): x = x[start[0] - int(.002 * SR):]
        fi = min(len(x) // 2, int(.003 * SR)); fo = min(len(x) // 2, int(.012 * SR))
        x[:fi] *= np.linspace(0, 1, fi); x[-fo:] *= np.linspace(1, 0, fo) ** 2
    x = x / (np.abs(x).max() + 1e-12)
    if target is None: x = x * 10 ** (peak_db / 20)
    else:
        c = 10 ** (CEILING_DB / 20); k = c * .6

        def lim(g):      # soft limiter: transients are squashed instead of the whole sound being turned down
            y = x * 10 ** (g / 20); over = np.abs(y) > k
            y = np.where(over, np.sign(y) * (k + (c - k) * np.tanh((np.abs(y) - k) / (c - k))), y)
            return y - y.mean()
        lo, hi = -40.0, 60.0
        for _ in range(16):                                      # loudness rises with gain: bisect
            g = (lo + hi) / 2
            if lufs(lim(g)) < target: lo = g
            else: hi = g
        x = lim(lo)
    return x.astype(np.float32)


def _enc(x, path, q):
    p = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                        "-c:a", "libvorbis", "-q:a", str(q), "-f", "ogg", path], input=x.tobytes(), capture_output=True)
    if p.returncode: raise RuntimeError(p.stderr.decode())


def encode(x, path, loop=False):
    """Vorbis is lossy at the very first and last block, which can leave a small step at a loop seam:
    for loops, try a few qualities and keep the one whose decoded seam is smoothest."""
    if not loop: return _enc(x, path, 5)
    best = None
    for q in (5, 7, 9):
        _enc(x, path + ".try", q); y = decode(path + ".try")
        j = abs(y[0] - y[-1])
        if best is None or j < best[0]: best = (j, q)
    os.remove(path + ".try"); _enc(x, path, best[1])


def decode(path):
    p = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "f32le", "-ar", str(SR), "-ac", "1", "-"], capture_output=True)
    return np.frombuffer(p.stdout, dtype=np.float32).astype(np.float64)


def filename(id_, v): return id_ + ("" if v == 0 else "_v%d" % (v + 1)) + ".ogg"


def build(ids):
    global rng
    jobs = []
    for id_ in ids:
        r = REG[id_]
        for v in range(r["variants"]):
            rng = np.random.default_rng(zlib.crc32(id_.encode()) + 7919 * v)
            x = finish(r["fn"](v), r["peak"] - 1.0 * v * 0, r["loop"], TARGET_LUFS.get(id_))
            path = os.path.join(OUT, filename(id_, v)); encode(x, path, r["loop"])
            for _ in range(4):                       # lossy coding can overshoot a limited peak: back off and encode again
                if np.abs(decode(path)).max() <= 0.89: break
                x = x * 10 ** (-1.0 / 20); encode(x, path, r["loop"])
            jobs.append((id_, v))
    return jobs


def centroid(x):
    w = np.hanning(len(x)) if len(x) > 1 else np.ones(1)
    s = np.abs(np.fft.rfft(x * w)) ** 2; f = np.fft.rfftfreq(len(x), 1 / SR)
    return float((s * f).sum() / (s.sum() + 1e-18))


def verify(jobs):
    rows = []; bad = 0
    head = "%-22s %5s %6s %7s %7s %7s %9s %8s %-14s %s" % ("file", "len_s", "peak", "rms", "LUFS", "dc", "centroid", "seam_dB", "expect_Hz", "result")
    rows.append(head)
    for id_, v in jobs:
        r = REG[id_]; x = decode(os.path.join(OUT, filename(id_, v)))
        pk = np.abs(x).max(); rms = np.sqrt((x ** 2).mean()); dc = x.mean(); cen = centroid(x)
        jump = abs(x[0] - x[-1]); p99 = np.percentile(np.abs(np.diff(x)), 99)
        seam = 20 * np.log10(jump / pk + 1e-9) if r["loop"] else 20 * np.log10(abs(x[0]) / pk + 1e-9)
        seam_ok = jump <= p99 or seam < -32.0     # no bigger than the signal's own largest steps, or far below it
        probs = []
        if pk > 0.9: probs.append("peak")
        if abs(dc) > 0.002: probs.append("dc")
        if rms < 1e-3: probs.append("silent")
        if not (r["cent"][0] <= cen <= r["cent"][1]): probs.append("centroid")
        if r["loop"] and not seam_ok: probs.append("seam")
        if not r["loop"] and (abs(x[0]) > 0.03 or abs(x[-1]) > max(0.002, 0.01 * pk)): probs.append("edge")
        if np.isnan(x).any(): probs.append("nan")
        L = lufs(x); tg = TARGET_LUFS.get(id_)
        if tg is not None and abs(L - tg) > 1.5 and 20 * np.log10(pk + 1e-12) < CEILING_DB - 0.5: probs.append("loudness")
        bad += bool(probs)
        rows.append("%-22s %5.2f %6.1f %7.1f %7.1f %7.1e %9.0f %8.1f %-14s %s" % (
            filename(id_, v)[:-4], len(x) / SR, 20 * np.log10(pk + 1e-12), 20 * np.log10(rms + 1e-12), L, dc, cen, seam,
            "%d-%d" % r["cent"], "ok" if not probs else "FAIL " + ",".join(probs)))
    rows.append("peak/rms in dBFS decoded from the .ogg; seam = |first-last| sample jump in dB below the file peak (loops pass when the jump is within the signal's own 99th-percentile step, or < -32), "
                "else first sample vs the peak. %d files, %d problems." % (len(jobs), bad))
    return rows, bad


def main():
    t0 = time.time(); os.makedirs(OUT, exist_ok=True)
    ids = [a for a in sys.argv[1:] if a in REG] or list(REG)
    jobs = build(ids)
    rows, bad = verify(jobs)
    txt = "\n".join(rows)
    print(txt)
    if len(sys.argv) == 1:
        with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "audio_report.txt"), "w") as f: f.write(txt + "\n")
    print("done in %.1f s" % (time.time() - t0))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
