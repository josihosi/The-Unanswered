"""Reproject the accepted DeepSeek Weave targets with the pinned E4B tokenizer."""
import argparse
import gzip
import hashlib
import json
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
DECODE = {"skip_special_tokens": False, "clean_up_tokenization_spaces": False}
DUMMY = [{"role": "user", "content": "Native boundary check"}]


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def canonical(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"), allow_nan=False)


def read_json(path):
    return json.loads(path.read_bytes())


def tokenizer(folder, pin):
    from transformers import AutoTokenizer

    for name, expected in pin["files"].items():
        require(sha((folder / name).read_bytes()) == expected, f"Wrong tokenizer asset: {name}")
    config = read_json(folder / "config.json")["text_config"]
    tok = AutoTokenizer.from_pretrained(folder, local_files_only=True, trust_remote_code=False)
    require(config["model_type"] == "gemma4_text" and config["max_position_embeddings"] >= 8192
            and tok.pad_token_id == 0 and tok.bos_token_id == 2
            and tok.convert_tokens_to_ids("<|tool_call>") == 48, "Wrong context or role markers")
    return tok


def render(tok, messages, generate):
    return tok.apply_chat_template(messages, tools=[], enable_thinking=False, tokenize=False,
                                   add_generation_prompt=generate)


def project(row, binding, source, target, anchor_prefixes):
    index = binding["slot"]
    original, cut = row["input_ids"], row["prompt_tokens"]
    require(row["frozen_slot"] == index and row["slot_id"] == binding["spell_id"]
            and row["op"] == "weave" and row["step"] == 0 and 0 < cut < len(original)
            and row["labels"] == [-100] * cut + original[cut:]
            and row["target_span"] == [cut, len(original)]
            and row["supervised"] == len(original) - cut, f"Invalid source row {index}")
    prefix = source.decode(original[:cut], **DECODE)
    suffix = source.decode(original[cut:], **DECODE)
    require(sha(prefix.encode()) == binding["prefix_sha256"]
            and source.encode(prefix + suffix, add_special_tokens=False) == original,
            f"Source bytes changed for row {index}")
    response = source.parse_response(suffix, prefix=prefix)
    require(not response.get("content") and not response.get("thinking")
            and len(response.get("tool_calls", [])) == 1, f"Invalid source suffix at row {index}")
    call = response["tool_calls"][0]["function"]
    require(call["name"] == "weave"
            and sha(canonical(call["arguments"]).encode()) == binding["target_args_sha256"],
            f"Admitted target changed for row {index}")
    conversation = DUMMY + [{"role": "assistant", "tool_calls": [
        {"type": "function", "id": "public", "function": call}]}]
    for tok, base in zip((source, target), anchor_prefixes, strict=True):
        require(render(tok, conversation, False) == base + suffix,
                f"Template suffix changed for row {index}")

    before = target.encode(prefix, add_special_tokens=False)
    ids = target.encode(prefix + suffix, add_special_tokens=False)
    boundary = len(before)
    require(0 < boundary < len(ids) <= 8192 and ids[:boundary] == before
            and ids[boundary] == 48 and ids[-2:] == [49, 50]
            and ids.count(2) == 1 and 0 not in ids and 51 not in ids[boundary:]
            and target.decode(ids[:boundary], **DECODE) == prefix
            and target.decode(ids[boundary:], **DECODE) == suffix,
            f"E4B context or role boundary changed for row {index}")
    return dict(row, input_ids=ids, labels=[-100] * boundary + ids[boundary:],
                prompt_tokens=boundary, supervised=len(ids) - boundary,
                target_span=[boundary, len(ids)])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--e2b", required=True, type=Path)
    parser.add_argument("--e4b", required=True, type=Path)
    parser.add_argument("--tier", choices=(250, 500, 1000), default=1000, type=int)
    parser.add_argument("--out", type=Path, help="Write projected JSONL after all selected rows pass.")
    options = parser.parse_args()
    manifest = read_json(ROOT / "manifest.json")
    for name in ("tokenizer-pins.json", "native-byte-bindings.json"):
        require(sha((ROOT / "e4b" / name).read_bytes()) == manifest["e4b"]["files"][name],
                f"Wrong projection metadata: {name}")
    pins = read_json(ROOT / "e4b" / "tokenizer-pins.json")
    source = tokenizer(options.e2b, pins["e2b"])
    target = tokenizer(options.e4b, pins["e4b"])
    anchors = [render(tok, DUMMY, True) for tok in (source, target)]
    trainer = manifest["arms"]["deepseek-flash"]["trainer"]
    compressed = (ROOT / trainer["file"]).read_bytes()
    require(sha(compressed) == trainer["sha256"], "Wrong DeepSeek source archive")
    raw = gzip.decompress(compressed)
    require(sha(raw) == trainer["jsonl_sha256"], "Wrong DeepSeek source stream")
    lines = raw.splitlines()
    bindings = read_json(ROOT / "e4b" / "native-byte-bindings.json")
    require(len(lines) == len(bindings) == 1000 and len({b["spell_id"] for b in bindings}) == 1000,
            "Wrong ordered spell roster")
    rows = []
    unchanged = 0
    for index in range(options.tier):
        require(bindings[index]["slot"] == index + 1, "Source slots are out of order")
        row = json.loads(lines[index])
        result = project(row, bindings[index], source, target, anchors)
        rows.append(result)
        unchanged += row == result
    output = "".join(canonical(row) + "\n" for row in rows).encode()
    if options.out:
        options.out.write_bytes(output)
    print(canonical({
        "rows": len(rows), "unchanged_rows": unchanged,
        "positions": sum(len(row["input_ids"]) for row in rows),
        "supervised_tokens": sum(row["supervised"] for row in rows),
        "projected_jsonl_sha256": sha(output),
        "model_revision": pins["e4b"]["revision"],
    }))


if __name__ == "__main__":
    main()
