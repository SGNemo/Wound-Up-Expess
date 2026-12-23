"""Formt die vier Zottel aus weich verschmolzenen Grundkörpern und schreibt je Figur eine Datei
../<name>.bin (Punkte, Knochen, Fell, Farbe) samt Maßen in ../koerper.json.
Aufruf: python3 koerper.py [name ...]   braucht numpy, scikit-image, fast-simplification
Achsen: y nach oben, +z nach vorn, +x ist die linke Seite der Figur. Meter."""
import json, os, struct, sys
import numpy as np
from skimage import measure
import fast_simplification

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..")
BONES = ["hips", "belly", "chest", "head", "jaw",
         "arm_l", "fore_l", "hand_l", "arm_r", "fore_r", "hand_r",
         "leg_l", "shin_l", "foot_l", "leg_r", "shin_r", "foot_r", "tuft", "ear_l", "ear_r"]
V = lambda *a: np.array(a, dtype=np.float32)


def length(a): return np.sqrt((a * a).sum(-1))


def ball(p, c, r):  # Ellipsoid, r = Zahl oder drei Radien
    r = np.broadcast_to(np.asarray(r, np.float32), (3,))
    q = (p - c) / r
    k0 = length(q)
    k1 = length(q / r)
    return np.where(k0 < 1e-4, -r.min(), k0 * (k0 - 1.0) / np.maximum(k1, 1e-6))


def limb(p, a, b, ra, rb):  # Kegel mit runden Enden
    a, b = np.asarray(a, np.float32), np.asarray(b, np.float32)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    t = t * t * (3 - 2 * t) * 0.35 + t * 0.65
    return length(p - a - t[..., None] * ab) - (ra + (rb - ra) * t)


def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * h * k / 6.0


class Body:
    def __init__(self, name):
        self.name, self.parts, self.joints, self.eyes = name, [], {}, []
        self.mouth = None
        self.look = {}

    def add(self, bone, kind, args, k=0.06, paint="fur", fur=1.0, share=None):
        self.parts.append(dict(bone=bone, kind=kind, args=args, k=k, paint=paint, fur=fur))
        return self

    def both(self, bone, kind, args, **more):
        flip = lambda a: V(-a[0], a[1], a[2]) if isinstance(a, np.ndarray) and a.shape == (3,) else a
        self.add(bone + "_l", kind, args, **more)
        # Radien sind Tupel, Orte sind Felder: nur Orte spiegeln
        self.add(bone + "_r", kind, tuple(flip(a) for a in args), **more)
        return self

    def hand(self, wrist, tip, r, spread=1.0, k=0.022, fingers=3):
        """Handballen, dicke Finger, Daumen. wrist und tip liegen auf der linken Seite."""
        d = (tip - wrist); size = np.linalg.norm(d); d = d / size
        front = V(0, 0, 1)
        self.both("hand", ball, (wrist + d * size * 0.35, (r * 1.02, r * 1.02, r * 1.1)), k=0.04, paint="skin", fur=0)
        for i in range(fingers):
            s = (i - (fingers - 1) / 2) * spread
            root = wrist + d * size * 0.5 + front * s * r * 0.75
            end = wrist + d * size * (1.12 - 0.1 * abs(s)) + front * s * r * 1.15 + V(-0.12, -0.1, 0) * size
            self.both("hand", limb, (root, end, r * 0.42, r * 0.46), k=k, paint="skin", fur=0)
        thumb = wrist + d * size * 0.3 + front * r * 0.7
        self.both("hand", limb, (thumb, thumb + (d * 0.45 + front * 0.75) * size * 0.55, r * 0.42, r * 0.44), k=k, paint="skin", fur=0)

    def foot(self, ankle, size, k=0.03, toes=3, wide=1.0):
        """Nackter Watschelfuß mit runden Zehen."""
        x, y, z = ankle
        self.both("foot", ball, (V(x, size * 0.24, z + size * 0.28), (size * 0.36 * wide, size * 0.27, size * 0.56)), k=0.05, paint="skin", fur=0)
        for i in range(toes):
            s = i - (toes - 1) / 2
            big = 1.18 if i == 0 else 1.0 - 0.09 * i
            self.both("foot", ball, (V(x + s * size * 0.25 * wide, size * 0.17, z + size * (0.80 - 0.05 * abs(s))), size * 0.155 * big), k=k * 0.7, paint="skin", fur=0)

    # ---------------------------------------------------------------- Rechnen
    def field(self, p, detail=False):
        d, near = None, []
        for part in self.parts:
            one = part["kind"](p, *part["args"]).astype(np.float32)
            if detail:
                near.append(one)
            d = one if d is None else smin(d, one, part["k"])
        for eye in self.eyes:  # Höhle für das Auge
            for s in (1, -1):
                c = V(eye["at"][0] * s, *eye["at"][1:])
                d = np.maximum(d, -(length(p - c) - eye["r"] * 1.0))
        inside = None
        if self.mouth:
            inside = self.cave(p)
            d = np.maximum(d, -inside)
        return (d, near, inside) if detail else d

    def cave(self, p):
        """Mundhöhle: vorn nur ein Spalt, innen ein Raum. Kurve = Mundwinkel hoch (+) oder runter (-)."""
        m = self.mouth
        at, wide, deep, curve = m["at"], m["wide"], m["deep"], m["curve"]
        x, y, z = p[..., 0] - at[0], p[..., 1] - at[1], p[..., 2] - at[2]
        line = curve * (x / wide) ** 2 * wide
        into = np.clip(-z / deep, 0, 1)
        gap = m.get("gap", 0.011) + np.sin(into * np.pi) ** 1.0 * m["room"] * np.clip(1 - (x / wide) ** 2, 0, 1)
        slab = np.abs(y - line) - gap
        plan = (np.sqrt((x / wide) ** 2 + (np.minimum(z, 0) / deep) ** 2) - 1.0) * min(wide, deep)
        return np.maximum(slab, plan)

    def build(self, cell=0.0095, faces=15000):
        joints = np.array(list(self.joints.values()))
        lo = np.array([-1.0, -0.03, -0.7]); hi = np.array([1.0, joints[:, 1].max() + 0.6, 0.9])
        # erst grob: wo ist überhaupt etwas
        g = [np.arange(l, h, 0.04, dtype=np.float32) for l, h in zip(lo, hi)]
        rough = self.field(np.stack(np.meshgrid(*g, indexing="ij"), -1))
        hit = np.argwhere(rough < 0.05)
        lo = np.array([g[i][hit[:, i].min()] for i in range(3)]) - 0.06
        hi = np.array([g[i][hit[:, i].max()] for i in range(3)]) + 0.06
        g = [np.arange(l, h, cell, dtype=np.float32) for l, h in zip(lo, hi)]
        d = np.empty([len(a) for a in g], np.float32)
        yz = np.stack(np.meshgrid(g[1], g[2], indexing="ij"), -1)
        for i, x in enumerate(g[0]):
            d[i] = self.field(np.concatenate([np.full(yz.shape[:2] + (1,), x, np.float32), yz], -1))
        points, tris, _, _ = measure.marching_cubes(d, 0.0, spacing=(cell,) * 3)
        points = (points + [a[0] for a in g]).astype(np.float32)
        # größtes zusammenhängendes Stück behalten
        from scipy.sparse import coo_matrix
        from scipy.sparse.csgraph import connected_components
        n = len(points)
        _, label = connected_components(coo_matrix((np.ones(len(tris)), (tris[:, 0], tris[:, 1])), (n, n)), directed=False)
        best = np.bincount(label).argmax()
        tris = tris[label[tris[:, 0]] == best]
        used, tris = np.unique(tris, return_inverse=True); points = points[used]; tris = tris.reshape(-1, 3)
        points, tris = fast_simplification.simplify(points, tris.astype(np.int32), target_count=faces, agg=4)
        points = points.astype(np.float32)
        e = 0.004  # Normalen aus dem Feld, viel ruhiger als aus den Dreiecken
        normal = np.stack([self.field(points + V(*(e * (i == j) for j in range(3)))) - self.field(points - V(*(e * (i == j) for j in range(3)))) for i in range(3)], -1)
        normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-6)
        face = np.cross(points[tris[:, 1]] - points[tris[:, 0]], points[tris[:, 2]] - points[tris[:, 0]])
        if (face * normal[tris[:, 0]]).sum() < 0:
            tris = tris[:, ::-1]
        return self.dress(points, normal, tris)

    def dress(self, points, normal, tris):
        _, near, inside = self.field(points, True)
        near = np.stack(near, -1)
        near = near - near.min(-1, keepdims=True)
        soft = np.exp(-near / 0.030)  # Knochen: breite Übergänge
        bones = np.zeros((len(points), len(BONES)), np.float32)
        for i, part in enumerate(self.parts):
            spread = part["bone"] if isinstance(part["bone"], dict) else {part["bone"]: 1.0}
            for bone, share in spread.items():
                bones[:, BONES.index(bone)] += soft[:, i] * share
        bones /= bones.sum(1, keepdims=True)
        sharp = np.exp(-near / 0.007)
        sharp /= sharp.sum(-1, keepdims=True)
        fur = sharp @ np.array([part["fur"] for part in self.parts], np.float32)
        skin = sharp @ np.array([1.0 if part["paint"] == "skin" else 0.0 for part in self.parts], np.float32)
        light = sharp @ np.array([1.0 if part["paint"] == "light" else 0.0 for part in self.parts], np.float32)
        flesh = np.zeros(len(points), np.float32)
        if self.mouth:
            m = self.mouth
            x, y, z = (points - m["at"]).T
            line = m["curve"] * (x / m["wide"]) ** 2 * m["wide"]
            in_mouth = (inside < 0.006) & (normal[:, 1] * np.sign(y - line) < 0.35)
            flesh = in_mouth.astype(np.float32) * (0.35 + 0.65 * np.clip(-z / (m["deep"] * 0.75), 0, 1))  # hinten dunkler
            lips = np.clip(1 - np.abs(inside) / m.get("lips", 0.03), 0, 1)
            fur *= (1 - in_mouth) * (1 - 0.8 * lips)
            # Unterkiefer: alles unterhalb des Spalts, das vor dem Gelenk liegt
            reach = np.clip((z + m["deep"] * 0.95) / (m["deep"] * 0.7), 0, 1)
            side = np.sqrt(np.clip(1 - (x / (m["wide"] * 1.12)) ** 2, 0, 1))  # Mundwinkel bleiben stehen
            low = np.clip(1 - (line - y - m["chin"]) / (m["chin"] * 1.1), 0, 1)
            jaw = reach * side * low * (y < line)
            jaw = jaw * jaw * (3 - 2 * jaw)
            bones *= (1 - jaw)[:, None]
            bones[:, BONES.index("jaw")] += jaw
        for eye in self.eyes:
            for s in (1, -1):
                gap = length(points - V(eye["at"][0] * s, *eye["at"][1:])) - eye["r"]
                fur *= np.clip(gap / (eye["r"] * 0.5), 0.12, 1)
        order = np.argsort(-bones, 1)[:, :4]
        weight = np.take_along_axis(bones, order, 1)
        weight /= weight.sum(1, keepdims=True)
        data = dict(points=points, normal=normal, fur=fur, skin=skin, light=light, flesh=flesh, bones=order, weight=weight, tris=tris)
        with open(os.path.join(OUT, self.name + ".bin"), "wb") as f:
            f.write(struct.pack("<II", len(points), len(tris) * 3))
            f.write(points.astype("<f4").tobytes()); f.write(normal.astype("<f4").tobytes())
            f.write(np.stack([fur, skin, light, flesh], 1).astype("<f4").tobytes())
            f.write(order.astype("<i4").tobytes()); f.write(weight.astype("<f4").tobytes())
            f.write(tris[:, ::-1].astype("<i4").tobytes())  # Godot: Vorderseite im Uhrzeigersinn
        print(self.name, len(points), "Punkte", len(tris), "Dreiecke", "Höhe %.2f" % points[:, 1].max())
        return data

    def sheet(self):
        flat = lambda a: [round(float(x), 4) for x in a]
        return dict(joints={k: flat(v) for k, v in self.joints.items()},
                    eyes=[dict(e, at=flat(e["at"])) for e in self.eyes],
                    mouth={k: (flat(v) if isinstance(v, np.ndarray) else v) for k, v in self.mouth.items() if not callable(v)}, **self.look)


from figuren import ALL

if __name__ == "__main__":
    path = os.path.join(OUT, "koerper.json")
    book = json.load(open(path)) if os.path.exists(path) else {}
    for name in sys.argv[1:] or ALL:
        body = ALL[name](Body(name))
        body.build()
        book[name] = body.sheet()
    json.dump(book, open(path, "w"), indent=1, ensure_ascii=False)
