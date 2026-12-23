"""Rechnet die Jahrmarktsmusik aus: langsamer Walzer in Moll, Akkordeon, Tuba, Besen. Braucht numpy und ffmpeg.
Aufruf: python3 musik.py, schreibt sounds/walzer.ogg (nahtlose Schleife)."""
import os, subprocess, numpy as np

R = 44100
BPM = 116
BEAT = 60 / BPM
rng = np.random.default_rng(4)
NOTE = {n: i for i, n in enumerate(['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'])}


def hz(name):
    return 440 * 2 ** ((NOTE[name[:-1]] + 12 * (int(name[-1]) + 1) - 69) / 12)


def low(x, cut):
    f = np.fft.rfft(x)
    w = np.fft.rfftfreq(len(x), 1 / R)
    return np.fft.irfft(f / np.sqrt(1 + (w / cut) ** 6), len(x))


def reed(f, s, bright=1.0):  # zwei leicht verstimmte Zungen wie beim Akkordeon
    t = np.arange(int(s * R)) / R
    x = 0
    for detune, gain in ((-0.0018, .5), (0.0021, .5), (0.0, .35)):
        phase = 2 * np.pi * f * (1 + detune) * t + rng.uniform(0, 6)
        x = x + gain * sum(np.sin(k * phase) / k ** (1.7 / bright) for k in range(1, 9) if f * k < 7000)
    bellows = 1 + .06 * np.sin(2 * np.pi * 5.1 * t + 1)
    env = np.minimum(t / .045, 1) * np.minimum((s - t) / .09, 1)
    return x * bellows * env


def tuba(f, s):
    t = np.arange(int(s * R)) / R
    x = sum(np.sin(2 * np.pi * f * k * t) * g for k, g in ((1, 1), (2, .45), (3, .2), (4, .08)))
    return x * np.minimum(t / .03, 1) * np.exp(-t / .33) * np.minimum((s - t) / .05, 1)


def brush(s):
    x = rng.normal(0, 1, int(s * R))
    t = np.arange(len(x)) / R
    return (low(x, 5200) - low(x, 900)) * np.minimum(t / .02, 1) * np.exp(-t / .07)


A = dict(Am=('A2', 'E2', ['A3', 'C4', 'E4']), Dm=('D2', 'A2', ['A3', 'D4', 'F4']), E7=('E2', 'B2', ['G#3', 'D4', 'E4']),
         F=('F2', 'C3', ['A3', 'C4', 'F4']), C=('C2', 'G2', ['G3', 'C4', 'E4']), G=('G2', 'D3', ['G3', 'B3', 'D4']))
CHORDS = 'Am Am Dm Dm E7 E7 Am Am F F C C Dm E7 Am Am F G C Am Dm Dm E7 E7 Am F Dm Dm E7 E7 Am Am'.split()
# (Takt, Schlag, Ton, Länge in Schlägen)
TUNE = [(0, 0, 'E4', 2), (0, 2, 'A4', 1), (1, 0, 'C5', 3), (2, 0, 'B4', 1), (2, 1, 'A4', 1), (2, 2, 'F4', 1), (3, 0, 'A4', 3),
        (4, 0, 'G#4', 2), (4, 2, 'B4', 1), (5, 0, 'E5', 2), (5, 2, 'D5', 1), (6, 0, 'C5', 1), (6, 1, 'B4', 1), (6, 2, 'A4', 4),
        (8, 0, 'A4', 2), (8, 2, 'C5', 1), (9, 0, 'F5', 2), (9, 2, 'E5', 1), (10, 0, 'E5', 2), (10, 2, 'C5', 1), (11, 0, 'G4', 3),
        (12, 0, 'F4', 1), (12, 1, 'A4', 1), (12, 2, 'D5', 1), (13, 0, 'B4', 2), (13, 2, 'G#4', 1), (14, 0, 'A4', 5),
        (16, 0, 'C5', 2), (16, 2, 'A4', 1), (17, 0, 'D5', 2), (17, 2, 'B4', 1), (18, 0, 'E5', 2), (18, 2, 'G4', 1), (19, 0, 'C5', 3),
        (20, 0, 'F5', 2), (20, 2, 'E5', 1), (21, 0, 'D5', 2), (21, 2, 'A4', 1), (22, 0, 'B4', 1), (22, 1, 'C5', 1), (22, 2, 'D5', 1),
        (23, 0, 'G#4', 3), (24, 0, 'A4', 2), (24, 2, 'E5', 1), (25, 0, 'C5', 2), (25, 2, 'A4', 1), (26, 0, 'D5', 1), (26, 1, 'C5', 1),
        (26, 2, 'B4', 1), (27, 0, 'A4', 3), (28, 0, 'G#4', 2), (28, 2, 'E4', 1), (29, 0, 'B4', 3), (30, 0, 'A4', 5)]

length = int(len(CHORDS) * 3 * BEAT * R)
mix = np.zeros(length)


def put(x, bar, beat, gain):
    at = int((bar * 3 + beat) * BEAT * R)
    np.add.at(mix, (at + np.arange(len(x))) % length, x * gain)  # über das Ende hinaus vorn weiter


for bar, name in enumerate(CHORDS):
    root, fifth, tones = A[name]
    put(tuba(hz(root if bar % 2 == 0 else fifth), BEAT * 1.3), bar, 0, .62)
    for beat in (1, 2):
        swing = beat + (.03 if beat == 1 else -.02)
        for tone in tones:
            put(reed(hz(tone), BEAT * .55, .8), bar, swing, .085)
        put(brush(.2), bar, swing, .09)
for bar, beat, tone, beats in TUNE:
    put(reed(hz(tone), BEAT * beats * .96, 1.05), bar, beat, .24)
    if bar >= 16:  # zweite Hälfte mit Unterstimme
        put(reed(hz(tone) / 2, BEAT * beats * .96, .8), bar, beat, .09)

mix = low(mix, 3600)
t = np.arange(int(1.6 * R)) / R  # Hall eines leeren Platzes
room = low(rng.normal(0, 1, len(t)) * np.exp(-t / .38), 2600)
room /= np.sqrt((room ** 2).sum())
wet = np.fft.irfft(np.fft.rfft(mix) * np.fft.rfft(room, length), length)
mix = mix + .28 * wet
mix = np.tanh(mix / np.abs(mix).max() * 1.4)
mix = mix / np.abs(mix).max() * .8
folder = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'sounds')
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'f32le', '-ar', str(R), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '3',
                os.path.join(folder, 'walzer.ogg')], input=mix.astype('<f4').tobytes(), check=True)
print('walzer.ogg', round(length / R, 1), 's')
