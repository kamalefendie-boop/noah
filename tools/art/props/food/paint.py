"""Кожура и срезы: каждая функция возвращает холст одного участка листа."""
import math
import numpy as np, cv2
from ink import Pad, S, smooth, rgb, INK
from shapes import FINE as PROF, RMAX, ZLIM, CLOVES, garlic_lobe, TAU

PPM = 2700                                   # точек листа на метр среза


# ------------------------------------------------------------------ кожура: x — по кругу, верх листа — верх плода
def skin_turnip():
    p = Pad(480, 230, ("9c8a6a", "cdbb94", "e2d4b2"), 1, 60, 34, True)
    v = 1 - p.y / p.h
    edge = .60 + .10 * (p.noise(34, 300, 5) - .5) + .10 * (p.noise(9, 90, 6) - .5)
    k = smooth(-.05, .07, v - edge)
    p.lay("7a4560", k * .92); p.lay("532c47", k * smooth(.45, .62, p.noise(26, 40, 7)) * .7); p.lay("9b6478", k * smooth(.72, .85, p.noise(30, 22, 8)) * .6)
    r = p.r
    with p.layer("5e3450", .75) as L:                       # лиловое стекает вниз полосками
        for x in np.arange(3, p.w, 6.5): L.stroke((x, p.h * (.40 + r.uniform(-.05, .02))), (x + r.uniform(-4, 4), p.h * r.uniform(.46, .60)), r.uniform(1.5, 3.4))
    with p.layer() as L:
        for y in (.70, .80, .875, .935):                    # перетяжки у корешка
            for x in np.arange(0, p.w, 46): 
                if r.random() < .72: L.path([(x + r.uniform(0, 12) + i * 7, p.h * y + 2.2 * math.sin(i * .8 + x)) for i in range(r.integers(3, 6))], r.uniform(1.2, 2.1))
        for x in np.arange(4, p.w, 11): L.stroke((x, 2), (x + r.uniform(-3, 3), r.uniform(14, 40)), r.uniform(1.6, 2.6))
        for _ in range(13): L.hatch(r.uniform(0, p.w), r.uniform(.26, .72) * p.h, r.integers(4, 8), 5.2, r.uniform(16, 32), 1.35 + r.uniform(-.15, .15), 1.7, 2)
        for x in np.arange(2, p.w, 13): L.stroke((x, p.h - 1), (x + r.uniform(-3, 3), p.h - r.uniform(8, 26)), 1.8)
    with p.layer("efe4c8", .75) as L:
        for _ in range(12): x, y = r.uniform(0, p.w), r.uniform(.5, .68) * p.h; L.stroke((x, y), (x + r.uniform(-3, 3), y + r.uniform(10, 24)), 2.2)
    p.lay("6b4f34", smooth(.62, .8, p.noise(22, 12, 9)) * smooth(.36, .1, v) * .55)
    return p


def skin_onion():
    p = Pad(480, 250, ("8a4e24", "b8763a", "d29a58"), 11, 34, 160, True, (.30, .72))
    v = 1 - p.y / p.h; r = p.r
    p.lay("e0b87c", smooth(.60, .72, v) * .45); p.lay("6d3a1c", smooth(.16, .03, v) * .7)
    p.lay("9c4f34", smooth(.62, .74, p.noise(60, 70, 13)) * .45)
    with p.layer(k=.85) as L:                               # жилки шелухи сходятся к шейке и донцу
        for x in np.arange(0, p.w, 9.5):
            a, b = r.uniform(.0, .22), r.uniform(.74, 1.)
            if r.random() < .3: b = r.uniform(.4, .6)
            c = r.uniform(-4, 4)
            L.path([(x + c * math.sin(t * 3), p.h * t) for t in np.linspace(a, b, 9)], r.choice([1.0, 1.3, 1.9]), (.3, .15))
        for _ in range(12): L.hatch(r.uniform(0, p.w), r.uniform(.35, .7) * p.h, r.integers(4, 7), 4.4, r.uniform(18, 34), 1.57, 1.6)
        for _ in range(5):                                  # надрывы
            x, y = r.uniform(0, p.w), r.uniform(.2, .55) * p.h
            L.path([(x, y), (x + 9, y + 5), (x + 15, y + 2), (x + 25, y + 11), (x + 31, y + 26)], 2.4)
    with p.layer("ecc78c", .8) as L:
        for _ in range(17): x, y = r.uniform(0, p.w), r.uniform(.3, .6) * p.h; L.stroke((x, y), (x + r.uniform(-2, 2), y + r.uniform(18, 50)), 2.1)
    return p


def skin_garlic():
    p = Pad(480, 230, ("a8977c", "d8cbb0", "ebe2cd"), 21, 40, 120, True, (.28, .66))
    v = 1 - p.y / p.h; r = p.r
    u = p.x / p.w
    valley = np.abs(np.sin(CLOVES / 2 * u * TAU))
    p.lay("8d7a62", smooth(.42, .05, valley) * smooth(.02, .12, v) * smooth(.80, .55, v) * .75)
    st = smooth(.60, .74, p.noise(11, 120, 22)) * smooth(.12, .3, v) * smooth(.85, .6, v)
    p.lay("8a5a72", st * .55)
    with p.layer(k=.88) as L:
        for i in range(CLOVES):
            x = i * p.w / CLOVES
            L.path([(x + 2 * math.sin(t * 5 + i), p.h * t) for t in np.linspace(.26, .97, 12)], 2.8, (.15, .5))
            for d in (7, -8, 15): L.path([(x + d * math.sin(math.pi * min(1, t * 1.05)), p.h * t) for t in np.linspace(r.uniform(.3, .5), r.uniform(.75, .92), 9)], 1.3)
        for x in np.arange(0, p.w, 14): L.stroke((x, p.h * .04), (x + r.uniform(-3, 3), p.h * r.uniform(.2, .36)), 1.5, r.uniform(-2, 2))
        for i in range(CLOVES): L.hatch((i + .32) * p.w / CLOVES, .62 * p.h, 5, 4., 20, 1.57, 1.3)
    return p


def skin_carrot():
    p = Pad(230, 480, ("9c5a1c", "c67a2a", "dda04c"), 31, 90, 30, True, (.33, .72))
    v = 1 - p.y / p.h; r = p.r
    e = .885 + .05 * (p.noise(22, 200, 33) - .5)
    p.lay("6f3b52", smooth(-.03, .035, v - e) * .85); p.lay("8a5a2a", smooth(.10, .0, v) * .5)
    with p.layer(k=.9) as L:
        y = 14.
        while y < p.h - 8:                                  # поперечные складки не доходят по кругу
            for _ in range(r.integers(1, 4)):
                x, n = r.uniform(0, p.w), r.uniform(22, 78)
                L.path([(x + n * t, y + 2.4 * math.sin(t * math.pi) + r.uniform(-.3, .3)) for t in np.linspace(0, 1, 6)], r.uniform(1.3, 2.5))
            y += r.uniform(9, 19)
        for _ in range(15): L.hatch(r.uniform(0, p.w), r.uniform(.05, .85) * p.h, r.integers(4, 7), 4.6, r.uniform(9, 17), .1, 1.5, along=1.57)
        for _ in range(10): x, y = r.uniform(0, p.w), r.uniform(.2, .9) * p.h; L.dot(x, y, 2.8, 1.3); L.stroke((x, y), (x + r.uniform(6, 13), y + r.uniform(-3, 5)), 1.1)
    with p.layer("efbf74", .75) as L:
        for _ in range(26): x, y = r.uniform(0, p.w), r.uniform(.12, .95) * p.h; L.stroke((x, y), (x + r.uniform(10, 26), y + 1), 1.9)
    return p


def _tree_fruit(seed, tones, blush, blush2, h, at=.55):
    p = Pad(480, h, tones, seed, 80, 60, True)
    v = 1 - p.y / p.h
    b = smooth(.40, .66, p.noise(150, 130, seed + 3, 3))
    p.lay(blush, b * smooth(.02, .3, v) * .85)
    p.lay(blush2, b * smooth(.52, .70, p.noise(12, 90, seed + 4)) * .75)
    return p, v, p.r


def skin_apple():
    p, v, r = _tree_fruit(41, ("a39c48", "b5ab57", "c9bd72"), "a34a34", "7a2a22", 230)
    with p.layer("8c3428", .7) as L:
        for x in np.arange(0, p.w, 5.5):
            if p.r.random() < .75: y = p.r.uniform(.12, .5); L.stroke((x, p.h * y), (x + p.r.uniform(-3, 3), p.h * (y + p.r.uniform(.14, .4))), p.r.uniform(1.5, 4.))
    p.lay("5d5a26", smooth(.90, .98, v) * .7); p.lay("6b4a2a", smooth(.10, .02, v) * .7)
    with p.layer("d9c98a", .7) as L:
        for _ in range(150): L.dot(r.uniform(0, p.w), r.uniform(.12, .86) * p.h, r.uniform(.7, 1.5))
    with p.layer(k=.86) as L:
        for x in np.arange(0, p.w, 10): L.stroke((x, 1), (x + r.uniform(-4, 4), p.h * r.uniform(.08, .20)), r.uniform(1.3, 2.4))
        for x in np.arange(3, p.w, 14): L.stroke((x, p.h - 1), (x + r.uniform(-3, 3), p.h * r.uniform(.84, .93)), 1.8)
        for _ in range(14): L.hatch(r.uniform(0, p.w), r.uniform(.3, .75) * p.h, r.integers(4, 9), 5., r.uniform(16, 36), 1.45, 1.7, 2)
        for _ in range(3): x, y = r.uniform(0, p.w), r.uniform(.4, .75) * p.h; L.dot(x, y, 3.6, 2.6)
    p.lay("6e4826", smooth(.88, .95, p.noise(20, 16, 45)) * .5)
    return p


def skin_pear():
    p, v, r = _tree_fruit(51, ("979044", "aea557", "c6ba74"), "a8843e", "966634", 270)
    p.lay("8a6234", smooth(.80, .95, v) * .55); p.lay("6b4a2a", smooth(.08, .01, v) * .7)
    p.lay("946a38", smooth(.66, .82, p.noise(30, 24, 53)) * .55)
    with p.layer("6a5226", .8) as L:
        for _ in range(230): L.dot(r.uniform(0, p.w), r.uniform(.05, .93) * p.h, r.uniform(.6, 1.6))
    with p.layer(k=.86) as L:
        for x in np.arange(0, p.w, 12): L.stroke((x, 1), (x + r.uniform(-4, 4), p.h * r.uniform(.06, .15)), 1.9)
        for x in np.arange(3, p.w, 14): L.stroke((x, p.h - 1), (x + r.uniform(-3, 3), p.h * r.uniform(.87, .94)), 1.8)
        for _ in range(15): L.hatch(r.uniform(0, p.w), r.uniform(.2, .78) * p.h, r.integers(4, 9), 5., r.uniform(16, 38), 1.6, 1.7, 2)
    with p.layer("dcd29a", .7) as L:
        for _ in range(9): x, y = r.uniform(0, p.w), r.uniform(.3, .6) * p.h; L.stroke((x, y), (x + r.uniform(-3, 3), y + r.uniform(18, 40)), 2.4)
    return p


def leaf(seed, tones, vein, w=300, h=340):
    """Капустный лист: черешок снизу, жилки веером."""
    p = Pad(w, h, tones, seed, 46, 52)
    r = p.r; cx = w / 2
    rim = np.minimum(np.minimum(p.x, w - p.x) / w, p.y / h)
    p.lay(tones[0], smooth(.10, .0, rim) * .55)
    ribs = [([(cx + 4 * math.sin(t * 4), h * (1 - t)) for t in np.linspace(0, .95, 14)], 17., 1.6)]
    for t in np.linspace(.04, .56, 4):
        for s in (-1, 1):
            t2, L = t + .05 * (s > 0), w * r.uniform(.43, .50)
            pts = [(cx + s * L * math.sin(q * 1.45), h * (1 - t2) - h * (.12 * q + .40 * q ** 1.7)) for q in np.linspace(0, 1, 11)]
            ribs.append((pts, 5., .7))
            for q in (3, 5, 7, 9):
                a, b = pts[q]; k = r.uniform(.7, 1.2)
                ribs.append(([(a, b), (a + s * 3 * k, b - 14 * k), (a - s * 3 * k, b - 31 * k)], 1.7, .5))
                ribs.append(([(a, b), (a + s * 10 * k, b - 3 * k), (a + s * 19 * k, b - 12 * k)], 1.6, .5))
    with p.layer(k=.62) as L:
        for pts, a, b in ribs: L.path(np.array(pts) + (1.3, 1.5), a + 1.5, (1.1, b / a * 1.4), .12)
    with p.layer(vein, 1.) as L:
        for pts, a, b in ribs: L.path(pts, a, (1.1, b / a), .1)
    with p.layer(k=.85) as L:
        for pts, a, _ in ribs[1:]:
            if a < 5: continue
            for q in (2, 4, 6):
                if r.random() < .8: L.hatch(pts[q][0], pts[q][1] + 5, 5, 4.2, r.uniform(9, 19), 1.4, 1.5, along=0)
        for y in np.arange(.1, .9, .035): L.stroke((cx + 7, h * y), (cx + 7 + r.uniform(6, 13), h * y + 5), 1.4)
    return p


def skin_ball():
    """Кочан целиком: листья внахлёст."""
    p = Pad(480, 260, ("66704a", "8d9763", "b2b784"), 71, 60, 50, True)
    r = p.r
    for i, (x, w) in enumerate([(0, 210), (150, 190), (300, 220), (420, 170)]):
        ctr = [(x + w / 2 * math.cos(t) * (1 + .03 * math.sin(7 * t)), p.h * (1.02 - .86 * math.sin(t) * (1 + .02 * math.sin(9 * t)))) for t in np.linspace(0, math.pi, 40)]
        with p.layer(["8d9763", "7d8857", "97a06b", "838d5b"][i], .85) as L: L.poly(ctr)
        with p.layer() as L: L.path(ctr, 3.4, (.6, .6))
        with p.layer("cfcfa2", .95) as L:
            L.path([(x, p.h), (x + 3, p.h * .55), (x, p.h * .24)], 8, (1, .25))
            for t in (.75, .58, .42):
                for s in (-1, 1): L.path([(x, p.h * t), (x + s * w * .18, p.h * (t - .09)), (x + s * w * .34, p.h * (t - .13))], 3.6, (1, .3))
        with p.layer(k=.8) as L:
            for _ in range(6): L.hatch(x + r.uniform(-.35, .35) * w, r.uniform(.35, .85) * p.h, 5, 4.6, r.uniform(12, 24), 1.3, 1.6)
    return p


def skin_egg():
    p = Pad(240, 150, ("b08a66", "cba884", "dfc4a2"), 81, 90, 60, True); r = p.r
    with p.layer("8f6442", .75) as L:
        for _ in range(170): L.dot(r.uniform(0, p.w), r.uniform(0, p.h), r.uniform(.4, 1.5))
    with p.layer(k=.75) as L:
        for _ in range(8): L.hatch(r.uniform(0, p.w), r.uniform(.3, .8) * p.h, 6, 4.4, r.uniform(9, 20), 1.4, 1.4)
    return p


def skin_white():
    p = Pad(200, 96, ("b9ac95", "ddd3bf", "eee7d8"), 82, 60, 40, True)
    with p.layer(k=.7) as L:
        for _ in range(7): L.hatch(p.r.uniform(0, p.w), p.r.uniform(.3, .8) * p.h, 5, 4.4, 14, 1.4, 1.3)
    return p


def skin_sausage():
    p = Pad(150, 640, ("4e2119", "7a382a", "9a5540"), 91, 50, 42, True, (.30, .74)); r = p.r
    p.lay("3a1812", smooth(.66, .8, p.noise(24, 40, 93)) * .6)
    with p.layer("b98368", .7) as L:
        for _ in range(120): L.dot(r.uniform(0, p.w), r.uniform(0, p.h), r.uniform(1., 2.8), r.uniform(.8, 1.8), r.uniform(0, 3))
    with p.layer(k=.88) as L:
        for y in np.arange(4, p.h, 13):                      # морщины кишки
            x, n = r.uniform(0, p.w), r.uniform(18, 60)
            L.path([(x + n * t, y + 4 * math.sin(t * 3 + y)) for t in np.linspace(0, 1, 6)], r.uniform(1.2, 2.3))
        for _ in range(18): L.hatch(r.uniform(0, p.w), r.uniform(0, 1) * p.h, 6, 4.4, r.uniform(9, 18), .2, 1.5, along=1.57)
    with p.layer("c98f74", .7) as L:
        for _ in range(28): x, y = r.uniform(0, p.w), r.uniform(0, p.h); L.stroke((x, y), (x + 2, y + r.uniform(9, 24)), 2.)
    return p


def clove():
    p = Pad(170, 130, ("b5a187", "dccdb2", "eee5d0"), 24, 26, 90, True); r = p.r
    p.lay("8a5a72", smooth(.56, .7, p.noise(10, 130, 25)) * .55)
    with p.layer(k=.85) as L:
        for x in np.arange(0, p.w, 19): L.path([(x + 2 * math.sin(t * 4), p.h * t) for t in np.linspace(r.uniform(0, .2), r.uniform(.7, 1), 7)], r.uniform(1., 1.9))
    return p


def clove_bare():
    p = Pad(170, 110, ("b9a67c", "dccfa8", "eee6cb"), 26, 70, 60, True); r = p.r
    with p.layer(k=.75) as L:
        for _ in range(7): L.hatch(r.uniform(0, p.w), r.uniform(.3, .7) * p.h, 5, 4.4, r.uniform(16, 30), 1.57, 1.3)
    return p


# ------------------------------------------------------------------ срезы
class Cut(Pad):
    """Срез вдоль оси: контур плода ложится на лист точь-в-точь как на модель."""
    def __init__(self, name, tones, seed, ppm=PPM, **k):
        R, (lo, hi) = RMAX[name], ZLIM[name]
        super().__init__(round(2 * R * ppm), round((hi - lo) * ppm), tones, seed, **k)
        q = PROF[name]
        self.ppm = ppm
        side = np.stack([self.w / 2 + q[:, 0] / R * self.w / 2, (hi - q[:, 1]) / (hi - lo) * self.h], 1)
        self.ring = np.concatenate([side, (side * (-1, 1) + (self.w, 0))[::-1]])
        self._depth()

    def _depth(self):
        m = np.zeros((self.H, self.W), np.uint8)
        cv2.fillPoly(m, [np.round(self.ring * S).astype(np.int32)], 1)
        m = cv2.copyMakeBorder(m, 1, 1, 1, 1, cv2.BORDER_CONSTANT, value=0)
        self.d = cv2.distanceTransform(m, cv2.DIST_L2, 5)[1:-1, 1:-1] / S      # точек до кожуры

    def rim(self, c, w=3.2, ink=1.5):
        self.lay(c, smooth(w + 1, w - .6, self.d))
        self.lay(INK, smooth(ink + .5, ink - .5, self.d) * .9)


class Round(Cut):
    """Круглый срез поперёк."""
    def __init__(self, r, tones, seed, ppm=PPM, shape=None, **k):
        n = round(2 * r * ppm)
        Pad.__init__(self, n, n, tones, seed, **k)
        t = np.linspace(0, TAU, 120, endpoint=False)
        f = np.array([shape(a) if shape else 1. for a in t])
        self.ring = np.stack([n / 2 + n / 2 * f * np.cos(t), n / 2 - n / 2 * f * np.sin(t)], 1)
        self.t, self.f = t, f
        self._depth()
        self.rr, self.aa = np.hypot(self.x - n / 2, self.y - n / 2) / (n / 2), np.arctan2(n / 2 - self.y, self.x - n / 2)


def cut_turnip():
    p = Cut("turnip", ("c9bb98", "e6dcc0", "f2ebd6"), 101, sx=70, sy=70)
    r, w, h = p.r, p.w, p.h
    p.lay("d3bfae", smooth(26, 6, p.d) * .5)
    with p.layer("a4937a", .8) as L:
        for d, k in ((15, 1.7), (20, 1.)):
            c = p.ring + (np.array([w / 2, h * .5]) - p.ring) * (d / (h * .5))
            L.path(c, k, (1, 1), .5)
        for i in range(30):                                  # волокна к корешку
            a = math.pi * (.08 + .84 * i / 29); R = r.uniform(.45, .8)
            L.path([(w / 2 + math.cos(a) * w * .42 * R * t ** 1.2, h * .95 - math.sin(a) * h * .85 * R * t) for t in np.linspace(.12, 1, 7)], r.uniform(.8, 1.5))
    with p.layer(k=.75) as L:
        for _ in range(9): L.hatch(r.uniform(.2, .8) * w, r.uniform(.3, .75) * h, 5, 5, r.uniform(9, 20), .7, 1.2)
    p.rim("d8c8a4", 5.); up = smooth(.45, .30, p.y / h); p.lay("7a4560", smooth(6.5, 5, p.d) * up * .95); p.lay(INK, smooth(2, 1, p.d) * .9)
    return p


def disc_turnip():
    p = Round(.046, ("c9bb98", "e6dcc0", "f2ebd6"), 102, sx=60, sy=60); r = p.r; n = p.w
    with p.layer("a4937a", .8) as L:
        for k, w in ((.80, 1.7), (.74, 1.)): L.path((p.ring - n / 2) * k + n / 2, w, (1, 1), .5)
        for i in range(30): a = i * TAU / 30 + r.uniform(-.08, .08); L.stroke((n / 2 + math.cos(a) * n * .10, n / 2 + math.sin(a) * n * .10), (n / 2 + math.cos(a) * n * r.uniform(.2, .36), n / 2 + math.sin(a) * n * r.uniform(.2, .36)), 1.2)
    with p.layer(k=.7) as L:
        for _ in range(5): L.hatch(r.uniform(.25, .75) * n, r.uniform(.25, .75) * n, 5, 5, 14, .7, 1.2)
    p.rim("8d5a70", 4.6)
    return p


def cut_onion():
    p = Cut("onion", ("c8c094", "e5dfc0", "f3efdc"), 111, sx=60, sy=60); r, w, h = p.r, p.w, p.h
    base = np.array([w / 2, h * .955])
    def shell(k, j=0.):
        q = (p.ring - base) * (k, k ** .8) + base
        return q + np.stack([j * np.sin(np.arange(len(q)) * .5), 0 * q[:, 0]], 1)
    ks = [.93, .83, .73, .62, .51, .40, .29, .18]
    for i, k in enumerate(ks):
        with p.layer(["dcd6ae", "f1ecd6"][i % 2], .75) as L: L.poly(shell(k))
    p.lay("b9bd7c", smooth(.20, .02, np.hypot((p.x - w / 2) / w, (p.y - h * .62) / h * .6)) * .6)
    with p.layer("8d8558", .95) as L:
        for i, k in enumerate(ks): L.path(shell(k, .5), 2.5 if i < 5 else 1.8, (1, 1), .4)
    with p.layer(k=.75) as L:
        for i, k in enumerate(ks[:-2]):
            q = shell(k - .03)
            for s in (range(6, 14), range(len(q) - 14, len(q) - 6)):
                for j in s:
                    if r.random() < .7: a, b = q[j], base + (q[j] - base) * .93; L.stroke(a, b, 1.3)
    with p.layer("8a5c34", .9) as L: L.dot(w / 2, h * .975, w * .10, h * .035)
    with p.layer(k=.9) as L: L.path([(w * .40, h * .955), (w * .5, h * .925), (w * .6, h * .955)], 2.4)
    p.rim("a8642e", 4.2)
    return p


def disc_onion():
    p = Round(.0445, ("c8c094", "e8e2c6", "f5f1e0"), 112, sx=60, sy=60); r, n = p.r, p.w
    for i, k in enumerate((.90, .78, .66, .53, .40, .27)):
        with p.layer(["dad4aa", "f2edd8"][i % 2], .8) as L: L.poly((p.ring - n / 2) * k * (1, 1 - .02 * i) + n / 2 + (i * .8, i * .4))
        with p.layer("8d8558", .95) as L: L.path((p.ring - n / 2) * k * (1, 1 - .02 * i) + n / 2 + (i * .8, i * .4), 2.5, (1, 1), .4)
    with p.layer("b9bd7c", .8) as L: L.dot(n / 2 + 2, n / 2, 9, 7)
    with p.layer(k=.65) as L:
        for i in range(44): a, k = r.uniform(0, TAU), r.choice([.88, .76, .64, .51]); L.stroke((n / 2 * (1 + k * math.cos(a)), n / 2 * (1 + k * math.sin(a))), (n / 2 * (1 + (k - .07) * math.cos(a)), n / 2 * (1 + (k - .07) * math.sin(a))), 1.3)
    p.rim("a8642e", 3.6)
    return p


def onion_ring():
    p = Pad(300, 36, ("beb88c", "e2dcbe", "f3efdc"), 113, 50, 20, True)
    p.lay("a7ab6c", smooth(.75, 1., p.y / p.h) * .5)
    with p.layer(k=.7) as L:
        for x in np.arange(0, p.w, 7): L.stroke((x, p.h), (x + 1, p.h * p.r.uniform(.4, .8)), 1.3)
        L.path([(x, 1.5) for x in range(0, p.w + 1, 10)], 1.6, (1, 1))
    return p


def cut_garlic():
    f = lambda a: garlic_lobe(a, .026)
    m = max(f(a) for a in np.linspace(0, TAU, 400))
    p = Round(.0405 * m, ("b7a988", "ddd2b6", "ece4cf"), 121, shape=lambda a: f(a) / m, sx=60, sy=60); r, n = p.r, p.w
    p.lay("a08c6e", .55 + 0 * p.d)
    for i in range(CLOVES):
        a0 = (i + .5) * TAU / CLOVES
        pts = []
        for t in np.linspace(0, TAU, 40, endpoint=False):
            rad = .60 + .265 * math.cos(t); da = .315 * math.sin(t) * (.55 + .55 * (rad - .3))
            pts.append((n / 2 + n / 2 * rad * math.cos(a0 + da), n / 2 - n / 2 * rad * math.sin(a0 + da)))
        with p.layer("8a5a72", .7) as L: L.path(pts + pts[:2], 7, (1, 1))
        with p.layer("ece2be", 1.) as L: L.poly(pts)
        with p.layer("cfc194", .8) as L: c = (n / 2 + n * .30 * math.cos(a0), n / 2 - n * .30 * math.sin(a0)); L.dot(*c, 9, 5, -a0)
        with p.layer() as L:
            L.path(pts + pts[:2], 2.3, (1, 1), .4)
            L.dot(*c, 2.2, 1.3, -a0)
            for k in (-.10, 0, .10): L.stroke((n / 2 + n * .37 * math.cos(a0 + k), n / 2 - n * .37 * math.sin(a0 + k)), (n / 2 + n * .41 * math.cos(a0 + k), n / 2 - n * .41 * math.sin(a0 + k)), 1.3)
    with p.layer("8d7350", 1.) as L: L.dot(n / 2, n / 2, n * .075)
    with p.layer() as L:
        L.path([(n / 2 + n * .078 * math.cos(t), n / 2 + n * .078 * math.sin(t)) for t in np.linspace(0, TAU, 20)], 2.2, (1, 1)); L.dot(n / 2, n / 2, 3)
    p.rim("d8cbb0", 4.)
    return p


def disc_carrot():
    p = Round(.0205, ("b0611c", "cf7f2a", "e2a04a"), 131, ppm=PPM * 1.8, sx=40, sy=40); r, n = p.r, p.w
    star = np.array([(n / 2 + n / 2 * (.46 + .06 * math.sin(5 * t) + .03 * math.sin(11 * t)) * math.cos(t), n / 2 + n / 2 * (.46 + .06 * math.sin(5 * t) + .03 * math.sin(11 * t)) * math.sin(t)) for t in np.linspace(0, TAU, 60)])
    with p.layer("eebf72", .95) as L: L.poly(star)
    with p.layer("85451a", .9) as L:
        L.path(star, 2., (1, 1), .5)
        for i in range(26): a = i * TAU / 26 + r.uniform(-.08, .08); L.stroke((n / 2 * (1 + .55 * math.cos(a)), n / 2 * (1 + .55 * math.sin(a))), (n / 2 * (1 + r.uniform(.72, .86) * math.cos(a)), n / 2 * (1 + r.uniform(.72, .86) * math.sin(a))), 1.4)
        for i in range(11): a = i * TAU / 11; L.stroke((n / 2, n / 2), (n / 2 * (1 + .32 * math.cos(a)), n / 2 * (1 + .32 * math.sin(a))), 1.)
    p.rim("8a4818", 4.)
    return p


def cut_carrot():
    p = Cut("carrot", ("b0611c", "cf7f2a", "e2a04a"), 132, ppm=2100, sx=40, sy=120); r, w, h = p.r, p.w, p.h
    q = p.ring.copy(); q[:, 0] = w / 2 + (q[:, 0] - w / 2) * .42; q[:, 1] = h * .02 + q[:, 1] * .93
    with p.layer("eebf72", .95) as L: L.poly(q)
    with p.layer("85451a", .9) as L:
        L.path(q, 1.9, (1, 1), .5)
        for y in np.arange(18, h * .92, 9):
            hw = np.interp(y, *zip(*sorted((b, abs(a - w / 2)) for a, b in p.ring[:len(p.ring) // 2])))
            for s in (-1, 1):
                if r.random() < .75: L.stroke((w / 2 + s * hw * .48, y), (w / 2 + s * hw * r.uniform(.7, .86), y - r.uniform(2, 7)), 1.3)
    p.lay("6f3b52", smooth(.05, .01, p.y / h) * .7)
    p.rim("8a4818", 3.4)
    return p


def _pome(name, tones, seed, rim, core, seeds):
    p = Cut(name, tones, seed, sx=80, sy=80); r, w, h = p.r, p.w, p.h
    p.lay("c9c07e", smooth(16, 5, p.d) * .55)
    p.lay("b98d50", smooth(.62, .8, p.noise(34, 34, seed + 5)) * .30)
    cx, cy, a, b = w / 2, h * core[0], w * core[1], h * core[2]
    heart = [(cx + a * math.sin(t) * (1 + .12 * math.cos(t)), cy - b * math.cos(t) * (1 - .10 * math.cos(2 * t))) for t in np.linspace(0, TAU, 50)]
    with p.layer("d8c88e", .75) as L: L.poly(heart)
    with p.layer("7d6a38", .9) as L:
        L.path(heart, 1.9, (1, 1), .5)
        L.path([(cx - 2, 4 + h * .10), (cx - 1, cy - b)], 2.2, (1, .6)); L.path([(cx + 3, 4 + h * .10), (cx + 2, cy - b)], 1.2)
        L.path([(cx, cy + b), (cx + 1, h * .93)], 1.9)
        for i in range(26): t = r.uniform(0, TAU); L.stroke((cx + a * 1.12 * math.sin(t), cy - b * 1.12 * math.cos(t)), (cx + a * r.uniform(1.3, 1.6) * math.sin(t), cy - b * r.uniform(1.25, 1.5) * math.cos(t)), 1.1)
    for s in (-1, 1):
        x, y = cx + s * a * .42, cy + b * .08
        with p.layer("9a8248", .9) as L: L.dot(x, y, a * .27, b * .50, s * .22)
        with p.layer() as L: L.path([(x + a * .27 * math.cos(t) - s * .2 * b * .5 * math.sin(t), y + b * .5 * math.sin(t)) for t in np.linspace(0, TAU, 20)], 1.7, (1, 1))
        with p.layer("4a2413", 1.) as L: L.dot(x, y + b * .06, a * .17, b * .33, s * .22)
        with p.layer("a5683c", .9) as L: L.stroke((x - 2, y - b * .1), (x - 3, y + b * .2), 1.8)
    with p.layer(k=.68) as L:
        for _ in range(12): L.hatch(r.uniform(.15, .85) * w, r.uniform(.2, .85) * h, 5, 5, r.uniform(9, 20), .7, 1.2)
    p.rim(rim, 4.)
    return p


def cut_apple(): return _pome("apple", ("cdbd8a", "e6dab0", "f2ebcf"), 141, "8f4a32", (.52, .145, .20), 2)
def cut_pear():
    p = _pome("pear", ("cdbf90", "e4dab4", "f0e9d0"), 151, "968c44", (.68, .125, .13), 2)
    with p.layer("a08c58", .8) as L:
        for _ in range(70): a, k = p.r.uniform(0, TAU), p.r.uniform(1.2, 2.1); L.dot(p.w / 2 + p.w * .125 * k * math.sin(a), p.h * .68 - p.h * .13 * k * math.cos(a), p.r.uniform(.7, 1.5))
    return p


def cut_cabbage():
    p = Cut("cabbage", ("a9b06e", "cfd096", "e4e2b8"), 161, ppm=2100, sx=40, sy=40); r, w, h = p.r, p.w, p.h
    base = np.array([w / 2, h * .80])
    n = len(p.ring); t = np.linspace(0, TAU, n)
    cols = ["8c9a58", "b9c07e", "a2ac68", "d6d8a2", "c0c586", "e6e4b8", "d0d19a", "efeac6"]
    for i, k in enumerate(np.linspace(.965, .20, 17)):       # листья уложены внахлёст и смяты
        amp = (1 - k) * 9 + 1.5
        q = (p.ring - base) * k + base
        q = q + np.stack([amp * np.sin(t * (9 + i % 4 * 2) + i * 1.7), amp * .8 * np.sin(t * (7 + i % 3 * 3) + i * 2.3)], 1)
        with p.layer(cols[min(7, i // 2 + i % 2 * 2)], .72) as L: L.poly(q)
        with p.layer("4b5230", .92) as L: L.path(q, 2.3 if i < 9 else 1.7, (1, 1), .6)
    with p.layer("4b5230", .85) as L:
        for _ in range(120):
            a, k = r.uniform(0, TAU), r.uniform(.15, .88)
            c = base + (p.ring[int(a / TAU * n) % n] - base) * k; b = a + r.uniform(-.7, .7)
            L.path([(c[0] + s * 9 * math.cos(b) + 3 * math.sin(s * 2), c[1] + s * 9 * math.sin(b) + 3 * math.cos(s * 3)) for s in np.linspace(-1, 1, 6)], r.uniform(1., 1.9))
    trunk = [(w * .43, h * 1.0), (w * .445, h * .82), (w * .43, h * .66), (w * .47, h * .56), (w * .5, h * .46), (w * .53, h * .56), (w * .57, h * .66), (w * .555, h * .82), (w * .57, h * 1.0)]
    arms = []
    for y, d, k in ((.90, .30, .20), (.80, .25, .22), (.71, .19, .20), (.62, .12, .15)):
        for s_ in (-1, 1): arms.append([(w * (.5 + s_ * d * math.sin(q * 1.5)), h * (y - k * q ** 2.1 * .8)) for q in np.linspace(.12, 1, 9)])
    with p.layer(k=.9) as L:
        L.path(trunk, 3); [L.path(a, 8.5, (1.2, .15)) for a in arms]
    with p.layer("f0ead0", 1.) as L:
        L.poly(trunk); [L.path(a, 5.5, (1.5, .1)) for a in arms]
    with p.layer(k=.7) as L:
        for y in np.arange(.62, .98, .035): L.stroke((w * .53, h * y), (w * .545, h * (y + .03)), 1.5); L.stroke((w * .48, h * y), (w * .485, h * (y + .025)), 1.)
    p.rim("6d7a48", 4.5)
    return p


def shred():
    p = Pad(180, 60, ("c9cd98", "dfe0b6", "f0efd6"), 171, 34, 22)
    p.lay("a4ab6c", smooth(.12, .0, np.minimum(p.y, p.h - p.y) / p.h) * .7)
    with p.layer("8c9458", .8) as L:
        L.path([(x, 30 + 5 * math.sin(x * .05)) for x in range(0, 181, 12)], 2., (1, 1), .5)
        for x in np.arange(8, 180, 21): L.stroke((x, 30), (x + 11, 30 + p.r.choice((-1, 1)) * p.r.uniform(9, 17)), 1.4)
    return p


def shred_pile():
    p = Pad(230, 176, ("5f6b3e", "7f8a50", "a0a868"), 172, 30, 30); r = p.r
    for c, n, w in (("4c5832", 80, 5.), ("a9b070", 90, 4.), ("4c5832", 60, 4.4), ("bfc58c", 60, 3.4), (INK, 40, 2.)):
        with p.layer(c, .95) as L:
            for _ in range(n):
                x, y, a, q, s = r.uniform(0, p.w), r.uniform(0, p.h), r.uniform(0, TAU), r.uniform(14, 34), r.uniform(1., 2.2)
                L.path([(x + q * math.cos(a + s * t), y + q * math.sin(a + s * t)) for t in np.linspace(0, 1, 8)], w, (.8, .6), .15)
    return p


def rind():
    p = Pad(560, 130, ("7c5426", "a87a3a", "c69c58"), 181, 60, 30, True); r = p.r
    p.lay("5c3a1c", smooth(.62, .8, p.noise(40, 22, 183)) * .5)
    with p.layer(k=.88) as L:
        for y in (.05, .95): L.path([(x, p.h * y + 1.5 * math.sin(x * .05)) for x in range(0, 561, 9)], 2.6, (1, 1), .5)
        for y in (.32, .52, .71): 
            for x in np.arange(0, p.w, 52):                   # отпечаток ткани и обода
                if r.random() < .8: L.path([(x + i * 8, p.h * y + r.uniform(-1.4, 1.4)) for i in range(r.integers(3, 7))], 1.5)
        for _ in range(22): L.hatch(r.uniform(0, p.w), r.uniform(.15, .75) * p.h, 5, 5, r.uniform(12, 24), 1.3, 1.6)
    return p


def rind_top():
    p = Round(.134, ("84592a", "b08442", "cfa863"), 182, ppm=1500, sx=70, sy=70); r, n = p.r, p.w
    p.lay("5c3a1c", smooth(.64, .8, p.noise(40, 40, 185)) * .45)
    with p.layer(k=.8) as L:
        for k in (.95, .90): L.path((p.ring - n / 2) * k + n / 2, 1.7, (1, 1), .6)
        for a in (.7, .7 + math.pi / 2):                      # сетка от холста
            for t in np.arange(-.9, .95, .13):
                m = math.sqrt(max(0, .84 - t * t)); c, s_ = math.cos(a), math.sin(a)
                for u0 in np.arange(-m, m, .22):
                    if r.random() < .55: L.path([(n / 2 * (1 + c * (u0 + e) - s_ * t), n / 2 * (1 + s_ * (u0 + e) + c * t)) for e in np.linspace(0, .15, 4)], 1.3)
        for _ in range(13): L.hatch(r.uniform(.2, .8) * n, r.uniform(.2, .8) * n, 5, 5, 18, .8, 1.5)
    return p


def paste():
    p = Pad(330, 180, ("b98f45", "d6b26a", "e6cc90"), 191, 80, 50); r, w, h = p.r, p.w, p.h
    e = np.minimum(np.minimum(p.y, h - p.y), w - p.x)          # корка: верх, низ, правый край
    p.lay("a5752f", smooth(17, 5, e) * .8); p.lay("7c5426", smooth(6.5, 5, e)); p.lay(INK, smooth(2, 1, e) * .9)
    with p.layer("8a6228", .95) as L:
        eyes = [(r.uniform(.08, .88) * w, r.uniform(.17, .83) * h, r.uniform(2.5, 9)) for _ in range(19)]
        for x, y, q in eyes: L.dot(x, y, q, q * .74, r.uniform(0, 3))
    with p.layer(k=.85) as L:
        for x, y, q in eyes: L.path([(x + q * math.cos(t), y + q * .74 * math.sin(t)) for t in np.linspace(math.pi * .9, TAU + .3, 10)], 1.8)
        for _ in range(6): x, y = r.uniform(.1, .8) * w, r.uniform(.2, .8) * h; L.path([(x, y), (x + 12, y + 3), (x + 20, y - 2), (x + 33, y + 3)], 1.4)
        for _ in range(9): L.hatch(r.uniform(.1, .9) * w, r.uniform(.2, .7) * h, 5, 5, r.uniform(9, 18), .8, 1.3)
    with p.layer("f3e0b0", .9) as L:
        for x, y, q in eyes: L.path([(x + (q + 1) * math.cos(t), y + (q + 1) * .76 * math.sin(t)) for t in np.linspace(.4, math.pi * .8, 8)], 1.7)
    return p


def lard(w, h, seed, skin=True):
    """Сало с торца: шкурка снизу, жир, прослойки мяса."""
    p = Pad(w, h, ("d3b8a0", "e8d5bf", "f3e8d8"), seed, 90, 40); r = p.r
    v = p.y / h
    wave = lambda c, a, s: c + a * np.sin(p.x / w * 5 + s) + a * .5 * np.sin(p.x / w * 11 + s * 2)
    for c, t, s in ((.36, .085, 1.), (.62, .045, 2.6)):
        m = smooth(t + .02, t - .02, np.abs(v - wave(c, .035, s)) + .035 * (p.noise(26, 12, seed + int(s * 9)) - .5))
        p.lay("8e3d30", m * .92); p.lay("5f241c", m * smooth(.55, .7, p.noise(30, 9, seed + 40)) * .7)
        with p.layer("c98873", .85) as L:
            for x in np.arange(4, w, 17):
                y = h * (c + .035 * math.sin(x / w * 5 + s) + .0175 * math.sin(x / w * 11 + s * 2)); L.path([(x, y + r.uniform(-4, 4)), (x + 8, y), (x + 15, y + r.uniform(-4, 4))], 1.6)
        with p.layer(k=.8) as L:
            for q in (-t, t):
                L.path([(x, h * (c + q + .035 * math.sin(x / w * 5 + s) + .0175 * math.sin(x / w * 11 + s * 2))) for x in np.arange(0, w + 1, 9)], 1.6, (1, 1), .6)
    p.lay("a06a38", smooth(.93, .945, v)); p.lay("6d4322", smooth(.975, .985, v) * .8)
    with p.layer(k=.85) as L:
        L.path([(x, h * .935 + 1.2 * math.sin(x * .1)) for x in np.arange(0, w + 1, 9)], 2., (1, 1)); L.path([(x, 1.5) for x in np.arange(0, w + 1, 9)], 2.2, (1, 1), .5)
        for _ in range(w // 28): L.hatch(r.uniform(.05, .95) * w, r.uniform(.05, .8) * h, 5, 5, r.uniform(8, 15), 1.1, 1.3)
    return p


def lard_top():
    p = Pad(330, 150, ("cdb39c", "e6d5c1", "f4ebde"), 205, 60, 44); r = p.r
    p.lay("b98a78", smooth(.7, .85, p.noise(50, 30, 206)) * .4)
    with p.layer("fbf6ec", 1.) as L:
        for _ in range(230): L.dot(r.uniform(0, p.w), r.uniform(0, p.h), r.uniform(.8, 2.2))
    with p.layer(k=.75) as L:
        for _ in range(55): L.dot(r.uniform(0, p.w), r.uniform(0, p.h), r.uniform(.8, 1.7))         # перец и сажа
        for _ in range(12): L.hatch(r.uniform(0, p.w), r.uniform(.1, .8) * p.h, 5, 5, r.uniform(10, 18), .9, 1.3)
    return p


def lard_skin():
    p = Pad(330, 150, ("6d4322", "9a6636", "b98650"), 207, 60, 30)
    with p.layer(k=.85) as L:
        for _ in range(26): L.hatch(p.r.uniform(0, p.w), p.r.uniform(0, p.h), 5, 5, 16, .4, 1.5)
        for _ in range(90): L.dot(p.r.uniform(0, p.w), p.r.uniform(0, p.h), 1.)
    return p


def disc_sausage():
    p = Round(.0205, ("6e2a20", "8f4030", "a9594420"[:6]), 211, ppm=PPM * 1.9, sx=26, sy=26); r, n = p.r, p.w
    with p.layer("e2c6a4", .95) as L:
        for _ in range(46):
            a, k = r.uniform(0, TAU), math.sqrt(r.random()) * .84; q = r.uniform(1.5, 6)
            x, y, b = n / 2 * (1 + k * math.cos(a)), n / 2 * (1 + k * math.sin(a)), r.uniform(0, 3)
            L.poly([(x + q * (1 + .4 * math.sin(3 * t + b)) * math.cos(t), y + q * .8 * (1 + .4 * math.sin(2 * t + b)) * math.sin(t)) for t in np.linspace(0, TAU, 10, endpoint=False)])
    with p.layer("4a1712", .85) as L:
        for _ in range(26): a, k = r.uniform(0, TAU), r.uniform(.1, .8); x, y = n / 2 * (1 + k * math.cos(a)), n / 2 * (1 + k * math.sin(a)); L.path([(x, y), (x + 5, y + 2), (x + 8, y + 7)], 1.5)
    p.rim("5a261c", 4.6)
    return p


def cut_egg():
    p = Cut("egg", ("cfc5b0", "eae2d0", "f6f1e6"), 221, sx=70, sy=70); r, w, h = p.r, p.w, p.h
    c = (w / 2, h * .56)
    with p.layer("c98f2e", 1.) as L: L.dot(*c, w * .285)
    k = np.hypot(p.x - c[0], p.y - c[1]) / (w * .285)
    p.lay("e0ae4c", smooth(.72, .6, np.hypot(p.x - c[0] + 5, p.y - c[1] + 6) / (w * .285)) * .8); p.lay("8a7a4a", smooth(.10, .02, np.abs(k - 1.02)) * .7)
    with p.layer("7d4f14", .9) as L:
        L.path([(c[0] + w * .285 * math.cos(t), c[1] + w * .285 * math.sin(t)) for t in np.linspace(0, TAU, 40)], 2., (1, 1), .5)
        for _ in range(4): L.hatch(c[0] + r.uniform(-14, 14), c[1] + r.uniform(-4, 14), 4, 4.4, 10, .8, 1.3)
    with p.layer(k=.6) as L:
        for _ in range(5): a = r.uniform(0, TAU); L.hatch(w / 2 + w * .38 * math.cos(a), h / 2 + h * .38 * math.sin(a), 4, 4.4, 9, .8, 1.2)
    p.rim("d9cfb9", 2.6, 1.8)
    return p


# ------------------------------------------------------------------ мелочь
def plain(w, h, tones, seed, ang=1.57, n=9, wrap=True, L_=14):
    p = Pad(w, h, tones, seed, 26, 26, wrap)
    with p.layer(k=.85) as L:
        for _ in range(n): L.hatch(p.r.uniform(0, w), p.r.uniform(.1, .8) * h, 5, 4.4, L_, ang, 1.5)
    return p


def green_leaf():
    p = Pad(120, 170, ("3f4a28", "6a763e", "8f985a"), 231, 40, 40); r = p.r
    with p.layer("aeb27a", .9) as L:
        L.path([(60, 168), (61, 90), (60, 4)], 5, (1, .3))
        for y in range(24, 160, 21):
            for s in (-1, 1): L.path([(60, y + 10), (60 + s * 26, y - 5), (60 + s * 52, y - 15)], 2.2, (1, .3))
    with p.layer(k=.88) as L:
        for y in range(16, 164, 9):
            for s in (-1, 1): L.stroke((60 + s * r.uniform(8, 40), y), (60 + s * r.uniform(12, 50), y + r.uniform(6, 13)), 1.6)
    return p


def wicker():
    """Плетение: прутья ходят через стойку то спереди, то сзади."""
    p = Pad(480, 120, ("4a2f1a", "6b4526", "805634"), 251, 60, 20, True); r = p.r
    n, rows = 24, 9; w, h = p.w / n, p.h / rows
    for j in range(rows):
        for i in range(n):
            if (i + j) % 2: continue
            x, y = i * w, (j + .5) * h; tone = ("b98a50", "a67a44", "c79a5e")[r.integers(3)]
            t = np.linspace(-.12, 2.12, 11); arc = [(x + q * w, y - 2.2 * math.sin(math.pi * min(1, max(0, q / 2)))) for q in t]
            with p.layer(INK, .95) as L: L.path(arc, h * 1.05, (.55, .55), .05)
            with p.layer(tone, 1.) as L: L.path(arc, h * .74, (.5, .5), .05)
            with p.layer("e0bb80", .85) as L: L.path([(a, b - h * .16) for a, b in arc[3:8]], 1.6)
            with p.layer(INK, .8) as L: L.path([(a, b + h * .18) for a, b in arc[1:4]], 1.4)
    return p


def withe():
    """Край и дужка: витой прут."""
    p = Pad(300, 44, ("7b5128", "a87a44", "c99c60"), 252, 40, 20, True)
    with p.layer(k=.9) as L:
        for x in np.arange(0, p.w, 15): L.path([(x, 44), (x + 9, 24), (x + 24, 0)], 2.6, (.8, .8))
    with p.layer("e4c088", .8) as L:
        for x in np.arange(7, p.w, 15): L.path([(x + 3, 34), (x + 12, 14)], 1.8)
    return p


def plank():
    p = Pad(420, 130, ("5d3e22", "85602f"[:6], "a67c48"), 253, 190, 9); r = p.r
    p.lay("4a301a", smooth(.66, .84, p.noise(120, 34, 254)) * .5)
    with p.layer(k=.88) as L:
        for y in np.arange(5, p.h, 8.5):
            x = r.uniform(-30, 40)
            while x < p.w:
                n = r.uniform(50, 160); L.path([(x + n * t, y + 2.2 * math.sin(t * 4 + y)) for t in np.linspace(0, 1, 9)], r.uniform(.9, 2.1)); x += n + r.uniform(10, 60)
        for x, y in ((96, 58), (300, 84)):
            for q in (5, 10, 16): L.path([(x + q * 1.5 * math.cos(t), y + q * .72 * math.sin(t)) for t in np.linspace(0, TAU, 18)], 1.5, (1, 1))
        for y in (2, 128): L.path([(x, y) for x in range(0, 421, 12)], 3., (1, 1), .4)
        for x in (12, 408):
            for y in (32, 98): L.dot(x, y, 4.2)
    with p.layer("c89c62", .7) as L:
        for _ in range(26): x, y = r.uniform(0, p.w), r.uniform(6, p.h - 6); L.path([(x, y), (x + 20, y + 1), (x + r.uniform(30, 60), y)], 1.7)
    return p


SLASH = .34                                  # где крест на каравае, доля радиуса — ширина надреза
def bread_top():
    p = Round(.112, ("8a4f22", "b4733a", "cd9354"), 261, ppm=1650, sx=44, sy=44); r, n = p.r, p.w
    p.lay("6d3a18", smooth(.72, 1.02, p.rr) * .75)
    p.lay("5d3014", smooth(.70, .84, p.noise(30, 30, 263)) * .5)
    dust = smooth(.46, .74, p.noise(16, 16, 264)) * smooth(.92, .55, p.rr)
    p.lay("ead9b8", dust * .62)
    for a in (.42, .42 + math.pi / 2):                       # крест: рваный край, внутри светлый мякиш
        c, s_ = math.cos(a), math.sin(a)
        u, v = ((p.x - n / 2) * c + (p.y - n / 2) * s_) / (n / 2), (-(p.x - n / 2) * s_ + (p.y - n / 2) * c) / (n / 2)
        w = .105 * np.sqrt(np.clip(1 - (u / .74) ** 2, 0, 1)) + .02 * (p.noise(9, 9, 265) - .5) * (np.abs(u) < .74)
        p.lay("6d3a18", smooth(.055, .0, np.abs(v) - w) * (w > .004) * .9)
        p.lay("e2b878", smooth(.012, -.012, np.abs(v) - w * .82) * (w > .01)); p.lay("f0d5a0", smooth(.01, -.03, np.abs(v) - w * .4) * (w > .03) * .8)
        with p.layer(k=.92) as L:
            for sg in (-1, 1):
                t = np.linspace(-.73, .73, 40); e = .105 * np.sqrt(np.clip(1 - (t / .74) ** 2, 0, 1)) + r.uniform(-.008, .008, 40)
                L.path([(n / 2 * (1 + q * c - sg * z * s_), n / 2 * (1 + q * s_ + sg * z * c)) for q, z in zip(t, e)], 2.7)
            for q in np.arange(-.6, .62, .075):
                if abs(q) > .12: L.path([(n / 2 * (1 + q * c + .07 * s_), n / 2 * (1 + q * s_ - .07 * c)), (n / 2 * (1 + (q + .03) * c - .03 * s_), n / 2 * (1 + (q + .03) * s_ + .03 * c))], 1.4)
    with p.layer(k=.85) as L:
        for _ in range(15):
            a, k = r.uniform(0, TAU), r.uniform(.45, .85); L.hatch(n / 2 * (1 + k * math.cos(a)), n / 2 * (1 + k * math.sin(a)), 5, 4.6, r.uniform(10, 20), a + 1.57, 1.5, along=a)
        for _ in range(9): a, k = r.uniform(0, TAU), r.uniform(.4, .85); x, y = n / 2 * (1 + k * math.cos(a)), n / 2 * (1 + k * math.sin(a)); L.path([(x, y), (x + 6, y + 4), (x + 9, y + 11), (x + 17, y + 13)], 1.6)
    return p


def crust():
    p = Pad(480, 90, ("5d3014", "8a4f22", "ab6c36"), 266, 50, 26, True); r = p.r
    p.lay("3f2210", smooth(.55, 1., p.y / p.h) * .7); p.lay("ead9b8", smooth(.60, .8, p.noise(18, 12, 267)) * smooth(.5, .1, p.y / p.h) * .5)
    with p.layer(k=.87) as L:
        for x in np.arange(0, p.w, 21): L.hatch(x, p.h * r.uniform(.25, .7), 4, 4.4, r.uniform(12, 24), 1.45, 1.6)
    return p


PADS = {
    "turnip": skin_turnip, "onion": skin_onion, "garlic": skin_garlic, "carrot": skin_carrot, "apple": skin_apple, "pear": skin_pear,
    "ball": skin_ball, "egg": skin_egg, "white": skin_white, "sausage": skin_sausage, "clove": clove, "clove_bare": clove_bare,
    "leaf_out": lambda: leaf(61, ("66744a", "8a9762", "adb682"), "cdd2a4"), "leaf_in": lambda: leaf(62, ("8f9a62", "b0b880", "ced1a0"), "e4e4c2"),
    "turnip_cut": cut_turnip, "turnip_disc": disc_turnip, "onion_cut": cut_onion, "onion_disc": disc_onion, "onion_ring": onion_ring,
    "garlic_cut": cut_garlic, "carrot_disc": disc_carrot, "carrot_cut": cut_carrot, "apple_cut": cut_apple, "pear_cut": cut_pear,
    "cabbage_cut": cut_cabbage, "shred": shred, "shred_pile": shred_pile, "rind": rind, "rind_top": rind_top, "paste": paste,
    "lard_face": lambda: lard(200, 150, 201), "lard_side": lambda: lard(420, 150, 202), "lard_top": lard_top, "lard_skin": lard_skin,
    "sausage_disc": disc_sausage, "egg_cut": cut_egg, "leaf": green_leaf, "wicker": wicker, "withe": withe, "plank": plank, "bread_top": bread_top, "crust": crust,
    "deep": lambda: Pad(40, 40, ("1a120d", "221811", "2a1e15"), 270, 20, 20),
    "stalk": lambda: plain(60, 90, ("4a5530", "76813f", "a3a765"), 241), "stem": lambda: plain(48, 80, ("3c2616", "644428", "86603a"), 242),
    "root": lambda: plain(60, 110, ("8d7650", "c0aa7c", "d9c79c"), 243, .1), "string": lambda: plain(60, 60, ("83683c", "b2935a", "cfb27a"), 244, .7, 8),
}
