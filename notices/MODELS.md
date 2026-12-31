# Hosted gameplay model

Only the opt-in [OpenAI GPT-6 Luna](https://developers.openai.com/api/docs/models/gpt-6-luna)
Responses service (`gpt-6-luna`) is targeted. It is accessed remotely under
the account holder's [service agreement](https://openai.com/policies/services-agreement/).
Current [pricing](https://openai.com/api/pricing/) and
[data controls](https://developers.openai.com/api/docs/guides/your-data) apply.

No weights, model adapters for training, provider responses or authentication
material are distributed. The MIT license applies to this project's protocol
code. It grants no provider access or model redistribution rights. No training,
fine-tuning or extraction is part of the game.

## Separate research models

The independent research workflow used
[Qwen4-35B-A3B](https://openrouter.ai/qwen/qwen4-35b-a3b) and
[DeepSeek-V4.1-Flash-1214](https://openrouter.ai/deepseek/deepseek-v4.1-flash-1214)
through OpenRouter/Wafer to draft candidate wording, not as the game runtime.
Native engine validation supplied the training decision targets. The student
model and QLoRA methodology are documented in
[QLoRA experiments](../docs/QLORA-EXPERIMENTS.md).

The respective published weight licenses are
[Apache-2.0](https://huggingface.co/Qwen/Qwen4-35B-A3B) and
[MIT](https://huggingface.co/deepseek-ai/DeepSeek-V4.1-Flash-1214).
As checked on 31 December 2026 the models were listed as eligible for text
distillation by [OpenRouter](https://openrouter.ai/collections/distillable-models/).
That is not a blanket hosted-output redistribution license. The separate
[OpenRouter terms](https://openrouter.ai/terms),
[Wafer terms](https://www.wafer.ai/terms) and model-specific terms apply.
No research model weights, adapters, raw provider responses or authentication
material are distributed. See the [data notice](DATASETS.md) for publication
boundaries.
