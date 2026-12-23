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
x = t(0.25); save("muenze", bell(1900, 0.25, 0.22))
x = t(0.12); save("plopp", np.sin(2 * np.pi * np.cumsum(260 + 700 * x / 0.12) / RATE) * np.exp(-x / 0.03))
x = t(0.5); save("summer", np.sign(np.sin(2 * np.pi * 110 * x)) * 0.5 + 0.3 * np.sign(np.sin(2 * np.pi * 117 * x)))
x = t(0.45); save("ding", bell(1320, 0.45, 0.4))
x = t(1.2); n = np.convolve(rng.standard_normal(len(x)), np.ones(9) / 9, "same"); save("rakete", n * np.exp(-((x - .02) / .3)) + 0.4 * n * (x > .3) * np.exp(-(x - .3) / .25) * (rng.random(len(x)) > .6))

# ---- Waldlichtung: Tiere, Fahrzeuge, Krach ----

def low(x, cut):
    f = np.fft.rfft(x); w = np.fft.rfftfreq(len(x), 1 / RATE)
    return np.fft.irfft(f / np.sqrt(1 + (w / cut) ** 6), len(x))

def tone(freq, wave="saw"):
    phase = np.cumsum(freq) / RATE
    return 2 * (phase % 1) - 1 if wave == "saw" else np.sin(2 * np.pi * phase)

def noise(s): return rng.standard_normal(int(s * RATE))
def part(s, *spots):  # Klänge an Zeitpunkte legen
    out = np.zeros(int(s * RATE))
    for at, y in spots:
        i = int(at * RATE); y = y[:len(out) - i]; out[i:i + len(y)] += y
    return out

def cluck(f, s):
    x = t(s); y = tone(f * (1 + 0.5 * np.sin(np.pi * x / s))) * np.sin(np.pi * x / s) ** 0.6
    return low(y, 2600) - low(y, 500)
save("gacker_1", part(0.7, (0, cluck(420, .07)), (.13, cluck(440, .07)), (.27, cluck(430, .08)), (.4, cluck(640, .26) * 1.4)))
save("gacker_2", part(0.4, (0, cluck(470, .08)), (.16, cluck(520, .14))))
x = t(0.34); save("quietsch", low(tone(900 + 700 * np.sin(np.pi * x / .34) + 60 * np.sin(2 * np.pi * 31 * x)), 4200) * np.sin(np.pi * x / .34) ** .5)
x = t(1.0)  # Einzylinder, nahtlos: 24 Zündungen
puffs = np.exp(-((x * 24) % 1) * 7); save("motor", low(noise(1.0) * puffs, 700) * 2 + 0.7 * np.sin(2 * np.pi * 48 * x) * puffs + 0.25 * np.sin(2 * np.pi * 96 * x))
x = t(0.55); save("hupe", low(tone(np.full(len(x), 311.0)) + tone(np.full(len(x), 392.0)), 1900) * np.minimum(x / .02, 1) * np.minimum((.55 - x) / .06, 1))
x = t(1.5); save("glocke", sum(g * np.sin(2 * np.pi * 620 * r * x) * np.exp(-x * d) for r, g, d in [(1, 1, 2.2), (2.0, .6, 3), (2.4, .5, 4), (3.0, .35, 5), (5.2, .25, 9)]))
x = t(1.3); save("bumm", low(noise(1.3), 420) * np.exp(-x / .22) * 5 + np.sin(2 * np.pi * np.cumsum(90 * np.exp(-x * 6) + 32) / RATE) * np.exp(-x / .3) * 1.4 + noise(1.3) * np.exp(-x / .03) * .5)
x = t(0.3); save("schmatz", part(.3, *[(k * .1, (low(noise(.07), 1500) - low(noise(.07), 300)) * np.sin(np.pi * t(.07) / .07)) for k in range(3)]))
x = t(1.1); save("zisch", (noise(1.1) - low(noise(1.1), 2500)) * np.minimum(x / .05, 1) * np.exp(-x / .35))
save("klick", part(.3, (0, noise(.012) * np.exp(-t(.012) / .003)), (.09, noise(.03) * np.exp(-t(.03) / .008) * .7)))
x = t(1.6); wail = tone(320 + 260 * np.sin(np.pi * x / 1.6) + 14 * np.sin(2 * np.pi * 7 * x)) + tone(327 + 240 * np.sin(np.pi * x / 1.6))
save("spuk", low(wail, 1400) * np.minimum(x / .03, 1) * np.exp(-x / .8) + low(noise(1.6), 800) * np.exp(-x / .5) * 2)

# ---- Band: vier Spuren, gleich lang, laufen übereinander (Am, G, F, E, Polka) ----
BEAT = 60 / 132; BARS = 16; LONG = BARS * 2 * BEAT
CHORDS = [("A", 57, 0), ("A", 57, 0), ("G", 55, 1), ("G", 55, 1), ("F", 53, 1), ("F", 53, 1), ("E", 52, 1), ("E", 52, 1)] * 2
hz = lambda n: 440 * 2 ** ((n - 69) / 12)

def loop(*spots):
    out = np.zeros(int(LONG * RATE))
    for at, y in spots:
        i = int(at * RATE) % len(out); idx = (i + np.arange(len(y))) % len(out); np.add.at(out, idx, y)
    return out

def pluck(f, s, bright=.5):  # Karplus-Strong
    n = int(RATE / f); ring = rng.uniform(-1, 1, n); out = np.zeros(int(s * RATE)); last = 0.0
    for i in range(0, len(out), n):
        ring = .996 * (bright * ring + (1 - bright) * np.roll(ring, 1)); m = min(n, len(out) - i); out[i:i + m] = ring[:m]
    return out * np.minimum((s - t(s)[:len(out)]) / .03, 1)

kick = np.sin(2 * np.pi * np.cumsum(120 * np.exp(-t(.22) * 22) + 46) / RATE) * np.exp(-t(.22) / .07)
snare = (noise(.16) * .6 + np.sin(2 * np.pi * 190 * t(.16)) * .5) * np.exp(-t(.16) / .045)
hat = (lambda n: n - low(n, 6000))(noise(.05)) * np.exp(-t(.05) / .012)
drums = []
for bar in range(BARS):
    for k in range(4):
        at = (bar * 2 + k * .5) * BEAT
        drums.append((at, hat * (.5 if k % 2 else .3)))
        drums.append((at, kick if k % 2 == 0 else snare * .7))
    if bar % 4 == 3: drums += [((bar * 2 + 1 + k * .25) * BEAT, snare * (.4 + .15 * k)) for k in range(4)]
save("band_0", loop(*drums))
bass, chop = [], []
for bar, (_, root, major) in enumerate(CHORDS):
    for k, n in enumerate([root - 12, root - 5 - 12 + 12 * 0]):
        x = t(BEAT * .8); f = hz(n)
        bass.append(((bar * 2 + k) * BEAT, sum(np.sin(2 * np.pi * f * h * x) * g for h, g in [(1, 1), (2, .5), (3, .25)]) * np.exp(-x / .2) * np.minimum(x / .008, 1)))
    for k in range(2):
        for j, step in enumerate([0, 3 + major, 7, 12]):
            chop.append(((bar * 2 + k + .5) * BEAT + j * .008, pluck(hz(root + step), .3)))
save("band_1", loop(*bass)); save("band_2", low(loop(*chop), 5000))
TUNE = [(0, 76, 1), (1, 72, .5), (1.5, 74, .5), (2, 76, .5), (2.5, 77, .5), (3, 76, 1), (4, 74, 1), (5, 71, .5), (5.5, 72, .5), (6, 74, .5), (6.5, 76, .5), (7, 74, 1),
        (8, 72, 1), (9, 69, .5), (9.5, 71, .5), (10, 72, .5), (10.5, 74, .5), (11, 72, 1), (12, 71, .5), (12.5, 72, .5), (13, 71, .5), (13.5, 69, .5), (14, 68, 1), (15, 71, 1),
        (16, 81, 1), (17, 76, .5), (17.5, 77, .5), (18, 76, .5), (18.5, 74, .5), (19, 72, 1), (20, 79, 1), (21, 74, .5), (21.5, 76, .5), (22, 74, .5), (22.5, 72, .5), (23, 71, 1),
        (24, 77, 1), (25, 72, .5), (25.5, 74, .5), (26, 72, .5), (26.5, 71, .5), (27, 69, 1), (28, 71, .5), (28.5, 74, .5), (29, 72, .5), (29.5, 71, .5), (30, 69, 1.6)]
reed = []
for at, n, s in TUNE:
    x = t(s * BEAT * .92); y = 0
    for off, g in [(-.002, .5), (.0022, .5)]:
        y = y + g * sum(np.sin(2 * np.pi * hz(n) * (1 + off) * h * x) / h ** 1.5 for h in range(1, 8))
    reed.append((at * BEAT, y * np.minimum(x / .02, 1) * np.minimum((x[-1] - x) / .04, 1)))
save("band_3", low(loop(*reed), 5200))
