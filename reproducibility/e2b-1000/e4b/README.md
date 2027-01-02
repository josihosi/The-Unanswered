# E4B DeepSeek projection

The follow-up uses the first 250, 500 and 1,000 rows of the accepted DeepSeek E2B dataset. It uses the official Gemma 4 E4B IT snapshot at revision `4ecc2ba63bcac23ba4a767fc87025b1450f84c9c`. The input release, native Weave argument bindings and tokenizer files are checked by SHA-256.

The pinned chat templates and tokenizer configurations are byte-identical. The tokenizer vocabulary and merge data differ, so the script independently encodes the exact native prefix and accepted Weave suffix using E4B. It verifies that both pinned templates serialize the same call, that the prompt and response decode to the original bytes, and that only the accepted action suffix contributes to loss. It fails if a decision exceeds 8,192 tokens. The projected token IDs and label masks happened to remain identical for all 1,000 released DeepSeek examples.

## Reproduce on CPU

Use Python 3.12 with `transformers==5.27.1` and `tokenizers==0.23.3`. Obtain the five small files for each snapshot listed in [tokenizer-pins.json](tokenizer-pins.json) using the specified Hugging Face revisions. Model weights are unnecessary for this command.

From the release root, run the command below. Change the tier to 250 or 500 to reproduce that ordered prefix.

```bash
python e4b/project.py --e2b /path/to/e2b-tokenizer --e4b /path/to/e4b-tokenizer --tier 1000 --out deepseek-e4b-1000.jsonl
```

The command emits the public row envelope and a digest of the resulting JSONL. Omit `--out` to validate without writing projected rows. The private GPU input used the `E4B_TEACHER_ARM_ADMITTED_TOKENS_V1` manifest bound to the original native admission. This public script reproduces its training tensors and order with public identifiers. [CPU validation](validation.json) records the three projection counts and digests.

See [E4B training and export](RUNS.md) for completed fits, artifact checksums, reported costs, and the benchmark instrumentation correction.
