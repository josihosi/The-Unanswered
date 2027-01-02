"""Text attention QLoRA. No implicit download, no autocast of frozen embedding tables to FP32."""
import re
from collections import Counter
from pathlib import Path
import torch
from peft import LoraConfig,get_peft_model
from transformers import AutoConfig,AutoModelForCausalLM
from transformers.quantizers.quantizers_utils import should_convert_module
from adapter import require
from pin import PIN,verify
ATTN={'text_config':'sdpa','audio_config':'eager','vision_config':'eager'}
TARGET=r'model\.language_model\.layers\.\d+\.self_attn\.(?:q_proj|k_proj|v_proj|o_proj)'
QUANT=r'model\.language_model\.layers\.\d+\.(?:self_attn\.(?:q_proj|k_proj|v_proj|o_proj)|mlp\.(?:gate_proj|up_proj|down_proj))'
def plan(path):
 verify(path)
 config=AutoConfig.from_pretrained(str(path),local_files_only=True,trust_remote_code=False)
 with torch.device('meta'):
  m=AutoModelForCausalLM.from_config(config,dtype=torch.bfloat16,attn_implementation=dict(ATTN))
  linear={k:l.weight.numel() for k,l in m.named_modules()if isinstance(l,torch.nn.Linear)}
  selected={k for k in linear if re.fullmatch(QUANT,k)}
  # Skip every other linear, even if transformers adds another multimodal projection.
  skip=sorted(set(linear)-selected)
  require(selected=={k for k in linear if should_convert_module(k,skip)},'bnb policy mismatch')
  counts=dict(Counter(n.split('.')[-1]for n in selected))
  require(counts==dict(q_proj=35,o_proj=35,k_proj=15,v_proj=15,up_proj=35,gate_proj=35,down_proj=35),'unexpected targets')
  lm=m.model.language_model
  totals=sum(p.numel()for p in m.parameters());bits=sum(linear[k] for k in selected)
  ple=lm.embed_tokens_per_layer.weight.numel()
  require(ple==2348810240 and m.get_input_embeddings().weight is m.get_output_embeddings().weight,'embedding layout')
  l=attach(m)
  metrics=dict(base_parameters_meta=totals,quantized_parameters=bits,projections=counts,
      ideal_bytes_no_overhead=(totals-bits)*2+bits//2,ple_bf16_bytes=2*ple,
      adapter_trainables=sum(p.numel()for p in l.parameters()if p.requires_grad))
 return selected,skip,metrics
def attach(m):
 l=get_peft_model(m,LoraConfig(r=64,lora_alpha=128,target_modules=TARGET,lora_dropout=0.,bias='none',task_type='CAUSAL_LM'))
 trained=[(n,p)for n,p in l.named_parameters()if p.requires_grad]
 require(len(trained)==200 and sum(p.numel()for n,p in trained)==21430272 and all('.language_model.layers.'in n and '.self_attn.'in n and 'lora_'in n for n,p in trained),'unexpected trainables')
 for n,p in trained:
  if p.dtype!=torch.float32:p.data=p.data.float()
 return l
def load(path):
 from transformers import BitsAndBytesConfig
 from bitsandbytes.nn import Linear4bit
 path=Path(path)
 require((path/'model.safetensors').stat().st_size==PIN['weight_bytes'],'weight size')
 verify(path,True)
 require({f.name for f in path.iterdir()}==set(PIN['files'])|{'model.safetensors'}and all(f.is_file()and not f.is_symlink()for f in path.iterdir()),'unexpected snapshot entries')
 require(torch.cuda.is_available() and torch.cuda.device_count()==1 and torch.cuda.is_bf16_supported(),'one BF16 CUDA device required')
 require('A100-SXM4-80GB'in torch.cuda.get_device_name() and torch.cuda.get_device_properties(0).total_memory>72*2**30,'unapproved GPU')
 selected,skip,metrics=plan(path)
 q=BitsAndBytesConfig(load_in_4bit=True,bnb_4bit_quant_type='nf4',bnb_4bit_use_double_quant=True,
                      bnb_4bit_compute_dtype=torch.bfloat16,llm_int8_skip_modules=skip)
 m,info=AutoModelForCausalLM.from_pretrained(str(path),dtype=torch.bfloat16,local_files_only=True,
   quantization_config=q,device_map={'':0},trust_remote_code=False,use_safetensors=True,
   attn_implementation=dict(ATTN),output_loading_info=True)
 require(not any(info.get(k)for k in ['missing_keys','unexpected_keys','mismatched_keys','error_msgs','conversion_errors']),'checkpoint key mismatch')
 mods={k:l for k,l in m.named_modules()if isinstance(l,Linear4bit)}
 require(set(mods)==selected and all(l.weight.quant_state is not None and l.weight.quant_state.quant_type=='nf4'and l.weight.quant_state.nested for l in mods.values()),'NF4 placement')
 lm=m.model.language_model
 require(lm.config._attn_implementation=='sdpa' and lm.embed_tokens_per_layer.weight.dtype==lm.embed_tokens.weight.dtype==torch.bfloat16,'text backend or tables')
 require(m.get_input_embeddings().weight is m.get_output_embeddings().weight and all(p.device.type=='cuda' for p in m.parameters()),'offload or untied')
 # Do not call prepare_model_for_kbit_training, which can upcast the two huge frozen embeddings.
 m.requires_grad_(False)
 return m,metrics
def loss(m,row,device):
 x=torch.tensor([row['input_ids']],dtype=torch.long,device=device)
 labels=torch.tensor(row['labels'],dtype=torch.long,device=device)
 j=torch.where(labels!=-100)[0]
 require(j.numel()==row['supervised']>0 and j[0].item()==row['prompt_tokens']and torch.equal(labels[j],x[0,j])and j.numel()==x.shape[1]-row['prompt_tokens'],'invalid target region')
 logits=m(input_ids=x,logits_to_keep=j-1,use_cache=False).logits[0]
 require(logits.shape[0]==j.numel(),'unexpected sparse projection')
 return torch.nn.functional.cross_entropy(logits.float(),labels[j])
