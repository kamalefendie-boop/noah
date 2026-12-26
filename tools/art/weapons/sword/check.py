"""Проверка сетки и веса меча: python3 tools/art/weapons/sword/check.py"""
import math, sys
from pathlib import Path
import bpy, bmesh
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
import build

STEEL, BRASS, WOOD, LEATHER = 7850, 8500, 750, 900
DENSITY = {"blade": STEEL, "guard": STEEL, "pommel": STEEL, "cross": BRASS, "ferrule_top": BRASS, "ferrule_low": BRASS,
           "grip": WOOD, "mend": LEATHER, "chappe": LEATHER}
# Открытые снизу обмотка, кольца и клапан объёма не дают — считаем их простыми телами.
SOLID = {"grip": math.pi * .0105 * .0196 * .118, "ferrule_top": 2 * math.pi * .015 * .0034 * .008,
         "ferrule_low": 2 * math.pi * .015 * .0034 * .008, "chappe": .04 * .03 * .002 * 2}
TANG = .018 * .005 * .13 * STEEL

mass = TANG
moment = 0.
for part in build.build()[0]:
    bm = bmesh.new()
    bm.from_mesh(part.data)
    bad = {"открытых": sum(len(e.link_faces) == 1 for e in bm.edges), "тройных": sum(len(e.link_faces) > 2 for e in bm.edges),
           "вывернутых": sum(len(e.link_faces) == 2 and not e.is_contiguous for e in bm.edges),
           "вырожденных": sum(f.calc_area() < 1e-10 for f in bm.faces)}
    bmesh.ops.triangulate(bm, faces=bm.faces)
    volume, centre = 0., 0.
    for face in bm.faces:
        a, b, c = (np.array(v.co) for v in face.verts)
        t = np.dot(a, np.cross(b, c)) / 6
        volume += t
        centre += t * (a + b + c)[2] / 4
    centre = {"grip": 0., "chappe": .09}.get(part.name, centre / volume)
    weight = SOLID.get(part.name, abs(volume)) * DENSITY[part.name]
    mass += weight
    moment += weight * centre
    print(f"{part.name:12s} {len(bm.faces):5d} тр, {weight * 1000:5.0f} г,", ", ".join(f"{k} {v}" for k, v in bad.items()))
    bm.free()
print(f"всего {mass * 1000:.0f} г, центр тяжести в {(moment / mass - build.GUARD_Y) * 100:.1f} см от гарды")
