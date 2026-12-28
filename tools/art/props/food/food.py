"""Еда лагеря: python3 tools/art/props/food/food.py [папка] -> assets/props/food_kit.glb и .png. Имя узла — имя вещи, начало у опоры, у связок — у петли."""
import math, random, sys
from pathlib import Path
import numpy as np
ARGS = sys.argv[1:]          # соседний модуль меняет sys.argv
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent)); sys.path.insert(0, str(HERE))
import build as B
from mathutils import Matrix, Vector
from PIL import Image
import paint, ink
from shapes import PROF, RMAX, ZLIM, CLOVES, garlic_lobe, TAU

R = lambda deg, ax: Matrix.Rotation(math.radians(deg), 4, ax)
T = lambda x=0, y=0, z=0: Matrix.Translation((x, y, z))
K = lambda x=1, y=None, z=None: Matrix.Diagonal((x, x if y is None else y, x if z is None else z, 1))


class Piece:
    """Кусок до укладки: грани с развёрткой. Двигаем, роняем на опору, складываем."""
    def __init__(self, faces=()):
        self.f = list(faces)

    def __add__(self, o):
        return Piece(self.f + o.f)

    def t(self, *ms):
        m = Matrix()
        for q in ms: m = m @ q
        a = np.array(m)
        flip = np.linalg.det(a[:3, :3]) < 0
        out = []
        for p, uv, ink_ in self.f:
            q = p @ a[:3, :3].T + a[:3, 3]
            out.append((q[::-1], uv[::-1], ink_) if flip else (q, uv, ink_))
        return Piece(out)

    def low(self):
        return min(p[:, 2].min() for p, _, _ in self.f)

    def drop(self, z=0.):
        return self.t(T(0, 0, z - self.low()))

    def mid3(self):
        a = np.concatenate([p for p, _, _ in self.f]); c = (a.min(0) + a.max(0)) / 2
        return self.t(T(*-c))

    def t0(self, at):
        return self.t(T(*at))

    def mid(self):
        a = np.concatenate([p for p, _, _ in self.f]); lo, hi = a.min(0), a.max(0)
        return self.t(T(-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, 0))


def grid(key, P, U=None, V=None, ink_=True, flip=False):
    """P[i][j]: i — против часовой, j — вверх; наружу смотрит правильная сторона."""
    P = np.asarray(P, float); n, m = P.shape[0] - 1, P.shape[1] - 1
    U = np.linspace(0, 1, n + 1) if U is None else U
    if V is None:
        s = np.linalg.norm(np.diff(P, axis=1), axis=2).max(0); V = np.concatenate([[0], np.cumsum(s)]) / max(s.sum(), 1e-9)
    F = []
    for i in range(n):
        for j in range(m):
            q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            if flip: q.reverse()
            p = np.array([P[a, b] for a, b in q])
            F.append((p, [(key, U[a], V[b]) for a, b in q], ink_))
    return Piece(F)


def poly(key, pts, uv, ink_=True):
    return Piece([(np.asarray(pts, float), [(key, u, v) for u, v in uv], ink_)])


def spin(key, name, shape=None, n=24, a0=0., a1=TAU, tile=1., skip=1):
    """Тело вращения с правкой формы shape(угол, r, z) -> точка. skip — для куч: каждая вторая точка профиля."""
    q = PROF[name] if skip == 1 else np.vstack([PROF[name][:-1:skip], PROF[name][-1:]])
    A = np.linspace(a0, a1, n + 1)
    f = shape or (lambda a, r, z: (r * math.cos(a), r * math.sin(a), z))
    return grid(key, [[f(a, r, z) for r, z in q] for a in A], U=A / TAU * tile)


def cap(key, name, a, shape=None, half=False, back=False):
    """Срез плоскостью через ось: угол a — правый край."""
    q, (lo, hi), rm = PROF[name], ZLIM[name], RMAX[name]
    f = shape or (lambda a, r, z: (r * math.cos(a), r * math.sin(a), z))
    pts = [f(a, r, z) for r, z in q]; uv = [(.5 + r / rm / 2, (z - lo) / (hi - lo)) for r, z in q]
    if half:
        pts += [f(a + math.pi, r, z) for r, z in q[::-1][1:-1]]; uv += [(.5 - r / rm / 2, (z - lo) / (hi - lo)) for r, z in q[::-1][1:-1]]
    return poly(key, pts[::-1], uv[::-1]) if back else poly(key, pts, uv)


def half(skin, cut, name, shape=None, n=14):
    """Половина y > 0, срезом к −Y."""
    return spin(skin, name, shape, n, 0, math.pi) + cap(cut, name, 0, shape, half=True)


def wedge(skin, cut, name, deg, shape=None, n=5, a0=0.):
    a1 = a0 + math.radians(deg)
    return spin(skin, name, shape, n, a0, a1) + cap(cut, name, a0, shape) + cap(cut, name, a1, shape, back=True)


def tube(key, path, rad, n=10, turn=0., caps=(None, None), U=(0., 1.), V=None, shape=None):
    """Трубка вдоль линии: рамка переносится без закрутки."""
    path = np.asarray(path, float); m = len(path)
    rad = np.full(m, rad) if np.isscalar(rad) else np.asarray(rad)
    Tn = np.gradient(path, axis=0); Tn /= np.linalg.norm(Tn, axis=1)[:, None]
    x = np.cross(Tn[0], (0, 0, 1.) if abs(Tn[0][2]) < .9 else (1., 0, 0)); x /= np.linalg.norm(x)
    X = []
    for t in Tn:
        x = x - t * np.dot(x, t); x /= np.linalg.norm(x); X.append(x)
    Y = [np.cross(t, x) for t, x in zip(Tn, X)]
    f = shape or (lambda a, i: 1.)
    P = [[path[j] + rad[j] * f(a, j) * (math.cos(a) * X[j] + math.sin(a) * Y[j]) for j in range(m)] for a in np.linspace(0, TAU, n + 1) + turn]
    out = grid(key, P, U=np.linspace(*U, n + 1), V=V)
    for e, c in zip((0, m - 1), caps):
        if c:
            ring = [P[i][e] for i in range(n)]
            uv = [(.5 + .5 * math.cos(TAU * i / n), .5 + .5 * math.sin(TAU * i / n)) for i in range(n)]
            out += poly(c, ring[::-1] if e == 0 else ring, uv[::-1] if e == 0 else uv)
    return out


def disc(face, side, r, h, n=20, shape=None, back=None, wob=0.):
    """Плоский кружок: низ z = 0."""
    A = np.linspace(0, TAU, n + 1); f = shape or (lambda a: 1.)
    ring = [(r * f(a) * math.cos(a), r * f(a) * math.sin(a)) for a in A]
    k = max(f(a) for a in A)
    uv = [(.5 + x / r / k / 2, .5 + y / r / k / 2) for x, y in ring[:-1]]
    w = [wob * math.sin(2 * a + .7) for a in A]
    P = [[(x, y, z0), (x, y, h + z0)] for (x, y), z0 in zip(ring, w)]
    out = grid(side, P, V=[.35, .65])
    if wob:
        for i in range(n):
            j = (i + 1) % n
            out += poly(face, [(0, 0, h), P[i][1], P[j][1]], [(.5, .5), uv[i], uv[j]]) + poly(back or face, [(0, 0, 0), P[j][0], P[i][0]], [(.5, .5), uv[j], uv[i]])
        return out
    return out + poly(face, [(x, y, h) for x, y in ring[:-1]], uv) + poly(back or face, [(x, y, 0) for x, y in ring[:-1]][::-1], uv[::-1])


def block(size, keys, n=(8, 3, 3), wob=0., seed=1, soft=.16):
    """Мягкий брусок: keys — торцы, бока, верх, низ."""
    q = random.Random(seed); ph = [q.uniform(0, 6) for _ in range(6)]
    a, b, c = (s / 2 for s in size)
    def f(x, y, z):
        X = x * math.sqrt(1 - soft * (y * y + z * z) / 2 * .25); Y = y * math.sqrt(1 - soft * (x ** 4 * .4 + z * z)); Z = z * math.sqrt(1 - soft * (x ** 4 * .4 + y * y))
        return (X * a, Y * b + wob * math.sin(2.3 * x + ph[0]) * .8, Z * c + wob * math.sin(2.9 * x + ph[1]) * (.35 + .65 * (z + 1) / 2) + wob * .4 * math.sin(3 * y + ph[2]) * (z + 1) / 2)
    L = [np.linspace(-1, 1, k + 1) for k in n]
    u = [np.linspace(0, 1, k + 1) for k in n]
    end, side, top, low = keys
    return (grid(side, [[f(x, -1, z) for z in L[2]] for x in L[0]], u[0], u[2]) + grid(side, [[f(-x, 1, z) for z in L[2]] for x in L[0]], 1 - u[0], u[2])
            + grid(end, [[f(1, y, z) for z in L[2]] for y in L[1]], u[1], u[2]) + grid(end, [[f(-1, -y, z) for z in L[2]] for y in L[1]], 1 - u[1], u[2])
            + grid(top, [[f(x, y, 1) for y in L[1]] for x in L[0]], u[0], u[1]) + grid(low, [[f(x, y, -1) for y in L[1]] for x in L[0]], u[0], u[1], flip=True))


# ------------------------------------------------------------------ формы
def organic(k2=.02, k3=.02, k5=.0, p=(0., 1., 2.), lean=0.):
    def f(a, r, z):
        q = 1 + k2 * math.sin(2 * a + p[0]) + k3 * math.sin(3 * a + p[1]) + k5 * math.cos(5 * a + p[2])
        return (r * q * math.cos(a) + lean * z * z, r * q * math.sin(a), z)
    return f

def garlicky(a, r, z):
    q = garlic_lobe(a, z); return (r * q * math.cos(a), r * q * math.sin(a), z)

def carrotty(seed):
    q = random.Random(seed); ph = [q.uniform(0, 6) for _ in range(4)]
    def f(a, r, z):
        k = 1 + .028 * math.sin(z * 190 + ph[0]) + .02 * math.sin(z * 83 + 2 * a + ph[1])
        return (r * k * math.cos(a) + .006 * math.sin(z * 15 + ph[2]) - .006 * math.sin(ph[2]), r * k * math.sin(a) + .004 * math.sin(z * 22 + ph[3]) - .004 * math.sin(ph[3]), z)
    return f

def stem(x, y, z, L=.028, bend=.010, r=.0026):
    t = np.linspace(0, 1, 5)
    return tube("stem", [(x + bend * q * q, y, z + L * q) for q in t], r * (1 + .5 * np.abs(t - .45) + .5 * (t > .9)), 6, caps=(None, "stem"))

def stalks(x, y, z, n, L, spread, seed, r=.0038):
    q = random.Random(seed); out = Piece()
    for i in range(n):
        a = TAU * i / n + q.uniform(-.3, .3); s, l = spread * q.uniform(.6, 1.1), L * q.uniform(.6, 1.15)
        d = q.uniform(.25, .75)
        out += tube("stalk", [(x + math.cos(a) * s * (d * .4 + t * (.3 + t)), y + math.sin(a) * s * (d * .4 + t * (.3 + t)), z + l * t) for t in np.linspace(0, 1, 4)], np.linspace(r * 1.2, r * .85, 4), 6, caps=(None, "shred"), V=np.linspace(0, .8, 4))
    return out

def leaflet(L=.05, w=.022, curl=.35, seed=0):
    """Лист двусторонний, растёт вдоль +X."""
    t, s = np.linspace(0, 1, 7), np.linspace(-1, 1, 5)
    f = lambda u, v: (L * u, w * v * math.sin(math.pi * min(1, u * .92 + .08)) ** .8 , L * curl * u * u * -1 + .25 * w * abs(v) + .06 * w * math.sin(9 * u + seed))
    P = [[f(u, v) for v in s] for u in t]
    U, V = t, (s + 1) / 2
    F = grid("leaf", P, U, V)
    F.f = [(p, [(k, b, 1 - a) for k, a, b in uv], i) for p, uv, i in F.f]
    G = Piece([(p[::-1] - (0, 0, .0009), uv[::-1], i) for p, uv, i in F.f])
    return F + G

def cabbage_leaf(R, H, az, wide, top, k, curl, seed, sides=("leaf_out", "leaf_in"), n=9):
    """Лист облегает кочан и отгибается краем."""
    q = random.Random(seed); ph = q.uniform(0, 6)
    A, Bv = np.linspace(-1, 1, n), np.linspace(0, 1, n)
    def f(a, b, d=0.):
        pol = math.radians(176 - (176 - top) * b)
        w = wide * math.sin(math.pi * min(1, .20 + .72 * b)) ** .55
        az_ = az + math.radians(a * w) / max(.32, math.sin(pol)) ** .35
        edge = max(abs(a) ** 3.2 * smooth_(.15, .5, b), b ** 5)
        r = 1 + k + curl * edge + .028 * edge * math.sin(8 * a + 11 * b + ph) - .02 * math.exp(-(a / .10) ** 2) * (1 - b) - d
        return (R * r * math.sin(pol) * math.cos(az_), R * r * math.sin(pol) * math.sin(az_), H + H * r * math.cos(pol) * (1 - .10 * edge) )
    P = [[f(a, b) for b in Bv] for a in A]; Q = [[f(a, b, .014) for b in Bv] for a in A]
    U = (A + 1) / 2
    return grid(sides[0], P, U, Bv) + grid(sides[1], Q, U, Bv, flip=True, ink_=False)

def smooth_(a, b, x):
    t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t)


THINGS = {}
def thing(f): THINGS[f.__name__] = f; return f


# ------------------------------------------------------------------ репа
TUR = organic(.02, .025, 0, (1, 2, 0))
def _tail(n=6): return tube("root", [(0, 0, .006), (.001, .001, -.008), (.004, .003, -.022), (.011, .002, -.038), (.020, -.003, -.052)], [.0105, .0062, .0036, .0022, .0009], n, V=np.linspace(1, 0, 5))

@thing
def turnip():
    p = spin("turnip", "turnip", TUR, 26) + _tail() + stalks(0, 0, .089, 6, .030, .013, 3)
    return p.t(R(62, "Z"), R(58, "X"))

@thing
def turnip_half():
    p = half("turnip", "turnip_cut", "turnip", TUR, 14)
    st = tube("stalk", [(.004, .006, .090), (.008, .010, .104), (.014, .012, .115)], [.0045, .004, .0034], 6, caps=(None, "shred")) + tube("stalk", [(-.006, .008, .090), (-.012, .011, .108)], [.0045, .0035], 6, caps=(None, "shred"))
    return (p + st).t(R(-78, "X"))

@thing
def turnip_cut():
    out = Piece()
    for i, r in enumerate((.040, .045, .046, .043)):
        s = disc("turnip_disc", "turnip", r, .008, 22, lambda a: 1 + .02 * math.sin(3 * a + 1))
        s = s.drop().t(T(i * .031, .004 * (i % 2)), R(0 if i == 0 else -17, "Y"), R(40 * i, "Z")) if i else s
        out += s.drop(.0 if i == 0 else .001)
    for x, y, a in ((-.006, -.080, 12), (.050, -.088, -20), (.108, -.078, 4)):         # ломтики-четвертинки
        out += wedge("turnip", "turnip_cut", "turnip", 44, TUR, 4).t(R(-22, "Z")).t(K(.8)).t(T(x, y), R(a, "Z"), R(68, "Y")).drop()
    return out


# ------------------------------------------------------------------ капуста
CAB = organic(.015, .02, 0, (0, 2, 0))
def _core(): return spin("ball", "cabbage", CAB, 24)

@thing
def cabbage():
    p = _core()
    H = .085
    for i, (az, tilt) in enumerate([(2.4, 38), (4.9, 46), (.5, 66)]):               # макушка закрыта листьями
        l = cabbage_leaf(.098, H, 0, 66, 34, .012 + .012 * i, .02 + .015 * i, 20 + i, ("leaf_in", "leaf_in"))
        p += l.t(T(0, 0, H), R(math.degrees(az), "Z"), R(-tilt, "Y"), T(0, 0, -H))
    for i, (az, w, top, k, c) in enumerate([(1.4, 62, 34, .045, .07), (3.6, 64, 38, .055, .08), (5.6, 62, 36, .065, .09), (.5, 60, 50, .085, .10), (2.5, 62, 54, .095, .12), (4.6, 60, 48, .09, .11)]):
        p += cabbage_leaf(.098, H, az, w, top, k, c, i)
    p += tube("shred", [(0, 0, .010), (0, 0, -.012)], [.020, .021], 12, caps=(None, "turnip_disc"))
    return p.t(R(14, "X"), R(8, "Y"))

@thing
def cabbage_half():
    p = half("ball", "cabbage_cut", "cabbage", CAB, 18)
    return p.t(R(-74, "X"))

@thing
def cabbage_cut():
    q = random.Random(7)
    out = Piece()
    A = np.linspace(0, TAU, 19)
    H = lambda d: .036 * (1 - d * d) ** .8 + .001
    D = (1, .9, .7, .45, .2, 0.)
    P = [[(d * .094 * math.cos(a) * (1 + .07 * math.sin(3 * a)), d * .070 * math.sin(a) * (1 + .06 * math.sin(4 * a)), H(d) if d < 1 else 0) for d in D] for a in A]
    for i in range(18):
        for j in range(5):
            c = [P[i][j], P[i + 1][j], P[i + 1][j + 1], P[i][j + 1]]
            if j == 4: c = c[:3]
            out += poly("shred_pile", c, [(.5 + x / .21, .5 + y / .16) for x, y, _ in c])
    for i in range(84):
        a, d = i * 2.39996 + q.uniform(-.3, .3), math.sqrt((i + .5) / 84) * 1.04
        rr, span, a0 = q.uniform(.018, .048), q.uniform(1.0, 2.2), q.uniform(0, TAU)
        w, th = q.uniform(.0028, .0042), .0011
        mid = (rr * math.cos(a0 + span / 2), rr * math.sin(a0 + span / 2))
        A5 = np.linspace(a0, a0 + span, 6)
        sec = [(-th, -w), (th, -w), (th, w), (-th, w), (-th, -w)]                      # лента на ребре
        lean = q.uniform(.75, 1.35) * q.choice((-1, 1))
        Pq = [[((rr + u * math.cos(lean) - v * math.sin(lean)) * math.cos(t) - mid[0], (rr + u * math.cos(lean) - v * math.sin(lean)) * math.sin(t) - mid[1], u * math.sin(lean) + v * math.cos(lean) + .004 * math.sin(3 * t + i)) for u, v in sec] for t in A5]
        s = grid("shred", Pq, V=[0, .1, .5, .6, 1.], ink_=i % 3 == 0)
        s = s.t(T(.090 * d * math.cos(a), .066 * d * math.sin(a), H(min(1, d)) + .0030 + q.uniform(0, .006)), R(q.uniform(-16, 16), "X"), R(q.uniform(-16, 16), "Y"))
        if s.low() < .0003: s = s.drop(.0003)
        out += s
    return out


# ------------------------------------------------------------------ лук
ONI = organic(.02, .015, 0, (.5, 0, 0), .8)
def _roots():
    q = random.Random(4); out = Piece()
    for i in range(9):
        a = TAU * i / 9 + q.uniform(-.2, .2); L = q.uniform(.008, .016)
        out += tube("root", [(.004 * math.cos(a), .004 * math.sin(a), .002), (.008 * math.cos(a), .008 * math.sin(a), -L * .5), (.012 * math.cos(a + .3), .012 * math.sin(a + .3), -L)], [.0013, .001, .0005], 4)
    return out

@thing
def onion():
    p = spin("onion", "onion", ONI, 26) + _roots()
    return p.t(R(118, "Z"), R(62, "X"))

@thing
def onion_half():
    return half("onion", "onion_cut", "onion", organic(.01, .01, 0, (.5, 0, 0)), 14).t(R(-76, "X"))

def _ring(r, h, w, sq=1.):
    A = np.linspace(0, TAU, 21); P = lambda r_, z: [[(r_ * math.cos(a), sq * r_ * math.sin(a), z_) for z_ in z] for a in A]
    side = lambda a: (r - w)
    out = grid("onion_ring", P(r, (0, h)), V=[0, 1]) + grid("onion_ring", P(r - w, (0, h)), V=[0, 1], flip=True)
    top = [[(q * math.cos(a), sq * q * math.sin(a), h) for q in (r, r - w)] for a in A]
    low = [[(q * math.cos(a), sq * q * math.sin(a), 0) for q in (r - w, r)] for a in A]
    return out + grid("onion_ring", top, V=[.55, .8]) + grid("onion_ring", low, V=[.5, .8])

@thing
def onion_cut():
    d = lambda: disc("onion_disc", "onion", .042, .010, 24, lambda a: 1 + .012 * math.sin(2 * a))
    out = d() + d().t(R(50, "Z")).t(T(.036, .010), R(-15, "Y")).drop(.001) + d().t(R(120, "Z")).t(T(.074, .006), R(-14, "Y")).drop(.001)
    for x, y, r, tx, ty, sq in ((-.012, -.066, .036, 0, 0, .93), (.030, -.070, .030, 0, 16, 1.), (.068, -.060, .024, 12, 0, .95), (.098, -.050, .016, 0, 0, 1.), (-.010, -.064, .018, 0, 0, 1.)):
        out += _ring(r, .009, .0052, sq).t(T(x, y), R(tx, "X"), R(ty, "Y")).drop(.0 if ty == 0 else .001)
    return out


# ------------------------------------------------------------------ чеснок
@thing
def garlic():
    p = spin("garlic", "garlic", garlicky, 48) + _roots().t(K(.8))
    return p.t(R(-64, "Z"), R(62, "X"))

@thing
def garlic_half():
    z = .026; q = PROF["garlic"]; low = np.array([(r, h) for r, h in q if h < z - .001] + [(np.interp(z, *q[:9, ::-1].T), z)])
    A = np.linspace(0, TAU, 57); m = max(garlic_lobe(a, z) for a in np.linspace(0, TAU, 400)) * low[-1, 0]
    V = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(low, axis=0).T))]); V = V / .125
    p = grid("garlic", [[garlicky(a, r, h) for r, h in low] for a in A], U=A / TAU, V=V)
    ring = [garlicky(a, *low[-1]) for a in A[:-1]]
    p += poly("garlic_cut", ring, [(.5 + x / m / 2, .5 + y / m / 2) for x, y, _ in ring])
    return p.t(R(9, "X"), R(-6, "Y"))

def _clove(key, k=1., n=12):
    t = np.linspace(0, 1, 9); r = .0105 * np.sin(math.pi * t ** .72) ** .75 + .0004
    P = [[(r[j] * math.cos(a) * 1.0, r[j] * math.sin(a) * (.95 if math.sin(a) > 0 else .62) + .010 * (t[j] - .45) ** 2 * -2.2, .037 * t[j]) for j in range(9)] for a in np.linspace(0, TAU, n + 1)]
    return grid(key, P).t(K(k))

@thing
def garlic_cut():
    out = Piece()
    for x, y, a, key, k in ((0, 0, 20, "clove", 1.12), (.030, .012, 95, "clove_bare", 1.05), (.010, -.034, -50, "clove", 1.05), (.048, -.022, 160, "clove_bare", 1.0), (-.030, -.012, 70, "clove", 1.)):
        out += _clove(key, k).t(T(x, y), R(a, "Z"), R(90, "X")).drop()
    for i in range(4): out += disc("clove_bare", "clove_bare", .0085, .0028, 10, lambda a: 1 + .18 * math.cos(a)).t(T(.070 + .009 * i, .012 - .012 * (i % 2)), R(0 if i == 0 else -14, "Y"), R(70 * i, "Z")).drop()
    return out


# ------------------------------------------------------------------ морковь
CAR = carrotty(3)
@thing
def carrot():
    p = spin("carrot", "carrot", CAR, 16)
    x, y, z = CAR(0, 0, .2065)
    p += stalks(x, y, .203, 6, .034, .012, 8, .0032)
    p += tube("root", [CAR(0, 0, .002), (CAR(0, 0, 0)[0] + .002, 0, -.012), (CAR(0, 0, 0)[0] + .007, .001, -.024)], [.0024, .0013, .0005], 5)
    return p.t(R(90, "Y"), R(15, "Z")).mid()

@thing
def carrot_half():
    s = organic(.0, .0); a = half("carrot", "carrot_cut", "carrot", s, 9)
    st = tube("stalk", [(.003, .005, .205), (.006, .008, .220), (.012, .010, .230)], [.0036, .0032, .0028], 6, caps=(None, "shred"))
    up = (a + st).t(R(-90, "X")).drop()
    dn = half("carrot", "carrot_cut", "carrot", CAR, 9).t(R(90, "X")).drop()
    return up.t(R(96, "Z")).mid().t(T(0, -.030)) + dn.t(R(78, "Z")).mid().t(T(.010, .030))

@thing
def carrot_cut():
    out = Piece()
    for i in range(7):
        r = .0215 - .0011 * i
        s = disc("carrot_disc", "carrot", r, .0068, 16).t(T(i * .0165, .002 * math.sin(i * 2)), R(0 if i == 0 else -21, "Y"), R(47 * i, "Z"))
        out += s.drop(0. if i == 0 else .0008)
    q = PROF["carrot"]; low = np.array([p for p in q if p[1] < .093])                    # хвостик, срезом к кружкам
    A = np.linspace(0, TAU, 15)
    tip = grid("carrot", [[CAR(a, r, h) for r, h in low] for a in A], U=A / TAU, V=np.linspace(0, .44, len(low)))
    ring = [CAR(a, *low[-1]) for a in A[:-1]]; tip += poly("carrot_disc", ring, [(.5 + .5 * math.cos(a), .5 + .5 * math.sin(a)) for a in A[:-1]])
    out += tip.t(R(-90, "Y")).drop().t(T(-.035 + .093, -.040), R(8, "Z"))
    for x, y, a in ((-.030, -.030, 0), (.128, .022, 30), (.118, -.036, 0)): out += disc("carrot_disc", "carrot", .017, .0062, 14).t(T(x, y), R(a, "Z")).drop()
    return out


# ------------------------------------------------------------------ яблоко, груша
APP = organic(.018, .012, .012, (0, 1, 0))
PEA = organic(.015, .015, 0, (0, 1, 0), .35)
@thing
def apple():
    p = spin("apple", "apple", APP, 26) + stem(0, 0, .064, .029, .011) + leaflet(.040, .014, .30).t(T(.002, 0, .080), R(35, "Z"), R(-12, "Y"))
    return p.t(R(9, "X"), R(-7, "Y"))

@thing
def apple_half():
    p = half("apple", "apple_cut", "apple", APP, 14) + stem(0, .0028, .066, .024, .006)
    return p.t(R(-72, "X"))

@thing
def apple_cut():
    out = Piece()
    for x, y, a, up in ((0, 0, 14, 72), (.070, .012, -22, 100), (.030, -.066, -8, 84), (-.052, -.058, 34, -72)):
        out += wedge("apple", "apple_cut", "apple", 54, APP, 6).t(R(-27, "Z")).t(T(x, y), R(a, "Z"), R(up, "Y")).drop()
    return out

@thing
def pear():
    p = spin("pear", "pear", PEA, 26) + stem(.35 * .117 ** 2, 0, .1165, .030, .012)
    return p.t(R(-112, "Z"), R(74, "X"))

@thing
def pear_half():
    return (half("pear", "pear_cut", "pear", organic(.01, .01), 14) + stem(0, .0028, .1165, .024, .008)).t(R(-76, "X"))

@thing
def pear_cut():
    out = Piece()
    for i, (x, y, a) in enumerate(((0, 0, 8), (.046, .010, -14), (.090, -.004, -34))):
        out += wedge("pear", "pear_cut", "pear", 46, organic(.01, .01), 5).t(R(-23, "Z")).t(T(x, y), R(a, "Z"), R(90, "Y")).drop()
    return out


# ------------------------------------------------------------------ сыр
CH_R, CH_H = .132, .078
def cheese_sector(deg, r=CH_R, h=CH_H, n=None, a0=0.):
    n = n or max(2, round(deg / 11)); A = np.radians(np.linspace(a0, a0 + deg, n + 1)); e = .010
    ring = [(r - e, 0), (r, e), (r + .0015, h / 2), (r, h - e), (r - e, h)]
    p = grid("rind", [[(q * math.cos(a), q * math.sin(a), z) for q, z in ring] for a in A], U=(A - A[0]) / TAU * 1.0 + .1, V=[0, .14, .5, .86, 1])
    uv = lambda x, y: (.5 + x / r / 2 * .985, .5 + y / r / 2 * .985)
    for i in range(n):
        a, b = [((r - e) * math.cos(t), (r - e) * math.sin(t)) for t in (A[i], A[i + 1])]
        p += poly("rind_top", [(0, 0, h), (*a, h), (*b, h)], [(.5, .5), uv(*a), uv(*b)]) + poly("rind_top", [(0, 0, 0), (*b, 0), (*a, 0)], [(.5, .5), uv(*b), uv(*a)])
    if deg < 359:
        for t, back in ((A[0], False), (A[-1], True)):
            pts = [(0, 0, 0)] + [(q * math.cos(t), q * math.sin(t), z) for q, z in ring] + [(0, 0, h)]
            w = [(.02, .02)] + [(min(1, q / r), z / h) for q, z in ring] + [(.02, .98)]
            w[0], w[-1] = (.0, .0), (.0, 1.)
            p += poly("paste", pts[::-1] if back else pts, w[::-1] if back else w)
    return p

@thing
def cheese():
    return cheese_sector(295, a0=-15).t(R(-120, "Z"))

@thing
def cheese_piece():
    return cheese_sector(58).t(T(-.07, -.03), R(-6, "Z"))

@thing
def cheese_cut():
    out = Piece()
    for i in range(3):
        s = cheese_sector(9.5, .124, .070, 2).t(R(-4.75, "Z")).t(R(90, "X"))
        out += s.drop().t(T(.004 * i, .040 * i), R(-14 * i + 10, "Z"), R(0 if i == 0 else 9, "X")).drop(.0 if i == 0 else .001)
    q = random.Random(5)
    for x, y in ((.010, -.040), (.034, -.052), (.066, -.044), (.118, .060)):
        s = q.uniform(.008, .013); out += block((s * 1.3, s, s * .8), ("paste",) * 4, (2, 2, 2), .0012, int(x * 1000), .6).t(T(x, y), R(q.uniform(0, 90), "Z")).drop()
    return out.mid()


# ------------------------------------------------------------------ сало
LK = ("lard_face", "lard_side", "lard_top", "lard_skin")
@thing
def lard():
    return block((.200, .092, .066), LK, (9, 4, 4), .0035, 3).drop()

@thing
def lard_cut():
    out = block((.070, .092, .066), LK, (4, 4, 4), .0025, 3).drop().t(T(-.052, 0))
    for i in range(5):
        s = block((.0075, .090, .064), ("lard_face", "lard_side", "lard_top", "lard_skin"), (1, 4, 4), .0012, 10 + i).t(R(4 * math.sin(i * 2), "X"))
        out += s.t(T(.012 + i * .023, .003 * math.sin(i * 1.7)), R(6 * math.sin(i * 3), "Z"), R(-34 - 5 * i, "Y")).drop()
    return out.mid()


# ------------------------------------------------------------------ колбаса
def _knot(p, d, r=.0052):
    p, d = np.array(p), np.array(d) / np.linalg.norm(d)
    return tube("string", [p - d * .004, p, p + d * .004], [r * .8, r * 1.15, r * .8], 8) + tube("sausage", [p + d * .003, p + d * .010, p + d * .017], [.004, .0062, .0048], 8, caps=(None, "sausage_disc"))

@thing
def sausage():
    r, A = .078, np.radians(np.linspace(-62, 242, 34))
    path = [(r * math.cos(a) * 1.08, r * math.sin(a), .021 + .002 * math.sin(a * 3)) for a in A]
    e = np.minimum(np.arange(34), np.arange(34)[::-1]) / 4.
    rad = .0205 * np.clip(e, .16, 1) ** .45 * (1 + .03 * np.sin(np.arange(34) * 1.1))
    p = tube("sausage", path, rad, 14, U=(0, 1))
    a, b = np.array(path[0]), np.array(path[-1])
    p += _knot(a, a - path[1]) + _knot(b, b - path[-2])
    a2, b2 = a + (a - path[1]) / np.linalg.norm(a - path[1]) * .001, b
    s = np.linspace(0, 1, 9)
    p += tube("string", [a2 * (1 - t) + b2 * t + (0, .012 * math.sin(math.pi * t), .010 * math.sin(math.pi * t) + .003 * math.sin(9 * t)) for t in s], .0019, 5)
    return p.drop()

@thing
def sausage_cut():
    t = np.linspace(0, 1, 13); path = [(-.012 - .115 * (1 - q), .010 * math.sin(q * 2.2), .021) for q in t]
    rad = .0205 * np.clip(t * 4 + .1, .3, 1) ** .45
    p = tube("sausage", path, rad, 16, caps=(None, "sausage_disc"), V=np.linspace(0, .4, 13)) + _knot(path[0], np.array(path[0]) - path[1])
    for i in range(5):
        s = disc("sausage_disc", "sausage", .0205, .0062, 16).t(T(.020 + i * .0215, .008 - .003 * (i % 2)), R(4 * i, "Z"), R(-62 + 11 * i, "Y"), R(66 * i, "Z"))
        p += s.drop()
    p += disc("sausage_disc", "sausage", .0205, .0062, 16).t(T(.052, -.040)).drop() + disc("sausage_disc", "sausage", .0200, .0062, 16).t(T(.088, -.034), R(14, "Y"), R(80, "Z")).drop()
    return p.mid()


# ------------------------------------------------------------------ яйца
def _egg(): return spin("egg", "egg", None, 16)
@thing
def eggs():
    out = Piece()
    for x, y, a, l in ((-.020, .018, 100, 84), (.046, .010, 20, 84), (.006, -.044, 60, 80)): out += _egg().t(T(x, y), R(a, "Z"), R(l, "X")).drop()
    return out.mid()

@thing
def egg_half():
    a = half("white", "egg_cut", "egg", None, 10)
    return (a.t(R(-90, "X")).drop() + a.t(T(.060, -.012), R(70, "Z"), R(-90 + 14, "X")).drop()).mid()


# ------------------------------------------------------------------ каравай: круглый, с надрезом крестом
@thing
def bread():
    rad, H = .108, .088
    def f(a, k):
        x, y = rad * k * math.cos(a), rad * k * math.sin(a)
        z = .014 + H * (1 - k ** 2.7) ** .72
        for q in (.42, .42 + math.pi / 2):
            u, v = (x * math.cos(q) + y * math.sin(q)) / rad, abs(-x * math.sin(q) + y * math.cos(q)) / rad
            if abs(u) < .76:
                w = .105 * math.sqrt(1 - (u / .76) ** 2)
                z += -.011 * math.exp(-(v / max(w, .01)) ** 4) * (1 if w > .02 else 0) + .006 * math.exp(-((v - w - .05) / .06) ** 2) * (w / .105)
        q = 1 + .018 * math.sin(2 * a + 1) + .014 * math.sin(3 * a)
        return (x * q, y * q, z)
    K_ = (0, .07, .15, .24, .34, .45, .57, .69, .80, .90, .97, 1.)
    A = np.linspace(0, TAU, 41); out = []
    for i in range(40):
        for j in range(len(K_) - 1):
            c = [(A[i], K_[j]), (A[i], K_[j + 1]), (A[i + 1], K_[j + 1]), (A[i + 1], K_[j])]
            if j == 0: c = c[:3]
            out.append((np.array([f(*q) for q in c]), [("bread_top", .5 + .497 * k * math.cos(a) * .98, .5 + .497 * k * math.sin(a) * .98) for a, k in c], True))
    side = [[f(a, 1.)] for a in A]
    P = [[(q[0][0] * .86, q[0][1] * .86, 0), (q[0][0] * .985, q[0][1] * .985, .005), q[0]] for q in side]
    return Piece(out) + grid("crust", P, V=[.0, .45, 1.])


# ------------------------------------------------------------------ сборки: мелочь кучей видно и с высоты камеры
def basket(r0, r1, h, handle=0., n=22, sq=1.):
    A = np.linspace(0, TAU, n + 1); m = Matrix.Diagonal((1, sq, 1, 1))
    ring = lambda r_, z: [(r_ * math.cos(a), r_ * math.sin(a), z) for a in A]
    wall = lambda d: [[((r0 + (r1 - r0) * t ** .8 - d) * math.cos(a), (r0 + (r1 - r0) * t ** .8 - d) * math.sin(a), h * t) for t in (0, .33, .66, 1.)] for a in A]
    out = grid("wicker", wall(0), U=A / TAU * 1.) + grid("wicker", wall(.012), flip=True, ink_=False)
    out += tube("withe", [((r1 - .004) * math.cos(a), (r1 - .004) * math.sin(a), h + .003) for a in np.linspace(0, TAU, n + 1)], .013, 6)
    out += tube("withe", [((r0 + .002) * math.cos(a), (r0 + .002) * math.sin(a), .010) for a in np.linspace(0, TAU, n + 1)], .010, 5)
    if handle: out += tube("withe", [(0, (r1 + .002) * math.cos(t), h - .02 + handle * math.sin(t)) for t in np.linspace(-.12, math.pi + .12, 15)], .011, 6)
    return out.t(m)

def heap(make, spots, seed, tilt=(40, 100)):
    q = random.Random(seed); out = Piece()
    for i, (x, y, z) in enumerate(spots): out += make(i).t(T(0, 0, -.0)).mid3().t(R(q.uniform(0, 360), "Z"), R(q.uniform(*tilt), "X")).t0((x, y, z))
    return out

def rings(*rows, seed=1, jig=.006):
    """Места в куче: (сколько, радиус, высота)."""
    q = random.Random(seed); out = []
    for n, r_, z in rows:
        a0 = q.uniform(0, 6)
        for i in range(n): a = a0 + TAU * i / n; out.append((r_ * math.cos(a) + q.uniform(-jig, jig), r_ * math.sin(a) + q.uniform(-jig, jig), z + q.uniform(-jig, jig)))
    return out

def lid(r_, z, n=16, sq=1.):
    A = np.linspace(0, TAU, n + 1)[:-1]
    return poly("deep", [(r_ * math.cos(a), sq * r_ * math.sin(a), z) for a in A], [(.5 + .4 * math.cos(a), .5 + .4 * math.sin(a)) for a in A], False)

def _apple_lo(i): return spin("apple", "apple", organic(.02, .015, .012, (i, 1, 0)), 12, skip=2) + (stem(0, 0, .064, .024, .008) if i % 3 == 0 else Piece())
def _turnip_lo(i): return spin("turnip", "turnip", organic(.02, .03, 0, (i, 2, 0)), 13, skip=2) + (_tail(4) if i % 2 else Piece()) + (stalks(0, 0, .089, 4, .026, .012, i) if i % 3 else Piece())
def _onion_lo(i): return spin("onion", "onion", organic(.02, .015, 0, (i, 0, 0)), 12, skip=2)
def _garlic_lo(i): return spin("garlic", "garlic", garlicky, 24, skip=3)
def _cabbage_lo(i):
    p = spin("ball", "cabbage", CAB, 16, skip=2); H = .085
    p += cabbage_leaf(.098, H, 0, 66, 34, .02, .03, 20 + i, ("leaf_in", "leaf_in"), 7).t(T(0, 0, H), R(40 * i, "Z"), R(-62, "Y"), T(0, 0, -H))
    for j in range(3): p += cabbage_leaf(.098, H, j * 2.1 + i, 62, 46, .05 + .012 * j, .09, i * 3 + j, n=7)
    return p

@thing
def apple_basket():
    return basket(.135, .195, .165, .21) + lid(.17, .125) + heap(_apple_lo, rings((8, .128, .165), (5, .062, .198), (1, 0, .236), seed=4), 4, (0, 80))

@thing
def cabbage_basket():
    return basket(.175, .238, .150) + lid(.215, .10) + heap(_cabbage_lo, [(-.108, .080, .175), (.098, .100, .180), (.105, -.092, .178), (-.098, -.104, .176), (.004, .006, .278)], 2, (-22, 22))

@thing
def turnip_crate():
    """Ящик из тёса: щели между досками, углы на стойках."""
    X, Y, H = .27, .19, .215; out = Piece()
    pk = ("plank",) * 4
    for k in range(3):
        z = .035 + k * .072
        for sg in (-1, 1):
            out += block((2 * X, .016, .060), pk, (3, 1, 1), .0016, 7 + k + sg, .05).t(T(0, sg * Y, z), R(.8 * (k - 1), "Y"))
            out += block((2 * Y - .012, .016, .060), pk, (2, 1, 1), .0016, 17 + k + sg, .05).t(T(sg * X, 0, z), R(90, "Z"))
    for sx in (-1, 1):
        for sy in (-1, 1): out += block((.034, .034, H + .012), pk, (1, 1, 2), .001, 30 + sx + 2 * sy, .05).t(T(sx * (X - .024), sy * (Y - .024), (H + .012) / 2))
    out += poly("deep", [(-X, -Y, .145), (X, -Y, .145), (X, Y, .145), (-X, Y, .145)], [(0, 0), (1, 0), (1, 1), (0, 1)], False)
    spots = [(-.205 + .102 * i + (.02 if j % 2 else 0), -.115 + .115 * j, .178) for j in range(3) for i in range(5)] + [(-.14 + .10 * i, -.055 + .115 * j, .236) for j in range(2) for i in range(4)] + [(-.03, .0, .290), (.07, .01, .284)]
    return out + heap(_turnip_lo, spots, 9, (35, 125))

def braid(make, n, step, r_, seed, size=1.):
    """Связка висит от своего начала вниз: коса и головки вокруг неё."""
    q = random.Random(seed); L = step * n / 3 + .16; out = Piece()
    out += tube("string", [(.016 * math.cos(t), 0, .012 + .020 * math.sin(t)) for t in np.linspace(-.3, TAU - .3, 9)], .0045, 5)
    for k in range(3): out += tube("root", [(.009 * math.cos(z * 60 + k * 2.1), .009 * math.sin(z * 60 + k * 2.1), -z) for z in np.linspace(0, L, 16)], .0075, 5)
    for i in range(n):
        a, z = i * TAU / 3 + .5 * (i // 3) + q.uniform(-.2, .2), -.10 - step * (i // 3) - .018 * (i % 3)
        out += make(i).mid3().t(K(size)).t(R(math.degrees(a) + 90, "Z"), R(-38 + q.uniform(-12, 12), "X"), T(0, 0, -.02)).t0((r_ * math.cos(a), r_ * math.sin(a), z))
    for i in range(7):
        a = TAU * i / 7; out += tube("root", [(0, 0, -L + .01), (.012 * math.cos(a), .012 * math.sin(a), -L - .02), (.024 * math.cos(a), .024 * math.sin(a), -L - .055)], [.004, .003, .0012], 4)
    return out

@thing
def onion_braid(): return braid(_onion_lo, 15, .088, .048, 6)
@thing
def garlic_braid(): return braid(_garlic_lo, 15, .072, .040, 8, .92)

@thing
def bench():
    """Низкая лавка под припасы."""
    pk = ("plank",) * 4; out = Piece()
    for sg in (-1, 1): out += block((.68, .135, .032), pk, (4, 1, 1), .0025, 40 + sg, .05).t(T(0, sg * .071, .404))
    for sx in (-1, 1):
        for sy in (-1, 1): out += block((.036, .036, .40), pk, (1, 1, 2), .001, 50 + sx + sy, .05).t(T(sx * .27, sy * .085, .20), R(sy * -7, "X"), R(sx * 6, "Y"))
        out += block((.030, .24, .034), pk, (1, 2, 1), .001, 60 + sx, .05).t(T(sx * .265, 0, .355))
    return out

HANG = {"onion_braid", "garlic_braid"}        # начало — у петли, не у опоры


def sheet(size=2048, scale=1):
    """Укладка полками: сначала высокие."""
    pads = {k: f() for k, f in paint.PADS.items()}
    B.SIZE = size
    s = B.Sheet("food_kit"); big = Image.new("RGB", (size * scale, size * scale), (21, 16, 13))
    x = y = row = 0
    for k in sorted(pads, key=lambda k: -pads[k].h):
        p = pads[k]
        if x + p.w > size: x, y, row = 0, y + row + 4, 0
        big.paste(Image.fromarray(ink.weather(p.out(scale))), (x * scale, y * scale)); s.box[k] = (x, y, p.w, p.h)
        x += p.w + 4; row = max(row, p.h)
    assert y + row <= size, y + row
    s.im = big
    return s


def kit(s):
    mo = B.Model(s)
    for name, f in THINGS.items():
        for p, uv, ink_ in (f() if name in HANG else f().drop().mid()).f: mo.face(name, [Vector(q) for q in p], [s.uv(k, min(1, max(0, u)), min(1, max(0, v))) for k, u, v in uv], ink_)
    return mo


if __name__ == "__main__":
    if ARGS: B.OUT = Path(ARGS[0]); B.OUT.mkdir(exist_ok=True)
    s = sheet(); print("лист занят до", max(y + h for _, y, _, h in s.box.values()))
    mo = kit(s)
    mo.export(.0042)
