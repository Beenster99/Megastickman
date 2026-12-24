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


KICK, KICK_BIG = kick(1.2, 47, 0.36), kick(1.6, 43, 0.5)
KICKS = type("K", (), {"__contains__": lambda s, x: x is KICK or x is KICK_BIG})()
SNARE, SNARE_FAT = snare(), snare(170, 0.34, 1.4)
CLAP, HAT, OHAT, CRASH, BELL = clap(), hat(0.03), hat(0.11), crash(), cowbell()

SUPER = dict(wave="saw", fdec=9.0, d=0.6, s=0.75, r=0.12, detune=0.2, voices=7)
BASS = dict(wave="saw", fc0=1500, fc1=240, fdec=0.07, d=0.12, s=0.5, r=0.02, res=0.4)
SUB = dict(wave="saw", fc0=150, fc1=110, d=1.0, s=0.9, r=0.02)
LEAD = dict(wave="saw", fc0=8500, fc1=4200, fdec=0.4, d=0.5, s=0.75, r=0.14, detune=0.16, voices=7, vib=0.12)
PLUCK = dict(wave="saw", fc0=5200, fc1=500, fdec=0.06, d=0.1, s=0.08, r=0.08, detune=0.1, voices=3)
PAD = dict(wave="saw", fc0=1500, fc1=1100, fdec=1.0, a=0.2, d=1.0, s=0.9, r=0.5, detune=0.2, voices=5)
STAB = dict(wave="saw", fc0=4200, fc1=500, fdec=0.09, d=0.16, s=0.12, r=0.12, detune=0.1, voices=3)


def R(a, b, step=1):
    return list(range(a, b, step))


def riser(s, start, bars, gain=0.5):
    """Noise and a rising tone that pull toward the drop."""
    n = int(bars * 16 * s.step * SR)
    k = np.linspace(0, 1, n)
    noise = RNG.standard_normal(n)
    out = np.zeros(n)
    for i in range(16):  # sweep a band upwards in steps
        a, b = n * i // 16, n * (i + 1) // 16
        lo = 300 * 2 ** (i / 16 * 4.5)
        out[a:b] = filt(noise[a:b], "bandpass", [lo, min(lo * 2.4, 16000)])
    tone_up = np.sin(2 * np.pi * np.cumsum(110 * 2 ** (k * 3)) / SR)
    s.add("fx", start * 16, (out + 0.25 * tone_up) * k ** 2, gain)


def roll(s, start, bars):
    """A snare roll that doubles in speed."""
    steps, at = bars * 16, 0.0
    while at < steps:
        k = at / steps
        s.add("roll", start * 16 + at, SNARE, 0.25 + 0.6 * k)
        at += 4 if k < 0.25 else 2 if k < 0.5 else 1 if k < 0.8 else 0.5


def chords(s, bars, prog, gate, bright, gain=1.0, bus="super"):
    """Supersaw chords, chopped by a 16-step gate. "bright" runs from one cut-off to another."""
    for i, bar in enumerate(bars):
        k = i / max(1, len(bars) - 1)
        fc = round(bright[0] * (bright[1] / bright[0]) ** k, -2)
        _, notes = prog[i % len(prog)]
        j = 0
        while j < 16:
            if gate[j] == ".":
                j += 1
                continue
            e = j + 1
            while e < 16 and gate[e] == "-":
                e += 1
            for note in notes.split("+"):
                s.add(bus, bar * 16 + j, tone(midi(note), round((e - j) * s.step * 0.9, 4), fc0=fc, fc1=fc, **SUPER), gain)
            j = e


def bassline(s, bars, prog, pat, shift=0):
    """pat: x root, o octave up, . rest."""
    for i, bar in enumerate(bars):
        root = midi(prog[i % len(prog)][0]) + shift
        for j, c in enumerate(pat[(i % (len(pat) // 16)) * 16:][:16]):
            if c != ".":
                m = root + (12 if c == "o" else 0)
                s.add("bass", bar * 16 + j, tone(m + 12, round(s.step * 0.85, 4), **BASS))
                s.add("sub", bar * 16 + j, tone(m, round(s.step * 0.85, 4), **SUB))


def arp(s, bars, prog, order, bus="pluck", gain=1.0, shift=12):
    """Runs up and down the chord in sixteenths."""
    for i, bar in enumerate(bars):
        notes = [midi(n) for n in prog[i % len(prog)][1].split("+")]
        for j, c in enumerate(order):
            if c != ".":
                k = int(c)
                s.add(bus, bar * 16 + j, tone(notes[k % len(notes)] + 12 * (k // len(notes)) + shift, round(s.step * 0.8, 4), **PLUCK), gain)


def beat(s, bars, hats=True, claps=True, big=False):
    s.drums(bars, "X...X...X...X...", KICK_BIG if big else KICK)
    if claps:
        s.drums(bars, "....X.......X...", CLAP, 0.8)
    if hats:
        s.drums(bars, "..X...X...X...X.", OHAT, 0.36, bus="hats", pan=-0.15)
        s.drums(bars, "x.xxx.xxx.xxx.xx", HAT, 0.2, bus="hats", pan=0.25)


def mixdown(s, name, extra=None, drive=1.35):
    g = dict(drums=2.3, hats=0.55, bass=0.95, sub=1.15, super=0.95, pluck=0.55, lead=0.95, pad=0.55, stab=0.7, fx=0.5, roll=0.8, acid=0.8)
    g.update(extra or {})
    s.render(name, g, ("bass", "sub", "super", "pad", "pluck", "stab", "lead", "acid"),
             dict(super=0.3, pluck=0.4, lead=0.35, pad=0.4, stab=0.35, fx=0.3, roll=0.2, acid=0.15), drive)


def doors_open():
    """The menu: warm deep house, 122 BPM."""
    s = Song(122, 32)
    prog = [("a1", "a3+c4+e4+g4"), ("a1", "a3+c4+e4+g4"), ("f1", "f3+a3+c4+e4"), ("g1", "g3+b3+d4+f4")]
    beat(s, R(0, 32))
    s.drums(R(8, 32), "...x..x....x..x.", BELL, 0.12, bus="hats", pan=0.4)
    bassline(s, R(0, 32), prog, "x..x..x...o.x...")
    for i, bar in enumerate(R(0, 32)):
        for st in (3, 6, 10, 14)[:3 + i % 2]:
            for n in prog[i % 4][1].split("+"):
                s.add("stab", bar * 16 + st, tone(midi(n), 0.13, **STAB))
    chords(s, R(8, 32), prog, "x---------------", (900, 1500), bus="pad")
    arp(s, R(16, 32), prog, "0.2.1.3.0.4.2.1.")
    s.delay("stab", 3, 0.45, 0.4)
    s.delay("pluck", 3, 0.5, 0.5)
    mixdown(s, "doors_open", dict(stab=0.8, pad=0.45), 1.15)


def strobe():
    """Uplifting trance, A minor, 138 BPM."""
    s = Song(138, 64)
    prog = [("a1", "a3+c4+e4+a4"), ("f1", "a3+c4+f4+a4"), ("c2", "g3+c4+e4+g4"), ("g1", "g3+b3+d4+g4")]
    beat(s, R(0, 16) + R(32, 64))
    bassline(s, R(0, 16) + R(32, 64), prog, "..xx..xx..xx..xo")
    arp(s, R(0, 32), prog, "0213021302130214")
    chords(s, R(8, 16), prog, "x.xx.x.xx.xx.x.x", (700, 2600), 0.7)
    chords(s, R(16, 24), prog, "x---------------", (900, 1400), bus="pad")
    chords(s, R(24, 32), prog, "x.x.x.x.x.x.x.x.", (700, 7000))
    roll(s, 28, 4)
    riser(s, 24, 8)
    chords(s, R(32, 64), prog, "x.xx.xx.x.xx.xx.", (6500, 8500))
    tune = ("e5 - - e5 - - d5 - c5 - - - d5 - e5 - "
            "f5 - - f5 - - e5 - c5 - - - a4 - c5 - "
            "e5 - - e5 - - g5 - e5 - - - d5 - c5 - "
            "d5 - - d5 - - b4 - g4 - - - b4 - d5 - ")
    s.line("lead", R(16, 24), tune, 0.7, **PLUCK)
    s.line("lead", R(40, 64), tune, **LEAD)
    arp(s, R(48, 64), prog, "0213021302130214", gain=0.8)
    for b in (0, 32, 48):
        s.add("drums", b * 16, CRASH, 0.5)
    s.delay("lead", 3, 0.4, 0.35)
    s.delay("pluck", 3, 0.45, 0.45)
    mixdown(s, "strobe")


def laser_floor():
    """Driving trance, F sharp minor, 140 BPM."""
    s = Song(140, 64)
    prog = [("f#1", "f#3+a3+c#4+f#4"), ("f#1", "f#3+a3+c#4+e4"), ("d1", "f#3+a3+d4+f#4"), ("e1", "g#3+b3+e4+g#4")]
    beat(s, R(0, 24) + R(32, 64))
    bassline(s, R(0, 24) + R(32, 64), prog, ".xxx.xxx.xxx.xox")
    arp(s, R(0, 64), prog, "0.12.3.10.42.3.1")
    chords(s, R(8, 24), prog, "x..x..x..x..x.x.", (600, 3500), 0.8)
    chords(s, R(24, 32), prog, "x---x---x-x-xxxx", (1200, 8000))
    roll(s, 28, 4)
    riser(s, 26, 6)
    chords(s, R(32, 64), prog, "x..x..x..x..x.x.", (7000, 9000))
    hook = ("c#5 - . c#5 - . a5 - g#5 - . e5 - . f#5 - "
            "- - . c#5 - . a5 - g#5 - . e5 - . b4 - "
            "a4 - . a4 - . f#5 - e5 - . d5 - . c#5 - "
            "b4 - . b4 - . e5 - g#5 - - - b5 - - - ")
    s.line("lead", R(32, 64), hook, **LEAD)
    s.line("lead", R(48, 64), hook, 0.4, shift=12, **LEAD)
    for b in (0, 32, 48):
        s.add("drums", b * 16, CRASH, 0.5)
    s.delay("lead", 3, 0.4, 0.35)
    s.delay("pluck", 3, 0.5, 0.5)
    mixdown(s, "laser_floor")


def basement():
    """Acid club techno, E minor, 132 BPM."""
    s = Song(132, 48)
    prog = [("e1", "e3+g3+b3+d4"), ("e1", "e3+g3+b3+d4"), ("e1", "e3+g3+b3+d4"), ("g1", "d3+g3+b3+d4")]
    beat(s, R(0, 24) + R(28, 48), big=True)
    bassline(s, R(0, 24) + R(28, 48), prog, "..x...x...x...x...x...x...x..xx.")
    notes = "e2 e3 e2 g2 . e2 d3 e2 e2 b2 . e3 e2 g2 a2 b2".split()
    for bar in range(48):
        k = 0.5 - 0.5 * np.cos(2 * np.pi * bar / 24)
        for j, n in enumerate(notes):
            if n != ".":
                fc = round(400 + 3600 * k + 500 * (j % 3), -2)
                s.add("acid", bar * 16 + j, tone(midi(n), round(s.step * (1.3 if j % 5 == 0 else 0.7), 4), wave="saw", fc0=fc, fc1=fc * 0.25,
                                                 fdec=0.09, d=0.2, s=0.6, r=0.03, res=2.2))
    for bar in R(8, 24) + R(28, 48):
        for st in (4, 7, 12):
            for n in ("e3", "g3", "b3", "d4"):
                s.add("stab", bar * 16 + st, tone(midi(n), 0.1, **STAB))
    s.drums(R(12, 24) + R(28, 48), "..x..x..x.x..x..", BELL, 0.16, bus="hats", pan=0.4)
    roll(s, 24, 4)
    riser(s, 22, 6)
    for b in (0, 28):
        s.add("drums", b * 16, CRASH, 0.5)
    s.delay("stab", 3, 0.5, 0.5)
    s.delay("acid", 3, 0.3, 0.2)
    mixdown(s, "basement", dict(acid=0.9, stab=0.55))


def hands_up():
    """Hands-up trance for co-op, D minor, 142 BPM."""
    s = Song(142, 64)
    prog = [("d1", "d3+a3+d4+f4"), ("a#0", "d3+a#3+d4+f4"), ("f1", "c3+a3+c4+f4"), ("c1", "c3+g3+c4+e4")]
    beat(s, R(0, 24) + R(32, 64))
    bassline(s, R(0, 24) + R(32, 64), prog, "..o...o...o...o.")
    chords(s, R(0, 24), prog, "x.x.xx.x.x.xx.x.", (900, 4500), 0.8)
    arp(s, R(8, 64), prog, "0123012301230124")
    chords(s, R(24, 32), prog, "x---------------", (1000, 6000))
    roll(s, 28, 4)
    riser(s, 24, 8)
    chords(s, R(32, 64), prog, "x.x.xx.x.x.xx.x.", (7000, 9000))
    tune = ("d5 . d5 . f5 . d5 . a5 . . g5 . . f5 . "
            "d5 . d5 . f5 . d5 . a#5 . . a5 . . g5 . "
            "a5 . a5 . c6 . a5 . f5 . . g5 . . a5 . "
            "g5 . g5 . e5 . c5 . e5 . . f5 . . e5 . ")
    s.line("lead", R(16, 24) + R(32, 64), tune, hold=1.0, **LEAD)
    s.line("lead", R(48, 64), tune, 0.5, shift=-12, hold=1.4, **LEAD)
    for b in (0, 32, 48):
        s.add("drums", b * 16, CRASH, 0.5)
    s.delay("lead", 3, 0.4, 0.4)
    s.delay("pluck", 3, 0.4, 0.35)
    mixdown(s, "hands_up")


def big_room():
    """Bosses: pounding hard trance, C minor, 148 BPM."""
    s = Song(148, 48)
    prog = [("c1", "c3+g3+c4+d#4"), ("c1", "c3+g3+c4+d#4"), ("g#0", "c3+g#3+c4+d#4"), ("a#0", "d3+a#3+d4+f4")]
    beat(s, R(0, 48), big=True)
    s.drums(R(0, 48), "............x.x. ..........x.x.xx", SNARE_FAT, 0.45)
    bassline(s, R(0, 48), prog, ".xxx.xxx.xxx.xxx")
    chords(s, R(0, 16), prog, "x..x..x.x..x..x.", (900, 6000))
    chords(s, R(16, 48), prog, "x..x..x.x..x..x.", (6000, 9000))
    stab = ("c5 . . c5 . . c5 . d#5 . . d5 . . c5 . "
            "c5 . . c5 . . c5 . g5 . . f5 . . d#5 . "
            "c5 . . c5 . . c5 . g#5 . . g5 . . d#5 . "
            "d5 . . d5 . . f5 . a#5 . . g5 . . d5 . ")
    s.line("lead", R(8, 48), stab, hold=0.9, **LEAD)
    arp(s, R(24, 48), prog, "0321032103210321", shift=24)
    riser(s, 12, 4)
    roll(s, 44, 4)
    for b in (0, 16, 32):
        s.add("drums", b * 16, CRASH, 0.55)
    s.delay("lead", 3, 0.35, 0.3)
    mixdown(s, "big_room", dict(drums=2.5), 1.5)


TRACKS = dict(doors_open=doors_open, strobe=strobe, laser_floor=laser_floor,
              basement=basement, hands_up=hands_up, big_room=big_room)

if __name__ == "__main__":
    for t in sys.argv[1:] or TRACKS:
        TRACKS[t]()
