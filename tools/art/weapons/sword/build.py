"""Одноручный меч «Ной». Геометрия скриптом. Оси как в игре (glTF): Y — вдоль меча, Z — ширина, X — толщина.
Ноль — середина рукояти. В Blender: (x, y, z)игры -> (x, -z, y)."""
import bpy, math
import numpy as np

# ---------------------------------------------------------------- размеры, м
GRIP_LO, GRIP_HI = -0.058, 0.058
GUARD_Y = 0.069          # середина гарды
BLADE_LO = 0.066         # клинок начинается внутри гарды
TIP = 0.860
W0 = 0.0335              # половина ширины у гарды
T0 = 0.0034              # половина толщины у гарды
FULLER_END = 0.505       # где кончается дол
POMMEL_Y = -0.0853
POMMEL_R = 0.0240
rng = np.random.default_rng(41)

ATLAS = (4096, 1024)
HIDE = (2048, 1024)
PX = 5.0 * 1000          # пикселей на метр вдоль клинка и гарды
PV = 4.5 * 1000          # поперёк клинка
PD = 4.5 * 1000          # навершие (в его собственном масштабе)
PC = 6.6 * 1000          # клапан
GUARD_L = 0.107          # половина гарды
PS = 1.17                # навершие крупнее: иначе с игровой камеры его не видно
CH = 0.0285              # половина ширины клапана


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Mesh:
    """Копилка граней: вершины со своей развёрткой, гладкость по группам."""
    def __init__(self):
        self.v, self.uv, self.f, self.mat, self.sharp = [], [], [], [], set()

    def grid(self, P, UV, mat, close_u=False, flip=False, skip=None):
        """P[i][j] — точки; UV той же формы (для замкнутой по j — на столбец больше)."""
        P = np.asarray(P, float)
        n, m = P.shape[:2]
        base = len(self.v)
        self.v += [tuple(p) for p in P.reshape(-1, 3)]
        for i in range(n - 1):
            for j in range(m if close_u else m - 1):
                j2 = (j + 1) % m
                if skip and skip(i, j):
                    continue
                q = [(i, j, j), (i, j2, j + 1), (i + 1, j2, j + 1), (i + 1, j, j)]
                if flip:
                    q = q[::-1]
                self.f.append([base + a * m + b for a, b, _ in q])
                self.uv.append([tuple(UV[a][c]) for a, _, c in q])
                self.mat.append(mat)
        return base

    def poly(self, pts, uvs, mat):
        base = len(self.v)
        self.v += [tuple(p) for p in pts]
        self.f.append(list(range(base, base + len(pts))))
        self.uv.append([tuple(u) for u in uvs])
        self.mat.append(mat)


def make(name, M, mats, angle, out=None):
    me = bpy.data.meshes.new(name)
    co = [(x, -z, y) for x, y, z in M.v]
    me.from_pydata(co, [], M.f)
    for m in mats:
        me.materials.append(m)
    layer = me.uv_layers.new(name="UVMap")
    k = 0
    for p, uv, mi in zip(me.polygons, M.uv, M.mat):
        p.material_index = mi
        for li, t in zip(p.loop_indices, uv):
            layer.data[li].uv = t
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    import bmesh
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if out is not None:                                       # незамкнутые куски: лицом наружу
        g = sum(f.normal.dot(out(f.calc_center_median())) * f.calc_area() for f in bm.faces)
        if g < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(angle))
    ob.select_set(False)
    return ob


# ---------------------------------------------------------------- клинок
def half_width(y):
    """Широкий у гарды, ровный скос к острию (тип XIV по Окшотту)."""
    t = (y - BLADE_LO) / (TIP - BLADE_LO)
    body = W0 * (1 - 0.36 * t - 0.12 * t * t)
    tip = np.clip((TIP - y) / 0.135, 0, 1)
    return body * (1 - (1 - tip) ** 1.9)                     # острие колющее, без скругления


def fuller_half(y):
    """Половина ширины дола; за концом — узкая полоска ребра."""
    end = 1 - smooth(FULLER_END - 0.045, FULLER_END, y)
    f = (0.0108 - 0.0036 * (y - BLADE_LO) / (FULLER_END - BLADE_LO)) * (0.12 + 0.88 * np.sqrt(np.maximum(end, 0)))
    return np.minimum(f, half_width(y) * 0.55)


def bevel_at(w):
    return np.maximum(w - 0.0078, w * 0.62)


def half_thick(y):
    t = (y - BLADE_LO) / (TIP - BLADE_LO)
    return T0 * (1 - 0.38 * t) * (0.25 + 0.75 * smooth(0, 0.05, TIP - y))


NICKS = [  # y, сторона, глубина, ширина
    (0.302, 1, 0.0021, 0.0057), (0.367, -1, 0.0016, 0.0046), (0.431, 1, 0.0027, 0.0063),
    (0.458, 1, 0.0014, 0.0040), (0.521, -1, 0.0031, 0.0069), (0.566, 1, 0.0055, 0.0098),
    (0.612, -1, 0.0017, 0.0046), (0.655, 1, 0.0018, 0.0052), (0.688, -1, 0.0023, 0.0057),
]


JAG = [(-1.25, -.10), (-1.0, 0), (-.42, .42), (-.12, 1.0), (.10, .72), (.26, .94), (.55, .30), (1.0, 0), (1.25, -.12)]


def nick(y, side):
    """Рваный залом: два зуба на дне и чуть вывернутая кромка по краям."""
    d = 0.0
    for ny, s, depth, w in NICKS:
        if s == side and abs(y - ny) < w * 1.25:
            d += depth * float(np.interp((y - ny) / w, [a for a, _ in JAG], [b for _, b in JAG]))
    return d


def blade(M):
    ys = list(np.linspace(BLADE_LO, TIP - 0.06, 58)) + list(TIP - 0.06 * (1 - np.linspace(0, 1, 16)[1:]) ** 1.35)
    for ny, _, _, w in NICKS:
        ys += [ny + w * a for a, _ in JAG]
    ys += [FULLER_END - 0.03, FULLER_END - 0.012, FULLER_END]
    ys = np.array(sorted(set(np.round(ys, 6))))
    ys = ys[np.concatenate([[True], np.diff(ys) > 2.5e-4])]
    ys[-1] = TIP
    rows, uvA, uvB = [], [], []
    for y in ys:
        w, t = float(half_width(y)), float(half_thick(y))
        hone = 0.00035 * math.sin(y * 61.0) + 0.0002 * math.sin(y * 173.0 + 1.0)   # следы точильного камня
        wl = max(w - nick(y, -1) + (hone if w > .004 else 0), 0.0)
        wr = max(w - nick(y, 1) - (hone if w > .004 else 0), 0.0)
        end = 1 - smooth(FULLER_END - 0.045, FULLER_END, y)      # дол сходит на нет
        fw = float(fuller_half(y))
        depth = 0.0014 * end
        bev = float(bevel_at(w))                                  # где начинается спуск к лезвию
        tb = t * 0.62
        side = [(-wl, 0.0), (-bev, tb), (-fw, t)]
        for k in (-0.62, 0.0, 0.62):
            side.append((k * fw, t - depth * (1 - abs(k) ** 2.2) + (0.0 if end > 0 else 0)))
        side += [(fw, t), (bev, tb), (wr, 0.0)]
        rows.append(side)
    rows = np.array(rows)                                         # [n][9][z,x]
    n = len(ys)
    V0, H = 8, 312
    for s, sign in ((0, 1.0), (1, -1.0)):
        P = np.stack([rows[:, :, 1] * sign, np.repeat(ys[:, None], 9, 1), rows[:, :, 0]], -1)
        UV = np.zeros((n, 9, 2))
        UV[:, :, 0] = ((ys - BLADE_LO) * PX + 40)[:, None] / ATLAS[0]
        UV[:, :, 1] = 1 - (V0 + s * (H + 8) + H / 2 + rows[:, :, 0] * PV) / ATLAS[1]
        M.grid(P, UV, 0, flip=(s == 0))
    # крышка у гарды: спрятана, но сетка остаётся закрытой
    ring = [(x, ys[0], z) for z, x in rows[0]] + [(-x, ys[0], z) for z, x in rows[0][::-1][1:-1]]
    M.poly(ring, [(0.99, 0.01)] * len(ring), 0)
    return ys, rows


# ---------------------------------------------------------------- гарда
def guard(M):
    L = GUARD_L
    zs = np.array(sorted(set(np.round(np.concatenate([
        np.linspace(-L, L, 41), [-0.017, 0.017, -0.0125, 0.0125, -0.099, 0.099, -0.1035, 0.1035]]), 5))))
    P, UV = [], []
    U0, V0 = 24, 656
    per = 8
    for z in zs:
        a = abs(z) / L
        core = 1 - smooth(0.010, 0.030, abs(z))
        flare = smooth(0.55, 0.97, a)
        hy = 0.0056 + 0.0046 * core + 0.0070 * flare              # полувысота
        hx = 0.0052 + 0.0080 * core + 0.0016 * flare              # полутолщина
        if a > 0.955:                                             # скруглённый торец
            k = math.sqrt(max(0.0, 1 - ((a - 0.955) / 0.045) ** 2)) * 0.55 + 0.45
            hy *= k; hx *= k
        cy = GUARD_Y + 0.0165 * a ** 2.1
        cx = 0.0
        if z > 0:                                                 # одно плечо когда-то погнули и выправили не до конца
            cy += 0.0042 * smooth(0.45, 1.0, a)
            cx += 0.0028 * smooth(0.35, 1.0, a)
        c = 0.42
        oct_ = [(hx, -hy * c), (hx, hy * c), (hx * c, hy), (-hx * c, hy), (-hx, hy * c), (-hx, -hy * c), (-hx * c, -hy), (hx * c, -hy)]
        P.append([(cx + x, cy + y, z) for x, y in oct_])
        UV.append([((U0 + (z + L) * PX) / ATLAS[0], 1 - (V0 + 8 + k * 28) / ATLAS[1]) for k in range(per + 1)])
    M.grid(P, UV, 0, close_u=True)
    for i, zz in ((0, -1), (-1, 1)):
        ring = P[i] if zz > 0 else P[i][::-1]
        cy = np.mean([p[1] for p in ring]); cx = np.mean([p[0] for p in ring])
        M.poly(ring, [((1120 + 28 * (zz > 0) * 2 + (p[0] - cx) * PX) / ATLAS[0] + .01, 1 - (V0 + 60 + (p[1] - cy) * PX) / ATLAS[1]) for p in ring], 0)


# ---------------------------------------------------------------- рукоять
def grip_radius(y):
    """Рукоять овальная, 29 на 46 мм с обмоткой: под этот хват подогнаны пальцы (assets/characters/grips.json)."""
    t = (y - GRIP_LO) / (GRIP_HI - GRIP_LO)
    b = 1 + 0.10 * math.sin(math.pi * min(max((t - 0.02) / 0.96, 0), 1)) + 0.05 * t
    return 0.0101 * b, 0.0188 * b      # x, z


def on_grip(y, ang, lift):
    rx, rz = grip_radius(y)
    n = np.array([math.cos(ang) / rx, math.sin(ang) / rz]); n /= np.linalg.norm(n)
    return (rx * math.cos(ang) + n[0] * lift, y, rz * math.sin(ang) + n[1] * lift)


WRAP_LO, WRAP_HI = GRIP_LO - 0.001, GRIP_HI + 0.001
PITCH = 0.0128
SEG = 30


def grip(M):
    """Кожаная лента по спирали: нижний край каждого витка приподнят над соседним."""
    turns = (WRAP_HI - WRAP_LO) / PITCH + 1
    n = int(turns * SEG) + 1
    prof = [(0.0, 0.0002), (0.07, 0.0017), (0.30, 0.0021), (0.72, 0.0014), (1.0, 0.0002)]
    P = []
    for i in range(n):
        a = i / SEG * 2 * math.pi
        y0 = WRAP_LO - PITCH + i / SEG * PITCH
        wob = 0.0005 * math.sin(a * 0.37) + 0.0004 * math.sin(a * 1.91)
        P.append([on_grip(min(max(y0 + k * PITCH + wob * (0 < k < 1), WRAP_LO), WRAP_HI), a, lift) for k, lift in prof])
    base = len(M.v)
    M.v += [p for row in P for p in row]
    m = len(prof)
    def uv(turn, fr, k):
        return ((8 + fr * 760) / HIDE[0], 1 - (10 + (turn % 10) * 100 + prof[k][0] * 88) / HIDE[1])
    for i in range(n - 1):
        t, f = divmod(i, SEG)
        for k in range(m - 1):
            q = [(i, k), (i, k + 1), (i + 1, k + 1), (i + 1, k)]
            pts = [np.array(P[a][b]) for a, b in q]
            if np.linalg.norm(np.cross(pts[2] - pts[0], pts[3] - pts[1])) < 1e-9:
                continue                                   # прижатое к кольцу — без граней
            M.f.append([base + a * m + b for a, b in q])
            M.uv.append([uv(t, (f + (a - i)) / SEG, b) for a, b in q])
            M.mat.append(1)


def tube(M, path, r, sides, mat, uvrect, closed_ends=True, repeat=None):
    path = np.array(path); n = len(path)
    P, UV = [], []
    T = np.gradient(path, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
    out = path.copy(); out[:, 1] = 0; out /= np.maximum(np.linalg.norm(out, axis=1), 1e-9)[:, None]
    for i in range(n):
        b = np.cross(T[i], out[i]); b /= np.linalg.norm(b)
        o = np.cross(b, T[i])
        rr = r[i] if hasattr(r, '__len__') else r
        P.append([path[i] + rr * (math.cos(k / sides * 2 * math.pi) * o + math.sin(k / sides * 2 * math.pi) * b) for k in range(sides)])
        u0, v0, u1, v1 = uvrect
        UV.append([(u0 + (u1 - u0) * i / (n - 1), v0 + (v1 - v0) * k / sides) for k in range(sides + 1)])
    start = len(M.uv)
    M.grid(P, UV, mat, close_u=True)
    if repeat:                                              # один отрезок развёртки на виток
        k = start
        for i in range(n - 1):
            f = i % repeat
            for c in range(sides):
                a = [u0 + (u1 - u0) * (f + d) / repeat for d in (0, 0, 1, 1)]
                b = [v0 + (v1 - v0) * (c + d) / sides for d in (0, 1, 1, 0)]
                M.uv[k] = list(zip(a, b)); k += 1
    if closed_ends:
        for i in (0, n - 1):
            M.poly(P[i], [(uvrect[0], uvrect[1])] * sides, mat)


CORD = (800 / 2048, 1 - 100 / 1024, 1560 / 2048, 1 - 20 / 1024)


def mend(M):
    """Нижняя треть перемотана просмолённой бечёвкой: ремонт, а не украшение."""
    path = []
    turns, seg, r = 8, 26, 0.00155
    y0 = GRIP_LO + 0.0052
    for i in range(turns * seg + 1):
        a = i / seg * 2 * math.pi + 0.6
        y = y0 + i / seg * r * 1.93
        path.append(on_grip(y, a, 0.0021 + r * 0.55))
    tube(M, path, r, 6, 1, CORD, repeat=seg)
    # хвост: пропущен под витки и лёг вдоль рукояти
    y1 = y0 + turns * r * 1.93
    tail = [on_grip(y1 - 0.004 + 0.024 * t, 0.25 + 0.42 * t + 0.25 * math.sin(t * 5), 0.0026 + r * 0.6 + 0.0016 * math.sin(t * 3.1)) for t in np.linspace(0, 1, 12)]
    tube(M, tail, [r * (0.95 if t < .8 else 0.95 - (t - .8) * 2.4) for t in np.linspace(0, 1, 12)], 6, 1, (CORD[0], CORD[1], CORD[0] + 0.11, CORD[3]))


# ---------------------------------------------------------------- кольца и устье
def ferrule(M, y, h, lift, row):
    prof = [(-0.5, -0.0006), (-0.5, 0.55), (-0.28, 1.0), (0.28, 1.0), (0.5, 0.55), (0.5, -0.0006)]
    P, UV = [], []
    seg = 36
    for i, (k, l) in enumerate(prof):
        yy = y + k * h
        ring = [on_grip(yy, j / seg * 2 * math.pi, lift * l if l > 0 else l) for j in range(seg)]
        P.append(ring)
        UV.append([((1360 + j / seg * 470) / ATLAS[0], 1 - (668 + row * 56 + i * 8) / ATLAS[1]) for j in range(seg + 1)])
    M.grid(P, UV, 0, close_u=True)


def chappe(M):
    """Кожаный клапан над гардой: закрывает устье ножен от дождя. Два язычка на плоскостях клинка."""
    for sign in (1, -1):
        zs = np.linspace(-1, 1, 13)
        lv = np.linspace(0, 1, 7)
        P, UV = [], []
        y0 = GUARD_Y + 0.0070
        for t in lv:
            row, ruv = [], []
            for s in zs:
                half = CH
                top = 0.0150 + 0.0235 * (1 - abs(s) ** 1.35)
                y = y0 + t * top
                z = s * half
                w = float(half_width(y)); th = float(half_thick(y))
                bev = float(bevel_at(w))
                under = np.interp(abs(z), [0, 0.0108, bev, w], [th, th, th * 0.62, 0.0])
                lip = 0.0021 * (1 - smooth(0.90, 1.0, t) * 0.9) * (1 - 0.9 * smooth(0.90, 1.0, abs(s)))
                row.append((sign * (under + lip + 0.0002), y, z))
                ruv.append(((1005 + 400 * (sign < 0) + z * PC) / HIDE[0], 1 - (460 - t * top * PC) / HIDE[1]))
            P.append(row); UV.append(ruv)
        M.grid(P, UV, 1, flip=(sign > 0))


# ---------------------------------------------------------------- навершие
def pommel(M):
    seg = 44
    prof = [(0.0094, 0.0), (0.0094, 0.0108), (0.0118, 0.0119), (0.0120, 0.0138), (0.0090, 0.0150), (0.0075, 0.0193), (0.0063, 0.0208), (0.0042, POMMEL_R)]
    cu, cv = 1980, 780
    for sign in (1, -1):
        P, UV = [], []
        for x, r in prof:
            ring, ruv = [], []
            for j in range(seg + 1):
                a = j / seg * 2 * math.pi
                if j < seg:
                    ring.append((sign * x * PS, POMMEL_Y + PS * r * math.cos(a), PS * r * math.sin(a) * 1.04))
                rr = (r + (abs(x - 0.0120) * 0.4 if r > 0.0139 else 0)) * PD
                ruv.append(((cu + (sign < 0) * 250 + rr * math.sin(a) * sign) / ATLAS[0], 1 - (cv - rr * math.cos(a)) / ATLAS[1]))
            P.append(ring); UV.append(ruv)
        M.grid(P, UV, 0, close_u=True, flip=(sign > 0))
    # обод
    P, UV = [], []
    for k, x in enumerate((-0.0042, 0.0, 0.0042)):
        r = POMMEL_R + (0.0009 if x == 0 else 0)
        P.append([(x * PS, POMMEL_Y + PS * r * math.cos(j / seg * 2 * math.pi), 1.04 * PS * r * math.sin(j / seg * 2 * math.pi)) for j in range(seg)])
        UV.append([((24 + j / seg * 800) / ATLAS[0], 1 - (930 + k * 26) / ATLAS[1]) for j in range(seg + 1)])
    M.grid(P, UV, 0, close_u=True)
    # заклёпка на хвостовике
    P, UV = [], []
    yb = POMMEL_Y - POMMEL_R * PS
    for h, r in ((0.0016, 0.0046), (-0.0010, 0.0046), (-0.0026, 0.0034), (-0.0032, 0.0)):
        P.append([(r * math.cos(j / 14 * 2 * math.pi), yb + h, r * math.sin(j / 14 * 2 * math.pi)) for j in range(14)])
        UV.append([((1890 + r * 6000 * math.cos(j / 14 * 2 * math.pi)) / ATLAS[0], 1 - (960 + r * 6000 * math.sin(j / 14 * 2 * math.pi)) / ATLAS[1]) for j in range(15)])
    M.grid(P, UV, 0, close_u=True)


def cross(M):
    """Крест на латунной вставке навершия — выпуклый, с потёртой гранью."""
    arm = [(0.0012, 0.0012), (0.0011, 0.0062), (0.0026, 0.0088), (0.0, 0.0099), (-0.0026, 0.0088), (-0.0011, 0.0062)]
    pts = []
    for k in range(4):
        c, s = math.cos(k * math.pi / 2), math.sin(k * math.pi / 2)
        for z, y in arm:
            pts.append((z * c - y * s, z * s + y * c))
    cu, cv = 1980, 780
    x0, x1 = 0.0092, 0.0109
    n = len(pts)
    def uv(z, y):
        return ((cu + z * PD) / ATLAS[0], 1 - (cv - y * PD) / ATLAS[1])
    top = [(x1 * PS, POMMEL_Y + PS * y * 0.93, PS * z * 0.93) for z, y in pts]
    low = [(x0 * PS, POMMEL_Y + PS * y, PS * z) for z, y in pts]
    c = (x1 * PS, POMMEL_Y, 0.0)
    for i in range(n):
        j = (i + 1) % n
        M.poly([c, top[i], top[j]], [uv(0, 0), uv(*pts[i]), uv(*pts[j])], 0)
        M.poly([top[i], low[i], low[j], top[j]], [uv(*pts[i])] * 2 + [uv(*pts[j])] * 2, 0)


from mathutils import Vector
ROUND = lambda c: Vector((c.x, c.y, 0))
SIDES = lambda c: Vector((c.x, 0, 0))


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel = bpy.data.materials.new("Steel | engraving")
    hide = bpy.data.materials.new("Hide | engraving")
    parts = []
    M = Mesh(); info = blade(M); parts.append(make("blade", M, [steel, hide], 14))
    for name, fn, ang in (("guard", guard, 32), ("pommel", pommel, 32), ("cross", cross, 20)):
        M = Mesh(); fn(M); parts.append(make(name, M, [steel, hide], ang))
    M = Mesh(); ferrule(M, GRIP_HI - 0.0005, 0.0075, 0.0034, 0); parts.append(make("ferrule_top", M, [steel, hide], 35, ROUND))
    M = Mesh(); ferrule(M, GRIP_LO + 0.0022, 0.0085, 0.0034, 1); parts.append(make("ferrule_low", M, [steel, hide], 35, ROUND))
    for name, fn, ang, out in (("grip", grip, 40, ROUND), ("mend", mend, 60, None), ("chappe", chappe, 50, SIDES)):
        M = Mesh(); fn(M); parts.append(make(name, M, [steel, hide], ang, out))
    return parts, steel, hide
