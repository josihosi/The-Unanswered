# E2B training recipe

The matched-training kit supplies the trainer settings below. Completed execution and merge receipts verify the seed, row order, update count, runtime versions, base revision, and LoRA rank, alpha and projection set. The A100 runtime changed the hardware guard from A40 to A100; the compared trainer stack had no other code changes. [RUNS.md](RUNS.md) lists measured results for all 12 fits. The split reconstruction command is offline.

| Component | Recorded configuration |
|---|---|
| Base | `google/gemma-4-E2B-it`, revision `4adf15748de9e1a0097b6274cee9c15836c41c37` |
| Input | Text-only causal LM, frozen embeddings in BF16 |
| Quantization | NF4 4-bit base quantization, double quantization enabled, BF16 compute |
| LoRA | Text attention `q_proj`, `k_proj`, `v_proj`, `o_proj`. Rank 8, alpha 16, dropout 0, no bias |
| Optimizer | AdamW, learning rate 0.0001, weight decay 0, foreach disabled. Gradient clipping at norm 1 |
| Pass | One pass from the pinned base per arm and prefix |
| Seed | 14627 for the Python row shuffle and PyTorch |
| Order | Shuffle in source order with the seed, move the longest row first, then take the first remaining row for each eligible bucket in repair, Weave, Illustrate, Offer order, then keep the remaining shuffled order. Only Weave is supervised in this release |
| Update | Four independent decisions per optimizer update, one forward per decision. No concatenated sequence packing in the matched trainer |
| Objective | Shifted causal cross-entropy on the Weave suffix. Weight each decision's loss by its supervised-token count divided by the update's total supervised-token count |
| Runtime | Linux, Python 3.12, PyTorch 2.10.0+cu128, CUDA 12.8, Transformers 5.27.1, Tokenizers 0.23.3, PEFT 0.22.0, bitsandbytes 0.49.2, Accelerate 1.16.0 |

For the 125-, 250-, 500-, and 1,000-row prefixes, the measured update counts are 32, 63, 125, and 250. The wheel list in `runtime/` pins the measured E2B environment. Hardware, kernels, and dependency builds can affect bit-level reproducibility.

The exported GGUF uses Q4_K_M quantization after a merge into the original BF16 base. The merge applies the FP32 adapter delta and rounds to BF16. The NF4 training base is not the merge source.
