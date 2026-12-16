"""Проверки без GitHub. Временный локальный сервер Git и два независимых клиента."""
import copy
import subprocess
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from unittest.mock import patch

import agent_queue as q


def example():
    return dict(repo="team/demo", name="Demo", prefix="CR", guide="main", version=1,
                tasks={"CR-001": dict(title="A", issue=3, state="free"),
                       "CR-002": dict(title="B", issue=4, state="free", after=["CR-001"]),
                       "CR-003": dict(title="C", issue=5, state="free", manual=True)})


class Rules(unittest.TestCase):
    def setUp(self):
        self.board = example()

    def act(self, command, owner="first"):
        q.change(self.board, q.parse(command.split()), owner)

    def test_dependencies_and_review(self):
        self.act("claim CR-001 --area docs")
        self.act("review CR-001 --pr 12 --note tested")
        with self.assertRaises(ValueError):
            self.act("claim CR-002 --area src")
        with self.assertRaises(ValueError):
            self.act("done CR-001 --note waiting")
        self.act("done CR-001 --merged --note verified")
        self.act("claim CR-002 --area src")

    def test_identity_and_transfer(self):
        self.act("claim CR-001 --area docs")
        self.act("block CR-001 --note offline")
        with self.assertRaises(ValueError):
            self.act("release CR-001 --note stopped", "second")
        with self.assertRaises(ValueError):
            self.act("recover CR-001 --note interrupted", "second")
        new = "agent-1234567890123456"
        self.act("handoff CR-001 --to " + new + " --note agreed")
        self.act("resume CR-001", new)
        self.act("release CR-001 --note finished", new)
        self.act("claim CR-001 --area docs")

    def test_manual_and_paths(self):
        with self.assertRaises(ValueError):
            self.act("claim CR-003 --area art")
        self.act("claim CR-003 --approved --area Docs/File.md")
        for path in ["docs", "DOCS/File.md", "docs/../art", "/private"]:
            with self.assertRaises(ValueError):
                self.act("claim CR-001 --area " + path)
        self.act("claim CR-001 --area docs/other.md")

    def test_registration(self):
        self.board["tasks"]["CR-001"]["also"] = [1]
        for args in ["NO-001 --issue 6", "CR-005 --issue 1", "CR-004 --issue 4",
                     "CR-004 --issue 7 --after CR-099", "CR-0001 --issue 23"]:
            with self.assertRaises(ValueError):
                self.act("register " + args + " --title new")
        self.act("register CR-004 --issue 7 --title new --after CR-001")

    def test_shared_issue(self):
        board = dict(prefix="NO", tasks={"NO-005": {"also": [1]}})
        self.assertEqual(q.resolve(board, "NO-001"), "NO-005")
        self.assertEqual(q.resolve(board, "NO-021"), "NO-021")
        self.assertEqual(q.resolve(self.board, "CR-001"), "CR-001")

    def test_origin(self):
        with patch.object(q, "git", side_effect=["https://github.com/team/demo.git",
                                                 "git@github.com:team/demo.git"]):
            self.assertEqual(q.origin(), "team/demo")
        with patch.object(q, "git", side_effect=["https://github.com/team/demo",
                                                 "git@github.com:team/other"]):
            with self.assertRaises(ValueError):
                q.origin()

    def test_scope_and_resume(self):
        self.act("claim CR-001 --area own --area scenes/hud.gd")
        self.act("scope CR-001 --area own")
        self.act("claim CR-003 --approved --area scenes --area other", "second")
        for who in ("first", "second"):
            with self.assertRaises(ValueError):
                self.act("scope CR-001 --area scenes/hud.gd", who)
        self.act("block CR-001 --note wait")
        row = self.board["tasks"]["CR-001"]
        before = copy.deepcopy(row)
        with self.assertRaisesRegex(ValueError, "CR-003"):
            self.act("resume CR-001 --area own --area SCENES/Hud.gd")
        self.assertEqual(row, before)
        with self.assertRaises(ValueError):
            self.act("block CR-003 --note wait --area new", "second")
        self.act("block CR-003 --note wait --area other", "second")
        self.act("resume CR-001 --area own --area scenes/hud.gd")
        self.assertEqual(row["areas"], ["own", "scenes/hud.gd"])
        self.assertEqual(row["owner"], "first")

    def test_recheck_saved_paths_and_dependencies(self):
        self.act("claim CR-001 --area docs")
        self.act("block CR-001 --note wait")
        rows = self.board["tasks"]
        rows["CR-003"].update(state="active", areas=["docs/a"], owner="second")
        with self.assertRaisesRegex(ValueError, "CR-003"):
            self.act("resume CR-001")
        rows["CR-001"]["after"] = ["CR-003"]
        with self.assertRaisesRegex(ValueError, "зависимости"):
            self.act("resume CR-001 --area own")
        self.assertIn("ждёт CR-003", q.render(self.board))
        rows["CR-003"]["state"] = "done"
        self.act("resume CR-001")

    def parallel(self):
        self.board["version"] = 2
        for n in range(4, 8):
            self.act(f"register CR-00{n} --issue 1{n} --title test")
            self.act(f"claim CR-00{n} --area own{n}")

    def test_pr_limit_and_pauses(self):
        self.parallel()
        self.act("register CR-012 --issue 112 --title test")
        self.act("claim CR-012 --area own12")
        self.act("register CR-013 --issue 113 --title test")
        self.act("claim CR-013 --area own13")
        with self.assertRaises(ValueError):
            self.act("review CR-004 --pr 10 --note missing")
        for n in range(4, 8):
            self.act(f"reserve CR-00{n}")
        self.act("reserve CR-013")
        self.assertIn("5/5", q.render(self.board))
        with self.assertRaises(ValueError):
            self.act("reserve CR-012")
        self.act("unreserve CR-006")
        self.act("reserve CR-012")
        self.act("block CR-012 --note stopped")
        self.act("reserve CR-006")
        self.act("review CR-006 --pr 10 --note tested")
        self.act("block CR-006 --note paused")
        self.act("resume CR-012")
        with self.assertRaises(ValueError):
            self.act("reserve CR-012")
        with self.assertRaises(ValueError):
            self.act("unreserve CR-006")
        self.act("resume CR-006")
        self.act("review CR-006 --pr 10 --note retested")

    def test_separate_slots_for_codex_and_claude(self):
        self.parallel()
        for n in range(8, 11):
            self.act(f"register CR-0{n:02d} --issue 2{n} --title codex")
            self.act(f"claim CR-0{n:02d} --area codex{n}", "codex-" + "a" * 16)
        self.act("register CR-011 --issue 31 --title codex")
        self.act("claim CR-011 --area codex11", "codex-" + "b" * 16)
        self.act("register CR-012 --issue 112 --title test")
        self.act("claim CR-012 --area own12")
        self.act("register CR-013 --issue 113 --title test")
        self.act("claim CR-013 --area own13")
        for n in range(4, 8):
            self.act(f"reserve CR-00{n}")
        self.act("reserve CR-012")  # чаты Claude занимают все пять своих мест
        with self.assertRaises(ValueError):
            self.act("reserve CR-013")
        for n in range(8, 11):  # у Codex свои три места
            self.act(f"reserve CR-0{n:02d}", "codex-" + "a" * 16)
        with self.assertRaises(ValueError):
            self.act("reserve CR-011", "codex-" + "b" * 16)
        text = q.render(self.board)
        self.assertIn("Codex 3/3", text)
        self.assertIn("Claude 5/5", text)
        # Занятое место нельзя передать виду, у которого мест нет.
        with self.assertRaises(ValueError):
            self.act("handoff CR-004 --to codex-" + "c" * 16 + " --note move")
        self.act("unreserve CR-008", "codex-" + "a" * 16)
        self.act("handoff CR-004 --to codex-" + "c" * 16 + " --note move")
        self.assertIn("Codex 3/3", q.render(self.board))
        self.assertIn("Claude 4/5", q.render(self.board))
        self.act("reserve CR-013")

    def test_merge_until_green(self):
        self.parallel()
        for n in (4, 5):
            self.act(f"reserve CR-00{n}")
            self.act(f"review CR-00{n} --pr {n} --note tested")
        self.act("merge CR-004 --green")
        for cmd in ["merge CR-005 --green", "resume CR-004", "done CR-004 --merged --note wait",
                    "done CR-005 --merged --green --note wait"]:
            with self.assertRaises(ValueError):
                self.act(cmd)
        with self.assertRaises(ValueError):
            self.act("unmerge CR-004 --note wait", "second")
        self.act("unmerge CR-004 --note rebase")
        self.act("merge CR-005 --green")
        self.act("done CR-005 --merged --green --note verified")
        self.assertEqual(q.holders(self.board, "slot"), ["CR-004"])
        self.act("merge CR-004 --green")

    def test_merge_lock_only_for_merging(self):
        self.parallel()
        self.act("reserve CR-004")
        self.act("review CR-004 --pr 4 --note tested")
        with self.assertRaises(ValueError):
            self.act("merge CR-004")  # бронь — после зелёной проверки
        self.act("merge CR-004 --green")
        self.act("unmerge CR-004 --merged --note step1")
        row = self.board["tasks"]["CR-004"]
        self.assertEqual((row["state"], row.get("slot"), row.get("pr")), ("active", None, None))
        self.assertFalse(q.holders(self.board, "merging"))
        self.act("reserve CR-004")  # следующий шаг — новое место и новый PR
        self.act("review CR-004 --pr 7 --note step2")
        with self.assertRaises(ValueError):
            self.act("done CR-004 --merged --green --note open")  # открытый PR — только под бронью
        self.act("merge CR-004 --green")
        self.act("unmerge CR-004 --merged --note step2")
        self.act("block CR-004 --note later")
        # Другой держит бронь — уже слитую задачу всё равно можно закрыть.
        self.act("reserve CR-005")
        self.act("review CR-005 --pr 5 --note tested")
        self.act("merge CR-005 --green")
        with self.assertRaises(ValueError):
            self.act("done CR-004 --merged --note no-green")
        self.act("done CR-004 --merged --green --note closed")
        self.assertNotIn("CR-004", self.board["tasks"], "готовая задача уходит с доски")

    def test_done_and_drop_leave_the_board(self):
        rows = self.board["tasks"]
        rows["CR-001"]["after"] = ["CR-003"]
        with self.assertRaises(ValueError):
            self.act("drop CR-003")  # без подтверждения закрытого Issue
        self.act("drop CR-003 --closed")
        self.assertNotIn("CR-003", rows)
        self.assertEqual(rows["CR-001"]["after"], [], "ссылки на убранную задачу убраны")
        rows["CR-002"].update(state="active", owner="second")
        with self.assertRaises(ValueError):
            self.act("drop CR-002 --closed")  # в работе — не убрать
        self.assertIn("CR-002", rows)

    def test_transition(self):
        self.board = dict(repo="team/demo", name="Ной", prefix="NO", guide="old", version=1,
                          tasks={"NO-048": dict(state="review", pr=50, owner="first"),
                                 "NO-026": dict(state="review", pr=49, owner="codex-other"),
                                 "NO-035": dict(state="blocked"),
                                 "NO-037": dict(state="blocked", owner="second", areas=["own"])})
        with self.assertRaises(ValueError):
            self.act("done NO-048 --parallel --merged --note missing")
        self.act("done NO-048 --parallel --merged --green --note ok")
        self.assertEqual(self.board["version"], 2)
        self.assertEqual(q.holders(self.board, "slot"), ["NO-026"])
        row = self.board["tasks"]["NO-037"]
        self.assertEqual(q.waiting(self.board, row), ["NO-035"])
        self.assertEqual((row["owner"], row["areas"]), ("second", ["own"]))

    def test_race(self):
        self.race(["claim CR-001 --area docs"] * 2, ["CR-001"] * 2)

    def test_race_for_last_slot(self):
        self.parallel()
        self.act("register CR-012 --issue 112 --title test")
        self.act("claim CR-012 --area own12")
        self.act("reserve CR-004")
        self.act("reserve CR-005")
        self.act("register CR-013 --issue 113 --title test")
        self.act("claim CR-013 --area own13")
        self.act("reserve CR-012")
        self.act("reserve CR-013")  # занято четыре места из пяти
        self.board["tasks"]["CR-006"]["owner"] = "0"
        self.board["tasks"]["CR-007"]["owner"] = "1"
        self.race(["reserve CR-006", "reserve CR-007"], ["CR-006", "CR-007"])

    def test_race_for_merge(self):
        self.parallel()
        for i in range(2):
            key = f"CR-00{i + 4}"
            self.act(f"reserve {key}")
            self.act(f"review {key} --pr {i + 1} --note ready")
            self.board["tasks"][key]["owner"] = str(i)
        self.race(["merge CR-004 --green", "merge CR-005 --green"], ["CR-004", "CR-005"])

    def race(self, commands, keys):
        # Каждый клиент пишет свой дочерний коммит от одной версии доски.
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            server = root / "server.git"
            subprocess.run(["git", "init", "--bare", "-q", str(server)], check=True)
            clients = [root / "one", root / "two"]
            for work in clients:
                subprocess.run(["git", "init", "-q", str(work)], check=True)
                for args in [["remote", "add", "origin", str(server)],
                             ["config", "user.name", "Queue Test"],
                             ["config", "user.email", "test@example.invalid"]]:
                    subprocess.run(["git", "-C", str(work), *args], check=True)

            def local(work):
                original = q.git
                def run(*args, **kw):
                    return original("-C", str(work), *args, **kw)
                return run

            runs = [local(c) for c in clients]
            with patch.object(q, "origin", return_value="team/demo"):
                with patch.object(q, "git", runs[0]):
                    tip = q.publish(None, self.board, "init")
                for run in runs:
                    with patch.object(q, "git", run):
                        self.assertEqual(q.read_board()[0], tip)
                commits = []
                for client, run in enumerate(runs):
                    board = copy.deepcopy(self.board)
                    q.change(board, q.parse(commands[client].split()), str(client))
                    def prepare(*args, **kw):
                        if args[0] == "push":
                            commits.append(args)
                            return ""
                        return run(*args, **kw)
                    with patch.object(q, "git", prepare):
                        q.publish(tip, board, "claim")
                def push(i):
                    try:
                        runs[i](*commits[i])
                        return True
                    except ValueError:
                        return False
                with ThreadPoolExecutor(2) as pool:
                    winners = list(pool.map(push, [0, 1]))
                self.assertEqual(sum(winners), 1)
                for run in runs:
                    with patch.object(q, "git", run):
                        board = q.read_board()[1]
                        winner = winners.index(True)
                        row = board["tasks"][keys[winner]]
                        self.assertEqual(row["owner"], str(winner))
                        if board["version"] == 2:
                            self.assertTrue(row["slot"])
                            if commands[winner].startswith("merge "):
                                self.assertEqual(q.holders(board, "merging"), [keys[winner]])
                            else:
                                self.assertEqual(len(q.holders(board, "slot")), q.PR_LIMITS["claude"])
                            loser = 1 - winner
                            with self.assertRaises(ValueError):
                                q.change(board, q.parse(commands[loser].split()), str(loser))
                        self.assertFalse(q.git("status", "--porcelain"))


if __name__ == "__main__":
    unittest.main()
