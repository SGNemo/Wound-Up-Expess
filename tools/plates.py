"""Malt app/textures/plates.webp: alle Tafeln und Tasten der Oberfläche.

Spalten = Plate.Kind, Zeilen = Zustand des Zugs (Rost, geflickt, Messing). Die Felder werden als
Neunteiler gezeichnet: Ecken bleiben, Kanten und Mitte dehnen sich. Darum altert alles nur in den
Ecken, an den Nieten. Maße in Punkten bei 1280 x 720, SCALE Pixel je Punkt.
    python3 tools/plates.py   (braucht pillow und numpy)
"""
import numpy as np
from pathlib import Path
from PIL import Image

SCALE, BLEED, CORNER, MIDDLE = 3, 10, 14, 8  # wie in app/plate.gd
NAME_TALL = 28
CELL = (BLEED + CORNER) * 2 + MIDDLE
N = CELL * SCALE
rng = np.random.default_rng(7)

axis = (np.arange(N) + 0.5) / SCALE - BLEED
SIZE = CELL - 2 * BLEED
X, Y = np.meshgrid(axis, axis)
V = np.clip(Y / SIZE, 0, 1)

EDGES = [  # (dunkel, mittel, hell)
    ((58, 30, 17), (122, 72, 42), (176, 116, 70)),
    ((62, 42, 24), (142, 98, 56), (204, 152, 92)),
    ((84, 56, 20), (188, 138, 62), (255, 214, 132)),
]


def noise(step):
    """Weiches Rauschen, 0 bis 1."""
    grid = rng.random((N // step + 3, N // step + 3))
    at = np.arange(N) / step
    i = at.astype(int)
    f = (at - i) ** 2 * (3 - 2 * (at - i))
    row = grid[i][:, i] * (1 - f) + grid[i][:, i + 1] * f
    low = grid[i + 1][:, i] * (1 - f) + grid[i + 1][:, i + 1] * f
    return row * (1 - f[:, None]) + low * f[:, None]


ROUGH = 0.6 * noise(9) + 0.4 * noise(4)


def box(inset, radius):
    """Abstand zum Rand des Rechtecks, innen negativ."""
    half = SIZE / 2 - inset
    qx = np.abs(X - SIZE / 2) - half + radius
    qy = np.abs(Y - SIZE / 2) - half + radius
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - radius


def cover(distance):
    return np.clip(0.5 - distance * SCALE, 0, 1)


def color(rgb):
    return np.ones((N, N, 3)) * np.array(rgb, float)


def mix(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[..., None]


class Sheet:
    def __init__(self):
        self.rgb, self.a = np.zeros((N, N, 3)), np.zeros((N, N))

    def put(self, rgb, alpha):
        alpha = np.clip(alpha, 0, 1)
        out = alpha + self.a * (1 - alpha)
        safe = np.where(out > 0, out, 1)
        self.rgb = (rgb * alpha[..., None] + self.rgb * (self.a * (1 - alpha))[..., None]) / safe[..., None]
        self.a = out

    def image(self):
        return np.dstack([np.clip(self.rgb, 0, 255), self.a * 255]).round().astype(np.uint8)


def halo(sheet, rgb, strength, reach):
    d = np.maximum(box(0, 2), 0)
    fade = np.clip(1 - d / reach, 0, 1) ** 2
    sheet.put(color(rgb), strength * fade)


def frame(sheet, tier, width, lift=0.0, tint=None):
    """Kante mit Licht von oben, außen dunkel abgesetzt."""
    dark, middle, light = (np.array(c, float) for c in (tint or EDGES[tier]))
    ring = cover(box(0, 2)) - cover(box(width, 1.2))
    lit = np.clip(0.62 - V * 0.75 + lift, 0, 1)
    rgb = mix(color(middle), color(light), lit)
    rgb = mix(rgb, color(dark), np.clip((V - 0.55) * 1.1 - lift, 0, 1))
    # In den Ecken ist die Kante abgegriffen oder verrostet, je nach Zustand.
    corner = np.clip(1 - np.hypot(np.minimum(X, SIZE - X), np.minimum(Y, SIZE - Y)) / CORNER, 0, 1)
    worn = np.clip(corner * 1.6 + ROUGH * 1.5 - 1.25, 0, 1) * (0.95, 0.6, 0.15)[tier]
    rgb = mix(rgb, color((66, 28, 12)), worn if tint is None else worn * 0.4)
    sheet.put(rgb, ring)
    line = cover(np.abs(box(width + 0.3, 1)) - 0.35)
    sheet.put(color((0, 0, 0)), line * 0.55)


def rivet(sheet, x, y, r, tier):
    dark, middle, light = EDGES[tier]
    d = np.hypot(X - x, Y - y)
    sheet.put(color((0, 0, 0)), 0.6 * np.clip(1 - np.maximum(np.hypot(X - x - 0.3, Y - y - 0.7) - r, 0) / 1.4, 0, 1))
    shine = np.clip(1 - np.hypot(X - x + r * 0.35, Y - y + r * 0.45) / (r * 1.35), 0, 1)
    sheet.put(mix(mix(color(dark), color(middle), shine * 1.7), color(light), shine * 1.8 - 0.9), cover(d - r))


def rivets(sheet, tier, at, r):
    for x in (at, SIZE - at):
        for y in (at, SIZE - at):
            if tier < 2:  # Rostfahne unter der Niete
                under = np.clip(1 - np.abs(X - x) / 2.2, 0, 1) * np.clip(1 - np.abs(Y - y - 3) / 5, 0, 1)
                sheet.put(color((110, 46, 16)), under * ROUGH * (0.75, 0.35)[tier] * cover(box(1.5, 1)))
            rivet(sheet, x, y, r, tier)


def panel(tier, hot=False):
    s = Sheet()
    halo(s, (255, 96, 16) if hot else (0, 0, 0), 0.42 if hot else 0.5, 10)
    fill = mix(color((29, 23, 20)), color((13, 10, 9)), V ** 0.7)
    s.put(fill, cover(box(0.5, 2)) * 0.955)
    depth = -box(2, 1)
    s.put(color((0, 0, 0)), np.clip(1 - depth / 5, 0, 1) ** 2 * 0.5 * cover(box(1, 1)))
    if hot:
        s.put(color((255, 104, 20)), np.clip(1 - depth / 7, 0, 1) ** 2 * 0.2 * cover(box(1, 1)))
    frame(s, tier, 2.0, 0.2 if hot else 0, ((168, 74, 18), (255, 150, 58), (255, 206, 128)) if hot else None)
    rivets(s, tier, 6.4, 1.75)
    return s


def button(tier, state):
    s = Sheet()
    halo(s, (0, 0, 0), 0.0 if state == "off" else 0.45, 4)
    top, low = {"normal": ((52, 42, 36), (25, 20, 17)), "hover": ((74, 58, 47), (38, 29, 24)),
                "down": ((20, 16, 14), (34, 27, 23)), "off": ((24, 20, 18), (18, 15, 13))}[state]
    s.put(mix(color(top), color(low), V), cover(box(0.4, 2)) * (0.8 if state == "off" else 0.97))
    if state in ("normal", "hover"):
        s.put(color((255, 214, 170)), cover(np.abs(Y - 2.3) - 0.4) * cover(box(2, 1)) * 0.16)
    if state == "off":
        frame(s, tier, 1.2, 0, ((34, 27, 22), (48, 38, 31), (58, 46, 37)))
    else:
        frame(s, tier, 1.5, 0.35 if state == "hover" else 0)
    return s


def main(state):
    s = Sheet()
    halo(s, (255, 92, 12), {"normal": 0.42, "hover": 0.62, "down": 0.3, "off": 0}[state], 10)
    top, low = {"normal": ((214, 82, 18), (132, 34, 6)), "hover": ((238, 104, 28), (160, 46, 10)),
                "down": ((116, 30, 6), (176, 60, 12)), "off": ((58, 32, 22), (38, 22, 16))}[state]
    s.put(mix(color(top), color(low), V ** 0.85), cover(box(0.4, 2)))
    if state != "down":
        s.put(color((255, 206, 140)), cover(np.abs(Y - 2.6) - 0.45) * cover(box(2.4, 1)) * (0.4 if state != "off" else 0.08))
    edge = ((92, 60, 40), (112, 76, 52), (130, 92, 64)) if state == "off" else ((206, 104, 34), (255, 168, 76), (255, 222, 158))
    frame(s, 2, 1.8, 0, edge)
    return s


def pressed_in():
    """Gewählte Taste: eingedrückt, von innen glühend."""
    s = Sheet()
    halo(s, (255, 96, 16), 0.24, 7)
    s.put(mix(color((62, 20, 7)), color((104, 38, 11)), V), cover(box(0.4, 2)))
    s.put(color((0, 0, 0)), np.clip(1 - (Y - 1.5) / 5, 0, 1) ** 2 * 0.45 * cover(box(1, 1)))
    frame(s, 2, 1.7, 0.1, ((214, 108, 34), (255, 158, 66), (255, 200, 120)))
    return s


def nameplate(tier):
    """Schild am oberen Rand einer Tafel, mit einer Niete links und rechts."""
    s = Sheet()
    halo(s, (0, 0, 0), 0.6, 4)
    dark, middle, light = EDGES[tier]
    s.put(mix(color((58, 38, 25)), color((30, 19, 13)), V), cover(box(0.4, 2)))
    frame(s, tier, 1.6, 0.15)
    global Y
    straight = Y
    Y = (Y - SIZE / 2) * NAME_TALL / SIZE + SIZE / 2  # das Spiel staucht das Schild auf NAME_TALL
    for x in (7, SIZE - 7):
        rivet(s, x, SIZE / 2, 1.9, tier)
    Y = straight
    return s


def well():
    s = Sheet()
    s.put(mix(color((6, 3, 2)), color((26, 16, 11)), V), cover(box(0, 2)))
    frame(s, 0, 1.0, 0, ((92, 62, 42), (62, 41, 28), (38, 25, 18)))
    return s


def ember():
    s = Sheet()
    halo(s, (255, 92, 12), 0.35, 5)
    s.put(mix(color((255, 158, 62)), color((206, 62, 8)), V), cover(box(0, 1.5)))
    s.put(color((255, 230, 180)), cover(np.abs(Y - 1.2) - 0.5) * 0.4 * cover(box(0.5, 1)))
    return s


rows = []
for tier in range(3):
    kinds = [panel(tier), panel(tier, True)]
    kinds += [button(tier, state) for state in ("normal", "hover", "down", "off")]
    kinds += [main(state) for state in ("normal", "hover", "down", "off")]
    kinds += [pressed_in(), nameplate(tier), well(), ember()]
    rows.append(np.hstack([kind.image() for kind in kinds]))
target = Path(__file__).parent.parent / "app/textures/plates.webp"
Image.fromarray(np.vstack(rows)).save(target, lossless=True)
print(target, rows[0].shape)
