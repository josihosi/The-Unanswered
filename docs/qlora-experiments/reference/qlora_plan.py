"""Offline reference for decision masks, ordering and loss weights. Python 3.12."""
import argparse
import json
import random
from collections import Counter
from dataclasses import dataclass

SEED = 14627


@dataclass(frozen=True)
class Shape:
    line: int
    op: str
    repair: bool
    length: int
    targets: int


def unique(pairs):
    result = dict(pairs)
    if len(result) != len(pairs):
        raise ValueError("duplicate key")
    return result


def mask(record):
    """Return labels for one already rendered and independently reviewed decision."""
    if set(record) != {"op", "repair", "supervise", "input_ids", "prompt_tokens"}:
        raise ValueError("unexpected fields")
    if not isinstance(record["op"], str) or not record["op"].strip():
        raise ValueError("missing tool name")
    if any(type(record[k]) is not bool for k in ("repair", "supervise")):
        raise ValueError("boolean flags required")
    ids, k = record["input_ids"], record["prompt_tokens"]
    if type(ids) is not list or type(k) is not int or not 0 < k < len(ids)-3 or len(ids) > 131072:
        raise ValueError("invalid boundary or length")
    if any(type(i) is not int or i < 0 for i in ids):
        raise ValueError("invalid token ID")
    if ids.count(2) != 1 or ids[k] != 48 or ids[-2:] != [49, 50] or 51 in ids[k:]:
        raise ValueError("unexpected native markers")
    labels = [-100] * len(ids)
    if record["supervise"]:
        labels[k:] = ids[k:]
    return labels


def shapes(stream):
    for line, raw in enumerate(stream, 1):
        try:
            r = json.loads(raw, object_pairs_hook=unique)
            labels = mask(r)
        except (ValueError, TypeError, KeyError) as exc:
            raise ValueError(f"invalid decision on line {line}") from exc
        yield Shape(line, r["op"], r["repair"], len(labels),
                    sum(y != -100 for y in labels))


def batches(rows):
    pool = [r for r in rows if r.targets]
    if not pool:
        raise ValueError("no supervised decisions")
    random.Random(SEED).shuffle(pool)
    # max resolves ties in shuffled order. Preserve that order for the remainder.
    first = [pool.pop(max(range(len(pool)), key=lambda i: pool[i].length))]
    for group in ("repair", "weave", "illustrate", "offer"):
        for i, row in enumerate(pool):
            match = row.repair if group == "repair" else row.op == group
            if match:
                first.append(pool.pop(i))
                break
    order = first + pool
    for i in range(0, len(order), 4):
        batch = order[i:i+4]
        yield batch, sum(r.targets for r in batch)


def decision_loss(model, input_ids, labels):
    """Optional PyTorch helper for a single decision. The CLI never calls it."""
    import torch
    x = torch.as_tensor(input_ids, dtype=torch.long, device="cuda")
    y = torch.as_tensor(labels, dtype=torch.long, device="cuda")
    j = torch.where(y != -100)[0]
    if (x.ndim != 1 or y.shape != x.shape or not j.numel() or j[0].item() < 1
            or j[0].item() + j.numel() != x.numel() or not torch.equal(y[j], x[j])):
        raise ValueError("expected a nonempty supervised suffix")
    logits = model(input_ids=x[None], logits_to_keep=j-1, use_cache=False).logits[0]
    return torch.nn.functional.cross_entropy(logits.float(), y[j])


def plan(rows):
    counts = Counter(r.op for r in rows if r.targets)
    steps = []
    for batch, den in batches(rows):
        steps.append(dict(lines=[r.line for r in batch], denominator=den,
                          numerators=[r.targets for r in batch]))
    return dict(decisions=len(rows), supervised=sum(counts.values()), tools=dict(counts),
                positions=sum(r.length for r in rows if r.targets),
                targets=sum(s["denominator"] for s in steps), updates=len(steps), steps=steps)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("decisions", help="local UTF-8 JSONL file in frozen source order")
    args = parser.parse_args()
    with open(args.decisions, encoding="utf-8") as stream:
        print(json.dumps(plan(list(shapes(stream))), sort_keys=True, indent=2))
