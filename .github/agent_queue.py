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
            "review", "release", "handoff", "recover", "done")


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
    require(board["version"] == 1 and board["repo"] == origin(), "Чужая очередь или версия.")
    return head, board


def waiting(board, row):
    return [key for key in row.get("after", []) if board["tasks"][key]["state"] != "done"]


def render(board):
    url = "https://github.com/" + board["repo"]
    lines = ["# " + board["name"] + " · Задачи агентов", "",
             "Скажи чату «Возьми " + board["prefix"] + "-NNN», подставив код из таблицы. "
             "По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».", "",
             "Состояние меняет команда из [инструкции](" + url + "/blob/" +
             board["guide"] + "/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.", "",
             "| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |",
             "|---|---|---|---|---|"]
    for key, row in board["tasks"].items():
        deps = waiting(board, row)
        state = STATES[row["state"]]
        if row["state"] == "free":
            if deps:
                state = "Ждёт " + ", ".join(deps)
            elif row.get("manual"):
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


def change(board, args, owner):
    key, op = args.key, args.command
    rows = board["tasks"]
    require(key and re.fullmatch(board["prefix"] + r"-\d{3,}", key), "Проверьте игру и код.")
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
    if op == "recover":
        require(args.approved and row["state"] in ("active", "review", "blocked"),
                "Для передачи без прежнего чата нужно прямое согласие автора.")
        row.update(owner=owner, note=clean(args.note))
    elif op == "claim":
        require(row["state"] == "free", "Задача недоступна. См. status.")
        require(not waiting(board, row), "Сначала завершите зависимости.")
        require(not row.get("manual") or args.approved, "Нужно согласование с автором.")
        areas = [clean(a).replace('\\', '/').rstrip('/').lower() for a in args.area]
        require(areas and all(re.fullmatch(r"[\w.-]+(?:/[\w.-]+)*", a) and
                              not set(a.split('/')) & {'.', '..'} for a in areas),
                "Укажите --area с путём от корня проекта, без масок.")
        for other, job in rows.items():
            if job["state"] in ("done", "free"):
                continue
            require(not any(overlap(a, b) for a in areas for b in job.get("areas", [])),
                    "Пересечение с " + other)
        row.update(state="active", owner=owner, areas=areas, note="")
    else:
        require(row.get("owner") == owner and row["state"] in ("active", "review", "blocked"),
                "Задача закреплена за другим чатом или уже закрыта.")
        if op == "handoff":
            require(re.fullmatch(r"(codex|agent)-[a-f0-9]{16}", args.to or ""), "Нужен ID из whoami.")
            row.update(owner=args.to, note=clean(args.note))
        elif op == "block":
            row.update(state="blocked", note=clean(args.note))
        elif op == "resume":
            require(row["state"] in ("blocked", "review"), "Нет паузы или ревью.")
            row.update(state="active")
        elif op == "review":
            require(args.pr and args.pr > 0, "Нужен --pr с номером PR.")
            row.update(state="review", pr=args.pr, note=clean(args.note))
        elif op in ("release", "done"):
            if op == "done":
                require(row["state"] == "review" and args.merged, "Сначала подтвердите слияние PR.")
            else:
                require(not row.get("pr"), "Открытый PR передавайте через handoff.")
            row.update(state="done" if op == "done" else "free", note=clean(args.note))
            row.pop("owner")
            row.pop("areas", None)
    row["updated"] = datetime.now(timezone.utc).isoformat(timespec="seconds")


def parse(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("command", choices=COMMANDS)
    p.add_argument("key", nargs="?")
    for name in ("note", "to", "title"):
        p.add_argument("--" + name)
    for name in ("pr", "issue"):
        p.add_argument("--" + name, type=int)
    for name in ("manual", "approved", "merged"):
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
    if args.command != "register":
        args.key = resolve(board, args.key)
    if args.command == "status":
        if args.key:
            row = board["tasks"][args.key]
            print(json.dumps(dict(row, code=args.key, waiting=waiting(board, row)), ensure_ascii=False))
        else:
            print(render(board))
        return
    owner = identity()
    change(board, args, owner)
    commit = publish(head, board, f"{args.key} {args.command} {owner}")
    print(args.key, args.command, owner, commit)


if __name__ == "__main__":
    try:
        sys.stdout.reconfigure(encoding="utf-8")
        main()
    except (KeyError, ValueError, OSError, subprocess.TimeoutExpired) as error:
        sys.exit(f"STOP: {error}. До проверки status не начинайте работу.")
