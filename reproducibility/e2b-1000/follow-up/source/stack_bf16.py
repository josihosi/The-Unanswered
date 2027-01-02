"""Frozen BF16 Gemma4 E2B; rank32 full text projection LoRA only."""
import re,torch
from collections import Counter
from pathlib import Path
from peft import LoraConfig,get_peft_model
from transformers import AutoConfig,AutoModelForCausalLM
from adapter import require
from pin import PIN,verify
ATTN={'text_config':'sdpa','audio_config':'eager','vision_config':'eager'}
TARGET=r'model\.language_model\.layers\.\d+\.(?:self_attn\.(?:q_proj|k_proj|v_proj|o_proj)|mlp\.(?:gate_proj|up_proj|down_proj))'
EXPECTED=dict(q_proj=35,o_proj=35,k_proj=15,v_proj=15,gate_proj=35,up_proj=35,down_proj=35)
def inventory(m):
 selected={k:(l.in_features,l.out_features)for k,l in m.named_modules()if isinstance(l,torch.nn.Linear) and re.fullmatch(TARGET,k)}
 require(len(selected)==205 and dict(Counter(k.split('.')[-1]for k in selected))==EXPECTED,'unexpected projection inventory')
 require(sum(32*(a+b)for a,b in selected.values())==48316416,'unexpected adapter size geometry')
 return selected
def attach(m):
 selected=inventory(m);m.requires_grad_(False)
 l=get_peft_model(m,LoraConfig(r=32,lora_alpha=64,target_modules=TARGET,lora_dropout=0.,bias='none',task_type='CAUSAL_LM'))
 trained={n:p for n,p in l.named_parameters()if p.requires_grad}
 require(len(trained)==410 and sum(p.numel()for p in trained.values())==48316416,'unexpected trainable geometry')
 expected={f'base_model.model.{n}.lora_{side}.default.weight':((32,a)if side=='A'else(b,32))for n,(a,b)in selected.items()for side in ('A','B')}
 require(set(trained)==set(expected) and all(tuple(trained[n].shape)==expected[n]for n in trained),'unexpected trainable names/shapes')
 for n,p in trained.items():
  if p.dtype!=torch.float32:p.data=p.data.float()
 require(all(p.dtype==torch.bfloat16 and not p.requires_grad for n,p in l.named_parameters()if n not in trained),'frozen base parameter precision/gradient drift')
 return l
def load(path):
 path=Path(path);require((path/'model.safetensors').stat().st_size==PIN['weight_bytes'],'weight size');verify(path,True)
 require({f.name for f in path.iterdir()}==set(PIN['files'])|{'model.safetensors'}and all(f.is_file()and not f.is_symlink()for f in path.iterdir()),'snapshot inventory mismatch')
 require(torch.cuda.is_available() and torch.cuda.device_count()==1 and torch.cuda.is_bf16_supported(),'one BF16 CUDA GPU required')
 require('A100-SXM4-80GB'in torch.cuda.get_device_name() and torch.cuda.get_device_properties(0).total_memory>72*2**30,'unapproved GPU')
 cfg=AutoConfig.from_pretrained(str(path),local_files_only=True,trust_remote_code=False)
 with torch.device('meta'):
  meta=AutoModelForCausalLM.from_config(cfg,dtype=torch.bfloat16,attn_implementation=dict(ATTN));expected=inventory(meta);total=sum(p.numel()for p in meta.parameters());ple=meta.model.language_model.embed_tokens_per_layer.weight.numel();require(ple==2348810240 and total==5104297504,'base geometry');del meta
 m,info=AutoModelForCausalLM.from_pretrained(str(path),dtype=torch.bfloat16,local_files_only=True,device_map={'':0},trust_remote_code=False,use_safetensors=True,attn_implementation=dict(ATTN),output_loading_info=True)
 require(not any(info.get(k)for k in ['missing_keys','unexpected_keys','mismatched_keys','error_msgs','conversion_errors']),'checkpoint key mismatch')
 require(inventory(m)==expected and all(p.dtype==torch.bfloat16 and p.device.type=='cuda'for p in m.parameters()),'base offload or non-BF16 parameter')
 lm=m.model.language_model;require(lm.config._attn_implementation=='sdpa' and lm.embed_tokens_per_layer.weight.dtype==lm.embed_tokens.weight.dtype==torch.bfloat16,'backend or embedding dtype')
 require(m.get_input_embeddings().weight is m.get_output_embeddings().weight,'untied base');m.requires_grad_(False)
 return m,dict(base_parameters=total,base_dtype='bfloat16',quantized_parameters=0,projections=EXPECTED,adapter_trainables=48316416,adapter_tensor_count=410,ple_bf16_bytes=2*ple,rank=32,alpha=64,scaling=2)
def loss(m,row,device):
 x=torch.tensor([row['input_ids']],dtype=torch.long,device=device);labels=torch.tensor(row['labels'],dtype=torch.long,device=device);j=torch.where(labels!=-100)[0]
 require(j.numel()==row['supervised']>0 and j[0].item()==row['prompt_tokens']and torch.equal(labels[j],x[0,j])and j.numel()==x.shape[1]-row['prompt_tokens'],'invalid target region')
 logits=m(input_ids=x,logits_to_keep=j-1,use_cache=False).logits[0];require(logits.shape[0]==j.numel(),'sparse projection mismatch');return torch.nn.functional.cross_entropy(logits.float(),labels[j])
