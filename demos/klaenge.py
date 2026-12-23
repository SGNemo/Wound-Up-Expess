"""Rechnet die Klänge aus, die nur die Demos brauchen. python3 demos/klaenge.py (braucht numpy)"""
import wave
from pathlib import Path
import numpy as np
RATE = 32000
rng = np.random.default_rng(4)
t = lambda s: np.arange(int(s * RATE)) / RATE

def save(name, x):
    x = x / max(1e-6, np.max(np.abs(x))) * 0.7
    with wave.open(str(Path(__file__).parent / "sounds" / f"{name}.wav"), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE)
        f.writeframes((x * 32000).astype("<i2").tobytes())

def bell(f, s, fall): return sum(g * np.sin(2 * np.pi * f * r * t(s)) * np.exp(-t(s) * (1 + r) / fall) for r, g in [(1, 1), (2.76, .5), (5.4, .25)])
x = t(3.0); save("sirene", np.tanh(3 * np.sin(2 * np.pi * np.cumsum(560 + 190 * np.sin(2 * np.pi * x / 1.5)) / RATE)))
x = t(0.25); save("muenze", bell(1900, 0.25, 0.22) + 0.8 * np.pad(bell(2500, 0.17, 0.3), (int(.08 * RATE), 0))[:len(x)][:len(x)] if False else bell(1900, 0.25, 0.22))
x = t(0.12); save("plopp", np.sin(2 * np.pi * np.cumsum(260 + 700 * x / 0.12) / RATE) * np.exp(-x / 0.03))
x = t(0.5); save("summer", np.sign(np.sin(2 * np.pi * 110 * x)) * 0.5 + 0.3 * np.sign(np.sin(2 * np.pi * 117 * x)))
x = t(0.45); save("ding", bell(1320, 0.45, 0.4))
x = t(1.2); n = np.convolve(rng.standard_normal(len(x)), np.ones(9) / 9, "same"); save("rakete", n * np.exp(-((x - .02) / .3)) + 0.4 * n * (x > .3) * np.exp(-(x - .3) / .25) * (rng.random(len(x)) > .6))
# Drehorgel: 8 Takte im Dreiviertel, läuft im Kreis
notes = [0, 4, 7, 12, 7, 4, 2, 5, 9, 14, 9, 5, 4, 7, 11, 16, 11, 7, 5, 9, 12, 7, 11, 14]
beat = 0.3; out = np.zeros(int(len(notes) * beat * RATE))
def pipe(f, s): return sum(np.sin(2 * np.pi * f * k * t(s) + 0.25 * np.sin(2 * np.pi * 6 * t(s))) / k ** 1.3 for k in (1, 2, 3, 4)) * np.minimum(t(s) / .02, 1) * np.minimum((s - t(s)) / .05, 1)
for i, k in enumerate(notes):
    a = int(i * beat * RATE); p = pipe(392 * 2 ** (k / 12), beat); out[a:a + len(p)] += p
    if i % 3 == 0:
        p = pipe(98 * 2 ** (([0, 0, 5, 5, 7, 7, 5, 7][i // 3]) / 12), beat * .9); out[a:a + len(p)] += 1.3 * p
save("orgel", out)
