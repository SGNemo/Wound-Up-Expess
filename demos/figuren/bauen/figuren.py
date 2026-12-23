"""Die vier Körper. Alles in Metern, linke Seite (+x), rechts wird gespiegelt."""
import numpy as np
V = lambda *a: np.array(a, dtype=np.float32)


def _k():
    import __main__ as m
    return m.ball, m.limb


def legs(b, hip, knee, ankle, r, foot, wide=1.0, fur=0.8, **more):
    ball, limb = _k()
    b.joints.update(hip=hip, knee=knee, ankle=ankle)
    b.both("leg", limb, (hip, knee, r[0], r[1]), k=0.07, fur=fur)
    b.both("shin", limb, (knee, ankle, r[1], r[2]), k=0.03, fur=fur * 0.8)
    b.foot(ankle, foot, wide=wide, **more)


def arms(b, shoulder, elbow, wrist, tip, r, palm, fur=0.8, **more):
    ball, limb = _k()
    b.joints.update(shoulder=shoulder, elbow=elbow, wrist=wrist, tip=tip)
    b.both("arm", limb, (shoulder, elbow, r[0], r[1]), k=0.07, fur=fur)
    b.both("fore", limb, (elbow, wrist, r[1], r[2]), k=0.03, fur=fur)
    b.hand(wrist, tip, palm, **more)


def lulatsch(b):
    """Lang und dünn: Hals ohne Ende, Gurkenkopf, Hängenase, Schlafzimmerblick."""
    ball, limb = _k()
    b.joints.update(hips=V(0, 0.86, 0), belly=V(0, 1.02, 0.01), chest=V(0, 1.24, 0), neck=V(0, 1.42, 0.0), head=V(0, 1.86, 0.03), top=V(0, 2.2, 0.0), jaw=V(0, 1.86, -0.01))
    b.add("hips", ball, (V(0, 0.90, -0.01), (0.155, 0.15, 0.14)), k=0.08)
    b.add("belly", ball, (V(0, 1.03, 0.045), (0.145, 0.15, 0.145)), k=0.10, paint="light")
    b.add("chest", ball, (V(0, 1.27, 0.0), (0.125, 0.17, 0.105)), k=0.12)
    b.add({"chest": 0.6, "head": 0.4}, limb, (V(0, 1.38, 0.0), V(0, 1.62, 0.0), 0.07, 0.062), k=0.07)
    b.add("head", limb, (V(0, 1.62, 0.0), V(0, 1.80, 0.01), 0.062, 0.085), k=0.06)
    b.add("head", ball, (V(0, 1.86, 0.035), (0.128, 0.125, 0.135)), k=0.06)           # Maul
    b.add("head", ball, (V(0, 2.03, 0.0), (0.108, 0.17, 0.112)), k=0.09)               # Gurke
    b.add("tuft", ball, (V(0, 2.20, -0.02), (0.05, 0.05, 0.05)), k=0.05, fur=3.4)
    b.add("head", limb, (V(0, 1.985, 0.12), V(0, 1.925, 0.215), 0.036, 0.052), k=0.03, paint="skin", fur=0)  # Nase
    b.both("ear", limb, (V(0.10, 1.99, -0.02), V(0.165, 1.93, -0.04), 0.03, 0.035), k=0.03, fur=0.7)
    b.joints.update(ear=V(0.10, 1.99, -0.02), tuft=V(0, 2.16, -0.02))
    b.eyes = [dict(at=V(0.057, 2.085, 0.092), r=0.058, look=0.0)]
    b.mouth = dict(at=V(0, 1.845, 0.20), wide=0.115, deep=0.20, curve=-0.10, room=0.030, chin=0.07, gap=0.008, teeth=[[0.03, 0.026, 0.03, 1]])
    legs(b, V(0.085, 0.82, 0), V(0.105, 0.45, 0.02), V(0.118, 0.09, -0.02), (0.068, 0.046, 0.040), 0.23, wide=0.8)
    arms(b, V(0.135, 1.36, 0), V(0.40, 1.12, -0.02), V(0.64, 0.88, 0.0), V(0.75, 0.77, 0.0), (0.046, 0.036, 0.034), 0.044)
    b.look = dict(fur=0.034, color=[0.74, 0.50, 0.20], light=[0.88, 0.74, 0.48], skin=[0.80, 0.45, 0.36], iris=[0.33, 0.20, 0.08], lid=0.42, size=2.2)
    return b


def kugel(b):
    """Klein und kugelrund: ein Maul auf Beinen, Augen wie ein Frosch."""
    ball, limb = _k()
    b.joints.update(hips=V(0, 0.27, 0), belly=V(0, 0.42, 0.05), chest=V(0, 0.50, 0), neck=V(0, 0.52, 0.0), head=V(0, 0.54, 0.0), top=V(0, 0.92, 0.0), jaw=V(0, 0.54, -0.10))
    b.add("hips", ball, (V(0, 0.33, 0.0), (0.31, 0.19, 0.29)), k=0.10)
    b.add("belly", ball, (V(0, 0.40, 0.05), (0.32, 0.24, 0.30)), k=0.12, paint="light")
    b.add("chest", ball, (V(0, 0.50, -0.02), (0.34, 0.27, 0.31)), k=0.12)
    b.add("head", ball, (V(0, 0.60, 0.0), (0.325, 0.25, 0.31)), k=0.12)
    b.both("ear", limb, (V(0.24, 0.80, -0.06), V(0.34, 0.93, -0.09), 0.035, 0.012), k=0.05, paint="skin", fur=0)
    b.add("tuft", ball, (V(0, 0.86, -0.04), (0.07, 0.035, 0.07)), k=0.06, fur=2.4)
    b.joints.update(ear=V(0.24, 0.80, -0.06), tuft=V(0, 0.84, -0.04))

    for s in (1, -1):
        b.add("head", ball, (V(0.135 * s, 0.795, 0.12), (0.100, 0.098, 0.095)), k=0.05)
    b.eyes = [dict(at=V(0.138, 0.815, 0.158), r=0.092, look=0.0)]
    b.add("head", ball, (V(0, 0.685, 0.31), (0.040, 0.032, 0.03)), k=0.025, paint="skin", fur=0)
    b.mouth = dict(at=V(0, 0.565, 0.315), wide=0.25, deep=0.40, curve=0.16, room=0.055, chin=0.12, gap=0.009, teeth=[[0.10, 0.036, 0.045, -1], [-0.075, 0.030, 0.034, -1]])
    legs(b, V(0.13, 0.24, 0), V(0.14, 0.15, 0.02), V(0.14, 0.07, -0.02), (0.075, 0.062, 0.05), 0.20, wide=1.15)
    arms(b, V(0.315, 0.50, 0.03), V(0.42, 0.40, 0.03), V(0.51, 0.31, 0.04), V(0.585, 0.235, 0.05), (0.052, 0.042, 0.038), 0.044)
    b.look = dict(fur=0.055, color=[0.24, 0.40, 0.40], light=[0.56, 0.64, 0.52], skin=[0.83, 0.50, 0.44], iris=[0.55, 0.36, 0.06], lid=0.16, size=0.95)
    return b


def birne(b):
    """Birne: schmale Schultern, gewaltiger Hintern, naiver Blick, Hasenzähne."""
    ball, limb = _k()
    b.joints.update(hips=V(0, 0.50, -0.02), belly=V(0, 0.68, 0.03), chest=V(0, 0.92, 0), neck=V(0, 1.05, 0.0), head=V(0, 1.13, 0.0), top=V(0, 1.45, 0.0), jaw=V(0, 1.15, -0.04))
    b.add("hips", ball, (V(0, 0.52, -0.03), (0.33, 0.22, 0.27)), k=0.10)

    for s in (1, -1):
        b.add("hips", ball, (V(0.145 * s, 0.50, -0.16), (0.185, 0.18, 0.175)), k=0.05)
    b.add("belly", ball, (V(0, 0.65, 0.04), (0.25, 0.23, 0.23)), k=0.14, paint="light")
    b.add("chest", ball, (V(0, 0.92, 0.0), (0.155, 0.17, 0.14)), k=0.14)
    b.add("head", ball, (V(0, 1.20, 0.0), (0.175, 0.17, 0.165)), k=0.06)
    b.add("head", ball, (V(0, 1.145, 0.07), (0.135, 0.095, 0.115)), k=0.06, paint="light", fur=0.6)
    b.both("ear", limb, (V(0.13, 1.32, -0.03), V(0.27, 1.14, -0.05), 0.045, 0.062), k=0.03, fur=1.1)
    b.add("tuft", ball, (V(0, 1.365, 0.0), (0.05, 0.035, 0.05)), k=0.05, fur=2.6)
    b.joints.update(ear=V(0.13, 1.33, -0.03), tuft=V(0, 1.35, 0.0))
    b.add("head", ball, (V(0, 1.208, 0.178), (0.034, 0.026, 0.026)), k=0.02, paint="skin", fur=0)
    b.eyes = [dict(at=V(0.078, 1.275, 0.118), r=0.066, look=0.0)]
    b.mouth = dict(at=V(0, 1.135, 0.185), wide=0.085, deep=0.17, curve=0.22, room=0.028, chin=0.06, gap=0.008, teeth=[[0.017, 0.032, 0.045, 1], [-0.017, 0.032, 0.045, 1]])
    legs(b, V(0.165, 0.42, 0), V(0.175, 0.24, 0.03), V(0.165, 0.08, -0.01), (0.145, 0.095, 0.068), 0.21, wide=1.05)
    arms(b, V(0.135, 0.98, 0), V(0.29, 0.83, 0.0), V(0.42, 0.68, 0.02), V(0.50, 0.59, 0.03), (0.050, 0.040, 0.036), 0.042)
    b.look = dict(fur=0.040, color=[0.62, 0.36, 0.32], light=[0.87, 0.72, 0.62], skin=[0.86, 0.56, 0.50], iris=[0.13, 0.27, 0.36], lid=0.05, size=1.45)
    return b


def schrank(b):
    """Schrank: Schultern wie ein Bus, winziger Kopf, Ärmchen gibt es hier keine."""
    ball, limb = _k()
    b.joints.update(hips=V(0, 0.52, 0), belly=V(0, 0.72, 0.03), chest=V(0, 1.10, 0), neck=V(0, 1.42, 0.06), head=V(0, 1.47, 0.09), top=V(0, 1.72, 0.09), jaw=V(0, 1.48, 0.05))
    b.add("hips", ball, (V(0, 0.56, 0.0), (0.22, 0.17, 0.19)), k=0.10)
    b.add("belly", ball, (V(0, 0.77, 0.04), (0.30, 0.25, 0.25)), k=0.14, paint="light")
    b.add("chest", ball, (V(0, 1.12, 0.0), (0.43, 0.29, 0.29)), k=0.16)
    b.add("chest", limb, (V(-0.30, 1.27, 0.0), V(0.30, 1.27, 0.0), 0.17, 0.17), k=0.14)
    b.add("head", ball, (V(0, 1.55, 0.09), (0.118, 0.125, 0.115)), k=0.07)
    b.add("head", ball, (V(0, 1.485, 0.15), (0.115, 0.060, 0.085)), k=0.04, fur=0.5)  # Unterkiefer schiebt vor
    b.both("ear", ball, (V(0.118, 1.60, 0.06), (0.032, 0.036, 0.022)), k=0.02, paint="skin", fur=0)
    b.add("tuft", ball, (V(0, 1.665, 0.07), (0.035, 0.03, 0.035)), k=0.04, fur=2.2)
    b.joints.update(ear=V(0.11, 1.60, 0.06), tuft=V(0, 1.65, 0.07))
    b.add("head", ball, (V(0, 1.555, 0.218), (0.046, 0.034, 0.034)), k=0.02, paint="skin", fur=0)
    b.eyes = [dict(at=V(0.043, 1.612, 0.172), r=0.037, look=0.0)]
    b.mouth = dict(at=V(0, 1.505, 0.235), wide=0.085, deep=0.15, curve=-0.12, room=0.024, chin=0.05, gap=0.007, teeth=[[0.048, 0.020, 0.030, -1], [-0.048, 0.020, 0.030, -1]])
    legs(b, V(0.125, 0.48, 0), V(0.135, 0.28, 0.02), V(0.135, 0.08, -0.02), (0.11, 0.075, 0.06), 0.24, wide=1.1)
    arms(b, V(0.42, 1.24, 0), V(0.68, 0.92, 0.0), V(0.86, 0.62, 0.04), V(0.95, 0.46, 0.06), (0.125, 0.10, 0.115), 0.098)
    b.look = dict(fur=0.060, color=[0.32, 0.27, 0.26], light=[0.50, 0.42, 0.37], skin=[0.55, 0.36, 0.34], iris=[0.20, 0.33, 0.16], lid=0.22, size=1.75)
    return b


ALL = dict(lulatsch=lulatsch, kugel=kugel, birne=birne, schrank=schrank)
