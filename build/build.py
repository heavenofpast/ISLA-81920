"""Produce, verify and archive the offline Windows runtime and Godot/Blender edit project on a clean build directory.
The Windows x86-64 runtime uses the stock engine and an external PCK; it never embeds character meshes into the front launcher."""
import argparse, concurrent.futures, hashlib, json, os, shutil, subprocess, sys, zipfile, zlib
from pathlib import Path
from packs import split,digest
from catalog import audit
V=Path(__file__).resolve().parent
from package import newzip,run,env_for
M=1024**2
def writej(path,s):path.write_text(json.dumps(s,indent=2,ensure_ascii=False)+'\n',encoding='utf8')
def read(path):return json.loads(path.read_text())
def source_files(root):
 for f in sorted(root.rglob('*')):
  if not f.is_file() or f.is_symlink():continue
  rel=f.relative_to(root)
  if any(i in {'.godot','.git','__pycache__','.cache','.pytest_cache'} or i.startswith('.~') for i in rel.parts):continue
  if f.suffix.lower() in {'.pyc','.tmp','.bak','.log','.orig','.blend1'}:continue
  n=rel.as_posix()
  if n in {'art/v11_hands/context_plate.py','art/v11_hands/proof.py','START-ISLA-WINDOWS.cmd'}:continue
  if 'private' in f.name.lower():continue
  yield n,f
def lock(g):
 return {k:digest(p) for k,p in source_files(g)}
def project_tests(args,r,g,w,env):
 qa=V/'checks'
 jobs={
 'controls':('controls.gd',[]),
 'coast':('coast.gd',[]),
 'colour':('exhibit_colour.gd',[]),
 'walk_through':('walk_through.gd',['failures=0']),
 'walk_poses':('imported_walk.gd',['"failures":[]']),
 'walk_transitions':('walk_transitions.gd',['"failures":[]']),
 'wayfinding':('wayfinding.gd',[]),
 'interface':('interface.gd',[]),
 'studies':('featured_studies.gd',['FEATURE_RESULT []']),
 'catalog':('catalog.gd',['"pairs":96','"poses":15','"failures":[]'])}
 for k,(f,match) in jobs.items():
  extra=[]
  if k=='interface':
   (w/'interface').mkdir(exist_ok=True);env=dict(env,ISLA_UI_PROOF=str(w/'interface'))
  if k=='wayfinding':
   (w/'wayfinding').mkdir(exist_ok=True)
   extra=['--',str(w/'wayfinding')]
  run(['godot','--headless','--audio-driver','Dummy','--path',str(g),'--script',str(qa/f)]+extra,w/'logs'/('source-'+k+'.txt'),w,env,match)
def main():
 ap=argparse.ArgumentParser();ap.add_argument('op',choices=['source-qa','export','verify','windows']);ap.add_argument('--project',type=Path,required=True,help='folder containing godot and Notices');ap.add_argument('--work',type=Path,required=True,help='new private release work directory');ap.add_argument('--out',type=Path,required=True);ap.add_argument('--windows-template',type=Path,required=True);ap.add_argument('--launcher',type=Path,required=True);ap.add_argument('--discard-import-cache',action='store_true',help='free this staging directory’s generated import cache only after successful export');args=ap.parse_args();r=args.project.resolve();g=r/'godot';w=args.work.resolve();out=args.out.resolve()
 for path in [w,w/'logs',out,w/'outside']:path.mkdir(exist_ok=True,parents=True)
 env=env_for(w/'isolated-user');data=w/'runtime/Data'; template=args.windows_template.resolve();launcher=args.launcher.resolve()
 assert digest(template)=='582330ed96d4981bc408e6db5cf2c46033c5e46c43254f229a6ab1ee1711f9eb' and digest(launcher)=='b640b2e1ff32686d93d554eb9667a3c7f8a06e8f8f5ba911a447211b3d3006ab','Wrong release engine / launcher'
 if args.op=='source-qa':
  project_tests(args,r,g,w,env);return
 if args.op=='export':
  assert not (w/'packs.json').exists() and not data.exists(),'start a fresh release workspace'
  assert 'binary_format/embed_pck=false' in (g/'export_presets.cfg').read_text() and 'v12_media_mount.gd' in (g/'project.godot').read_text()
  run(['godot','--headless','--editor','--import','--audio-driver','Dummy','--path',str(g)],w/'logs/import.txt',w,env,[],timeout=2200)
  writej(w/'catalog.json',audit(g));mon=w/'Museum-raw.pck';inputs=lock(g)
  run(['godot','--headless','--audio-driver','Dummy','--path',str(g),'--export-pack','Windows Desktop',str(mon)],w/'logs/export.txt',w,env,['savepack'],timeout=2200)
  assert inputs==lock(g),'assets changed during export; build a new candidate'
  if args.discard_import_cache:
   cache=g/'.godot'
   assert mon.is_file() and mon.stat().st_size>0 and cache.is_dir() and not cache.is_symlink()
   # Everything the Windows runtime needs is now in the verified raw package.
   # This staging-only derivative can be regenerated from the packaged author files.
   shutil.rmtree(cache)
   print("Removed staging-only import cache after export",flush=True)
  report=split(mon,data);report.update(engine_sha256=digest(template),launcher_sha256=digest(launcher),godot=subprocess.check_output(['godot','--version'],text=True).strip(),windows_native_gui_verified=False);writej(w/'godot-source-sha256.json',inputs);writej(w/'packs.json',report);mon.unlink()
 elif args.op=='verify':
  source=read(w/'godot-source-sha256.json');assert source==lock(g),'source no longer matches candidate'
  p=read(w/'packs.json')
  for n,rec in p['packs'].items():assert digest(data/n)==rec['sha256']
  native=data/'Museum';shutil.copy2(shutil.which('godot'),native);native.chmod(0o755)
  prefix=[str(native),'--headless','--audio-driver','Dummy']
  run(prefix+['--quit-after','45'],w/'logs/exported-startup.txt',w/'outside',env,['ISLA_COLLECTION_MOUNTED','EXHIBITION_READY rooms=10','missing=[]'])
  log=run(prefix+['--script',str(V/'qa_distribution.gd')],w/'logs/exported-tour.txt',w/'outside',env,['V12_DIST_QA','"failures":[]'])
  rec=json.loads(next(i.split('V12_DIST_QA ',1)[1] for i in log.splitlines() if 'V12_DIST_QA ' in i))
  c=run(prefix+['--script',str(V/'checks/catalog.gd')],w/'logs/exported-catalog.txt',w/'outside',env,['CATALOG_RESULT','"pairs":96','"poses":15','"failures":[]'])
  rec['catalog']=json.loads(next(i.split('CATALOG_RESULT ',1)[1] for i in c.splitlines() if 'CATALOG_RESULT ' in i))
  r_feat=run(prefix+['--script',str(V/'checks/featured_studies.gd')],w/'logs/exported-featured.txt',w/'outside',env,['FEATURE_RESULT []','FEATURE DIGEST room=1 flower_pick','FEATURE DIGEST room=3 flower_pick'])
  revision={}
  for line in r_feat.splitlines():
   if not line.startswith('FEATURE DIGEST room='):continue
   _,_,room,key,sha=line.split();revision.setdefault(room.removeprefix('room='),{})[key]=sha
  assert set(revision)=={'1','3'} and revision['1']==revision['3'] and set(revision['1'])=={'palm','flower_pick','flower_offer'},revision
  rec['featured_geometry_by_room']=revision
  r_colour=run(prefix+['--script',str(V/'checks/exhibit_colour.gd')],w/'logs/exported-colour.txt',w/'outside',env,['failures=0'])
  rec['curated_and_pose_entries_share_mesh_and_expression']=True;rec['colour_resource_checks']=True
  missing=w/'incomplete';missing.mkdir(exist_ok=True)
  for nm in ['Museum','Museum.pck']+[k for k in p['packs'] if k!='Museum.pck'][:-1]:
   dest=missing/nm
   if not dest.exists():
    if nm=='Museum':shutil.copy2(data/nm,dest)
    else:dest.symlink_to(data/nm)
  neg=subprocess.run([str(missing/'Museum'),'--headless','--audio-driver','Dummy','--quit-after','12'],cwd=w/'outside',env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=90,text=True)
  (w/'logs/exported-incomplete.txt').write_text(neg.stdout)
  assert neg.returncode==2 and '缺少或打不开 Data/' in neg.stdout,('incomplete collection not reported',neg.returncode,neg.stdout[-500:])
  rec['missing_last_resource_volume_exit']=2
  writej(w/'verified.json',rec)
 elif args.op=='windows':
  assert (w/'verified.json').exists() and read(w/'godot-source-sha256.json')==lock(g),'verify the current project build first'
  runfiles={'ISLA-81920.exe':launcher,'Data/Museum.exe':template,'Data/Museum.pck':data/'Museum.pck'}
  for n in (r/'Notices').glob('*'):
   if n.is_file():runfiles['Notices/'+n.name]=n
  collections=[n for n in read(w/'packs.json')['packs'] if n!='Museum.pck']
  # Check compressed size. A highly compressible tail may fit even when
  # its raw sum with the separate engine exceeds a conservative bound.
  def deflate_bytes(path):
   co=zlib.compressobj(2,zlib.DEFLATED,-15);n=0
   with Path(path).open('rb') as zsrc:
    for b in iter(lambda:zsrc.read(M),b''):n+=len(co.compress(b))
   return n+len(co.flush())
  if len(collections)>1:
   tail_path=data/collections[-1]
   paths=[*runfiles.values(),tail_path]
   raw=sum(Path(v).stat().st_size for v in paths)
   if raw<440*M:
    fits=True
   elif raw<640*M:
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
     projected=sum(pool.map(deflate_bytes,paths))
    fits=projected+M<=492*M
    print("FIRST_RUN_VOLUME_ESTIMATE",projected,"merged_tail",fits,flush=True)
   else:fits=False
   if fits:
    tail=collections.pop();runfiles['Data/'+tail]=data/tail
  members=[runfiles]+[{'Data/'+n:data/n} for n in collections]
  # From the final partition, not from a fixed guess about the count.
  payload={k.removeprefix('Data/'):Path(v).stat().st_size for part in members for k,v in part.items() if k.startswith('Data/')}
  pck_names=[name for name in payload if name.startswith('Collection') and name.endswith('.pck')]
  layout={'schema':1,'run_volumes':len(members),'collections':len(pck_names),'expected_bytes':payload}
  runfiles['Data/ISLA-volume-layout.json']=(json.dumps(layout,ensure_ascii=False,indent=2)+'\n').encode()
  record=[newzip(out/f'ISLA-81920-Run-{i:02d}.zip',part) for i,part in enumerate(members,1)];writej(w/'run-archives.json',record)
if __name__=='__main__':main()
