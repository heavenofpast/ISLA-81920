"""Shared ZIP and validation helpers for the V12 packer."""
import hashlib, os, subprocess, zipfile
from pathlib import Path

def _sum(p):
 with Path(p).open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()

def paper(p,s):p.parent.mkdir(parents=True,exist_ok=True);p.write_text(s,encoding='utf-8')

def newzip(path,members):
 assert not path.exists()
 expected={}
 with zipfile.ZipFile(path,'x',zipfile.ZIP_DEFLATED,compresslevel=2,allowZip64=False) as w:
  for name,src in sorted(members.items()):
   assert not name.startswith(('/','..')) and name not in expected
   if isinstance(src,bytes):
    w.writestr(name,src);expected[name]=hashlib.sha256(src).hexdigest()
   else:
    sha=hashlib.sha256()
    with Path(src).open('rb') as i,w.open(name,'w') as o:
     for block in iter(lambda:i.read(2**20),b''):
      if not block:break
      o.write(block);sha.update(block)
    expected[name]=sha.hexdigest()
 assert path.stat().st_size<=500*2**20, str(path)+' surpasses Windows transfer limit'
 with zipfile.ZipFile(path) as w:
  assert sorted(w.namelist())==sorted(expected)
  for n,h in expected.items():
   with w.open(n) as f:assert hashlib.file_digest(f,'sha256').hexdigest()==h, n
 return {'file':path.name,'bytes':path.stat().st_size,'sha256':SHA(path),'verified_entries':len(expected)}

def run(args,log,cwd,env,need,timeout=1100):
 print('RUN',log.name,flush=True)
 with log.open('w') as f:r=subprocess.run(args,stdout=f,stderr=subprocess.STDOUT,cwd=cwd,env=env,timeout=timeout)
 raw=log.read_text(errors='replace')
 lines=[line for line in raw.splitlines() if ('ERROR:' in line or 'Parse Error' in line) and not ('resources still in use at exit' in line or 'pages of RID leaked' in line)]
 if r.returncode or any(x not in raw for x in need) or lines:raise RuntimeError((r.returncode,need,lines[-12:],raw[-1800:]))
 return raw

def env_for(home):
 (home/'Pictures').mkdir(parents=True,exist_ok=True)
 cfg=home/'conf';cfg.mkdir(exist_ok=True)
 paper(cfg/'user-dirs.dirs','XDG_PICTURES_DIR="'+str(home/'Pictures')+'"\n')
 return dict(os.environ,HOME=str(home),XDG_DATA_HOME=str(home/'data'),XDG_CONFIG_HOME=str(cfg),XDG_CACHE_HOME=str(home/'cache'),GODOT_SILENCE_ROOT_WARNING='1')

def save_note(s): return s.replace('\n','\r\n').encode('utf-8-sig')

SHA=_sum
