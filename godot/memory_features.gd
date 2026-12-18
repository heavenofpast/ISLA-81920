extends Node3D
## Two optional physical exhibits, on the sea side of the memory gallery.
## World metres are shared with the host; neither exhibit moves a doorway
## or replaces the authored prints, props, music program or figure.
const ROOM:=6
const U:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const CARDS:=Vector3(6.43,0.,-4.72)
const MIXER:=Vector3(6.47,0.,4.31)
const LABELS:=["秒表","双杯","票根"]
const CAUSES:=["独自练习时","初同住时","离别渐近"]
const CLUES:=[
    "练习了好几遍，拿什么记下这一次的用时？",
    "刚搬到一间屋子时，桌上哪样东西是成对摆着的？",
    "同事送了两张什么，好让他们一起出去玩？"
]
const FOLIOS:=["02","03","12"]
const REVEAL:=[
    "谁都没看见，她仍又练了一次。",
    "杯子摆成一对，对面还空着。",
    "送出一张票，也送出一段时间。"
]
const TONES:=["81b7c2","e2b28a","bbc4db"]
const SOUNDS:=["窗边清风","岸边潮声","黄铜节拍"]
const SOUND_STORY:=[
    "这一轨是温室里的风声。",
    "这一轨是岸边的潮声。",
    "这一轨是秒针的滴答声。"
]
const TRACKS:=[
    "res://assets/audio/glasshouse.ogg",
    "res://assets/audio/tide.ogg",
    "res://assets/audio/pendulum.ogg"
]
const STOP_NAMES:=["关","微响","响亮"]
const GAINS:=[0.,.103,.292]

var _host:Node3D
var _origin:=Vector3.ZERO
var _font:Font
var _boxes:BoxMesh
var _tubes:CylinderMesh
var _materials:Dictionary={}
var _tiles:Array[Node3D]=[]
var _homes:Array[Vector3]=[]
var _docks:Array[Vector3]=[]
var _slots:Array[int]=[-1,-1,-1]
var _held:=-1
var _chapters:Array[Label3D]=[]
var _reveals:Array[Label3D]=[]
var _status:Label3D
var _timeline:Label3D
var _leds:Array[MeshInstance3D]=[]
var _sliders:Array[Node3D]=[]
var _slider_bases:Array[Vector3]=[]
var _sound_status:Array[Label3D]=[]
var _values:Array[int]=[0,0,0]
var _voices:Array[AudioStreamPlayer3D]=[]
var _gain:Array[float]=[0.,0.,0.]

func build(host:Node3D,origin:Vector3)->void:
    if is_instance_valid(_host):return
    _host=host
    _origin=origin
    name="MemorySideStations"
    _font=load("res://assets/fonts/IslaSansV12.otf")
    _boxes=BoxMesh.new()
    _tubes=CylinderMesh.new()
    _tubes.radial_segments=18
    _tubes.height=1.
    _tubes.rings=1
    _match_table()
    _listening_table()
    set_process(false)

func _material(tint:String,lit:=false)->StandardMaterial3D:
    var key:=tint+"+" if lit else tint
    if _materials.has(key):return _materials[key]
    var m:=StandardMaterial3D.new()
    m.albedo_color=Color(tint)
    m.roughness=.72 if not lit else .42
    if lit:
        m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
        m.emission_enabled=true
        m.emission=Color(tint)
        m.emission_energy_multiplier=.10
    _materials[key]=m
    return m

func _mesh(p:Vector3,size:Vector3,tint:String,where:Node3D,lit:=false,tube:=false)->MeshInstance3D:
    var mesh:=MeshInstance3D.new()
    mesh.mesh=_tubes if tube else _boxes
    mesh.material_override=_material(tint,lit)
    where.add_child(mesh)
    mesh.position=p
    mesh.scale=size
    if lit:mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return mesh

func _rail(p:Vector3,q:Vector3,r:float,tint:String,where:Node3D,lit:=false)->void:
    var d:=q-p
    if d.length_squared()<.00000001:return
    var y:=d.normalized()
    var x:=y.cross(Z if absf(y.z)<.85 else X).normalized()
    var m:=_mesh((p+q)*.5,Vector3(r,d.length(),r),tint,where,lit,true)
    m.basis=Basis(x,y,x.cross(y)).scaled_local(m.scale)

func _words(at:Vector3,text:String,size:float,tint:String,where:Node3D)->Label3D:
    var lab:=Label3D.new()
    lab.font=_font
    lab.font_size=64
    lab.pixel_size=size/64.
    lab.text=text
    lab.modulate=Color(tint)
    lab.outline_size=0
    lab.double_sided=false
    lab.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    lab.visibility_range_end=15.
    where.add_child(lab)
    lab.position=at
    lab.rotation.y=-PI*.5
    return lab

func _box_table(p:Vector3,width:float,length:float,surface:String)->void:
    _mesh(p+U*.872,Vector3(width,.09,length),surface,self)
    _mesh(p+Vector3(-width*.499,.874,0.),Vector3(.025,.025,length-.035),"c4975d",self)
    for s:float in [-1.,1.]:
        for q:float in [-1.,1.]:
            _mesh(p+Vector3(s*(width*.5-.087),.421,q*(length*.5-.16)),Vector3(.088,.842,.11),"26384a",self)
            _mesh(p+Vector3(s*(width*.5-.087),.028,q*(length*.5-.16)),Vector3(.136,.049,.157),"6e5d48",self)
        _mesh(p+Vector3(s*(width*.5-.096),.478,0.),Vector3(.036,.071,length-.29),"2d4555",self)
    _mesh(p+Vector3(0.,.376,0.),Vector3(width-.12,.035,length-.32),"655047",self)
    _host.solid(_origin+p+U*.449,Vector3(width,.90,length))

func _header(p:Vector3,x:float,h:float,span:float)->void:
    # This raised sign is set in the console, not a floating name in the sky.
    for q:float in [-.73,.73]:
        _mesh(p+Vector3(x+.02,h-.136,q*span*.5),Vector3(.083,.267,.035),"745c49",self)
    _mesh(p+Vector3(x,h,0.),Vector3(.086,.301,span),"203248",self)
    for k:float in [-1.,1.]:
        _mesh(p+Vector3(x-.046,h+k*.140,0.),Vector3(.013,.014,span-.02),"9b7854",self)

func _feature(p:Vector3,title:String,detail:String,action:Callable,verb:String,radius:float=2.37)->void:
    _host.item(ROOM,_origin+p,title,detail,{
        "feature_action":action,"feature_label":verb,"radius":radius,
        "eye":_origin+p+Vector3(-1.35,.26,.08),"focus":_origin+p})

func _match_table()->void:
    _box_table(CARDS,1.045,3.88,"58616a")
    _mesh(CARDS+Vector3(.408,1.47,0.),Vector3(.086,1.03,3.70),"172a3b",self)
    _mesh(CARDS+Vector3(.347,1.98,0.),Vector3(.119,.038,3.70),"8e6e4f",self)
    _header(CARDS,.389,2.122,1.68)
    _words(CARDS+Vector3(.341,2.198,0.),"三折签柜",.135,"f0d3a4",self)
    _timeline=_words(CARDS+Vector3(.341,2.059,0.),"先拿一张牌，再为故事配对",.070,"a6b9c3",self)
    _status=_words(CARDS+Vector3(-.556,.842,0.),"Q  取牌 · 对准情境再放",.071,"f0d3a4",self)
    for j in 3:
        var z:=float(j-1)*1.17
        var frame:=CARDS+Vector3(.337,1.485,z)
        _mesh(frame,Vector3(.027,.831,1.076),"293c4f",self)
        _mesh(frame+Vector3(-.019,-.386,0.),Vector3(.020,.013,.925),"947959",self)
        var dock:=CARDS+Vector3(.205,1.207,z)
        _docks.append(dock)
        _mesh(dock+X*.072,Vector3(.030,.272,.427),"101f2d",self)
        _words(frame+Vector3(-.027,.263,0.),CAUSES[j],.093,"efdbc2",self)
        _chapters.append(_words(frame+Vector3(-.030,.397,0.),"•",.064,TONES[j],self))
        var reveal:=_words(frame+Vector3(-.027,-.020,0.),REVEAL[j],.060,"bfd0d1",self)
        reveal.hide()
        _reveals.append(reveal)
        _feature(frame+Vector3(-.050,.265,0.),"情境 · "+CAUSES[j],
            CLUES[j]+" 在桌沿取一张牌，对准这里按 Q 配对。",
            _dock_tile.bind(j),"配对册签",2.50)
        _leds.append(_mesh(frame+Vector3(-.030,.392,.401),Vector3(.039,.039,.052),"416273",self))
    # Scatter the cards in non-chronological order. Do not pre-solve by layout.
    var order:=[2,0,1]
    for j in 3:
        var rack:=CARDS+Vector3(-.318,.934,(order[j]-1)*1.17)
        _mesh(rack,Vector3(.344,.043,.62),"344954",self)
        _mesh(rack+Vector3(-.152,.025,0.),Vector3(.026,.014,.557),"ac8d64",self)
        var pickup:=rack+U*.152
        _homes.append(pickup)
        var move:=Node3D.new()
        add_child(move)
        move.position=pickup
        _tiles.append(move)
        _make_tile(j,move)
        _feature(pickup-X*.077,"册签 · "+LABELS[j],
            "按 Q 拿牌，再对准柜上相应的故事按 Q。想换一张，也可以放回原处。",
            _take_tile.bind(j),"取放册签",2.24)
    _host.spot(ROOM,"三折签柜",_origin+CARDS+Vector3(-2.73,1.61,-1.19),_origin+CARDS+Vector3(.03,1.35,0.),54.)
    _refresh_match()

func _make_tile(j:int,n:Node3D)->void:
    _mesh(Vector3.ZERO,Vector3(.085,.255,.398),["3c5662","785949","434f69"][j],n)
    _mesh(Vector3(-.048,0.,0.),Vector3(.013,.224,.362),"243746",n)
    _rail(Vector3(-.058,-.103,-.155),Vector3(-.058,-.103,.155),.010,TONES[j],n)
    _words(Vector3(-.060,-.068,0.),LABELS[j],.067,"eee0c5",n)
    var icon:=Vector3(-.067,.051,0.)
    if j==0:
        var circle:=_mesh(icon,Vector3(.085,.018,.085),TONES[j],n,false,true)
        circle.rotation.z=PI*.5
        _rail(icon-X*.013,icon+Vector3(-.013,.029,.022),.005,"293b4d",n)
        _mesh(icon+U*.054,Vector3(.013,.015,.024),TONES[j],n)
    elif j==1:
        for q:float in [-.037,.037]:
            _mesh(icon+Z*q,Vector3(.018,.040,.051),TONES[j],n)
            _rail(icon+Vector3(-.010,-.025,q-.029),icon+Vector3(-.010,-.025,q+.029),.005,TONES[j],n)
    else:
        _mesh(icon,Vector3(.021,.062,.124),TONES[j],n)
        for k in 5:
            _mesh(icon+Vector3(-.013,-.018+.009*k,.027),Vector3(.013,.003,.023),"34485d",n)

func _follow_tile(i:int,where:Vector3)->void:
    var token:=_tiles[i]
    var old:Tween=token.get_meta("motion") as Tween if token.has_meta("motion") else null
    if old and old.is_valid():old.kill()
    var t:=token.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    token.set_meta("motion",t)
    t.tween_property(token,"position",where,.245)

func _take_tile(i:int)->String:
    for j in _slots.size():
        if _slots[j]==i:
            _slots[j]=-1
            _follow_tile(i,_homes[i])
            _refresh_match()
            return "册签放回桌沿，随时可再配。"
    if _held==i:
        _held=-1
        _follow_tile(i,_homes[i])
        _refresh_match()
        return "放回「%s」。"%LABELS[i]
    if _held>=0:_follow_tile(_held,_homes[_held])
    _held=i
    _follow_tile(i,_homes[i]+Vector3(-.086,.098,0.))
    _refresh_match()
    return "已拿起「%s」。对准柜上一条情境，再按 Q。"%LABELS[i]

func _dock_tile(j:int)->String:
    if _held<0:
        if _slots[j]<0:return "先从桌沿拿一枚册签，再回来配。"
        var i:=_slots[j]
        _slots[j]=-1
        _follow_tile(i,_homes[i])
        _refresh_match()
        return "牌已放回桌上。"
    if _held!=j:return "还没对上。按 F 看这条情境，再试一次。"
    if _slots[j]>=0:return "这里已经有牌了。"
    var i:=_held
    _slots[j]=i
    _held=-1
    _follow_tile(i,_docks[j])
    _refresh_match()
    return "配对成功：第 %s 集。"%FOLIOS[j]

func _refresh_match()->void:
    var lit:=0
    var seq:=PackedStringArray()
    for j in 3:
        var yes:=_slots[j]>=0
        _chapters[j].text=FOLIOS[j] if yes else "•"
        _reveals[j].visible=yes
        _leds[j].material_override=_material(TONES[j] if yes else "416273",yes)
        lit+=1 if yes else 0
        seq.append(FOLIOS[j] if yes else "··")
    _timeline.text=("   →   ".join(seq)+"  /  三张都配好了") if lit==3 else ("   →   ".join(seq)+"  /  已配好 %d 张"%lit if lit>0 else "先拿一张牌，再为故事配对")
    if _held>=0:_status.text="手中 · "+LABELS[_held]+"      Q 配对"
    else:_status.text="Q  取牌 · 对准情境再放"

func _listening_table()->void:
    _box_table(MIXER,1.096,3.62,"525d68")
    _mesh(MIXER+Vector3(.367,1.329,0.),Vector3(.115,.762,3.455),"192c3e",self)
    _mesh(MIXER+Vector3(.298,1.726,0.),Vector3(.090,.038,3.462),"91704e",self)
    _header(MIXER,.326,1.873,1.78)
    _words(MIXER+Vector3(.277,1.934,0.),"三声听台",.135,"f0d3a4",self)
    _words(MIXER+Vector3(.277,1.799,0.),"Q 调各路声音 · M 全馆静音",.062,"a7bcc5",self)
    for j in 3:
        var z:=float(j-1)*1.10
        var slab:=MIXER+Vector3(.237,1.315,z)
        _mesh(slab,Vector3(.045,.667,.982),"2b4153",self)
        _words(slab+Vector3(-.028,.255,0.),SOUNDS[j],.095,"f0dcc1",self)
        _sound_status.append(_words(slab+Vector3(-.028,-.229,0.),"关",.073,TONES[j],self))
        var rail:=slab+Vector3(-.051,-.004,0.)
        _rail(rail-U*.137,rail+U*.137,.015,"a18363",self)
        for k in 3:
            _mesh(rail+Vector3(-.010,(k-1)*.117,.070),Vector3(.014,.017,.063),TONES[j],self)
        var slider:=Node3D.new()
        add_child(slider)
        slider.position=rail-U*.117
        _mesh(Vector3(-.015,0.,0.),Vector3(.070,.054,.147),TONES[j],slider)
        _mesh(Vector3(-.056,0.,0.),Vector3(.014,.013,.112),"f2e0be",slider)
        _sliders.append(slider)
        _slider_bases.append(rail)
        var mouth:=MIXER+Vector3(-.271,.996,z)
        var speaker:=_mesh(mouth,Vector3(.205,.031,.205),"b0a180",self,false,true)
        speaker.rotation.z=PI*.5
        var grille:=_mesh(mouth-X*.023,Vector3(.165,.019,.165),"25394a",self,false,true)
        grille.rotation.z=PI*.5
        for k in range(-2,3):
            var span:=sqrt(.068*.068-k*k*.021*.021)
            _rail(mouth+Vector3(-.036,k*.021,-span),mouth+Vector3(-.036,k*.021,span),.0027,"807864",self)
        var voice:=AudioStreamPlayer3D.new()
        voice.name="Listen_"+str(j)
        voice.position=mouth+U*.149
        voice.unit_size=1.6
        voice.max_distance=4.65
        voice.max_db=-4.
        voice.volume_db=-80.
        add_child(voice)
        _voices.append(voice)
        _feature(rail-X*.067,SOUNDS[j],SOUND_STORY[j]+" 按 Q 切换音量，只调这一轨。三轨可以叠在一起听。",
            _set_sound.bind(j),"调这一轨")
    _host.spot(ROOM,"三声听台",_origin+MIXER+Vector3(-2.57,1.58,-.82),_origin+MIXER+Vector3(.07,1.43,0.),52.)

func _set_sound(j:int)->String:
    _values[j]=(_values[j]+1)%3
    var knob:=_sliders[j]
    var pending:Tween=knob.get_meta("motion") as Tween if knob.has_meta("motion") else null
    if pending and pending.is_valid():pending.kill()
    var t:=knob.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    knob.set_meta("motion",t)
    t.tween_property(knob,"position",_slider_bases[j]+U*((_values[j]-1)*.117),.22)
    _sound_status[j].text=STOP_NAMES[_values[j]]
    set_process(true)
    var off:=bool(_host.get("muted"))
    return "%s · %s%s"%[SOUNDS[j],STOP_NAMES[_values[j]],"。全馆仍静音。" if off else "。"]

func _may_mix()->bool:
    if not is_instance_valid(_host) or bool(_host.get("muted")):return false
    if int(_host.get("slot"))!=ROOM or str(_host.get("state")) not in ["walk","note"]:return false
    var walker:=_host.get("walk") as Node3D
    return is_instance_valid(walker) and walker.global_position.distance_to(_origin+MIXER)<5.7

func _start_voice(i:int)->bool:
    var path:=String(TRACKS[i])
    if not ResourceLoader.exists(path,"AudioStreamOggVorbis"):return false
    var source:=load(path) as AudioStreamOggVorbis
    if source==null:return false
    var local:=source.duplicate() as AudioStreamOggVorbis
    local.loop=true
    local.loop_offset=0.
    _voices[i].stream=local
    _voices[i].play()
    return true

func _process(delta:float)->void:
    var allowed:=_may_mix()
    var busy:=false
    for i in 3:
        var goal:=float(GAINS[_values[i]]) if allowed else 0.
        var player:=_voices[i]
        if goal>0. and not player.playing and not _start_voice(i):
            _values[i]=0
            _sound_status[i].text="声路暂停"
            goal=0.
        _gain[i]=lerpf(_gain[i],goal,1.-exp(-11.*delta))
        player.volume_db=linear_to_db(maxf(_gain[i],.0001))
        if goal==0. and _gain[i]<.001 and player.playing:
            player.stop()
            player.stream=null
        if _values[i]>0 or player.playing:busy=true
    if not busy:set_process(false)

func _exit_tree()->void:
    for player in _voices:
        if is_instance_valid(player):
            player.stop()
            player.stream=null
