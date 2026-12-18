"""Leave normal-mapped meshes alone. Skip nonexistent tangents on untextured toon geometry.
Read the GLB JSON header only. Does not change geometry, UVs or authored shading."""
import argparse,json,struct
from pathlib import Path
def apply(g):
 updated=[];eligible=0
 for p in sorted((g/'assets').rglob('*.glb')):
  with p.open('rb') as f:
   h=f.read(20)
   if h[:4]!=b'glTF':continue
   j=json.loads(f.read(struct.unpack_from('<I',h,12)[0]))
  any_ref=any('normalTexture' in m for m in j.get('materials',[]))
  surfaces=[s for m in j.get('meshes',[]) for s in m.get('primitives',[])]
  if not surfaces or any_ref or any('TEXCOORD_0' in i['attributes'] for i in surfaces):continue
  eligible+=1
  imp=p.with_name(p.name+'.import')
  if not imp.exists():continue
  content=imp.read_text()
  if 'meshes/ensure_tangents=true' in content:imp.write_text(content.replace('meshes/ensure_tangents=true','meshes/ensure_tangents=false'));updated.append(p.name)
 return {'eligible_no_uv_no_normal_map':eligible,'settings_updated':updated}
if __name__=='__main__':
 import sys
 print(json.dumps(apply(Path(sys.argv[1])),ensure_ascii=False))
