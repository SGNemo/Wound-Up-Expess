"""Rechnet alle Klänge des Spiels aus und legt sie nach app/sounds. Keine Aufnahmen, keine fremden Dateien.

Drei Bausteine: strike() lässt Blech, Messing oder Holz ausschwingen, noise() ist gefiltertes Rauschen
(Dampf, Rollen), put() setzt beides auf die Zeitachse. In Schleifen läuft put() über das Ende
hinaus vorn weiter, darum gibt es dort keine Naht. Am Ende sind alle ähnlich laut, die Lautstärke
im Spiel steht beim Aufruf von Sound.play und Sound.keep.
    python3 tools/sounds.py   (braucht numpy)
"""
import wave
from pathlib import Path
import numpy as np

RATE = 32000
OUT = Path(__file__).parent.parent / "app" / "sounds"
rng = np.random.default_rng(7)


def time(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def noise(seconds, low, high, slope=0.0):
    """Rauschen zwischen low und high Hz mit weichen Rändern. slope < 0 macht es dumpfer. Nahtlos."""
    n = int(seconds * RATE)
    f = np.maximum(np.fft.rfftfreq(n, 1 / RATE), 1.0)
    shape = 1 / np.sqrt(1 + (low / f) ** 6) / np.sqrt(1 + (f / high) ** 6) * (f / 1000) ** slope
    x = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * shape, n)
    return x / np.sqrt(np.mean(x ** 2))


def strike(seconds, partials, knock=0.3, bright=4000):
    """Anschlag: partials sind (Hz, Stärke, Nachklang in Sekunden), dazu ein kurzes Klopfen."""
    t = time(seconds)
    x = sum(a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t / d) for f, a, d in partials)
    x += knock * noise(seconds, 200, bright) * np.exp(-t / 0.006)
    x *= np.minimum(t / 0.0008, 1)
    return x * np.minimum((seconds - t) / 0.02, 1)


def puff(seconds, low, high, rise, fall, slope=-0.4):
    """Dampfstoß."""
    t = time(seconds)
    return noise(seconds, low, high, slope) * (1 - np.exp(-t / rise)) * np.exp(-t / fall) * np.minimum((seconds - t) / 0.02, 1)


def put(target, sound, at, gain=1.0, loop=False):
    start = int(at * RATE)
    spots = start + np.arange(len(sound))
    if loop:
        np.add.at(target, spots % len(target), sound * gain)
    else:
        spots = spots[spots < len(target)]
        target[spots] += sound[:len(spots)] * gain


def room(x, seconds=0.35, wet=0.16):
    """Etwas Nachhall, wie in einem Zimmer voller Holz."""
    t = time(seconds)
    tail = noise(seconds, 200, 3500, -0.5) * np.exp(-t / (seconds / 5)) * np.minimum(t / 0.004, 1)
    tail /= np.sqrt(np.sum(tail ** 2))
    n = len(x) + len(tail)
    return np.concatenate([x, np.zeros(len(tail))]) + wet * np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(tail, n), n)


# --- Lok ---

def chuff(power=1.0):
    """Ein Auspuffschlag: Dampf durch den Schlot, darunter ein weicher Stoß."""
    x = puff(0.42, 140, 1500 + 900 * power, 0.006, 0.075, -0.6)
    t = time(0.42)
    x += 1.3 * np.sin(2 * np.pi * (62 * t + 1.6 * (1 - np.exp(-t / 0.03)))) * np.exp(-t / 0.06)
    x += 0.35 * puff(0.42, 1800, 6000, 0.01, 0.13)
    return x * power


def chuff_loop(beats, seconds):
    x = np.zeros(int(seconds * RATE))
    for i in range(beats):  # vier Schläge je Umdrehung, einer davon kräftiger
        put(x, chuff([1.0, 0.72, 0.86, 0.7][i % 4] * rng.uniform(0.94, 1.04)), i * seconds / beats, loop=True)
    return x + 0.03 * noise(seconds, 900, 5000)


def pull_away():
    """Schwere erste Schläge, die sich bis zum Takt der Schleife (0,3 s) aneinanderdrängen."""
    x = np.zeros(int(5.3 * RATE))
    at, gap, i = 0.05, 0.95, 0
    while at < 4.85:
        fade = 1 - np.clip((at - 3.9) / 1.0, 0, 1) * 0.65
        put(x, chuff([1.25, 0.95, 1.1, 0.9][i % 4] * fade), at)
        at += gap
        gap = 0.3 + (gap - 0.3) * 0.8
        i += 1
    put(x, puff(1.6, 1200, 7000, 0.15, 0.5), 0.0, 0.3)
    return room(x)


def whistle(seconds, tones, breath=0.12):
    """Mehrstimmige Dampfpfeife: zieht beim Öffnen hoch, sackt beim Schließen ab."""
    t = time(seconds)
    left = seconds - t
    pitch = 1 - 0.09 * np.exp(-t / 0.05) - 0.10 * np.exp(-left / 0.06) + 0.003 * np.sin(2 * np.pi * 5.5 * t)
    phase = 2 * np.pi * np.cumsum(pitch) / RATE
    x = sum(a * (np.sin(f * phase) + 0.28 * np.sin(2 * f * phase) + 0.1 * np.sin(3 * f * phase)) for f, a in tones)
    x *= 1 + 0.05 * noise(seconds, 2, 25)
    x += breath * noise(seconds, 700, 5500) * (1 + 2 * np.exp(-t / 0.05))
    return room(x * np.minimum(t / 0.06, 1) * np.clip(left / 0.16, 0, 1) ** 1.5, 0.9, 0.35)


def loco_stop():
    t = time(3.2)
    slow = np.clip(1 - t / 2.5, 0, 1)
    x = np.zeros(len(t))
    # Bremsklötze: enge Rauschbänder, die tiefer werden und kurz vor dem Halt am lautesten sind
    loud = np.clip(t / 0.8, 0, 1) * np.clip((2.55 - t) / 0.25, 0, 1)
    for f, a in [(1180, 0.5), (1905, 0.32), (2630, 0.14)]:
        phase = 2 * np.pi * np.cumsum(f * (0.93 + 0.07 * slow) + 14 * noise(3.2, 3, 40)) / RATE
        x += a * np.sin(phase) * loud * (0.7 + 0.3 * np.sin(2 * np.pi * np.cumsum(3 + 9 * slow) / RATE))
    x += 0.7 * noise(3.2, 60, 380, -0.5) * slow * np.minimum(t / 0.25, 1)
    put(x, clank(), 2.5, 0.8)
    put(x, puff(0.68, 900, 7000, 0.02, 0.2), 2.52, 0.9)
    return room(x)


def guard_whistle():
    t = time(0.75)
    pea = np.sin(2 * np.pi * 34 * t)
    x = np.sin(2 * np.pi * np.cumsum(2350 + 95 * pea) / RATE) * (0.65 + 0.35 * pea) + 0.08 * noise(0.75, 1800, 7000)
    return room(x * np.minimum(t / 0.02, 1) * np.clip((0.75 - t) / 0.07, 0, 1), 0.6, 0.3)


def safety_valve():
    t = time(2.6)
    x = noise(2.6, 1100, 7000, -0.3) * (1 + 0.15 * noise(2.6, 8, 60)) + 0.25 * noise(2.6, 150, 500)
    return x * np.minimum(t / 0.05, 1) * np.exp(-np.maximum(t - 0.9, 0) / 0.45) * np.clip((2.6 - t) / 0.2, 0, 1)


# --- Schienen und Bahnsteig ---

def rail_loop(seconds, bays, low, roll):
    """Rollen auf Dielen und Blech, je Schienenstoß zweimal zwei Schläge."""
    x = roll * noise(seconds, 45, low, -0.6) + roll * 0.14 * noise(seconds, 700, 2400, -0.4)
    bay = seconds / bays
    for i in range(bays):
        for at, gain in [(0.0, 1.0), (0.11, 0.75), (0.5, 0.85), (0.61, 0.65)]:
            f = rng.uniform(0.96, 1.04)
            hit = strike(0.25, [(96 * f, 1.0, 0.05), (212 * f, 0.55, 0.035), (640 * f, 0.22, 0.018), (1490 * f, 0.1, 0.012)], 0.18, 2200)
            put(x, hit, (i + at) * bay, 1.5 * gain * rng.uniform(0.85, 1.0), loop=True)
    return x


def platform():
    """Stehende Lok: Dampf zischelt im Atemtakt, Blech knackt beim Abkühlen."""
    t = time(8.0)
    x = noise(8.0, 700, 4500, -0.6) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 2.0) ** 2) * 0.5 + 0.5 * noise(8.0, 60, 260, -0.5)
    for i in range(9):
        f = rng.uniform(1500, 3400)
        put(x, strike(0.2, [(f, 1.0, 0.02), (f * 1.52, 0.5, 0.012)], 0.1), rng.uniform(0, 8), rng.uniform(0.4, 1.1), loop=True)
    return x


# --- Blech, Messing, Holz ---

def clank():
    return strike(0.6, [(287, 1.0, 0.09), (613, 0.8, 0.12), (1129, 0.6, 0.1), (1874, 0.45, 0.07), (2931, 0.25, 0.05)], 0.7)


def coupling():
    x = np.zeros(int(0.7 * RATE))
    put(x, clank(), 0.0, 0.6)
    put(x, clank(), 0.085)
    return room(x)


def door_slam():
    x = np.zeros(int(0.6 * RATE))
    put(x, strike(0.5, [(74, 1.6, 0.07), (143, 1.0, 0.06), (318, 0.4, 0.04), (820, 0.15, 0.03)], 0.9, 1800), 0.05)
    put(x, latch(), 0.0, 0.35)
    put(x, latch(), 0.13, 0.25)
    return room(x)


def latch():
    x = np.zeros(int(0.16 * RATE))
    put(x, strike(0.1, [(1420, 0.7, 0.012), (2650, 0.6, 0.01), (4100, 0.3, 0.007)], 0.5, 6000), 0.0, 0.6)
    put(x, strike(0.12, [(980, 0.9, 0.018), (2210, 0.6, 0.014), (3730, 0.3, 0.009)], 0.6, 5000), 0.035)
    return x


def ratchet(teeth, gap, first=0.0, weight=1.0):
    x = np.zeros(int((first + teeth * gap + 0.12) * RATE))
    for i in range(teeth):
        f = rng.uniform(0.95, 1.05)
        put(x, strike(0.09, [(1650 * f, 0.7, 0.012), (3080 * f, 0.45, 0.008), (540 * f, 0.6 * weight, 0.015)], 0.4, 5000), first + i * gap, rng.uniform(0.75, 1.0))
    return x


def lever(notches, heavy):
    """Hebel: läuft über die Raste und schlägt unten an."""
    x = np.zeros(int(0.65 * RATE))
    put(x, ratchet(notches, 0.045), 0.0, 0.5)
    end = notches * 0.045 + 0.03
    put(x, strike(0.4, [(168 * heavy, 1.2, 0.05), (447 * heavy, 0.8, 0.06), (1210 * heavy, 0.4, 0.05), (2240 * heavy, 0.2, 0.04)], 0.7, 3000), end)
    return room(x, 0.25, 0.12)


def bell(base, seconds, ring):
    """Glocke: leicht unreine Teiltöne, die hohen verklingen zuerst."""
    parts = [(0.5, 0.35, 1.0), (1.0, 1.0, 0.9), (1.19, 0.5, 0.6), (1.5, 0.35, 0.5), (2.0, 0.6, 0.45), (2.74, 0.35, 0.28), (3.76, 0.22, 0.18), (5.1, 0.12, 0.1)]
    return strike(seconds, [(base * r * d, a / 2, ring * s) for r, a, s in parts for d in (0.9988, 1.0012)], 0.15, 6000)


def hour_chime():
    x = np.zeros(int(4.0 * RATE))
    put(x, bell(587, 3.9, 0.9), 0.0)
    put(x, bell(440, 3.4, 1.0), 0.55)
    return room(x, 0.9, 0.2)


def clockwork():
    """Laufwerk: acht Schläge je Sekunde, dazu surrende Räder."""
    x = 0.05 * noise(4.0, 500, 2600, -0.5)
    for i in range(32):
        tone = [1.0, 0.82, 0.93, 0.8][i % 4]
        put(x, strike(0.08, [(2150 * tone, 0.7, 0.009), (3900 * tone, 0.35, 0.006), (760 * tone, 0.5, 0.012)], 0.3, 5000), i / 8, [1.0, 0.6, 0.8, 0.6][i % 4] * rng.uniform(0.9, 1.0), loop=True)
    return x


def piston():
    x = np.zeros(int(0.6 * RATE))
    put(x, strike(0.4, [(88, 1.5, 0.06), (231, 0.8, 0.05), (702, 0.3, 0.04)], 0.6, 2000), 0.0)
    put(x, puff(0.55, 600, 5500, 0.008, 0.11), 0.02, 0.55)
    return x


def ball():
    """Kugel im Kessel, zwei Umläufe je Sekunde."""
    t = time(2.0)
    return noise(2.0, 260, 1900, -0.5) * (0.62 + 0.38 * np.sin(2 * np.pi * 2 * t)) + 0.35 * noise(2.0, 90, 240)


SOUNDS = {
    "chuff": lambda: chuff_loop(8, 2.4), "chuff_slow": lambda: chuff_loop(4, 2.8), "chuff_quick": lambda: chuff_loop(12, 2.0),
    "rail_slow": lambda: rail_loop(6.0, 3, 260, 0.35), "rail_fast": lambda: rail_loop(4.8, 4, 420, 0.6), "rail_quick": lambda: rail_loop(4.2, 6, 560, 0.85),
    "platform": platform, "clockwork": clockwork, "ball": ball,
    "pull_away": pull_away, "loco_stop": loco_stop, "safety_valve": safety_valve, "guard_whistle": guard_whistle,
    "chime_whistle": lambda: whistle(1.7, [(392, 1.0), (494, 0.8), (587, 0.75), (784, 0.5)]),
    "whistle": lambda: whistle(0.8, [(494, 1.0), (622, 0.8), (740, 0.6)]),
    "coupling": coupling, "door_slam": door_slam, "latch": latch,
    "gear_engage": lambda: ratchet(5, 0.04, weight=1.6), "lever_throw": lambda: lever(3, 1.0), "lever_pull": lambda: lever(5, 0.8),
    "steam_burst": lambda: puff(0.7, 700, 7000, 0.012, 0.14), "piston": piston,
    "brass": lambda: room(strike(0.9, [(341, 1.0, 0.2), (912, 0.8, 0.17), (1683, 0.5, 0.12), (2790, 0.35, 0.08), (4310, 0.15, 0.05)], 0.5)),
    "bell": lambda: bell(1046, 1.6, 0.38), "hour_chime": hour_chime,
    "tick": lambda: strike(0.09, [(2480, 0.8, 0.009), (4130, 0.4, 0.006), (1130, 0.35, 0.008)], 0.4, 6000),
    "tock": lambda: strike(0.16, [(690, 1.0, 0.02), (1420, 0.5, 0.014), (2480, 0.25, 0.008)], 0.4, 3500),
    "button": lambda: strike(0.18, [(3120, 0.6, 0.024), (5230, 0.35, 0.016), (1190, 0.4, 0.011)], 0.2, 7000),
    "ui_confirm": lambda: strike(0.2, [(880, 0.6, 0.03), (1760, 0.4, 0.022), (2930, 0.2, 0.012)], 0.35, 4500),
    "ui_cancel": lambda: strike(0.2, [(587, 0.7, 0.03), (1210, 0.4, 0.02), (2050, 0.2, 0.01)], 0.35, 3500),
}


def write(name, x):
    """Gleicht die Lautheit an: gemessen wird die lauteste Zehntelsekunde, nicht der leere Rest."""
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    x = np.fft.irfft(np.fft.rfft(x) * (f > 30), len(x))  # unhörbar Tiefes und Gleichanteil weg
    size = min(len(x), RATE // 10)
    blocks = [np.sqrt(np.mean(x[i:i + size] ** 2)) for i in range(0, len(x) - size + 1, size // 2)]
    x = x * 10 ** (-17 / 20) / max(blocks)
    peak = np.max(np.abs(x))
    if peak > 0.8:  # Spitzen weich abrunden statt alles leiser zu machen
        x = np.where(np.abs(x) > 0.5, np.sign(x) * (0.5 + 0.4 * np.tanh((np.abs(x) - 0.5) / 0.4)), x)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((x * 32000).astype("<i2").tobytes())
    print(f"{name:14} {len(x) / RATE:5.2f} s  Spitze {np.max(np.abs(x)):.2f}")


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for name, make in SOUNDS.items():
        write(name, make())
