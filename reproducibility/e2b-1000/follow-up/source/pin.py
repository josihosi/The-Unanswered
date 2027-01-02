"""Explicit public-tokenizer fetch only. Never requests weights or uses an account."""
import hashlib,json,sys,urllib.request
from pathlib import Path
PIN=json.loads(Path(__file__).with_name('pin.json').read_text())
def sha(p):
 with Path(p).open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def verify(path,weights=False):
 p=Path(path)
 for name,h in PIN['files'].items():
  if sha(p/name)!=h:raise ValueError('wrong revision: '+name)
 if weights:
  if sha(p/'model.safetensors')!=PIN['weight_sha256']:raise ValueError('wrong weights')
if __name__=='__main__':
 d=Path(sys.argv[1]);d.mkdir(parents=True,exist_ok=True)
 for f,h in PIN['files'].items():
  if f not in {'config.json','tokenizer_config.json','chat_template.jinja','tokenizer.json','README.md','generation_config.json'}:raise ValueError(f)
  if (d/f).exists():continue
  with urllib.request.urlopen('https://huggingface.co/'+PIN['model']+'/resolve/'+PIN['commit']+'/'+f,timeout=90) as r:data=r.read()
  if hashlib.sha256(data).hexdigest()!=h:raise ValueError(f)
  with (d/f).open('xb')as out:out.write(data)
 verify(d);print('verified tokenizer snapshot',PIN['commit'])
