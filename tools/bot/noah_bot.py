#!/usr/bin/env python3
"""Бот-тестер «Ноя»: играет арку без графики через Claude API и ищет пути, тупики и зависания.

Запуск (PowerShell, из корня проекта; ключ — переменная пользователя Windows NOAH_API_KEY):
    pip install anthropic
    python tools/bot/noah_bot.py --budget 2

Оплата — только API-кредиты: ключ берётся явно из NOAH_API_KEY. Переменную ANTHROPIC_API_KEY
не заводить (её подхватил бы Claude Code). Не запускать через Claude Code.

Что получается (папка bot_runs/<дата_время>/):
    report_author.md   — только числа: пути к исходам, тупики, зависания, неузнанные факты,
                         самая длинная серия жизней без награды. Это можно читать автору.
    report_details.md  — подробности С СОДЕРЖАНИЕМ серой арки: только для рабочего чата.
    candidates/*.json  — найденные жизни, кончившиеся исходом, в формате путей (не в paths/!).
    decisions.jsonl, godot.log, session_logs/ — сырьё.
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import random
import shutil
import socket
import subprocess
import sys
import time
from pathlib import Path

# USD за 1 млн токенов: обычный вход, запись в кэш (5 мин), чтение кэша, выход (platform.claude.com,
# декабрь 2026; Haiku — для запросов до 100 тыс. токенов, у бота они короче).
PRICES = {
    "claude-haiku-5-5": (0.10, 0.125, 0.01, 0.50),
    "claude-sonnet-5-5": (2.0, 2.5, 0.10, 10.0),
    "claude-opus-5-5": (4.0, 5.0, 0.20, 20.0),
    "claude-fable-5-2": (8.0, 10.0, 0.20, 40.0),
}
PROGRESS_KINDS = {"fact", "guess", "chain", "outcome", "relief"}


class Hang(Exception):
    """Игра не ответила вовремя."""


# --- игра ---------------------------------------------------------------------

class Game:
    def __init__(self, args: argparse.Namespace, run_dir: Path):
        self.args = args
        self.run_dir = run_dir
        self.proc: subprocess.Popen | None = None
        self.conn: socket.socket | None = None
        self.buf = b""

    def start(self) -> None:
        godot = shutil.which(self.args.godot) or self.args.godot
        srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        srv.bind(("127.0.0.1", 0))
        srv.listen(1)
        port = srv.getsockname()[1]
        cmd = [godot, "--headless", "--path", str(self.args.project), "-s", "res://tools/bot_server.gd", "--",
               "--port", str(port), "--dir", str(self.run_dir.resolve()), "--skill", str(self.args.skill)]
        if self.args.test_arc:
            cmd.append("--test-arc")
        log = open(self.run_dir / "godot.log", "ab")
        self.proc = subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL)
        srv.settimeout(self.args.start_timeout)
        try:
            self.conn, _ = srv.accept()
        except socket.timeout as e:
            self.kill()
            raise RuntimeError("Godot не подключился за %d с (см. godot.log)" % self.args.start_timeout) from e
        finally:
            srv.close()
        self.conn.settimeout(self.args.timeout)
        self.buf = b""

    def request(self, op: str, **kw) -> dict:
        assert self.conn is not None
        msg = dict(kw, op=op)
        self.conn.sendall((json.dumps(msg, ensure_ascii=False) + "\n").encode("utf-8"))
        deadline = time.time() + self.args.timeout
        while b"\n" not in self.buf:
            if time.time() > deadline:
                raise Hang(op)
            try:
                chunk = self.conn.recv(1 << 16)
            except socket.timeout as e:
                raise Hang(op) from e
            if not chunk:
                raise Hang(op + " (связь оборвалась)")
            self.buf += chunk
        line, self.buf = self.buf.split(b"\n", 1)
        return json.loads(line.decode("utf-8"))

    def kill(self) -> None:
        try:
            if self.conn:
                self.conn.close()
        finally:
            self.conn = None
            if self.proc and self.proc.poll() is None:
                self.proc.kill()
                self.proc.wait(timeout=10)
            self.proc = None

    def quit(self) -> None:
        try:
            self.request("quit")
        except Exception:
            pass
        self.kill()


# --- модель -------------------------------------------------------------------

TOOL = {
    "name": "act",
    "description": "Сделать ход: список шагов, игра выполнит их по порядку до первой неудачи.",
    "input_schema": {
        "type": "object",
        "properties": {
            "why": {"type": "string", "description": "Зачем этот ход, одна-две фразы."},
            "steps": {
                "type": "array",
                "description": "Шаги (1–8). Каждый — объект с одним ключом из списка в системных правилах.",
                "items": {"type": "object"},
            },
            "notes": {"type": "string", "description": "Твои заметки целиком заново (что узнал, гипотезы, план), до 1500 знаков. Пусто — оставить прежние."},
            "stuck": {"type": "boolean", "description": "true — не видишь, что делать дальше."},
        },
        "required": ["why", "steps"],
    },
}

SYSTEM = """Ты — тестировщик игры «Ной». Играешь без графики через текстовое состояние. Цель — пройти арку
разными способами и найти, где игра ломается.

Мир. Ной — 14-летний слуга в лагере наёмников. Когда он умирает, он возвращается в одну из точек
возврата (раньше смерти) и помнит всё, что узнал (журнал). Мир при этом откатывается. Арка кончается
одним из исходов; если ничего не сделать, ночью случается катастрофа и Ной гибнет. Смерть — это нормальный
инструмент разведки, но каждая смерть добавляет стресс; повторная смерть без нового стоит вдвое; при пределе —
срыв, при втором пределе — конец игры. Новая причина смерти при новом факте даёт очко навыка (карты).

Что полезно: узнавать факты (подслушивать, следить, смотреть, говорить), выяснять распорядки людей, понимать
причины событий (цепочки), находить действия, которые меняют мир, и разговоры с рычагами. Ловят там, где
нельзя (зоны: allowed / suspicious / forbidden; поручение даёт пропуск). Ночью темно, крадущегося не слышно.

Шаги хода (каждый — объект с одним ключом):
  {"near": "zone:<код>" | "npc:<код>" | "object:<код>" | [x, y]} — дойти и встать рядом;
  {"wait_until": "d2 23:00"}, {"wait": <минуты>} — ждать (время идёт, мир живёт);
  {"do": "<id кнопки>"} или {"do": "<id>", "dose": 0-100} — сделать действие из списка buttons;
  {"talk": "<код разговора, обычно код человека>"} — заговорить (человек должен быть рядом);
  {"say": "<id ответа>"} — ответ в разговоре; у узла без ответов — "<разговор>.<узел>.next";
  {"sneak": true|false}, {"run": true|false};
  {"cmd": "<команда>"} — команда как есть: откуп "bribe:give|promise|refuse"; бой "cmove:x,y", "cstab:<id>",
     "cpush:<id>", "cthrow:<id>" (или "cthrow:<id>,precise"), "chide", "cfree", "cface:<0-7>", "cuse:<предмет>,<действие>",
     "cgrab" (ответ на хватку), "cdodge:x,y" или "cdodge:no" (ответ на удар: поле blow), "cend" (кончить ход); взгляд "look:<0-7>";
  {"card": <номер>} — взять карту навыка после смерти;
  {"step": <N>} — прожить N шагов мира (8 шагов = 1 минута).
Время в игре стоит, пока открыт разговор, предложение откупа, карты или идёт твой ход в бою — тогда отвечай
на это в первую очередь. Ходы делай осмысленными блоками; не трать ходы на одно и то же.

Каждый ход вызывай инструмент act. В notes держи короткую память: что узнал, какие исходы и как уже
получены, что пробовать дальше. Если исход уже найден — ищи другой исход или другой путь к нему (другие
действия, другие разговоры, другая точка возврата). Если всё перепробовал и не видишь хода — stuck: true."""


def price_of(model: str, usage) -> float:
    pin, pwrite, pread, pout = PRICES.get(model, PRICES["claude-sonnet-5-5"])
    cw = getattr(usage, "cache_creation_input_tokens", 0) or 0
    cr = getattr(usage, "cache_read_input_tokens", 0) or 0
    return (usage.input_tokens * pin + cw * pwrite + cr * pread + usage.output_tokens * pout) / 1_000_000


class Brain:
    def __init__(self, args: argparse.Namespace, world_info: dict):
        self.args = args
        self.spent = 0.0
        self.calls = 0
        self.client = None
        if not args.fake:
            key = os.environ.get("NOAH_API_KEY", "")
            if not key:
                sys.exit("Нет переменной NOAH_API_KEY (ключ API бота). ANTHROPIC_API_KEY не используется.")
            try:
                import anthropic  # noqa: PLC0415
            except ImportError:
                sys.exit("Нужен пакет anthropic: pip install anthropic")
            self.client = anthropic.Anthropic(api_key=key)
        self.system = SYSTEM + "\n\nМир этой арки (коды):\n" + json.dumps(world_info, ensure_ascii=False)
        self.rng = random.Random(args.seed)

    def decide(self, model: str, user: str, state: dict) -> dict:
        if self.args.fake:
            return self._fake(state)
        msg = self.client.messages.create(
            model=model, max_tokens=1500,
            system=[{"type": "text", "text": self.system, "cache_control": {"type": "ephemeral"}}],
            tools=[TOOL], tool_choice={"type": "tool", "name": "act"},
            messages=[{"role": "user", "content": user}])
        self.calls += 1
        self.spent += price_of(model, msg.usage)
        for block in msg.content:
            if getattr(block, "type", "") == "tool_use" and block.name == "act":
                return dict(block.input)
        return {"why": "модель не вызвала act", "steps": [{"wait": 30}]}

    # Проверка протокола без API: простая политика.
    def _fake(self, state: dict) -> dict:
        r = self.rng
        if state.get("dialogue"):
            opts = state["dialogue"]["options"]
            sid = opts[-1]["id"] if opts else "%s.%s.next" % (state["dialogue"]["id"], state["dialogue"]["node"])
            return {"why": "ответ", "steps": [{"say": sid}]}
        if state.get("catch_offer"):
            return {"why": "откуп", "steps": [{"cmd": "bribe:refuse"}]}
        if state.get("cards"):
            return {"why": "карта", "steps": [{"card": 0}]}
        if state.get("combat"):
            c = state["combat"]
            if c.get("grab"):
                return {"why": "хватка", "steps": [{"cmd": "cgrab"}]}
            if c.get("blow"):
                x, y = c["blow"]["cells"][0]
                return {"why": "уворот", "steps": [{"cmd": "cdodge:%d,%d" % (x, y)}]}
            for u in c.get("units_seen", []):
                if u["side"] != "camp" and u.get("can_stab"):
                    return {"why": "удар", "steps": [{"cmd": "cstab:%s" % u["id"]}]}
            foes = [u for u in c.get("units_seen", []) if u["side"] != "camp"]
            if foes and r.random() < 0.7:
                x, y = foes[0]["cell"]
                return {"why": "к врагу", "steps": [{"cmd": "cmove:%d,%d" % (x, y)}, {"cmd": "cend"}]}
            return {"why": "ход", "steps": [{"cmd": "cend"}]}
        buttons = [b["id"] for b in state.get("buttons", []) if not b["id"].startswith("b:")]
        if buttons and r.random() < 0.4:
            return {"why": "кнопка", "steps": [{"do": r.choice(buttons)}]}
        zones = self.args._zones
        return {"why": "гуляю", "steps": [{"near": "zone:" + r.choice(zones)}, {"wait": r.choice([10, 30, 60])}]}


# --- прогон -------------------------------------------------------------------

def compact_state(s: dict) -> str:
    keep = dict(s)
    keep["journal"] = keep.get("journal", [])[-25:]
    return json.dumps(keep, ensure_ascii=False)


def compact_events(ev: list) -> list:
    return [e["t"] + " " + e["text"] for e in ev if e.get("kind") != "done" or len(ev) < 15][-25:]


def is_new_path(cand_keys: list, outcome: str, known: list) -> bool:
    """Путь новый, если ни один известный путь к этому исходу не держится на подмножестве его ключей."""
    cset = set(cand_keys)
    for p in known:
        if p["outcome"] != outcome:
            continue
        pk = {k for k in p["keys"] if k.startswith(("action:", "say:"))}
        if pk <= cset:
            return False
    return True


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--project", default=str(Path(__file__).resolve().parents[2]), help="корень проекта Godot")
    ap.add_argument("--godot", default="godot_console", help="консольный Godot (godot_console на Windows)")
    ap.add_argument("--budget", type=float, default=2.0, help="предел трат на прогон, USD")
    ap.add_argument("--decisions", type=int, default=400, help="предел ходов")
    ap.add_argument("--model", default="claude-haiku-5-5")
    ap.add_argument("--stuck-model", default="claude-sonnet-5-5", help="модель, когда застрял")
    ap.add_argument("--stuck-after", type=int, default=8, help="ходов без нового до подмоги")
    ap.add_argument("--seed", type=int, default=1, help="зерно прохождения")
    ap.add_argument("--skill", type=float, default=0.25, help="полоса броска и хватки, которую бот «попадает»")
    ap.add_argument("--timeout", type=int, default=180, help="с на ответ игры, дальше — зависание")
    ap.add_argument("--start-timeout", type=int, default=300, help="с на запуск Godot")
    ap.add_argument("--out", default="bot_runs", help="куда писать прогоны")
    ap.add_argument("--test-arc", action="store_true", help="играть заглушки тестов, а не арку игры")
    ap.add_argument("--fake", action="store_true", help="без API: простая политика (проверка связи)")
    args = ap.parse_args()
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")

    if not args.fake and not os.environ.get("NOAH_API_KEY"):
        sys.exit("Нет переменной NOAH_API_KEY (ключ API бота). ANTHROPIC_API_KEY не используется.")
    run_dir = Path(args.out) / dt.datetime.now().strftime("%Y%m%d_%H%M%S")
    (run_dir / "candidates").mkdir(parents=True, exist_ok=True)
    game = Game(args, run_dir)
    game.start()
    hello = game.request("hello")["info"]
    args._zones = [z["code"] for z in hello["zones"]]
    known_paths = list(hello["existing_paths"])
    world_info = {k: hello[k] for k in ("points", "zones", "people", "objects", "outcomes", "skills")}
    brain = Brain(args, world_info)

    log = open(run_dir / "decisions.jsonl", "a", encoding="utf-8")
    res = game.request("new_game", seed=args.seed)
    state = res["state"]
    history: list[dict] = []
    notes = ""
    life_steps: list = []
    candidates: list[dict] = []
    dead_ends: list[dict] = []
    hangs: list[dict] = []
    facts_seen: set = set()
    no_progress = 0
    boost = 0
    points = [p["id"] for p in hello["points"]]
    from_points: dict = {}
    t0 = time.time()

    def save_candidate() -> None:
        cand = game.request("candidate")["candidate"]
        if not cand:
            return
        new = is_new_path(cand["keys"], cand["outcome"], known_paths)
        n = sum(1 for c in candidates if c["outcome"] == cand["outcome"]) + 1
        cand.update({"_note": "Кандидат бота: проверить record_paths/test_paths, оставить в keys то, на чём держится.",
                     "new": new, "plan": list(life_steps)})
        name = "%s_%s_%d.json" % (cand["outcome"], cand["from"], n)
        (run_dir / "candidates" / name).write_text(json.dumps(cand, ensure_ascii=False, indent=1), encoding="utf-8")
        candidates.append({"file": name, "outcome": cand["outcome"], "from": cand["from"], "keys": cand["keys"], "new": new})
        known_paths.append({"outcome": cand["outcome"], "keys": cand["keys"], "from": cand["from"]})
        from_points[cand["from"]] = from_points.get(cand["from"], 0) + 1

    decision = 0
    try:
        while decision < args.decisions:
            if brain.spent >= args.budget:
                print("бюджет исчерпан: $%.3f" % brain.spent)
                break
            if state.get("limit"):
                dead_ends.append({"decision": decision, "why": "второй предел стресса — худший исход арки"})
                state = game.request("new_game", seed=args.seed + decision)["state"]
                life_steps = []
                continue
            if state.get("outcome"):
                save_candidate()
                # Дальше — с точки, откуда исходов найдено меньше всего (голова та же).
                point = min(points, key=lambda p: from_points.get(p, 0))
                state = game.request("rewind", point=point)["state"]
                life_steps = []
                notes += "\n[исход %s получен; ищи другой путь или другой исход, теперь с точки %s]" % (
                    candidates[-1]["outcome"] if candidates else "?", point)
                notes = notes[-1500:]
                continue
            decision += 1
            model = args.stuck_model if boost > 0 else args.model
            boost = max(0, boost - 1)
            user = "\n\n".join([
                "Заметки:\n" + (notes or "(пусто)"),
                "Уже найденные исходы и ключи путей (из данных и твои):\n" + json.dumps(
                    [{"outcome": p["outcome"], "from": p.get("from", ""), "keys": p["keys"]} for p in known_paths],
                    ensure_ascii=False),
                "Последние ходы:\n" + json.dumps(history[-6:], ensure_ascii=False),
                "Состояние сейчас:\n" + compact_state(state),
            ])
            choice = brain.decide(model, user, state)
            steps = choice.get("steps") or [{"wait": 10}]
            if choice.get("notes"):
                notes = str(choice["notes"])[:1500]
            try:
                res = game.request("act", steps=steps)
            except Hang as h:
                hangs.append({"decision": decision, "op": str(h), "steps": steps, "time": state.get("time")})
                game.kill()
                game.start()
                game.request("hello")
                loaded = game.request("load")
                state = loaded["state"] if loaded.get("ok") else game.request("new_game", seed=args.seed + decision)["state"]
                continue
            state = res["state"]
            events = res.get("events", [])
            died = any(r.get("died") for r in res.get("results", []))
            life_steps.extend([r["step"] for r in res.get("results", []) if r.get("ok")])
            if died:
                life_steps = []
            progress = any(e.get("kind") in PROGRESS_KINDS for e in events)
            for f in state.get("journal", []):
                facts_seen.add(f)
            if progress:
                no_progress = 0
            else:
                no_progress += 1
            if choice.get("stuck") or no_progress >= args.stuck_after:
                if boost == 0 and model == args.model:
                    boost = 2
                else:
                    dead_ends.append({"decision": decision, "why": "stuck" if choice.get("stuck") else "нет нового",
                                      "time": state.get("time"), "zone": state.get("noah", {}).get("zone"),
                                      "notes": notes[-400:], "buttons": [b["id"] for b in state.get("buttons", [])]})
                no_progress = 0
            errs = [r["error"] for r in res.get("results", []) if r.get("error")]
            history.append({"why": choice.get("why", ""), "steps": steps, "errors": errs, "events": compact_events(events)})
            log.write(json.dumps({"decision": decision, "model": model, "spent": round(brain.spent, 4), "choice": choice,
                                  "results": res.get("results"), "events": events, "time": state.get("time")},
                                 ensure_ascii=False) + "\n")
            log.flush()
            if decision % 10 == 0:
                print("ход %d, $%.3f, жизней %s, смертей %s, путей-кандидатов %d, тупиков %d, зависаний %d" % (
                    decision, brain.spent, state.get("lives_total"), state.get("deaths"), len(candidates),
                    len(dead_ends), len(hangs)))
        if state.get("outcome"):
            save_candidate()
        summary = game.request("summary")["summary"]
    finally:
        game.quit()
        log.close()

    write_reports(run_dir, args, hello, brain, decision, candidates, dead_ends, hangs, summary, time.time() - t0)
    print("готово: %s" % run_dir)
    return 0


def write_reports(run_dir: Path, args, hello: dict, brain: Brain, decisions: int, candidates: list, dead_ends: list,
                  hangs: list, summary: dict, seconds: float) -> None:
    outcomes = [o["id"] for o in hello["outcomes"]]
    by_outcome = {o: [c for c in candidates if c["outcome"] == o] for o in outcomes}
    unknown = sorted(set(summary["facts_all"]) - set(summary["facts_known"]))
    lg = summary.get("log", {})
    lines = [
        "# Бот-тестер — итог прогона (только числа)", "",
        "- Ходов: %d; потрачено: $%.3f из $%.2f; вызовов модели: %d; минут: %.1f" % (
            decisions, brain.spent, args.budget, brain.calls, seconds / 60),
        "- Жизней: %s; смертей: %s" % (summary.get("lives"), summary.get("deaths")),
        "- Исходов в арке: %d; найдено ботом: %d" % (len(outcomes), sum(1 for o in outcomes if by_outcome[o])),
    ]
    for i, o in enumerate(outcomes, 1):
        c = by_outcome[o]
        lines.append("  - исход %d: путей бота %d, из них новых (несводимых к известным) %d" % (
            i, len(c), sum(1 for x in c if x["new"])))
    lines += [
        "- Тупиков: %d; зависаний: %d" % (len(dead_ends), len(hangs)),
        "- Фактов: %d; бот не узнал: %d" % (len(summary["facts_all"]), len(unknown)),
        "- Самая длинная серия жизней без награды: %s (цель — не больше 2)" % lg.get("longest_without_reward", 0),
        "", "Подробности с содержанием арки — в report_details.md: автору не открывать.",
    ]
    (run_dir / "report_author.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    det = ["# Бот-тестер — подробности (СОДЕРЖАНИЕ СЕРОЙ АРКИ: только для рабочего чата)", "",
           "## Кандидаты путей", ""]
    for c in candidates:
        det.append("- %s: исход %s, точка %s, новый: %s, ключи: %s" % (c["file"], c["outcome"], c["from"], c["new"], ", ".join(c["keys"])))
    det += ["", "## Тупики", ""] + ["- " + json.dumps(d, ensure_ascii=False) for d in dead_ends]
    det += ["", "## Зависания", ""] + ["- " + json.dumps(h, ensure_ascii=False) for h in hangs]
    det += ["", "## Факты, которые бот не узнал", ""] + ["- " + f for f in unknown]
    det += ["", "## Итог лога сессии", "", "```", json.dumps(lg, ensure_ascii=False, indent=1), "```"]
    (run_dir / "report_details.md").write_text("\n".join(det) + "\n", encoding="utf-8")


if __name__ == "__main__":
    sys.exit(main())
