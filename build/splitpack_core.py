"""Partition a standard, unencrypted Godot 4.8 PCK. Verify every entry before and after.
No texture, mesh, sound, video, font or other resource is decoded or re-encoded.
"""
import argparse, hashlib, json, mmap, struct, os, sys
from pathlib import Path
from dataclasses import dataclass

def check(b,s):
 if not b: raise ValueError(s)
@dataclass(frozen=True)
class Row:
 name:str; off:int; size:int; md5:bytes
class Pack:
 def __init__(self,path):
  self.f=Path(path).open('rb'); self.m=mmap.mmap(self.f.fileno(),0,access=mmap.ACCESS_READ)
  m=self.m; magic,version,major,minor,patch,flags,base,idx=struct.unpack_from('<4sIIIIIQQ',m,0)
  check((magic,version,major,minor,flags)==(b'GDPC',4,4,8,2) and 112<=base<=idx<len(m),'unsupported external PCK')
  self.header=bytes(m[:base]);self.rows={};p=idx;count,=struct.unpack_from('<I',m,p);p+=4
  check(0<count<100000,'invalid directory count')
  last=[]
  for _ in range(count):
   N,=struct.unpack_from('<I',m,p);p+=4;check(0<N<=4096 and N%4==0,'pck bad name length')
   name=m[p:p+N].rstrip(b'\x00').decode();p+=N
   loc,sz,md,fl=struct.unpack_from('<QQ16sI',m,p);p+=36
   check(name not in self.rows and fl==0 and loc+sz<=idx-base,'pck invalid row '+name)
   row=Row(name,base+loc,sz,md)
   with memoryview(m)[row.off:row.off+sz] as v:check(hashlib.md5(v).digest()==md,'pck input digest '+name)
   if sz:last.append((row.off,row.off+sz))
   self.rows[name]=row
  last.sort();check(all(b[0]>=a[1] for a,b in zip(last,last[1:])),'overlap in input pck')
  check(len(m)-p<32 and not any(m[p:]),'unexpected trailer')
 def __enter__(self):return self
 def __exit__(self,*a):self.m.close();self.f.close()

def emit(p,rows,target,extra):
 align=lambda x,n=32:(-x)%n
 book=[];header=bytearray(p.header)
 with target.open('xb') as f:
  f.write(header);start=f.tell()
  for row in sorted(rows,key=lambda r:r.name):
   off=f.tell()-start
   with memoryview(p.m)[row.off:row.off+row.size] as v:f.write(v)
   book.append((row.name,off,row.size,row.md5));f.write(bytes(align(f.tell())))
  for name,value in extra.items():
   off=f.tell()-start;f.write(value);book.append((name,off,len(value),hashlib.md5(value).digest()));f.write(bytes(align(f.tell())))
  idx=f.tell();f.write(struct.pack('<I',len(book)))
  for name,off,sz,md in sorted(book):
   name=name.encode();raw=name+bytes(align(len(name),4))
   f.write(struct.pack('<I',len(raw))+raw+struct.pack('<QQ16sI',off,sz,md,0))
  struct.pack_into('<Q',header,32,idx);f.seek(0);f.write(header)

def do(pkg,data,fixture):
 data.mkdir(parents=True,exist_ok=True);groups=[{},{}]
 with Pack(pkg) as inp:
  original={k:(r.size,r.md5.hex()) for k,r in inp.rows.items()}
  check('project.binary' in original and 'isla_media_split.flag' not in original,'wrong source/token')
  if fixture: selected={k for k in inp.rows if k.startswith('checks_in_collection.cfg') or k.endswith('-actor.scn')};check(len(selected)==2,'fixture must have sentinel and imported mesh')
  else:
   budget=sum(r.size for r in inp.rows.values())*.55
   selected=set();total=0
   candidates=sorted((r for r in inp.rows.values() if r.size>16*1024 and r.name.startswith('.godot/imported/') and r.name.endswith('.scn')),key=lambda v:(-v.size,v.name))
   for r in candidates:
    if total<budget: selected.add(r.name);total+=r.size
   check(total>=budget and 0.50<total/sum(r.size for r in inp.rows.values())<.62,'not enough independently mountable art')
  for k,r in inp.rows.items():groups[1 if k in selected else 0][k]=r
  emit(inp,groups[0].values(),data/'Museum.pck',{'isla_media_split.flag':b'ISLA V11 modular edition\n'})
  emit(inp,groups[1].values(),data/'Collection.pck',{})
 expected=dict(original);expected['isla_media_split.flag']=(25,hashlib.md5(b'ISLA V11 modular edition\n').hexdigest());merged={}
 out={}
 for name in ('Museum','Collection'):
  path=data/(name+'.pck')
  with Pack(path) as b:
   for k,r in b.rows.items():
    check(k not in merged,'duplicated key '+k);merged[k]=(r.size,r.md5.hex())
   with path.open('rb') as h: sha=hashlib.file_digest(h,'sha256').hexdigest()
   out[name]={'bytes':path.stat().st_size,'sha256':sha,'entries':len(b.rows)}
 check(merged==expected,'lossless member check failed')
 out['original_entries_verified']=len(original)
 return out
if __name__=='__main__':
 a=argparse.ArgumentParser();a.add_argument('original',type=Path);a.add_argument('target_data',type=Path);a.add_argument('--fixture',action='store_true');args=a.parse_args()
 print(json.dumps(do(args.original,args.target_data,args.fixture),ensure_ascii=False,indent=2))
