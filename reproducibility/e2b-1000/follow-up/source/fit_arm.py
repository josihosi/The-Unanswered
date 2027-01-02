"""One independent fresh-base fit. Receives only admitted pretokenized private train rows; no eval, no provisioning."""
import argparse,gzip,hashlib,json,math,os,random,signal,sys,time
from pathlib import Path
PIN=json.loads(Path(__file__).with_name('pin.json').read_text()); SEED=14627; ARMS={'Qwen','DeepSeek','Mistral'}

def req(c,msg):
 if not c: raise ValueError(msg)
def sha(b):return hashlib.sha256(b).hexdigest()
def canon(v):return json.dumps(v,ensure_ascii=False,sort_keys=True,separators=(',',':'),allow_nan=False).encode()
def file_sha(path):
 with path.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def hash64(v):return isinstance(v,str) and len(v)==64 and all(c in '0123456789abcdef' for c in v)
def read_json(path):return json.loads(path.read_bytes())
def manifest_check(root, expected_sha, arm, n):
 mpath=root/'release.json'; req(file_sha(mpath)==expected_sha,'release digest mismatch');m=read_json(mpath)
 req(m['schema']=='E2B_TEACHER_ARM_ADMITTED_TOKENS_V1' and m['arm']==arm and arm in ARMS and m['session_count']==n,'wrong exact arm/tier')
 req(m['model_revision']==PIN['commit'] and m['seed']==SEED and m['protected_benchmark_excluded'] is True and m['admitted_only'] is True and m['private_research_rights'] is True,'release policy mismatch')
 req(all(hash64(m[k]) for k in ('admission_receipt_sha256','stock_loader_receipt_sha256','source_identity_inventory_sha256','rows_sha256')),'unbound exact source admission')
 req(set(m['row_family_ids'])==set(m['admitted_ids']) and len(m['admitted_ids'])==n and len(set(m['admitted_ids']))==n,'incorrect admitted row count')
 req(all(isinstance(x,str) and x for x in m['admitted_ids']),'invalid row id')
 path=root/'tokens.jsonl.gz'; req(file_sha(path)==m['rows_sha256'],'token file hash mismatch')
 seen=set(); ids=set(); rows=[]; total_positions=total_targets=0
 for line in gzip.open(path,'rt',encoding='utf-8'):
  x=json.loads(line); ident=x['trace']; op=x['op']; step=x['step']; ids.add(ident)
  req(ident in m['admitted_ids'] and x['family']==m['row_family_ids'][ident] and op in ('weave','illustrate','offer'),'row not admitted to this arm')
  req((ident,step) not in seen and type(step) is int and step>=0,'duplicate action');seen.add((ident,step))
  ids0=x['input_ids']; labels=x['labels']; cut=x['prompt_tokens']; sup=x['supervised']
  req(type(cut) is int and type(sup) is int and sup>0 and 0<cut<len(ids0)<=131072 and len(ids0)==len(labels) and cut+sup==len(ids0),'context or supervised span mismatch')
  req(all(type(t) is int and t>=0 for t in ids0) and all(type(t) is int for t in labels) and labels==[-100]*cut+ids0[cut:],'assistant-only exact loss mask mismatch')
  req(ids0[cut]==48 and ids0[-2:]==[49,50] and 51 not in ids0[cut:] and ids0.count(2)==1,'native delimiter mismatch')
  req(type(x['repair']) is bool,'invalid repair flag'); total_positions+=len(ids0);total_targets+=sup;rows.append(x)
 req(ids==set(m['admitted_ids']) and len(rows)==m['active_decisions'] and total_positions==m['total_positions'] and total_targets==m['target_tokens'],'release counts differ')
 # Each exact native source is bound to the immutable action digest map exported by the admitted loader.
 req(m['active_row_sha256']==sha(canon(rows)),'active token row inventory differs')
 return m,rows

def order_rows(rows):
 from gate import ordering
 return ordering(rows)

def offline_order(rows):
 idx=list(range(len(rows)));random.Random(SEED).shuffle(idx)
 first=[max(idx,key=lambda i:len(rows[i]['input_ids']))]
 for group in ('repair','weave','illustrate','offer'):
  for i in idx:
   if i not in first and (rows[i]['repair'] if group=='repair' else rows[i]['op']==group):first.append(i);break
 return first+[i for i in idx if i not in first]

def save(model,path):
 import torch
 from safetensors.torch import load_file
 from peft import get_peft_model_state_dict
 path.mkdir(mode=0o700,parents=True,exist_ok=False)
 model.save_pretrained(path,safe_serialization=True,save_embedding_layers=False)
 a=load_file(path/'adapter_model.safetensors',device='cpu');b=get_peft_model_state_dict(model,adapter_name='default',save_embedding_layers=False)
 req(set(a)==set(b) and len(a)==200 and all('lora_' in k and torch.equal(a[k],b[k].cpu()) and torch.isfinite(a[k]).all() for k in a),'adapter roundtrip mismatch')
 return {name:file_sha(path/name) for name in ('adapter_config.json','adapter_model.safetensors')},a

def fit(root, release_sha, arm,n,snapshot,out,expiry):
 os.umask(0o077); os.environ.update(HF_HUB_OFFLINE='1',TRANSFORMERS_OFFLINE='1',HF_HUB_DISABLE_TELEMETRY='1',WANDB_DISABLED='true',TOKENIZERS_PARALLELISM='false',HF_HUB_DISABLE_IMPLICIT_TOKEN='1',USE_HUB_KERNELS='NO')
 m,rows=manifest_check(root,release_sha,arm,n)
 import torch
 from importlib.metadata import version
 from stack import load,attach,loss
 from peft import get_peft_model_state_dict
 versions={s.split('==')[0]:s.split('==')[1] for s in Path(__file__).with_name('runtime.txt').read_text().splitlines() if s}
 req(sys.version_info[:2]==(3,12) and all(version(k).split('+')[0]==v for k,v in versions.items()) and torch.version.cuda=='12.8','runtime package lock')
 req(os.environ.get('RUNPOD_POD_ID') and expiry-time.time()>240,'approved GPU lease not present');signal.alarm(int(expiry-time.time()-30))
 order=order_rows(rows);req(order==offline_order(rows) and sorted(order)==list(range(len(rows))),'stock order drift')
 out.mkdir(mode=0o700,parents=True,exist_ok=False)
 with (out/'training.jsonl').open('x') as log:
  def emit(event,**fields):
   x=dict(event=event,**fields); log.write(canon(x).decode()+'\n');log.flush();os.fsync(log.fileno());print(json.dumps(x),flush=True)
  torch.manual_seed(SEED); model,metrics=load(snapshot); model=attach(model); model.gradient_checkpointing_enable(gradient_checkpointing_kwargs={'use_reentrant':False});model.train();params=[p for p in model.parameters() if p.requires_grad];opt=torch.optim.AdamW(params,lr=1e-4,weight_decay=0.,foreach=False)
  steps=math.ceil(len(order)/4); checkpoints={1,math.ceil(steps/2),steps}; final=None
  emit('start',arm=arm,sessions=n,release=release_sha,seed=SEED,steps=steps,positions=m['total_positions'],targets=m['target_tokens'],runtime=versions,gpu=torch.cuda.get_device_name(),metrics=metrics,order_sha256=sha(canon(order)))
  for step in range(steps):
   req(time.time()<expiry-90,'lease deadline'); batch=[rows[i] for i in order[4*step:4*step+4]]; denom=sum(x['supervised'] for x in batch); opt.zero_grad(set_to_none=True); torch.cuda.synchronize();start=time.monotonic();torch.cuda.reset_peak_memory_stats(); detail=[]
   for row in batch:
    with torch.autocast('cuda',dtype=torch.bfloat16):value=loss(model,row,'cuda')
    req(value.requires_grad and torch.isfinite(value).item(),'nonfinite or detached loss'); (value*(row['supervised']/denom)).backward();detail.append((float(value.item()),row['supervised'],len(row['input_ids'])))
   req(all(p.grad is not None for p in params),'missing gradient');norm=torch.nn.utils.clip_grad_norm_(params,1.,error_if_nonfinite=True).item();req(norm>0,'zero gradient');opt.step();torch.cuda.synchronize(); elapsed=time.monotonic()-start
   emit('update',step=step+1,loss=sum(v*t for v,t,p in detail)/denom,grad_norm=norm,positions=sum(p for v,t,p in detail),targets=denom,wall_s=elapsed,peak_reserved=torch.cuda.max_memory_reserved())
   if step+1 in checkpoints:
    final,a=save(model,out/f'step-{step+1:04d}'); emit('checkpoint',step=step+1,files=final)
  model.gradient_checkpointing_disable();path=out/f'step-{steps:04d}'; model.load_adapter(str(path.resolve()),adapter_name='readback',is_trainable=False,local_files_only=True); values=get_peft_model_state_dict(model,adapter_name='readback',save_embedding_layers=False); req(set(a)==set(values) and all(torch.equal(values[k].cpu(),a[k]) for k in a),'final reloaded checkpoint mismatch')
  emit('complete',arm=arm,sessions=n,steps=steps,final_checkpoint=path.name,files=final)
 if expiry<=time.time():raise ValueError('lease expired')

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('mode',choices=('validate','fit'));p.add_argument('--root',type=Path,required=True);p.add_argument('--release-sha',required=True);p.add_argument('--arm',choices=sorted(ARMS),required=True);p.add_argument('--sessions',type=int,required=True);p.add_argument('--snapshot',type=Path);p.add_argument('--output',type=Path);p.add_argument('--expiry',type=int)
 a=p.parse_args(); req(a.sessions in (125,250,375,500,1000),'unapproved tier');
 if a.mode=='validate':
  m,rows=manifest_check(a.root,a.release_sha,a.arm,a.sessions);print(json.dumps(dict(status='PASS_INACTIVE_RELEASE_FORMAT_ONLY',arm=a.arm,sessions=a.sessions,targets=m['target_tokens'],positions=m['total_positions'],steps=math.ceil(len(rows)/4),order_sha256=sha(canon(offline_order(rows))))))
 else:
  req(a.snapshot and a.output and a.expiry,'explicit bounded fit required');fit(a.root,a.release_sha,a.arm,a.sessions,a.snapshot,a.output,a.expiry)
