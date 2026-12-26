"""Раскраска меча: две-три краски на материал плюс тушь (art-pipeline.md, «Чему учимся у Hades»)."""
import numpy as np, cv2, math, sys
from build import *
W, H = ATLAS
HW, HH = HIDE
R = np.random.default_rng(7)
SH = 4                       # дробная точность cv2: 1/16 пикселя


def hexc(s):
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


def noise(w, h, sx, sy, oct_=4, seed=0):
    """Шум 0..1; sx, sy — размер пятна в пикселях."""
    r = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32); amp = 1.0; tot = 0
    for _ in range(oct_):
        gw, gh = max(2, int(w / sx) + 3), max(2, int(h / sy) + 3)
        g = r.random((gh, gw)).astype(np.float32)
        big = cv2.resize(g, (int(gw * sx) + 1, int(gh * sy) + 1), interpolation=cv2.INTER_CUBIC)[:h, :w]
        if big.shape != (h, w):
            big = cv2.resize(big, (w, h))
        out += amp * big; tot += amp
        amp *= 0.55; sx = max(1.0, sx / 2); sy = max(1.0, sy / 2)
    out /= tot
    lo, hi = np.percentile(out, (1, 99))
    return np.clip((out - lo) / (hi - lo), 0, 1)


class Ink:
    """Слой штрихов: клиновидные мазки пером, 0..1."""
    def __init__(self, w, h):
        self.a = np.zeros((h, w), np.uint8)

    def stroke(self, p0, p1, w0, w1=None, bend=0.0, a=255):
        p0, p1 = np.array(p0, float), np.array(p1, float)
        d = p1 - p0; L = np.hypot(*d)
        if L < 0.5:
            return
        n = np.array([-d[1], d[0]]) / L
        w1 = 0.15 * w0 if w1 is None else w1
        k = max(3, min(14, int(L / 6)))
        t = np.linspace(0, 1, k)
        mid = p0 + d * t[:, None] + n * (bend * 4 * t * (1 - t))[:, None]
        ww = (w0 + (w1 - w0) * t) * (0.5 + 0.5 * np.minimum(1, t * 6))
        q = np.concatenate([mid + n * ww[:, None] / 2, (mid - n * ww[:, None] / 2)[::-1]])
        cv2.fillPoly(self.a, [np.round(q * (1 << SH)).astype(np.int32)], a, cv2.LINE_AA, SH)

    def line(self, pts, w, wob=0.0, gap=0.0, a=255, seed=None):
        """Длинный контур с живым нажимом; gap — доля пропусков."""
        r = np.random.default_rng(seed) if seed is not None else R
        pts = np.array(pts, float)
        s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(pts, axis=0).T))])
        n = max(4, int(s[-1] / 9))
        u = np.linspace(0, s[-1], n)
        q = np.stack([np.interp(u, s, pts[:, 0]), np.interp(u, s, pts[:, 1])], 1)
        press = cv2.GaussianBlur(r.random((1, n)).astype(np.float32), (0, 0), 3)[0]
        press = (press - press.min()) / max(1e-6, press.max() - press.min())
        dq = np.gradient(q, axis=0); dq /= np.maximum(np.hypot(*dq.T), 1e-6)[:, None]
        nn = np.stack([-dq[:, 1], dq[:, 0]], 1)
        q = q + nn * ((press - .5) * wob)[:, None]
        ww = w * (0.45 + 0.95 * press) * (press > gap)
        up, dn = q + nn * ww[:, None] / 2, q - nn * ww[:, None] / 2
        for i in range(n - 1):
            if ww[i] > 0.15 and ww[i + 1] > 0.15:
                cv2.fillConvexPoly(self.a, np.round(np.array([up[i], up[i + 1], dn[i + 1], dn[i]]) * (1 << SH)).astype(np.int32), a, cv2.LINE_AA, SH)

    @property
    def f(self):
        return self.a.astype(np.float32) / 255


def lay(img, color, alpha):
    a = np.clip(alpha, 0, 1)[..., None]
    img[:] = img * (1 - a) + (hexc(color) if isinstance(color, str) else color) * a


INK = '15100d'
STEEL = dict(deep='332d28', dark='4e463d', mid='756c60', light='a89c8a', hone='e2d6c0')
RUST = dict(dark='45281b', mid='6d4029', light='8f5635')
BRASS = dict(dark='5c431f', mid='96702f', light='cda55a')


def three_tone(h, w, seed, sx, sy, lo=.36, hi=.70, soft=.05, pal=STEEL):
    n = noise(w, h, sx, sy, 5, seed)
    img = np.ones((h, w, 3)) * hexc(pal['mid'])
    lay(img, pal['dark'], 1 - smooth(lo - soft, lo + soft, n))
    lay(img, pal['light'], smooth(hi - soft, hi + soft, n) * .8)
    return img, n


def rust(img, ink, mask, seed, amount=.5, scale=26):
    h, w = mask.shape
    n = noise(w, h, scale * 1.6, scale, 5, seed) * .7 + noise(w, h, 7, 6, 3, seed + 1) * .3
    n = n * (.35 + .65 * mask)
    k = 1 - amount
    lay(img, RUST['dark'], smooth(k - .10, k - .04, n) * .55)
    lay(img, RUST['mid'], smooth(k - .03, k + .03, n) * .85)
    lay(img, RUST['light'], smooth(k + .10, k + .15, n) * .7)
    ys, xs = np.where((n > k - .04) & (R.random((h, w)) < .0045))
    for x, y in zip(xs, ys):                                    # язвы ржавчины тушью
        r = R.uniform(.6, 2.0)
        cv2.circle(ink.a, (int(x * 16), int(y * 16)), int(r * 16), 255, -1, cv2.LINE_AA, SH)


# ------------------------------------------------------------------ клинок
WOLF = [(22, -2.2), (17.5, -4.6), (15.6, -7.6), (14, -5), (9, -4.2), (0, -2.6), (-9, -3.4), (-12, -3.3), (-18, -5.4), (-25, -4.4),
        (-18, -2.0), (-13.4, -.6), (-14.6, 1.6), (-19.5, 3.2), (-24, 6.0), (-22.8, 7.0), (-17.4, 4.9), (-11.6, 3.5), (-11.6, 5.2),
        (-16, 7.2), (-14.8, 8.0), (-8.6, 6.2), (-4, 2.2), (3, 1.5), (4.6, 4.2), (9, 8.0), (15.6, 8.1), (15.6, 7.2), (10.8, 6.8),
        (8.4, 4.4), (13.4, 6.1), (20.4, 4.8), (19.8, 3.6), (13.2, 4.1), (11, 1.6), (13, -.6), (18.6, .9), (16.4, -1.1), (22, -1.3)]
WOLF_CUTS = [[(15.4, -3.4), (17.0, -3.0)], [(8, -2.2), (5.6, 1.0)], [(4.4, -1.8), (2.6, 1.0)], [(.6, -1.4), (-1, 1.0)], [(-8, -2.0), (-9.6, 1.4)],
             [(-15, -3.9), (-20, -3.9)], [(-17, -2.9), (-21, -3.6)], [(11.6, -3.4), (9.6, -.4)]]  # бегущий волк — старое клеймо клинков Пассау
ORB = [  # держава с крестом — клеймо кузнеца на другой стороне
    [(6 + 5 * math.cos(a), 5 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 28)],
    [(1, 0), (11, 0)], [(6, 0), (6, -5)],
    [(11, 0), (24, 0)], [(18.5, -4.4), (18.5, 4.4)], [(24, -2.0), (24, 2.0)],
]


def blade_side(img, ink, lite, side):
    top = 8 + side * 320
    h, w = 312, 4040
    x0 = 30
    Y = (np.arange(w) + x0 - 40 + .5) / PX + BLADE_LO
    Z = (np.arange(h) + .5 - 156) / PV
    hw = np.array([float(half_width(min(max(y, BLADE_LO), TIP))) for y in Y])
    fw = np.array([float(fuller_half(min(max(y, BLADE_LO), TIP))) for y in Y])
    bev = bevel_at(hw)
    A = np.abs(Z)[:, None]
    seed = 100 + side * 50
    tile, n = three_tone(h, w, seed, 210, 46, .33, .72)
    # полосы шлифовки вдоль клинка
    grind = noise(w, h, 420, 3.2, 3, seed + 3)
    tile *= (1 + .16 * (grind - .5))[..., None]
    fuller = smooth(-.0004, .0004, fw[None] - A)
    bevel = smooth(-.0004, .0004, A - bev[None])
    lay(tile, STEEL['deep'], fuller * (.50 + .28 * (n < .45)))
    lay(tile, STEEL['light'], bevel * (.55 + .3 * (n > .55)))
    # одна грань плоскости светлее другой: рисованный объём, а не гладкая труба
    up = (Z < 0)[:, None]
    flat = smooth(FULLER_END - .05, FULLER_END + .012, Y)      # дальше дола грани видны целиком
    lay(tile, STEEL['light'], (1 - fuller) * (1 - bevel) * up * flat * .34)
    lay(tile, STEEL['dark'], (1 - fuller) * (1 - bevel) * (~up) * flat * .40)
    hone = smooth(.0034, .0021, hw[None] - A + .0007 * (noise(w, h, 60, 8, 3, seed + 5) - .5))
    lay(tile, STEEL['hone'], hone * .92)
    shade = np.clip(1 - (Y - .10) / .10, 0, 1)
    lay(tile, STEEL['deep'], np.repeat((shade * .5)[None], h, 0))

    t = Ink(w, h); g = Ink(w, h)
    X = lambda y: (y - BLADE_LO) * PX + 40 - x0
    V = lambda z: z * PV + 156
    ys = np.linspace(BLADE_LO, TIP - .004, 260)
    fw_ = lambda y: float(np.interp(y, Y, fw)); bv_ = lambda y: float(np.interp(y, Y, bev)); hw_ = lambda y: float(np.interp(y, Y, hw))
    for s in (-1, 1):
        yy = ys[ys < FULLER_END + .004]
        t.line([(X(y), V(s * fw_(y))) for y in yy], 5.2 if s > 0 else 3.8, 1.2, .06)
        t.line([(X(y), V(s * bv_(y))) for y in ys], 2.6, 1.6, .34)
        g.line([(X(y), V(s * (fw_(y) + .00055))) for y in yy], 2.4, 1.0, .45)        # свет на кромке дола
    ridge = ys[ys > FULLER_END - .004]
    t.line([(X(y), V(.0002)) for y in ridge], 3.6, 1.2, .12)
    g.line([(X(y), V(-.0007)) for y in ridge], 2.4, 1.0, .40)
    # штрих в доле: от верхней кромки вниз, короче к свету
    for y in np.arange(.108, FULLER_END - .012, .00125):
        y += R.normal(0, .00025); f = fw_(y)
        dens = .55 + .45 * math.sin(y * 57 + side) * math.sin(y * 23.7)
        if R.random() < .35 + .6 * dens:
            L = f * R.uniform(.55, 1.25) * (.6 + .6 * dens)
            t.stroke((X(y), V(f)), (X(y + R.normal(.0008, .0004)), V(f - L)), R.uniform(2.0, 3.4), .5)
        if R.random() < .30 * dens + .1:
            t.stroke((X(y), V(-f)), (X(y + .0006), V(-f + f * R.uniform(.2, .5))), R.uniform(1.6, 2.6), .5)
    # штрих на плоскостях и спусках: группами, между группами — чистый металл
    grp = noise(w, 2, 95, 2, 3, seed + 9)[0]
    grp2 = noise(w, 2, 70, 2, 3, seed + 11)[0]
    for y in np.arange(.082, TIP - .012, .00118):
        xi = int(np.clip(X(y), 0, w - 1)); f, b, e = max(fw_(y), .0002), bv_(y), hw_(y)
        y += R.normal(0, .0002)
        near = max(0, 1 - (y - .082) / .06)
        if grp[xi] > .56 - .5 * near:                               # теневая половина
            L = (b - f) * R.uniform(.35, .95) * min(1, (grp[xi] - .5 + near) * 4)
            t.stroke((X(y), V(b)), (X(y + .0022), V(b - L)), R.uniform(1.8, 3.0), .5, R.normal(0, 1))
        if grp2[xi] > .70 - .4 * near:
            L = (b - f) * R.uniform(.25, .6)
            t.stroke((X(y), V(-f if y < FULLER_END else -.0003)), (X(y + .0018), V(-(f + L))), R.uniform(1.5, 2.4), .5)
        if grp[xi] > .50 and R.random() < .75:                      # спуск к лезвию
            t.stroke((X(y), V(b)), (X(y + .0012), V(b + (e - b) * R.uniform(.25, .62))), R.uniform(1.4, 2.4), .4)
        if grp2[xi] > .62 and R.random() < .6:
            t.stroke((X(y), V(-b)), (X(y + .0012), V(-b - (e - b) * R.uniform(.2, .5))), R.uniform(1.2, 2.0), .4)
    # царапины боя: пары «тушь — свет»
    for _ in range(64):
        y = R.uniform(.13, TIP - .03); z = R.uniform(-.8, .8) * hw_(y); L = R.gamma(2.0, .006) + .003; a = R.normal(0, .5) + (math.pi / 2 if R.random() < .28 else 0)
        dy, dz = L * math.cos(a), L * math.sin(a) * .55
        if abs(z + dz) > hw_(min(y + abs(dy), TIP - .001)):
            continue
        wd = R.uniform(.9, 2.2)
        t.stroke((X(y), V(z)), (X(y + dy), V(z + dz)), wd, .3, R.normal(0, 2), 210)
        g.stroke((X(y), V(z) + wd), (X(y + dy), V(z + dz) + wd), wd * .9, .3, 0, 235)
    # зазубрины: тёмный залом и светлая рваная кромка
    for ny, s, d, nw in NICKS:
        s2 = s
        e = hw_(ny)
        for k in (-1, 0, 1):
            t.stroke((X(ny + k * nw * .35), V(s2 * (e - d * .4))), (X(ny + k * nw * .8), V(s2 * (e - d - .0030 - .0012 * (k == 0)))), 3.4, .5)
        g.line([(X(ny - nw * 1.1), V(s2 * (e - .0006))), (X(ny - nw * .3), V(s2 * (e - d - .0005))), (X(ny + nw * .3), V(s2 * (e - d - .0004))), (X(ny + nw * 1.1), V(s2 * (e - .0006)))], 3.4)
    # клеймо: латунная проволока в зарубках, местами выпала
    br, bk = Ink(w, h), Ink(w, h)
    if side == 0:
        q = np.array([(X(.1585 + a / 1000 * 1.04), V(b / 1000 * 1.10 - .0002)) for a, b in WOLF])
        qi = np.round(q * 16).astype(np.int32)
        cv2.fillPoly(br.a, [qi], 255, cv2.LINE_AA, SH); cv2.polylines(bk.a, [qi], True, 255, 6, cv2.LINE_AA, SH); cv2.fillPoly(bk.a, [qi], 255, cv2.LINE_AA, SH)
        cut = Ink(w, h)
        for p in WOLF_CUTS:
            cut.stroke(*[(X(.1585 + a / 1000 * 1.04), V(b / 1000 * 1.10 - .0002)) for a, b in p], 3.0, 1.0)
        br.a[:] = np.clip(br.a.astype(int) - cut.a, 0, 255)
    else:
        for p in ORB:
            q = [(X(.143 + (a + 9) / 1000 * 1.25), V(b / 1000 * 1.35)) for a, b in p]
            bk.line(q, 10, 0, 0); br.line(q, 5.4, .5, 0)
    lay(tile, STEEL['deep'], cv2.GaussianBlur(bk.f, (0, 0), 5) * .5)
    lost = noise(w, h, 16, 10, 2, seed + 21) > .80
    rmask = (np.clip(1.2 - (Y - .10) / .13, 0, 1)[None] * .75 + fuller * .45) * (1 - hone * .8) * np.ones((h, w))
    rk = Ink(w, h); rust(tile, rk, np.clip(rmask, 0, 1), seed + 30, .25)
    lay(tile, INK, t.f * .93); lay(tile, INK, rk.f * .85)
    lay(tile, STEEL['hone'], g.f * .80)
    lay(tile, INK, bk.f)
    brass = np.ones((h, w, 3)) * hexc(BRASS['mid'])
    lay(brass, BRASS['light'], smooth(.45, .6, noise(w, h, 22, 9, 3, seed + 23)))
    lay(brass, BRASS['dark'], smooth(.70, .8, noise(w, h, 18, 7, 3, seed + 24)))
    a = br.f * (1 - lost * .85)
    tile[:] = tile * (1 - a[..., None]) + brass * a[..., None]
    img[top:top + h, x0:x0 + w] = tile


# ------------------------------------------------------------------ гарда, кольца, навершие
def guard_paint(img):
    h, w = 8 * 28 + 24, 1094
    top, x0 = 656 - 4, 24 - 20
    tile, n = three_tone(h, w, 301, 90, 60, .36, .72)
    t, g = Ink(w, h), Ink(w, h)
    Zx = lambda z: (z + GUARD_L) * PX + 20
    tone = [0, .42, .55, .42, 0, -.30, -.55, -.30]          # +X, фаска, верх, фаска, −X, низ…
    for k, v in enumerate(tone):
        a = 12 + k * 28
        if v > 0: tile[a:a + 28] = tile[a:a + 28] * (1 - v * .55) + hexc(STEEL['light']) * v * .55
        if v < 0: tile[a:a + 28] = tile[a:a + 28] * (1 + v * .8) + hexc(STEEL['deep']) * -v * .8
    for k in range(9):
        y = 12 + k * 28
        g.line([(20, y + 2.2), (w - 20, y + 2.2)], 3.2, 1.4, .34, seed=k + 40)
        t.line([(20, y - .8), (w - 20, y - .8)], 2.6, 1.0, .25, seed=k + 60)
    # штрих поперёк граней: густо у середины и под расширением концов
    for k in range(8):
        y = 12 + k * 28; dark = tone[k] <= 0
        for z in np.arange(-.105, .105, .00125):
            a = abs(z)
            d = max(math.exp(-((a - .021) / .007) ** 2), .85 * math.exp(-((a - .066) / .013) ** 2), .9 * (a < .012) * (tone[k] < 0)) * (1 if dark else .55) + (.25 if tone[k] < -.4 else 0)
            if R.random() < d:
                t.stroke((Zx(z) + R.normal(0, .6), y + 27), (Zx(z + .0010), y + 27 - 27 * R.uniform(.35, .95)), R.uniform(1.8, 3.0), .5)
    # две опиленные риски перед расширениями и у середины
    for z in (-.0735, -.0700, .0700, .0735, -.0300, .0300):
        for k in range(8):
            y = 12 + k * 28
            t.stroke((Zx(z), y - 1), (Zx(z), y + 29), 4.0, 4.0)
            g.stroke((Zx(z) + 3.4, y), (Zx(z) + 3.4, y + 28), 2.0, 2.0, 0, 210)
    for _ in range(26):
        x, y = R.uniform(30, w - 60), R.uniform(12, h - 14)
        t.stroke((x, y), (x + R.normal(0, 20), y + R.normal(0, 9)), R.uniform(1, 2), .3)
    m = np.exp(-(((np.arange(w) - Zx(0)) / PX) / .030) ** 2)[None] * np.ones((h, 1))
    rk = Ink(w, h); rust(tile, rk, np.clip(m + .25, 0, 1), 330, .30, 20)
    lay(tile, INK, t.f * .92); lay(tile, INK, rk.f * .85); lay(tile, STEEL['hone'], g.f * .78)
    img[top:top + h, x0:x0 + w] = tile
    # торцы
    e, _ = three_tone(120, 200, 340, 30, 30)
    lay(e, STEEL['light'], np.ones((120, 200)) * .4)
    img[656:776, 1100:1300] = e


def ferrule_paint(img):
    for row in (0, 1):
        h, w = 52, 480
        top = 668 + row * 56 - 4
        tile, n = three_tone(h, w, 360 + row, 40, 20, .32, .66, pal=dict(dark=BRASS['dark'], mid=BRASS['mid'], light=BRASS['light']))
        lay(tile, BRASS['dark'], np.ones((h, w)) * .22)
        t, g = Ink(w, h), Ink(w, h)
        for y in (4, 12, 20, 28, 36, 44):
            t.line([(5, y), (w - 5, y)], 2.6, .5, .1)
        g.line([(5, 14.5), (w - 5, 14.5)], 2.0, .5, .3); g.line([(5, 26), (w - 5, 26)], 1.6, .5, .4)
        step = 470 / 34
        for i in range(34):                                     # насечка косыми зарубками
            x = 5 + i * step
            t.stroke((x, 27), (x + step * .62, 13.5), 3.4, 1.6)
            g.stroke((x + 3, 27), (x + 3 + step * .62, 13.5), 1.4, .8, 0, 200)
        lay(tile, INK, t.f * .92); lay(tile, 'e6c57e', g.f * .6)
        img[top:top + h, 1355:1355 + w] = tile


def pommel_paint(img):
    k = PD
    for side in (0, 1):
        cx, cy, s = 1980 + side * 250, 780, 124
        yy, xx = np.mgrid[-s:s, -s:s].astype(np.float32) + .5
        r = np.hypot(xx, yy) / k; a = np.arctan2(yy, xx)
        tile, n = three_tone(2 * s, 2 * s, 380 + side, 46, 46, .34, .70)
        f = lambda rr, x: (rr + (abs(x - .0120) * .4 if rr > .0139 else 0))
        r1, r2, r3, r4 = f(.0119, .0118), f(.0138, .0120), f(.0150, .0090), f(.0193, .0075)
        r5, r6 = f(.0208, .0063), f(POMMEL_R, .0042)
        lit = .5 + .5 * np.cos(a + 2.2)                        # рисованный свет сверху слева
        lay(tile, STEEL['light'], ((r > r1) & (r < r2)) * .75)
        lay(tile, STEEL['deep'], ((r > r2) & (r < r3)) * .85)
        lay(tile, STEEL['light'], ((r > r4) & (r < r5)) * .65)
        lay(tile, STEEL['dark'], (r > r5) * (.3 + .4 * (1 - lit)))
        t, g = Ink(2 * s, 2 * s), Ink(2 * s, 2 * s)
        ring = lambda rr: [(s + rr * k * math.cos(q), s + rr * k * math.sin(q)) for q in np.linspace(0, 2 * math.pi, 90)]
        for rr, wd in ((r1, 4.0), (r2, 3.2), (r3, 4.4), (r4, 2.4), (r5, 2.0), (r6 - .0004, 2.6)):
            t.line(ring(rr), wd, .8, .05)
        for rr in (r2 - .0006, r4 + .0007):
            g.line(ring(rr), 2.6, .8, .32)
        for q in np.arange(0, 2 * math.pi, .052):              # лучевой штрих в тени
            sh = .5 - .5 * math.cos(q + 2.2)
            if R.random() < .25 + .75 * sh:
                L = (r4 - r3) * R.uniform(.25, .95) * (.35 + .75 * sh)
                t.stroke((s + r3 * k * math.cos(q), s + r3 * k * math.sin(q)), (s + (r3 + L) * k * math.cos(q + .02), s + (r3 + L) * k * math.sin(q + .02)), R.uniform(1.8, 3.0), .5)
            if R.random() < .2 + .7 * sh:
                t.stroke((s + r6 * k * math.cos(q), s + r6 * k * math.sin(q)), (s + (r6 - .0036 * R.uniform(.4, 1)) * k * math.cos(q), s + (r6 - .0036 * R.uniform(.4, 1)) * k * math.sin(q)), R.uniform(1.6, 2.6), .5)
        # латунная вставка
        disc = smooth(.0002, -.0002, r - r1)
        br, _ = three_tone(2 * s, 2 * s, 390 + side, 26, 26, .35, .70, pal=BRASS)
        t2, g2 = Ink(2 * s, 2 * s), Ink(2 * s, 2 * s)
        if side == 0:                                          # под крестом: тёмная выемка с зернью
            lay(br, BRASS['dark'], np.ones((2 * s, 2 * s)) * .62)
            for q in np.linspace(0, 2 * math.pi, 26, endpoint=False):
                c = (s + .0104 * k * math.cos(q), s + .0104 * k * math.sin(q))
                cv2.circle(t2.a, (int(c[0] * 16), int(c[1] * 16)), 38, 255, -1, cv2.LINE_AA, SH)
                cv2.circle(g2.a, (int(c[0] * 16 - 6), int(c[1] * 16 - 6)), 19, 255, -1, cv2.LINE_AA, SH)
            arm = [(.0012, .0012), (.0011, .0062), (.0026, .0088), (0, .0099), (-.0026, .0088), (-.0011, .0062)]
            pts = []
            for i in range(4):
                c, z = math.cos(i * math.pi / 2), math.sin(i * math.pi / 2)
                pts += [(s + (u * c - v * z) * k, s - (u * z + v * c) * k) for u, v in arm]
            m = np.zeros((2 * s, 2 * s), np.uint8); q = np.round(np.array(pts) * 16).astype(np.int32)
            cv2.polylines(m, [q], True, 255, 7, cv2.LINE_AA, SH); lay(br, INK, m / 255. * .95)
            m[:] = 0; cv2.fillPoly(m, [q], 255, cv2.LINE_AA, SH)
            lay(br, BRASS['light'], m / 255. * (.55 + .45 * lit))
        else:                                                  # другая сторона: голова волка, та же рука, что клеймо
            head = [(-6.6, 7.4), (-7.0, 1.6), (-5.4, -2.6), (-4.6, -8.0), (-1.8, -4.6), (-.4, -7.6), (1.2, -3.8), (4.0, -2.3), (8.8, -.7), (9.2, 1.0),
                    (5.6, 1.6), (3.0, 1.2), (7.4, 3.2), (6.2, 4.5), (2.4, 4.2), (.4, 5.4), (1.4, 8.4), (-2.6, 9.4)]
            to = lambda p: np.array([(s + x / 1000 * k * .98, s + y / 1000 * k * .98) for x, y in p])
            cv2.fillPoly(t2.a, [np.round(to(head) * 16).astype(np.int32)], 255, cv2.LINE_AA, SH)
            for p in ([(1.2, -1.6), (3.0, -.9)], [(-3.4, -5.4), (-3.2, -3.0)], [(-5.4, 1.0), (-3.6, 4.4)], [(-3.6, .2), (-2.2, 3.4)], [(-4.8, 4.4), (-3.4, 7.4)], [(-2.0, 3.6), (-1.6, 7.0)], [(5.0, -.4), (7.6, .2)]):
                g2.stroke(*to(p), 3.6, 1.2)
        lay(br, 'e6c57e', g2.f * .75 * (side == 0)); lay(br, INK, np.clip(t2.f - g2.f, 0, 1) * (.92 if side else .0))
        if side == 0:
            lay(br, INK, np.clip(t2.f - g2.f, 0, 1) * .8)
        tile[:] = tile * (1 - disc[..., None]) + br * disc[..., None]
        rk = Ink(2 * s, 2 * s); rust(tile, rk, np.clip(((r > r2) & (r < r3 + .002)) * .9 + .15, 0, 1), 400 + side, .27, 18)
        lay(tile, INK, t.f * .92); lay(tile, INK, rk.f * .8); lay(tile, STEEL['hone'], g.f * .75)
        img[cy - s:cy + s, cx - s:cx + s] = tile
    # обод и заклёпка
    tile, n = three_tone(80, 820, 420, 60, 24)
    t, g = Ink(820, 80), Ink(820, 80)
    for x in np.arange(6, 814, 5.2):
        if R.random() < .55: t.stroke((x, 66), (x + 2, 66 - R.uniform(12, 40)), R.uniform(1.6, 2.8), .5)
    g.line([(5, 40), (815, 40)], 3.4, 1.5, .3); t.line([(5, 14), (815, 14)], 3, 1, .2); t.line([(5, 66), (815, 66)], 3, 1, .2)
    lay(tile, INK, t.f * .9); lay(tile, STEEL['hone'], g.f * .7)
    img[916:996, 14:834] = tile
    e, _ = three_tone(90, 90, 430, 14, 14); lay(e, STEEL['light'], np.ones((90, 90)) * .35)
    img[915:1005, 1845:1935] = e


# ------------------------------------------------------------------ кожа и бечёвка
LEATHER = dict(dark='3a2017', mid='5e3524', light='85543a')


def hide_paint():
    img = np.ones((HH, HW, 3)) * hexc(LEATHER['dark'])
    for turn in range(10):
        h, w = 100, 780
        tile, n = three_tone(h, w, 500 + turn, 90, 30, .34, .70, pal=LEATHER)
        t, g = Ink(w, h), Ink(w, h)
        v = np.arange(h)[:, None] / 88 - .06
        lay(tile, LEATHER['light'], smooth(.02, .10, v) * smooth(.42, .18, v) * .55 * np.ones((h, w)))   # вытертый приподнятый край
        lay(tile, LEATHER['dark'], smooth(.62, .98, v) * .8 * np.ones((h, w)))
        hi = 5 + .07 * 88
        t.line([(0, 5), (w, 5)], 5.0, 1.2, 0); t.line([(0, 92), (w, 92)], 8.0, 1.5, 0)
        g.line([(0, hi + 4), (w, hi + 4)], 3.0, 1.6, .38)
        for x in np.arange(2, w, 6.4):
            d = .5 + .5 * math.sin(x * .021 + turn * 1.7)
            if R.random() < .45 + .5 * d:
                t.stroke((x + R.normal(0, 1), 92), (x + R.normal(5, 2), 92 - R.uniform(14, 46) * (.5 + .7 * d)), R.uniform(1.8, 3.2), .5)
            if R.random() < .22 * d + .05:
                t.stroke((x, 8), (x + 3, 8 + R.uniform(7, 18)), R.uniform(1.2, 2.0), .4)
        for _ in range(16):                                     # трещины и потёртости
            x, y = R.uniform(0, w), R.uniform(16, 76)
            t.stroke((x, y), (x + R.normal(0, 16), y + R.normal(0, 7)), R.uniform(.9, 1.8), .3, R.normal(0, 3))
        lay(tile, INK, t.f * .92); lay(tile, 'b98a66', g.f * .62)
        img[turn * 100 + 4:turn * 100 + 104, 0:w] = tile
    # бечёвка: две пряди
    h, w = 100, 780
    tile, n = three_tone(h, w, 540, 30, 14, .36, .68, pal=dict(dark='5b4a33', mid='8b7450', light='b59c70'))
    t = Ink(w, h); g = Ink(w, h)
    for i in range(-3, 27):
        x = i * 760 / 24
        t.stroke((x, 92), (x + 50, 8), 5.4, 5.4); g.stroke((x + 10, 88), (x + 58, 12), 3.0, 3.0, 0, 200)
        for d in (17, 23):
            t.stroke((x + d, 88), (x + d + 46, 14), 1.4, 1.0)
    lay(tile, 'd8c293', g.f * .5); lay(tile, INK, t.f * .9)
    img[10:110, 790:1570] = tile
    # клапан
    for side in (0, 1):
        cx, base = 1005 + 400 * side, 460
        h, w = 340, 390
        tile, n = three_tone(h, w, 560 + side, 70, 60, .36, .72, pal=dict(dark='341d15', mid='523024', light='74492f'))
        t, g = Ink(w, h), Ink(w, h)
        ox, oy = cx - w / 2, base - h + 14
        P = lambda z, up: (z * PC + cx - ox, base - up * PC - oy)
        edge = lambda k: [P(s * CH * k, (.0150 + .0235 * (1 - abs(s) ** 1.35)) - (1 - k) * .024) for s in np.linspace(-1, 1, 60)]
        t.line(edge(.985), 7, 1, 0); t.line(edge(.86), 3.0, .8, .06); t.line(edge(.80), 2.0, .8, .12)
        g.line(edge(.93), 3.0, .8, .30)
        for i, s in enumerate(np.linspace(-.93, .93, 19)):       # стежки по краю
            a = P(s * CH * .925, (.0150 + .0235 * (1 - abs(s) ** 1.35)) - .0030)
            t.stroke((a[0] - 4, a[1] + 2), (a[0] + 5, a[1] - 2), 5.2, 4.4)
            g.stroke((a[0] - 3, a[1] + 1), (a[0] + 4, a[1] - 1.6), 2.4, 2.0)
        for u in range(-3, 4):                                   # тиснение ромбами
            for q in range(4):
                z = u * .0078 + (.0039 if q % 2 else 0); up = .0088 + q * .0060
                lim = (.0150 + .0235 * (1 - min(1, abs(z) / CH) ** 1.35)) - .0118
                if abs(z) > .0200 or up > lim: continue
                a, r = P(z, up), 13
                for p0, p1 in (((-r, 0), (0, -r)), ((0, -r), (r, 0)), ((r, 0), (0, r)), ((0, r), (-r, 0))):
                    t.stroke((a[0] + p0[0], a[1] + p0[1]), (a[0] + p1[0], a[1] + p1[1]), 2.6, 2.0)
                cv2.circle(t.a, (int(a[0] * 16), int(a[1] * 16)), 40, 255, -1, cv2.LINE_AA, SH)
        for x in np.arange(8, w - 8, 5.6):
            if R.random() < .75: t.stroke((x, h - 14), (x + 4, h - 14 - R.uniform(16, 62)), R.uniform(1.8, 3.0), .5)
        lay(tile, INK, t.f * .9); lay(tile, 'b98a66', g.f * .6)
        img[int(oy):int(oy) + h, int(ox):int(ox) + w] = tile
    return img


def save(name, img):
    cv2.imwrite(name, np.round(np.clip(img, 0, 1)[..., ::-1] * 255).astype(np.uint8))


def paint():
    img = np.ones((H, W, 3)) * hexc(STEEL['mid'])
    blade_side(img, None, None, 0); blade_side(img, None, None, 1)
    guard_paint(img); ferrule_paint(img); pommel_paint(img)
    return img, hide_paint()
