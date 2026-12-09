"""Подгоняет рисунок ChatGPT под серый кадр: тонкая пластина по парам точек (рисунок → кадр).

ChatGPT не держит геометрию точно: двигает и увеличивает вещи на 40–60 точек. Поэтому рисунок
изгибается так, чтобы углы стен, концы бревна, верх и низ бочки и т. п. легли на свои места в сером кадре.
Запуск из папки art/proto/source (нужны numpy, opencv-python, scipy):
    python ../../../tools/warp_paint.py warp_points.json
"""
import json, sys
import cv2
import numpy as np
from scipy.interpolate import RBFInterpolator

W, H = 1536, 1024


def warp(src_path: str, pairs: list, dst_path: str) -> None:
    img = cv2.imread(src_path)
    painted = np.array([p for p, g in pairs], np.float64)
    gray = np.array([g for p, g in pairs], np.float64)
    # Края кадра стоят на месте.
    edge = []
    for x in np.linspace(0, W - 1, 7):
        edge += [(x, 0.0), (x, H - 1.0)]
    for y in np.linspace(0, H - 1, 5)[1:-1]:
        edge += [(0.0, y), (W - 1.0, y)]
    edge = np.array(edge)
    gray = np.vstack([gray, edge])
    painted = np.vstack([painted, edge])
    # Обратное отображение: точка кадра → откуда брать в рисунке.
    f = RBFInterpolator(gray, painted - gray, kernel="thin_plate_spline", smoothing=1.0)
    step = 8
    gx, gy = np.meshgrid(np.arange(0, W + step, step), np.arange(0, H + step, step))
    q = np.stack([gx.ravel(), gy.ravel()], 1).astype(np.float64)
    d = f(q).reshape(gy.shape[0], gx.shape[1], 2)
    dx = cv2.resize(d[..., 0].astype(np.float32), (W + step, H + step), interpolation=cv2.INTER_CUBIC)[:H, :W]
    dy = cv2.resize(d[..., 1].astype(np.float32), (W + step, H + step), interpolation=cv2.INTER_CUBIC)[:H, :W]
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    out = cv2.remap(img, xx + dx, yy + dy, cv2.INTER_CUBIC, borderMode=cv2.BORDER_REFLECT)
    cv2.imwrite(dst_path, out)
    err = np.abs(f(gray[: len(pairs)]) - (painted[: len(pairs)] - gray[: len(pairs)])).max()
    print(dst_path, "pairs", len(pairs), "max fit err", round(float(err), 2))


if __name__ == "__main__":
    cfg = json.load(open(sys.argv[1]))
    g = json.load(open(cfg["gray_points"]))
    for job in cfg["jobs"]:
        pairs = [(tuple(p), tuple(g[k])) for k, p in job["points"].items()]
        warp(job["src"], pairs, job["dst"])
