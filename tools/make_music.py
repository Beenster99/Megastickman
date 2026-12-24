#!/usr/bin/env python3
"""Synthesises the MegaStickMan soundtrack from scratch (numpy + scipy + ffmpeg).

    python3 tools/make_music.py [track ...]

Every track is a seamless loop: note and reverb tails that run past the end are
wrapped back to the start before encoding to audio/music/<track>.ogg.
"""
import functools
import subprocess
import sys
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "audio" / "music"
NOTES = {"c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11}


def midi(name):
    """'e2' -> 40, 'f#3' -> 54, 'eb4' -> 63"""
    n = NOTES[name[0]]
    if "#" in name:
        n += 1
    if len(name) > 2 and name[1] == "b":
        n -= 1
    return n + 12 * (int(name[-1]) + 1)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def filt(x, kind, fc, order=2):
    return sosfilt(butter(order, fc, kind, fs=SR, output="sos"), x)


def env(n, a, d, s, r):
    """Attack / exponential decay to sustain / release tail, in seconds."""
    rel = int(r * SR)
    t = np.arange(n + rel) / SR
    e = np.minimum(1, t / max(a, 1e-4)) * (s + (1 - s) * np.exp(-t / max(d, 1e-4)))
    e[n:] *= np.linspace(1, 0, rel) ** 2
    return e


@functools.lru_cache(maxsize=4000)
def tone(m, dur, wave="saw", fc0=4000, fc1=600, fdec=0.12, a=0.003, d=0.3, s=0.6,
         r=0.05, detune=0.0, voices=1, wob=0.0, vib=0.0, res=0.0):
    """Additive oscillator with a decaying low-pass, so it never aliases."""
    n = int(dur * SR)
    e = env(n, a, d, s, r)
    t = np.arange(len(e)) / SR
    if wob:
        fc = fc1 + (fc0 - fc1) * (0.5 - 0.5 * np.cos(2 * np.pi * wob * t)) ** 1.5
    else:
        fc = fc1 + (fc0 - fc1) * np.exp(-t / fdec)
    rng = np.random.default_rng(m * 7 + voices)
    out = np.zeros((2, len(t)))
    for v in range(voices):
        spread = 0 if voices == 1 else (v / (voices - 1) * 2 - 1)
        f = hz(m + detune * spread)
        ph0 = rng.random() if voices > 1 else 0.0
        phase = 2 * np.pi * (f * t + ph0)
        if vib:
            phase = phase + vib * np.sin(2 * np.pi * 5.6 * t) * np.minimum(1, t / 0.25)
        sig = np.zeros(len(t))
        for k in range(1, int(min(48, 15000 / f)) + 1):
            if wave == "square" and k % 2 == 0:
                continue
            q = k * f / fc
            g = 1 / (1 + q ** 4)
            if res:
                g = g + res * np.exp(-((q - 1) / 0.25) ** 2)
            sig += np.sin(k * phase) * g / k
        out[0] += sig * (1 - 0.6 * spread) / 2
        out[1] += sig * (1 + 0.6 * spread) / 2
    return out * e / np.sqrt(voices)


# ---- drums -----------------------------------------------------------------
RNG = np.random.default_rng(99)


def _t(d):
    return np.arange(int(d * SR)) / SR


def kick(punch=1.0, low=46, length=0.32):
    t = _t(length)
    f = low + 170 * np.exp(-t / 0.022) + 40 * np.exp(-t / 0.09)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / (length * 0.42))
    x += 0.5 * RNG.standard_normal(len(t)) * np.exp(-t / 0.002) * punch
    return np.tanh(2.2 * x)


def snare(tone_hz=195, length=0.24, crack=1.0):
    t = _t(length)
    n = filt(RNG.standard_normal(len(t)), "highpass", 900)
    body = np.sin(2 * np.pi * (tone_hz * t + 1.4 * (1 - np.exp(-t / 0.012)))) * np.exp(-t / 0.055)
    x = 0.55 * n * (np.exp(-t / 0.065) + crack * np.exp(-t / 0.008)) + 0.9 * body
    return np.tanh(1.7 * x)


def clap():
    t = _t(0.26)
    n = filt(RNG.standard_normal(len(t)), "bandpass", [900, 5200])
    e = np.exp(-t / 0.07) * 0.7
    for o in (0, 0.011, 0.023):
        e += np.where(t >= o, np.exp(-(t - o) / 0.005), 0)
    return np.tanh(1.3 * n * e)


def hat(length=0.045):
    t = _t(length * 5)
    metal = sum(np.sign(np.sin(2 * np.pi * f * t)) for f in (3140, 4210, 5330, 6470, 8110))
    n = filt(RNG.standard_normal(len(t)) + 0.25 * metal, "highpass", 7500, 4)
    return n * np.exp(-t / length)


def crash():
    t = _t(1.6)
    return filt(RNG.standard_normal(len(t)), "highpass", 4200) * np.exp(-t / 0.45)


def tom(f0):
    t = _t(0.3)
    f = f0 * (1 + 0.7 * np.exp(-t / 0.04))
    return np.tanh(2 * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.11))


def cowbell():
    t = _t(0.2)
    x = np.sign(np.sin(2 * np.pi * 562 * t)) + np.sign(np.sin(2 * np.pi * 845 * t))
    return filt(x, "bandpass", [500, 3500]) * np.exp(-t / 0.05)


# ---- song ------------------------------------------------------------------
class Song:
    def __init__(self, bpm, bars, swing=0.0):
        self.step = 60 / bpm / 4
        self.bars = bars
        self.swing = swing
        self.n = int(round(bars * 16 * self.step * SR))
        self.tail = SR * 3
        self.bus = {}
        self.kicks = []

    def at(self, step):
        return (step + (self.swing if int(step) % 2 else 0)) * self.step

    def add(self, bus, step, x, gain=1.0, pan=0.0):
        b = self.bus.setdefault(bus, np.zeros((2, self.n + self.tail)))
        i = int(self.at(step) * SR)
        if x.ndim == 1:
            x = np.stack([x * (1 - max(0, pan)), x * (1 + min(0, pan))])
        m = min(x.shape[1], b.shape[1] - i)
        b[:, i:i + m] += x[:, :m] * gain

    def drums(self, bars, pat, sound, gain=1.0, bus="drums", pan=0.0):
        """pat: 16 chars per bar. x hit, X accent, o ghost, r ratchet."""
        pat = pat.replace(" ", "")
        plen = len(pat) // 16
        for i, bar in enumerate(bars):
            for s in range(16):
                c = pat[(i % plen) * 16 + s]
                if c == ".":
                    continue
                g = {"x": 0.85, "X": 1.0, "o": 0.3, "r": 0.6}[c] * gain
                x = sound() if callable(sound) else sound
                self.add(bus, bar * 16 + s, x, g, pan)
                if c == "r":
                    self.add(bus, bar * 16 + s + 0.5, x, g * 0.7, pan)
                if bus == "drums" and sound in KICKS:
                    self.kicks.append(self.at(bar * 16 + s))

    def line(self, bus, bars, pat, gain=1.0, shift=0, hold=0.92, **kw):
        """pat: 16 tokens per bar; note names, '.' rest, '-' extend; a+b chords."""
        tok = pat.split()
        assert len(tok) % 16 == 0, (len(tok), pat)
        plen = len(tok) // 16
        for i in range(0, len(bars), plen):
            base = bars[i] * 16
            j = 0
            while j < len(tok):
                if tok[j] in ".-":
                    j += 1
                    continue
                k = j + 1
                while k < len(tok) and tok[k] == "-":
                    k += 1
                dur = round((k - j) * self.step * hold, 4)
                for note in tok[j].split("+"):
                    self.add(bus, base + j, tone(midi(note) + shift, dur, **kw), gain)
                j = k

    def duck(self, depth=0.6, rel=0.16):
        g = np.ones(self.n + self.tail)
        t = np.arange(int(rel * 3 * SR)) / SR
        shape = 1 - depth * np.exp(-t / rel) * np.minimum(1, t / 0.004)
        for k in self.kicks:
            i = int(k * SR)
            m = min(len(shape), len(g) - i)
            g[i:i + m] = np.minimum(g[i:i + m], shape[:m])
        return g

    def delay(self, bus, steps=3, fb=0.38, mix=0.35):
        b = self.bus[bus]
        d = int(steps * self.step * SR)
        wet = np.zeros_like(b)
        src = b
        for i in range(1, 6):
            if i * d >= b.shape[1]:
                break
            e = np.zeros_like(b)
            e[:, i * d:] = src[:, :-i * d] * fb ** (i - 1)
            wet += e[::-1] if i % 2 else e
        self.bus[bus] = b + mix * filt(wet, "highpass", 350)

    def render(self, name, gains, duck=(), reverb=None, drive=1.25):
        g = self.duck()
        mix = np.zeros((2, self.n + self.tail))
        send = np.zeros_like(mix)
        for k, b in self.bus.items():
            rms = np.sqrt(np.mean(b[np.abs(b) > 1e-4] ** 2)) + 1e-9
            x = b / rms * 0.1 * gains.get(k, 1.0)
            if k in duck:
                x = x * g
            mix += x
            send += x * (reverb or {}).get(k, 0)
        t = np.arange(int(1.6 * SR)) / SR
        ir = np.random.default_rng(3).standard_normal((2, len(t))) * np.exp(-t / 0.32)
        ir = filt(filt(ir, "highpass", 300), "lowpass", 6500)
        ir /= np.sqrt((ir ** 2).sum(axis=1, keepdims=True))
        for c in range(2):
            mix[c] += fftconvolve(send[c], ir[c])[:mix.shape[1]]
        loop = mix[:, :self.n].copy()
        loop[:, :self.tail] += mix[:, self.n:self.n + self.tail]
        loop = filt(np.concatenate([loop[:, -SR:], loop], axis=1), "highpass", 28)[:, SR:]
        loop /= np.percentile(np.abs(loop), 99.7)
        loop = np.tanh(drive * loop)
        loop *= 0.89 / np.abs(loop).max()
        pcm = (loop.T * 32767).astype("<i2").tobytes()
        OUT.mkdir(parents=True, exist_ok=True)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR),
                        "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "6",
                        str(OUT / f"{name}.ogg")], input=pcm, check=True)
        print(f"{name}: {self.n / SR:.1f}s")


KICK, KICK_BIG = kick(), kick(1.3, 42, 0.45)
KICKS = (KICK, KICK_BIG)
KICKS = type("K", (), {"__contains__": lambda s, x: x is KICK or x is KICK_BIG})()
SNARE, SNARE_FAT = snare(), snare(170, 0.34, 1.4)
CLAP, HAT, OHAT, CRASH, BELL = clap(), hat(), hat(0.13), crash(), cowbell()
TOMS = [tom(f) for f in (180, 135, 95)]

BASS = dict(wave="saw", fc0=2600, fc1=260, fdec=0.09, d=0.2, s=0.7, res=0.5)
GROWL = dict(wave="saw", fc0=3200, fc1=500, fdec=0.2, d=0.4, s=0.8, detune=0.13, voices=3, res=0.6)
LEAD = dict(wave="saw", fc0=7000, fc1=2600, fdec=0.25, d=0.4, s=0.65, r=0.09, detune=0.14, voices=5, vib=0.25)
SQLEAD = dict(wave="square", fc0=6000, fc1=2000, fdec=0.15, d=0.25, s=0.5, r=0.07, vib=0.3)
STAB = dict(wave="saw", fc0=6500, fc1=700, fdec=0.07, d=0.12, s=0.25, r=0.08, detune=0.12, voices=3)
PLUCK = dict(wave="square", fc0=5200, fc1=500, fdec=0.05, d=0.09, s=0.05, r=0.06)
PAD = dict(wave="saw", fc0=1800, fc1=1200, fdec=1.0, a=0.15, d=1.0, s=0.8, r=0.4, detune=0.18, voices=5)
GTR = dict(wave="saw", fc0=4200, fc1=2200, fdec=0.1, d=0.25, s=0.7, r=0.03, detune=0.07, voices=2)


def R(a, b, step=1):
    return list(range(a, b, step))


def fill(s, bar):
    for i, (st, tm) in enumerate(zip((8, 9, 10, 11, 12, 13, 14, 15), (0, 0, 0, 1, 1, 1, 2, 2))):
        s.add("drums", bar * 16 + st, TOMS[tm], 0.55 + 0.05 * i, pan=(tm - 1) * 0.4)


def dist(s, bus, amt):
    b = s.bus[bus]
    b = b / (np.percentile(np.abs(b), 99.5) + 1e-9)
    s.bus[bus] = filt(np.tanh(amt * b), "lowpass", 6000)


def knuckle_sandwich():
    """Breakbeat riff rocker, E minor, 150 BPM."""
    s = Song(150, 32)
    s.drums(R(0, 32), "X..x..X...x..... X..x..X...x..x..", KICK)
    s.drums(R(0, 32), "....X..o.o..X... ....X..o.o..X.oo", SNARE, 0.9)
    s.drums(R(0, 32), "x.xxx.x.x.xxx.x.", HAT, 0.32, pan=0.25)
    s.drums(R(8, 32), "..x...x...x...x.", OHAT, 0.22, pan=-0.3)
    for b in (0, 8, 16, 24):
        s.add("drums", b * 16, CRASH, 0.4)
    for b in (7, 15, 23, 31):
        fill(s, b)
    riff = ("e2 . e2 g2 . e2 . . a2 - g2 . e2 . d2 . "
            "e2 . e2 g2 . e2 . . b2 - a2 . g2 . a2 b2 ")
    alt = ("c2 . c2 c3 . c2 . . d2 - d2 d3 . d2 . . "
           "e2 . e2 e3 . e2 . . g2 - f#2 - e2 . d2 . ")
    s.line("bass", R(0, 16), riff, **BASS)
    s.line("bass", R(16, 24), alt, **BASS)
    s.line("bass", R(24, 32), riff, **BASS)
    dist(s, "bass", 2.2)
    stab = ("e4+g4+b4 . . . . . e4+g4+b4 . . . . . . . . . "
            ". . . . a4+c5+e5 . . g4+b4+d5 . . . . . . . . ")
    s.line("stab", R(4, 16), stab, **STAB)
    s.line("stab", R(24, 32), stab, **STAB)
    hook = ("e5 - . g5 - . a5 . b5 - . a5 g5 . e5 . "
            "d5 - . e5 - - . . . . b4 . d5 . d#5 . "
            "e5 - . g5 - . a5 . b5 - . d6 b5 . a5 . "
            "g5 - a5 g5 e5 - - - - . . . . . . . ")
    s.line("lead", R(8, 16), hook, **LEAD)
    s.line("lead", R(24, 32), hook, **LEAD)
    s.line("lead", R(28, 32), hook, 0.35, shift=12, **SQLEAD)
    s.line("lead", R(16, 24),
           "c5 - - e5 - - g5 - a5 - g5 - f#5 - d5 - "
           "e5 - - g5 - - b5 - - - a5 - g5 - f#5 - ", **LEAD)
    s.line("pluck", R(16, 24),
           "e5 g5 c6 g5 e5 g5 c6 g5 d5 f#5 a5 f#5 d5 f#5 a5 f#5 "
           "e5 g5 b5 g5 e5 g5 b5 g5 e5 g5 b5 g5 d5 f#5 b5 f#5 ", **PLUCK)
    s.delay("lead"); s.delay("pluck", 3, 0.4, 0.4)
    s.render("knuckle_sandwich", dict(drums=2.0, bass=1.45, lead=0.8, stab=0.75, pluck=0.55),
             ("bass", "stab", "pluck"), dict(lead=0.2, stab=0.25, pluck=0.25, drums=0.04))


def elbow_drop():
    """Drum and bass, F minor, 174 BPM."""
    s = Song(174, 48)
    full = R(0, 16) + R(20, 48)
    s.drums(full, "X.........X..... X..x......X.....", KICK)
    s.drums(full, "....X..o....X..o ....X..o.o..X.o.", SNARE)
    s.drums(R(16, 20), "X...............", KICK_BIG)
    s.drums(R(0, 48), "x.x.x.x.x.x.x.x. x.x.x.xxx.x.x.xx", HAT, 0.33, pan=0.2)
    s.drums(R(8, 16) + R(24, 48), "..x...x...x...x.", OHAT, 0.2, pan=-0.3)
    s.drums([18, 19], "x.x.x.x.x.x.x.x. xxxxxxxxxxxxxxxx", SNARE, 0.45)
    for b in (0, 8, 20, 32, 40):
        s.add("drums", b * 16, CRASH, 0.4)
    for b in (15, 31, 47):
        fill(s, b)
    roll = ("f1 - - . f1 . ab1 - - . f1 . c2 - bb1 - "
            "f1 - - . f1 . eb2 - - . c2 . bb1 - ab1 - "
            "db1 - - . db1 . f1 - - . db1 . ab1 - f1 - "
            "eb1 - - . eb1 . g1 - - . bb1 - c2 - e1 - ")
    s.line("bass", R(0, 16) + R(20, 48), roll, shift=12, **GROWL)
    s.line("sub", R(0, 16) + R(20, 48), roll, wave="saw", fc0=130, fc1=110, d=1, s=0.9)
    dist(s, "bass", 1.8)
    ch = ("f4+ab4+c5+eb5 - - . . . f4+ab4+c5 . . . f4+ab4+c5+eb5 - - . . . "
          ". . . . f4+ab4+c5 . . . . . ab4+c5+eb5 - - . . . "
          "db4+f4+ab4+c5 - - . . . db4+f4+ab4 . . . db4+f4+ab4+c5 - - . . . "
          "eb4+g4+bb4 - - . . . eb4+g4+bb4 . . . e4+g4+c5 - - - . . ")
    s.line("stab", R(8, 16) + R(24, 32) + R(40, 48), ch, **STAB)
    s.line("pad", R(0, 48),
           "f3+c4+ab4 - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - "
           "db3+ab3+f4 - - - - - - - - - - - - - - - eb3+bb3+g4 - - - - - - - - - - - - - - - ", **PAD)
    mel = ("c5 - - - ab4 - bb4 - c5 - - eb5 - - f5 - "
           "- - - - eb5 - c5 - bb4 - - ab4 - - bb4 - "
           "ab4 - - - f4 - ab4 - c5 - - db5 - - c5 - "
           "bb4 - - - g4 - bb4 - e5 - - - c5 - - - ")
    s.line("lead", R(20, 32) + R(32, 48), mel, **LEAD)
    s.line("lead", R(40, 48), mel, 0.4, shift=12, **SQLEAD)
    s.line("pluck", R(16, 24) + R(32, 40),
           "f5 c5 ab5 c5 f5 c5 ab5 c5 f5 c5 ab5 c5 eb5 c5 ab5 c5 "
           "f5 db5 ab5 db5 f5 db5 ab5 db5 eb5 bb4 g5 bb4 eb5 bb4 g5 bb4 ", **PLUCK)
    s.delay("lead"); s.delay("pluck", 3, 0.45, 0.45)
    s.render("elbow_drop", dict(drums=2.0, bass=1.1, sub=1.0, lead=0.8, stab=0.6, pad=0.45, pluck=0.5),
             ("bass", "sub", "stab", "pad"), dict(lead=0.25, stab=0.25, pad=0.2, pluck=0.3, drums=0.04))


def chicken_dinner():
    """Swung electro-funk with a silly hook, G minor, 128 BPM."""
    s = Song(128, 32, swing=0.28)
    s.drums(R(0, 32), "X...X...X...X...", KICK)
    s.drums(R(0, 32), "....X.......X... ....X.......X..x", CLAP, 0.85)
    s.drums(R(0, 32), "x.x.x.x.x.x.x.xx", HAT, 0.28, pan=0.25)
    s.drums(R(4, 32), "..X...X...X...X.", OHAT, 0.3, pan=-0.25)
    s.drums(R(8, 16) + R(24, 32), "x..x..x...x.x... x..x..x...x.x.xx", BELL, 0.28, pan=0.4)
    for b in (0, 8, 16, 24):
        s.add("drums", b * 16, CRASH, 0.35)
    for b in (15, 31):
        fill(s, b)
    funk = ("g1 . . g2 . f2 g2 . . bb1 . c2 . c#2 d2 . "
            "g1 . . g2 . f2 g2 . d2 . f2 . d2 c2 bb1 . "
            "eb2 . . eb3 . d3 eb3 . . eb2 . f2 . f3 f2 . "
            "g1 . . g2 . f2 g2 . d2 . d3 . c3 . a1 . ")
    s.line("bass", R(0, 32), funk, hold=0.8, **BASS)
    dist(s, "bass", 1.7)
    s.line("stab", R(4, 16) + R(20, 32),
           ". . bb3+d4+f4 . . . bb3+d4+f4 . . . . bb3+d4+f4 . . . . "
           ". . bb3+d4+f4 . . . bb3+d4+f4 . . a3+c4+eb4 . . bb3+d4+f4 . . . "
           ". . bb3+eb4+g4 . . . bb3+eb4+g4 . . . . c4+f4+a4 . . . . "
           ". . bb3+d4+f4 . . . bb3+d4+f4 . . . a3+d4+f#4 - a3+d4+f#4 . . . ", **STAB)
    cluck = ("g5 . g5 . g5 . bb5 - - . g5 . f5 . d5 . "
             "g5 . g5 . g5 . c6 - - . bb5 . g5 . f5 . "
             "g5 . g5 . bb5 . eb6 - - . d6 . c6 . bb5 . "
             "a5 . bb5 . a5 . f#5 - - . d5 . . . . . ")
    s.line("lead", R(8, 16), cluck, hold=0.7, **SQLEAD)
    s.line("lead", R(24, 32), cluck, hold=0.7, **SQLEAD)
    s.line("lead", R(24, 32), cluck, 0.5, hold=0.7, shift=-12, **LEAD)
    s.line("horn", R(16, 24),
           "d5 - - - - . bb4 . c5 . d5 . f5 - - . "
           "d5 - . c5 - . bb4 - g4 - - - . . . . "
           "eb5 - - - - . d5 . c5 . bb4 . c5 - - . "
           "d5 - - . a4 - - . d5 - - - - - . . ", **LEAD)
    s.delay("lead", 3, 0.3, 0.25)
    s.render("chicken_dinner", dict(drums=1.9, bass=1.5, lead=0.65, horn=0.75, stab=0.75),
             ("bass", "stab"), dict(lead=0.15, horn=0.25, stab=0.2, drums=0.03))


def mob_rules():
    """Galloping synth-metal for the co-op waves, D minor, 160 BPM."""
    s = Song(160, 40)
    s.drums(R(0, 32), "X.xxX.xxX.xxX.xx", KICK, 0.9)
    s.drums(R(32, 40), "X.....x.X.......", KICK_BIG)
    s.drums(R(0, 32), "....X.......X...", SNARE_FAT)
    s.drums(R(32, 40), "........X....... ........X.....xx", SNARE_FAT)
    s.drums(R(0, 40), "X...x...X...x...", OHAT, 0.3, pan=0.3)
    for b in R(0, 40, 4):
        s.add("drums", b * 16, CRASH, 0.42)
    for b in (7, 15, 23, 31, 39):
        fill(s, b)
    gal = ("d2+a2 . d2 d2 d2+a2 . d2 d2 d2+a2 . d2 d2 f2+c3 - e2+b2 - "
           "d2+a2 . d2 d2 d2+a2 . d2 d2 bb1+f2 - - - c2+g2 - - - ")
    slow = ("d2+a2 - - - - - - - f2+c3 - - - - - e2+b2 - "
            "bb1+f2 - - - - - - - c2+g2 - - - - - c#2+g#2 - ")
    s.line("gtr", R(0, 32), gal, hold=0.85, **GTR)
    s.line("gtr", R(32, 40), slow, **GTR)
    dist(s, "gtr", 4.5)
    s.line("bass", R(0, 32), "d1 . d1 d1 d1 . d1 d1 d1 . d1 d1 f1 - e1 - "
                             "d1 . d1 d1 d1 . d1 d1 bb0 - - - c1 - - - ", shift=12, **BASS)
    s.line("bass", R(32, 40), "d1 - - - - - - - f1 - - - - - e1 - "
                              "bb0 - - - - - - - c1 - - - - - c#1 - ", shift=12, **BASS)
    anthem = ("d5 - - - a4 - d5 - f5 - - e5 - - d5 - "
              "e5 - - - c5 - e5 - g5 - - f5 - - e5 - "
              "f5 - - - d5 - f5 - a5 - - g5 - - f5 - "
              "d5 - - - - - c#5 - d5 - - - - - . . ")
    s.line("lead", R(8, 16), anthem, **LEAD)
    s.line("lead", R(24, 40), anthem, **LEAD)
    s.line("lead", R(24, 32), anthem, 0.45, shift=12, **SQLEAD)
    shred = ("d5 f5 a5 f5 d5 f5 a5 f5 d5 f5 a5 f5 c5 e5 g5 e5 "
             "d5 f5 a5 f5 d5 f5 a5 f5 bb4 d5 f5 d5 c5 e5 g5 e5 ")
    s.line("pluck", R(16, 32), shred, **PLUCK)
    s.delay("lead"); s.delay("pluck", 3, 0.35, 0.3)
    s.render("mob_rules", dict(drums=1.9, gtr=0.95, bass=1.1, lead=0.85, pluck=0.5),
             ("bass",), dict(lead=0.25, pluck=0.2, drums=0.06, gtr=0.05), 1.35)


def mega():
    """Half-time wobble for the giant boss, C minor, 140 BPM."""
    s = Song(140, 32)
    s.drums(R(0, 32), "X.....x......... X..x......x.....", KICK_BIG)
    s.drums(R(0, 32), "........X....... ........X......o", SNARE_FAT)
    s.drums(R(0, 32), "x..x..x.x..x..rr", HAT, 0.33, pan=0.25)
    s.drums(R(16, 32), "..x...x...x...x.", OHAT, 0.22, pan=-0.3)
    for b in R(0, 32, 8):
        s.add("drums", b * 16, CRASH, 0.45)
    for b in (15, 31):
        fill(s, b)
    beat = 140 / 60
    w = dict(wave="saw", fc0=3800, fc1=160, d=2, s=0.95, detune=0.1, voices=3, res=0.9)
    for b0 in R(0, 32, 4):
        for bar, st, n, ln, rate in ((0, 0, "c2", 8, 2), (0, 8, "c2", 8, 4), (1, 0, "eb2", 6, 3), (1, 8, "f#2", 4, 4),
                                     (1, 12, "f2", 4, 1), (2, 0, "c2", 8, 3), (2, 8, "bb1", 8, 2),
                                     (3, 0, "ab1", 8, 4), (3, 8, "g1", 4, 2), (3, 12, "b1", 4, 8)):
            s.add("wob", (b0 + bar) * 16 + st, tone(midi(n), round(ln * s.step * 0.94, 4), wob=beat * rate, **w))
    dist(s, "wob", 2.6)
    s.line("sub", R(0, 32), "c1 - - - - - . . c1 - - - - - . . eb1 - - - - . . . f#1 - - . f1 - - . "
                            "c1 - - - - - . . bb0 - - - - - . . ab0 - - - - - . . g0 - - . b0 - - . ",
           shift=12, wave="saw", fc0=140, fc1=110, d=1, s=0.9)
    s.line("horn", R(8, 32),
           "c4+g4+c5 - - - . . c4+g4 . . . . . . . . . "
           "eb4+bb4+eb5 - - - . . . . f#4+c5+f#5 - - . f4+c5+f5 - - . "
           "c4+g4+c5 - - - . . c4+g4 . bb3+f4+bb4 - - - . . . . "
           "ab3+eb4+ab4 - - - - - . . g3+d4+g4 - - . b3+d4+g4 - - . ", **LEAD)
    s.line("pluck", R(16, 32),
           "c5 . eb5 . g5 . c6 . b5 . g5 . eb5 . d5 . "
           "eb5 . g5 . bb5 . eb6 . c6 . f#5 . f5 . c5 . ", **PLUCK)
    s.delay("pluck", 3, 0.45, 0.5)
    s.render("mega", dict(drums=2.1, wob=1.2, sub=1.1, horn=0.8, pluck=0.55),
             ("wob", "sub"), dict(horn=0.35, pluck=0.35, drums=0.07), 1.35)


def warm_up():
    """Menu groove: the Knuckle Sandwich hook, slowed to a head-nod. 100 BPM."""
    s = Song(100, 24, swing=0.22)
    s.drums(R(0, 24), "X......x..X..... X..x...x..X.....", KICK_BIG)
    s.drums(R(0, 24), "....X.......X... ....X..o....X.o.", SNARE_FAT, 0.8)
    s.drums(R(0, 24), "x.x.x.x.x.x.x.xr", HAT, 0.28, pan=0.25)
    s.line("bass", R(0, 24),
           "e2 - . e2 . g2 . . a2 - . g2 . e2 d2 . "
           "e2 - . e2 . g2 . . b1 - . d2 . d#2 . . "
           "c2 - . c2 . e2 . . g2 - . e2 . c2 . . "
           "a1 - . a1 . c2 . . b1 - - . b1 . d#2 . ", **BASS)
    dist(s, "bass", 1.5)
    s.line("keys", R(0, 24),
           "e3+g3+b3+d4 - - - - - . . . . e3+g3+b3 - . . . . "
           "e3+g3+b3+d4 - - - - - . . . . d#3+f#3+a3 - - . . . "
           "c3+e3+g3+b3 - - - - - . . . . c3+e3+g3 - . . . . "
           "a3+c4+e4+g4 - - - - - . . b3+d#4+f#4+a4 - - - - . . . ", **PAD)
    s.line("lead", R(8, 24),
           "e5 - . g5 - . a5 . b5 - . a5 g5 . e5 . "
           "d5 - . e5 - - - . . . . . b4 . d5 . "
           "e5 - . g5 - . a5 . b5 - . d6 b5 . a5 . "
           "g5 - a5 g5 e5 - - - f#5 - - - d#5 - - . ", **SQLEAD)
    s.line("pluck", R(16, 24),
           ". . b5 . . . g5 . . . b5 . . e6 . . ", **PLUCK)
    s.delay("lead"); s.delay("pluck", 3, 0.45, 0.5)
    s.render("warm_up", dict(drums=1.8, bass=1.4, keys=0.7, lead=0.55, pluck=0.4),
             ("bass", "keys"), dict(lead=0.3, keys=0.2, pluck=0.4, drums=0.05), 1.1)


TRACKS = dict(warm_up=warm_up, knuckle_sandwich=knuckle_sandwich, elbow_drop=elbow_drop,
              chicken_dinner=chicken_dinner, mob_rules=mob_rules, mega=mega)

if __name__ == "__main__":
    for t in sys.argv[1:] or TRACKS:
        TRACKS[t]()
