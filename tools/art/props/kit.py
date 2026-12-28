"""Набор мелких предметов лагеря: python3 tools/art/props/kit.py -> assets/props/camp_kit.glb и .png.

Каждый объект GLB — отдельная вещь (имя узла), начало у опоры: дно, ножки или рукоять (у инструментов
рука держит начало координат, рабочий конец смотрит вниз по −Z Blender).
"""
import math, random, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
sys.argv = [sys.argv[0], "none"]
import build as B
import ink_texture as T
from build import Model, Sheet, vessel, bilge, TAU
from mathutils import Matrix, Vector
from PIL import Image, ImageDraw

B.SIZE = 2048
s = Sheet("camp_kit")
s.im = Image.new("RGB", (2048, 2048), T.INK)
_pen = [0, 0, 0]
ROW = [2048]


def put(key, im):
    """Укладка листа полками."""
    w, h = im.size
    if _pen[0]+w > ROW[0]:
        _pen[0], _pen[1], _pen[2] = 0, _pen[1]+_pen[2]+4, 0
    s.put(key, im, (_pen[0], _pen[1]))
    _pen[0] += w+4
    _pen[2] = max(_pen[2], h)


def leafy(c, seed):
    im = T.swatch((128, 128), c, seed)
    d = ImageDraw.Draw(im)
    d.line([(64, 0), (64, 128)], fill=T.INK, width=5)
    for y in range(8, 128, 17):
        d.line([(64, y+14), (6, y)], fill=T.INK, width=2); d.line([(64, y+14), (122, y)], fill=T.INK, width=2)
    return im


def rings(n, c, seed):
    im = T.swatch((n, n), c, seed, hatch=False)
    d = ImageDraw.Draw(im); q = random.Random(seed)
    for r in range(8, n//2, 11):
        d.ellipse((n/2-r, n/2-r, n/2+r, n/2+r), outline=(74, 48, 28), width=q.choice([2, 3]))
    for _ in range(6):
        a = q.uniform(0, 6.28); d.line([(n/2, n/2), (n/2+n*.48*math.cos(a), n/2+n*.48*math.sin(a))], fill=T.INK, width=3)
    d.ellipse((2, 2, n-3, n-3), outline=T.INK, width=6)
    return im


def cloth(size, c, seed, stain=None):
    im = T.swatch(size, c, seed)
    d = ImageDraw.Draw(im, "RGBA"); q = random.Random(seed)
    for x in range(0, size[0], 7): d.line([(x, 0), (x, size[1])], fill=(20, 14, 10, 34), width=1)
    for y in range(0, size[1], 7): d.line([(0, y), (size[0], y)], fill=(20, 14, 10, 34), width=1)
    if stain:
        for _ in range(9):
            x, y, r = q.uniform(20, size[0]-20), q.uniform(20, size[1]-20), q.uniform(8, 34)
            d.ellipse((x-r, y-r*.7, x+r, y+r*.7), fill=stain)
    d.rectangle((1, 1, size[0]-2, size[1]-2), outline=T.INK+(255,), width=4)
    return im


def clay(size, c, seed):
    im = T.swatch(size, c, seed)
    d = ImageDraw.Draw(im, "RGBA")
    for y in range(6, size[1], 13): d.line([(0, y), (size[0], y+2)], fill=(24, 14, 9, 95), width=2)
    return T.shade_row(T.shade_row(im, .999, .22, .6, up=True), .0, .1, .55)


def paper(size, seed):
    im = T.swatch(size, (206, 180, 132), seed, hatch=False)
    d = ImageDraw.Draw(im); q = random.Random(seed)
    for y in range(16, size[1]-12, 13):
        x = 14
        while x < size[0]-20:
            w = q.uniform(8, 26); d.line([(x, y), (x+w, y+q.uniform(-1, 1))], fill=(58, 38, 26), width=3); x += w+7
    d.rectangle((1, 1, size[0]-2, size[1]-2), outline=T.INK, width=4)
    return im


OAK, PALE, DARK = (142, 96, 58), (188, 142, 92), (92, 60, 38)
put("plank", T.staves((512, 200), 3, OAK, "pine", seed=61))
put("plank2", T.staves((512, 200), 4, PALE, "pine", seed=62))
put("board", T.staves((256, 200), 2, (196, 150, 98), "pine", seed=63))
put("beam", T.staves((256, 96), 1, OAK, seed=64))
put("pole", T.staves((128, 256), 2, (150, 108, 68), "pine", seed=65))
put("turned", T.shade_row(T.staves((512, 100), 1, (150, 100, 58), "pine", seed=66), .999, .3, .5, up=True))
put("turned_in", T.shade_row(T.staves((512, 100), 1, (120, 78, 46), "pine", seed=67, light=.75), .999, .5, .6, up=True))
put("mug", T.shade_row(T.staves((512, 128), 10, (156, 108, 66), "pine", seed=68), .999, .2, .5, up=True))
put("pail", T.shade_row(T.staves((560, 180), 12, (150, 112, 72), "pine", seed=31), .76, .07, .6))
put("pail_in", T.shade_row(T.staves((512, 90), 12, (90, 70, 50), seed=33, light=.6), .999, .5, .7, up=True))
put("end", T.staves((512, 28), 12, (196, 150, 98), "pine", seed=35))
put("hoop", T.iron((512, 36), 9, 71))
put("iron", T.iron((256, 128), 0, 72))
put("steel", T.iron((256, 96), 0, 73, (150, 144, 134)))
put("pot", T.shade_row(T.iron((512, 180), 0, 74, (68, 61, 56)), .999, .4, .8, up=True))
put("pot_in", T.iron((256, 80), 0, 75, (46, 40, 36)))
put("bark", T.staves((512, 160), 7, (104, 78, 54), seed=76, light=.85))
put("rings", rings(220, (186, 142, 92), 77))
put("stew", T.stew(220, 78))
put("wine", T.liquid(180, (66, 7, 17), (122, 20, 33), (214, 104, 98), 79))
put("water", T.liquid(220, (22, 36, 44), (66, 94, 104), (198, 216, 214), 80, 6))
put("clay", clay((512, 160), (158, 92, 58), 81))
put("clay2", clay((512, 160), (118, 78, 56), 82))
put("dark", T.swatch((64, 64), (28, 19, 15), 83, hatch=False))
put("stone", T.stone((256, 160)))
put("linen", cloth((256, 200), (196, 180, 150), 84))
put("bloody", cloth((256, 200), (186, 166, 136), 85, (96, 26, 20, 200)))
put("sack", cloth((256, 200), (142, 112, 74), 86))
put("plum", cloth((200, 200), (98, 58, 70), 87))
put("leather", T.swatch((256, 128), (104, 62, 38), 88))
put("rope", T.swatch((128, 100), (176, 142, 88), 89))
put("green", leafy((98, 112, 60), 90)); put("gray", leafy((128, 134, 104), 91)); put("gold", leafy((172, 132, 52), 92))
put("bread", T.swatch((160, 160), (176, 112, 54), 93, spots=[(222, 176, 112)]))
put("dough", T.swatch((160, 128), (214, 186, 140), 94, hatch=False))
put("carrot", T.swatch((128, 128), (190, 98, 34), 95)); put("turnip", T.swatch((128, 128), (222, 204, 170), 96, spots=[(150, 92, 116)]))
put("coin", T.swatch((96, 96), (188, 152, 74), 97, hatch=False)); put("paper", paper((200, 200), 98))
put("bone", T.swatch((96, 96), (222, 206, 172), 99, hatch=False)); put("glass", T.swatch((128, 160), (74, 98, 80), 100))
put("red", T.swatch((96, 96), (142, 42, 34), 101)); put("fire", T.swatch((96, 96), (240, 150, 48), 102, hatch=False))
put("char", T.swatch((96, 96), (40, 31, 26), 103))
assert _pen[1]+_pen[2] <= 2048, _pen
print("лист занят до", _pen[1]+_pen[2])

mo = Model(s)
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def at(x=0, y=0, z=0, rz=0, rx=0, ry=0, k=(1, 1, 1)):
    return (Matrix.Translation((x, y, z)) @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(rx, 4, "X")
            @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Diagonal((*k, 1)))


def box(part, key, size, m=None, end=None):
    """Брус: центр в начале, волокно вдоль X."""
    m = m or Matrix()
    a, b, c = (q/2 for q in size)
    P = lambda x, y, z: m @ Vector((x*a, y*b, z*c))
    U = [s.uv(key, *q) for q in ((0, 0), (0, 1), (1, 1), (1, 0))]
    V = [s.uv(end or key, *q) for q in ((0, .3), (.2, .3), (.2, .7), (0, .7))]
    W = [s.uv(key, *q) for q in ((0, 0), (1, 0), (1, .3), (0, .3))]
    mo.face(part, [P(-1, -1, 1), P(1, -1, 1), P(1, 1, 1), P(-1, 1, 1)], [U[0], U[1], U[2], U[3]] if size[1] > size[0] else [s.uv(key, *q) for q in ((0, 0), (0, 1), (1, 1), (1, 0))])
    mo.face(part, [P(-1, 1, -1), P(1, 1, -1), P(1, -1, -1), P(-1, -1, -1)], W)
    mo.face(part, [P(-1, -1, -1), P(1, -1, -1), P(1, -1, 1), P(-1, -1, 1)], W)
    mo.face(part, [P(1, 1, -1), P(-1, 1, -1), P(-1, 1, 1), P(1, 1, 1)], W)
    mo.face(part, [P(1, -1, -1), P(1, 1, -1), P(1, 1, 1), P(1, -1, 1)], V)
    mo.face(part, [P(-1, 1, -1), P(-1, -1, -1), P(-1, -1, 1), P(-1, 1, 1)], V)


def turned(part, out, ins, prof, wall, n=18, m=None, fill=None, level=.7):
    """Точёная или лепная посуда с нутром и, если надо, содержимым."""
    m = m or Matrix()
    mo.lathe(part, out, prof, n, m=m)
    mo.disc(part, out, prof[0][0], prof[0][1], n, m)
    r, h = prof[-1]
    mo.lathe(part, "end" if out in ("turned", "mug") else out, [(r, h), (r-wall, h)], n, m=m)
    z0 = prof[0][1]+wall
    inner = [(max(.004, B.interp(prof, z)-wall), z) for z in [z0]+[z for _, z in prof[1:-1] if z > z0+.004]+[h]]
    mo.lathe(part, ins, inner, n, inward=True, ink=False, m=m)
    mo.disc(part, ins, inner[0][0]+.002, z0, n, m)
    if fill:
        z = z0+(h-z0)*level
        mo.disc(part, fill, B.interp(prof, z)-wall*.8, z, n, m)


BOWL = [(.062, 0), (.098, .018), (.124, .048), (.136, .088)]
def bowl(part, m=None, fill="stew"):
    turned(part, "turned", "turned_in", BOWL, .013, 20, m, fill, .72)

def mug(part, m=None, fill="wine"):
    turned(part, "mug", "turned_in", [(.056, 0), (.060, .05), (.066, .11), (.070, .16)], .011, 16, m, fill, .8)
    m = m or Matrix()
    for z in (.03, .125):
        mo.lathe(part, "hoop", [(.058+z*.08, z-.009), (.063+z*.08, z-.009), (.063+z*.08, z+.009), (.058+z*.08, z+.009)], 16, m=m)
    mo.tube(part, "pole", [m@Vector((.066+.045*math.sin(t), 0, .035+.045*(1-math.cos(t)))) for t in [math.pi*i/6 for i in range(7)]], .009, 6)

def loaf(part, m, r=.1):
    """Булка на подносе: надрез крестом. Большой каравай — в food/food.py."""
    mo.lump(part, "bread", m @ at(k=(r*1.12, r*1.05, r*.95)), 3, .62, 14, .04)
    for a in (.4, .4+math.pi/2): mo.lump(part, "dough", m @ Matrix.Rotation(a, 4, "Z") @ at(0, 0, r*.52, k=(r*.72, r*.13, r*.46)), 5, .62, 10, .03)

def jug(part, m=None, fill="wine"):
    m = m or Matrix()
    turned(part, "clay", "dark", [(.062, 0), (.098, .06), (.108, .13), (.09, .20), (.052, .255), (.05, .29), (.062, .32)], .010, 18, m, fill, .82)
    mo.tube(part, "clay", [m@Vector((.055+.075*math.sin(t), 0, .30-.17*(t/math.pi))) for t in [math.pi*i/7 for i in range(8)]], .013, 6)

def jar(part, m, k=1., key="clay", lid=True):
    m = m @ at(k=(k, k, k))
    turned(part, key, "dark", [(.05, 0), (.083, .045), (.088, .10), (.066, .15), (.058, .165), (.066, .18)], .009, 16, m)
    if lid:
        mo.lathe(part, "linen", [(.074, .150), (.072, .182), (.05, .196), (.001, .200)], 16, m=m)
        mo.lathe(part, "rope", [(.073, .155), (.079, .16), (.073, .166)], 16, m=m)

def bunch(part, m, key, seed, n=15, L=.26):
    """Пучок трав головой вниз от точки подвеса."""
    q = random.Random(seed)
    for i in range(5):
        a = TAU*i/5
        mo.rod(part, "pole", m@Vector((.012*math.cos(a), .012*math.sin(a), .03)), m@Vector((.03*math.cos(a), .03*math.sin(a), -.12)), .006, n=5)
    mo.lathe(part, "rope", [(.017, -.035), (.026, -.03), (.026, -.012), (.017, -.006)], 9, m=m)
    for i in range(n):
        a, r = q.uniform(0, TAU), q.uniform(.02, .075)
        z = -q.uniform(.07, L-.05)
        lean = r*4.
        M = m @ Matrix.Translation((r*math.cos(a), r*math.sin(a), z)) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(math.pi-lean*.6, 4, "Y") @ at(k=(.024, .036, .075))
        mo.lathe(part, key, [(.001, -1), (.75, -.35), (1., .2), (.6, .75), (.001, 1.05)], 6, m=M)

def roll(part, m, r=.045, L=.14):
    mo.lathe(part, "linen", [(r, -L/2), (r*1.04, 0), (r, L/2)], 12, m=m@at(rx=math.pi/2))
    for e in (-1, 1):
        mo.disc(part, "rings", r, L/2, 12, m@at(rx=math.pi/2*(1 if e > 0 else -1)), ink=True)

def knife(part, m, L=.2, key="steel"):
    box(part, key, (L, .026, .006), m@at(L/2+.05, 0, .005))
    box(part, "beam", (.1, .022, .018), m@at(0, 0, .008))

def trestle(part, W, D, H, top="plank", legs="beam"):
    box(part, top, (W, D, .045), at(0, 0, H-.0225))
    for e in (-1, 1):
        x = e*(W/2-.14)
        for f in (-1, 1):
            mo.rod(part, legs, (x-.06*e, f*D*.44, 0), (x, f*D*.22, H-.045), .026, .026, 6)
        box(part, legs, (.05, D*.72, .045), at(x-.03*e, 0, H*.36))


# --- вещи, которые едят, пьют и носят
bowl("bowl"); bowl("bowl_empty", fill=None); mug("mug"); mug("mug_empty", fill=None); jug("wine_jug")
box("tray", "plank2", (.44, .30, .018), at(z=.012))
for f in (-1, 1):
    box("tray", "beam", (.46, .02, .04), at(0, f*.15, .026)); box("tray", "beam", (.02, .30, .04), at(f*.225, 0, .026))
bowl("tray", at(-.09, .01, .022)); loaf("tray", at(.12, -.03, .06, .5), .065); mug("tray", at(.135, .085, .022, k=(.72, .72, .72)))
for name, liquid in (("bucket", None), ("bucket_full", "water")):
    vessel(mo, name, ("pail", "end", "pail_in", "hoop"), [(.112, 0), (.130, .13), (.148, .25)], [.05, .2], .016, .8, n=24, uneven=.003, hoop_h=.024, staves=12, floor=.02)
    if liquid: mo.disc(name, liquid, .128, .205, 24)
    mo.tube(name, "rope", [Vector((.150*math.cos(t), 0, .235+.19*math.sin(t))) for t in [math.pi*i/12 for i in range(13)]], .009)
q = random.Random(12)
for i, (x, z) in enumerate([(-.09, .045), (0, .04), (.09, .045), (-.048, .115), (.045, .118), (0, .185)]):
    r = q.uniform(.036, .048); a = Vector((-.30+q.uniform(-.03, .03), x, z)); b = Vector((.30+q.uniform(-.03, .03), x+q.uniform(-.02, .02), z))
    mo.rod("firewood", "bark", a, b, r, r*.9, 9)
    mo.disc("firewood", "rings", r*.9, 0, 9, Matrix.Translation(b)@Matrix.Rotation(math.pi/2, 4, "Y")@at(z=.002), ink=True)
    mo.disc("firewood", "rings", r, 0, 9, Matrix.Translation(a)@Matrix.Rotation(-math.pi/2, 4, "Y")@at(z=.002), ink=True)
for x in (-.15, .15):
    mo.tube("firewood", "rope", [Vector((x, .145*math.cos(t), .095+.135*math.sin(t))) for t in [TAU*i/14 for i in range(15)]], .009)
mo.tube("firewood", "rope", [Vector((.15*math.cos(t), 0, .23+.13*math.sin(t))) for t in [math.pi*i/8 for i in range(9)]], .009)

def lantern(part, m=None, lit="fire"):
    m = m or Matrix()
    for z in (0, .20):
        mo.lathe(part, "iron", [(.001, z), (.085, z), (.085, z+.018), (.001, z+.018)], 12, m=m)
    mo.lathe(part, "iron", [(.09, .218), (.05, .265), (.018, .285), (.001, .287)], 12, m=m)
    for i in range(6):
        a = TAU*i/6
        mo.rod(part, "iron", m@Vector((.076*math.cos(a), .076*math.sin(a), .01)), m@Vector((.076*math.cos(a), .076*math.sin(a), .21)), .007, n=5)
    mo.rod(part, "bone", m@Vector((0, 0, .018)), m@Vector((0, 0, .09)), .018, n=8)
    if lit: mo.lathe(part, lit, [(.001, .085), (.02, .105), (.014, .14), (.001, .175)], 8, m=m)
    mo.tube(part, "iron", [m@Vector((.05*math.cos(t), 0, .28+.075*math.sin(t))) for t in [math.pi*i/8 for i in range(9)]], .006, 5)
lantern("lantern"); lantern("lantern_out", lit=None)

# --- мелочь карманов
flat = lambda rz=0: at(0, 0, .045, rz) @ Matrix.Rotation(math.pi/2, 4, "Y")
bunch("sleep_herbs", flat(.4)@at(z=.12), "gray", 5); bunch("laxative_herbs", flat(2.)@at(z=.12), "gold", 6); bunch("wound_herbs", flat(1.2)@at(z=.12), "green", 7)
mo.lump("coins", "leather", at(0, 0, .035, k=(.07, .062, .06)), 4, .7, 12, .08)
for i in range(9):
    a, r = q.uniform(0, TAU), q.uniform(.07, .13)
    mo.lathe("coins", "coin", [(.001, 0), (.019, 0), (.019, .006), (.001, .006)], 10, m=at(r*math.cos(a), r*math.sin(a), .002, 0, q.uniform(-.1, .1)))
box("file", "steel", (.20, .022, .010), at(.05, 0, .01)); mo.rod("file", "turned", (-.13, 0, .014), (-.045, 0, .012), .015, .011, 8)
for i, (x, y, r) in enumerate([(0, 0, .05), (.085, .03, .038), (.02, -.08, .034)]):
    mo.lump("stone", "stone", at(x, y, r*.5, i, k=(r*1.2, r, r*.9)), i, .7, 9, .14)
box("note", "paper", (.15, .19, .004), at(0, 0, .006, .3)); mo.lathe("note", "red", [(.001, .008), (.018, .008), (.016, .015), (.001, .016)], 10, m=at(.03, -.05, 0))
turned("smoke_pot", "clay2", "dark", [(.045, 0), (.075, .04), (.07, .09), (.04, .12), (.044, .135)], .009, 14); mo.tube("smoke_pot", "rope", [(0, 0, .12), (.02, 0, .17), (.06, .01, .18), (.09, .02, .15)], .008, 6)
def flask(part, key, cork="pole"):
    mo.lathe(part, key, [(.045, 0), (.052, .03), (.05, .09), (.02, .125), (.018, .16), (.024, .165)], 14); mo.disc(part, key, .045, 0, 14); mo.rod(part, cork, (0, 0, .158), (0, 0, .185), .017, .015, 8)
flask("oil", "clay2"); flask("vial", "glass"); flask("flask", "leather")
mo.lump("bundle", "plum", at(0, 0, .07, k=(.13, .11, .12)), 9, .6, 14, .09)
for a in (.5, 2.4, 3.9): mo.rod("bundle", "plum", (0, 0, .135), (.07*math.cos(a), .07*math.sin(a), .185), .022, .006, 6)
mo.lump("shoe", "leather", at(.05, 0, .04, k=(.09, .042, .05)), 2, .8, 12, .05); mo.lathe("shoe", "leather", [(.036, .01), (.044, .05), (.04, .10)], 12, m=at(-.04, 0, 0)); mo.disc("shoe", "dark", .036, .085, 12, at(-.04, 0, 0))

# --- рабочее место: стол высотой 1 м, в игре подгоняется по росту
trestle("table", .86, .46, 1.)
mo.lathe("spoon", "turned", [(.016, -.012), (.026, 0), (.030, .012)], 12, m=at(0, 0, -.01)); mo.disc("spoon", "turned_in", .024, .001, 12); mo.rod("spoon", "pole", (0, 0, .012), (0, 0, .18), .009, .008, 6)
turned("mortar", "stone", "stone", [(.062, 0), (.07, .02), (.092, .08), (.108, .125)], .02, 16); mo.disc("mortar", "green", .08, .078, 16)
mo.rod("pestle", "stone", (0, 0, -.09), (0, 0, .03), .026, .017, 9); mo.rod("pestle", "stone", (0, 0, .03), (0, 0, .11), .017, .022, 9)
box("board", "board", (.50, .30, .028), at(z=.014))
for i in range(6): mo.lathe("board", "carrot", [(.001, 0), (.024-.001*i, 0), (.024-.001*i, .014), (.001, .014)], 10, m=at(.02+i*.034, .02+.012*(i % 2), .028, 0, .15))
mo.lathe("board", "carrot", [(.024, 0), (.018, .09), (.004, .15)], 10, m=at(-.03, .02, .052) @ Matrix.Rotation(-math.pi/2, 4, "Y"))
mo.lump("board", "turnip", at(-.15, -.06, .06, k=(.05, .05, .055)), 1, .8, 12, .03); mo.lump("board", "turnip", at(-.19, .05, .056, k=(.042, .042, .05)), 2, .8, 12, .03)
box("cook_knife", "steel", (.006, .19, .062), at(0, -.115, -.035)); mo.rod("cook_knife", "beam", (0, -.03, -.01), (0, .10, 0), .015, .016, 8)
box("dough_board", "board", (.66, .41, .02), at(z=.01)); mo.lump("dough", "dough", at(k=(.147, .14, .1)), 3, .5, 16, .05)
jar("flour", Matrix(), .85, "clay2", False); mo.disc("flour", "dough", .056, .128, 16)
box("paper", "paper", (.40, .27, .004), at(0, 0, .004)); turned("inkwell", "clay2", "dark", [(.028, 0), (.034, .02), (.022, .045), (.024, .052)], .006, 10)
mo.rod("quill", "bone", (0, 0, -.11), (0, 0, .02), .004, .006, 5); mo.lathe("quill", "linen", [(.004, .01), (.022, .06), (.018, .14), (.001, .19)], 5, m=at(k=(.3, 1, 1)))
mo.lump("rag", "linen", at(k=(.09, .07, .03)), 6, .6, 12, .1)
for e in (-1, 1):
    box("book", "leather", (.16, .21, .012), at(e*.079, 0, .004, 0, 0, -e*.24)); box("book", "paper", (.148, .195, .02), at(e*.077, 0, .021, 0, 0, -e*.24))

def stool(part, H=.46, r=.19):
    mo.lathe(part, "beam", [(r-.01, H-.045), (r, H-.03), (r-.004, H)], 18); mo.disc(part, "rings", r-.004, H, 18, ink=True)
    for i in range(3):
        a = TAU*i/3+.4; mo.rod(part, "pole", (r*1.02*math.cos(a), r*1.02*math.sin(a), 0), (r*.5*math.cos(a), r*.5*math.sin(a), H-.04), .021, .024, 7)
stool("stool")

def small_pot(part, m=None, fill="stew", legs=True):
    m = m or Matrix()
    turned(part, "pot", "pot_in", [(.10, .02), (.19, .05), (.225, .13), (.215, .21), (.235, .245)], .015, 20, m, fill, .78)
    mo.tube(part, "iron", [m@Vector((.232*math.cos(t), .05, .235-.055*math.sin(t))) for t in [math.pi*i/10 for i in range(11)]], .009, 6)
small_pot("cook_pot")
for i in range(3):
    a = TAU*i/3+.3; mo.rod("pot_stand", "iron", (.24*math.cos(a), .24*math.sin(a), 0), (.17*math.cos(a), .17*math.sin(a), 1.), .018, .016, 7)
mo.lathe("pot_stand", "iron", [(.175, .97), (.195, .97), (.195, 1.), (.175, 1.)], 18)
mo.rod("stirrer", "pole", (0, 0, -.12), (0, 0, .62), .014, .017, 7); mo.lathe("stirrer", "turned", [(.022, 0), (.044, .02), (.05, .04), (.03, .075), (.012, .1)], 12, m=at(0, 0, .60))

# --- корыто, чурбак, котелки, столб фонаря
for f in (-1, 1): box("trough", "plank2", (.86, .03, .24), at(0, f*.2, .14, 0, -f*.18)); box("trough", "beam", (.035, .40, .22), at(f*.41, 0, .14))
box("trough", "beam", (.84, .36, .03), at(z=.035)); box("trough", "water", (.78, .36, .004), at(z=.19)); mo.lump("trough", "linen", at(.2, .02, .19, k=(.15, .11, .07)), 8, .5, 13, .16)
mo.lathe("trough", "linen", [(.03, 0), (.045, .10), (.03, .2)], 9, m=at(-.12, -.1, .2) @ Matrix.Rotation(1.35, 4, "Y"))
mo.lathe("stump", "bark", [(.29, 0), (.255, .08), (.245, .5), (.25, .56)], 22, wave=lambda a, r, z, j: (r*(1+.035*math.sin(5*a)+.02*math.sin(9*a)), z)); mo.disc("stump", "rings", .245, .56, 22, ink=True)
for i in range(4): a = TAU*i/4+.6; mo.rod("stump", "bark", (.22*math.cos(a), .22*math.sin(a), .10), (.40*math.cos(a), .40*math.sin(a), .0), .06, .02, 7)
for i in range(4): small_pot("pots_stacked", at(.012*(i % 2), 0, i*.105, i*1.3, k=(.95-.05*i,)*3), None)
for i in range(4): a = i*2.4; small_pot("pots_knocked", at(.40*math.cos(a), .40*math.sin(a), .11, a, 1.25 if i % 2 else .16, k=(.95-.05*i,)*3), None)
for name, out in (("lantern_post", False), ("lantern_post_out", True)):
    mo.rod(name, "pole", (0, 0, 0), (0, 0, 1.62), .05, .042, 9); mo.rod(name, "pole", (0, 0, 1.5), (.27, 0, 1.55), .026, .022, 7); mo.rod(name, "pole", (.02, 0, 1.28), (.2, 0, 1.53), .018, .018, 6)
    lantern(name, at(.24, 0, 1.17), None if out else "fire")

# --- палатка лекарки (env_48)
trestle("healer_shelf", 1.5, .38, .66, "plank"); Zs = .66
jug("healer_shelf", at(-.64, .02, Zs, 2.4, k=(.86,)*3), None); jar("healer_shelf", at(-.45, .06, Zs), 1.15); jar("healer_shelf", at(-.49, -.11, Zs), .62, "clay2"); jar("healer_shelf", at(-.32, -.09, Zs), .72, "clay2")
turned("healer_shelf", "stone", "stone", [(.062, 0), (.07, .02), (.092, .08), (.108, .125)], .02, 16, at(-.13, .02, Zs)); mo.rod("healer_shelf", "stone", (-.15, .02, Zs+.06), (-.05, .06, Zs+.22), .024, .016, 8)
for y, z in ((-.05, .045), (.05, .045), (0, .125)): roll("healer_shelf", at(.09, y, Zs+z, .25))
box("healer_shelf", "linen", (.42, .32, .008), at(.46, 0, Zs+.005, .06))
box("healer_shelf", "steel", (.29, .062, .006), at(.44, .09, Zs+.013, .05)); mo.tube("healer_shelf", "beam", [(.60, .09, Zs+.018), (.66, .12, Zs+.018), (.69, .08, Zs+.018), (.65, .055, Zs+.018), (.60, .07, Zs+.018)], .013, 6)
knife("healer_shelf", at(.35, -.02, Zs+.008, .08), .17); knife("healer_shelf", at(.36, -.09, Zs+.008, -.02), .14)
trestle("healer_table", 1.15, .46, .66, "plank2"); Zt = .66
box("healer_table", "bloody", (.36, .30, .02), at(-.3, .02, Zt+.012, .12)); box("healer_table", "bloody", (.32, .26, .02), at(-.27, .0, Zt+.032, -.1))
for k in (-1, 1):
    pts = [Vector((.06+.40*t, k*.09+.05*math.sin(5*t+k), Zt+.012)) for t in [i/8 for i in range(9)]]
    for a, b in zip(pts, pts[1:]):
        d = b-a; box("healer_table", "leather", (d.length+.008, .036, .010), Matrix.Translation((a+b)/2) @ Matrix.Rotation(math.atan2(d.y, d.x), 4, "Z"))
box("healer_table", "steel", (.04, .05, .014), at(.47, .09+.05*math.sin(6), Zt+.014))
turned("basin", "iron", "iron", [(.13, 0), (.19, .04), (.215, .10), (.225, .11)], .010, 22, None, "water", .55)
mo.tube("herb_line", "rope", [Vector((-.62+1.24*t, 0, -.05*math.sin(math.pi*t))) for t in [i/10 for i in range(11)]], .008, 6)
for i, (x, k) in enumerate([(-.46, "green"), (-.22, "gold"), (.01, "gray"), (.23, "green"), (.45, "gold")]):
    bunch("herb_line", at(x, 0, -.05*math.sin(math.pi*(x+.62)/1.24)-.01, i), k, 20+i, 13, .24)

# --- сундук в палатках: передок смотрит в −Y (в игре +Z)
def arch(part, key, W, D, z, rise, grow=0., x=0., n=8):
    """Крышка дугой вдоль X; grow — насколько полоса выступает над досками."""
    P = [(-(D/2+grow)*math.cos(math.pi*i/n), z+(rise+grow)*math.sin(math.pi*i/n)) for i in range(n+1)]
    for i, ((y0, z0), (y1, z1)) in enumerate(zip(P, P[1:])):
        mo.face(part, [Vector((x-W/2, y0, z0)), Vector((x+W/2, y0, z0)), Vector((x+W/2, y1, z1)), Vector((x-W/2, y1, z1))],
                [s.uv(key, 0, i/n), s.uv(key, 1, i/n), s.uv(key, 1, (i+1)/n), s.uv(key, 0, (i+1)/n)])
    for e in (-1, 1):
        ring = [Vector((x+e*W/2, y, q)) for y, q in P]
        mo.face(part, ring if e < 0 else ring[::-1], [s.uv(key, .5+.45*y/D, .1+.8*(q-z)/max(rise, .01)) for y, q in (P if e < 0 else P[::-1])])
box("chest", "plank2", (.62, .39, .25), at(z=.155)); arch("chest", "plank", .64, .41, .285, .115)
box("chest", "beam", (.65, .42, .03), at(z=.275)); box("chest", "beam", (.60, .37, .03), at(z=.016))
for x in (-.21, .21):
    for f in (-1, 1): box("chest", "iron", (.045, .012, .27), at(x, f*.199, .15))
    arch("chest", "iron", .045, .41, .285, .115, .010, x)
for e in (-1, 1):
    mo.tube("chest", "iron", [Vector((e*(.315+.035*math.sin(t)), .06*math.cos(t), .185)) for t in [math.pi*i/6 for i in range(7)]], .008, 6)
box("chest", "steel", (.085, .016, .10), at(0, -.206, .262)); box("chest", "dark", (.016, .004, .03), at(0, -.216, .25))

mo.export(.0065)

# === Предметы боя и костры: свой лист field_kit. Узел …_hot светится сам (prop_kit.gd).
s = Sheet("field_kit"); s.im = Image.new("RGB", (2048, 2048), T.INK); _pen[:] = [0, 0, 0]
mo = Model(s); q = random.Random(619)


def twist(size, c, seed):
    im = T.swatch(size, c, seed, hatch=False); d = ImageDraw.Draw(im)
    for x in range(-size[1], size[0]+size[1], 21):
        d.line([(x, size[1]), (x+size[1], 0)], fill=T.INK, width=5); d.line([(x+7, size[1]), (x+7+size[1], 0)], fill=tuple(min(255, int(k*1.3)) for k in c), width=3)
    return im


# Упавшее полотнище: одна и та же функция высоты лепит сетку и кладёт тень со штрихом в рисунок.
CW, CD = 4., 5.
_w = [[(r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(0, 6.28)) for _ in range(7)] for r in [random.Random(k) for k in (3, 8, 21, 34)]]
def field(x, y, k, f):
    """Плавный неровный шум из волн разных направлений: повторов на полотнище не видно."""
    return sum(np.sin(f*(a*x+b*y)+c) for a, b, c in _w[k])/2.6
def folds(x, y):
    wx, wy = x+.35*field(x, y, 3, 1.6), y+.35*field(y, x, 3, 1.6)
    big = np.clip(1-np.abs(field(wx, wy, 0, 2.1))*2.1, 0, 1)**1.6      # редкие острые заломы
    small = np.clip(1-np.abs(field(wx, wy, 1, 4.6))*2.6, 0, 1)**1.8    # частые мелкие
    lift = .5+.5*np.clip(field(x, y, 2, 1.1), -1, 1)
    return .010+.085*big*(.35+.65*lift)+.028*small+.035*lift
def canvas(w, h):
    src = Image.open(T.ROOT/"assets/tent/canvas.png").convert("RGB").resize((w, h), Image.LANCZOS)
    gx, gy = np.meshgrid((np.arange(w)/w-.5)*CW, (.5-np.arange(h)/h)*CD)
    z = folds(gx, gy); k = CW/w
    dy, dx = np.gradient(z, k); slope = (dx*.8-dy*.6)          # свет слева сверху
    shade = np.clip(.84+.95*slope, .26, 1.08)*np.clip(.55+4.*z, .5, 1.)
    a = np.asarray(src).astype(np.float32)*np.array((.78, .72, .64), np.float32)*shade[..., None]
    im = Image.fromarray(a.clip(0, 255).astype(np.uint8)); d = ImageDraw.Draw(im); r = random.Random(5)
    for _ in range(17000):  # штрих ложится в теневую сторону складки
        x, y = r.randrange(w), r.randrange(h)
        if slope[y, x] < -.10:
            L = r.uniform(5, 17); g = np.array((dx[y, x], -dy[y, x])); g = g/(np.hypot(*g)+1e-6)
            d.line([(x, y), (x+g[0]*L, y+g[1]*L)], fill=T.INK, width=r.choice([2, 2, 3]))
    crest = (z > np.roll(z, 2, 0)) & (z > np.roll(z, -2, 0)) & (z > .085)
    for y, x in np.argwhere(crest & (slope < .05))[::5]: d.ellipse((x-1, y-1, x+1.6, y+1.6), fill=T.INK)  # тушь по залому
    for _ in range(26):    # грязь
        x, y, c = r.uniform(0, w), r.uniform(0, h), r.uniform(5, 26)
        for _ in range(60): d.point((x+r.gauss(0, c), y+r.gauss(0, c)), fill=(52, 36, 25))
    return im
s.put("canvas", canvas(1040, 1300), (1008, 0)); ROW[0] = 1004  # полотнище справа, мелочь полками слева
put("iron", T.iron((512, 160), 0, 201, (84, 76, 70))); put("band", T.iron((512, 40), 10, 202, (104, 94, 84)))
put("soot", T.shade_row(T.iron((512, 160), 0, 203, (52, 45, 41)), .999, .5, .6, up=True))
put("oak", T.staves((256, 420), 2, (138, 98, 62), seed=204)); put("rings", rings(160, (186, 142, 92), 205))
put("rope", twist((160, 64), (178, 146, 94), 206)); put("rope2", twist((160, 64), (150, 118, 74), 207))
put("ash", T.swatch((256, 256), (74, 66, 59), 208, spots=[(26, 20, 17), (142, 131, 117)]))
put("char", T.swatch((128, 128), (44, 35, 30), 209, spots=[(82, 72, 64)])); put("log", T.staves((160, 256), 4, (62, 46, 36), seed=210, light=.7))
put("ember", T.swatch((160, 160), (168, 50, 18), 211, spots=[(222, 116, 42), (44, 18, 13), (44, 18, 13)])); put("bright", T.swatch((96, 96), (226, 124, 44), 212, spots=[(120, 40, 18)]))
put("stone", T.stone((256, 160))); put("stone2", T.shade_row(T.stone((256, 160)), .0, .6, .8))
put("red", cloth((160, 200), (150, 48, 38), 213)); put("linen", cloth((160, 200), (196, 180, 150), 214))
put("stew", T.stew(300, 218)); put("meat", T.swatch((128, 128), (128, 66, 44), 219, spots=[(182, 116, 82)])); put("turnip", T.swatch((128, 128), (222, 204, 170), 220, spots=[(150, 92, 116)])); put("carrot", T.swatch((96, 96), (190, 98, 34), 221))
put("pale", T.swatch((96, 96), (232, 196, 146), 215)); put("furl", T.shade_row(T.shade_row(cloth((512, 420), (126, 103, 74), 216), .62, .10, .6), .22, .10, .6)); put("steel", T.iron((128, 64), 0, 217, (150, 144, 134)))
assert _pen[1]+_pen[2] <= 2048, _pen


def coals(part, hot, R, n, z, dome=0., size=(.026, .05), seed=1, warm=2):
    """Россыпь или горка углей: каждый третий потух."""
    r = random.Random(seed)
    for i in range(n):
        a, d = i*2.4+r.uniform(-.3, .3), R*math.sqrt((i+.5)/n); k = r.uniform(*size)
        m = at(d*math.cos(a), d*math.sin(a), z+dome*(1-(d/R)**2), r.uniform(0, 6), r.uniform(-.5, .5), 0, (k*1.25, k, k*.85))
        on = i % 3 < warm
        mo.lump(hot if on else part, ("bright" if i % 5 == 0 else "ember") if on else "char", m, seed*100+i, .8, 7, .16)


def pan(part, m):
    """Чаша жаровни: кованый короб, обручи, рёбра, заклёпки."""
    prof = [(.15, .0), (.25, .03), (.33, .12), (.375, .24)]
    mo.lathe(part, "soot", prof, 20, m=m); mo.disc(part, "soot", .15, .0, 20, m@at(k=(1, 1, -1)))
    mo.lathe(part, "band", [(.372, .215), (.398, .222), (.398, .262), (.35, .262), (.345, .225)], 20, m=m)
    mo.lathe(part, "iron", [(.12, .03), (.29, .12), (.348, .245)], 20, inward=True, ink=False, m=m); mo.disc(part, "ash", .13, .03, 20, m)
    for i in range(6):
        a = TAU*i/6+.26; c = Vector((math.cos(a), math.sin(a), 0))
        mo.tube(part, "iron", [m@(c*(r+.012)+Z*z) for r, z in prof], .014, 6)
    for i in (0, 1):
        a = math.pi*i; c, t = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        mo.tube(part, "iron", [m@(c*(.392+.075*math.sin(k))+t*.085*math.cos(k)+Z*.235) for k in [math.pi*j/7 for j in range(8)]], .012, 6)


def legs(part, m):
    for i in range(3):
        a = TAU*i/3+.5; c = Vector((math.cos(a), math.sin(a), 0))
        mo.tube(part, "iron", [m@(c*r+Z*z) for r, z in ((.24, .52), (.27, .36), (.33, .14), (.37, .02), (.43, .025))], .021, 7)
    mo.lathe(part, "band", [(.262, .30), (.29, .30), (.29, .325), (.262, .325)], 18, m=m)


legs("brazier", at()); pan("brazier", at(z=.47))
mo.disc("brazier", "ash", .33, .655, 20, ink=False, wave=.012)
coals("brazier", "brazier_hot", .30, 44, .665, .075, (.032, .055), 3)
over = at(.05, 0, .37, .25)@Matrix.Rotation(-1.42, 4, "Y")@at(z=-.50)   # горлом туда, куда высыпались угли
legs("brazier_tipped", over); pan("brazier_tipped", over@at(z=.47))
mo.disc("brazier_tipped", "ash", .30, .010, 16, at(-.42, -.08, 0, .4, k=(1.25, .8, 1)), wave=.006)
coals("brazier_tipped", "brazier_tipped_hot", .26, 16, .03, 0., (.022, .04), 5, 0)
mo.disc("embers", "ash", .25, .010, 14, at(k=(1.05, .9, 1)), wave=.005)
coals("embers", "embers_hot", .25, 22, .028, .012, (.024, .044), 7)

# Костёр: кольцо камней, зола, скрещённые головни.
mo.disc("campfire", "ash", .42, .016, 24, wave=.006)
for i in range(10):
    a = TAU*i/10+q.uniform(-.07, .07); r = q.uniform(.095, .135)
    mo.lump("campfire", "stone" if i % 3 else "stone2", at(.45*math.cos(a), .45*math.sin(a), r*.35, a+q.uniform(-.4, .4), k=(r*.85, r*q.uniform(1., 1.3), r*q.uniform(.75, 1.05))), 30+i, .8, 8, .17)
for i in range(6):
    a = TAU*i/6+.35; A = Vector((.36*math.cos(a), .36*math.sin(a), .05)); C = Vector((.05*math.cos(a+1.2), .05*math.sin(a+1.2), .25+.02*(i % 2)))
    mo.rod("campfire", "log", A, C, .043, .026, 8); mo.disc("campfire", "rings", .041, 0, 8, Matrix.Translation(A)@(A-C).to_track_quat("Z", "Y").to_matrix().to_4x4()@at(z=.003), ink=True)
coals("campfire", "campfire_hot", .30, 40, .035, .05, (.024, .046), 11)

# Колышек с растяжкой, мачта со свёрнутым полотнищем; игровая +Z — это −Y здесь.
def coil(part, x, y, key="rope"):
    pts = [Vector((x+(.10+.012*(t//TAU)+.012*math.sin(3*t))*math.cos(t), y+(.085+.012*(t//TAU))*math.sin(t), .02+.0085*t/TAU*2)) for t in [TAU*i/14 for i in range(43)]]
    mo.tube(part, key, pts, .015, 6)
def tail(part, pts, key="rope", r=.014):
    P = [Vector(p) for p in pts]; out = []
    for i in range(len(P)-1):
        a, b, c, d = P[max(i-1, 0)], P[i], P[i+1], P[min(i+2, len(P)-1)]
        out += [.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3) for t in [j/6 for j in range(6)]]
    mo.tube(part, key, out+[P[-1]], r, 6)
def stake(part):
    mo.rod(part, "oak", (.02, .06, -.02), (-.02, -.10, .40), .045, .038, 8); mo.disc(part, "rings", .037, 0, 8, Matrix.Translation((-.02, -.10, .402)), ink=True)
    for k in range(3): mo.lathe(part, "rope", [(.05, -.014), (.062, 0), (.05, .014)], 10, m=at(-.006, -.045+.0, .262+.026*k, 0, .36))
MAST = Vector((0, -1.2, 0))
def mast(part):
    mo.rod(part, "oak", MAST, MAST+Z*2.12, .056, .044, 9); mo.disc(part, "rings", .043, 2.122, 9, Matrix.Translation(MAST), ink=True)
    for k in range(3): mo.lathe(part, "rope", [(.05, -.014), (.063, 0), (.05, .014)], 10, m=Matrix.Translation(MAST+Z*(1.96+.026*k)))
stake("guy_tight"); mast("guy_tight")
tail("guy_tight", [(-.006, -.05, .29), (0, -.42, .80), (0, -.80, 1.36), MAST+Vector((0, .05, 1.97))])
mo.lathe("guy_tight", "furl", [(.06, .50), (.12, .56), (.16, .70), (.165, .84), (.135, .95), (.098, 1.02), (.13, 1.09), (.165, 1.2), (.165, 1.36), (.13, 1.49), (.088, 1.56), (.115, 1.64), (.11, 1.76), (.055, 1.9)], 40, m=Matrix.Translation(MAST),
         wave=lambda a, r, z, j: (r*(1+.17*(1-abs(math.sin(4.5*a+1.4*z)))-.06+.05*math.sin(3*a+5*z)), z+(.05*math.sin(3*a) if j == 0 else 0)))
for z, r in ((1.02, .112), (1.56, .102)): mo.lathe("guy_tight", "rope2", [(r-.01, z-.03), (r+.016, z-.012), (r+.016, z+.012), (r-.01, z+.03)], 14, m=Matrix.Translation(MAST))
stake("guy_cut"); mast("guy_cut")
tail("guy_cut", [(-.006, -.05, .29), (.10, -.14, .12), (.22, -.20, .018), (.36, -.12, .016), (.44, -.26, .016)])
tail("guy_cut", [MAST+Vector((0, .05, 1.97)), MAST+Vector((.05, .10, 1.6)), MAST+Vector((.075, .07, 1.2)), MAST+Vector((.05, .09, .95))])

NX, NY = 44, 54
def sheet_at(i, j):
    u, v = i/NX, j/NY; x, y = (u-.5)*CW, (v-.5)*CD
    e = min(u, 1-u, v, 1-v)
    rag = .10*math.sin(5.1*x+1)+.09*math.sin(4.3*y+2)+.05*math.sin(11*x+9*y)
    k = 1-(.055+.045*rag/.2)*max(0, 1-e*7)
    z = float(folds(np.float64(x), np.float64(y)))*min(1., e*9)
    return Vector((x*k, y*k, z+.004)), s.uv("canvas", u, v)
grid = [[sheet_at(i, j) for j in range(NY+1)] for i in range(NX+1)]
for i in range(NX):
    for j in range(NY):
        c = [grid[i][j], grid[i+1][j], grid[i+1][j+1], grid[i][j+1]]
        mo.face("fallen_canvas", [p for p, _ in c], [w for _, w in c])

# Брод: столб с намотанной верёвкой, верёвка длиной 1 м вдоль X (в игре тянется до второго столба), обрезок.
mo.rod("ford_post", "oak", (0, 0, -.1), (.015, .01, .86), .078, .062, 10); mo.disc("ford_post", "rings", .061, .862, 10, at(.015, .01, 0), ink=True)
for k in range(5): mo.lathe("ford_post", "rope", [(.066, -.016), (.088, 0), (.066, .016)], 12, m=at(.008, .005, .44+.028*k, 0, .05*(-1)**k))
span = [Vector((t, 0, .50-.10*(1-(2*t-1)**2))) for t in [i/24 for i in range(25)]]
mo.tube("ford_rope", "rope", span, .022, 7)
def rag(part, key, x, z, L, m=Matrix()):
    for f in (0, 1):
        P = lambda a, b: m@Vector((x+a*.5*(1-.35*b)*.9+.02*math.sin(4*b), (.026+.03*b)*(1 if f else -1), z+.026-L*b*(1 if f else .8)))
        for i in range(4):
            b0, b1 = i/4, (i+1)/4; A = [P(-.09, b0), P(.09, b0), P(.09, b1), P(-.09, b1)]; U = [s.uv(key, *w) for w in ((0, 1-b0), (1, 1-b0), (1, 1-b1), (0, 1-b1))]
            mo.face(part, A if f else A[::-1], U if f else U[::-1])
rag("ford_rope", "red", .34, .50-.10*(1-(2*.34-1)**2), .24); rag("ford_rope", "linen", .67, .50-.10*(1-(2*.67-1)**2), .20)
tail("ford_cut", [(.06, 0, .50), (.17, -.02, .30), (.26, -.08, .05), (.42, -.10, .018), (.56, .02, .018), (.70, -.06, .018), (.86, .0, .018)], r=.02)
coil("ford_cut", .22, .22)

# Полог палатки: косяки, перекладина, полотно задёрнуто или подвязано.
for name in ("flap_closed", "flap_open"):
    for e in (-1, 1): mo.rod(name, "oak", (e*.56, 0, 0), (e*.54, 0, 1.62), .042, .034, 8)
    mo.rod(name, "oak", (-.66, 0, 1.55), (.66, 0, 1.56), .034, .034, 8)
    for e in (-1, 1): mo.lathe(name, "rope", [(.036, -.04), (.052, 0), (.036, .04)], 10, m=at(e*.55, 0, 1.555)@Matrix.Rotation(math.pi/2, 4, "Y"))
def curtain(part, x0, x1, tie):
    N, M = 26, 12
    def P(i, j):
        u, v = i/N, j/M; w = 1. if tie is None else 1-.74*math.exp(-((v-.55)/.2)**2)-.25*max(0, v-.55)
        x = x0+(x1-x0)*u*w; return Vector((x, -.035-.035*math.sin(TAU*6*u)*(.5+.5*v), 1.53-1.47*v+.015*math.sin(9*u)*v))
    for i in range(N):
        for j in range(M):
            A = [P(i, j+1), P(i+1, j+1), P(i+1, j), P(i, j)]; U = [s.uv("canvas", .02+.36*(i+a)/N, .97-.55*(j+b)/M) for a, b in ((0, 1), (1, 1), (1, 0), (0, 0))]
            mo.face(part, A, U); mo.face(part, A[::-1], U[::-1], False)
curtain("flap_closed", -.52, .52, None); curtain("flap_open", -.52, .30, .55)
mo.lathe("flap_open", "rope2", [(.07, -.02), (.09, 0), (.07, .02)], 12, m=at(-.42, -.035, .75, k=(1.25, .8, 1)))

# Варево из опрокинутого котла: лужа и куски.
lip = lambda a, r, z, j: (r*(1+.16*math.sin(2*a+.6)+.10*math.sin(3*a+2)+.05*math.sin(7*a)), z)
mo.lathe("stew_spill", "stew", [(.40, .004), (.375, .022)], 40, wave=lip, m=at(k=(1.15, .9, 1)))
for i in range(40):
    A, C = [(lambda a: (lambda r: Vector((1.15*r*math.cos(a), .9*r*math.sin(a), .022)))(lip(a, .375, 0, 0)[0]))(TAU*(i+e)/40) for e in (0, 1)]
    mo.face("stew_spill", [Vector((0, 0, .026)), A, C], [s.uv("stew", .5, .5)]+[s.uv("stew", .5+p.x*.88, .5+p.y*.88) for p in (A, C)], False)
for i in range(13):
    a, d = i*2.4, .29*math.sqrt((i+.5)/13); key, r = [("meat", .056), ("turnip", .046), ("carrot", .034)][i % 3]
    mo.lump("stew_spill", key, at(1.1*d*math.cos(a), .9*d*math.sin(a), .03, a, k=(r*1.15, r*.9, r*.8)), 90+i, .6, 10, .1)

# Подпиленное древко: свежий распил и опилки у земли.
mo.lathe("saw_cut", "pale", [(.030, -.022), (.034, -.012), (.034, .012), (.030, .022)], 12, m=at(z=.66))
for i in range(16): a, r = i*2.4, .035*math.sqrt(i); mo.lump("saw_cut", "pale", at(r*math.cos(a), r*math.sin(a), .006, i, k=(.02, .014, .008)), i, .8, 6)

mo.export(.0065)
