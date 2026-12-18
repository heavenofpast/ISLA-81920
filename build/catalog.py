"""Check every named costume, expression, statue and featured button against the authored data.
This checks references and content identity; it is not a replacement for viewing poses."""
from pathlib import Path
import hashlib,json
def audit(g):
 p=g/'assets/character';read=lambda n:json.loads((p/n).read_text())
 garments=read('v12_wardrobe_catalog.json')['outfits'];poses=read('v12_pose_catalog.json')['poses'];acts=read('v12_expression_catalog.json')['expressions'];studies=read('v12_lookbook.json')['studies']
 expected=['终端制服 冬日米白 白昼花裙 莓果外套 晴空蓝裙 鼠尾草绿 星夜礼装 藤色衬衣','安静 微笑 笑眼 腼腆 泪光 欣喜 惊讶 认真 闭目 沉思 俏皮 温柔','静立 舒展 心口 招呼 捧茶 花束 迎风 赠花 致意 心意 举手 掌心 轻抬 拾花 邀请']
 for records,words in zip([garments,acts,poses],expected):
  assert sorted(i['title'] for i in records)==sorted(words.split()) and len(records)==len({i['id'] for i in records}),'missing, repeated or renamed entries'
 assert len({i['path'] for i in garments})==8 and len({i['path'] for i in poses})==15
 assert len(studies)==3
 hashes={};display={}
 def check(r):
  name=r['path'];assert name.startswith('res://assets/character/') and name.endswith('.glb')
  if name not in hashes:
   with (g/name[6:]).open('rb') as f:hashes[name]=hashlib.file_digest(f,'sha256').hexdigest()
  assert r.get('sha256')==hashes[name], 'stale manifest: '+name
  return {'name':r['title'],'source':name,'sha256':hashes[name]}
 for title,records in [('衣装',garments),('姿势',poses),('精选',studies)]:display[title]=[check(r) for r in records]
 display['神情']=[{'name':r['title'],'morph':r['morph']} for r in acts]
 # If a selected study is an additional independent pose/face combo, it must
 # cite the new keyed pose, not the early models marked for change.
 for row in studies:
  target=next(v for v in poses if v['title']==row['pose'])
  if row['path']!=target['path']:
   assert row.get('uses_pose_sha256')==target['sha256'], 'featured study not synchronized to current pose: '+row['title']
 return display
if __name__=='__main__':
 import sys;print(json.dumps(audit(Path(sys.argv[1])),indent=2,ensure_ascii=False))
