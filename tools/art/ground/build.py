"""Сборка отдельной пробы пола. Запуск из любой папки, Python 3.12."""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[3]
DOC = ROOT / "docs/art/ground"
SRC = DOC / "source"
OUT = ROOT / "assets/ground"
LAYOUT = json.loads((DOC / "ground_layout.json").read_text(encoding="utf8"))
W, H = LAYOUT["world_size"]
PAD = 20
TILES = ("earth_dry_1", "mud_1", "grass_2", "forest_floor_1", "bank_2", "rock_1")
KINDS = [t[:-2] for t in TILES] + ["path", "ruts"]
SEED = 208
PPM = 170


def dump(name, data):
    (OUT / name).write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n",
                            encoding="utf8", newline="\n")


def preview():
    colours = dict(zip(KINDS, ("#8b6b49", "#5e4732", "#6b7949", "#304b2a",
                               "#bfae8c", "#6d6358", "#a58660", "#5e4732")))
    image = Image.new("RGB", (W * 6, H * 6), colours[LAYOUT["default_material"]])
    pen = ImageDraw.Draw(image)

    def project(points):
        return [(round(x * 6), round(y * 6)) for x, y in points]

    for region in LAYOUT["regions"]:
        pen.polygon(project(region["polygon"]), colours[region["material"]])
    for path in LAYOUT["paths"]:
        pen.line(project(path["points"]), colours[path["material"]], round(path["width"] * 6))
    for river in LAYOUT["water"]:
        pen.polygon(project(river["polygon"]), "#4b6272")
    pen.polygon(project(LAYOUT["ford"]["polygon"]), "#a8b2b6")
    for x in range(0, image.width, 60):
        pen.line((x, 0, x, image.height), "#ecece4")
    for y in range(0, image.height, 60):
        pen.line((0, y, image.width, y), "#ecece4")
    image.save(DOC / "ground_layout_preview.png")


def seam(a):
    # Естественная окрестность обеих кромок сохраняется и после переноса стыка.
    n = round(len(a) * .22)
    t = np.linspace(0, 1, n)[:, None, None]
    t = t * t * (3 - 2 * t)
    return np.concatenate((a[-n:] * (1 - t) + a[:n] * t, a[n:-n]))


def tiles():
    tones = {}
    for name in TILES:
        a = np.asarray(Image.open(SRC / (name + ".png")).convert("RGB"), dtype=float)
        a = seam(seam(a).transpose(1, 0, 2)).transpose(1, 0, 2)
        # Масштаб после обрезки снова 6 м на плитку.
        b = Image.fromarray(np.rint(a).astype("uint8")).resize((1024, 1024), Image.Resampling.LANCZOS)
        kind = name[:-2]
        b.save(OUT / (kind + ".png"))
        tones[kind] = float(np.percentile(np.asarray(b.convert("L")), 30))
    return tones


def smooth(x):
    u = np.clip(x, 0, 1)
    return u * u * (3 - 2 * u)


def trail(points, width, phase):
    """Закругляем повороты по контрольным точкам, не меняя раскладку."""
    line = [points[0]]
    for start, corner, end in zip(points, points[1:], points[2:]):
        back, ahead = start-corner, end-corner
        r = min(2.4*width, .79*np.linalg.norm(back), .79*np.linalg.norm(ahead))
        for t in np.linspace(0., 1., 10):
            line.append(corner + r*((1-t)**2*back/np.linalg.norm(back)
                                    + t*t*ahead/np.linalg.norm(ahead)))
    line.append(points[-1])
    d = np.r_[0., np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    s = np.linspace(0, d[-1], int(np.ceil(d[-1]/.65))+1)
    axis = np.column_stack([np.interp(s, d, a) for a in np.array(line).T])
    tangent = np.gradient(axis, axis=0)
    normal = tangent[:, ::-1]*[-1, 1]/np.linalg.norm(tangent, axis=1)[:, None]
    # Короткий загиб уже задаёт изгиб тропы. На длинных отрезках отклоняем ось
    # с разными периодами и удерживаем концы у исходных зон.
    if len(points) > 2:
        return axis
    sway = np.sin(s*.47+phase)*.78 + np.sin(s*.83-phase)*.25
    return axis + normal*(sway*smooth(s/4.)*smooth((d[-1]-s)/4.))[:, None]


def make_maps():
    # Центры текселей каждые 0,5 м. Только рисунок выходит за пределы логического мира.
    y, x = np.mgrid[-PAD:H+PAD:.5, -PAD:W+PAD:.5] + .25
    rng = np.random.default_rng(SEED)
    h, w = x.shape

    def field():
        result = np.zeros_like(x)
        for span, amp in [(15, .56), (5, .24), (2, .09)]:
            shape = (h // span, w // span)
            result += nd.zoom(rng.standard_normal(shape), (h/shape[0], w/shape[1])) * amp
        return result

    dx, dy = field(), field()
    river_offset = nd.gaussian_filter1d(rng.normal(size=w), 5)
    river_offset = river_offset / river_offset.std() * .27
    shoreline = y + dy*.38 + river_offset[None, :]
    land = np.zeros((h, w, 8))
    land[:, :, KINDS.index(LAYOUT["default_material"])] = 1

    def paint(kind, weight):
        land[:] *= (1 - weight[:, :, None])
        land[:, :, KINDS.index(kind)] += weight

    def polygon(points, u, v, blend=1.4):
        # Знаковое расстояние до настоящих отрезков, без ступенек на диагоналях.
        inside = np.zeros_like(x, dtype=bool)
        dist = np.full_like(x, 1e6)
        for a, b in zip(points, points[1:] + points[:1]):
            ax, ay = a
            vx, vy = b[0]-ax, b[1]-ay
            if vy:
                inside ^= ((ay > v) != (b[1] > v)) & (u < ax + (v-ay)*vx/vy)
            t = np.clip(((u-ax)*vx + (v-ay)*vy) / (vx*vx+vy*vy), 0, 1)
            dist = np.minimum(dist, (u-ax-vx*t)**2 + (v-ay-vy*t)**2)
        return smooth(.5 + np.where(inside, 1, -1)*np.sqrt(dist)/blend)

    # Лес подступает с боков во внешнем поясе. Берега и большая дорога перекрывают его.
    paint("forest_floor", smooth((np.maximum(-x, x-W) + dx)/6))
    for r in LAYOUT["regions"]:
        pts = r["polygon"]
        if r["material"] == "bank":
            u = np.clip(x, 2, W-2)
            v = shoreline
        else:
            u, v = x + dx, y + dy
            if r["id"] == "forest":
                v = np.maximum(v, 2)
                u = np.clip(u, 2, W-2)
            elif r["id"] == "forest_east":
                u = np.minimum(u, W-2)
        paint(r["material"], polygon(pts, u, v))

    for number, path in enumerate(LAYOUT["paths"]):
        pts = np.asarray(path["points"], dtype=float)
        if pts[-1, 0] == W:
            pts[-1] += (pts[-1]-pts[-2]) * (PAD+3)/(W-pts[-2, 0])
        d = np.full_like(x, 1e6)
        tracks = path["material"] == "ruts"
        if not tracks:
            pts = trail(pts, path["width"], number*1.73)
        strength = .08 if tracks else .22
        end_distance = np.zeros_like(d)
        lengths = np.linalg.norm(np.diff(pts, axis=0), axis=1)
        total = lengths.sum()
        offset = 0.
        for a, b, length in zip(pts, pts[1:], lengths):
            vx, vy = b-a
            u, v = x + strength*dx-a[0], y + strength*dy-a[1]
            t = np.clip((u*vx+v*vy)/(vx*vx+vy*vy), 0, 1)
            distance = np.hypot(u-t*vx, v-t*vy)
            s = offset + t*length
            end_distance = np.where(distance < d, np.minimum(s, total-s), end_distance)
            d = np.minimum(d, distance)
            offset += length
        if tracks:
            weight = smooth(1.07 - abs(d-path["width"]*.35)/.47)
        else:
            taper = smooth((end_distance+.60)/(path["width"]*.91))
            weight = smooth(.5 + (path["width"]*(.18 + .32*taper) - d)/1.18)*taper
        paint(path["material"], weight)

    water = np.maximum.reduce([polygon(r["polygon"], np.clip(x, 2, W-2), shoreline, .6)
                               for r in LAYOUT["water"]])
    ford = polygon(LAYOUT["ford"]["polygon"], x+dx*.19, shoreline, .72)
    paint("bank", water)
    paint("rock", ford*water*.76)
    # Точное сохранение суммы весов даже в 8 битах.
    parts = np.rint(land.cumsum(axis=2)*255)
    packed = np.diff(parts, axis=2, prepend=0).astype("uint8")
    assert np.all(packed.sum(axis=2) == 255)
    for key, a in (("weights0", packed[:, :, :4]), ("weights1", packed[:, :, 4:]),
                   ("water", np.rint(255*np.stack([water, ford, water*ford], axis=2)).astype("uint8"))):
        edge = 2*PAD
        Image.fromarray(a).save(OUT / (key+"_pad.png"))
        Image.fromarray(a[edge:-edge, edge:-edge]).save(OUT / (key+".png"))
    return packed, water, ford

def cutout(sheet, item):
    x, y, w, h = item["crop"]
    pixels = np.asarray(sheet.crop((x, y, x+w, y+h)), dtype=float)
    luma = pixels @ [.299, .587, .114]
    # Перепад к локальному фону выявляет штрих. По полям уточняем цвет заливки.
    border = np.concatenate((pixels[:3], pixels[-3:])).reshape(-1, 3)
    bg = np.median(border, axis=0)
    delta = np.max(abs(pixels-bg), axis=2)
    detail = abs(luma-nd.gaussian_filter(luma, 5))
    noise = np.percentile(abs(border-bg), 93)
    hit = (delta > max(13, noise*1.6)) & (detail > max(8, noise*.8))
    hit |= delta > max(25, noise*2.3)
    if item["source"] == "fire":
        hit &= (delta > 26) | (detail > 24)
    labels, _ = nd.label(nd.binary_closing(hit, iterations=2))
    keep = np.bincount(labels.ravel()) >= max(9, w*h*.00022)
    keep[0] = False
    body = nd.binary_fill_holes(keep[labels])
    if not body.any():
        raise ValueError(item["name"])
    alpha = nd.gaussian_filter(body.astype(float), 1.15)
    if item["source"] == "fire":
        alpha *= smooth(delta/34)
    image = Image.fromarray(np.dstack((pixels, np.rint(alpha*255))).astype("uint8"))
    image = image.resize(tuple(item["size_px"]), Image.Resampling.LANCZOS)
    return image.crop(image.getbbox(alpha_only=True))


def atlas(tones):
    sheets = {}
    entries = []
    canvas = Image.new("RGBA", (2048, 2048))
    gap = 12
    x = y = gap
    row = 0
    for item in json.loads((SRC/"details.json").read_text(encoding="utf8")):
        source = item["source"]
        if source not in sheets:
            sheets[source] = Image.open(SRC/(source+".png")).convert("RGB")
        tile = cutout(sheets[source], item)
        w, h = tile.size
        if x + w + gap > canvas.width:
            x, y, row = gap, y + row + 2*gap, 0
        assert y + h + gap <= canvas.height
        canvas.paste(tile, (x, y))
        luminance = np.asarray(tile.convert("L"))
        opacity = np.asarray(tile.getchannel("A"))
        tone = float(np.percentile(luminance[opacity > 80], 30))
        kind = item["name"].split("_")[0]
        entries.append(dict(id=item["name"], kind=kind, rect=[x, y, w, h],
                            metres=[round(w/PPM, 5), round(h/PPM, 5)],
                            gain={k: round(v/max(tone, 1), 4) for k, v in tones.items()}))
        row = max(row, h)
        x += w + gap*2
    assert len(entries) == 77
    canvas.crop((0, 0, 2048, 2**int(np.ceil(np.log2(y+row+gap))))).save(OUT/"patches_atlas.png")
    # Знаковое расстояние от силуэта камня для мокрой кромки и пены.
    alpha = np.asarray(Image.open(OUT/"patches_atlas.png").getchannel("A"))
    edges = np.zeros_like(alpha)
    for entry in entries:
        if entry["kind"] != "stone":
            continue
        x, y, w, h = entry["rect"]
        roi = np.s_[y-gap:y+h+gap, x-gap:x+w+gap]
        shape = alpha[roi] >= 110
        sdf = nd.distance_transform_edt(shape) - nd.distance_transform_edt(~shape)
        edges[roi] = np.clip(128+10*sdf, 0, 255).astype("uint8")
    Image.fromarray(edges).save(OUT/"ford_edges.png")
    dump("patches_atlas.json", entries)
    return entries


def scatter(entries, fields):
    weights, water, ford = fields
    rng = np.random.default_rng(SEED+1)
    groups = {
        "grass": ["grass"]*6 + ["stone"],
        "earth_dry": ["chip", "straw", "stone", "straw", "ash", "grass", "chip", "char", "burn",
                      "grass", "stone", "straw", "chip", "stone", "straw", "chip"],
        "mud": ["stone", "chip", "straw"],
        "forest_floor": ["leaf", "root", "cone", "twig", "leaf", "cone"],
        "bank": ["stone", "stone", "twig"],
        "rock": ["stone", "stone", "stone", "root"],
        "path": ["stone", "twig"], "ruts": ["stone", "chip"]
    }
    pools = {k: [i for i, e in enumerate(entries) if e["kind"] == k]
             for k in {e["kind"] for e in entries}}
    patches = []
    # По одной луже в достаточно широких низинах, не заливая колею и берег.
    lows, _ = nd.label(weights[:, :, 1] > 172)
    depth = nd.distance_transform_edt(lows > 0)
    available = []
    for label in np.unique(lows)[1:]:
        j, i = np.unravel_index(np.argmax(depth * (lows == label)), depth.shape)
        available.append((depth[j, i], j, i))
    for index, (_, j, i) in zip(pools["puddle"], sorted(available, reverse=True)):
        patches.append([i*.5+.25-PAD, j*.5+.25-PAD, round(rng.uniform(-np.pi, np.pi), 5),
                        index, "mud"])
    # Около 50 деталей в кадре (11 м, 16:9, наклон 50°).
    area = 11**2 * (16/9) / np.sin(np.radians(50))
    count = round((W+2*PAD)*(H+2*PAD)*50/area)
    for x, y in rng.random((count, 2))*[W+2*PAD, H+2*PAD]:
        j, i = int(y*2), int(x*2)
        if water[j, i] > .1:
            continue
        mat = KINDS[weights[j, i].argmax()]
        kind = rng.choice(groups[mat])
        index = int(rng.choice(pools[kind]))
        patches.append([round(x-PAD, 4), round(y-PAD, 4), round(rng.uniform(-np.pi, np.pi), 5),
                        index, mat])
    # Непрерывная цепочка через всё русло и неполные соседние ряды.
    slabs = [k for k in pools["stone"] if min(entries[k]["metres"]) >= .34]
    small = [k for k in pools["stone"] if .15 <= max(entries[k]["metres"]) < .47]
    mask = (water > .70) & (ford > .65)
    centre = np.mean(np.asarray(LAYOUT["ford"]["polygon"])[:, 0])
    rows = np.flatnonzero(mask[:, int((centre+PAD)*2)])
    placed = []

    def stone(x, y, index, role):
        j, i = int((y+PAD)*2), int((x+PAD)*2)
        if not mask[j, i]:
            return
        if role == "side" and any(np.hypot(x-u, y-v) < .45 for u, v in placed):
            return
        angle = rng.uniform(-.48, .48) + rng.integers(2)*np.pi
        placed.append((x, y))
        patches.append([round(float(x), 4), round(float(y), 4), round(angle, 5),
                        int(index), "rock", "ford", role])

    last = None
    for n, j in enumerate(rows):
        y = j*.5+.25-PAD
        x = centre + .16*np.sin(n*.51) + rng.uniform(-.065, .065)
        # Не повторяем соседние силуэты. Составные россыпи остаются по краям.
        options = [k for k in slabs if n == 0 or k != last]
        last = int(rng.choice(options))
        stone(x, y + rng.uniform(-.035, .035), last, "step")
        for side in (-1, 1):
            if rng.random() < .76:
                pool = slabs if rng.random() < .58 else small
                stone(x+side*rng.uniform(.48, .67), y+rng.uniform(-.23, .23),
                      rng.choice(pool), "side")
    missing = set(range(len(entries))) - {row[3] for row in patches}
    assert not missing, [entries[i]['id'] for i in sorted(missing)]
    dump("patches.json", patches)
    print(f"{len(entries)} / {len(patches)}")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    assert set(KINDS) == set(LAYOUT["materials"])
    preview()
    scatter(atlas(tiles()), make_maps())
