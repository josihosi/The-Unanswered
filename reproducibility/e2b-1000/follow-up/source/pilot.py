"""One combined BF16 LoRA pilot, no benchmark access. 900 train /100 validation; three epochs."""
import argparse,hashlib,json,math,os,random,signal,sys,time
from pathlib import Path
from fit_arm import manifest_check,req,sha,canon,file_sha,PIN,SEED
EPOCHS=3;BATCH=16;BASE_LR=1e-4;WEIGHT_DECAY=.01;CLIP=1.;TOTAL_STEPS=EPOCHS*math.ceil(900/BATCH);WARMUP=math.ceil(.05*TOTAL_STEPS)
def split(rows):
 req(len(rows)==1000 and len({r['trace']for r in rows})==1000 and len({r['family']for r in rows})==1000,'expected one active decision per unique spell')
 byid={r['trace']:r for r in rows};ranked=sorted(byid,key=lambda x:(sha(('unanswered-bf16-pilot-validation-v1:'+str(SEED)+':'+x).encode()),x));val=set(ranked[:100]);train=[r for r in rows if r['trace']not in val];valid=[r for r in rows if r['trace']in val];req(len(train)==900 and len(valid)==100 and not set(r['trace']for r in train)&set(r['trace']for r in valid),'split mismatch');req(not set(r['family']for r in train)&set(r['family']for r in valid),'family overlap')
 receipt=dict(schema='UNANSWERED_BF16_PILOT_SPLIT_V1',seed=SEED,method='sort SHA256(salt:seed:spell id); first100 validation, original row order retained for epoch shuffle',train_ids=[r['trace']for r in train],validation_ids=[r['trace']for r in valid],train_targets=sum(r['supervised']for r in train),validation_targets=sum(r['supervised']for r in valid),train_positions=sum(len(r['input_ids'])for r in train),validation_positions=sum(len(r['input_ids'])for r in valid))
 return train,valid,receipt

def order(train,epoch):
 idx=list(range(len(train)));random.Random(SEED+epoch-1).shuffle(idx);req(sorted(idx)==list(range(900)),'epoch order');return idx

def lr(step):
 req(1<=step<=TOTAL_STEPS,'step out of range')
 if step<=WARMUP:return BASE_LR*step/WARMUP
 return BASE_LR*.5*(1+math.cos(math.pi*(step-WARMUP-1)/(TOTAL_STEPS-WARMUP)))

def save(model,out):
 import torch
 from safetensors.torch import load_file
 from peft import get_peft_model_state_dict
 out.mkdir(mode=0o700,parents=True,exist_ok=False);model.save_pretrained(out,safe_serialization=True,save_embedding_layers=False)
 a=load_file(out/'adapter_model.safetensors',device='cpu');b=get_peft_model_state_dict(model,adapter_name='default',save_embedding_layers=False)
 req(set(a)==set(b) and len(a)==410 and sum(v.numel()for v in a.values())==48316416 and all('lora_' in k and torch.equal(a[k],b[k].cpu()) and a[k].dtype==torch.float32 and torch.isfinite(a[k]).all() for k in a),'adapter checkpoint roundtrip mismatch')
 cfg=json.loads((out/'adapter_config.json').read_bytes());req(cfg['r']==32 and cfg['lora_alpha']==64 and cfg['lora_dropout']==0 and cfg['bias']=='none' and not cfg.get('use_rslora'),'wrong saved config')
 return {name:file_sha(out/name)for name in ('adapter_config.json','adapter_model.safetensors')}

def runtime_check():
 import torch
 from importlib.metadata import version
 versions={s.split('==')[0]:s.split('==')[1]for s in Path(__file__).with_name('runtime.txt').read_text().splitlines()if s}
 req(sys.version_info[:2]==(3,12) and all(version(k).split('+')[0]==v for k,v in versions.items()) and torch.version.cuda=='12.8','runtime package lock')
 return versions

def smoke(train,snapshot,release_sha,split_sha):
 import torch
 from stack_bf16 import load,attach,loss
 versions=runtime_check();torch.manual_seed(SEED);base,metrics=load(snapshot);model=attach(base);model.gradient_checkpointing_enable(gradient_checkpointing_kwargs={'use_reentrant':False});model.train();r=max(train,key=lambda x:len(x['input_ids']))
 with torch.autocast('cuda',dtype=torch.bfloat16):l=loss(model,r,'cuda')
 req(torch.isfinite(l).item()and l.requires_grad and l.item()>0,'bad smoke loss');l.backward();g=[p.grad for p in model.parameters()if p.requires_grad];req(len(g)==410 and all(x is not None and torch.isfinite(x).all()for x in g)and any(x.abs().sum().item()>0 for x in g),'bad smoke adapter gradients');print(json.dumps(dict(status='PASS_FRESH_BF16_PILOT_SMOKE',gpu=torch.cuda.get_device_name(),positions=len(r['input_ids']),targets=r['supervised'],loss=l.item(),peak_reserved=torch.cuda.max_memory_reserved(),metrics=metrics,release=release_sha,split_sha=split_sha,versions=versions)),flush=True)

def fit(train,valid,split_receipt,split_sha,release_sha,snapshot,out,expiry):
 import torch
 from stack_bf16 import load,attach,loss
 from safetensors.torch import load_file
 from peft import get_peft_model_state_dict
 versions=runtime_check();req(os.environ.get('RUNPOD_POD_ID')and expiry-time.time()>240,'approved lease required');signal.alarm(int(expiry-time.time()-30));out.mkdir(mode=0o700,parents=True,exist_ok=False);(out/'split.json').write_bytes(canon(split_receipt)+b'\n')
 with (out/'training.jsonl').open('x')as file:
  def emit(event,**fields):
   x=dict(event=event,**fields);file.write(canon(x).decode()+'\n');file.flush();os.fsync(file.fileno());print(json.dumps(x),flush=True)
  torch.manual_seed(SEED);base,metrics=load(snapshot);model=attach(base);model.gradient_checkpointing_enable(gradient_checkpointing_kwargs={'use_reentrant':False});model.train();params=[p for p in model.parameters()if p.requires_grad];opt=torch.optim.AdamW(params,lr=BASE_LR,weight_decay=WEIGHT_DECAY,foreach=False)
  emit('start',release=release_sha,split_sha=split_sha,seed=SEED,epochs=EPOCHS,effective_batch=BATCH,microbatch=1,updates=TOTAL_STEPS,warmup_steps=WARMUP,lr=BASE_LR,weight_decay=WEIGHT_DECAY,clip=CLIP,train_rows=len(train),val_rows=len(valid),train_targets=split_receipt['train_targets'],val_targets=split_receipt['validation_targets'],runtime=versions,gpu=torch.cuda.get_device_name(),metrics=metrics)
  step=0;epoch_receipts=[]
  for epoch in range(1,EPOCHS+1):
   model.train();idx=order(train,epoch);emit('epoch_start',epoch=epoch,order_sha=sha(canon(idx)),order_ids_sha=sha(canon([train[i]['trace']for i in idx])))
   epoch_loss=epoch_targets=epoch_positions=0
   for k in range(0,len(idx),BATCH):
    step+=1;req(time.time()<expiry-90,'lease deadline');batch=[train[i]for i in idx[k:k+BATCH]];denom=sum(x['supervised']for x in batch);opt.zero_grad(set_to_none=True);rate=lr(step)
    for group in opt.param_groups:group['lr']=rate
    torch.cuda.synchronize();start=time.monotonic();torch.cuda.reset_peak_memory_stats();detail=[]
    for row in batch:
     with torch.autocast('cuda',dtype=torch.bfloat16):value=loss(model,row,'cuda')
     req(value.requires_grad and torch.isfinite(value).item(),'nonfinite training loss');(value*(row['supervised']/denom)).backward();detail.append((float(value.item()),row['supervised'],len(row['input_ids'])))
    req(all(p.grad is not None for p in params),'missing gradient');norm=torch.nn.utils.clip_grad_norm_(params,CLIP,error_if_nonfinite=True).item();req(norm>0,'zero gradient');opt.step();torch.cuda.synchronize();elapsed=time.monotonic()-start
    weighted=sum(v*t for v,t,p in detail);positions=sum(p for v,t,p in detail);epoch_loss+=weighted;epoch_targets+=denom;epoch_positions+=positions
    emit('update',epoch=epoch,step=step,rows=len(batch),loss=weighted/denom,grad_norm=norm,positions=positions,targets=denom,lr=rate,wall_s=elapsed,peak_reserved=torch.cuda.max_memory_reserved())
   req(epoch_targets==split_receipt['train_targets'] and epoch_positions==split_receipt['train_positions'],'training pass counts differ')
   model.eval();val_loss=val_targets=val_positions=0;torch.cuda.synchronize();start=time.monotonic()
   with torch.inference_mode():
    for row in valid:
     with torch.autocast('cuda',dtype=torch.bfloat16):value=loss(model,row,'cuda')
     req(torch.isfinite(value).item()and not value.requires_grad,'bad validation loss');val_loss+=float(value.item())*row['supervised'];val_targets+=row['supervised'];val_positions+=len(row['input_ids'])
   torch.cuda.synchronize();req(val_targets==split_receipt['validation_targets']and val_positions==split_receipt['validation_positions'],'validation counts differ');vl=val_loss/val_targets;checkpoint=out/f'epoch-{epoch:02d}';hashes=save(model,checkpoint);r=dict(epoch=epoch,train_loss=epoch_loss/epoch_targets,val_loss=vl,train_targets=epoch_targets,val_targets=val_targets,val_wall_s=time.monotonic()-start,files=hashes,checkpoint=checkpoint.name);epoch_receipts.append(r);emit('epoch_complete',**r)
  req(step==TOTAL_STEPS and len(epoch_receipts)==3,'incomplete three epochs');best=min(epoch_receipts,key=lambda x:(x['val_loss'],x['epoch']));bestpath=out/best['checkpoint'];model.gradient_checkpointing_disable();model.load_adapter(str(bestpath.resolve()),adapter_name='readback',is_trainable=False,local_files_only=True);v=get_peft_model_state_dict(model,adapter_name='readback',save_embedding_layers=False);a=load_file(bestpath/'adapter_model.safetensors',device='cpu');req(set(a)==set(v) and all(torch.equal(a[k],v[k].cpu())for k in a),'best checkpoint reload mismatch')
  result=dict(selection='minimum held-out validation supervised-token-weighted loss; epoch number tie-break',best_epoch=best['epoch'],best_checkpoint=best['checkpoint'],best_val_loss=best['val_loss'],best_files=best['files'],epochs=epoch_receipts,total_updates=step,release_sha=release_sha,split_sha=split_sha);(out/'best.json').write_bytes(canon(result)+b'\n');emit('complete',**result)

def main():
 p=argparse.ArgumentParser();p.add_argument('mode',choices=('validate','smoke','fit'));p.add_argument('--root',type=Path,required=True);p.add_argument('--release-sha',required=True);p.add_argument('--split-sha');p.add_argument('--snapshot',type=Path);p.add_argument('--output',type=Path);p.add_argument('--expiry',type=int);a=p.parse_args();os.umask(0o077);os.environ.update(HF_HUB_OFFLINE='1',TRANSFORMERS_OFFLINE='1',HF_HUB_DISABLE_TELEMETRY='1',WANDB_DISABLED='true',TOKENIZERS_PARALLELISM='false',HF_HUB_DISABLE_IMPLICIT_TOKEN='1',USE_HUB_KERNELS='NO');m,rows=manifest_check(a.root,a.release_sha,'DeepSeek',1000);train,valid,receipt=split(rows);h=sha(canon(receipt));req(receipt['train_targets']+receipt['validation_targets']==m['target_tokens']and receipt['train_positions']+receipt['validation_positions']==m['total_positions'],'split totals differ')
 if a.mode=='validate':print(json.dumps(dict(status='PASS_SPLIT_VALIDATION_ONLY',split_sha=h,train_rows=len(train),valid_rows=len(valid),train_targets=receipt['train_targets'],validation_targets=receipt['validation_targets'],train_positions=receipt['train_positions'],validation_positions=receipt['validation_positions'],updates=TOTAL_STEPS,warmup=WARMUP,epoch_order_sha=[sha(canon(order(train,i)))for i in range(1,4)])));return
 req(a.snapshot and a.split_sha==h,'missing pinned split');
 if a.mode=='smoke':smoke(train,a.snapshot,a.release_sha,h)
 else:req(a.output and a.expiry,'explicit output and lease required');fit(train,valid,receipt,h,a.release_sha,a.snapshot,a.output,a.expiry)
if __name__=='__main__':main()
