"""Compare scored, matched runs. This tool does not run games or models."""
import argparse
from decimal import Decimal, InvalidOperation
import json
from pathlib import Path
import re
import statistics

from export_reviewed import load_unique

PINS = {
    "panel_revision", "starts_sha256", "game_revision", "menus_sha256",
    "scoring_sha256", "initial_conditions_sha256", "timing_definition",
    "cost_definition", "scoring_stratum",
}
REQUIRED_ARMS = ("luna", "stock", "adapter50", "adapter88", "adapter500", "adapter1000")
ROW_FIELDS = {"start", "playable", "full_wish", "strict_reference", "elapsed_ms", "cost_usd"}
TIMING = "opening_native_receipt_to_terminal_native_outcome_all_starts"
COST = "generation_debits_usd_all_starts"

def check(value, message):
    if not value:
        raise ValueError(message)

def normalize_rows(arm):
    result = {}
    for row in arm["outcomes"]:
        check(set(row) == ROW_FIELDS, "unexpected outcome fields")
        key = row["start"]
        check(type(key) is str and re.fullmatch(r"[a-zA-Z0-9_-]{1,40}", key) and key not in result,
              "invalid or duplicate start")
        for metric in ("playable", "full_wish", "strict_reference"):
            check(type(row[metric]) is bool, "outcome metrics must be Boolean")
        check(not row["strict_reference"] or row["full_wish"], "strict reference without full wish")
        check(not row["full_wish"] or row["playable"], "full wish without playable result")
        t = row["elapsed_ms"]
        check(t is None or type(t) is int and t >= 0, "invalid elapsed time")
        cost = row["cost_usd"]
        check(cost is None or type(cost) is str and re.fullmatch(r"[0-9]+(?:\.[0-9]+)?", cost),
              "cost must be a non-negative decimal string or null")
        result[key] = row
    return result

def compare(data, require_all=False):
    check(set(data) == {"schema", "fixture", "condition", "starts", "runs"},
          "unexpected input fields")
    check(data["schema"] == "paired-luna-comparison-v1" and type(data["fixture"]) is bool,
          "invalid schema or fixture marker")
    expect = data["condition"]
    check(set(expect) == PINS and all(type(v) is str and v for v in expect.values()),
          "missing comparison pins")
    check(expect["timing_definition"] == TIMING and expect["cost_definition"] == COST,
          "inconsistent timing or cost boundary")
    for key in ("starts_sha256","menus_sha256","scoring_sha256","initial_conditions_sha256"):
        check(re.fullmatch(r"[a-f0-9]{64}", expect[key]), f"invalid digest for {key}")
    starts = data["starts"]
    check(isinstance(starts, list) and starts and
          all(type(s) is str and re.fullmatch(r"[a-zA-Z0-9_-]{1,40}", s) for s in starts)
          and len(set(starts)) == len(starts), "duplicate or invalid frozen start list")
    if not data["fixture"]:
        check(re.fullmatch(r"[0-9a-f]{40}",expect["game_revision"]),
              "actual run requires an exact game revision")
    arms = data["runs"]
    check(set(arms) <= set(REQUIRED_ARMS) and "luna" in arms, "unrecognized arm or missing Luna")
    missing = [a for a in REQUIRED_ARMS if a not in arms]
    check(not require_all or not missing, "missing required arms")
    by_arm = {}
    for name, arm in arms.items():
        check(set(arm) == {"condition", "outcomes", "decoder_protocol"},
              f"{name}: missing run boundary fields")
        check(arm["condition"] == expect, f"{name}: comparison conditions differ")
        check(type(arm["decoder_protocol"]) is str and arm["decoder_protocol"], f"{name}: missing decoder protocol")
        by_arm[name] = normalize_rows(arm)
        check(set(by_arm[name]) == set(starts), f"{name}: outcomes do not cover exact frozen denominator")
    luna = by_arm["luna"]
    report = {}
    for name in REQUIRED_ARMS:
        if name not in by_arm:
            continue
        arm = by_arm[name]
        scores = {}
        for metric in ("playable", "full_wish", "strict_reference"):
            won = sum(arm[s][metric] and not luna[s][metric] for s in starts)
            lost = sum(luna[s][metric] and not arm[s][metric] for s in starts)
            got = sum(arm[s][metric] for s in starts)
            ref = sum(luna[s][metric] for s in starts)
            ratio = (100 * Decimal(got) / Decimal(ref)).quantize(Decimal("0.01")) if ref else None
            scores[metric] = {
                "successes": got, "denominator": len(starts), "luna_successes": ref,
                "percent_of_luna": str(ratio) if ratio is not None else None,
                "paired_wins": won, "paired_losses": lost, "paired_ties": len(starts)-won-lost,
            }
        times = [arm[s]["elapsed_ms"] for s in starts]
        cost = [arm[s]["cost_usd"] for s in starts]
        report[name] = {
            "metrics": scores, "decoder_protocol": arms[name]["decoder_protocol"],
            "median_ms_all_starts": statistics.median(times) if None not in times else None,
            "timed_starts": sum(x is not None for x in times),
            "generation_usd_all_starts": str(sum(map(Decimal,cost))) if None not in cost else None,
            "metered_starts": sum(x is not None for x in cost),
        }
    return {"fixture":data["fixture"], "missing_arms":missing, "rows":report,
            "null_ratio": "N/A when Luna has zero successes", "paired_unit":"frozen start"}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("results", type=Path)
    parser.add_argument("--require-all", action="store_true")
    args=parser.parse_args()
    try:
        result=compare(load_unique(args.results.read_bytes()),args.require_all)
    except (OSError, KeyError, TypeError, ValueError, InvalidOperation) as exc:
        parser.exit(2,f"Input rejected: {exc}\n")
    print(json.dumps(result,indent=2,sort_keys=True))

if __name__ == "__main__":
    main()
