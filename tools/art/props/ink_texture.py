"""Тушь в текстуре: клёпки, обручи, жидкости, рагу. Рисунок дерева — из assets/mill."""
import math, random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[3]
INK = (17, 11, 8)


def wood(name, size, tint, gray=0.0, seed=1, light=1.0):
    """Кусок доски из готового листа: перекраска в тон с сохранением штриха."""
    src = Image.open(ROOT / "assets/mill" / f"{name}.png").convert("RGB")
    rnd = random.Random(seed)
    # Внутренность доски, без тёмных щелей листа: x в долях листа.
    x0, x1 = rnd.choice([(.155, .325), (.53, .70), (.345, .49)] if name == "oak" else [(.15, .315), (.345, .495), (.72, .89)])
    y = rnd.random() * .45
    w, h = src.size
    part = src.crop((int(x0*w), int(y*h), int(x1*w), int((y+.55)*h))).resize(size, Image.LANCZOS)
    if rnd.random() < .5:
        part = part.transpose(Image.FLIP_LEFT_RIGHT)
    a = np.asarray(part).astype(np.float32) / 255
    l = (a @ np.array([.3, .59, .11], np.float32))[..., None]
    l = np.clip((l - l.mean()) * 1.25 + .5, .04, 1.)
    c = np.array(tint, np.float32) / 255
    out = c * l * 1.75 * light
    out = out * (1-gray) + out.mean(axis=2, keepdims=True) * gray
    return Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8))


def wob(d, pts, width, fill=INK, rnd=None, amp=1.4):
    """Живая линия: дрожит и меняет толщину."""
    rnd = rnd or random.Random(3)
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = max(2, int(math.hypot(x1-x0, y1-y0) / 9))
        last = None
        for i in range(n+1):
            t = i / n
            p = (x0+(x1-x0)*t + rnd.uniform(-amp, amp), y0+(y1-y0)*t + rnd.uniform(-amp, amp))
            if last:
                d.line([last, p], fill=fill, width=max(1, int(round(width*rnd.uniform(.6, 1.3)))))
            last = p


def staves(size, count, tint, name="oak", gray=0., seed=1, light=1., stain=None):
    w, h = size
    im = Image.new("RGB", size)
    rnd = random.Random(seed)
    edges = [round(w*i/count) for i in range(count+1)]
    for i in range(count):
        a, b = edges[i], edges[i+1]
        im.paste(wood(name, (b-a, h), tint, gray, seed*97+i, light*rnd.uniform(.8, 1.14)), (a, 0))
    d = ImageDraw.Draw(im)
    for i, x in enumerate(edges):
        for shift in ((0,) if 0 < i < count else (0,)):
            wob(d, [(x+shift, 0), (x+rnd.uniform(-2, 2), h/2), (x+shift, h)], 7, rnd=rnd)
        # Светлая кромка справа от щели, как у росписи.
        wob(d, [(x+7, 0), (x+7, h)], 2, tuple(min(255, int(c*1.45)) for c in tint), rnd, .8)
        # Короткая штриховка от щели.
        for _ in range(int(h/15)):
            y = rnd.uniform(0, h)
            L = rnd.uniform(6, 20)
            d.line([(x-4, y), (x-4-L, y+rnd.uniform(4, 13))], fill=INK, width=2)
    for _ in range(count*3):  # трещины вдоль волокна
        x, y = rnd.uniform(0, w), rnd.uniform(0, h*.8)
        wob(d, [(x, y), (x+rnd.uniform(-4, 4), y+rnd.uniform(30, 130))], 3, rnd=rnd)
    return im


def shade_row(im, v, reach, power=.7, up=False):
    """Тень под обручем или у края: v — доля высоты сверху."""
    a = np.asarray(im).astype(np.float32)
    h, w = a.shape[:2]
    y = np.arange(h)
    dist = (v*h - y) if up else (y - v*h)
    k = np.where(dist >= 0, np.exp(-dist/(reach*h)), 0)
    a *= (1 - power*k)[:, None, None]
    out = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    d = ImageDraw.Draw(out)
    rnd = random.Random(int(v*1000))
    x = 0
    while x < w:
        L = rnd.uniform(.5, 1.5)*reach*h
        y0 = v*h
        d.line([(x, y0), (x+rnd.uniform(-3, 3), y0 + (-L if up else L))], fill=INK, width=rnd.choice([1, 2, 2]))
        x += rnd.uniform(6, 15)
    return out


def iron(size, rivets=0, seed=2, base=(92, 83, 75)):
    w, h = size
    rnd = np.random.default_rng(seed)
    n = np.asarray(Image.fromarray((rnd.random((max(2, h//5), max(2, w//24)))*255).astype(np.uint8)).resize(size, Image.BICUBIC)).astype(np.float32)/255
    f = np.asarray(Image.fromarray((rnd.random((h//2+1, w//3))*255).astype(np.uint8)).resize(size, Image.BICUBIC)).astype(np.float32)/255
    a = np.array(base, np.float32) * (.62 + .5*n + .24*(f-.5))[..., None]
    rust = np.clip((n-.62)*3, 0, .55)[..., None]
    a = a*(1-rust) + np.array((104, 60, 34), np.float32)*rust
    im = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    r = random.Random(seed)
    for _ in range(w*h//1500):
        x, y = r.uniform(0, w), r.uniform(0, h)
        d.line([(x, y), (x+r.uniform(4, 22), y+r.uniform(-2, 2))], fill=(28, 21, 17), width=r.choice([1, 2]))
    d.line([(0, 3), (w, 3)], fill=(150, 138, 122), width=4)
    d.rectangle((0, h-7, w, h), fill=INK)
    for i in range(rivets):
        x, y, q = (i+.5)*w/rivets, h*.5, h*.2
        d.ellipse((x-q-3, y-q-1, x+q+3, y+q+5), fill=INK)
        d.ellipse((x-q, y-q, x+q, y+q), fill=(118, 106, 94))
        d.ellipse((x-q*.5, y-q*.7, x+q*.2, y), fill=(196, 184, 166))
    return im


def disc_fields(n):
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    x, y = (x-n/2)/(n/2), (y-n/2)/(n/2)
    return x, y, np.hypot(x, y), np.arctan2(y, x)


def liquid(n, dark, mid, glint, seed=1, rings=5):
    """Тёмная гладь: дуги туши, пара светлых бликов, чёрная кромка у стенки."""
    x, y, r, _ = disc_fields(n)
    rnd = np.random.default_rng(seed)
    soft = np.asarray(Image.fromarray((rnd.random((7, 7))*255).astype(np.uint8)).resize((n, n), Image.BICUBIC)).astype(np.float32)/255
    t = np.clip(.45 + .75*(soft-.5) - .35*(x+y)*.5, 0, 1)[..., None]
    a = np.array(dark, np.float32)*(1-t) + np.array(mid, np.float32)*t
    a *= (1 - .8*np.clip((r-.8)/.2, 0, 1)**1.5)[..., None]
    im = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    q = random.Random(seed)
    deep = tuple(int(c*.42) for c in dark)
    for i in range(rings*5):
        R = n/2*q.uniform(.12, .9)
        s, L = q.uniform(0, 360), q.uniform(22, 75)
        c = (n/2+q.uniform(-10, 10), n/2+q.uniform(-10, 10))
        d.arc((c[0]-R, c[1]-R, c[0]+R, c[1]+R), s, s+L, fill=deep, width=q.choice([3, 4, 6]))
    for i in range(rings*2):  # блики — с одной стороны, где свет
        R = n/2*q.uniform(.35, .84)
        s = q.uniform(188, 262)
        d.arc((n/2-R, n/2-R, n/2+R, n/2+R), s, s+q.uniform(8, 30), fill=glint, width=q.choice([3, 5, 7]))
    return im


def stew(n, seed=5):
    """Густое варево: бурая гуща, жир, пузыри. Куски сверху — геометрия."""
    im = liquid(n, (92, 50, 22), (150, 88, 38), (214, 160, 84), seed, 2)
    d = ImageDraw.Draw(im)
    q = random.Random(seed)
    for i in range(150):
        R = n*.46*math.sqrt(q.random())
        a = q.uniform(0, 6.283)
        X, Y = n/2+R*math.cos(a), n/2+R*math.sin(a)
        s = q.uniform(5, 19)
        if q.random() < .55:  # жир
            d.ellipse((X-s, Y-s*.8, X+s, Y+s*.8), fill=(196, 134, 56), outline=(66, 32, 13), width=3)
            d.arc((X-s*.6, Y-s*.5, X+s*.6, Y+s*.5), 180, 280, fill=(240, 196, 122), width=2)
        else:  # зелень и крупа
            c = q.choice([(92, 104, 46), (120, 128, 62), (188, 162, 104)])
            d.line([(X, Y), (X+q.uniform(-15, 15), Y+q.uniform(-15, 15))], fill=INK, width=8)
            d.line([(X, Y), (X+q.uniform(-13, 13), Y+q.uniform(-13, 13))], fill=c, width=5)
    return im


def swatch(size, color, seed=1, hatch=True, spots=None):
    """Плоский кусок цвета с штрихом: мясо, репа, лук, угли."""
    w, h = size
    rnd = np.random.default_rng(seed)
    n = np.asarray(Image.fromarray((rnd.random((6, 6))*255).astype(np.uint8)).resize(size, Image.BICUBIC)).astype(np.float32)/255
    a = np.array(color, np.float32)*(.74+.5*n)[..., None]
    im = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    q = random.Random(seed)
    if hatch:
        for _ in range(w*h//620):
            x, y = q.uniform(0, w), q.uniform(0, h)
            L = q.uniform(8, 30)
            d.line([(x, y), (x+L, y+L*.5)], fill=tuple(int(c*.34) for c in color), width=q.choice([1, 2, 3]))
    for c in spots or []:
        for _ in range(9):
            x, y, s = q.uniform(0, w), q.uniform(0, h), q.uniform(4, 13)
            d.ellipse((x-s, y-s*.6, x+s, y+s*.6), fill=c)
    return im


def stone(size):
    """Один камень из кладки мельницы."""
    src = Image.open(ROOT / "assets/mill/rubble.png").convert("RGB")
    w, h = src.size
    return src.crop((int(.12*w), int(.60*h), int(.60*w), int(.83*h))).resize(size, Image.LANCZOS).point(lambda v: min(255, int(v*1.35)))
