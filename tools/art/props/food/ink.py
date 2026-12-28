"""Холст: две-три краски и тушь. Координаты — в точках листа, y вниз; wrap — рисунок замкнут по кругу."""
import math
import numpy as np, cv2
S = 2                       # рисуем вдвое крупнее листа
SH = 4
INK = "15100d"
EARTH, CHROMA = 70, 31     # тон лагеря в градусах круга Lab и потолок насыщенности


def rgb(c):
    return np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255 if isinstance(c, str) else np.array(c, np.float32) / 255


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def weather(im):
    """Общая пелена: светлое темнее, яркое глуше, тон на треть ближе к бурому лагерю (замер по кадру, #721)."""
    L, a, b = cv2.split(cv2.cvtColor(im.astype(np.float32) / 255, cv2.COLOR_RGB2LAB))
    L = L * (.82 - .13 * smooth(50, 92, L))
    c = CHROMA * np.tanh(.86 * np.hypot(a, b) / CHROMA)
    turn = (np.degrees(np.arctan2(b, a)) - EARTH + 180) % 360 - 180
    h = np.radians(EARTH + .68 * turn)
    out = cv2.cvtColor(cv2.merge([L, c * np.cos(h), c * np.sin(h)]).astype(np.float32), cv2.COLOR_LAB2RGB)
    return np.round(np.clip(out, 0, 1) * 255).astype(np.uint8)


class Pad:
    def __init__(self, w, h, tones, seed=1, sx=60, sy=40, wrap=False, cuts=(.36, .70)):
        self.w, self.h, self.W, self.H, self.wrap = w, h, w * S, h * S, wrap
        self.r = np.random.default_rng(seed)
        n = self.noise(sx, sy, seed + 1)
        d, m, l = (rgb(c) for c in tones)
        a, b = smooth(cuts[0] - .03, cuts[0] + .03, n)[..., None], smooth(cuts[1] - .03, cuts[1] + .03, n)[..., None]
        self.a = (d * (1 - a) + m * a) * (1 - b) + l * b
        self.a *= (1 + .10 * (self.noise(7, 7, seed + 2, 2) - .5))[..., None]
        y, x = np.mgrid[0:self.H, 0:self.W].astype(np.float32)
        self.x, self.y = x / S, y / S

    def noise(self, sx, sy, seed, octaves=4):
        r = np.random.default_rng(seed)
        out, amp = np.zeros((self.H, self.W), np.float32), 1.
        for _ in range(octaves):
            gw, gh = max(2, round(self.w / sx)), max(2, round(self.h / sy)) + 3
            g = r.random((gh, gw)).astype(np.float32)
            if self.wrap:
                g = np.hstack([g, g, g])
                big = cv2.resize(g, (self.W * 3, int(self.H * gh / (gh - 3)) + 1), interpolation=cv2.INTER_CUBIC)[:self.H, self.W:2 * self.W]
            else:
                g = np.hstack([g, r.random((gh, 2)).astype(np.float32)])
                big = cv2.resize(g, (int(self.W * (gw + 2) / gw) + 1, int(self.H * gh / (gh - 3)) + 1), interpolation=cv2.INTER_CUBIC)[:self.H, :self.W]
            out += amp * big
            amp *= .55; sx = max(1.5, sx / 2); sy = max(1.5, sy / 2)
        lo, hi = np.percentile(out, (1, 99))
        return np.clip((out - lo) / (hi - lo), 0, 1)

    def lay(self, c, k):
        k = np.clip(k, 0, 1)[..., None]
        self.a = self.a * (1 - k) + rgb(c) * k

    def layer(self, c=INK, k=.92):
        return Layer(self, c, k)

    def out(self, scale=1.):
        im = np.round(np.clip(self.a, 0, 1) * 255).astype(np.uint8)
        return im if scale == S else cv2.resize(im, (self.w, self.h), interpolation=cv2.INTER_AREA)


class Layer:
    def __init__(self, pad, c, k):
        self.p, self.c, self.k, self.m, self.r = pad, c, k, np.zeros((pad.H, pad.W), np.uint8), pad.r

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.p.lay(self.c, self.m.astype(np.float32) / 255 * self.k)

    def poly(self, q):
        q = np.asarray(q, float) * S
        for dx in ((-self.p.W, 0, self.p.W) if self.p.wrap else (0,)):
            cv2.fillPoly(self.m, [np.round((q + (dx, 0)) * (1 << SH)).astype(np.int32)], 255, cv2.LINE_AA, SH)

    def path(self, pts, w, taper=(.25, .15), press=.35):
        """Линия пером: нажим живой, концы тоньше."""
        pts = np.asarray(pts, float)
        s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(pts, axis=0).T))])
        if s[-1] < .4: return
        n = max(4, min(160, int(s[-1] / 3)))
        u = np.linspace(0, s[-1], n)
        q = np.stack([np.interp(u, s, pts[:, 0]), np.interp(u, s, pts[:, 1])], 1)
        d = np.gradient(q, axis=0); d /= np.maximum(np.hypot(*d.T), 1e-6)[:, None]
        t = u / s[-1]
        k = np.interp(t, [0, .18, .8, 1], [taper[0], 1, 1, taper[1]])
        j = np.interp(t, np.linspace(0, 1, max(3, n // 7)), 1 + press * (self.r.random(max(3, n // 7)) - .5) * 2)
        e = np.stack([-d[:, 1], d[:, 0]], 1) * (w * k * j / 2)[:, None]
        self.poly(np.concatenate([q + e, (q - e)[::-1]]))

    def stroke(self, p0, p1, w, bend=0., taper=(.5, .12)):
        p0, p1 = np.array(p0, float), np.array(p1, float)
        d = p1 - p0; L = np.hypot(*d)
        if L < .5: return
        t = np.linspace(0, 1, 7)[:, None]
        self.path(p0 + d * t + np.array([-d[1], d[0]]) / L * (bend * 4 * t * (1 - t)), w, taper, .15)

    def dot(self, x, y, r, ry=None, a=0.):
        t = np.linspace(0, math.tau, 14, endpoint=False)
        ry = ry or r
        X, Y = r * np.cos(t), ry * np.sin(t)
        self.poly(np.stack([x + X * math.cos(a) - Y * math.sin(a), y + X * math.sin(a) + Y * math.cos(a)], 1))

    def hatch(self, x, y, n, step, L, ang, w=1.5, bend=0., jit=.3, along=None):
        """Пучок параллельных штрихов: середина пучка длиннее."""
        r = self.r
        dx, dy = math.cos(ang), math.sin(ang)
        ax, ay = (math.cos(along), math.sin(along)) if along is not None else (-dy, dx)
        for i in range(n):
            t = (i - (n - 1) / 2)
            k = (1 - .55 * abs(t) / (n / 2 + .5)) * r.uniform(1 - jit, 1 + jit * .4)
            c = (x + ax * t * step + r.uniform(-.5, .5), y + ay * t * step + r.uniform(-.5, .5))
            self.stroke(c, (c[0] + dx * L * k, c[1] + dy * L * k), w * r.uniform(.75, 1.2), bend)
