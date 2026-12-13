"""Check scenario scheduling and mutation hints without starting any workers."""
from contextlib import redirect_stdout
import io
import os
from pathlib import Path
import runpy
import subprocess
import sys
import unittest
from unittest.mock import patch

TESTS = Path(__file__).resolve().parent
sys.path.insert(0, str(TESTS.parent / "tools"))
from prove import suggest_scenarios


class RunnerChecks(unittest.TestCase):
    def test_schedule(self):
        script = str(TESTS / "runscenarios.py")
        expected = [p.name for p in (TESTS / "scenarios").glob("*.lua")]
        clean = subprocess.CompletedProcess([], 0, "failures: 0\n", "")
        for jobs in (2, 4):
            with self.subTest(jobs=jobs), patch.dict(os.environ), redirect_stdout(io.StringIO()):
                with patch.object(sys, "argv", [script, "--jobs", str(jobs)]), \
                        patch("subprocess.run", return_value=clean) as worker, \
                        self.assertRaises(SystemExit) as exit:
                    runpy.run_path(script, run_name="__main__")
                self.assertEqual(exit.exception.code, 0)
                tasks = [call.args[0][2:] for call in worker.call_args_list]
                self.assertGreater(len(tasks), jobs)
                self.assertIn(["--file", "hunt38-picker.lua"], tasks)
                topics, shards = [], []
                for task in tasks:
                    if "--shard" in task:
                        self.assertEqual(task[:-1], ["--file", "scenarios.lua", "--shard"])
                        shards.append(task[-1])
                    else:
                        self.assertEqual(task[::2], ["--file"] * (len(task) // 2))
                        topics.extend(task[1::2])
                self.assertCountEqual(topics, expected)
                self.assertTrue(shards)
                self.assertCountEqual(shards, [f"{i}/{len(shards)}" for i in range(len(shards))])

    def test_suggestions(self):
        texts = {"one.lua": "before\nload\nfailed\nload\nlater"}
        catalog = {"one.lua": {"First": [2], "Second": [4], "Shared": [4]}}

        def suggest(message):
            return suggest_scenarios(message, "one.lua", texts, catalog)

        self.assertEqual(suggest("FIRST: detail"), ["First"])
        self.assertEqual(suggest("Failed"), ["First"])
        self.assertEqual(suggest("later"), ["Second", "Shared"])
        for message in ("", "before", "unknown"):
            self.assertEqual(suggest(message), [])
        catalog["one.lua"] = {str(i): [2] for i in range(9)}
        self.assertEqual(suggest("failed"), [])


if __name__ == "__main__":
    unittest.main()
