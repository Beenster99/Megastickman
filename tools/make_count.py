#!/usr/bin/env python3
"""Makes the countdown beep, audio/sfx/count_1.wav. The game plays it an octave up for "go"."""
import pathlib, wave
import numpy as np

RATE = 44100
t = np.arange(int(RATE * 0.42)) / RATE
env = np.minimum(t / 0.004, 1.0) * np.exp(-t * 9.0)
tone = sum(np.sin(2 * np.pi * 440 * k * t) * a for k, a in ((1, 1.0), (2, 0.45), (3, 0.3), (5, 0.12)))
thump = np.sin(2 * np.pi * (70 * t + 60 * (1 - np.exp(-t * 40)) / 40)) * np.exp(-t * 22)
x = np.tanh(1.3 * (0.6 * tone * env + 0.7 * thump)) * np.minimum((t[-1] - t) / 0.03, 1.0)
with wave.open(str(pathlib.Path(__file__).resolve().parents[1] / "audio/sfx/count_1.wav"), "wb") as f:
    f.setnchannels(1)
    f.setsampwidth(2)
    f.setframerate(RATE)
    f.writeframes((x / abs(x).max() * 0.6 * 32767).astype("<i2").tobytes())
