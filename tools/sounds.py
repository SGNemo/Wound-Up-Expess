"""Rechnet alle Klänge des Spiels aus und legt sie nach app/sounds. Keine Aufnahmen, keine fremden Dateien.

Der Zug ist genietet und geschweißt, also klingt alles nach schwerer Maschine: Gusseisen, Bolzen, Ketten,
Dampf. Keine Glöckchen, keine Melodien, nichts, was hell nachklingelt. Der Automat ist ein Kessel: Er
atmet, brennt und brummt, seine Schläge sind dumpf und schwer.

Bausteine: iron() schlägt ein Stück Eisen an, thud() eine gedämpfte Masse, breath() ist Luft, die
durch den Kessel zieht, horn() Dampf in einem dicken Rohr, noise() ist gefiltertes Rauschen (Dampf, Rollen,
Schleifen), put() setzt beides auf die Zeitachse. In Schleifen läuft put() über das Ende
hinaus vorn weiter, darum gibt es dort keine Naht. Am Ende sind alle ähnlich laut, die Lautstärke
im Spiel steht beim Aufruf von Sound.play und Sound.keep.
    python3 tools/sounds.py   (braucht numpy)
"""
import wave
import zlib
from pathlib import Path
import numpy as np

RATE = 32000
OUT = Path(__file__).parent.parent / "app" / "sounds"
rng = np.random.default_rng()


def time(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def noise(seconds, low, high, slope=0.0):
    """Rauschen zwischen low und high Hz mit weichen Rändern. slope < 0 macht es dumpfer. Nahtlos."""
    n = int(seconds * RATE)
    f = np.maximum(np.fft.rfftfreq(n, 1 / RATE), 1.0)
    shape = 1 / np.sqrt(1 + (low / f) ** 6) / np.sqrt(1 + (f / high) ** 6) * (f / 1000) ** slope
    x = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * shape, n)
    return x / np.sqrt(np.mean(x ** 2))


def iron(seconds, low, ring, mass=1.0, grit=0.6, bright=2600, loose=0):
    """Schlag auf Eisen. low: tiefste Eigenschwingung in Hz (großes Teil = tief), ring: Nachklang in
    Sekunden, mass: dumpfer Stoß darunter, grit: Anteil des Aufpralls, loose: so viele lose Teile scheppern nach."""
    t = time(seconds)
    x = np.zeros(len(t))
    # Dichte, schiefe Eigenschwingungen wie bei einer Platte: keine sticht als Ton heraus
    f = low
    while f < 7000:
        strength = rng.uniform(0.4, 1.0) * min(1.0, f / (3.0 * low)) / (1 + (f / (1.5 * bright)) ** 2)
        x += strength * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t * (1 + (f / 1300) ** 0.8) / ring)
        f += low * rng.uniform(0.35, 0.95)
    x /= np.max(np.abs(x))
    x += grit * 0.5 * noise(seconds, low, bright * 1.6, -0.5) * np.exp(-t / 0.009)
    x += mass * 0.26 * noise(seconds, 55, 190, -0.3) * np.exp(-t / 0.045)
    for i in range(loose):
        part = iron(min(0.12, seconds / 3), low * rng.uniform(2.0, 3.4), ring * 0.4, 0.0, 0.8, bright)
        put(x, part, 0.018 + 0.03 * i + rng.uniform(0, 0.012), 0.42 * 0.72 ** i)
    x = np.tanh(1.5 * x)  # hart angeschlagen verzerrt Eisen
    return x * np.minimum(t / 0.0012, 1) * np.minimum((seconds - t) / 0.02, 1)


def puff(seconds, low, high, rise, fall, slope=-0.4):
    """Dampfstoß."""
    t = time(seconds)
    return noise(seconds, low, high, slope) * (1 - np.exp(-t / rise)) * np.exp(-t / fall) * np.minimum((seconds - t) / 0.02, 1)


def thud(seconds, body, fall, touch=0.5, dull=900, weight=1.0):
    """Schwere Masse schlägt an und klingt nicht nach: Der Ton sackt beim Aufprall ab, wie bei allem,
    was nachgibt. body: Tonhöhe in Hz, fall: Ausklang in Sekunden, touch: Aufprall, dull: Obergrenze davon."""
    t = time(seconds)
    phase = 2 * np.pi * np.cumsum(body * (1 + 0.55 * np.exp(-t / 0.018))) / RATE
    x = np.zeros(len(t))
    for ratio, gain in [(1.0, 1.0), (1.62, 0.8), (2.37, 0.7), (3.4, 0.5), (4.7, 0.32), (6.3, 0.18)]:
        x += gain * np.sin(ratio * rng.uniform(0.96, 1.04) * phase + rng.uniform(0, 1)) * np.exp(-t * ratio ** 0.6 / fall)
    x += touch * noise(seconds, 150, dull, -0.5) * np.exp(-t / 0.02)
    x += 0.25 * weight * noise(seconds, 40, 160, -0.3) * np.exp(-t / (1.6 * fall))
    x = np.tanh(1.3 * x)
    return x * np.minimum(t / 0.002, 1) * np.minimum((seconds - t) / 0.03, 1)


def breath(seconds, path, width=0.5):
    """Luft im Kessel: Rauschen, dessen Klangfarbe dem Weg folgt. path: Punkte (Sekunde, Hz), width: klein = hohler."""
    t = time(seconds)
    middle = np.exp(np.interp(t, [p[0] for p in path], [np.log(p[1]) for p in path]))
    x = rng.standard_normal(len(t))
    low = band = 0.0
    out = np.zeros(len(t))
    for i, f in enumerate(2 * np.sin(np.pi * middle / RATE)):  # Filter, das sich beim Rechnen verstimmt
        low += f * band
        band += f * (x[i] - low - 2 * width * band)
        out[i] = band + 0.5 * low
    smooth = np.sqrt(np.convolve(out ** 2, np.ones(1600) / 1600, "same")) + 1e-6
    return out / smooth


def horn(seconds, tones, rise, fall, air=0.5):
    """Dampf in dicken Rohren, wie ein fernes Schiffshorn: tief, rau, jedes Rohr zittert für sich."""
    t = time(seconds)
    x = np.zeros(len(t))
    for f, gain in tones:
        for part in range(1, 7):
            drift = 1 + 0.004 * noise(seconds, 0.5, 5) - 0.05 * np.exp(-t / 0.09)
            shake = 1 + 0.22 * noise(seconds, 3, 30)
            x += gain / part ** 1.5 * shake * np.sin(2 * np.pi * f * part * np.cumsum(drift) / RATE + rng.uniform(0, 6))
    x = np.tanh(0.8 * x) + air * noise(seconds, 120, 1400, -0.7)
    return x * (1 - np.exp(-t / rise)) * np.exp(-np.maximum(t - 3 * rise, 0) / fall) * np.clip((seconds - t) / 0.25, 0, 1)


def crackle(target, count, loop=False, until=None):
    """Brennende Kohle: viele kleine dumpfe Knacker, ab und zu springt ein Brocken."""
    end = until or len(target) / RATE
    for _ in range(count):
        size = min(rng.lognormal(0, 0.7), 4.0)
        long = rng.uniform(0.012, 0.035)
        t = time(long)
        pop = noise(long, 250, rng.uniform(900, 2400), -0.4) * np.exp(-t / (long / 5)) * np.minimum(t / 0.001, 1)
        put(target, pop, rng.uniform(0, end), 0.3 * size, loop)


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
    x += 0.9 * puff(0.42, 38, 130, 0.008, 0.07)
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
    # Gusseiserne Klötze auf dem Rad: raues Schleifen, erst ganz am Ende ein Rest Quietschen
    turn = 0.6 + 0.4 * np.sin(2 * np.pi * np.cumsum(2 + 7 * slow) / RATE)
    loud = np.clip(t / 0.7, 0, 1) * np.clip((2.55 - t) / 0.2, 0, 1)
    x += 0.55 * noise(3.2, 320, 1300, -0.5) * turn * loud
    x += 0.16 * noise(3.2, 1650, 1950) * np.clip((t - 1.2) / 1.0, 0, 1) * loud
    x += 0.7 * noise(3.2, 60, 380, -0.5) * slow * np.minimum(t / 0.25, 1)
    put(x, clank(), 2.5, 0.9)
    put(x, puff(0.68, 900, 7000, 0.02, 0.2), 2.52, 0.9)
    return room(x)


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
            hit = iron(0.25, 105 * f, 0.05, 1.3, 0.3, 700)
            put(x, hit, (i + at) * bay, 0.95 * gain * rng.uniform(0.85, 1.0), loop=True)
    return x


def platform():
    """Stehende Lok: Dampf zischelt im Atemtakt, Blech knackt beim Abkühlen."""
    t = time(8.0)
    x = noise(8.0, 700, 4500, -0.6) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 2.0) ** 2) * 0.5 + 0.5 * noise(8.0, 60, 260, -0.5)
    for i in range(9):
        put(x, iron(0.15, rng.uniform(420, 800), 0.03, 0.1, 0.4), rng.uniform(0, 8), rng.uniform(0.2, 0.6), loop=True)
    return x


# --- Mechanik ---

def clank():
    """Puffer auf Puffer."""
    return iron(0.7, 150, 0.16, 1.5, 0.8, 1900, loose=3)


def coupling():
    x = np.zeros(int(0.75 * RATE))
    put(x, clank(), 0.0, 0.5)
    put(x, clank(), 0.11)
    return room(x)


def door_slam():
    """Schwere Schiebetür: rollt, schlägt an, der Riegel fällt."""
    x = np.zeros(int(1.0 * RATE))
    put(x, noise(0.35, 90, 900, -0.5) * np.linspace(0.1, 0.35, int(0.35 * RATE)), 0.0)
    put(x, iron(0.55, 85, 0.13, 1.8, 0.7, 900, loose=2), 0.35)
    put(x, bolt(), 0.56, 0.55)
    return room(x)


def bolt(low=260):
    """Ein Riegel schiebt vor und sitzt."""
    x = np.zeros(int(0.3 * RATE))
    put(x, noise(0.05, 500, 2600, -0.4) * 0.22, 0.0)
    put(x, iron(0.24, low, 0.045, 1.0, 0.9, 1700), 0.045)
    return x


def pawl(teeth=3, gap=0.085):
    """Die Sperrklinke am großen Federhaus: kleine Zähne laufen durch, dann fällt sie schwer ein."""
    x = np.zeros(int((teeth * gap + 0.6) * RATE))
    for i in range(teeth):
        put(x, iron(0.12, 380 * rng.uniform(0.95, 1.05), 0.025, 0.5, 0.9, 1800), i * gap, 0.4)
    put(x, iron(0.55, 135, 0.09, 1.6, 0.8, 1500, loose=1), teeth * gap)
    return x


def winding():
    """Aufziehen vor der Abfahrt: vier Züge am Schlüssel, die Feder ächzt immer straffer."""
    x = np.zeros(int(2.9 * RATE))
    for i in range(4):
        at = 0.62 * i
        t = time(0.5)
        strain = noise(0.5, 70 + 12 * i, 330 + 50 * i, -0.4) * (0.6 + 0.4 * noise(0.5, 12, 45)) * np.sin(np.pi * t / 0.5) ** 2
        put(x, strain, at, 0.2 + 0.05 * i)
        put(x, pawl(3, 0.1), at + 0.12, 0.85 + 0.05 * i)
    return room(x, 0.4, 0.2)


def lever(notches, low):
    """Stellhebel: Gestänge rasselt über die Rasten und schlägt unten an."""
    x = np.zeros(int(0.85 * RATE))
    for i in range(notches):
        put(x, iron(0.1, 330 * rng.uniform(0.94, 1.06), 0.022, 0.4, 0.9, 1700), i * 0.055, 0.35)
    end = notches * 0.055 + 0.04
    put(x, iron(0.5, low, 0.08, 1.6, 0.8, 1400, loose=2), end)
    return room(x, 0.25, 0.12)


def fire():
    """Das Feuer im Kessel: zieht, flackert und knackt."""
    x = 0.55 * noise(8.0, 45, 210, -0.5) * (1 + 0.35 * noise(8.0, 0.4, 5)) + 0.3 * noise(8.0, 250, 1100, -0.7) * (1 + 0.5 * noise(8.0, 1, 9))
    crackle(x, 95, loop=True)
    return x


def reels():
    """Fünf schwere Walzen in fettigen Lagern: ein Brummen, das sich dreht, darin schlägt es dumpf im Takt."""
    t = time(3.0)
    turn = 0.75 + 0.25 * np.sin(2 * np.pi * 4 * t) + 0.12 * np.sin(2 * np.pi * 9 * t + 1)
    x = 0.6 * noise(3.0, 48, 300, -0.5) * turn + 0.3 * noise(3.0, 250, 1000, -0.8) * turn
    for part, gain in [(58, 0.4), (87, 0.3), (116, 0.25), (174, 0.16), (232, 0.1)]:  # Zahneingriff, geht in 3 s auf
        x += gain * np.sin(2 * np.pi * part * t + 0.8 * np.sin(2 * np.pi * 4 * t + part)) * turn
    for i in range(36):
        put(x, thud(0.11, 165 * rng.uniform(0.85, 1.15), 0.02, 0.5, 800, 0.4), (i + rng.uniform(-0.1, 0.1)) / 12, rng.uniform(0.35, 0.6) * (1.5 if i % 3 == 0 else 1), loop=True)
    return x


def slot_pull():
    """Der Hebel fällt, der Kessel holt Luft: Zug nach oben, dann packen die Walzen zu."""
    x = np.zeros(int(1.1 * RATE))
    for i in range(2):
        put(x, thud(0.12, 210, 0.022, 0.8, 1100, 0.4), 0.06 * i, 0.4)
    put(x, thud(0.5, 78, 0.085, 0.7, 900), 0.15)
    t = time(0.8)
    put(x, breath(0.8, [(0, 170), (0.45, 620), (0.8, 260)], 0.45) * np.sin(np.pi * np.clip(t / 0.8, 0, 1)) ** 1.5, 0.16, 0.3)
    return room(x, 0.3, 0.14)


def reel_stop():
    """Die Walze läuft in den Klotz: ein satter Schlag, der Kasten gibt nach, etwas Luft entweicht."""
    x = np.zeros(int(0.5 * RATE))
    put(x, thud(0.09, 230 * rng.uniform(0.9, 1.1), 0.018, 0.9, 1200, 0.3), 0.0, 0.4)
    put(x, thud(0.42, 118 * rng.uniform(0.92, 1.08), 0.07, 0.8, 950), 0.022)
    put(x, thud(0.2, 120 * rng.uniform(0.9, 1.1), 0.03, 0.4, 700, 0.5), 0.022 + rng.uniform(0.07, 0.1), 0.3)
    put(x, puff(0.3, 180, 1300, 0.02, 0.06, -0.6), 0.04, 0.12)
    return room(x, 0.25, 0.12)


def swallow():
    """Niete: Der Kessel schluckt den Einsatz. Er zieht kurz an, das Feuer schlägt hoch, Glut knistert nach."""
    x = np.zeros(int(1.6 * RATE))
    t = time(0.18)
    put(x, breath(0.18, [(0, 240), (0.18, 520 * rng.uniform(0.9, 1.1))], 0.4) * (t / 0.18) ** 2 * np.clip((0.18 - t) / 0.03, 0, 1), 0.0, 0.35)
    put(x, thud(0.5, 62 * rng.uniform(0.94, 1.08), 0.11, 0.25, 500), 0.16, 0.8)
    t = time(1.15)
    flame = breath(1.15, [(0, 480), (0.12, 330), (1.15, 110)], 0.7) * (1 + 0.3 * noise(1.15, 7, 22))
    put(x, flame * (1 - np.exp(-t / 0.04)) * np.exp(-t / 0.27) * np.clip((1.15 - t) / 0.2, 0, 1), 0.16, 0.75)
    glow = np.zeros(int(0.9 * RATE))
    crackle(glow, 26)
    glow *= 0.4
    put(x, glow * np.linspace(1, 0.15, len(glow)), 0.27, 1.1)
    return room(x, 0.4, 0.16)


def swell():
    """Kleiner Gewinn: Dampf fährt in die Rohre, ein kurzes warmes Brummen."""
    x = np.zeros(int(1.3 * RATE))
    put(x, thud(0.4, 98, 0.07, 0.4, 700), 0.0, 0.7)
    put(x, horn(1.2, [(98, 0.7), (147, 0.6), (196, 0.45)], 0.05, 0.28), 0.03, 0.8)
    return room(x, 0.5, 0.2)


def swell_big():
    """Großer Gewinn: Der ganze Kessel stimmt ein, das Feuer brüllt."""
    x = np.zeros(int(3.0 * RATE))
    put(x, forge(), 0.0, 0.9)
    put(x, horn(2.8, [(65.4, 0.7), (98, 0.8), (130.8, 0.6), (196, 0.5), (247, 0.3)], 0.12, 0.8), 0.06, 1.0)
    t = time(2.6)
    put(x, breath(2.6, [(0, 200), (0.5, 700), (2.6, 160)], 0.8) * np.minimum(t / 0.3, 1) * np.exp(-t / 0.8) * np.clip((2.6 - t) / 0.4, 0, 1), 0.1, 0.4)
    crackle(x, 60)
    return room(x, 0.8, 0.25)


def forge():
    """Der große Schlag: Hammer auf den vollen Kessel. Mehr Wucht als Klang."""
    x = np.zeros(int(1.3 * RATE))
    put(x, thud(1.2, 74, 0.2, 1.3, 1300, 1.2), 0.0)
    put(x, iron(0.7, 105, 0.12, 1.0, 0.5, 700), 0.004, 0.7)
    return room(x, 0.7, 0.3)


def vent():
    """Druck ablassen: Ventil schlägt auf, der Dampf fällt langsam zusammen."""
    x = np.zeros(int(2.6 * RATE))
    put(x, bolt(190), 0.0, 1.1)
    t = time(2.4)
    put(x, (noise(2.4, 260, 4200, -0.6) + 0.5 * noise(2.4, 60, 240)) * np.minimum(t / 0.03, 1) * np.exp(-t / 0.55) * np.clip((2.4 - t) / 0.3, 0, 1), 0.06, 0.7)
    return room(x)


def piston():
    x = np.zeros(int(0.8 * RATE))
    put(x, thud(0.5, 74, 0.09, 0.7, 900, 1.3), 0.0)
    put(x, breath(0.6, [(0, 700), (0.6, 200)], 0.7) * np.exp(-time(0.6) / 0.12) * np.clip((0.6 - time(0.6)) / 0.1, 0, 1), 0.03, 0.45)
    return x


def ball():
    """Stahlkugel im Gusskessel, zwei Umläufe je Sekunde."""
    t = time(2.0)
    return noise(2.0, 150, 1100, -0.6) * (0.62 + 0.38 * np.sin(2 * np.pi * 2 * t)) + 0.5 * noise(2.0, 60, 200)


# --- Schräglage ---

def glass():
    """Eine Flasche zerschellt: der Bauch platzt dumpf, die Scherben knirschen kurz nach, nichts klingelt."""
    x = np.zeros(int(0.7 * RATE))
    put(x, thud(0.2, 210 * rng.uniform(0.9, 1.1), 0.03, 1.4, 2200, 0.4), 0.0, 0.6)
    put(x, puff(0.3, 900, 5200, 0.002, 0.045, -0.5), 0.003, 0.8)
    for _ in range(26):
        long = rng.uniform(0.006, 0.02)
        shard = noise(long, 900, rng.uniform(2500, 5500), -0.3) * np.exp(-time(long) / (long / 4))
        put(x, shard, 0.03 + abs(rng.normal(0, 0.16)), rng.uniform(0.1, 0.45))
    return room(x, 0.25, 0.12)


def swish():
    """Etwas Schweres fliegt durch die Luft."""
    t = time(0.4)
    return breath(0.4, [(0, 260), (0.12, 900), (0.4, 220)], 0.6) * np.sin(np.pi * t / 0.4) ** 2


def grunt():
    """Jemand ächzt unter der Gasmaske: ein rauer Kehlton, die Luft schlägt ans Blech."""
    seconds = 0.42
    t = time(seconds)
    pitch = 118 * rng.uniform(0.9, 1.1) * (1 + 0.25 * np.exp(-t / 0.05) - 0.3 * t / seconds)
    phase = 2 * np.pi * np.cumsum(pitch * (1 + 0.03 * noise(seconds, 10, 60))) / RATE
    x = np.zeros(len(t))
    for part in range(1, 16):  # Resonanzen einer Kehle in einer engen Dose
        f = 118 * part
        x += (np.exp(-((f - 420) / 170) ** 2) + 0.5 * np.exp(-((f - 980) / 220) ** 2) + 0.1) * np.sin(part * phase)
    x = np.tanh(1.2 * x) * (1 + 0.25 * noise(seconds, 20, 70)) + 0.35 * noise(seconds, 300, 1500, -0.4)
    return room(x * (1 - np.exp(-t / 0.012)) * np.exp(-t / 0.13) * np.clip((seconds - t) / 0.05, 0, 1), 0.2, 0.15)


def snarl():
    """Der Dieb knurrt durch seine Blechmaske."""
    seconds = 0.9
    t = time(seconds)
    phase = 2 * np.pi * np.cumsum(72 * (1 + 0.12 * np.sin(2 * np.pi * 1.1 * t)) * (1 + 0.08 * noise(seconds, 8, 40))) / RATE
    x = sum(np.sin(part * phase) * (np.exp(-((72 * part - 380) / 240) ** 2) + 0.15) for part in range(1, 18))
    rattle = 0.55 + 0.45 * np.sin(2 * np.pi * 27 * t + noise(seconds, 2, 9))
    x = np.tanh(x) * rattle + 0.4 * noise(seconds, 250, 1800, -0.5) * rattle
    return room(x * np.sin(np.pi * np.sqrt(t / seconds)) ** 1.2, 0.3, 0.18)


def piano_crash():
    """Das Klavier rammt etwas: erst das Holz, dann stöhnen alle tiefen Saiten."""
    seconds = 2.0
    t = time(seconds)
    x = np.zeros(len(t))
    for f in [41, 46, 55, 62, 73.5, 82, 98, 110, 123, 139, 155, 196]:
        f *= rng.uniform(0.985, 1.015)
        for part in range(1, 8):
            x += rng.uniform(0.5, 1) / part ** 1.4 * np.sin(2 * np.pi * f * part * (1 + 0.0004 * part ** 2) * t + rng.uniform(0, 6)) * np.exp(-t * (1 + 0.5 * part) / 0.9)
    x *= 0.16 * (1 - np.exp(-t / 0.006))
    put(x, thud(0.5, 78, 0.1, 1.2, 1300), 0.0, 1.2)
    put(x, thud(0.2, 160, 0.03, 0.9, 1200, 0.4), 0.11, 0.4)
    return room(x * np.clip((seconds - t) / 0.4, 0, 1), 0.5, 0.2)


def splash():
    """Ein Eimer Wasser auf Glut: der Schwall, dann zischt der Dampf."""
    x = np.zeros(int(1.5 * RATE))
    t = time(0.5)
    put(x, breath(0.5, [(0, 1100), (0.1, 600), (0.5, 260)], 0.8) * (1 + 0.5 * noise(0.5, 12, 45)) * (1 - np.exp(-t / 0.01)) * np.exp(-t / 0.13), 0.0, 1.0)
    put(x, thud(0.3, 85, 0.06, 0.5, 700), 0.01, 0.5)
    put(x, puff(1.25, 700, 5000, 0.09, 0.3, -0.5), 0.15, 0.55)
    return x


def flare():
    """Glut fliegt aus dem Ofen, es fängt an zu brennen."""
    x = np.zeros(int(1.5 * RATE))
    t = time(1.4)
    put(x, thud(0.4, 70, 0.09, 0.4, 600), 0.0, 0.8)
    put(x, breath(1.4, [(0, 200), (0.2, 520), (1.4, 160)], 0.7) * (1 + 0.35 * noise(1.4, 7, 24)) * (1 - np.exp(-t / 0.09)) * np.exp(-t / 0.42) * np.clip((1.4 - t) / 0.2, 0, 1), 0.02, 0.9)
    crackle(x, 40, until=1.3)
    return room(x, 0.3, 0.14)


def sneeze():
    """Kurt niest in seine Maske: Luft holen, dann knallt es ins Blech."""
    x = np.zeros(int(0.9 * RATE))
    t = time(0.34)
    put(x, breath(0.34, [(0, 420), (0.34, 1000)], 0.45) * (t / 0.34) ** 1.5 * np.clip((0.34 - t) / 0.03, 0, 1), 0.0, 0.3)
    put(x, puff(0.4, 350, 3200, 0.004, 0.07, -0.4), 0.37, 1.0)
    put(x, thud(0.25, 150, 0.04, 0.9, 1000, 0.5), 0.375, 0.6)
    return room(x, 0.25, 0.16)


SOUNDS = {
    # Schleifen
    "chuff": lambda: chuff_loop(8, 2.4), "chuff_slow": lambda: chuff_loop(4, 2.8), "chuff_quick": lambda: chuff_loop(12, 2.0),
    "rail_slow": lambda: rail_loop(6.0, 3, 260, 0.35), "rail_fast": lambda: rail_loop(4.8, 4, 420, 0.6), "rail_quick": lambda: rail_loop(4.2, 6, 560, 0.85),
    "platform": platform, "reels": reels, "ball": ball, "fire": fire,
    # Lok und Zug
    "winding": winding, "pawl": pawl, "pull_away": pull_away, "loco_stop": loco_stop, "safety_valve": safety_valve, "vent": vent,
    "chime_whistle": lambda: whistle(1.7, [(392, 1.0), (494, 0.8), (587, 0.75), (784, 0.5)]),
    "whistle": lambda: whistle(0.8, [(494, 1.0), (622, 0.8), (740, 0.6)]),
    "coupling": coupling, "door_slam": door_slam, "steam_burst": lambda: puff(0.8, 350, 5000, 0.012, 0.16, -0.5),
    # Spiele und Tasten
    "lever_throw": lambda: lever(3, 120), "lever_pull": lambda: lever(5, 150), "piston": piston,
    "forge": forge, "hammer": lambda: room(thud(0.7, 92, 0.13, 1.2, 1100, 1.0), 0.4, 0.2),
    "bolt": bolt, "knock": lambda: thud(0.14, 175, 0.026, 0.8, 1000, 0.5),
    "scrap": lambda: thud(0.12, 290, 0.016, 1.2, 1500, 0.3),
    "switch": lambda: iron(0.14, 240, 0.02, 1.0, 0.9, 1500), "switch_off": lambda: iron(0.14, 190, 0.018, 1.0, 0.8, 1000),
    # Automat: von dem, was oft kommt, je drei Fassungen
    "slot_pull": slot_pull, "swell": swell, "swell_big": swell_big,
    "reel_stop_1": reel_stop, "reel_stop_2": reel_stop, "reel_stop_3": reel_stop,
    "swallow_1": swallow, "swallow_2": swallow, "swallow_3": swallow,
    # Schräglage
    "glass_1": glass, "glass_2": glass, "glass_3": glass, "grunt_1": grunt, "grunt_2": grunt, "grunt_3": grunt,
    "swish": swish, "snarl": snarl, "piano_crash": piano_crash, "splash": splash, "flare": flare, "sneeze": sneeze,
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
        rng = np.random.default_rng(zlib.crc32(name.encode()))  # Neues ändert an den anderen nichts
        write(name, make())
