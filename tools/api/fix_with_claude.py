#!/usr/bin/env python3
"""Правки кода через Claude API (по умолчанию Opus 5.5, усилие xhigh) — на API-кредитах, не на подписке.

Скрипт сам работает с файлами проекта на этом компьютере: модель читает и правит файлы через инструменты
скрипта и гоняет тесты Godot (`godot_console`). Задачи — markdown-файл с пачками (`## Пачка N`).

Запуск (PowerShell, из корня проекта; ключ — переменная пользователя Windows NOAH_API_KEY):
    pip install anthropic
    python tools/api/fix_with_claude.py --tasks tools/api/tasks/fable_2026_12_11.md --budget 30

Оплата — только API-кредиты: ключ берётся явно из NOAH_API_KEY; ANTHROPIC_API_KEY не нужен и не читается.
Не запускать через Claude Code.

Что получается (папка api_runs/<дата_время>/):
    report.md        — по каждой пачке: ходы, траты, изменённые файлы, итог модели, полный прогон тестов;
    changed.json     — список изменённых и созданных файлов (по нему рабочий чат забирает правки в git);
    backup/          — исходные версии всех изменённых файлов (откат — скопировать обратно);
    transcript.jsonl — все ходы: что модель вызывала и что получила.
Git на этом компьютере не нужен: коммиты делает рабочий чат, забрав файлы из changed.json.
"""
from __future__ import annotations

import argparse
import datetime as dt
import fnmatch
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

# USD за 1 млн токенов: обычный вход, запись в кэш (5 мин), чтение кэша, выход (мысли считаются выходом).
PRICES = {
    "claude-opus-5-5": (4.0, 5.0, 0.20, 20.0),
    "claude-sonnet-5-5": (2.0, 2.5, 0.10, 10.0),
    "claude-haiku-5-5": (0.10, 0.125, 0.01, 0.50),
    "claude-fable-5-2": (8.0, 10.0, 0.20, 40.0),
}
SKIP_DIRS = {".godot", ".git", "addons", "api_runs", "bot_runs", "__pycache__", ".import"}
MAX_RESULT = 14000

TOOLS = [
    {"name": "list_files", "description": "Список файлов проекта по шаблону (glob от корня, например 'core/*.gd' или 'tests/**/*.gd').",
     "input_schema": {"type": "object", "properties": {"pattern": {"type": "string"}}, "required": ["pattern"]}},
    {"name": "read_file", "description": "Прочитать файл с номерами строк. start/end — строки с 1 (по умолчанию первые 800).",
     "input_schema": {"type": "object", "properties": {"path": {"type": "string"}, "start": {"type": "integer"}, "end": {"type": "integer"}},
                      "required": ["path"]}},
    {"name": "search", "description": "Поиск регулярным выражением (Python re) по файлам проекта; glob — какие файлы (по умолчанию '**/*.gd'). Вернёт путь:строка: текст.",
     "input_schema": {"type": "object", "properties": {"regex": {"type": "string"}, "glob": {"type": "string"}}, "required": ["regex"]}},
    {"name": "replace_in_file", "description": "Заменить точный кусок текста в файле. old должен встречаться ровно один раз (или задай all: true). Табуляции и переводы строк — как в файле.",
     "input_schema": {"type": "object", "properties": {"path": {"type": "string"}, "old": {"type": "string"}, "new": {"type": "string"}, "all": {"type": "boolean"}},
                      "required": ["path", "old", "new"]}},
    {"name": "write_file", "description": "Создать файл или переписать его целиком.",
     "input_schema": {"type": "object", "properties": {"path": {"type": "string"}, "content": {"type": "string"}}, "required": ["path", "content"]}},
    {"name": "run_godot", "description": "Запустить godot_console из корня проекта с аргументами (без самого слова godot_console). Примеры: '--headless --import'; '--headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gselect=test_combat.gd -gexit'; '--headless -s res://tools/rebuild_snapshots.gd'; '--headless --path . --quit-after 60'. Вернёт конец вывода.",
     "input_schema": {"type": "object", "properties": {"args": {"type": "string"}, "timeout": {"type": "integer", "description": "секунд, по умолчанию 900"}},
                      "required": ["args"]}},
]

SYSTEM = """Ты — опытный инженер Godot 4 (GDScript со строгими типами) и чинишь прототип игры «Ной» по списку задач.
Работаешь только через инструменты: читаешь и правишь файлы проекта, гоняешь Godot без графики. Git нет —
коммиты потом сделает рабочий чат, поэтому просто оставляй файлы в рабочем состоянии.

Перед первой правкой прочитай CLAUDE.md (правила проекта: детерминизм, два слоя WorldState/Head, вся логика —
в World.step(), случайность только через Rng, строгие типы, сюжет и тексты — в данных), раздел docs/code-notes.md
той системы, которую трогаешь (как она устроена в коде), и нужные места кода.
Каждую задачу: найди место, исправь минимально и правильно, добавь или поправь тест GUT, прогони тесты
затронутых систем (-gselect=test_x.gd). После правки данных любой арки — '--headless -s res://tools/rebuild_snapshots.gd',
потом '--headless -s res://tools/record_paths.gd'. В конце пачки — полный прогон тестов
('--headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit') и запуск игры ('--headless --path . --quit-after 60'):
ошибок быть не должно, проходит не меньше тестов, чем до тебя.

data/grey/ — арка, которую автор ещё не играл: её содержание (сюжет, события, реплики) не пересказывай в
итоге и комментариях. Без нужды её не трогай.

Если задача оказалась неверной или исправление ломает что-то важное — не делай силой, объясни в итоге.
Когда пачка готова, ответь без вызова инструментов: итог по-русски, коротко — по каждой задаче одна строка
(сделано / не сделано и почему, какой тест), итог полного прогона тестов. Это читает автор."""


class Workspace:
    def __init__(self, root: Path, run_dir: Path, godot: str):
        self.root = root.resolve()
        self.run_dir = run_dir
        self.godot = godot
        self.changed: dict[str, str] = {}  # путь -> "modified" | "created"

    def _path(self, rel: str) -> Path:
        p = (self.root / rel).resolve()
        if self.root not in p.parents and p != self.root:
            raise ValueError("путь вне проекта: %s" % rel)
        return p

    def _rel(self, p: Path) -> str:
        return p.relative_to(self.root).as_posix()

    def _backup(self, p: Path) -> None:
        rel = self._rel(p)
        if rel in self.changed:
            return
        if p.exists():
            dst = self.run_dir / "backup" / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(p, dst)
            self.changed[rel] = "modified"
        else:
            self.changed[rel] = "created"
        (self.run_dir / "changed.json").write_text(json.dumps(self.changed, ensure_ascii=False, indent=1), encoding="utf-8")

    def list_files(self, pattern: str) -> str:
        out = []
        for p in sorted(self.root.glob(pattern)):
            if p.is_file() and not (set(p.relative_to(self.root).parts) & SKIP_DIRS):
                out.append(self._rel(p))
        return "\n".join(out[:1500]) or "(ничего)"

    def read_file(self, path: str, start: int = 1, end: int = 0) -> str:
        p = self._path(path)
        lines = p.read_text(encoding="utf-8", errors="replace").split("\n")
        start = max(1, start or 1)
        end = end or min(len(lines), start + 799)
        body = "\n".join("%5d\t%s" % (i, lines[i - 1]) for i in range(start, min(end, len(lines)) + 1))
        return "%s (строк %d)\n%s" % (path, len(lines), body)

    def search(self, regex: str, glob: str = "**/*.gd") -> str:
        rx = re.compile(regex)
        out = []
        for p in sorted(self.root.glob(glob)):
            if not p.is_file() or set(p.relative_to(self.root).parts) & SKIP_DIRS:
                continue
            try:
                for i, line in enumerate(p.read_text(encoding="utf-8", errors="replace").split("\n"), 1):
                    if rx.search(line):
                        out.append("%s:%d: %s" % (self._rel(p), i, line.strip()[:220]))
                        if len(out) >= 300:
                            return "\n".join(out) + "\n…(больше 300 совпадений, уточни)"
            except OSError:
                continue
        return "\n".join(out) or "(не найдено)"

    def replace_in_file(self, path: str, old: str, new: str, all: bool = False) -> str:  # noqa: A002
        p = self._path(path)
        text = p.read_text(encoding="utf-8")
        n = text.count(old)
        if n == 0:
            return "ОШИБКА: кусок не найден в %s (проверь табуляции и переводы строк; прочитай файл заново)" % path
        if n > 1 and not all:
            return "ОШИБКА: кусок встречается %d раз в %s — расширь его или задай all: true" % (n, path)
        self._backup(p)
        p.write_text(text.replace(old, new) if all else text.replace(old, new, 1), encoding="utf-8", newline="")
        return "заменено (%d) в %s" % (n if all else 1, path)

    def write_file(self, path: str, content: str) -> str:
        p = self._path(path)
        self._backup(p)
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(content, encoding="utf-8", newline="")
        return "записано: %s (%d строк)" % (path, content.count("\n") + 1)

    def run_godot(self, args: str, timeout: int = 900) -> str:
        argv = [self.godot] + args.split()
        if any(a in ("&&", "||", "|", ";", ">", "<") for a in argv):
            return "ОШИБКА: только аргументы godot_console, без цепочек команд"
        t0 = time.time()
        try:
            r = subprocess.run(argv, cwd=self.root, capture_output=True, text=True, encoding="utf-8", errors="replace",
                               timeout=timeout or 900, stdin=subprocess.DEVNULL)
            out = (r.stdout or "") + (r.stderr or "")
            code = r.returncode
        except subprocess.TimeoutExpired as e:
            out = (e.stdout or "") if isinstance(e.stdout, str) else ""
            code = "timeout"
        # Godot пишет то, что изменил сам (снимки, пути, .uid): отметим изменённые файлы для отчёта.
        self._scan_after_run(t0)
        tail = out[-MAX_RESULT:]
        return "код выхода %s, %.0f с\n%s" % (code, time.time() - t0, tail)

    def _scan_after_run(self, t0: float) -> None:
        for sub in ("data", "tests", "core", "scenes", "tools", "docs"):
            base = self.root / sub
            if not base.exists():
                continue
            for p in base.rglob("*"):
                if p.is_file() and p.stat().st_mtime >= t0 - 1 and not (set(p.relative_to(self.root).parts) & SKIP_DIRS):
                    rel = self._rel(p)
                    if rel not in self.changed:
                        self.changed[rel] = "by_godot"
        (self.run_dir / "changed.json").write_text(json.dumps(self.changed, ensure_ascii=False, indent=1), encoding="utf-8")

    def call(self, name: str, args: dict) -> tuple[str, bool]:
        try:
            fn = getattr(self, name)
            res = fn(**args)
            return res[:MAX_RESULT * 2] if name == "read_file" else res[:MAX_RESULT], res.startswith("ОШИБКА")
        except Exception as e:  # noqa: BLE001
            return "ОШИБКА: %s: %s" % (type(e).__name__, e), True


LOG_FILE: list = []


def log(text: str) -> None:
    """Печать в окно и в console.log прогона (чтобы ход работы было видно и без окна)."""
    print(text, flush=True)
    if LOG_FILE:
        with open(LOG_FILE[0], "a", encoding="utf-8") as f:
            f.write(dt.datetime.now().strftime("%H:%M:%S ") + text + "\n")


def keep_awake() -> None:
    """Windows: не давать компьютеру уснуть и экрану погаснуть и заблокироваться, пока скрипт работает
    (снимается само при выходе). Экран нужен, чтобы рабочий чат мог запустить следующий прогон."""
    if sys.platform == "win32":
        try:
            import ctypes  # noqa: PLC0415
            ctypes.windll.kernel32.SetThreadExecutionState(0x80000000 | 0x00000001 | 0x00000002)
        except Exception:  # noqa: BLE001
            pass


def price(model: str, u) -> float:
    pin, pw, pr, pout = PRICES.get(model, PRICES["claude-opus-5-5"])
    cw = getattr(u, "cache_creation_input_tokens", 0) or 0
    cr = getattr(u, "cache_read_input_tokens", 0) or 0
    return (u.input_tokens * pin + cw * pw + cr * pr + u.output_tokens * pout) / 1_000_000


def _btype(b) -> str:
    return b.get("type", "") if isinstance(b, dict) else getattr(b, "type", "")


def strip_thinking(messages: list) -> int:
    """Убрать мысли из прошлых ответов модели. Мысль привязана к тексту разговора до неё: после правки
    старых сообщений API отвергает её (400 «Invalid signature in thinking block»). Убрать — можно."""
    n = 0
    for m in messages:
        if m["role"] == "assistant" and isinstance(m["content"], list):
            kept = [b for b in m["content"] if _btype(b) not in ("thinking", "redacted_thinking")]
            n += len(m["content"]) - len(kept)
            m["content"] = kept or [{"type": "text", "text": "(…)"}]
    return n


def trim_old_results(messages: list, keep: int) -> int:
    """Заменить пометкой результаты инструментов старше последних keep ходов (модель может перечитать файл).
    После этого мысли прошлых ответов недействительны — они убираются (strip_thinking)."""
    users = [m for m in messages if m["role"] == "user" and isinstance(m["content"], list)]
    n = 0
    for m in users[:-keep]:
        for c in m["content"]:
            if isinstance(c, dict) and c.get("type") == "tool_result" and len(str(c.get("content", ""))) > 300:
                c["content"] = "[старый результат убран ради места — если нужен, вызови инструмент снова]"
                n += 1
    if n:
        strip_thinking(messages)
    return n


def split_packs(text: str) -> tuple[str, list[tuple[str, str]]]:
    parts = re.split(r"^## ", text, flags=re.M)
    head = parts[0]
    packs = []
    for p in parts[1:]:
        title, _, body = p.partition("\n")
        packs.append((title.strip(), body.strip()))
    return head.strip(), packs


def tests_summary(out: str) -> str:
    keep = [l for l in out.split("\n") if re.search(r"^(Tests|Passing Tests|Failing Tests|Risky/Pending|Asserts)\s", l.strip())]
    fails = [l.strip() for l in out.split("\n") if "[Failed]" in l][:20]
    return "\n".join(keep + fails) or out[-1500:]


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--tasks", required=True, help="markdown с пачками задач (## Пачка …)")
    ap.add_argument("--packs", default="", help="какие пачки делать, через запятую (по умолчанию все), например 1,2")
    ap.add_argument("--budget", type=float, default=30.0, help="предел трат на весь запуск, USD")
    ap.add_argument("--model", default="claude-opus-5-5")
    ap.add_argument("--effort", default="xhigh", choices=["low", "medium", "high", "xhigh", "max"])
    ap.add_argument("--max-turns", type=int, default=200, help="предел ходов модели на пачку")
    ap.add_argument("--trim-at", type=int, default=250000,
                    help="контекст больше стольких токенов — старые результаты инструментов заменяются пометкой (дешевле каждый ход)")
    ap.add_argument("--godot", default="godot_console")
    ap.add_argument("--project", default=str(Path(__file__).resolve().parents[2]))
    ap.add_argument("--out", default="api_runs")
    ap.add_argument("--note", default="", help="добавить к задачам пачки (например, что уже сделано прошлым прогоном)")
    ap.add_argument("--note-file", default="", help="то же из файла")
    ap.add_argument("--no-final-tests", action="store_true", help="не гонять полный прогон тестов после пачки (для проверки скрипта)")
    args = ap.parse_args()
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    key = os.environ.get("NOAH_API_KEY", "")
    if not key:
        sys.exit("Нет переменной NOAH_API_KEY (ключ API). ANTHROPIC_API_KEY не используется.")
    try:
        import anthropic  # noqa: PLC0415
    except ImportError:
        sys.exit("Нужен пакет anthropic: pip install -U anthropic")
    godot = shutil.which(args.godot) or args.godot
    if not shutil.which(godot):
        sys.exit("Не найден %s — укажи путь: --godot C:\\Godot\\godot_console.exe" % args.godot)
    client = anthropic.Anthropic(api_key=key, max_retries=6, timeout=1800)

    root = Path(args.project)
    run_dir = Path(args.out) / dt.datetime.now().strftime("%Y%m%d_%H%M%S")
    run_dir.mkdir(parents=True, exist_ok=True)
    # Копии скриптов в backup/ — с теми же class_name: без .gdignore Godot при сканировании
    # (--import, редактор) путает с ними настоящие классы, и ядро перестаёт собираться.
    (run_dir.parent / ".gdignore").touch(exist_ok=True)
    ws = Workspace(root, run_dir, godot)
    LOG_FILE.append(run_dir / "console.log")
    keep_awake()
    log("прогон %s: %s, усилие %s, предел $%.2f" % (run_dir, args.model, args.effort, args.budget))
    head, packs = split_packs(Path(args.tasks).read_text(encoding="utf-8"))
    want = {int(x) for x in args.packs.split(",") if x.strip()} if args.packs else set(range(1, len(packs) + 1))
    transcript = open(run_dir / "transcript.jsonl", "a", encoding="utf-8")
    report = ["# Правки через API — %s, %s, усилие %s" % (dt.datetime.now().strftime("%d.%m.%Y %H:%M"), args.model, args.effort), ""]
    spent = 0.0
    system = [{"type": "text", "text": SYSTEM, "cache_control": {"type": "ephemeral"}}]

    stopped = False
    for n, (title, body) in enumerate(packs, 1):
        if n not in want or stopped:
            continue
        if "(сделана)" in title:
            report.append("## %s\n\nПропущена: уже сделана.\n" % title)
            continue
        if spent >= args.budget:
            report.append("## %s\n\nНе начата: бюджет исчерпан.\n" % title)
            continue
        log("== %s" % title)
        before = len(ws.changed)
        note = args.note
        if args.note_file:
            note = (note + "\n" + Path(args.note_file).read_text(encoding="utf-8")).strip()
        prompt = head + "\n\n## " + title + "\n" + body + ("\n\n" + note if note else "")
        messages: list = [{"role": "user", "content": [{"type": "text", "text": prompt}]}]
        marked: dict | None = None
        final = ""
        turns = 0
        pack_cost = 0.0
        while turns < args.max_turns:
            if spent >= args.budget:
                final = "(остановлено: бюджет $%.2f исчерпан)" % args.budget
                break
            turns += 1
            # Кэш: системный промт и всё до последнего сообщения (одна подвижная отметка).
            last = messages[-1]["content"][-1]
            if marked is not None and marked is not last:
                marked.pop("cache_control", None)
            last["cache_control"] = {"type": "ephemeral"}
            marked = last
            try:
                msg = None
                for attempt in range(5):
                    try:
                        with client.messages.stream(model=args.model, max_tokens=128000, system=system, tools=TOOLS,
                                                    messages=messages, extra_body={"output_config": {"effort": args.effort}}) as stream:
                            msg = stream.get_final_message()
                        break
                    except anthropic.BadRequestError as e:
                        if "signature" not in str(e) or strip_thinking(messages) == 0:
                            raise
                        log("  мысли прошлых ответов не приняты — убраны, повтор хода")
                    except (anthropic.APIConnectionError, anthropic.APITimeoutError, anthropic.RateLimitError,
                            anthropic.InternalServerError) as e:
                        # Обрыв связи, перегрузка, предел частоты — подождать и повторить ход (не больше 4 раз).
                        if attempt == 4:
                            raise
                        wait = 15 * (2 ** attempt)
                        log("  связь: %s — повтор через %d с" % (type(e).__name__, wait))
                        time.sleep(wait)
                if msg is None:
                    raise RuntimeError("ход не удался после повторов")
            except KeyboardInterrupt:
                final = "(остановлено вручную)"
                stopped = True
                break
            except Exception as e:  # noqa: BLE001
                final = "(ошибка API: %s: %s)" % (type(e).__name__, str(e)[:500])
                log("  " + final)
                break
            cost = price(args.model, msg.usage)
            spent += cost
            pack_cost += cost
            calls = [b for b in msg.content if getattr(b, "type", "") == "tool_use"]
            text = "\n".join(b.text for b in msg.content if getattr(b, "type", "") == "text")
            log("  ход %d: $%.2f (всего $%.2f), инструментов %d: %s" % (turns, cost, spent, len(calls), ", ".join(c.name for c in calls)))
            if msg.stop_reason == "max_tokens":
                # Ответ оборвался (вызов инструмента мог остаться недописанным) — выбросить его и попросить короче.
                note = {"type": "text", "text": "Твой прошлый ответ оборвался на пределе длины и не принят. Делай за один ход меньше."}
                if any(isinstance(c, dict) and c.get("type") == "tool_result" for c in messages[-1]["content"]):
                    messages[-1]["content"].append(note)
                else:
                    messages.append({"role": "assistant", "content": [{"type": "text", "text": "(оборвано)"}]})
                    messages.append({"role": "user", "content": [note]})
                continue
            messages.append({"role": "assistant", "content": msg.content})
            if msg.stop_reason != "tool_use" or not calls:
                final = text
                break
            results = []
            for c in calls:
                out, err = ws.call(c.name, dict(c.input))
                results.append({"type": "tool_result", "tool_use_id": c.id, "content": out, "is_error": err})
                transcript.write(json.dumps({"pack": n, "turn": turns, "tool": c.name, "input": c.input, "error": err,
                                             "result": out[:2000]}, ensure_ascii=False) + "\n")
            transcript.flush()
            messages.append({"role": "user", "content": results})
            ctx = msg.usage.input_tokens + (getattr(msg.usage, "cache_read_input_tokens", 0) or 0) + \
                (getattr(msg.usage, "cache_creation_input_tokens", 0) or 0)
            if ctx > args.trim_at:
                trimmed = trim_old_results(messages, keep=16)
                log("  контекст %d токенов — убрано старых результатов: %d" % (ctx, trimmed))
        # Проверка без модели: полный прогон тестов.
        if args.no_final_tests or stopped:
            full = "(полный прогон пропущен: --no-final-tests)"
        else:
            log("  полный прогон тестов…")
            full = ws.run_godot("--headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit", 1800)
        files = sorted(list(ws.changed.keys())[before:])
        report += ["## %s" % title, "", "- Ходов: %d; потрачено: $%.2f" % (turns, pack_cost),
                   "- Изменено файлов: %d" % len(files), "", "### Итог модели", "", final.strip() or "(нет)", "",
                   "### Полный прогон тестов после пачки", "", "```", tests_summary(full), "```", "",
                   "<details><summary>Файлы</summary>", ""] + ["- `%s` (%s)" % (f, ws.changed[f]) for f in files] + ["", "</details>", ""]
        (run_dir / "report.md").write_text("\n".join(report) + "\n", encoding="utf-8")
    report.insert(1, "Всего потрачено: $%.2f из $%.2f. Откат — `backup/`, список правок — `changed.json`." % (spent, args.budget))
    (run_dir / "report.md").write_text("\n".join(report) + "\n", encoding="utf-8")
    transcript.close()
    log("готово: %s (потрачено $%.2f)" % (run_dir, spent))
    return 0


if __name__ == "__main__":
    sys.exit(main())
