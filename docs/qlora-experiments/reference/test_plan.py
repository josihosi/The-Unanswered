"""Shape and marker tests only. No prompts, game calls, model or accelerator."""
import unittest
from qlora_plan import Shape, mask, plan, unique


class TestPlan(unittest.TestCase):
    def test_markers(self):
        # Sentinel IDs for boundary arithmetic only. No valid tool call.
        fields = dict(op="_", repair=False, supervise=False,
                      input_ids=[2, 48, 0, 49, 50], prompt_tokens=1)
        self.assertEqual(mask(fields), [-100] * 5)
        self.assertEqual(mask(dict(fields, supervise=True)), [-100, 48, 0, 49, 50])
        for change in [dict(prompt_tokens=0), dict(supervise=1),
                       dict(input_ids=[2, 48, 51, 49, 50]),
                       dict(input_ids=[2, 48, 0, 49, 1]),
                       dict(input_ids=[2, 48] + [0]*131069 + [49, 50])]:
            with self.assertRaises(ValueError):
                mask(dict(fields, **change))
        with self.assertRaises(ValueError):
            unique([("x", 1), ("x", 2)])

    def test_order(self):
        names = ["offer", "illustrate", "weave", "offer", "weave", "weave", "offer"]
        rows = [Shape(i, name, i == 4, 100+i, 10+i)
                for i, name in enumerate(names, 1)]
        p = plan(rows + [Shape(8, "_", False, 999, 0)])
        self.assertEqual(p, plan(rows) | {"decisions": 8})
        self.assertEqual(p["steps"][0]["lines"][:2], [7, 4])
        self.assertEqual([len(s["lines"]) for s in p["steps"]], [4, 3])
        self.assertEqual(sorted(i for s in p["steps"] for i in s["lines"]), list(range(1, 8)))
        for step in p["steps"]:
            self.assertEqual(step["denominator"], sum(10+i for i in step["lines"]))
        with self.assertRaises(ValueError):
            plan([])


if __name__ == "__main__":
    unittest.main()
