"""Общая очередь рабочих чатов. Python 3.9+, Git. Рабочие файлы и индекс не меняются."""
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import uuid
from datetime import datetime, timezone

REF = "refs/heads/codex/agent-board"
STATES = {"free": "Свободно", "active": "В работе", "review": "На ревью",
          "blocked": "Пауза", "done": "Готово"}
COMMANDS = ("status", "whoami", "register", "claim", "block", "resume",
            "review", "release", "handoff", "recover", "done", "scope",
            "reserve", "unreserve", "merge", "unmerge", "drop", "prune")
# Места PR раздельные (решение автора 16.12.2026): Codex работает на ноутбуке автора,
# чаты Claude — в облаке, и друг друга они не ждут.
PR_LIMITS = {"codex": 3, "claude": 5}  # решение автора 16 декабря 2026: у Claude пять мест
KIND_NAMES = {"codex": "Codex", "claude": "Claude"}


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def git(*args, data=None):
    p = subprocess.run(["git", *args], input=data, stdout=subprocess.PIPE,
                       stderr=subprocess.PIPE, timeout=100,
                       env=dict(os.environ, GIT_TERMINAL_PROMPT="0"))
    if p.returncode:
        raise ValueError("git " + args[0] + " не выполнен. Проверьте доступ и повторите status.")
    return p.stdout.decode("utf-8").strip()


def origin():
    names = set()
    for flag in ([], ["--push"]):
        url = git("remote", "get-url", *flag, "--all", "origin")
        match = re.fullmatch(r"(?:https://github\.com/|git@github\.com:|ssh://git@github\.com/)"
                             r"([\w.-]+/[\w.-]+?)(?:\.git)?", url, re.I)
        require(match, "Нужен один origin на GitHub без встроенных данных входа.")
        names.add(match[1].lower())
    require(len(names) == 1, "Адреса чтения и записи не совпадают.")
    return names.pop()


def identity():
    session = os.getenv("CODEX_THREAD_ID") or os.getenv("AGENT_SESSION")
    require(session, "Задайте AGENT_SESSION один раз для чата.")
    return ("codex-" if os.getenv("CODEX_THREAD_ID") else "agent-") + hashlib.sha256(
        session.encode()).hexdigest()[:16]


def read_board():
    head = git("ls-remote", "--exit-code", "origin", REF).split()[0]
    git("fetch", "--no-tags", "--no-write-fetch-head", "origin", REF)
    board = json.loads(git("show", head + ":tasks.json"))
    require(board["version"] in (1, 2) and board["repo"] == origin(), "Чужая очередь или версия.")
    return head, board


def waiting(board, row):
    return [key for key in row.get("after", [])
            if key in board["tasks"] and board["tasks"][key]["state"] != "done"]


def remove(board, key):
    """Закрытая задача уходит с доски (решение автора 17.12.2026): строка и ссылки на неё в after."""
    del board["tasks"][key]
    for row in board["tasks"].values():
        if key in row.get("after", []):
            row["after"] = [k for k in row["after"] if k != key]


def holders(board, field):
    return [key for key, row in board["tasks"].items() if row.get(field)]


def kind(owner):
    # Вид исполнителя по ID из whoami: codex-… — Codex, остальные чаты — Claude.
    return "codex" if str(owner or "").startswith("codex-") else "claude"


def slots_of(board, who):
    return [key for key in holders(board, "slot") if kind(board["tasks"][key].get("owner")) == who]


def slot_free(board, who):
    return len(slots_of(board, who)) < PR_LIMITS[who]


def render(board):
    url = "https://github.com/" + board["repo"]
    lines = ["# " + board["name"] + " · Задачи агентов", "",
             "Скажи чату «Возьми " + board["prefix"] + "-NNN», подставив код из таблицы. "
             "По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».", "",
             "Состояние меняет команда из [инструкции](" + url + "/blob/" +
             board["guide"] + "/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.", ""]
    if board["version"] == 2:
        parts = []
        for who in PR_LIMITS:
            slots = slots_of(board, who)
            parts.append(f"{KIND_NAMES[who]} {len(slots)}/{PR_LIMITS[who]}" +
                         (": " + ", ".join(slots) if slots else ""))
        lines += ["Места PR · " + " · ".join(parts) + " · Слияние и проверка main — " +
                  (", ".join(holders(board, "merging")) or "свободно"), "",
                  "Для старых рабочих копий возьмите клиент очереди из свежей main.", ""]
    lines += ["| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |",
              "|---|---|---|---|---|"]
    for key, row in board["tasks"].items():
        deps = waiting(board, row)
        state = STATES[row["state"]]
        if deps:
            state += " · ждёт " + ", ".join(deps)
        elif row["state"] == "free" and row.get("manual"):
            state = "По согласованию"
        details = []
        if row.get("pr"):
            details.append(f"[PR #{row['pr']}]({url}/pull/{row['pr']})")
        details.extend(filter(None, [row.get("note"), ", ".join(row.get("areas", []))]))
        link = f"[{key}]({url}/issues/{row['issue']})"
        for alias in row.get("also", []):
            link += f" + [#{alias}]({url}/issues/{alias})"
        lines.append(f"| {link} | {row['title']} | {state} | {row.get('owner','—')} | "
                     + " · ".join(details) + " |")
    return "\n".join(lines) + "\n"


def publish(parent, board, message):
    # Отдельная ветка хранит только реестр и его представление. В индекс проекта не пишем.
    require(board["repo"] == origin(), "Проверьте origin.")
    entries = []
    for filename, text in [("README.md", render(board)),
                           ("tasks.json", json.dumps(board, ensure_ascii=False, indent=2) + "\n")]:
        blob = git("hash-object", "-w", "--stdin", data=text.encode())
        entries.append(f"100644 blob {blob}\t{filename}\n")
    tree = git("mktree", data="".join(entries).encode())
    # Два параллельных запроса на одном родителе получают разные SHA.
    parents = ["-p", parent] if parent else []
    commit = git("commit-tree", tree, *parents, "-m", message + " " + uuid.uuid4().hex[:10])
    git("push", "--porcelain", "origin", commit + ":" + REF)
    return commit


def clean(value):
    require(value and value.strip() and len(value) <= 150 and
            not re.search(r"[\x00-\x1f|<>@\[\]\x60]", value), "Нужен короткий однострочный текст.")
    return value.strip()


def overlap(a, b):
    return a == b or a.startswith(b + "/") or b.startswith(a + "/")


def checked_areas(board, key, paths):
    areas = list(dict.fromkeys(clean(a).replace('\\', '/').rstrip('/').lower() for a in paths))
    require(areas and all(re.fullmatch(r"[\w.-]+(?:/[\w.-]+)*", a) and
                          not set(a.split('/')) & {'.', '..'} for a in areas),
            "Укажите --area с путём от корня проекта, без масок.")
    for other, job in board["tasks"].items():
        if other == key or job["state"] in ("done", "free"):
            continue
        for path in areas:
            for held in job.get("areas", []):
                require(not overlap(path, held.lower()), f"Пересечение с {other} на пути {held}")
    return areas


def enable_parallel(board):
    # Переход с первой версии. Старый клиент откажется писать в новую доску.
    rows = board["tasks"]
    existing = [row for row in rows.values() if row.get("pr") and
                row.get("owner", "").startswith(("codex-", "agent-")) and row["state"] != "done"]
    for who in PR_LIMITS:
        require(sum(kind(row.get("owner")) == who for row in existing) <= PR_LIMITS[who],
                "Сверьте открытые PR перед переходом.")
    for row in existing:
        row["slot"] = True
    # Уточняем уже согласованную зависимость подключения, сохраняя бронь и заметку.
    locator = rows.get("NO-037")
    if locator and locator["state"] == "blocked" and "NO-035" in rows:
        after = locator.setdefault("after", [])
        if "NO-035" not in after:
            after.append("NO-035")
    board.update(version=2, guide="main")


def change(board, args, owner):
    key, op = args.key, args.command
    rows = board["tasks"]
    require(key and re.fullmatch(board["prefix"] + r"-\d{3,}", key), "Проверьте игру и код.")
    parallel = board["version"] == 2
    require(parallel or op not in ("reserve", "unreserve", "merge", "unmerge"),
            "Дождитесь перехода очереди на параллельную работу.")
    require(not args.parallel or (op == "done" and not parallel and args.green and
                                  board["prefix"] == "NO" and key == "NO-048"),
            "Переход выполняется при закрытии NO-048 после зелёного main.")
    require(not args.area or op in ("claim", "scope", "block", "resume", "review"),
            "Для смены путей используйте scope.")
    if op == "register":
        require(key == f"{board['prefix']}-{int(key.split('-')[1]):03}", "Неверный формат кода.")
        require(key not in rows and args.issue and args.issue > 0, "Нужны новый код и номер Issue.")
        require(not any(args.issue in [r["issue"], *r.get("also", [])] for r in rows.values()), "Issue уже в очереди.")
        require(all(k in rows for k in args.after), "Неизвестная зависимость.")
        if board["prefix"] == "NO":
            require(key == f"NO-{args.issue:03}", "В Ное код равен номеру Issue.")
        rows[key] = dict(title=clean(args.title), issue=args.issue, after=args.after,
                         manual=args.manual, state="free")
        return
    require(key in rows, "Задача не зарегистрирована. Проверьте также связанные номера в реестре.")
    row = rows[key]
    if op == "drop":
        # Задача без работы — Issue закрыт или влит в другую (решение автора 17.12.2026).
        require(args.closed and row["state"] == "free", "Убрать можно только свободную задачу с закрытым Issue (--closed).")
        remove(board, key)
        return
    if op == "recover":
        require(args.approved and row["state"] in ("active", "review", "blocked"),
                "Для передачи без прежнего чата нужно прямое согласие автора.")
        row.update(owner=owner, note=clean(args.note))
    elif op == "claim":
        require(row["state"] == "free", "Задача недоступна. См. status.")
        require(not waiting(board, row), "Сначала завершите зависимости.")
        require(not row.get("manual") or args.approved, "Нужно согласование с автором.")
        areas = checked_areas(board, key, args.area)
        row.update(state="active", owner=owner, areas=areas, note="")
    else:
        require(row.get("owner") == owner and row["state"] in ("active", "review", "blocked"),
                "Задача закреплена за другим чатом или уже закрыта.")
        require(not row.get("merging") or op in ("done", "unmerge", "handoff"),
                "Сначала завершите слияние или отмените бронь слияния.")
        if op in ("scope", "resume", "reserve", "review", "merge"):
            require(not waiting(board, row), "Сначала завершите зависимости.")
            areas = checked_areas(board, key, args.area or row.get("areas", []))
        if op == "handoff":
            require(re.fullmatch(r"(codex|agent)-[a-f0-9]{16}", args.to or ""), "Нужен ID из whoami.")
            # Место PR переходит вместе с задачей: у нового вида исполнителя оно должно быть.
            require(not row.get("slot") or kind(args.to) == kind(row.get("owner")) or slot_free(board, kind(args.to)),
                    f"У {KIND_NAMES[kind(args.to)]} нет свободного места PR.")
            row.update(owner=args.to, note=clean(args.note))
        elif op == "scope":
            require(args.area and row["state"] == "active", "Укажите все пути активной задачи.")
            row.update(areas=areas)
        elif op == "block":
            note = clean(args.note)
            if args.area:
                kept = checked_areas(board, key, args.area)
                require(set(kept) <= set(row.get("areas", [])),
                        "При паузе можно только освободить пути. Для новых используйте resume.")
                row["areas"] = kept
            if not row.get("pr"):
                row.pop("slot", None)
            row.update(state="blocked", note=note)
        elif op == "resume":
            require(row["state"] in ("blocked", "review"), "Нет паузы или ревью.")
            row.update(state="active", areas=areas)
        elif op == "reserve":
            require(row["state"] == "active" and not row.get("slot"), "Проверьте состояние и место PR.")
            who = kind(row.get("owner"))
            require(slot_free(board, who), f"Все места PR {KIND_NAMES[who]} заняты ({PR_LIMITS[who]}).")
            row["slot"] = True
        elif op == "unreserve":
            require(row.get("slot") and not row.get("pr"), "Можно вернуть только неиспользованное место.")
            row.pop("slot")
        elif op == "review":
            require(not parallel or row.get("slot"), "До открытия PR выполните reserve.")
            require(row["state"] in ("active", "review"), "Сначала выполните resume.")
            require(args.pr and args.pr > 0 and row.get("pr", args.pr) == args.pr and
                    not any(k != key and r.get("pr") == args.pr for k, r in rows.items()),
                    "Укажите номер PR этой задачи.")
            row.update(state="review", pr=args.pr, areas=areas, note=clean(args.note))
        elif op == "merge":
            require(row["state"] == "review" and row.get("slot"), "Нужен опубликованный PR.")
            # Бронь — только на минуты слияния (#197): полный GUT и зелёная проверка PR на свежем main — до неё.
            require(args.green, "Сначала полный GUT и зелёная проверка PR на свежем main, потом merge --green.")
            require(not holders(board, "merging"), "Дождитесь слияния и проверки main.")
            row["merging"] = True
        elif op == "unmerge":
            require(row.get("merging"), "Брони слияния нет.")
            if args.merged:
                # Шаг слит (#197): бронь, место и PR освобождаются, задача продолжается следующим шагом.
                row.update(merging=False, state="active", merged=True, note=clean(args.note))
                row.pop("slot", None)
                row.pop("pr", None)
            else:
                row.update(merging=False, note=clean(args.note))
        elif op in ("release", "done"):
            if op == "done":
                # Последний шаг уже слит под бронью (unmerge --merged) — закрыть можно без брони (#197).
                landed = bool(row.get("merged")) and not row.get("pr") and row["state"] in ("active", "blocked")
                require(args.merged and (row["state"] == "review" or landed), "Сначала подтвердите слияние PR.")
                require(not parallel or (args.green and (row.get("merging") or landed)),
                        "Нужна бронь слияния (или шаг уже слит: unmerge --merged) и --green.")
            else:
                require(not row.get("pr"), "Открытый PR передавайте через handoff.")
            row.update(state="done" if op == "done" else "free", note=clean(args.note))
            row.pop("owner")
            row.pop("areas", None)
            row.pop("slot", None)
            row.pop("merging", None)
            row.pop("merged", None)
            if args.parallel:
                enable_parallel(board)
            if op == "done":
                remove(board, key)  # готовая задача уходит с доски (решение автора 17.12.2026)
                return
    row["updated"] = datetime.now(timezone.utc).isoformat(timespec="seconds")


def parse(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("command", choices=COMMANDS)
    p.add_argument("key", nargs="?")
    for name in ("note", "to", "title"):
        p.add_argument("--" + name)
    for name in ("pr", "issue"):
        p.add_argument("--" + name, type=int)
    for name in ("manual", "approved", "merged", "green", "parallel", "closed"):
        p.add_argument("--" + name, action="store_true")
    for name in ("area", "after"):
        p.add_argument("--" + name, action="append", default=[])
    return p.parse_args(argv)


def resolve(board, key):
    # В Ное два номера Issue могут относиться к одному PR и одной брони.
    if board["prefix"] == "NO" and key:
        for code, row in board["tasks"].items():
            if any(key == f"NO-{n:03}" for n in row.get("also", [])):
                return code
    return key


def main():
    args = parse()
    if args.command == "whoami":
        print(identity())
        return
    head, board = read_board()
    if args.command not in ("register", "prune"):
        args.key = resolve(board, args.key)
    if args.command == "status":
        if args.key:
            row = board["tasks"][args.key]
            print(json.dumps(dict(row, code=args.key, waiting=waiting(board, row)), ensure_ascii=False))
        else:
            print(render(board))
        return
    owner = identity()
    if args.command == "prune":
        # Разовая уборка: готовые задачи, оставшиеся с прежних версий клиента.
        gone = [k for k, r in board["tasks"].items() if r["state"] == "done"]
        for k in gone:
            remove(board, k)
        commit = publish(head, board, f"prune {len(gone)} {owner}")
        print("prune", len(gone), owner, commit)
        return
    change(board, args, owner)
    commit = publish(head, board, f"{args.key} {args.command} {owner}")
    print(args.key, args.command, owner, commit)


if __name__ == "__main__":
    try:
        sys.stdout.reconfigure(encoding="utf-8")
        main()
    except (KeyError, ValueError, OSError, subprocess.TimeoutExpired) as error:
        sys.exit(f"STOP: {error}. До проверки status не начинайте работу.")
