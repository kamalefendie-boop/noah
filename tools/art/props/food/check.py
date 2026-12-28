"""Проверка еды: размер, опора, развёртка, сетка — python3 tools/art/props/food/check.py"""
import math, sys
import numpy as np
import food, bpy, bmesh
s = food.sheet(); mo = food.kit(s); bad = 0; total = 0
for n, p in mo.parts.items():
    v = np.array(p["v"]); lo, hi = v.min(0), v.max(0); uv = np.array([q for u in p["uv"] for q in u])
    me = bpy.data.meshes.new(n); me.from_pydata(p["v"], [], p["f"]); bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0004); bmesh.ops.dissolve_degenerate(bm, dist=.00005, edges=bm.edges)
    flip = sum(len(e.link_faces) == 2 and not e.is_contiguous for e in bm.edges); multi = sum(len(e.link_faces) > 2 for e in bm.edges); opened = sum(len(e.link_faces) == 1 for e in bm.edges)
    t = sum(len(f.verts) - 2 for f in bm.faces); total += t
    c = (lo + hi) / 2
    note = [w for w, q in (("висит", n not in food.HANG and abs(lo[2]) > 1e-5), ("не по центру", n not in food.HANG and max(abs(c[0]), abs(c[1])) > 1e-4), ("развёртка за листом", uv.min() < 0 or uv.max() > 1), ("вывернуто %d" % flip, flip), ("тройных %d" % multi, multi)) if q]
    bad += bool(note)
    print(f"{n:13s} {(hi[0]-lo[0])*100:5.1f} x {(hi[1]-lo[1])*100:5.1f} x {(hi[2]-lo[2])*100:4.1f} см  {t:5d} тр  открытых {opened:3d}  {', '.join(note)}")
print("вещей", len(mo.parts), "треугольников без контура", total, "с замечаниями", bad)
