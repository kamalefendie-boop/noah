#!/usr/bin/env python3
"""Перевод данных арки с клетки 1 м на 0,5 м (#463).

    python -B tools/grid_half.py data/arc1            # на месте
    python -B tools/grid_half.py data/grey --out DIR  # копией, исходник не трогает

Пересчитываются только координаты: точка (x, y) -> (2x, 2y), прямоугольник и предмет карты — вдвое,
низкая клетка и куст -> 2x2. Дальности (взгляд, слух, шум, досягаемость) в данных — в метрах и не
меняются: ядро сравнивает их через Grid.metres. В map.json появляется per_metre: 2; арку, где он уже
есть, скрипт не трогает. Снимки и записи путей не переводятся: их пересобирают
tools/rebuild_snapshots.gd и tools/record_paths.gd.
"""
import argparse
import json
import re
import shutil
import sys
from pathlib import Path

POINTS = {"cell", "near", "noah", "face"}
POINT_LISTS = {"spots"}
BLOCKS = {"low_cells", "bush_cells"}
MOVE = re.compile(r"^(move:)(-?\d+),(-?\d+)")


def is_ints(v, n):
    return isinstance(v, list) and len(v) == n and all(type(x) in (int, float) and x == int(x) for x in v)


class Convert:
    def __init__(self):
        self.count = 0

    def point(self, p):
        self.count += 1
        return [int(p[0]) * 2, int(p[1]) * 2]

    def walk(self, o, key=""):
        if isinstance(o, dict):
            out = {}
            sub = o.get("subcell") if "cell" in o else None
            for k, v in o.items():
                if k == "subcell" and sub is not None:
                    continue  # четверть метра становится клеткой
                out[k] = self.walk(v, k)
            if sub is not None and is_ints(out.get("cell"), 2):
                out["cell"] = [out["cell"][0] + (int(sub) & 1), out["cell"][1] + (int(sub) >> 1)]
            return out
        if isinstance(o, list):
            if key in POINTS and is_ints(o, 2):
                return self.point(o)
            if key == "rect" and is_ints(o, 4):
                self.count += 1
                return [int(x) * 2 for x in o]
            if key in POINT_LISTS and all(is_ints(p, 2) for p in o):
                return [self.point(p) for p in o]
            if key in BLOCKS:
                return [[int(p[0]) * 2 + dx, int(p[1]) * 2 + dy]
                        for p in o for dy in (0, 1) for dx in (0, 1)]
            return [self.walk(v, "") for v in o]
        if isinstance(o, str):
            m = MOVE.match(o)
            if m:
                self.count += 1
                return "%s%d,%d%s" % (m[1], int(m[2]) * 2, int(m[3]) * 2, o[m.end():])
        return o

    def terrain(self, d):
        out = self.walk(d)
        for k in ("width", "height"):
            if k in out:
                out[k] = int(out[k]) * 2
        for p in out.get("props", []):
            self.count += 1
            p["w"], p["h"] = int(p.get("w", 1)) * 2, int(p.get("h", 1)) * 2
            p["x"], p["y"] = int(p["x"]) * 2, int(p["y"]) * 2
        return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("arc", type=Path)
    ap.add_argument("--out", type=Path)
    a = ap.parse_args()
    if json.loads((a.arc / "map.json").read_text("utf-8")).get("per_metre", 1) != 1:
        sys.exit("Арка уже на сетке 0,5 м: %s" % a.arc)
    root = a.arc
    if a.out:
        shutil.copytree(a.arc, a.out)
        root = a.out
    total = 0
    for f in sorted(root.rglob("*.json")):
        rel = f.relative_to(root)
        if rel.parts[0] == "snapshots":
            continue
        d = json.loads(f.read_text("utf-8"))
        c = Convert()
        if rel.name in ("map.json", "painted_terrain.json"):
            d = c.terrain(d)
            if rel.name == "map.json":
                d["per_metre"] = 2
        else:
            if rel.parts[0] == "paths" and isinstance(d, dict) and "plan" in d:
                d = {**d, "plan": c.walk(d["plan"])}
            else:
                d = c.walk(d)
        if c.count:
            f.write_text(json.dumps(d, ensure_ascii=False, indent="\t") + "\n", "utf-8")
            total += c.count
    print("%s: переведено координат — %d" % (root, total))


if __name__ == "__main__":
    main()
