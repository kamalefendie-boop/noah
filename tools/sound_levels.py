"""Ровная громкость вариантов одного звука (#551): python tools/sound_levels.py

Меряет каждый файл assets/sound на слух (A-взвешивание, громчайшие 100 мс) и пишет в
data/sound_levels.json, на сколько дБ его поправить до середины своего события. Файлы не меняет.
Нужны numpy и ffmpeg. Музыка и фон (один файл на событие) поправок не получают.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
SOUND = ROOT / "assets" / "sound"
RATE = 44100
LIMIT = 10.0  # больше не поправлять: лучше заменить файл
PEAK_MAX = 3.0  # пик файла с поправкой, дБ


def load(path: Path) -> np.ndarray:
    cmd = ["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"]
    return np.frombuffer(subprocess.run(cmd, capture_output=True, check=True).stdout, np.float32)


def a_weight(f: np.ndarray) -> np.ndarray:
    f2 = f ** 2
    low = np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2))
    return 1.2589 * 12194 ** 2 * f2 ** 2 / ((f2 + 20.6 ** 2) * low * (f2 + 12194 ** 2) + 1e-20)


def level(a: np.ndarray) -> float:
    n = len(a) + RATE // 10
    b = np.fft.irfft(np.fft.rfft(a, n) * a_weight(np.fft.rfftfreq(n, 1 / RATE)), n)
    w = min(RATE // 10, len(b))
    return float(10 * np.log10(np.convolve(b ** 2, np.ones(w) / w, "valid").max() + 1e-12))


def main() -> int:
    groups: dict = {}
    for p in sorted(SOUND.rglob("*")):
        if p.suffix.lower() in (".ogg", ".wav", ".mp3"):
            groups.setdefault(re.sub(r"_\d+$", "", p.stem), []).append(p)
    out: dict = {}
    for event, paths in sorted(groups.items()):
        if len(paths) < 2:
            continue
        clips = {p.name: load(p) for p in paths}
        levels = {n: level(a) for n, a in clips.items()}
        middle = float(np.median(list(levels.values())))
        for name, a in clips.items():
            peak = 20 * np.log10(np.abs(a).max() + 1e-9)
            trim = min(max(middle - levels[name], -LIMIT), LIMIT, PEAK_MAX - peak)
            if abs(trim) >= 1.0:
                out[name] = round(float(trim), 1)
    note = "Поправка громкости файла, дБ: варианты одного события звучат ровно. Пишет tools/sound_levels.py."
    text = json.dumps({"_note": note, "files": out}, ensure_ascii=False, indent="\t") + "\n"
    (ROOT / "data" / "sound_levels.json").write_text(text, encoding="utf-8", newline="\n")
    print(f"Файлов с поправкой: {len(out)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
