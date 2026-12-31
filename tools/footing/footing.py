"""Где стоят ноги: по формам сцены (dump.gd) — места в клетках, обходы и клетки, которые надо закрыть.
Запуск — README.md рядом. Пишет data/camp_footing.json."""
import collections, ctypes, glob, heapq, json, re, subprocess, sys, tempfile
from pathlib import Path
import numpy as np
from scipy.ndimage import distance_transform_edt as edt
HERE = Path(__file__).parent; ROOT = HERE.parent.parent
RES = .04                                                   # клетка растра, м
BANDS = ((.16, .50, .13), (.50, 1.32, .20), (1.32, 1.66, .10))   # рост от — до и полуширина тела в нём
# Траве, пару и пологу лечебных трав уступать незачем; «Regalia/iron0» — нарисованная темнота входа в шатёр;
# прямо в «CampTraces» лежат туман и мошкара, вещи у палаток — глубже.
SOFT = re.compile(r"Grass|FullShadow|MapAir|Spray|Flame|Loose|herb|Regalia/iron0|CampTraces/@?MeshInstance3D")
TIGHT = ((90.8, 77.4, 95.8, 82.6), (79.4, 84.8, 81.2, 86.4))     # низкая палатка и узкий вход: проходят боком
FIGHT = .75
RADII = [.28, .33, .13, .16, .076, .093] + [0] * 10 + [.30, .31]                    # atlas.gd → RADII
KINDS = ["spruce", "birch", "sapling", "bush", "fern", "stump", "log", "boulder"]   # atlas.gd → KINDS


class Scene:
    def __init__(s, folder):
        s.d = json.load(open(folder / "scene.json")); s.tris = np.memmap(folder / "tris.bin", np.float32, mode="r").reshape(-1, 9)
        s.W, s.H = (int(v / RES) for v in s.d["size"])
        lib = Path(tempfile.mkdtemp()) / "raster.so"
        subprocess.run(["gcc", "-O3", "-march=native", "-ffast-math", "-shared", "-fPIC", HERE / "raster.c", "-o", lib, "-lm"], check=True)
        s.lib = ctypes.CDLL(str(lib)); s.rows = [n for n in s.d["names"] if n["layers"] and not SOFT.search(n["path"]) and (n["kind"] < 0 or 10 <= n["kind"] < 16)]
        s.N = s.space(1.); tight = s.space(.8)
        for x0, z0, x1, z1 in TIGHT:
            q = slice(int(z0 / RES), int(z1 / RES)), slice(int(x0 / RES), int(x1 / RES)); s.N[q] = tight[q]
        s.D = edt(~s.N) * RES

    def raster(s, lo, hi):
        out = np.full(s.H * s.W, -1, np.int32); P = ctypes.c_void_p; F = ctypes.c_float
        for i, n in enumerate(s.rows):
            t = np.ascontiguousarray(s.tris[n["first"]:n["first"] + n["count"]]); q = np.full(len(t), i, np.int32)
            s.lib.ras(t.ctypes.data_as(P), q.ctypes.data_as(P), ctypes.c_long(len(t)), F(lo), F(hi), F(RES), s.W, s.H, out.ctypes.data_as(P))
        return out.reshape(s.H, s.W)

    def space(s, width):
        """Куда нельзя поставить середину тела."""
        N = np.zeros((s.H, s.W), bool)
        for lo, hi, r in BANDS: N |= edt(s.raster(lo, hi) < 0) * RES < r * width
        for t in json.load(open(ROOT / "scenes/levels/forest/forest_layout.json")):         # у дерева твёрд только ствол
            k = KINDS.index(t["type"]) * 2 + int(t["variant"])
            if t["type"] == "spruce" and t["variant"] >= 2: k = 14 + int(t["variant"])
            if not RADII[k]: continue
            R = RADII[k] * t["scale"] + .20 * width; x, z = t["cell"][0] + .5, t["cell"][1] + .5
            x0, z0, x1, z1 = max(0, int((x - R) / RES)), max(0, int((z - R) / RES)), int((x + R) / RES) + 2, int((z + R) / RES) + 2
            q = N[z0:z1, x0:x1]; v, u = np.mgrid[z0:z0 + q.shape[0], x0:x0 + q.shape[1]]; q |= ((u + .5) * RES - x) ** 2 + ((v + .5) * RES - z) ** 2 < R * R
        return N


class Lattice:
    """Сетка шагов по 8 направлениям без срезания углов, как AStarGrid2D в игре."""
    def __init__(s, scene, walk, side, start, floor=frozenset()):
        s.N, s.D, s.side, s.floor, s.walk = scene.N, scene.D, side, floor, set(walk)
        s.E = []; s.seen = {start}; q = [start]
        while q:
            x, y = q.pop()
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    n = (x + dx, y + dy)
                    if n == (x, y) or n not in s.walk or (dx and dy and ((x + dx, y) not in s.walk or (x, y + dy) not in s.walk)): continue
                    if (x, y) < n: s.E.append(((x, y), n))
                    if n not in s.seen: s.seen.add(n); q.append(n)
        s.nb = collections.defaultdict(list); s.at = {}; s.via = {}; s.none = set()
        for a, b in s.E: s.nb[a].append(b); s.nb[b].append(a)

    def mid(s, c): return np.array(((c[0] + .5) * s.side, (c[1] + .5) * s.side))
    def p(s, c): return s.at.get(c, s.mid(c))
    def ix(s, q): i = np.clip((q / RES).astype(int), 0, (s.N.shape[1] - 1, s.N.shape[0] - 1)); return i[..., 1], i[..., 0]
    def free(s, q): return ~s.N[s.ix(q)]

    def line(s, a, b):
        a = np.atleast_2d(a); t = np.linspace(0, 1, max(2, int(np.max(np.linalg.norm(b - a, axis=-1)) / .03) + 1))[:, None]
        return s.free(a[:, None] * (1 - t) + b * t).all(1)

    def solve(s, reach=.62, far=1.25, movable=None):
        """Место на каждой задетой клетке. movable — где можно сдвигать; None — везде."""
        s.bad = {c for a, b in s.E if not s.line(s.mid(a), s.mid(b))[0] for c in (a, b)}
        g = np.arange(-far, far + .01, .06); G = np.array([(x, y) for x in g for y in g if x * x + y * y <= far * far]); G = G[np.argsort((G ** 2).sum(1))]
        near = (G ** 2).sum(1) <= reach * reach; wide = set(); order = sorted(c for c in s.bad if movable is None or c in movable)
        def spots(c): q = s.mid(c) + (G if c in wide else G[near]); return q[s.free(q)]
        for last in (0, 1):                                 # сперва — откуда видно больше соседей
            for c in order:
                if c in s.at: continue
                q = spots(c)
                if not len(q): wide.add(c); q = spots(c)
                if not len(q): continue
                seen = sum((s.line(q, s.p(n)).astype(int) for n in s.nb[c] if n in s.at or s.free(s.mid(n)[None])[0]), np.zeros(len(q), int))
                if last or seen.max() > 0: s.at[c] = q[(((q - s.mid(c)) ** 2).sum(1) - 1.5 * seen).argmin()]
        s.none = {c for c in s.bad if c not in s.at and not s.free(s.mid(c)[None])[0]}
        for _ in range(8):
            moved = 0
            for c in order:
                if c not in s.at: continue
                q = spots(c); cost = ((q - s.mid(c)) ** 2).sum(1) + np.clip(.08 - s.D[s.ix(q)], 0, 1) * 2.; hit = np.zeros(len(q), bool)
                for n in s.nb[c]:
                    if n in s.none: continue
                    ok = s.line(q, s.p(n)); hit |= ok
                    cost += np.where(ok, 0, .9) + np.clip(.55 * s.side - np.linalg.norm(q - s.p(n), axis=1), 0, 1) * 3.    # и не вплотную к соседу
                b = q[cost.argmin()]
                if np.linalg.norm(b - s.at[c]) > .01: moved += 1; s.at[c] = b
                if c not in wide and not hit.any(): wide.add(c); moved += 1
            if not moved: break
        return s

    def dead(s, detours):
        """Шаги, которые всё ещё идут сквозь предмет; обходы складывает в via."""
        out = []; s.via = {}
        for a, b in s.E:
            if a not in s.bad and b not in s.bad: continue
            if a in s.none or b in s.none: out.append((a, b)); continue
            if s.line(s.p(a), s.p(b))[0]: continue
            w = s.path(s.p(a), s.p(b), np.linalg.norm(s.mid(a) - s.mid(b)) * (2.6 if a in s.floor and b in s.floor else 1.75) + .35) if detours else None
            if w is None: out.append((a, b))
            else: s.via[(a, b)] = w
        return out

    def path(s, a, b, limit):
        A, B = (tuple((q / RES).astype(int)) for q in (a, b)); h = lambda u: np.hypot(u[0] - B[0], u[1] - B[1]); best = {A: 0.}; came = {}; q = [(h(A), A)]
        while q:
            f, u = heapq.heappop(q)
            if u == B: break
            if f > limit / RES: return None
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    v = (u[0] + dx, u[1] + dy)
                    if v == u or s.N[v[1], v[0]]: continue
                    g = best[u] + np.hypot(dx, dy)
                    if g < best.get(v, 1e9) - 1e-9: best[v] = g; came[v] = u; heapq.heappush(q, (g + h(v), v))
        else: return None
        P = [B]
        while P[-1] != A: P.append(came[P[-1]])
        P = [(np.array(u) + .5) * RES for u in P[::-1]]; P[0], P[-1] = a, b; out = []; i = 0
        while i < len(P) - 1:                               # натянуть нитку
            j = len(P) - 1
            while j > i + 1 and not s.line(P[i], P[j])[0]: j -= 1
            out.append(P[j]); i = j
        return out[:-1]


def world(scene, keep, floor):
    walk = {tuple(c) for c in scene.d["walk"]}; start = tuple(scene.d["noah"]); shut = set(); size = 0
    while True:
        L = Lattice(scene, walk, 1., start, floor).solve(); left = L.dead(True); size = size or len(L.seen)
        print(f"мир: клеток {len(L.seen)}, задето {len(L.bad)}, обходов {len(L.via)}, закрыто {len(shut)}, шагов сквозь предмет {len(left)}, отрезано {size - len(shut) - len(L.seen)}")
        if not left: return L, shut
        pick = set()
        while left:
            c = collections.Counter(q for e in left for q in e if q not in keep and q != start)
            if not c: sys.exit(f"нечего закрыть: {left}")
            k = max(c, key=lambda u: (c[u], bool(L.N[L.ix(L.mid(u))]), -len(L.nb[u]), u)); pick.add(k); left = [e for e in left if k not in e]
        shut |= pick; walk -= pick


def fight(scene, shut, rooms, reach, far):
    """Бойцы стоят ровно по клеткам; сдвиг — только в палатках и у входа, остальное закрывается."""
    S = FIGHT; walk = {tuple(c) for c in scene.d["walk"]} - shut; of = lambda c: (int((c[0] + .5) * S), int((c[1] + .5) * S))
    room = {tuple(c): k for k, v in rooms.items() for c in v}; hall = {c for c in walk if any((c[0] + i, c[1] + j) in room for i in (-1, 0, 1) for j in (-1, 0, 1))}
    start = tuple(int((v + .5) / S) for v in scene.d["noah"]); every = Lattice(scene, [(x, y) for x in range(int(scene.d["size"][0] / S)) for y in range(int(scene.d["size"][1] / S)) if of((x, y)) in walk], S, start)
    free = {c for c in every.seen if every.free(every.mid(c)[None])[0]}; tent = {c for c in every.seen if of(c) in hall}; walk = free | tent
    def inside(ws, dead):
        dead = dead | {(b, a) for a, b in dead}; seen = {start}; q = [start]
        while q:
            x, y = q.pop()
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    n = (x + dx, y + dy)
                    if n in seen or n not in ws or (dx and dy and ((x + dx, y) not in ws or (x, y + dy) not in ws)) or ((x, y), n) in dead: continue
                    seen.add(n); q.append(n)
        return collections.Counter(room[of(c)] for c in seen if of(c) in room)
    while True:
        F = Lattice(scene, walk, S, start).solve(reach, far, tent); dead = F.dead(False); now = inside(walk, set(dead))
        print(f"бой: клеток {len(F.seen)}, шагов сквозь предмет {len(dead)}")
        if not dead: break
        out = [e for e in dead if not (e[0] in tent or e[1] in tent)]; left = out or dead; pick = set()
        while left and (out or len(pick) < 3):              # в палатках — понемногу и не отрезая вход
            c = collections.Counter(q for e in left for q in e)
            for k in sorted(c, key=lambda u: (-c[u], u in free, u in tent, len(F.nb[u]), u)):
                if out: break
                after = inside(walk - pick - {k}, set(dead))
                if all(after[r] >= min(now[r], max(3, .45 * now[r])) for r in rooms): break
            else: print("  вход не освободить:", left); return None
            pick.add(k); left = [e for e in left if k not in e]
        walk -= pick
    now = inside(walk, set()); print("бой в палатках:", dict(now)); cut = [r for r in rooms if now[r] < 3]
    if cut: print("  отрезаны:", cut); return None
    return F, set(every.seen) - F.seen


if __name__ == "__main__":
    scene = Scene(Path(sys.argv[1])); rooms = scene.d["rooms"]; floor = {tuple(c) for v in rooms.values() for c in v}; keep = set(floor)
    for f in glob.glob(str(ROOT / "data/*/map.json")):      # места людей во всех арках этого лагеря
        if not json.load(open(f)).get("painted_camp"): continue
        z = json.load(open(Path(f).parent / "zones.json")); keep |= {tuple(c) for v in z.get("zones", z).values() if isinstance(v, dict) for c in v.get("spots", [])}
    L, shut = world(scene, keep, floor); r = lambda v: round(float(v), 2)
    for reach, far in ((.55, .95), (.60, 1.1), (.50, .80), (.70, 1.2), (.45, .95)):     # вход узкий: запас сдвига подбирается
        print(f"бой: сдвиг до {reach} м, у стен до {far} м"); got = fight(scene, shut, rooms, reach, far)
        if got: break
    else: sys.exit("в бою палатку не открыть: отодвинуть предмет от входа")
    F, closed = got
    rows = {"soft": [SOFT.pattern], "closed": sorted(shut), "stand": [(*c, r(p[0]), r(p[1])) for c, p in sorted(L.at.items()) if np.abs(p - L.mid(c)).max() > .015],
            "round": [(*a, *b, *(r(v) for q in w for v in q)) for (a, b), w in sorted(L.via.items())],
            "fight_closed": sorted(closed), "fight_stand": [(*c, r(p[0]), r(p[1])) for c, p in sorted(F.at.items()) if np.abs(p - F.mid(c)).max() > .015]}
    note = "Где стоят ноги у предметов лагеря (#722). Считает tools/footing, руками не править. closed — закрытые клетки мира; stand — клетка и точка в метрах; round — шаг между клетками и точки обхода; fight_* — то же для клеток боя 0,75 м; soft — чему люди не уступают (для теста)."
    with open(ROOT / "data/camp_footing.json", "w") as f:
        f.write("{\n\t\"_note\": " + json.dumps(note, ensure_ascii=False) + "".join(f",\n\t\"{k}\": [\n\t\t" + ",\n\t\t".join(json.dumps(x, separators=(",", ":")) for x in v) + "\n\t]" for k, v in rows.items()) + "\n}\n")
    print({k: len(v) for k, v in rows.items()})
