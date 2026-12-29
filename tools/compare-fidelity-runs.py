#!/usr/bin/env python3
"""Compare two synthetic FIDELITY_RUN logs/JSONL snapshots. No external I/O."""
import argparse
import json
from pathlib import Path


def load(path):
    rows = []
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("FIDELITY_RUN "):
            line = line[len("FIDELITY_RUN "):]
        if not line.startswith("{"):
            continue
        row = json.loads(line)
        if "event" in row:
            rows.append(row)
    starts = [r for r in rows if r["event"] == "begin"]
    if len(starts) != 1:
        raise ValueError(f"{path.name}: expected exactly one run begin")
    key = tuple(starts[0].get(k) for k in ("map", "role", "seed")) + (starts[0].get("difficulty", "normal"),)
    waves = {}
    for row in rows:
        if row["event"] != "wave_end":
            continue
        wave = int(row["wave"])
        if wave in waves:
            raise ValueError(f"{path.name}: duplicate completed wave {wave}")
        waves[wave] = row
    if not waves:
        raise ValueError(f"{path.name}: no completed waves")
    results = [r for r in rows if r["event"] == "result"]
    result = results[-1] if results else {}
    return key, waves, result, rows


def summary(waves, result, rows):
    entries = list(waves.values())
    hp_loss = sum(r["hp_loss_observed"] for r in entries) if all(
        "hp_loss_observed" in r for r in entries
    ) else None
    secret = next((r["wave"] for r in rows if r["event"] == "secret_claimed"), None)
    timed = [r.get("wave") for r in rows if r["event"] == "valve_quenched"]
    echo = (sum(r["enemy_births"].get("guardian_echo", 0) for r in entries)
            if any("guardian_echo" in r["enemy_births"] for r in entries) else None)
    return {
        "cleared trials": sum(r.get("outcome") in ("interlude", "win") for r in entries),
        "wave records incl. interrupted attempts": len(entries),
        "outcome": result.get("outcome", "partial"),
        "combat seconds": sum(r["elapsed"] for r in entries),
        "peak slots": max(r["slots"] for r in entries),
        "peak crowd": max(r["max_simultaneous"] for r in entries),
        "observed HP loss": hp_loss,
        "secret trial": secret,
        "valve quench trials": ", ".join(map(str, timed)) or None,
        "explicit echo births": echo,
        "terminal offerings": result.get("currency"),
    }


def fmt(value):
    if value is None:
        return "—"
    if isinstance(value, float):
        return f"{value:.2f}"
    return str(value)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    args = parser.parse_args()
    bkey, bw, br, brows = load(args.baseline)
    ckey, cw, cr, crows = load(args.candidate)
    print("# Scripted native campaign comparison")
    print()
    print(f"Baseline: {bkey}; candidate: {ckey}.")
    if bkey != ckey:
        print("Different map, role, seed or difficulty: these are descriptive, not matched routes.")
    print("Both are scripted trajectories, not human playtests or win-rate estimates.")
    print("An echo count of — means that earlier telemetry did not tag echoes separately.")
    print()
    print("| Metric | Baseline | Candidate |")
    print("| --- | ---: | ---: |")
    bs, cs = summary(bw, br, brows), summary(cw, cr, crows)
    for k in bs:
        print(f"| {k} | {fmt(bs[k])} | {fmt(cs[k])} |")
    print()
    print("| Trial | Seconds B/C | HP loss B/C | Crowd B/C | Offerings gained B/C | Slots B/C |")
    print("| ---: | --- | --- | --- | --- | --- |")
    for n in sorted(bw.keys() & cw.keys()):
        b, c = bw[n], cw[n]
        pair = lambda key: f"{fmt(b.get(key))} / {fmt(c.get(key))}"
        funds = f'{b["wallet_end"]-b["wallet_start"]} / {c["wallet_end"]-c["wallet_start"]}'
        print(f'| {n} | {pair("elapsed")} | {pair("hp_loss_observed")} | {pair("max_simultaneous")} | {funds} | {pair("slots")} |')


if __name__ == "__main__":
    main()
