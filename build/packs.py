"""Keep Godot payload bytes unchanged; split large imported models into self-contained external collections."""
import hashlib, json, sys
from pathlib import Path
from splitpack_core import Pack,emit,check
M=1024**2
def digest(path):
 with open(path,'rb') as f: return hashlib.file_digest(f,'sha256').hexdigest()
def split(source,target):
 target=Path(target);target.mkdir(parents=True,exist_ok=True)
 flag='isla_v12_collections.flag'
 with Pack(source) as inp:
  original={r.name:(r.size,r.md5.hex()) for r in inp.rows.values()}
  check('project.binary' in original and flag not in original,'unexpected pack')
  models=sorted((r for r in inp.rows.values() if r.name.startswith('.godot/imported/') and r.name.endswith('.scn') and r.size>16384),key=lambda r:(-r.size,r.name))
  check(len(models)>=2,'model imports absent');scenes=set(r.name for r in models)
  core=[r for r in inp.rows.values() if r.name not in scenes]
  # The splash, remaps, scripts, fonts and textures remain available before the autoload mounts the art collections.
  budget=440*M; chosen=[]; sizes=[]
  for model in models:
   options=[(budget-s-model.size,i) for i,s in enumerate(sizes) if s+model.size<=budget]
   if options: i=min(options)[1]
   else:i=len(chosen);chosen.append([]);sizes.append(0)
   chosen[i].append(model);sizes[i]+=model.size
  marker=(str(len(chosen))+'\n').encode();keys=['Museum.pck']+['Collection.pck' if i==0 else f'Collection-{i+1:02d}.pck' for i in range(len(chosen))]
  emit(inp,core,target/keys[0],{flag:marker})
  for k,part in zip(keys[1:],chosen):emit(inp,part,target/k,{})
 expected=dict(original);expected[flag]=(len(marker),hashlib.md5(marker).hexdigest());merged={};report={}
 for k in keys:
  path=target/k
  with Pack(path) as out:
   for r in out.rows.values():
    check(r.name not in merged,'duplicate '+r.name);merged[r.name]=(r.size,r.md5.hex())
   report[k]={'bytes':path.stat().st_size,'entries':len(out.rows),'sha256':digest(path)}
 check(merged==expected,'resource verification failed')
 return {'packs':report,'source_count':len(original),'source_sha256':digest(source),'resource_bytes_unchanged':True}
if __name__=='__main__':print(json.dumps(split(*sys.argv[1:3]),indent=2))
