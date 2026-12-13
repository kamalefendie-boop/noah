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

    def test_race(self):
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
                    q.change(board, q.parse("claim CR-001 --area docs".split()), str(client))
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
                        row = q.read_board()[1]["tasks"]["CR-001"]
                        self.assertEqual(row["owner"], str(winners.index(True)))
                        self.assertFalse(q.git("status", "--porcelain"))


if __name__ == "__main__":
    unittest.main()
