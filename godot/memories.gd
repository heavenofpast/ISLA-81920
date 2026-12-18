extends Node3D

const SIGNAGE := preload("res://assets/interface/spatial_sign.gd")
## VI · Tide Tables / 潮汐图志. One gallery carved into the cliff, three deep
## reading rooms. The clear sea promenade never triggers a media event.
## All public host methods receive world metres; construction is room-local.
signal archive_closed
const CENTER := Vector3(-29.0,8.25,54.0)
const TOP := 5.40
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const VUP := U
const SIDE := X
const FWD := Vector3.FORWARD
const WHITE := "fff1d5"
const DARK := "203145"
const BRASS := "c89c60"
const GOLD := "ffe2ac"
const TEAL := "3a8589"
const INK := "122435"
const WALL := "344d5d"
const STEEL := "547081"
const CEDAR := "99654b"
const OAK := "b78359"
const TILES := "47606c"
const GLASS := "8ac9dc29"
const SEA_LIT := "a4e0e1"
const PORT := "res://assets/memories/tide_%02d_%d.png"
const SCREEN := preload("res://tide_reader.gd")
const PASSAGE := preload("res://tide_transition.gd")
const SIDE_STATIONS := preload("res://memory_features.gd")
# Numbers and symbolic titles alone are visible outside the opted-in folio.
# Width shares are normalised into the 31.26 m west wall, not equal bays.
const WIDTHS := [2.22,2.05,3.45,2.04,2.26,2.15,2.08,3.58,2.08,2.03,2.15,2.20,3.54]
const DEPTHS := [5.20,5.58,8.81,5.72,5.13,5.16,5.78,8.81,5.68,5.12,5.17,5.84,8.81]
const DEEP := [2,7,12]
const INKS := ["61929d","5b859e","987c93","be7959","4e7090","b27852","699b8f","6b5f9a","666d93","516779","c88959","9b6064","b06566"]
const TITLES := ["茶壶","秒针","两只茶杯","门缝","雨线","值夜灯","信封","焰心","两扇窗","胸牌","一只盘子","票根","圆环"]
const RELICS := [
    ["薄荷与白瓷壶","壶嘴与把手各向一边，壶盖留了一颗青色的小钮。壶边的四片叶子把展廊接回温室。"],
    ["练习室的秒表","黄铜背壳扣住一只浅色表盘。转到背面，可以看到黄铜表壳的厚度。"],
    ["窗下的两只杯子","这对茶杯用同一种釉，杯沿上的金线也一样。把视角转到上方，看看两圈金线之间的空隙。"],
    ["光从门缝里来","门没有关严。转到门框一侧，会看见一排高低相间的刻线，像家里替孩子记下的身高。"],
    ["雨夜的光圈","七条悬起的雨线围着一根冷光柱。底座外的三圈水纹没有闭合，留了一条路。"],
    ["一盏值夜灯","把视线放低，灯罩下还有一截黄铜拉绳。灯亮着，有人不想吵醒正在休息的人。"],
    ["未递出的邀约","把信封、便笺和笔摊在一起。往上转一点，可以看到封口处的红蜡。"],
    ["凝住的焰心","从正面看，十八道光几乎长在同一个平面上。绕到侧面，才看得到它们向前后错开的弧度。"],
    ["错开的窗格","两扇小窗原本可以合为一扇。各自偏转一点，玻璃上就映出了不同的光。"],
    ["两张工作证","挂带各有各的颜色。把两张工作证放在一起，才能一眼看出挂带的差别。"],
    ["只给一人的蛋包饭","盘边放着一只小匙。酱汁的弧度并不整齐，像是有人第一次试着做这一餐。"],
    ["相邻的票根","两种颜色的票纸叠在一起，一枚黄铜圆片压在旁边。细齿线把能留下的一截分出来。"],
    ["十舱黄铜小轮","把十只小舱串成一圈，轮下留一张票。和海边那座大轮子相比，这一座小到可以连票根一起放在掌心。"]
]
var host
var _shapes:Dictionary={}
var _font: Font
var _groups := {}
var _mats := {}
var _reader
var _statue: Node3D
var transition:Node3D
var side_stations:Node3D
var episodes: Array[Vector3] = []

func build(p_host: Node3D) -> void:
    if host != null: return
    host = p_host
    position = CENTER
    _font = load("res://assets/fonts/IslaSansV12.otf")
    _envelope_of_light()
    _print_bays()
    _loggia()
    _ambient_edition()
    _flush()
    _reader = SCREEN.new()
    _reader.name = "TideTables"
    add_child(_reader)
    _reader.dismissed.connect(_reader_closed)
    transition=PASSAGE.new()
    add_child(transition)
    transition.build(host)
    # The catalogue starts with the teapot and stopwatch, not the deep third bay.
    host.arrival(6,CENTER+Vector3(1.95,.014,-15.41),CENTER+Vector3(-4.50,1.72,-11.50))
    host.spot(6,"窗影与茶杯",CENTER+Vector3(-.865,1.43,-13.7),CENTER+Vector3(-4.51,1.52,-11.17),41.)
    host.spot(6,"朝向海的十三扇窗",CENTER+Vector3(2.88,1.72,-14.53),CENTER+Vector3(6.42,1.97,-2.39),51.)
    host.spot(6,"停步回望",CENTER+Vector3(2.14,1.50,-1.62),CENTER+Vector3(4.62,1.32,.5))
    host.spot(6,"归途 · 霓虹背面",CENTER+Vector3(2.72,1.55,13.30),CENTER+Vector3(-3.51,1.82,6.6))
    host.spot(6,"窗间的轮心",Vector3(-22.15,9.82,65.98),Vector3(0.,18.68,70.),55.)
    side_stations=SIDE_STATIONS.new()
    add_child(side_stations)
    side_stations.build(host,CENTER)

func open_archive(ep:int) -> void:
    if ep>=1 and ep<=13 and is_instance_valid(_reader): _reader.present(ep)

func _reader_closed() -> void:
    archive_closed.emit()

func close() -> void:
    if is_instance_valid(_reader): _reader.dismiss()

func is_open() -> bool:
    return is_instance_valid(_reader) and _reader.is_active()

func _prim(form:String,p:Vector3,d:Vector3,col:String,kind:String="",basis:=Basis.IDENTITY) -> void:
    var key:=form+"|"+kind+"|"+col
    if not _groups.has(key): _groups[key]=[]
    _groups[key].append(Transform3D(basis.scaled_local(d),p))

func _surface(col:String,kind:String) -> StandardMaterial3D:
    var key:=kind+col
    if _mats.has(key): return _mats[key]
    var m:=StandardMaterial3D.new()
    m.albedo_color=Color(col)
    m.roughness=.59
    match kind:
        "metal":
            m.roughness=.31
            m.metallic=.51
        "porcelain":
            m.roughness=.25
            m.metallic=.06
        "glow":
            m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
            m.emission_enabled=true
            m.emission=Color(col)
            m.emission_energy_multiplier=.24
        "glaze":
            m.roughness=.12
            m.metallic=.14
            m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
            m.cull_mode=BaseMaterial3D.CULL_BACK
        "fabric":
            m.roughness=.91
            m.emission_enabled=true
            m.emission=Color(col)
            m.emission_energy_multiplier=.20
    _mats[key]=m
    return m

func _flush(parent_node:Node3D=null, local:=Transform3D.IDENTITY) -> void:
    if parent_node==null: parent_node=self
    if not _shapes.has("b"):
        var box:=BoxMesh.new()
        box.size=Vector3.ONE
        var cyl:=CylinderMesh.new()
        cyl.height=1.0
        cyl.top_radius=.5
        cyl.bottom_radius=.5
        cyl.radial_segments=24
        cyl.rings=1
        var ell:=SphereMesh.new()
        ell.radius=.5
        ell.height=1.0
        ell.radial_segments=18
        ell.rings=8
        var tube:=CylinderMesh.new()
        tube.height=1.0
        tube.top_radius=.5
        tube.bottom_radius=.5
        tube.radial_segments=8
        tube.rings=1
        _shapes.merge({"b":box,"e":ell,"t":tube,"c":cyl})
    for key in _groups:
        var spec:=String(key).split("|")
        var batch:=MultiMesh.new()
        batch.transform_format=MultiMesh.TRANSFORM_3D
        batch.mesh=_shapes[spec[0]]
        var poses:Array=_groups[key]
        if parent_node!=self:
            for k in poses.size(): poses[k]=local*poses[k]
        batch.instance_count=poses.size()
        for i in poses.size(): batch.set_instance_transform(i,poses[i])
        if DisplayServer.get_name()=="headless": batch.set_meta("_lens_xforms",poses.duplicate())
        var part:=MultiMeshInstance3D.new()
        part.name="Tide_"+spec[0]+"_"+spec[2]
        part.multimesh=batch
        part.material_override=_surface(spec[2],spec[1])
        part.visibility_range_end=80.
        if spec[1] in ["glaze","glow"] or spec[0] in ["t","e"]:
            part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        parent_node.add_child(part)
    _groups.clear()

func _box(p:Vector3,d:Vector3,col:String,kind:String="",b:=Basis.IDENTITY) -> void:
    _prim("b",p,d,col,kind,b)

func _wall(p:Vector3,d:Vector3,col:String,kind:String="",angle_deg:=0.) -> void:
    _box(p,d,col,kind,Basis(U,deg_to_rad(angle_deg)))
    host.solid(CENTER+p,d,angle_deg)

func _ell(p:Vector3,d:Vector3,col:String,kind:String="",b:=Basis.IDENTITY) -> void:
    _prim("e",p,d,col,kind,b)

func _disc(p:Vector3,r:float,h:float,col:String,kind:String="",b:=Basis.IDENTITY) -> void:
    _prim("c",p,Vector3(2*r,h,2*r),col,kind,b)

func _axis(y:Vector3) -> Basis:
    var u:=y.normalized()
    var x:=u.cross(X if absf(u.x)<.86 else FWD).normalized()
    return Basis(x,u,x.cross(u))

func _rod(a:Vector3,b:Vector3,r:float,t:String,k:String="") -> void:
    var d:=b-a
    if d.length_squared()<.0000001: return
    _prim("t",(a+b)*.5,Vector3(r*2.,d.length()+.25*r,r*2.),t,k,_axis(d))

func _ring(center:Vector3,r:float,w:float,t:String,k:String="",up:=U,a0:=0.,a1:=TAU,n:=36) -> void:
    var b:=_axis(up)
    var prev:=center+r*(cos(a0)*b.x+sin(a0)*b.z)
    for i in range(1,n+1):
        var ang:=lerpf(a0,a1,float(i)/n)
        var q:=center+r*(cos(ang)*b.x+sin(ang)*b.z)
        _rod(prev,q,w,t,k)
        prev=q

func _label(p:Vector3,caption:String,size:float,t:String,facing:=X,width:=0.) -> Label3D:
    var text:=Label3D.new()
    SIGNAGE.set_face(text,caption,size,t,width,26.)
    text.position=p
    text.rotation.y=atan2(facing.x,facing.z)
    add_child(text)
    return text

func _print(p:Vector3,w:float,j:int,v:int,normal:Vector3) -> void:
    var h:=w*9./16.
    var path:=PORT % [j+1,v]
    var scene:=QuadMesh.new()
    scene.size=Vector2(w,h)
    var q:=MeshInstance3D.new()
    q.name="TidePrint_%02d_%d" % [j+1,v]
    q.mesh=scene
    var panel:=StandardMaterial3D.new()
    panel.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    panel.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    panel.albedo_texture=load(path)
    if DisplayServer.get_name()=="headless" and FileAccess.file_exists(path):
        var img:=Image.new()
        if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path))==OK: panel.set_meta("_lens_image",img)
    q.material_override=panel
    q.position=p
    q.rotation.y=atan2(normal.x,normal.z)
    q.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    q.visibility_range_end=32.
    add_child(q)
    _box(p-normal*.062,Vector3(w+.104,h+.104,.072),BRASS,"metal",q.basis)
    _box(p-normal*.024,Vector3(w+.064,h+.064,.03),INK,"",q.basis)

func _envelope_of_light() -> void:
    # A film-ribbon motif is inset into the floor. Front of the side galleries
    # remains walkable throughout. The timber deck beside the sea is flush.
    _box(Vector3(0,-.158,0),Vector3(18,.316,32),INK)
    for i in 16:
        var z:float=i*2.-15.
        # Slate stops at 3.664; the first timber edge is 3.665. A 1 mm
        # movement joint exposes the single dark subfloor, never two finishes.
        _box(Vector3((-9.0+3.664)*.5,.002,z),Vector3(3.664+9.0,.004,1.988),TILES if i%2==0 else "455d69")
        for k in range(4):
            _box(Vector3(6.32,.002,z-.75+k*.5),Vector3(5.31,.004,.49),OAK if (i+k)%3==0 else CEDAR)
    _box(Vector3(-1.86,.006,0),Vector3(.58,.005,31.95),INK)
    for x in [-2.13,-1.59,3.63]:
        _box(Vector3(x,.010,0),Vector3(.022,.005,31.93),BRASS,"metal")
    for i in 166:
        var z:float=lerpf(-15.83,15.83,i/165.)
        var gap:=.098 if i%5 else .171
        _box(Vector3(-2.085+gap*.52,.013,z),Vector3(gap,.005,.023),BRASS if i%5 else GOLD,"glow" if i%5==0 else "metal")
    # Solid cliff side, then one broad entrance and one exit with no turnstiles.
    _wall(Vector3(-8.91,TOP*.5,0),Vector3(.18,TOP,32.),DARK)
    for q in [-1.,1.]:
        var endz:float=15.91*q
        _wall(Vector3(-5.95,TOP*.5,endz),Vector3(6.1,TOP,.18),DARK)
        _wall(Vector3(5.95,TOP*.5,endz),Vector3(6.1,TOP,.18),DARK)
        _box(Vector3(0,4.95,endz),Vector3(5.8,.90,.18),DARK)
        _box(Vector3(0,4.51,endz),Vector3(5.8,.032,.22),GOLD,"glow")
        for side in [-1.,1.]:
            _box(Vector3(2.89*side,2.26,endz),Vector3(.08,4.5,.24),BRASS,"metal")
            _box(Vector3(2.835*side,2.26,endz),Vector3(.026,4.5,.19),GOLD,"glow")
        _label(Vector3(0,4.87,endz-q*.107),"寻常日子" if q<0 else "星光留影",.272,WHITE,-Z*q)
    _box(Vector3(.0,5.5,0),Vector3(18,.20,32),DARK)
    _box(Vector3(-6.,5.37,0),Vector3(5.9,.067,31.6),INK)
    # Curved wooden ribs rise and fall on the long axis, like a paper binding.
    for i in range(33):
        var z:float=-15.60+.975*i
        var variation:=.13*cos(i*.36)
        var last:=Vector3(-3.0,4.62+variation,z)
        for k in range(1,12):
            var t:=k/11.
            var q:=Vector3(lerpf(-3.,8.85,t),4.64+.58*sin(PI*t)+variation,z)
            var d:=q-last
            _box((last+q)*.5,Vector3(d.length()+.008,.145 if i%4 else .263,.072 if i%4 else .12),OAK if i%4 else BRASS,"metal" if i%4==0 else "",Basis(Z,atan2(d.y,d.x)))
            if i%4==0:
                _rod(last-U*.143,q-U*.143,.014,GOLD,"glow")
            last=q
    # Two continuous floating lines frame the west catalogue and sea horizon.
    for x in [-2.42,7.71]:
        _box(Vector3(x,4.37,0),Vector3(.107,.146,31.84),BRASS,"metal")
        _box(Vector3(x,4.285,0),Vector3(.074,.024,31.81),GOLD,"glow")
        for i in 9:
            _box(Vector3(x,4.89,-15.6+i*3.9),Vector3(.026,.93,.025),BRASS,"metal")
    for i in range(9):
        var z:float=-15.64+i*3.91
        _box(Vector3(8.84,2.66,z),Vector3(.29,5.32,.18),STEEL,"metal")
        _box(Vector3(8.665,2.66,z),Vector3(.064,5.29,.074),BRASS,"metal")
        _box(Vector3(8.62,2.66,z),Vector3(.022,5.29,.032),GOLD,"glow")
        if i<8:
            _box(Vector3(8.79,.59,z+1.955),Vector3(.045,1.09,3.75),GLASS,"glaze")
    host.solid(CENTER+Vector3(8.82,1.82,0),Vector3(.31,3.64,31.83))
    for h in [.1,1.12,4.58]:
        _box(Vector3(8.77,h,.0),Vector3(.18,.092,31.82),BRASS if h>1 else DARK,"metal")
    _box(Vector3(8.76,1.19,0),Vector3(.17,.07,31.84),OAK)
    _label(Vector3(-5.73,2.43,-15.796),"06  记忆回廊",.317,SIGNAGE.LIGHT,Z,3.72)
    _label(Vector3(-5.73,1.98,-15.796),"内侧展区有剧透",.154,SIGNAGE.GOLD,Z,3.10)
    _label(Vector3(5.81,2.43,-15.796),"海边通道",.252,SIGNAGE.LIGHT,Z,3.70)
    _label(Vector3(5.81,1.98,-15.796),"不看故事可沿海直行",.160,SIGNAGE.GOLD,Z,3.65)
    _label(Vector3(-5.88,2.23,15.795),"13  最后一集",.270,SIGNAGE.GOLD,-Z,3.7)
    _label(Vector3(5.88,2.23,15.795),"07  星光留影",.242,SIGNAGE.LIGHT,-Z,3.7)
    # A visitor walking +Z sees this sign from the upstream ramp.
    _box(Vector3(-1.09,3.94,-13.36),Vector3(3.50,.64,.068),SIGNAGE.PANEL)
    _label(Vector3(-1.09,4.02,-13.402),"06  记忆回廊",.212,SIGNAGE.LIGHT,-Z,3.09)
    _label(Vector3(-1.09,3.79,-13.402),"内侧看展  ·  海边直行",.120,SIGNAGE.GOLD,-Z,3.10)
    for x in [-2.56,.38]:
        _box(Vector3(x,4.79,-13.36),Vector3(.035,1.25,.035),BRASS,"metal")

func _print_bays() -> void:
    var whole:=0.
    for w in WIDTHS: whole+=float(w)
    var cursor:=-15.63
    for j in 13:
        var w:=float(WIDTHS[j])*31.26/whole
        var z:=cursor+w*.5
        var deep:=j in DEEP
        var ink:String=INKS[j]
        var depth:=float(DEPTHS[j])
        var back:=Vector3(-depth,0,z)
        var prt_w:=w-.33
        # An archival print leans out of a painted niche. Larger rooms have 
        # two more views facing into the recess, never across the main path.
        if not deep:
            var wall_d:=8.89-depth
            _wall(back+Vector3(-wall_d*.5,2.35,0),Vector3(wall_d,4.7,w-.018),DARK)
            _box(back+Vector3(.04,2.61,0),Vector3(.064,2.88,w-.152),ink,"fabric")
        else:
            _box(back+Vector3(.036,2.29,0),Vector3(.068,4.41,w-.063),ink,"fabric")
            for q in [-1.,1.]:
                var edge:float=z+q*(w*.5-.072)
                var side:=Vector3(-6.9,2.22,edge)
                _wall(side,Vector3(3.76,4.44,.14),INK)
                _print(side-Z*q*.193,2.43,j,1 if q>0 else 2,-Z*q)
                _box(side+Vector3(0,-.948,-q*.105),Vector3(2.71,.04,.049),GOLD,"glow")
            _box(Vector3(-6.46,4.32,z),Vector3(4.87,.2,w-.13),INK)
            _box(Vector3(-6.52,4.205,z),Vector3(2.39,.03,w-.57),ink,"glow")
            _box(Vector3(-6.55,.007,z),Vector3(4.61,.006,w-.12),ink,"fabric")
            _box(Vector3(-4.23,.011,z),Vector3(.022,.007,w-.09),BRASS,"metal")
            _fold(j,z,w,ink)
        _print(back+Vector3(.217,2.54 if deep else 2.39,0),prt_w,j,0,X)
        _box(back+Vector3(.127,3.70,0),Vector3(.194,.091,w-.16),BRASS,"metal")
        _box(back+Vector3(.183,3.638,0),Vector3(.073,.031,w-.29),GOLD,"glow")
        if not deep:
            _label(back+Vector3(.119,3.253,0),"第 %02d 集" % (j+1),.119,SIGNAGE.GOLD,X,w-.31)
            _wash(back+Vector3(.079,2.706,0),X,-Z,Vector2(w-.17,2.19),GOLD,.19)
            _label(back+Vector3(.123,1.605,0),TITLES[j],.125,WHITE)
            for n in range(9):
                var wide:=.102 if n in [0,4,8] else .058
                _box(back+Vector3(.099,.843,-.486+n*.1215),Vector3(.009,wide,.012),GOLD,"glow")
        # Floor guide is an unobtrusive contact print. It indicates the 
        # episode number only; narrative information appears on request.
        var face_x:float=-4.17 if deep else -depth+.69
        var face:=Vector3(face_x,0,z)
        _box(Vector3(-2.95,.009,z),Vector3(.86,.007,w-.084),DARK)
        for n in range(5):
            var cut:=.055 if n!=2 else .153
            _box(Vector3(-2.53-cut*.5,.016,z+(n-2)*.099),Vector3(cut,.005,.021),GOLD,"glow")
        _box(Vector3(-3.376,.012,z),Vector3(.028,.008,w-.074),ink,"glow")
        # Width, material, depth and plinth type vary by display, but a single
        # consistent centreline keeps the works legible on approach.
        var b:=Basis(U,-PI*.5)
        var anchor:=face+Vector3(.0,1.025,0)
        if deep:
            # Offset into a side pocket; 1.54+ m remains for physical entry.
            face+=Vector3(-.64,0,.79)
            anchor=face+U*1.041
            _disc(face+U*.085,.49,.17,BRASS,"metal")
            _disc(face+U*.526,.43,.80,DARK)
            _disc(face+U*.958,.50,.069,BRASS,"metal")
            _disc(face+U*1.017,.49,.048,ink,"fabric")
            _ring(face+U*.87,.435,.009,GOLD,"glow")
            host.solid(CENTER+face+U*.509,Vector3(.902,1.018,.902))
            _box(Vector3(-4.97,3.93,z),Vector3(.265,.62,w-.04),SIGNAGE.PANEL)
            _label(Vector3(-4.82,3.98,z),"%02d  %s" % [j+1,TITLES[j]],.182,SIGNAGE.LIGHT,X,w-.38)
            _label(Vector3(-4.82,3.756,z),"F  看故事     E  鉴赏展品",.099,SIGNAGE.GOLD,X,w-.38)
            host.spot(6,"第 %02d 集 · %s" % [j+1,TITLES[j]],CENTER+Vector3(-2.61,1.56,z-.28),CENTER+Vector3(-7.69,2.10,z))
        elif j in [1,4,8,11]:
            _disc(face+U*.064,.421,.128,BRASS,"metal")
            _disc(face+U*.506,.362,.762,DARK)
            _disc(face+U*.935,.449,.104,ink,"fabric")
            _disc(face+U*1.005,.455,.04,BRASS,"metal")
            host.solid(CENTER+face+U*.512,Vector3(.825,1.024,.825))
        else:
            _wall(face+Vector3(-.11,.511,0),Vector3(.855,1.022,w-.21),DARK)
            _box(face+Vector3(-.114,1.013,0),Vector3(.91,.024,w-.19),BRASS,"metal")
            _box(face+Vector3(-.105,.117,0),Vector3(.895,.036,w-.19),ink,"glow")
        var relic:=_reliquary(anchor,b,j,1.11 if deep else .944)
        _wash(face+U*.022,U,X,Vector2(1.37,1.49 if deep else w-.15),INK,.57)
        var tag:=face+Vector3(.453 if j in DEEP or j in [1,4,8,11] else .333,.729,0)
        if deep: tag.x+=.017
        _box(tag,Vector3(.038,.256,.905),SIGNAGE.PANEL)
        _label(tag+X*.022,"%02d  %s" % [j+1,TITLES[j]],.083,SIGNAGE.LIGHT,X,.785)
        _box(tag+Vector3(.022,-.090,0),Vector3(.01,.008,.753),SIGNAGE.GOLD,"glow")
        # Reader is never opened by proximity, and contains no auto-play.
        var point:=CENTER+anchor+U*.219
        episodes.append(point)
        host.item(6,point,"第 %02d 集 · %s（含剧透）" % [j+1,TITLES[j]],"按 F 看本集故事，按 E 环绕这件纪念物。",{"episode":j+1,"object":relic,"artifact_title":RELICS[j][0],"artifact_note":RELICS[j][1],"radius":3.18,"eye":point+Vector3(1.36,.366,-.24),"focus":point})
        # Upright ribs stop before the main lane. They frame larger recesses.
        if j==0 or j-1 in DEEP or deep or j in [4,10]:
            var length:float=1.52 if deep or j-1 in DEEP else .72
            var rib:=Vector3(-5.13+length*.5,2.29,cursor)
            _wall(rib,Vector3(length,4.58,.144),DARK)
            _box(rib+X*(length*.5+.011),Vector3(.041,4.104,.153),BRASS,"metal")
            _box(rib+X*(length*.5+.036),Vector3(.011,3.729,.032),GOLD,"glow")
        cursor+=w
    _box(Vector3(-3.84,4.79,0),Vector3(2.36,.6,31.72),DARK)
    _box(Vector3(-2.658,4.67,0),Vector3(.023,.091,31.72),BRASS,"metal")
    # Continuous west plinth running behind the lowered individual displays.
    _box(Vector3(-5.93,4.85,0),Vector3(5.85,.76,31.68),DARK)

func _reliquary(anchor:Vector3,b:Basis,j:int,s:float) -> Node3D:
    # The visible stand and the orbit viewer share the *same* meshes. Keep
    # the mounting hardware, plaques and diffuse floor shadows in the room.
    var hall:=_groups
    _groups={}
    var obj:=Node3D.new()
    obj.name="TideArtifact_%02d" % (j+1)
    obj.transform=Transform3D(b,anchor)
    obj.set_meta("tide_episode",j+1)
    add_child(obj)
    _memory_prop(Vector3.ZERO,b,j,s)
    _case_detail(Vector3.ZERO,j)
    _engrave(j,s,b)
    _flush(obj,Transform3D(b.inverse(),Vector3.ZERO))
    _groups=hall
    return obj

func _engrave(j:int,s:float,b:Basis) -> void:
    # Small details visible from the back or above in object inspection.
    var side:=b.x
    var front:=-b.z
    match j:
        0:
            _ring(U*.015*s,.123*s,.003*s,BRASS,"metal")
            _ring(U*.204*s,.232*s,.004*s,TEAL,"porcelain",U,0,TAU,60)
            _ring(U*.190*s,.232*s,.002*s,BRASS,"metal",U,0,TAU,60)
            _disc(U*.032*s,.109*s,.055*s,BRASS,"metal")
            for q in [-1.,1.]:
                _ell(Vector3(.220,.252,.019*q)*s,Vector3(.009,.067,.032)*s,TEAL,"porcelain",Basis(Z,.437)*Basis(X,.61*q))
                _rod(Vector3(.234,.228,0)*s,Vector3(.213,.276,q*.037)*s,.0013,"c6d0a0","porcelain")
        1:
            var c:=U*.278*s
            _disc(c-front*.051*s,.22*s,.011*s,"a98564","metal",_axis(front))
            _ring(c-front*.060*s,.182*s,.0035*s,GOLD,"metal",front,0.,TAU,42)
            _ring(c+front*.071*s,.220*s,.0040*s,BRASS,"metal",front,0.,TAU,44)
            for k in 60:
                if k%5==0: continue
                var q:=side*sin(k*TAU/60.)+U*cos(k*TAU/60.)
                _rod(c+(front*.072+q*.200)*s,c+(front*.072+q*.211)*s,.0022*s,STEEL)
            _rod(c+(front*.089+(side*.052-U*.03))*s,c+(front*.089-side*.155+U*.086)*s,.0034*s,"b45944")
            _disc(c+front*.09*s,.017*s,.024*s,BRASS,"metal",_axis(front))
            var small:=c+front*.073*s-U*.109*s
            _ring(small,.054*s,.0029*s,BRASS,"metal",front,0,TAU,26)
            _rod(small,small+side*.029*s+U*.029*s,.0038*s,STEEL,"metal")
            _disc(small+front*.004,.008*s,.007*s,DARK,"metal",_axis(front))
            for signx in [-1.,1.]:
                var q:Vector3=U*.82+side*.572*signx
                _disc(c+q*.269*s,.023*s,.027*s,BRASS,"metal",_axis(q))
            for k in 5:
                _box(Vector3(.0,.535,-.029+k*.014),Vector3(.081,.004,.006),GOLD,"metal")
            _box(Vector3(0,.014,.0),Vector3(.153,.027,.231),DARK,"metal")
        2:
            for q in [-1.,1.]:
                var c:Vector3=side*.222*s*q+U*.006
                _disc(c+U*.005,.060,.004,TEAL,"porcelain")
                _ell(c+U*.169+side*.021,Vector3(.019,.004,.052),TEAL,"",Basis(U,-.69))
        3:
            _box(Vector3(.0,.244,.284),Vector3(.024,.488,.132),CEDAR)
            for k in range(2):
                _rod(Vector3(.046,.072+.29*k,.188),Vector3(.046,.124+.29*k,.188),.014,BRASS,"metal")
            for q in [-1.,1.]:
                _box(Vector3(-.027,.252,q*.164),Vector3(.012,.409,.021),CEDAR)
                _box(Vector3(-.026,.252+q*.198,.0),Vector3(.011,.018,.326),CEDAR)
            _box(Vector3(.0,.014,.0),Vector3(.106,.029,.437),DARK)
        4:
            _ring(U*.077*s,.19*s,.004*s,BRASS,"metal",U)
            _disc(U*.403*s,.071*s,.019*s,BRASS,"metal")
            _disc(U*.094*s,.077*s,.029*s,BRASS,"metal")
            _disc(U*.374*s,.071*s,.015*s,DARK,"metal")
            for n in 4:
                var rim:=Vector3(.049 if n<2 else -.049,0.,.047 if n%2 else -.047)
                _rod((rim+U*.097)*s,(rim+U*.396)*s,.0055*s,DARK,"metal")
            for q in [-1.,1.]:
                _box(Vector3(.004,.222,q*.046)*s,Vector3(.012,.359,.009)*s,BRASS,"metal")
        5:
            _ring(U*.257*s,.14*s,.006*s,BRASS,"metal")
            _ring(U*.425*s,.083*s,.005*s,BRASS,"metal")
            _ring(U*.058*s,.165*s,.004*s,BRASS,"metal")
            _disc(U*.432*s,.026*s,.016*s,BRASS,"metal")
            for k in 12:
                var dir:=Vector3(sin(k*TAU/12.),0,cos(k*TAU/12.))
                _rod((U*.258+dir*.142)*s,(U*.424+dir*.084)*s,.0012*s,"ce9260")
        6:
            # The loose invitation sits beside, not over, the wax seal.
            for n in 4:
                _box(Vector3(-.025+n*.032,.0238,-.21),Vector3(.0035,.002,.144 if n!=3 else .084),"a2846d")
            _rod(Vector3(.036,.018,-.318),Vector3(.086,.018,-.299),.0158,BRASS,"metal")
        7:
            _disc(U*.012,.087,.024,DARK,"metal")
            _disc(U*.03,.06,.015,BRASS,"metal")
            for q in [-1.,1.]:
                _rod(Vector3(0,.025,0),Vector3(0,.072,q*.15),.007,BRASS,"metal")
        8:
            _box(Vector3(0,.006,.0),Vector3(.249,.012,.677),DARK,"metal")
            for q in [-1.,1.]:
                var rb:=b*Basis(U,q*.33)
                var c:Vector3=(side*.205*q+U*.199)*s
                _box(c+rb.z*.024*s,Vector3(.241,.312,.009)*s,"bd8b71" if q>0. else "739caf","glow",rb)
                _box(c+rb.z*.031*s,Vector3(.016,.329,.009)*s,CEDAR,"",rb)
                _box(c+rb.z*.031*s,Vector3(.252,.019,.009)*s,CEDAR,"",rb)
        9:
            for q in [-1.,1.]:
                var rb:=b*Basis(U,q*.06)*Basis(Z,.14*q)
                var ctr:Vector3=(side*.19*q+U*.195)*s
                _box(ctr-rb.z*.027*s+rb.y*.125*s,Vector3(.076,.024,.019)*s,DARK,"",rb)
                _box(ctr+rb.z*.021*s,Vector3(.209,.247,.008)*s,"486277","",rb)
                var aa:=TEAL if q>0 else "ae5549"
                _box(ctr+rb*Vector3(0.,-.008,-.024)*s,Vector3(.217,.27,.012)*s,WHITE,"",rb)
                _box(ctr+rb*Vector3(0.,.106,-.031)*s,Vector3(.217,.042,.006)*s,aa,"",rb)
                _box(ctr+rb*Vector3(0.,.138,-.041)*s,Vector3(.064,.053,.021)*s,BRASS,"metal",rb)
                _box(ctr+rb*Vector3(.052,.018,-.031)*s,Vector3(.087,.09,.006)*s,aa,"",rb)
                for k in 3:
                    _box(ctr+rb*Vector3(-.054,.042-.018*k,-.031)*s,Vector3(.078-k*.011,.006,.006)*s,STEEL,"",rb)
                for k in 19:
                    _box(ctr+rb*Vector3(.086-k*.0095,-.084,-.031)*s,Vector3(.005 if k%3 else .002,.048,.005)*s,INK,"",rb)
                for k in 11:
                    var a:=TAU*k/13.
                    var u:=Vector3(cos(a),sin(a),0.)
                    _rod(ctr+rb*(u*.021+Vector3(.052,.018,-.035))*s,ctr+rb*(u*.029+Vector3(.052,.018,-.035))*s,.002*s,GOLD,"glow")
                for k in 6:
                    _box(ctr+(rb.z*.028+rb.x*(k-2.5)*.021+rb.y*.056)*s,Vector3(.006,.060,.004)*s,"c7e1de","",rb)
                _box(ctr+(rb.z*.028-rb.y*.025)*s,Vector3(.138,.007,.004)*s,BRASS,"metal",rb)
                _box(ctr+(rb.z*.028-rb.y*.043)*s,Vector3(.088,.007,.004)*s,BRASS,"metal",rb)
        10:
            _ring(U*.054*s,.267*s,.003*s,BRASS,"metal",U,0,TAU,52)
            var last:=Vector3.ZERO
            for k in range(37):
                var x:float=(k-18)*.00666
                var z:float=-.035*sin(k*.433)
                var y:float=.116+.09*sqrt(maxf(0.,1.-pow(x/.188,2)-pow(z/.122,2)))
                var spot:=b*Vector3(x,y,z)*s
                if k>0:_rod(last,spot,.009*s,"b34939")
                if k%3==0:_ell(spot,Vector3(.019,.016,.019)*s,"b34939")
                last=spot
            _disc(U*.009*s,.174*s,.018*s,"bfc6bf","porcelain")
            for q in [-1.,1.]:
                _ell(Vector3(.114,.059,-.139+q*.021),Vector3(.044,.026,.035),"b34939")
        11:
            _ring(Vector3(-.077,.037,.254),.031,.003,GOLD,"metal")
            for k in 2:
                var rb:=b*Basis(U,-.18+k*.44)
                var c:= (side*(k-.5)*.145+front*(k-.5)*.126+U*(.014+k*.028))*s
                for i in 7:
                    _box(c+rb*Vector3(-.161,.015,(i-3)*.023)*s,Vector3(.004,.002,.012)*s,"775446","",rb)
                var reel:=c+rb*Vector3(.100,.023,.0)*s
                _ring(reel,.038*s,.0025*s,"a06c4a","",U,0,TAU,21)
                for m in 5:
                    var a:=m*TAU/5.
                    _disc(reel+rb*Vector3(cos(a),.0,sin(a))*.022*s,.006*s,.004*s,"9d714e")
                _box(c+rb*Vector3(-.018,.023,.026)*s,Vector3(.119,.004,.009)*s,"806365","",rb)
                _box(c+rb*Vector3(-.012,.023,-.004)*s,Vector3(.109,.004,.005)*s,"806365","",rb)
        12:
            var c:=U*.275*s
            _disc(c,.032*s,.082*s,"dcc290","metal",_axis(front))
            _ring(c-front*.022,.228*s,.005,BRASS,"metal",front)
            _box(U*.007,Vector3(.146,.014,.39),DARK,"metal")
            for k in 10:
                var a:=k*TAU/10.
                var q:=c+(side*sin(a)+U*cos(a))*.228*s
                _box(q-U*.026*s,Vector3(.023,.016,.045)*s,"95c5cf","glow",b)
                _box(q-U*.007*s,Vector3(.042,.006,.048)*s,BRASS,"metal",b)

func _case_detail(p:Vector3,j:int) -> void:
    # Singular details link the interpreted volume to its two graphic studies.
    match j:
        0:
            for i in 4:
                var a:=i*.89
                _ell(p+Vector3(.18+.036*i,.014,-.18-.032*i),Vector3(.043,.022,.112),TEAL,"",Basis(U,a))
        1:
            _ring(p+U*.549,.068,.009,BRASS,"metal",X,0,TAU,20)
            _box(p+U*.523,Vector3(.071,.038,.064),BRASS,"metal")
        2:
            _box(p+Vector3(0.,.003,0.),Vector3(.329,.006,.497),CEDAR)
            for q in [-1.,1.]:
                _disc(p+Vector3(0.,.003,q*.249),.164,.006,CEDAR)
            _box(p+Vector3(.0,.007,0),Vector3(.326,.002,.013),GOLD,"glow")
        3:
            for i in range(6):
                _box(p+Vector3(.013,.049+.071*i,.292),Vector3(.026,.009,.071 if i%2 else .11),GOLD,"glow")
        4:
            for i in range(3):
                _ring(p+U*.009,.222+i*.041,.0035,"459aaa","glow",U,.34,5.7,32)
        5:
            _rod(p+Vector3(.055,.297,-.087),p+Vector3(.055,.118,-.087),.0029,BRASS,"metal")
            _ell(p+Vector3(.055,.118,-.087),Vector3.ONE*.018,GOLD,"glow")
        6:
            _rod(p+Vector3(.036,.019,-.318),p+Vector3(.229,.019,-.211),.015,DARK)
            _ell(p+Vector3(.036,.019,-.318),Vector3.ONE*.027,BRASS,"metal")
        7:
            _ring(p+U*.349,.313,.008,BRASS,"metal",X,0,TAU,34)
            _ring(p+U*.349,.362,.004,SEA_LIT,"glow",Vector3(.95,0,.30),0,TAU,34)
        8:
            _box(p+Vector3(.0,.013,.0),Vector3(.235,.003,.016),GOLD,"glow")
        9:
            for i in [-1.,1.]:
                _rod(p+Vector3(0,.323,.18*i),p+Vector3(0,.52,.255*i),.011,TEAL if i>0 else "ae5549")
                _rod(p+Vector3(0,.52,.255*i),p+Vector3(0,.34,.27*i),.011,TEAL if i>0 else "ae5549")
        10:
            for m in range(3):
                _ell(p+Vector3(-.099,.060,.112+m*.031),Vector3.ONE*.039,TEAL)
            _rod(p+Vector3(-.14,.020,-.242),p+Vector3(.196,.020,-.324),.01,WHITE,"metal")
            _ell(p+Vector3(-.159,.02,-.233),Vector3(.106,.023,.061),WHITE,"metal")
        11:
            _disc(p+Vector3(-.077,.013,.254),.068,.018,BRASS,"metal")
            _disc(p+Vector3(-.077,.029,.254),.039,.014,DARK)
        12:
            _ring(p+U*.307,.289,.006,GOLD,"glow",X,0,TAU,48)
            var ticket:=Vector3(.178,.012,-.19)
            var rb:=Basis(U,-.43)
            _box(p+ticket,Vector3(.097,.014,.188),"d3916a","",rb)
            _box(p+ticket+rb*Vector3(.0,.007,.012),Vector3(.069,.001,.114),"f2d4a1","",rb)
            for i in 5:
                _box(p+ticket+rb*Vector3(-.029+.014*i,.008,-.061),Vector3(.007,.002,.005),INK,"",rb)

func _pause_at_print() -> void:
    var p:=Vector3(-6.96,.0,3.211)
    _disc(p+U*.0145,.421,.029,"334959")
    _ring(p+U*.030,.413,.005,"c69d70","metal",U,-.64,4.71,52)
    _ring(p+U*.031,.365,.003,"8fa9b4","metal",U,-1.47,1.04,36)
    var step_plate:=p+Vector3(.407,.015,.006)
    _box(step_plate,Vector3(.165,.014,.32),"927657","metal")
    for i in 3:
        _box(step_plate+Vector3(.015,.008,.081*(i-1)),Vector3(.070,.003,.016),"d4b488","metal")
    var figure:Node3D=host.statue(6,"isla_memory_pause",CENTER+p+U*.031,31.,1.,"停在焰心前",
        "她的后脚跟还没落地。顺着她的目光往前看，版画下方的水面上有一点亮光。")
    if is_instance_valid(figure):
        host.items[-1]["radius"]=2.15
    host.spot(6,"停在焰心前",Vector3(-36.42,9.58,54.97),CENTER+p+U*.79,49.)
    host.spot(6,"从焰心下回看",Vector3(-34.74,9.71,56.10),CENTER+p+U*1.08,48.)

func _loggia() -> void:
    var p:=Vector3(4.59,0,.5)
    _wash(p+U*.016,U,X,Vector2(4.58,4.58),INK,.51)
    _disc(p+U*.044,1.22,.088,DARK)
    _disc(p+U*.099,1.163,.022,BRASS,"metal")
    _disc(p+U*.116,1.133,.012,TILES)
    _ring(p+U*.127,.984,.012,GOLD,"glow",U,-.74,5.21,64)
    _ring(p+U*.015,1.426,.009,BRASS,"metal",U,-.74,5.21,64)
    host.solid(CENTER+p+U*.06,Vector3(1.78,.12,1.78))
    _statue=host.statue(6,"isla_return",CENTER+p+U*.122,24.,1.,"回望","艾拉已经走过半条长廊，又回头望向来时的路。")
    _pause_at_print()
    # Suspended contour behind the figure, sliced into thirteen tide marks.
    var knot:=p+Vector3(1.42,1.67,.84)
    var ax:=Vector3(.87,0,.49).normalized()
    var along:=Vector3(-ax.z,0,ax.x)
    for i in 13:
        var angle:=i*TAU/13.
        var ray:=U*cos(angle)+along*sin(angle)
        var mid:=knot+ray*1.55
        _rod(knot+ray*1.395,mid,.021,GOLD if i%3==0 else BRASS,"glow" if i%3==0 else "metal")
        _rod(mid,Vector3(mid.x,4.92,mid.z),.0043,BRASS,"metal")
        _ell(mid,Vector3.ONE*.057,INKS[i],"glow")
    _ring(knot,1.56,.025,BRASS,"metal",ax,0,TAU,78)
    _ring(knot,1.621,.009,WHITE,"glow",ax,-.69,2.67,44)
    host.solid(CENTER+knot,Vector3(.12,3.24,3.14),-29.)
    # The sit views look back at the exhibition or across the water.
    for l in range(2):
        var z:float=-8.46 if l==0 else 8.13
        var seat:=Vector3(5.31,0,z)
        var sign_x:=1. if l==0 else -1.
        for q in [-1.,1.]:
            for r in [-1.,1.]:
                _box(seat+Vector3(.22*r,.207,.98*q),Vector3(.079,.414,.081),DARK,"metal")
            _box(seat+Vector3(-.298*sign_x,.678,.98*q),Vector3(.08,.58,.079),BRASS,"metal")
        for i in range(5):
            _box(seat+Vector3(.126*(i-2),.445,.0),Vector3(.113,.064,2.55),OAK)
        for i in range(3):
            _box(seat+Vector3(-.298*sign_x,.689+.108*i,0),Vector3(.061,.092,2.55),CEDAR)
        host.solid(CENTER+seat+U*.49,Vector3(.68,.98,2.56))
        var eye:=CENTER+seat+Vector3(.19*sign_x,1.24,0)
        var focus:=CENTER+Vector3(11.,1.10,z+4.50) if l==0 else CENTER+Vector3(-4.61,1.89,5.17)
        var title:="海边长椅 · 望向海湾" if l==0 else "海边长椅 · 回看版画"
        host.item(6,CENTER+seat+U*.67,title,"坐下，听一段沿岸的风。" if l==0 else "从长椅回望，三幅版画可以一眼看全。",{"type":"seat","eye":eye,"focus":focus,"radius":2.7})
        host.spot(6,title,eye,focus)
    # Narrow-footprint shelf at each side of the portrait. Avoid a cage of glass.
    for edge in [-1.,1.]:
        var mast:=Vector3(7.76,1.68,4.08*edge)
        _box(mast,Vector3(.26,3.36,.068),DARK)
        _box(mast-X*.146,Vector3(.027,3.19,.021),GOLD,"glow")
        host.solid(CENTER+mast,Vector3(.29,3.36,.124))

# Lathed and swept contours for the small ceramic objects: a reflected
# silhouette stays continuous even at the most oblique inspection angles.
func _sweep(key:String,rail:Array,n:int,lathe:bool) -> void:
    if _shapes.has(key):return
    var verts:=PackedVector3Array()
    var norms:=PackedVector3Array()
    var indices:=PackedInt32Array()
    var rings:=rail.size()
    for k in rings:
        var center:Vector3=rail[k]
        var before:Vector3=rail[maxi(0,k-1)]
        var after:Vector3=rail[mini(rings-1,k+1)]
        var radius:=center.x
        center.x=0.;before.x=0.;after.x=0.
        var axis:=U if lathe else (after-before).normalized()
        var secondary:=X.cross(axis)
        for j in n:
            var a:=TAU*j/n
            verts.append(center+(X*sin(a)+secondary*cos(a))*radius)
    for k in rings:
        for j in n:
            var along:=verts[mini(k+1,rings-1)*n+j]-verts[maxi(0,k-1)*n+j]
            var around:=verts[k*n+(j+1)%n]-verts[k*n+(j+n-1)%n]
            norms.append(around.cross(along).normalized())
            if k==rings-1:continue
            var ax:=k*n+j
            var bx:=k*n+(j+1)%n
            indices.append_array(PackedInt32Array([ax,ax+n,bx+n, ax,bx+n,bx]))
    var data:=[];data.resize(Mesh.ARRAY_MAX)
    data[Mesh.ARRAY_VERTEX]=verts
    data[Mesh.ARRAY_NORMAL]=norms
    data[Mesh.ARRAY_INDEX]=indices
    var shell:=ArrayMesh.new()
    shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
    _shapes[key]=shell

func _lathe(key:String,p:Vector3,s:float,profile:Array,col:String,kind:="porcelain") -> void:
    if not _shapes.has(key):
        var rail:=[]
        for pair in profile:rail.append(Vector3(pair[0],pair[1],0.))
        _sweep(key,rail,48,true)
    _prim(key,p,Vector3.ONE*s,col,kind)

func _arc_tube(key:String,p:Vector3,s:float,a:Vector3,b:Vector3,c:Vector3,d:Vector3,r:float,r2:float,col:String,m:String) -> void:
    if not _shapes.has(key):
        var rail:=[]
        for k in 25:
            var t:=float(k)/24.
            var q:=a.bezier_interpolate(b,c,d,t)
            q.x=lerpf(r,r2,smoothstep(.06,.96,t))
            rail.append(q)
        _sweep(key,rail,24,false)
    _prim(key,p,Vector3.ONE*s,col,m)

func _cup(p:Vector3,s:float) -> void:
    _lathe("saucer",p,s,[[.0001,.007],[.064,.007],[.069,.002],[.075,.002],[.078,.008],[.111,.011],[.152,.021],[.168,.027],[.171,.030],[.170,.034],[.166,.035],[.149,.031],[.124,.024],[.097,.020],[.0001,.018]],WHITE)
    _ring(p+U*.0343*s,.165*s,.0027*s,BRASS,"metal",U,0,TAU,48)
    _lathe("cup",p,s,[[.0001,.021],[.056,.021],[.064,.021],[.066,.025],[.064,.030],[.057,.032],[.054,.036],[.065,.044],[.079,.060],[.089,.079],[.096,.102],[.101,.135],[.104,.162],[.106,.182],[.106,.188],[.104,.192],[.100,.192],[.098,.187],[.095,.146],[.091,.120],[.088,.087],[.072,.062],[.052,.051],[.0001,.050]],WHITE)
    _ring(p+U*.191*s,.103*s,.003*s,BRASS,"metal",U,0,TAU,48)
    _ring(p+U*.152*s,.103*s,.0018*s,"8cb6bd","porcelain",U,0,TAU,48)
    _disc(p+U*.178*s,.098*s,.005*s,"9e5b25","porcelain")
    _arc_tube("cup_handle",p,s,Vector3(0,.152,-.092),Vector3(0,.186,-.202),Vector3(0,.082,-.167),Vector3(0,.063,-.073),.012,.010,WHITE,"porcelain")
    _ell(p+Vector3(.025,.183,-.01)*s,Vector3(.037,.005,.074)*s,"649547","",Basis(U,.53))

func _teapot(p:Vector3,s:float) -> void:
    _lathe("pot",p,s,[[.0001,.009],[.099,.009],[.111,.004],[.122,.004],[.132,.009],[.132,.018],[.128,.031],[.132,.042],[.163,.056],[.195,.077],[.219,.104],[.234,.13],[.245,.162],[.249,.195],[.249,.22],[.245,.244],[.236,.269],[.221,.292],[.203,.312],[.178,.33],[.150,.343],[.145,.353],[.151,.361],[.147,.366],[.0001,.366]],WHITE)
    _ring(p+U*.363*s,.149*s,.0067*s,BRASS,"metal",U,0,TAU,54)
    _lathe("pot_hat",p,s,[[.0001,.364],[.157,.364],[.161,.369],[.159,.379],[.138,.389],[.118,.395],[.067,.403],[.024,.406],[.0001,.406]],WHITE)
    _ell(p+U*.433*s,Vector3(.066,.075,.066)*s,TEAL,"porcelain")
    _ring(p+U*.402*s,.027*s,.004*s,BRASS,"metal",U,0,TAU,28)
    _arc_tube("pot_handle",p,s,Vector3(0,.328,-.155),Vector3(0,.41,-.421),Vector3(0,.069,-.481),Vector3(0,.099,-.183),.026,.024,BRASS,"metal")
    var tip:=Vector3(0,.391,.459)
    var last:=Vector3(0,.373,.349)
    var orient:=(tip-last).normalized()
    _arc_tube("pot_spout",p,s,Vector3(0,.155,.165),Vector3(0,.13,.344),last,tip,.074,.035,WHITE,"porcelain")
    _disc(p+(tip+orient*.002)*s,.0355*s,.008*s,BRASS,"metal",_axis(orient))
    _disc(p+(tip+orient*.0065)*s,.0275*s,.0015*s,DARK,"",_axis(orient))

func _envelope(p: Vector3, s: float) -> void:
    _box(p,Vector3(.30,.021,.46)*s,"f3e9d1")
    for sign_x in [-1,1]:
        _rod(p+Vector3(-.146,.013,.223*sign_x)*s,p+Vector3(.037,.013,0)*s,.004*s,"bda678")
        _rod(p+Vector3(.146,.013,.223*sign_x)*s,p+Vector3(-.018,.013,.079*sign_x)*s,.0025*s,"bda678")
    _disc(p+Vector3(.036,.018,0)*s,.029*s,.012*s,"a34637")
    _ring(p+Vector3(.036,.025,0)*s,.021*s,.0018*s,BRASS,"metal",U,0,TAU,23)


func _memory_prop(p: Vector3, b: Basis, j: int, s: float) -> void:
    # The back axis of b points outwards, so the front of each miniature faces
    # the central visitor path even when its plinth is off the main axis.
    var inward := -b.z
    var side := b.x
    match j:
        0: _teapot(p,s*.93)
        1:
            var c := p+VUP*.278*s
            _disc(c,.263*s,.094*s,"c3a275","metal",_axis(inward))
            _disc(c+inward*.057*s,.227*s,.023*s,"efdfbb","porcelain",_axis(inward))
            for k in 12:
                var ray := side*sin(k*TAU/12)+VUP*cos(k*TAU/12)
                _rod(c+(inward*.070+ray*.190)*s,c+(inward*.070+ray*.212)*s,.005*s,DARK)
            _rod(c+inward*.079*s,c+(inward*.079+VUP*.151)*s,.010*s,"8f4d3f")
            _rod(c+inward*.082*s,c+(inward*.082+side*.117+VUP*.061)*s,.012*s,DARK)
        2:
            _cup(p+side*.222*s+U*.006,.84*s)
            _cup(p-side*.222*s+U*.006,.84*s)
        3:
            _box(p+VUP*.262*s,Vector3(.48,.524,.051)*s,"655a55","",b)
            _box(p+(VUP*.266+inward*.032)*s,Vector3(.399,.475,.013)*s,"e4aa71","glow",b)
            var hb := b * Basis(VUP,-.57)
            var hinge := p+(inward*.046+side*.196)*s
            var panel := hinge+(-hb.x*.187+VUP*.259)*s
            _box(panel,Vector3(.384,.483,.028)*s,"8d635a","",hb)
            _ell(panel-hb.x*.145*s-hb.z*.023*s,Vector3.ONE*.034*s,GOLD,"metal")
            for q in [-1.,1.]:
                _box(panel+hb*Vector3(q*.166,0.,-.015)*s,Vector3(.005,.429,.003)*s,BRASS,"metal",hb)
                _box(panel+hb*Vector3(0.,q*.214,-.015)*s,Vector3(.334,.005,.003)*s,BRASS,"metal",hb)
        4:
            _disc(p+VUP*.04*s,.205*s,.08*s,DARK)
            _box(p+VUP*.218*s,Vector3(.09,.359,.09)*s,"aecce7","glow",b)
            var rain := [[-.18,.18,-.08],[.195,.20,.05],[.17,.37,-.08],[-.12,.49,.0],[-.217,.33,.098],[.07,.59,.04],[.24,.31,-.08]]
            for q in rain:
                var tail := p+b*Vector3(q[0],q[1]*.66,q[2])*s
                _rod(tail,tail+(VUP*.099-side*.035)*s,.0057*s,"3b8191","glow")
                _ell(tail,Vector3(.014,.029,.014)*s,"509eaf","porcelain")
        5:
            _disc(p+VUP*.029*s,.189*s,.058*s,DARK)
            _rod(p+VUP*.055*s,p+VUP*.342*s,.029*s,BRASS,"metal")
            _lathe("shade",p,s,[[.0001,.257],[.136,.257],[.141,.260],[.140,.264],[.084,.420],[.083,.422],[.079,.424],[.0001,.424]],"ffc180","glow")
            _disc(p+VUP*.251*s,.137*s,.016*s,GOLD,"glow")
        6:
            _envelope(p+VUP*.013*s+side*.137*s,.96*s)
            _box(p+(VUP*.009-side*.222)*s,Vector3(.217,.017,.284)*s,"e8d3b1","",b)
            _box(p+(VUP*.019-side*.222)*s,Vector3(.196,.010,.263)*s,"f4e5cc","",b)
        7:
            var c := p+VUP*.315*s
            _ell(c,Vector3.ONE*.124*s,GOLD,"glow")
            _rod(p,p+VUP*.26*s,.013*s,"859db1","metal")
            for k in 18:
                var a := k*TAU/18
                var ray := (side*sin(a)+VUP*cos(a)+inward*.17*sin(a*3)).normalized()
                var r := .216 if k%3==0 else .183
                var tint: String = ["ffdaaa","d99886","c2d4ee"][k%3]
                _rod(c+ray*.051*s,c+ray*r*s,.007*s,tint,"glow")
                _ell(c+ray*(r+.018)*s,Vector3.ONE*.028*s,tint,"glow")
        8:
            for sign_x in [-1,1]:
                var wb := b * Basis(VUP,sign_x*.33)
                var c: Vector3 = p+(side*.205*sign_x+VUP*.199)*s
                _box(c,Vector3(.307,.396,.043)*s,"7e665e","",wb)
                _box(c-wb.z*.029*s,Vector3(.245,.335,.026)*s,"d7a882" if sign_x>0 else "86b0c4","glow",wb)
                _box(c-wb.z*.049*s,Vector3(.025,.356,.028)*s,"7e665e","",wb)
                for h in [-.069,.069]:
                    _box(c-wb.z*.049*s+U*h*s,Vector3(.257,.018,.028)*s,"7e665e","",wb)
        9:
            for sign_x in [-1,1]:
                var kb := b * Basis(VUP,sign_x*.06) * Basis(Vector3.BACK,.14*sign_x)
                var c: Vector3 = p+(side*.19*sign_x+VUP*.195)*s
                _box(c,Vector3(.264,.327,.041)*s,"ccc8bd","",kb)
        10:
            _lathe("plate",p,s,[[.0001,.005],[.137,.006],[.144,.003],[.163,.004],[.174,.01],[.229,.025],[.267,.041],[.275,.046],[.275,.051],[.27,.054],[.249,.052],[.214,.04],[.174,.034],[.0001,.034]],"efede4")
            _ring(p+VUP*.051*s,.254*s,.003*s,"8f948b","",U,0,TAU,48)
            _ell(p+VUP*.116*s,Vector3(.376,.179,.244)*s,"edb44d","porcelain",b)
        11:
            for k in 2:
                var kb := b * Basis(VUP,-.18+k*.44)
                var c := p+(side*(k-.5)*.145+inward*(k-.5)*.126+VUP*(.014+k*.028))*s
                _box(c,Vector3(.482,.027,.199)*s,"c99177" if k==0 else "e2c17c","",kb)
                _box(c+VUP*.017*s,Vector3(.307,.009,.105)*s,"e9d8ad","",kb)
                for n in 6:
                    _box(c+(kb.x*(-.115-n*.015)+VUP*.019)*s,Vector3(.005,.009,.065)*s,DARK,"",kb)
        12:
            var c := p+VUP*.275*s
            _ring(c,.228*s,.010*s,BRASS,"metal",inward,0,TAU,36)
            for k in 10:
                var a := k*TAU/10
                var q := c+(side*sin(a)+VUP*cos(a))*.228*s
                _rod(c,q,.005*s,"ddd0ad","metal")
                _box(q-VUP*.028*s,Vector3(.037,.039,.043)*s,"d8917a","",b)
            for sign_x in [-1,1]:
                _rod(c,p+side*.146*s*sign_x,.013*s,"9a7770","metal")


# A few large, transparent pools of indirect light. Their colour follows
# the corresponding lithograph rather than leaking an OmniLight to other rooms.
var _ramp_images: Dictionary={}
func _wash(p:Vector3,normal:Vector3,axis_x:Vector3,size:Vector2,tint:String,power:float) -> void:
    if not _ramp_images.has(tint):
        var tex:=Image.create(96,96,false,Image.FORMAT_RGBA8)
        var px:=Color(tint)
        for y in 96:
            for x in 96:
                var dx:float=(float(x)-47.5)/47.5
                var dy:float=(float(y)-47.5)/47.5
                var shade:=clampf(1.-sqrt(dx*dx+dy*dy),0.,1.)
                px.a=shade*shade*(3.-2.*shade)
                tex.set_pixel(x,y,px)
        tex.generate_mipmaps()
        _ramp_images[tint]=[ImageTexture.create_from_image(tex),tex]
    var ramp: Array=_ramp_images[tint]
    var mat:=StandardMaterial3D.new()
    mat.albedo_texture=ramp[0]
    mat.albedo_color=Color(1,1,1,power)
    mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.cull_mode=BaseMaterial3D.CULL_BACK
    if DisplayServer.get_name()=="headless": mat.set_meta("_lens_image",ramp[1])
    var q:=QuadMesh.new()
    q.size=size
    var n:=MeshInstance3D.new()
    n.mesh=q
    n.transform=Transform3D(Basis(axis_x,normal.cross(axis_x),normal),p)
    n.material_override=mat
    n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    n.visibility_range_end=42.
    n.name="PoolOfLight"
    add_child(n)

func _fold(j:int,z:float,w:float,ink:String) -> void:
    # Three reading rooms are deliberately unlike: timber window, suspended
    # sparks, burnished wheel. The visitor may walk between the three prints.
    var rear:=Vector3(-8.718,0,z)
    var label_pos:=rear+Vector3(.10,.96,0)
    var title:String
    var legend:String
    var sign_col:String
    if j==2:
        title="窗   影"
        legend="两只杯子之间，留一束光。"
        sign_col="ffe2ba"
        # Paired mullions interrupted where the artworks open.
        for q in [-1.,1.]:
            _box(Vector3(-6.69,.593,z+q*(w*.5-.19)),Vector3(3.80,.986,.102),CEDAR)
            for m in range(11):
                _box(Vector3(-8.49+m*.328,.578,z+q*(w*.5-.27)),Vector3(.039,.994,.085),OAK)
            _box(Vector3(-6.905,1.097,z+q*(w*.5-.25)),Vector3(3.68,.066,.173),BRASS,"metal")
            _box(Vector3(-6.905,.11,z+q*(w*.5-.25)),Vector3(3.68,.068,.164),OAK)
        for m in range(9):
            var bx:=lerpf(-8.44,-5.24,m/8.)
            _box(Vector3(bx,4.10,z),Vector3(.043,.16,w-.20),OAK)
            _box(Vector3(bx,.019,z),Vector3(.024,.002,w-.46),OAK)
        for m in [-1.,1.]:
            var mid:=Vector3(-7.93,3.632,z+m*.872)
            _rod(mid+U*.54,mid,.008,BRASS,"metal")
            _ell(mid,Vector3(.168,.19,.168),GOLD,"glow")
            _disc(mid+U*.116,.078,.066,BRASS,"metal")
            _wash(mid+X*.13,X,-Z,Vector2(.68,.68),GOLD,.4)
    elif j==7:
        title="焰   心"
        legend="光落下时，水面还留着一点亮。"
        sign_col="abe6f3"
        # Paired low starlight grids reflect the two plates on the sides.
        for q in [-1.,1.]:
            var side:float=z+q*(w*.5-.23)
            for k in range(4):
                _box(Vector3(-6.77,.176+.25*k,side),Vector3(3.78,.014,.033),STEEL,"metal")
            var f:Vector3=Vector3(-6.64,.616,side-q*.04)
            var prev:=f
            for m in range(12):
                var cur:=f+Vector3(-1.55+m*.278,.245*sin(m*1.1+q)+.137*cos(2.*m),0)
                if m>0:_rod(prev,cur,.005,BRASS,"metal")
                _ell(cur,Vector3.ONE*(.041 if m%3 else .072),GOLD if m%3 else SEA_LIT,"glow")
                prev=cur
            _wash(f-Z*q*.07,-Z*q,X,Vector2(2.62,1.11),"819ac5",.264)
        var heart:=Vector3(-6.748,3.955,z)
        _ring(heart,1.212,.018,BRASS,"metal",U,0,TAU,48)
        _ring(heart,.77,.009,SEA_LIT,"glow",U,0,TAU,40)
        for m in 21:
            var a:=m*TAU/21.
            var rod:=heart+Vector3(sin(a),0,cos(a))*1.21
            var dot:=rod-U*(.045+.19*(1+cos(a*3.)))
            _rod(rod+U*.24,dot,.004,BRASS,"metal")
            _ell(dot,Vector3.ONE*(.045 if m%2 else .064),GOLD if m%3 else SEA_LIT,"glow")
        _ring(Vector3(-6.674,.021,z),1.211,.006,GOLD,"glow",U,0,TAU,48)
        _ring(Vector3(-6.674,.021,z),.77,.006,SEA_LIT,"glow",U,0,TAU,40)
    else:
        title="圆   心"
        legend="回到海边，找一找远处的圆窗。"
        sign_col="ffd5a1"
        # A section through a wheel becomes a brass barrel vault here.
        for m in range(6):
            var bx:=lerpf(-8.39,-4.61,m/5.)
            for q in [-1.,1.]:
                var base:=Vector3(bx,2.994,z+w*.434*q)
                _rod(base,base+Z*.15*q,.029,BRASS,"metal")
                _ell(base,Vector3.ONE*.083,BRASS,"metal")
                _rod(base,base+U*1.219,.009,BRASS,"metal")
            var prev:=Vector3(bx,2.994,z-w*.434)
            for k in range(1,19):
                var a:=k*PI/18.
                var cur:=Vector3(bx,2.994+1.084*sin(a),z-w*.434*cos(a))
                _rod(prev,cur,.031,BRASS,"metal")
                if m==5:_rod(prev-X*.032,cur-X*.032,.012,GOLD,"glow")
                prev=cur
        for q in [-1.,1.]:
            var side:float=z+q*(w*.5-.22)
            for m in range(3):
                _box(Vector3(-6.81,.161+m*.27,side),Vector3(3.79,.037,.025),BRASS,"metal")
            for i in range(21):
                var ht:float=.27+.43*(.5+.5*cos(2.396*i+q))
                _box(Vector3(-8.44+i*.167,.03+ht*.5,side),Vector3(.121,ht,.076),STEEL)
                _box(Vector3(-8.44+i*.167,.043+ht,side),Vector3(.081,.027,.096),GOLD,"glow")
        _ring(Vector3(-6.89,.023,z),1.263,.012,BRASS,"metal",U,0,TAU,52)
        for k in range(18):
            var ang:=k*TAU/18.
            var fil:=Vector3(sin(ang),0,cos(ang))
            _rod(Vector3(-6.89,.023,z)+fil*1.12,Vector3(-6.89,.023,z)+fil*1.314,.008,GOLD,"glow")
    _box(label_pos,Vector3(.103,1.36,w-.41),DARK)
    _box(label_pos+U*.629,Vector3(.121,.028,w-.52),BRASS,"metal")
    _box(label_pos-U*.623,Vector3(.121,.024,w-.52),BRASS,"metal")
    _label(label_pos+Vector3(.068,.273,0),title,.212,sign_col)
    _label(label_pos+Vector3(.068,-.063,0),legend,.122,WHITE)
    _label(label_pos+Vector3(.068,-.399,0),"第 %02d 集" % (j+1),.095,SIGNAGE.GOLD,X,w-.55)
    _wash(label_pos+X*.055,X,-Z,Vector2(w-.49,1.19),ink,.27)
    _wash(Vector3(-6.62,.016,z),U,X,Vector2(4.18,w-.29),INK,.42)
    _wash(Vector3(-6.59,4.179,z),-U,X,Vector2(2.33,w-.59),sign_col,.28)

func _ambient_edition() -> void:
    for i in 8:
        var z:float=-13.685+i*3.91
        var fall:float=(.6+.265*sin(i*1.92))
        _wash(Vector3(5.70,.011,z),U,X,Vector2(5.97,4.14),GOLD,.23*fall)
        _wash(Vector3(-.16,.006,z),U,X,Vector2(6.25,3.97),SEA_LIT,.13*fall)
        for r in [-1.,1.]:
            var pos:=Vector3(8.616,3.98,z+r*1.68)
            _rod(pos,Vector3(8.616,4.50,z+r*1.14),.018,BRASS,"metal")
    for q in [-1.,1.]:
        var rear:float=15.795*q
        for s in [-1.,1.]:
            var center:=Vector3(s*5.85,.98,rear)
            for n in range(18):
                _box(center+Vector3(-2.28+.272*n,0,-q*.014),Vector3(.16,1.43,.032),OAK if n%2==0 else CEDAR)
            _box(center+Vector3(0,.778,-q*.013),Vector3(4.94,.044,.092),BRASS,"metal")
            _box(center+Vector3(.0,2.57,-q*.055),Vector3(4.88,.025,.068),GOLD,"glow")
            _wash(center+Vector3(0,1.71,-q*.01),-Z*q,X,Vector2(5.59,1.62),SEA_LIT,.16)
