"""CPU-only admission. The operator supplies a trusted external commitment to the final release."""
import gzip, math, random, statistics, sys, re
from pathlib import Path
from adapter import (canon, obj, require, digest, tokenizer, prompt, assistant, encode, prepare, validate, verify_history)
from pin import PIN, verify, sha
HERE=Path(__file__).resolve().parent
FILES=['train.jsonl','registry.json','events.jsonl','dev.jsonl','review.json']
PILOT=('799fef9c83b92c93211d10d507733c375a0d6645c27b4a11bbb3999703cc988a','f99ae721133c6e0191f48be04524922e846c129715e9939cba6e4bd958f7813e')
FIELDS=('rights','semantic','practice','equipped','controls','replay','anchors','loss_review')
def hash64(s):return isinstance(s,str)and bool(re.fullmatch('[0-9a-f]{64}',s)) and len(set(s))>4
def lines(path):return [obj(line)for line in path.read_text().splitlines()]
def checked(p,h):
 require(hash64(h)and p.is_file() and not p.is_symlink()and sha(p)==h,'unapproved bytes '+p.name)
def environment(path):
 verify(path)
 checked(HERE/'adapter.py','6e778faf0e7c96434d8f6475b54d15c1eb7225c462e6bb6e5df1ecec93e6212f')
 checked(HERE/'pin.json','89032e9143b53c5a0b3c0c65fccb27eceb776e2a90fea13ba01f92dce859c3c2')
 cfg=obj((Path(path)/'config.json').read_text())['text_config']
 limit=cfg['max_position_embeddings']
 require(limit==131072 and cfg['model_type']=='gemma4_text','unexpected checkpoint config')
 return limit
def wire(w):
 require(w['parallel_tool_calls'] is False and w['tool_choice']=='required'and w['input'][0]['role']=='user','wrong runtime')
 hist=[]; ids=[]
 for a,b in zip(w['input'][1::2],w['input'][2::2],strict=True):
  require(a['type']=='function_call'and b['type']=='function_call_output'and a['call_id']==b['call_id'],'ID pairing')
  ids.append(a['call_id'])
  hist.extend([assistant(dict(name=a['name'],arguments=obj(a['arguments'])),a['call_id']),
               dict(role='tool',name=a['name'],tool_call_id=b['call_id'],content=b['output'])])
 verify_history(hist)
 require(all(f['type']=='function' for f in w['tools']),'tool type')
 tools=[{'type':'function','function':{k:v for k,v in f.items() if k!='type'}}for f in w['tools']]
 return dict(system=w['instructions'],user=w['input'][0]['content'],tools=tools,history=hist),ids
def dataset(traces,reg,events,n):
 require(len(traces)==len(reg)==len(events)==n,'exact training count')
 for field in ('id','family','receipt','text_sha256','trace_sha256','evidence_sha256','confirmation_sha256'):
  require(len(set(r[field]for r in reg))==n,'duplicate '+field)
 for t,r,e in zip(traces,reg,events,strict=True):
  require(t['id']==r['id']==e['id']and not t['id'].lower().startswith(('fixture','synthetic','control')),'id mismatch')
  require(t['use']=='approved-original'and r['split']=='train'and t['root']==r['root']and t['family']==r['family']and t['root']and t['family']and r['receipt'],'excluded or unknown group')
  require(all(r[f]is True for f in FIELDS)and t['steps'],'review or steps missing')
  require(r['trace_sha256']==digest(canon(t))and r['user_sha256']==digest(t['steps'][0]['user']),'trace drift')
  require(hash64(r['evidence_sha256'])and hash64(r['confirmation_sha256']),'provenance')
  require(e['evidence_sha256']==r['evidence_sha256']and e['confirmation_sha256']==r['confirmation_sha256'],'evidence crosslink')
  require(t['steps'][-1]['call']['name']=='offer' and t['steps'][-1]['supervise'] is True and len(t['steps'])<=20,'no accepted offer or decision overflow')
  if any(s['outcome']=='rejected'for s in t['steps']):require(r.get('repair_verified') is True,'unreviewed correction')
def verified_result(step,event,e):
 # Data.gd:4 writes full precision. LunaWire.gd:32 uses the default serializer.
 # Verify the independently reproduced two representations by their exact
 # bytes and retained next prompt. There is no approximate numeric gate.
 observed=event['result'];wire_result=step['result']
 if obj(wire_result)==observed:return True
 if step['result_format']!='next_input' or step['supervise'] or step['call']['name']!='illustrate':return False
 if (e['evidence_sha256'],e['confirmation_sha256'])!=('a7489794ee38d512b5079a55905d0ee2317b9d44ff39bdffc8eb67206374aa71','9e4e62d388ba1712ac92d198a3661a8f72917de9ffd0b6749ddafdf87c8303c4'):return False
 if digest(canon(observed))!='770053bcbab30dbd681eb0740ace6d7d848490bc7a63929fe2591b7ca53d2310' or digest(wire_result)!='489a6ef192c59b747a9d96a109f27a768aaf86eef89586663c2ac6ecd0acbb86':return False
 follow=e['turns'][2]['input']
 if digest(follow)!='8355f856bcb72fe967aaac2cd6eda7d0eeb935e87c45c67f7202b1e33a07b9d1':return False
 returns=[r['output'] for r in obj(follow)['input'] if r.get('type')=='function_call_output' and r['call_id']==step['call_id']]
 if returns!=[wire_result]:return False
 expected=obj(wire_result)
 d=expected['checked']['trial_totals']
 if d['enemy_movement_px']!=726.05:return False
 d['enemy_movement_px']=math.nextafter(d['enemy_movement_px'],math.inf)
 return expected==observed
def exact(tok,t,r,e,limit):
 rows=prepare(tok,t,limit); prior={}
 for step,row,event in zip(t['steps'],rows,e['turns'],strict=True):
  require(step['wire_sha256']==digest(event['input']),'wire hash')
  w=obj(event['input']); q,ids=wire(w); call=step['call'];c=event['call']
  require(c['model']=='offline.native' and c['id']==step['call_id'] and canon(call)==canon(dict(name=c['name'],arguments=c['args'])),'not the recorded native call')
  require(event['disposition'][0]==c['name']and verified_result(step,event,e),'receipt mismatch')
  ok=event['disposition'][1]=='OK'
  require((step['outcome']=='accepted')==ok and (not step['supervise']or ok),'disposition')
  require((event['result'].get('ok') is ok)or(ok and c['name']=='offer'and bool(event['result'].get('issued'))),'result mismatch')
  require(ids==step['history_ids']and digest(obj(q['user'])['prayer'])==r['text_sha256'],'history or text')
  require(all(canon(step[k])==canon(q[k])for k in ['tools','system','user']),'menu or instruction drift')
  for ident,a,b in zip(ids,q['history'][::2],q['history'][1::2],strict=True):
   require(canon(prior[ident]['call'])==canon(a['tool_calls'][0]['function']) and prior[ident]['result']==b['content'],'retained reply drift')
  prior[c['id']]=step
  m,p=prompt(tok,q['system'],q['user'],q['history'],q['tools'])
  decl=[dict(type='function',function=dict(name=f['name'],description=f['description']+'\nStrict JSON Schema\n'+canon(f['parameters'])))for f in w['tools']]
  args=dict(tools=decl,tokenize=True,enable_thinking=False,return_dict=False)
  pre=tok.apply_chat_template(m,add_generation_prompt=True,**args)
  full=tok.apply_chat_template(m+[assistant(call,c['id'])],add_generation_prompt=False,**args)
  k=row['prompt_tokens']; require(pre==encode(tok,p)==full[:k]and full==row['input_ids'],'template boundary')
  require(row['labels']==([-100]*k+full[k:] if step['supervise']else [-100]*len(full)),'loss mask')
  require(full[k]==48 and full[-2:]==[49,50]and 51 not in full[k:],'marker boundary')
  row.update(op=c['name'],repair=bool(ids and prior[ids[-1]]['outcome']=='rejected'),prefix_sha256=digest(p))
 return rows
def projected_event(x,r):
 # Build on the reviewer's CPU only. The GPU needs no game checkout or unrelated material.
 return dict(id=r['id'],evidence_sha256=r['evidence_sha256'],confirmation_sha256=r['confirmation_sha256'],
   turns=[{k:z[k]for k in ['input','call','disposition','result']}for z in x['turns']])
def review_event(primary,confirm,r):
 checked(primary,r['evidence_sha256']);checked(confirm,r['confirmation_sha256'])
 x,y=[obj(gzip.decompress(p.read_bytes()))for p in [primary,confirm]]
 require(x.keys()==y.keys()and all(x[k]==y[k]for k in x if k!='ms'),'recording diverged')
 require(x['entry']['text_sha256']==r['text_sha256']and x['ok']and x['finished']and not x['failure'] and x['spent']==1,'no completed receipt')
 require(x['second_wave']['wave']==2 and x['second_wave']['state']=='shop' and x['offer']['id']==x['turns'][-1]['result']['issued'],'incomplete')
 for mode in ['practice','wave']:
  require(x['proof'][mode]['ok']and not x[mode]['fault']and x['proof'][mode]['signature']==x['entry']['reviewed'],'combat receipt')
 return projected_event(x,r)
def distribute(xs):
 xs=sorted(xs);return dict(min=xs[0],p50=statistics.median(xs),p95=xs[math.ceil(.95*len(xs))-1],max=xs[-1],total=sum(xs))
def ordering(rows):
 idx=list(range(len(rows)));random.Random(14627).shuffle(idx)
 first=[max(idx,key=lambda i:len(rows[i]['input_ids']))]
 for group in ['repair','weave','illustrate','offer']:
  for i in idx:
   if i not in first and (rows[i]['repair'] if group=='repair'else rows[i]['op']==group):
    first.append(i);break
 return first+[i for i in idx if i not in first]
def stats(rows,limit):
 good=[r for r in rows if r['supervised']];order=ordering(good)
 return dict(config_max=limit,decisions=len(rows),excluded=len(rows)-len(good),selected=len(good),
  lengths=distribute(len(r['input_ids']) for r in good),prefixes=distribute(r['prompt_tokens']for r in rows),
  targets=distribute(r['supervised']for r in good),max_any=max(len(r['input_ids'])for r in rows),
  one_pass_steps=math.ceil(len(good)/4),smoke_positions=sum(len(good[i]['input_ids'])for i in order[:12]),
  rows_sha256=digest(canon(rows)))
def groups(reg,dev):
 require(2<=len(dev)<=6,'two to six separate development decisions required')
 for k in ['family','root','text_sha256','id']:
  require(not set(r[k]for r in reg).intersection(d[k] for d in dev),'dev overlap '+k)
 require(len(set(d['id']for d in dev))==len(dev) and len(set(d['family']for d in dev))>=2,'dev duplicates')
 for d in dev:
  require(d['use']=='fresh-authorized-development'and d['family']and d['root']and d['rights']is True and d['reviewed']is True and hash64(d['text_sha256']),'dev provenance')
def development(tok,reg,dev,limit):
 groups(reg,dev);cases=[]
 for d in dev:
  require(d['wire_sha256']==digest(d['input']),'dev input')
  q,_=wire(obj(d['input']));require(d['text_sha256']==digest(obj(q['user'])['prayer']),'dev wording')
  m,p=prompt(tok,q['system'],q['user'],q['history'],q['tools'])
  n=len(encode(tok,p));cap=d['completion_guard']
  require(type(cap)is int and cap>2 and n+cap<=limit,'invalid generation allowance')
  require(d['alternatives'],'missing approved reference')
  from adapter import render,parse
  for ref in d['alternatives']:
   validate(ref,q['tools'])
   s=render(tok,m+[assistant(ref,'reference')],q['tools'],False)
   require(s.startswith(p)and canon(parse(tok,p,s[len(p):],q['tools']))==canon(ref)and len(encode(tok,s))-n<=cap,'unreachable reference')
  cases.append(dict(id=d['id'],request=q,cap=n+cap,allowed=[digest(canon(r))for r in d['alternatives']],prompt_sha256=digest(p)))
 return cases
def review(directory,expected):
 path=Path(directory);checked(path/'release.json',expected)
 a=obj((path/'release.json').read_text())
 require(set(a)=={'version','files','commit','approval','train_count','development_count','model_revision','adapter_sha256'}and a['version']=='native-50-v1'and a['train_count']==50,'unapproved release')
 require(a['approval']=='private-smoke-only' and set(a['files'])==set(FILES)and a['model_revision']==PIN['commit']and a['adapter_sha256']==sha(HERE/'adapter.py'),'wrong scope')
 for name in FILES:checked(path/name,a['files'][name])
 v=obj((path/'review.json').read_text())
 require(v['scope']==a['approval']and v['verdict']=='PASS'and v['game_commit']==a['commit']and re.fullmatch('[a-f0-9]{40}',a['commit']),'review missing')
 for k in ['independent_review','provenance','ancestry','no_eval','separate_dev','no_player_data','blind_author','new_trajectories','loss_and_art_review']:
  require(v[k]is True,'review flag '+k)
 require(all(hash64(v[k])for k in ['source_sha256','evidence_index_sha256','rights_sha256','dev_approval_sha256']),'review links')
 return a
def frozen(snapshot,directory,expected):
 path=Path(directory);a=review(path,expected)
 traces=lines(path/'train.jsonl');reg=obj((path/'registry.json').read_text());events=lines(path/'events.jsonl');dev=lines(path/'dev.jsonl')
 require(len(dev)==a['development_count'],'dev size')
 dataset(traces,reg,events,50);groups(reg,dev)
 limit=environment(snapshot);tok=tokenizer(snapshot)
 rows=[row for args in zip(traces,reg,events,strict=True)for row in exact(tok,*args,limit)]
 cases=development(tok,reg,dev,limit)
 report=stats(rows,limit);report.update(release_sha256=expected,dev=[dict(id=d['id'],context=d['cap'],prompt_sha256=d['prompt_sha256'])for d in cases])
 return tok,[r for r in rows if r['supervised']],cases,report
if __name__=='__main__':print(canon(frozen(*sys.argv[1:])[-1]))
