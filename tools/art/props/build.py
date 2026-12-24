"""Сборка предметов лагеря в Blender: python3 tools/art/props/build.py  (нужен модуль bpy 5.3).

Бочка с вином, бочка с водой с ведром, котёл на углях. Метры, начало у земли, верх +Z (glTF сам
переводит в +Y). Узел Fill — содержимое: в игре скрывается, когда предмет пуст.
Рисунок и тени — в текстуре, контур — вывернутая оболочка (материал ink).
"""
import math, random, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import bpy
from mathutils import Matrix, Vector
from PIL import Image, ImageDraw
import ink_texture as T

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "assets/props"
TMP = Path("/tmp/props"); TMP.mkdir(exist_ok=True)
SIZE = 1024
TAU = math.tau


class Sheet:
    """Лист 1024: участки в пикселях сверху вниз, uv — в долях."""
    def __init__(self, name):
        self.name, self.im, self.box = name, Image.new("RGB", (SIZE, SIZE), T.INK), {}

    def put(self, key, im, xy):
        self.im.paste(im, xy)
        self.box[key] = (*xy, *im.size)

    def uv(self, key, u, v):
        x, y, w, h = self.box[key]
        return ((x+1.5+u*(w-3))/SIZE, 1-(y+1.5+(1-v)*(h-3))/SIZE)


class Model:
    def __init__(self, sheet):
        self.sheet, self.parts = sheet, {}

    def part(self, name):
        return self.parts.setdefault(name, {"v": [], "f": [], "uv": [], "ink": []})

    def face(self, part, pts, uvs, ink=True):
        p = self.part(part)
        n = len(p["v"])
        p["v"] += [tuple(q) for q in pts]
        p["f"].append(tuple(range(n, n+len(pts))))
        p["uv"].append(uvs)
        p["ink"].append(ink)

    def lathe(self, part, key, prof, n=36, u0=0., u1=1., inward=False, ink=True, wave=None, m=None, vs=None, turns=1):
        """prof — [(r, z)] снизу вверх; v идёт по высоте участка листа."""
        m = m or Matrix()
        L = [0.]
        for a, b in zip(prof, prof[1:]):
            L.append(L[-1]+math.dist(a, b))
        vs = vs or [q/L[-1] for q in L]
        def pt(i, j):
            r, z = prof[j]
            a = TAU*i/n
            if wave:
                r, z = wave(a, r, z, j)
            return m @ Vector((r*math.cos(a), r*math.sin(a), z))
        for i in range(n):
            for j in range(len(prof)-1):
                ua = u0+(u1-u0)*((i*turns/n) % 1.)
                ub = ua+(u1-u0)*turns/n
                q = [(i, j, ua), (i+1, j, ub), (i+1, j+1, ub), (i, j+1, ua)]
                if inward:
                    q.reverse()
                self.face(part, [pt(a, b) for a, b, _ in q], [self.sheet.uv(key, u, vs[b]) for _, b, u in q], ink)

    def disc(self, part, key, r, z, n=36, m=None, ink=False, wave=0.):
        m = m or Matrix()
        ring = [(math.cos(TAU*i/n), math.sin(TAU*i/n)) for i in range(n)]
        for i in range(n):
            a, b = ring[i], ring[(i+1) % n]
            za, zb = z+wave*math.sin(5*TAU*i/n), z+wave*math.sin(5*TAU*((i+1) % n)/n)
            self.face(part, [m@Vector((0, 0, z)), m@Vector((a[0]*r, a[1]*r, za)), m@Vector((b[0]*r, b[1]*r, zb))],
                      [self.sheet.uv(key, .5, .5)]+[self.sheet.uv(key, .5+.5*q[0], .5+.5*q[1]) for q in (a, b)], ink)

    def rod(self, part, key, a, b, ra, rb=None, n=8, cap=True):
        a, b = Vector(a), Vector(b)
        rb = ra if rb is None else rb
        m = Matrix.Translation(a) @ (b-a).to_track_quat("Z", "Y").to_matrix().to_4x4()
        L = (b-a).length
        prof = [(ra, 0), (rb, L)]
        self.lathe(part, key, prof, n, m=m)
        if cap:
            self.disc(part, key, rb, L, n, m, ink=True)

    def tube(self, part, key, pts, r, n=7):
        for a, b in zip(pts, pts[1:]):
            self.rod(part, key, a, b, r, n=n, cap=False)

    def lump(self, part, key, m, seed, flat=.5, n=10, rough=.12):
        """Кусок: неровный полушар-оковалок."""
        q = random.Random(seed)
        ph = [q.uniform(0, 6) for _ in range(3)]
        def f(a, r, z, j):
            k = 1+rough*(math.sin(2*a+ph[0])+.6*math.sin(3*a+ph[1]))+.05*math.sin(5*a+ph[2])
            return r*k, z
        prof = [(1., -flat), (1.02, 0.), (.9, flat*.55), (.55, flat*.93), (.0001, flat)]
        self.lathe(part, key, prof, n, wave=f, m=m)

    def export(self, line=.0075):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        png = OUT / f"{self.sheet.name}.png"
        self.sheet.im.save(png)
        mats = {}
        for name in ("paint", "ink"):
            mat = bpy.data.materials.new(name)
            mat.use_nodes = True
            mat.use_backface_culling = True
            b = next(x for x in mat.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
            b.inputs["Roughness"].default_value = 1.
            if name == "ink":
                b.inputs["Base Color"].default_value = (.006, .004, .003, 1)
            mats[name] = mat
        for name, p in self.parts.items():
            me = bpy.data.meshes.new(name)
            me.from_pydata(p["v"], [], p["f"])
            layer = me.uv_layers.new(name="UVMap")
            i = 0
            for uvs in p["uv"]:
                for uv in uvs:
                    layer.data[i].uv = uv
                    i += 1
            flag = me.attributes.new("outline", "BOOLEAN", "FACE")
            for i, on in enumerate(p["ink"]):
                flag.data[i].value = on
            ob = bpy.data.objects.new(name, me)
            bpy.context.collection.objects.link(ob)
            me.materials.append(mats["paint"])
            me.materials.append(mats["ink"])
            import bmesh
            bm = bmesh.new(); bm.from_mesh(me)
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0004)
            bmesh.ops.dissolve_degenerate(bm, dist=.00005, edges=bm.edges)
            for f in bm.faces: f.smooth = True
            for e in bm.edges:
                if len(e.link_faces) == 2 and e.calc_face_angle(0) > .7: e.smooth = False
            bm.normal_update()
            lay = bm.faces.layers.bool["outline"]
            src = [f for f in bm.faces if f[lay]]
            dup = bmesh.ops.duplicate(bm, geom=src)["geom"]
            for v in [g for g in dup if isinstance(g, bmesh.types.BMVert)]:
                v.co += v.normal*line
            df = [g for g in dup if isinstance(g, bmesh.types.BMFace)]
            for f in df: f.material_index = 1
            bmesh.ops.reverse_faces(bm, faces=df)
            bm.to_mesh(me); bm.free()
        path = OUT / f"{self.sheet.name}.glb"
        bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=True, export_materials="EXPORT")
        tris = sum(len(p.vertices)-2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
        print(path.name, "треугольников", tris, "байт", path.stat().st_size)


def interp(prof, z):
    for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
        if z0 <= z <= z1:
            return r0+(r1-r0)*(z-z0)/(z1-z0)
    return prof[-1][0]


def vessel(mo, body, keys, prof, hoops, wall, level, n=36, m=None, uneven=.008, hoop_h=.05, staves=18, floor=.04, rivets=1):
    """Открытая бочка или ведро: клёпки, торцы, нутро, обручи."""
    m = m or Matrix()
    q = random.Random(n*7+len(hoops))
    drop = [q.uniform(-uneven, uneven) for _ in range(staves)]
    top = prof[-1][1]
    def lip(a, r, z, j):
        k = drop[int(a/TAU*staves+1e-6) % staves]
        return r+k*.35, z+(k if z > top-.002 else 0)
    out, end, ins, hoop = keys
    mo.lathe(body, out, prof, n, wave=lip, m=m)
    rt = prof[-1][0]
    mo.lathe(body, end, [(rt, top), (rt-wall, top)], n, wave=lip, m=m)
    inner = [(max(.01, interp(prof, z)-wall), z) for z in [floor]+[z for _, z in prof[1:-1] if z > floor+.02]+[top]]
    mo.lathe(body, ins, inner, n, inward=True, ink=False, wave=lip, m=m)
    mo.disc(body, ins, inner[0][0]+.004, floor, n, m)
    for z in hoops:
        a, b = interp(prof, z-hoop_h/2), interp(prof, z+hoop_h/2)
        t = .007
        mo.lathe(body, hoop, [(a-.004, z-hoop_h/2), (a+t, z-hoop_h/2), (b+t, z+hoop_h/2), (b-.004, z+hoop_h/2)], n, m=m,
                 vs=[0., .02, .98, 1.])


def bilge(r, R, h, n=8):
    return [(r+(R-r)*math.sin(math.pi*i/n), h*i/n) for i in range(n+1)]


def ladle(mo, part, key, at, lean, length, bowl):
    at, d = Vector(at), Vector(lean).normalized()
    mo.rod(part, key, at-d*.01, at+d*length, .019, .015)
    mo.lathe(part, key, [(bowl*.8, -.03), (bowl, .0), (bowl, .022), (bowl*.78, .022)], 16, m=Matrix.Translation(at))
    mo.disc(part, key, bowl*.8, .012, 16, m=Matrix.Translation(at))


def wine():
    s = Sheet("wine_cask")
    hoops = [.07, .25, .68, .86]; H = .94
    im = T.staves((1024, 440), 18, (150, 100, 58), seed=4)
    for z in hoops:
        im = T.shade_row(im, 1-(z-.025)/H, .045, .72)
        im = T.shade_row(im, 1-(z+.025)/H, .018, .5, up=True)
    im = T.shade_row(im, .999, .10, .55, up=True)
    # Винные потёки от края.
    d = ImageDraw.Draw(im, "RGBA"); q = random.Random(8)
    for x in [70, 118, 142, 372, 400, 655, 668, 703, 905]:
        L = q.uniform(90, 270); w = q.uniform(8, 17)
        d.line([(x, 0), (x+q.uniform(-5, 5), L)], fill=(74, 12, 20, 205), width=int(w))
        d.ellipse((x-w*.7, L-w, x+w*.7, L+w*1.1), fill=(74, 12, 20, 225))
        d.line([(x-w*.55, 0), (x-w*.4, L)], fill=(24, 5, 8, 230), width=3)
    s.put("out", im, (0, 0))
    ins = T.staves((1024, 170), 18, (84, 40, 34), seed=9, light=.62)
    s.put("in", T.shade_row(ins, .999, .5, .75, up=True), (0, 440))
    end = T.staves((1024, 40), 18, (196, 146, 92), "pine", seed=12, light=1.1)
    s.put("end", end, (0, 610))
    s.put("hoop", T.iron((1024, 50), 14), (0, 650))
    s.put("wine", T.liquid(310, (66, 7, 17), (122, 20, 33), (214, 104, 98), 3), (0, 706))
    s.put("wood", T.staves((200, 200), 3, (168, 118, 72), "pine", seed=20), (320, 706))
    mo = Model(s)
    prof = bilge(.315, .395, H)
    vessel(mo, "Body", ("out", "end", "in", "hoop"), prof, hoops, .034, .8)
    mo.disc("Fill", "wine", .315, .845, 36)
    # Ковш зацеплен за край: черпак снаружи не мешает вину.
    ladle(mo, "Fill", "wood", (.09, .06, .855), (.60, .60, .62), .46, .07)
    mo.export()


def water():
    s = Sheet("water_butt")
    H = .66; hoops = [.09, .33, .56]
    im = T.staves((1024, 330), 20, (128, 112, 92), gray=.38, seed=6, light=.92)
    for z in hoops:
        im = T.shade_row(im, 1-(z-.022)/H, .05, .7)
    # Мокрый тёмный низ и зелень у земли.
    im = T.shade_row(im, .999, .25, .62, up=True)
    d = ImageDraw.Draw(im, "RGBA"); q = random.Random(5)
    for _ in range(130):
        x, y = q.uniform(0, 1024), 330-abs(q.gauss(0, 38)); r = q.uniform(3, 11)
        d.ellipse((x-r, y-r*.6, x+r, y+r*.6), fill=(70, 82, 44, 170))
    for x in range(20, 1024, 74):  # стёкшая вода
        L = q.uniform(50, 190)
        d.line([(x+q.uniform(-20, 20), 0), (x+q.uniform(-6, 6), L)], fill=(38, 36, 34, 150), width=int(q.uniform(8, 22)))
    s.put("out", im, (0, 0))
    ins = T.staves((1024, 150), 20, (74, 76, 72), gray=.4, seed=15, light=.6)
    s.put("in", T.shade_row(ins, .999, .5, .7, up=True), (0, 330))
    s.put("end", T.staves((1024, 40), 20, (172, 154, 128), gray=.3, seed=22, light=1.05), (0, 480))
    s.put("hoop", T.iron((1024, 48), 12, 7, (84, 80, 78)), (0, 520))
    s.put("water", T.liquid(400, (22, 36, 44), (66, 94, 104), (198, 216, 214), 8, 6), (0, 572))
    pail = T.staves((560, 200), 12, (150, 112, 72), "pine", seed=31)
    for z in (.2, .78):
        pail = T.shade_row(pail, 1-z+.08, .07, .65)
    s.put("pail", pail, (404, 572))
    s.put("pail_in", T.shade_row(T.staves((560, 90), 12, (90, 70, 50), seed=33, light=.6), .999, .5, .7, up=True), (404, 772))
    s.put("pail_end", T.staves((560, 26), 12, (190, 150, 102), "pine", seed=35), (404, 862))
    s.put("rope", T.swatch((120, 100), (176, 142, 88), 3), (404, 892))
    mo = Model(s)
    prof = [(.405, 0), (.425, H*.35), (.445, H*.7), (.46, H)]
    vessel(mo, "Body", ("out", "end", "in", "hoop"), prof, hoops, .034, .8, n=40, staves=20, hoop_h=.044)
    mo.disc("Fill", "water", .425, .575, 40)
    # Ведро рядом, чуть наклонено к стенке.
    at = Matrix.Translation((.40, -.47, 0)) @ Matrix.Rotation(.5, 4, "Z")
    vessel(mo, "Body", ("pail", "pail_end", "pail_in", "hoop"), [(.115, 0), (.135, .13), (.152, .26)], [.055, .205], .018, .8,
           n=24, m=at, uneven=.003, hoop_h=.026, staves=12, floor=.02)
    arc = [at @ Vector((.156*math.cos(t), .10*math.sin(t), .235+.05*math.sin(t))) for t in [math.pi*i/12 for i in range(13)]]
    mo.tube("Body", "rope", arc, .010)
    mo.export()


def cauldron():
    s = Sheet("stew_cauldron")
    pot = T.iron((1024, 380), 0, 11, (66, 60, 56))
    pot = T.shade_row(pot, .999, .32, .85, up=True)
    pot = T.shade_row(pot, .13, .07, .7)
    d = ImageDraw.Draw(pot, "RGBA"); q = random.Random(4)
    for _ in range(420):  # копоть и штрих по чугуну
        x, y = q.uniform(0, 1024), q.uniform(40, 380)
        d.line([(x, y), (x+q.uniform(-7, 7), y+q.uniform(12, 44))], fill=(12, 8, 6, 210), width=q.choice([2, 3]))
    for x in [180, 214, 610, 860]:  # убежавшее варево
        L = q.uniform(70, 170)
        d.line([(x, 24), (x+q.uniform(-6, 6), L)], fill=(140, 82, 36, 235), width=15)
        d.line([(x-8, 24), (x-7, L)], fill=T.INK+(255,), width=3)
    s.put("pot", pot, (0, 0))
    s.put("rim", T.iron((1024, 40), 0, 13, (112, 102, 92)), (0, 380))
    s.put("in", T.shade_row(T.iron((1024, 120), 0, 14, (48, 42, 38)), .999, .5, .7, up=True), (0, 420))
    s.put("stew", T.stew(450), (0, 544))
    cell = lambda i: (456+(i % 4)*138, 544+(i//4)*138)
    for i, (key, c, sp) in enumerate([("meat", (128, 66, 44), [(182, 116, 82)]), ("turnip", (222, 204, 170), [(150, 92, 116)]),
            ("onion", (206, 148, 72), None), ("carrot", (190, 98, 34), None), ("stone", (134, 122, 108), None),
            ("char", (34, 26, 22), None), ("ember", (190, 48, 14), [(240, 128, 40), (46, 20, 14)]), ("wood", (164, 114, 68), None)]):
        s.put(key, T.swatch((134, 134), c, 40+i, spots=sp), cell(i))
    s.put("stone", T.stone((134, 134)), cell(4))
    s.put("ash", T.swatch((134, 134), (58, 50, 44), 60, spots=[(24, 18, 15), (120, 108, 94)]), cell(8))
    mo = Model(s)
    R = .385
    prof = [(.10, .20), (.24, .225), (.335, .30), (R, .42), (.375, .53), (.335, .61), (.36, .655)]
    n = 36
    mo.lathe("Body", "pot", prof, n)
    mo.disc("Body", "pot", .10, .20, n)
    mo.lathe("Body", "rim", [(.36, .652), (.392, .665), (.392, .69), (.335, .69), (.325, .655)], n)
    mo.lathe("Body", "in", [(.20, .28), (.31, .40), (.325, .655)], n, inward=True, ink=False)
    mo.disc("Body", "in", .20, .28, n)
    for i in range(3):  # ножки
        a = TAU*i/3+.5
        d2 = Vector((math.cos(a), math.sin(a), 0))
        mo.rod("Body", "rim", d2*.27+Vector((0, 0, .27)), d2*.345, .036, .022)
    for side in (0, math.pi):  # ушки
        a = side+.3
        c = Vector((math.cos(a), math.sin(a), 0)); t = Vector((-math.sin(a), math.cos(a), 0))
        mo.tube("Body", "rim", [c*.385+t*.075*k+Vector((0, 0, .60))+(c*.06+Vector((0, 0, .02)))*(1-abs(k)) for k in (-1, -.5, 0, .5, 1)], .014)
    # Кольцо камней, зола, угли и поленья.
    mo.disc("Hearth", "ash", .50, .012, 28, wave=.004)
    q = random.Random(21)
    for i in range(11):
        a = TAU*i/11+q.uniform(-.06, .06); r = q.uniform(.075, .135)
        m = Matrix.Translation((.515*math.cos(a), .515*math.sin(a), r*.35)) @ Matrix.Rotation(a+q.uniform(-.4, .4), 4, "Z") @ Matrix.Diagonal((r*q.uniform(.75, 1.), r*q.uniform(.95, 1.3), r*q.uniform(.75, 1.05), 1))
        mo.lump("Hearth", "stone", m, i, .8, 8, .17)
    for i in range(5):
        a = TAU*i/5+.9
        mo.rod("Hearth", "char", (.44*math.cos(a), .44*math.sin(a), .05), (.08*math.cos(a+.3), .08*math.sin(a+.3), .11), .038, .03)
    for i in range(64):
        a, r = q.uniform(0, TAU), .37*math.sqrt(q.random())
        k = q.uniform(.018, .034)
        hot = i % 3 > 0
        mo.lump("Ember" if hot else "Hearth", "ember" if hot else "char", Matrix.Translation((r*math.cos(a), r*math.sin(a), .04)) @ Matrix.Diagonal((k, k, k, 1)), i, .8, 7)
    # Рагу: гуща и куски, каждый наполовину утоплен.
    mo.disc("Fill", "stew", .334, .628, n)
    placed = []
    kinds = [("meat", .062, .6)]*5+[("turnip", .052, .45)]*5+[("carrot", .034, .45)]*5+[("onion", .043, .5)]*3
    for i, (key, r, flat) in enumerate(kinds):
        for _ in range(400):
            a, d3 = q.uniform(0, TAU), .265*math.sqrt(q.random())
            p = (d3*math.cos(a), d3*math.sin(a))
            if math.dist(p, (.09, .07)) > .115 and all(math.dist(p, o[:2]) > (r+o[2])*1.06 for o in placed):
                break
        else:
            continue
        placed.append((*p, r))
        m = Matrix.Translation((*p, .632)) @ Matrix.Rotation(q.uniform(0, 6), 4, "Z") @ Matrix.Rotation(q.uniform(-.2, .2), 4, "X") @ Matrix.Diagonal((r*q.uniform(.95, 1.35), r*.9, r*1.0, 1))
        mo.lump("Fill", key, m, 50+i, flat, 9 if key == "meat" else 12, .13 if key == "meat" else .03)
    ladle(mo, "Fill", "wood", (.06, .04, .655), (.60, .60, .66), .60, .058)
    mo.export()


OUT.mkdir(exist_ok=True)
if __name__ != "__main__":
    sys.argv = sys.argv[:1] + ["none"]
for name in [a for a in sys.argv[1:] if a != "none"] or ([] if "none" in sys.argv else ["wine", "water", "cauldron"]):
    {"wine": wine, "water": water, "cauldron": cauldron}[name]()
