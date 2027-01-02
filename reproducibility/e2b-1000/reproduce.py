#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Verify the published tensors and materialize their ordered experiment prefixes."""
import argparse
import gzip
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent
TIERS = (125, 250, 500, 1000)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def load_lines(file):
    raw = (ROOT / file['file']).read_bytes()
    plain = gzip.decompress(raw)
    if digest(raw) != file['sha256'] or digest(plain) != file['jsonl_sha256']:
        raise ValueError(f"Checksum mismatch for {file['file']}")
    return plain.splitlines(keepends=True)


def run(output, arm_filter, tier_filter):
    manifest = json.loads((ROOT / 'manifest.json').read_bytes())
    common_ids = None
    report = {}
    for arm, meta in manifest['arms'].items():
        if arm_filter and arm != arm_filter:
            continue
        train, words = load_lines(meta['trainer']), load_lines(meta['wordings'])
        ids = []
        targets = 0
        maximum = 0
        for i, (row, text) in enumerate(zip(train, words, strict=True), 1):
            r, w = json.loads(row), json.loads(text)
            cut, x, y = r['prompt_tokens'], r['input_ids'], r['labels']
            if not (r['frozen_slot'] == w['slot'] == i and r['slot_id'] == w['spell_id']
                    and r['teacher'] == w['arm'] == arm and r['op'] == 'weave'
                    and 0 < cut < len(x) <= manifest['model']['context_limit']
                    and y == [-100] * cut + x[cut:]
                    and r['supervised'] == len(x) - cut and r['target_span'] == [cut, len(x)]
                    and digest(w['wording'].encode()) == w['wording_sha256']):
                raise ValueError(f'Invalid row, stored mask or provenance at {arm}/{i}')
            ids.append(r['slot_id'])
            targets += r['supervised']
            maximum = max(maximum, len(x))
            if i in TIERS:
                rec = meta['prefixes'][str(i)]
                prefix, text_prefix = b''.join(train[:i]), b''.join(words[:i])
                if (rec['public_trainer_jsonl_sha256'] != digest(prefix)
                        or rec['public_wordings_jsonl_sha256'] != digest(text_prefix)
                        or rec['supervised_tokens'] != targets
                        or rec['maximum_sequence_tokens'] != maximum):
                    raise ValueError(f'Prefix mismatch at {arm}/{i}')
                report[f'{arm}/{i}'] = {'rows': i, 'supervised_tokens': targets,
                                        'maximum_sequence_tokens': maximum}
                if output is not None and (tier_filter is None or i == tier_filter):
                    dest = output / arm
                    dest.mkdir(parents=True, exist_ok=True)
                    (dest / f'{i}.train.jsonl').write_bytes(prefix)
                    (dest / f'{i}.wordings.jsonl').write_bytes(text_prefix)
        if len(ids) != 1000 or len(set(ids)) != 1000 or (common_ids is not None and ids != common_ids):
            raise ValueError(f'Spell order differs for {arm}')
        ordered_bytes=(json.dumps(ids,ensure_ascii=False,separators=(',',':'))+'\n').encode()
        if digest(ordered_bytes)!=manifest['shared_ordered_spell_ids_sha256']:
            raise ValueError(f'Spell order checksum differs for {arm}')
        common_ids = ids
    print(json.dumps(report, indent=2, sort_keys=True))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, help='Write uncompressed split inputs here; omit for validation only')
    parser.add_argument('--arm', choices=('deepseek-flash', 'mistral-flash', 'qwen-a3b'))
    parser.add_argument('--tier', type=int, choices=TIERS)
    args = parser.parse_args()
    run(args.out,args.arm,args.tier)
