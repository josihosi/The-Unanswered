"""Strict local per-decision examples, with no trajectory-wide or tool-result loss."""
from pathlib import Path
import json,re,hashlib
import jsonschema
from pin import verify
def require(condition,why):
 if not condition:raise ValueError(why)
def canon(d):return json.dumps(d,separators=(',',':'),ensure_ascii=False,sort_keys=True,allow_nan=False)
def digest(s):return hashlib.sha256(s.encode()).hexdigest()
def obj(s):
 def reject_duplicate(pairs):
  d=dict(pairs);require(len(d)==len(pairs),'duplicate field');return d
 r=json.loads(s,object_pairs_hook=reject_duplicate);canon(r);return r
def tokenizer(path):
 verify(path)
 from transformers import AutoTokenizer
 return AutoTokenizer.from_pretrained(str(path),local_files_only=True,trust_remote_code=False)
def safe(x):
 # Block injected chat-control tokens, including non-chat special tokens.
 if isinstance(x,str):
  require(not re.search(r'<\||\|>|<(?:bos|eos|pad|mask|unk)>',x),'reserved delimiter')
 elif isinstance(x,dict):
  for k,v in x.items():safe(k);safe(v)
 elif isinstance(x,list):
  for v in x:safe(v)
def expand(spec):
 # Closed vocabulary used by this native menu only. Validate refs before using jsonschema.
 def walk(v,path):
  if isinstance(v,list):return [walk(a,path)for a in v]
  if type(v)!=dict:return v
  require(not set(v).intersection({'$id','$dynamicRef','$recursiveRef'}),'unsupported schema feature')
  if '$ref'in v:
   ref=v['$ref']
   require(len(v)==1 and re.fullmatch(r'#/[\$]defs/[a-zA-Z_0-9-]+',ref) and ref not in path,'unsupported or recursive ref')
   return walk(spec['$defs'][ref[8:]],path+[ref])
  return {k:walk(a,path)for k,a in v.items()if k!='$defs'}
 return walk(spec,[])
from functools import lru_cache
@lru_cache(maxsize=32)
def checked(raw):
 spec=obj(raw)
 jsonschema.Draft202012Validator.check_schema(expand(spec))
 jsonschema.Draft202012Validator.check_schema(spec)
def byname(menu):
 d={}
 for t in menu:
  f=t['function'];n=f['name'];require(t['type']=='function' and re.fullmatch('[a-zA-Z_][a-zA-Z_0-9]*',n)and n not in d,'invalid menu')
  spec=f['parameters'];require(spec['type']=='object' and spec.get('additionalProperties') is False,'require closed arguments')
  require(set(f)=={'name','description','strict','parameters'} and f['strict']is True,'strict menu required')
  checked(canon(spec));d[n]=spec
 require(len(d)>0,'empty menu');return d
def assistant(call,i):
 return {'role':'assistant','tool_calls':[{'type':'function','id':i if isinstance(i,str)else f'c{i}','function':call}]}
def render(t,messages,menu,generation):
 # Carry the unabridged schema once in the declaration, avoiding template projection losses.
 declarations=[{'type':'function','function':{'name':f['name'],'description':f['description']+'\nStrict JSON Schema\n'+canon(f['parameters'])}}for f in [z['function']for z in menu]]
 return t.apply_chat_template(messages,tools=declarations,enable_thinking=False,tokenize=False,add_generation_prompt=generation)
def validate(call,menu):
 require(set(call)=={'name','arguments'}and isinstance(call['arguments'],dict),'call shape')
 safe(call);spec=byname(menu).get(call['name']);require(spec is not None,'not currently available')
 jsonschema.Draft202012Validator(spec).validate(call['arguments'])
def parse(t,prefix,suffix,menu):
 require(suffix.startswith('<|tool_call>call:')and suffix.endswith('<tool_call|><|tool_response>')and suffix.count('<|tool_call>')==1,'incomplete or multiple')
 p=t.parse_response(suffix,prefix=prefix);require(not p.get('content')and not p.get('thinking')and len(p.get('tool_calls',[]))==1,'not one call')
 call=p['tool_calls'][0]['function'];validate(call,menu)
 # Refuse parser recovery, duplicate keys or loss of information. Canonical ordering is intentional.
 base=[{'role':'user','content':'x'}]
 a=render(t,base,menu,True);b=render(t,base+[assistant(call,1)],menu,False)
 require(b==a+suffix,'noncanonical or lossy call')
 return call
def verify_history(history):
 pending=None;seen=set()
 for msg in history:
  if pending is not None:
   require(msg['role']=='tool' and msg['tool_call_id']==pending['id'] and msg['name']==pending['function']['name'] and isinstance(msg['content'],str),'unmatched tool result')
   pending=None
  elif msg['role']=='assistant':
   require(len(msg['tool_calls'])==1 and not msg.get('content') and not msg.get('reasoning') and not msg.get('reasoning_content'),'call only')
   pending=msg['tool_calls'][0]
   require(pending['id'] not in seen and isinstance(pending['function']['arguments'],dict),'bad ID or arguments')
   seen.add(pending['id'])
  else:require(msg['role']=='user','orphaned response')
 require(pending is None,'missing response')
def prompt(t,system,user,history,menu):
 verify_history(history)
 safe([system,user,menu,history]);byname(menu)
 m=[{'role':'system','content':system},
    {'role':'user','content':user}]+history
 prefix=render(t,m,menu,True)
 for f in [z['function']for z in menu]:
  require(f['description']+'\nStrict JSON Schema\n'+canon(f['parameters'])in prefix,'schema text lost')
 return m,prefix
def encode(t,s):return t.encode(s,add_special_tokens=False)
def prepare(t,tr,limit=8192):
 require(0<limit<=131072,'context cap');history=[];out=[];by_id={}
 require(len(tr['steps'])>0,'empty trace')
 for i,z in enumerate(tr['steps']):
  cid=z['call_id'];parents=z['history_ids']
  require(isinstance(cid,str)and cid and cid not in by_id and len(set(parents))==len(parents),'identity')
  require([k for k in by_id if k in parents]==parents,'missing or reordered receipt')
  if i and tr['steps'][i-1]['outcome']=='rejected':
   require(parents and parents[-1]==tr['steps'][i-1]['call_id'],'lost repair')
  history=[msg for ident in parents for msg in by_id[ident]]
  call=z['call'];menu=z['tools'];safe(call)
  require(isinstance(z['supervise'],bool)and z['outcome']in ['accepted','rejected'],'missing review')
  require(not z['supervise']or z['outcome']=='accepted','rejected action targeted')
  # Validator-level rejections can be kept as context. Only structured calls with known names.
  require(call['name']in byname(menu)and isinstance(call['arguments'],dict),'bad history')
  if z['outcome']=='accepted':validate(call,menu)
  m,prefix=prompt(t,z['system'],z['user'],history,menu)
  a=assistant(call,cid);s=render(t,m+[a],menu,False)
  require(s.startswith(prefix),'history mutated');suffix=s[len(prefix):]
  ids=encode(t,s);pre=encode(t,prefix);cut=len(pre)
  require(ids[:cut]==pre and t.decode(ids[cut:],skip_special_tokens=False,clean_up_tokenization_spaces=False)==suffix,'token boundary')
  require(len(ids)<=limit,'overlength: '+str(len(ids))+' > '+str(limit))
  require(ids[cut]==48 and ids[-2:]==[49,50] and ids.count(2)==1,'bad native terminators')
  if z['outcome']=='accepted':
   require(canon(parse(t,prefix,suffix,menu))==canon(call),'roundtrip')
  labels=[-100]*len(ids)
  if z['supervise']:labels[cut:]=ids[cut:]
  require(isinstance(z['result'],str)and z['result'].strip(),'missing original receipt')
  safe(z['result'])
  r={'role':'tool','name':call['name'],'tool_call_id':cid,'content':z['result']}
  post=render(t,m+[a,r],menu,True)
  require(post.startswith(s)and post.endswith('<tool_response|>')and z['result'] in post,'tool error/result lost')
  require(all(h['content']in prefix for h in history if h['role']=='tool'),'history omitted')
  out.append(dict(trace=tr['id'],family=tr['family'],step=i,menu_sha=digest(canon(menu)),input_ids=ids,labels=labels,
                  prompt_tokens=cut,supervised=len(ids)-cut if z['supervise']else 0))
  by_id[cid]=[a,r]
  require(z.get('followup')is None,'capture followup in actual current context')
 require(out[-1]['supervised']>0,'no final target')
 return out
