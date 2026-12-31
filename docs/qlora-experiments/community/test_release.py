import copy
import json
from pathlib import Path
import unittest
import subprocess
import sys
from tempfile import TemporaryDirectory
from compare_to_luna import compare
from export_reviewed import canonical, sha, transform, scan, load_unique

HERE=Path(__file__).resolve().parent

class ComparisonTest(unittest.TestCase):
    def setUp(self):
        self.fixture=json.loads((HERE/"fixtures/offline-score-demo.json").read_bytes())

    def test_ratio_zero_and_paired_ties(self):
        out=compare(self.fixture)
        s=out["rows"]["stock"]["metrics"]
        self.assertEqual(s["playable"]["percent_of_luna"], "100.00")
        self.assertEqual(s["playable"]["paired_ties"], 1)
        self.assertIsNone(s["full_wish"]["percent_of_luna"])
        self.assertEqual(s["full_wish"]["paired_wins"],1)
        self.assertTrue(out["fixture"])

    def test_above_baseline(self):
        self.fixture["starts"].append("toy-case-2")
        for arm in self.fixture["runs"].values():
            row=copy.deepcopy(arm["outcomes"][0])
            row["start"]="toy-case-2"
            if arm is self.fixture["runs"]["luna"]:
                arm["outcomes"][0]["playable"]=False
            arm["outcomes"].append(row)
        scores=compare(self.fixture)["rows"]["stock"]["metrics"]["playable"]
        self.assertEqual(scores["percent_of_luna"],"200.00")
        self.assertEqual((scores["paired_wins"],scores["paired_losses"]),(1,0))
        self.assertEqual(compare(self.fixture)["rows"]["luna"]["metrics"]["playable"]["percent_of_luna"],"100.00")

    def test_paired_losses(self):
        arm=self.fixture["runs"]["stock"]["outcomes"][0]
        for metric in ("playable", "full_wish", "strict_reference"):
            arm[metric]=False
        scores=compare(self.fixture)["rows"]["stock"]["metrics"]["playable"]
        self.assertEqual((scores["paired_wins"],scores["paired_losses"],scores["paired_ties"]),(0,1,0))
        self.assertEqual(scores["percent_of_luna"],"0.00")

    def test_cli_rejects_duplicate_json_keys(self):
        with TemporaryDirectory() as directory:
            fixture=Path(directory)/"duplicate.json"
            original=(HERE/"fixtures/offline-score-demo.json").read_text()
            fixture.write_text(original.replace("{", '{"schema":"duplicate",',1))
            run=subprocess.run([sys.executable,str(HERE/"compare_to_luna.py"),str(fixture)],
                               capture_output=True,text=True,check=False)
        self.assertEqual(run.returncode,2)
        self.assertIn("duplicate JSON key",run.stderr)

    def test_mismatched_pin_and_missing_start(self):
        row=self.fixture["runs"]["stock"]
        row["condition"]["menus_sha256"]="f"*64
        with self.assertRaisesRegex(ValueError,"conditions differ"):
            compare(self.fixture)
        row["condition"]=self.fixture["condition"]
        row["outcomes"]=[]
        with self.assertRaisesRegex(ValueError,"frozen denominator"):
            compare(self.fixture)

    def test_full_arm_set_requires_all_runs(self):
        with self.assertRaisesRegex(ValueError,"missing required arms"):
            compare(self.fixture, require_all=True)

class ExportTest(unittest.TestCase):
    def setUp(self):
        self.example={"row_id":"public-toy-lamp","wish":"Switch on the practice lamp.",
                      "steps":[{"call":{"name":"lamp","arguments":{"on":True}},
                                "public_result":{"on":True},"supervise":True}]}
        self.approval={"schema":"community-review-allowlist-v1","status":"exact_projection_reviewed",
                       "approved":[{"row_id":"public-toy-lamp","projection_sha256":sha(canonical(self.example)),
                                    "wording_permission":"cleared_for_public_redistribution",
                                    "target_permission":"cleared_for_public_redistribution",
                                    "release_review":"rights_secret_overlap_pass"}]}

    def test_exact_projection_and_default_closed(self):
        self.assertEqual(transform(self.approval,[canonical(self.example)]),canonical(self.example)+b"\n")
        blank=copy.deepcopy(self.approval);blank["approved"]=[]
        self.assertEqual(transform(blank,[]),b"")
        with self.assertRaisesRegex(ValueError,"unapproved"):
            transform(blank,[canonical(self.example)])

    def test_extra_fields_or_bytes_fail(self):
        self.example["wish"]="Switch off the practice lamp."
        with self.assertRaisesRegex(ValueError,"projection"):
            transform(self.approval,[canonical(self.example)])
        self.example["unknown"]="not in projection"
        with self.assertRaisesRegex(ValueError,"fields"):
            transform(self.approval,[canonical(self.example)])

    def test_secrets_and_nested_fields(self):
        for example in ({"nested":{"api_key":"unreal"}},{"path":"/work" + "space/test"},
                        {"sample":"sk-"+("x"*24)},
                        {"outer":[{"sk-"+("x"*24):"placeholder"}]}):
            with self.assertRaises(ValueError):
                scan(example)
        with self.assertRaisesRegex(ValueError,"duplicate"):
            load_unique('{"a":1,"a":2}')

if __name__=="__main__":
    unittest.main()
