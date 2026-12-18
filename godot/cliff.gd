extends Node3D

const SIGNAGE := preload("res://assets/interface/spatial_sign.gd")
## Continuous surveyed cliffs, ramps, landing stages and the three-stop glass lift.
## Endpoints are floor heights, not an observer's eye. The same segments author
## geometry, floor normals, automatic tour QA and local room transitions.
const ROOMS := {
    1:[Vector3(0,18,-2.25),25.,20.5], 2:[Vector3(39,18,0),20.,16.],
    3:[Vector3(39,15.5,24),20.,18.], 4:[Vector3(6,12.5,24),17.,16.],
    5:[Vector3(-29,10.5,24),17.,16.], 6:[Vector3(-29,8.25,54),18.,32.],
    7:[Vector3(-29,5.5,87),16.,16.], 8:[Vector3(5.5,2,79),29.,30.],
    9:[Vector3(43,.15,87),24.,24.]
}
const LINKS := [
    [Vector3(12.5,18,0),Vector3(29,18,0),5.30,"廊下的初见","THE FIRST IMPRESSION"],
    [Vector3(39,18,8),Vector3(39,15.5,15),5.25,"裁光坡道","TAILORED LIGHT"],
    [Vector3(29,15.5,24),Vector3(14.5,12.5,24),4.8,"悬在花园上","SUSPENSION WALK"],
    [Vector3(-2.5,12.5,24),Vector3(-20.5,10.5,24),4.8,"循水木廊","THE RILL"],
    [Vector3(-29,10.5,32),Vector3(-29,8.25,38),5.20,"山壁小径","STONE FOLD"],
    [Vector3(-29,8.25,70),Vector3(-29,5.5,79),5.25,"幕与星尘","DARKROOM"],
    [Vector3(-21,5.5,87),Vector3(-9,2,87),5.30,"听见大海","SEA BREEZE"],
    [Vector3(20,2,87),Vector3(31,.15,87),4.75,"潮汐线","LOW TIDE"]
]
const STOPS := [
    {"name":"崖顶  ·  初见艾拉", "room":1, "floor":18., "feet":Vector3(-9.75,18,8.12),"aim":Vector3(-9.75,19.37,9.24),"away":Vector3(-7,19.5,3.35)},
    {"name":"花园  ·  温室露台", "room":4, "floor":12.5, "feet":Vector3(-6.35,12.5,11.25),"aim":Vector3(-7.67,13.87,11.25),"away":Vector3(.20,14.00,11.25)},
    {"name":"海面  ·  潮声栈道", "room":8, "floor":2., "feet":Vector3(-6.35,2,11.25),"aim":Vector3(-7.67,3.37,11.25),"away":Vector3(-6.50,3.52,26)}
]
# Prospect bays are attached to existing gradients. The main survey line,
# exact rail center, observer clock axis and station levels never move.
const HERB_BAY := Rect2(-15.15,26.4,5.70,4.65)
const EBB_BAY := Rect2(22.65,89.375,6.45,4.175)
const LIFT := Vector3(-9.75,0,11.25)
const U := Vector3.UP
const PAL := {
    "sign":SIGNAGE.PANEL, "sign_gold":SIGNAGE.GOLD,
    "alabaster":"e2e3da","rim":"eae8dc","chalk":"c6d1cf","slate":"566674","teal":"396965",
    "ink":"263c48","night":"162539","slat":"202c46","timber":"a47251","timber2":"ba8c60",
    "timber3":"996445","rope":"ad9b7d","eau":"438581","stone":"828e93","stain":"717575",
    "gold":"c69b61","bark":"53463f","leaf":"6b9a64","leaf2":"afd078","glass":"779fab",
    "fern":"355f56","lava":"344751","rail":"939d9c","frost":"95bac3","ivory":"fcf3dc",
    "sun":"ffe29d","ice":"a6e1dd","blue":"a7c5f1","warm":"ffc876","guide":"fff5d8",
    "blueprint":"354e5d","blueprint2":"668394","copper":"855747","silk":"ffd6b1","rose":"e4b293",
    "seaglass":"3f8c8c","honey":"c58c5b","tan":"a57144","silver":"a8cce0","red":"ae493b","purple":"766e93","crystal":"d8e8e6"
}
const GLASS := {"frost":.145,"glass":.24,"crystal":.025}
const EMIT := ["sun","ice","blue","warm","guide"]
var host
var vertex_floor := PackedVector3Array()
var palette := {}
var batches := {}
var _boxmesh: BoxMesh
var _cylinder: CylinderMesh
var _ball: SphereMesh
var _font: Font
var cage: Node3D
var route_waypoints := {}
var _exact_combs: Array[Dictionary] = []
var _rise_shapes: Dictionary
var _rungs: Array[Node3D] = []
var _lift_level := 0
var _fog_warm := Color("f0d6a0")

func build(p_host: Node3D) -> void:
    host = p_host
    _font = load("res://assets/fonts/IslaSansV12.otf")
    _boxmesh = BoxMesh.new()
    _boxmesh.size = Vector3.ONE
    _cylinder = CylinderMesh.new()
    _cylinder.radial_segments=10
    _cylinder.rings=1
    _cylinder.top_radius=.5
    _cylinder.bottom_radius=.5
    _cylinder.height=1
    _ball = SphereMesh.new()
    _ball.radial_segments=10
    _ball.rings=5
    _ball.height=1.
    _ball.radius=.5
    for k in PAL:
        var m:=StandardMaterial3D.new()
        m.albedo_color=Color(PAL[k])
        m.roughness=.65
        if k in ["rail","gold","slate","ice","guide"]:
            m.metallic=.42 if k!="gold" else .64
            m.roughness=.34
        if k in EMIT:
            m.emission_enabled=true
            m.emission=m.albedo_color
            m.emission_energy_multiplier=.7
        if k in GLASS:
            m.albedo_color.a=GLASS[k]
            m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
            m.cull_mode=BaseMaterial3D.CULL_BACK
            m.roughness=.16
            m.metallic=.22
        m.resource_name="Cliff · "+k
        palette[k]=m
    _floors()
    _arc()
    _foyer()
    _outer_facades()
    for i in LINKS.size(): _bridge(i)
    _herb_bay()
    _ebb_bay()
    _thresholds()
    _lift()
    _floor_collision()
    _flush()

func _piece(signature:String, tf:Transform3D) -> void:
    if not batches.has(signature): batches[signature]=[]
    batches[signature].append(tf)

func _box(p:Vector3,s:Vector3,c:String,b:=Basis.IDENTITY) -> void:
    _piece("b"+c,Transform3D(b.scaled_local(s),p))

func _line(a:Vector3,b:Vector3,t:float,m:String,round_piece:=false) -> void:
    var d := b-a
    if d.length_squared()<.0000001:return
    var y:=d.normalized()
    var x:=y.cross(Vector3.FORWARD if absf(y.z)<.95 else Vector3.RIGHT).normalized()
    var z:=x.cross(y)
    _piece(("r" if round_piece else "b")+m, Transform3D(Basis(x*t,d,z*t),(a+b)*.5))

func _ell(p:Vector3,s:Vector3,c:String,b:=Basis.IDENTITY) -> void:
    _piece("s"+c, Transform3D(b.scaled_local(s),p))

func _flush() -> void:
    for signature in batches:
        var elements:Array = batches[signature]
        var col:String=signature.substr(1)
        var groups:Dictionary={}
        for a:Transform3D in elements:
            var g:=Vector2i(floori((a.origin.x+8.)/24.),floori((a.origin.z+10.)/24.))
            if not groups.has(g): groups[g]=[]
            groups[g].append(a)
        for g in groups:
            var here:Array=groups[g]
            var mm:=MultiMesh.new()
            mm.transform_format=MultiMesh.TRANSFORM_3D
            mm.mesh=(_boxmesh if signature[0]=="b" else _cylinder if signature[0]=="r" else _ball)
            mm.instance_count=here.size()
            for i in here.size(): mm.set_instance_transform(i,here[i])
            if DisplayServer.get_name()=="headless": mm.set_meta("_lens_xforms", here.duplicate())
            var part:=MultiMeshInstance3D.new()
            part.multimesh=mm
            part.material_override=palette[col]
            part.name="Cliff_"+signature
            if col in GLASS or col in EMIT or col in ["leaf","leaf2","fern","rope"]:
                part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            if col in ["leaf","leaf2","fern","rope"]:
                part.visibility_range_end=37
            add_child(part)
    batches.clear()

func _caption(p:Vector3, face:Vector3, value:String, size:float, tint:=Color(SIGNAGE.LIGHT),parent:Node3D=null,width:=0.) -> Label3D:
    var l:=Label3D.new()
    SIGNAGE.set_face(l,value,size,tint.to_html(false),width,31.)
    l.position=p
    l.rotation.y=atan2(face.x,face.z)
    if parent==null: add_child(l)
    else: parent.add_child(l)
    return l

func _surface(a:Vector3,b:Vector3,c:Vector3,d:Vector3) -> void:
    vertex_floor.append_array(PackedVector3Array([a,c,b, c,a,d]))

func _floor_collision() -> void:
    var shape:=ConcavePolygonShape3D.new()
    shape.backface_collision=true
    shape.set_faces(vertex_floor)
    var s:=CollisionShape3D.new()
    s.shape=shape
    var body:=StaticBody3D.new()
    body.name="WalkwayNormals"
    add_child(body)
    body.add_child(s)
    body.collision_mask=0
    body.collision_layer=1

func _floors() -> void:
    for r in ROOMS:
        var page:Array=ROOMS[r]
        var c:Vector3=page[0]
        var sx:float=page[1]
        var sz:float=page[2]
        # Top face is exactly coplanar with any adjacent ribbon. A low bevel
        # avoids a vertical seam when capsule floor snap approaches uphill.
        host.solid(c-U*.142,Vector3(sx,.284,sz))
        if r in [1,8,9]:continue
        _box(c-U*.255,Vector3(sx,.42,sz),"chalk" if r!=7 else "night")
        _box(c-U*.52,Vector3(sx-.34,.16,sz-.34),"ink")
        for signx in [-1.,1.]:
            for signz in [-1.,1.]:
                var corner:Vector3=c+Vector3((sx*.5-1.92)*signx,-.45,(sz*.5-1.6)*signz)
                var base:Vector3=Vector3(corner.x,-2,corner.z)
                _line(base,corner,.82,"slate",true)
                _line(corner-Vector3.UP*3,corner+Vector3(signx*1.2,0,signz*1.18),.42,"chalk")
                _line(corner-Vector3.UP*.95,corner-U*.80,.96,"gold",true)
        if r in [2,3,5]:
            # The two upper floors rest on a ribbed foundation. Dark reveal,
            # white collar, open triangulated brackets; not a solid plinth.
            for dx:float in [-1.,1.]:
                for dz:float in [-1.,1.]:
                    var foot:=c+Vector3((sx*.5-1.92)*dx,-.45,(sz*.5-1.60)*dz)
                    var knee:=foot-U*minf(c.y*.35,4.44)
                    _line(knee-U*.49,knee+U*.064,1.04,"ink",true)
                    _line(knee-U*.122,knee+U*.032,1.125,"gold",true)
                    _line(knee-U*.60,knee-U*.49,1.04,"chalk",true)
                    for v:Vector3 in [Vector3.RIGHT*-dx,Vector3.BACK*-dz]:
                        _line(knee,foot+v*3.14,.262,"slate")
                        _line(foot,foot+v*4.69,.263,"rim")
                        _line(knee.lerp(foot,.34),foot+v*3.14,.059,"rail")
            for edge:float in [-1.,1.]:
                var q:Vector3=c+Vector3(0,-.93,edge*(sz*.5-1.6))
                var span:Vector3=Vector3.RIGHT*(sx*.5-1.8)
                _line(q-span,q+span,.59,"blueprint")
                _line(q-span-U*.306,q+span-U*.306,.106,"chalk")

func settle_on_rocks(shore:Node3D) -> void:
    # Reuse the coast's exact bedding palette and windswept foliage, after
    # its own deterministic build; leave the aerial central axis and lift free.
    var saved:int=shore._rng.state
    shore._rng.seed=9324701
    for r:int in [2,3,5]:
        var c:Vector3=ROOMS[r][0]
        var sx:float=ROOMS[r][1]
        var sz:float=ROOMS[r][2]
        var basal:=Vector3(c.x,-.65,c.z)
        var broad:=Vector3.RIGHT*(1. if r>2 else -1.)
        var wind:=(Vector3.BACK+broad*.61).normalized()
        var h:=c.y-.93
        for k in 6:
            var p:=basal+Vector3((k%3-1)*sx*.171,0,(float(k/3)-.5)*sz*.24)
            shore._pillar(p,h*(.936-.063*absf(sin(2.14*k))),4.52-.38*sin(k),k,Vector3.ZERO)
        for k in 19:
            var theta:float=TAU*(k+.5)/19.
            var outward:=Vector3(cos(theta),0,sin(theta))
            var shelf:=basal+Vector3(sx*.393*outward.x,0,sz*.38*outward.z)
            var reach:float=h*(.52+.13*sin(2.*theta+.27*r)+.127*cos(theta*5.))
            var rad:float=2.76+.38*sin(theta*3.+1.)
            var drift:Vector3=outward*-.58
            shore._pillar(shelf,reach,rad,2*k+r,drift)
            if k%4!=0:shore._rock_crown(shelf+U*(reach-.145)+drift*rad*.34,rad*.59,.49+.11*sin(k*4.11),wind)
            if k%3!=0:
                var p:=shelf+outward*(rad+.38)
                var t:=reach*(.221+.078*sin(2.88*k))
                shore._pillar(p,t,rad*.65,k*3,drift)
                if k%2==0:shore._bush(p+U*(t-.085)+drift*rad*.21,rad*.40,wind)
            if k==5 or k==8 or k==13:
                var p:=shelf+U*(reach-.44)+drift*rad*.34
                shore._pine(p,minf(h-reach-1.,3.7))
        shore._flush(shore._new_layer("Stratified shore 0%d"%r))
    shore._rng.state=saved

func _block_between(p:Vector3,q:Vector3,h:float,thick:=.13) -> void:
    var diff:=(q-p)*Vector3(1,0,1)
    host.solid((p+q)*.5+U*h*.5,Vector3(diff.length()+.05,h+absf(q.y-p.y),thick),-rad_to_deg(atan2(diff.z,diff.x)))

func _arc_pos(t:float, r:float) -> Vector3:
    return Vector3(sin(t*PI*.5)*r,lerpf(22.25,18.,t),-cos(t*PI*.5)*r)

func _arc() -> void:
    _box(Vector3(-3,22.09,-10),Vector3(6,.32,4.6),"alabaster")
    _box(Vector3(-3,21.84,-10),Vector3(6,.18,4.48),"slate")
    host.solid(Vector3(-3,22.09,-10),Vector3(6,.32,4.6))
    # A brass datum crosses the flat arrival apron to meet the two
    # inlaid rails on the slope. Triangular ticks echo the clock divisions.
    for z:float in [-11.94,-8.08]:
        _box(Vector3(-2.95,22.257,z),Vector3(5.90,.011,.022),"gold" if z< -9. else "sun")
    for j in 4:
        var seam:float=-.983+j*(-1.431)
        _box(Vector3(seam,22.254,-10.0),Vector3(.017,.007,3.79),"slate")
    for j in 13:
        var blade:float=-.216-j*.438
        _box(Vector3(blade,22.257,-8.175),Vector3(.032,.011,.162 if j%3 else .284),"gold")
    _box(Vector3(-2.94,22.253,-10.03),Vector3(5.86,.005,.018),"slate")
    for j in range(2):
        var x:float=-5.34+4.87*j
        _line(Vector3(x,18,-11.73),Vector3(x,22,-11.73),.26,"ink",true)
    for k in range(15):
        _box(Vector3(-5.93+.27*k,22.257,-11.93),Vector3(.08,.012,.34 if k%5==0 else .18),"gold")
    for edge in [[Vector3(-6,22.25,-12.3),Vector3(-1.60,22.25,-12.3)],[Vector3(-6,22.25,-12.3),Vector3(-6,22.25,-7.7)],[Vector3(-6,22.25,-7.7),Vector3(0,22.25,-7.7)]]:
        _block_between(edge[0],edge[1],1.43)
        # A frameless glazed balustrade is continuous across the sculpture's
        # silhouette. Keep the load-bearing posts outside the opening sightline.
        if edge[0].z< -8.:
            _line(edge[0]+U*.90,edge[1]+U*.90,.049,"gold",true)
        else:
            var end:Vector3=edge[0]+Vector3(3.81,0,0)
            _line(edge[0]+U*.90,end+U*.90,.049,"gold",true)
            for x:float in [-5.95,-4.06,-2.19]:
                _line(Vector3(x,22.25,-7.70),Vector3(x,23.15,-7.70),.035,"rail",true)
        _line(edge[0]+U*.07,edge[1]+U*.07,.045,"slate")
    _box(Vector3(-3.0,22.77,-7.72),Vector3(5.995,.94,.025),"crystal")
    # A curved mantle underneath and a sharply aligned 48-chord terrazzo path.
    var top:=SurfaceTool.new()
    top.begin(Mesh.PRIMITIVE_TRIANGLES)
    var facets:=48
    for i in facets:
        var s0:=float(i)/facets
        var s1:=float(i+1)/facets
        var a:=_arc_pos(s0,7.7)
        var b:=_arc_pos(s0,12.3)
        var c:=_arc_pos(s1,12.3)
        var d:=_arc_pos(s1,7.7)
        _surface(a,b,c,d)
        # Two-sided, explicitly upward floor normals for both render paths.
        for v in [a,c,b,c,a,d]:
            top.set_normal((c-a).cross(b-a).normalized())
            top.add_vertex(v)
        for r in [7.7,12.3]:
            var mp:=_arc_pos(s0,r)
            var mq:=_arc_pos(s1,r)
            _line(mp-U*.16,mq-U*.16,.335,"chalk")
            _line(mp-U*.29,mq-U*.29,.10,"ink")
            _line(mp-U*.06,mq-U*.06,.038,"gold")
            if r>10. and i<4:continue
            if r>10. and i>=facets-4:
                if i==facets-4: _line(mp,mp+U*.90,.11,"gold",true)
                continue
            var clear:bool=(r<10. and i<24)
            if not clear:
                _line(mp+U*.90,mq+U*.90,.049,"gold",true)
                if i%4==0:
                    _line(mp,mp+U*.9,.034,"rail",true)
                    _line(mp+U*.64,mp+U*.88,.041,"sun",true)
            _line(mp+U*.07,mq+U*.07,.044,"slate")
            if i%4==0:
                _block_between(mp,_arc_pos(float(i+4)/facets,r),1.36,.08)
            var loc:Vector3=(mp+mq)*.5
            _box(loc+U*.505,Vector3((mq-mp).length()+.012,.93 if clear else .79,.02),"crystal" if clear else "frost",Basis(U,-(s0+s1)*PI*.25))
        if i%3==0:
            _line(a+U*.008,b+U*.008,.015,"gold")
        if i%8==0 and i!=0:
            var post:=_arc_pos(s0,11.6)
            _line(Vector3(post.x,18,post.z),post-U*.09,.22,"slate",true)
        _line(_arc_pos(s0,8.08)+U*.009,_arc_pos(s1,8.08)+U*.009,.028,"sun")
        _line(_arc_pos(s0,11.94)+U*.009,_arc_pos(s1,11.94)+U*.009,.021,"gold")
    var mesh:=MeshInstance3D.new()
    mesh.mesh=top.commit()
    mesh.name="ProcessionArc"
    var marble:StandardMaterial3D=palette.alabaster.duplicate()
    marble.cull_mode=BaseMaterial3D.CULL_DISABLED
    mesh.material_override=marble
    add_child(mesh)
    _caption(Vector3(-2.65,22.65,-12.245),Vector3.BACK,"搭档初成",.20)
    _line(Vector3(-.06,22.26,-8.38),Vector3(.85,22.20,-8.34),.05,"warm")
    # A narrow brass line escorts the lower path to the room 02 arch.
    _box(Vector3(10.0,18.008,1.52),Vector3(4.69,.014,.044),"gold")
    host.spot(1,"钟面错开",_arc_pos(.26,9.51)+U*1.56,Vector3(0,23.11,0))
    host.spot(1,"裙袖与足下的花",_arc_pos(.73,9.43)+U*1.56,Vector3(0,21.16,0))

func _edge_runs(i:int,side:float) -> Array[Vector2]:
    if i==3 and side>0.:
        return [Vector2(0.,.3861111),Vector2(.7027778,1.)]
    if i==7 and side<0.:
        return [Vector2(0.,.2409091),Vector2(.8272727,1.)]
    return [Vector2(0.,1.)]

# Two landings, rather than a deck running past the exhibition. At the end
# of each, the safe, illuminated route turns toward a different gallery door.
# The middle six metres are open to the coastal garden below.
func _paper_approaches() -> void:
    for side:int in [0,1]:
        var east:bool=side==1
        var opening:Vector2=preload("res://paper_gallery.gd").GATES[side]
        var endx:float=opening.x if east else opening.y
        var startx:float=29. if east else 14.5
        var xlo:float=minf(startx,endx)
        var xhi:float=maxf(startx,endx)
        var f0:float=preload("res://paper_gallery.gd").bridge_floor(xlo)
        var f1:float=preload("res://paper_gallery.gd").bridge_floor(xhi)
        var a:=Vector3(xlo,f0,24.)
        var b:=Vector3(xhi,f1,24.)
        var across:=Vector3.BACK
        var along:Vector3=(b-a).normalized()
        var up:Vector3=across.cross(along).normalized()
        var basis:=Basis(along,up,across)
        var deck:float=a.distance_to(b)
        _surface(a-across*2.4,b-across*2.4,b+across*2.4,a+across*2.4)
        _box((a+b)*.5-up*.179,Vector3(deck,.267,4.80),"teal",basis)
        var n:=ceili(deck/.57)
        for j:int in n:
            var pt:=a.lerp(b,(j+.5)/n)
            _box(pt-up*.034,Vector3(deck/n-.008,.068,4.80),"rim" if j%4 else "alabaster",basis)
        _fence(a+across*2.4,b+across*2.4,"teal")
        var end:=Vector3(endx,preload("res://paper_gallery.gd").bridge_floor(endx),24.)
        _fence(end-across*2.4,end+across*2.4,"teal")
        # Northern edge is continuous into the two jambs, not across them.
        var outer:float=opening.y if east else opening.x
        _fence(Vector3(startx,preload("res://paper_gallery.gd").bridge_floor(startx),21.60),
               Vector3(outer,preload("res://paper_gallery.gd").bridge_floor(outer),21.60),"teal")
        var xgate:float=(opening.x+opening.y)*.5
        var foot:=Vector3(xgate,preload("res://paper_gallery.gd").bridge_floor(xgate),24.)
        var from:=Vector3(startx,preload("res://paper_gallery.gd").bridge_floor(startx),24.)
        var facing:=Vector3.RIGHT if east else Vector3.LEFT
        # Suspended folio: its leading face is visible before stepping outside.
        var p:=from.lerp(foot,.43)
        for zside:float in [-1.,1.]:
            _line(p+across*2.28*zside,p+across*2.28*zside+U*3.80,.077,"teal")
        _line(p-across*2.29+U*3.74,p+across*2.29+U*3.74,.105,"gold")
        var pos:=p+U*3.41
        _box(pos,Vector3(.11,.58,3.31),"teal")
        _box(pos-U*.25+facing*.071,Vector3(.033,.018,3.15),"sun")
        # A low enamel sign is legible straight ahead before the turn.
        # The overhead fascia is blank toward the arrival to avoid two titles.
        var signpos:=end+U*1.46+across*.12
        _box(signpos,Vector3(.09,.52,2.37),"sign")
        _line(signpos-U*.221-across*1.15+facing*.061,signpos-U*.221+across*1.15+facing*.061,.014,"sign_gold")
        for edge:float in [-.83,.83]:
            _line(signpos+across*edge-U*.19,signpos+across*edge-U*.62,.05,"gold",true)
        _caption(signpos+facing*.061+U*.098,facing,"10",.095,Color(SIGNAGE.GOLD),null,1.9)
        _caption(signpos+facing*.061-U*.066,facing,"纸上艾拉 →" if east else "← 纸上艾拉",.172,Color(SIGNAGE.LIGHT),null,1.9)
        _caption(pos-facing*.069,-facing,"03  衣装百态" if east else "04  温室茶叙",.188,Color(SIGNAGE.LIGHT),null,2.63)
        for zfrag:int in 8:
            var pt:=foot-across*(.28+.32*zfrag)
            _box(pt+U*.009,Vector3(.10,.010,.066),"gold",basis)
        var aim:=Vector3(xgate,15.77,18.85)
        host.spot(3 if east else 4,"画廊门前",from+U*1.55,aim,52.)
    host.item(3,Vector3(27.98,16.58,25.76),"从衣装到画纸","往灯下走，穿过两面画墙，另一扇门通向温室。",{"radius":2.65})

func _bridge(i:int) -> void:
    if i==2:
        _paper_approaches()
        return
    var rec:Array=LINKS[i]
    var a:Vector3=rec[0]
    var b:Vector3=rec[1]
    var half:float=rec[2]*.5
    var tangent:Vector3=(b-a).normalized()
    var flat:=Vector3(tangent.x,0,tangent.z).normalized()
    var cross:=U.cross(flat)
    var slope_basis:=Basis(cross,tangent.cross(cross),tangent)
    var upright:=Basis(cross,U,flat)
    var d:=a.distance_to(b)
    var h:=slope_basis.y
    var center:=(a+b)*.5
    var trim:String=["gold","slate","teal","bark","stone","night","gold","gold"][i]
    var face:String=["chalk","alabaster","rim","timber","slate","night","timber2","alabaster"][i]
    var glow:String=["sun","guide","ice","warm","ice","blue","warm","guide"][i]
    var n:=ceili(d/.32) if i==3 or i==6 else ceili(d/.93)
    var ax:=cross*half
    _surface(a-ax,a+ax,b+ax,b-ax)
    _box(center-h*.20,Vector3(2*half,.294,d+.02),trim,slope_basis)
    for k in n:
        var q:=a.lerp(b,(k+.5)/n)
        var material:String=face
        if i==3 or i==6:
            material=["timber","timber2","timber","timber3","timber2","timber"][k%6]
        elif i==4: material=["slate","stone","slate","stain"][k%4]
        _box(q-h*.039,Vector3(2*half-.09,.078,d/n-.018),material,slope_basis)
        if i in [3,6] and k%2==0:
            for side in [-1.,1.]:
                _ell(q+cross*(half-.60)*side+h*.002,Vector3(.032,.009,.032),"bark",slope_basis)
        if i==7 and k%2==1:
            _box(q-h*.015,Vector3(half*1.95,.032,.027),"gold",slope_basis)
    var bays:=maxi(2,roundi(d/1.82))
    for signum in [-1.,1.]:
        var ra:Vector3=a+ax*signum
        var rb:Vector3=b+ax*signum
        var runs:=_edge_runs(i,signum)
        _line(ra-U*.275,rb-U*.275,.26,"slate")
        for span:Vector2 in runs:
            var start:=ra.lerp(rb,span.x)
            var end:=ra.lerp(rb,span.y)
            var ln:=start.distance_to(end)
            _line(start+U*.12,end+U*.12,.17,trim)
            _line(start+U*.96,end+U*.96,.057,trim,true)
            _line(start+U*.92,end+U*.92,.024,glow,true)
            if i in [0,1,2,3,4,6,7] and ln>.12:
                _box((start+end)*.5+U*.52,Vector3(.023,.73,ln-.08),"frost" if i!=4 else "glass",slope_basis)
            var count:=maxi(1,roundi(bays*(span.y-span.x)))
            for j in range(count+1):
                var p:=start.lerp(end,float(j)/count)
                _line(p+U*.08,p+U*.945,.049,trim,true)
                if j>0:
                    var q:=start.lerp(end,float(j-1)/count)
                    _block_between(q,p,1.35,.14)
                    if i in [2,3,6]:
                        _line(p+U*.45,q+U*.45,.015,"rope",true)
                if j%3==1 and i!=7:
                    _line(p+U*.22,p+U*.72,.061,glow)
        _line(ra-cross*signum*.35+U*.009,rb-cross*signum*.35+U*.009,.03,glow)
        if i==0:
            # Folded paper skylight, perforated sides leave the sea in sight.
            for j in range(8):
                var p:=ra.lerp(rb,(j+.5)/8)
                var tip:=p+U*(4.45+.23*sin(j*.8))
                var middle:Vector3=tip-signum*cross*half+U*(.48+.25*cos(j*.8))
                _line(p,tip,.134,"chalk")
                _line(tip,middle,.142,"alabaster")
                _line(tip-U*.35,tip-U*1.3,.047,"sun")
                if j%2==0:
                    _box(p+U*2.19,Vector3(.10,3.62,.69),"alabaster",upright)
            _line(ra+U*4.09,rb+U*4.09,.055,"gold")
            _line(ra+U*4.23,rb+U*4.23,.26,"chalk")
        elif i==1:
            for j in range(10):
                var p:=ra.lerp(rb,(j+.5)/10)
                var q:=p+U*4.22
                _line(p,q,.091,"alabaster")
                _line(q,q-signum*cross*half+U*.42,.068,"ink")
                _line(q-signum*cross*.05,q-signum*cross*(.14+absf(cos(j*.68))*1.21)-U*.42,.034,"gold")
                _box(p+U*2.4,Vector3(.035,3.3,.36),"frost",upright)
        elif i==3:
            var a1:Vector3=ra-cross*signum*.33
            var b1:Vector3=rb-cross*signum*.33
            for span:Vector2 in runs:
                var aa:=a1.lerp(b1,span.x)
                var bb:=a1.lerp(b1,span.y)
                _brook(aa,bb,cross,glow)
            for j in range(7):
                var p:=ra.lerp(rb,(j+.5)/7)
                var bay_open:bool=signum>0. and p.x>HERB_BAY.position.x-.10 and p.x<HERB_BAY.end.x+.10
                if not bay_open:
                    _line(p-U*.25,p+U*3.15,.129,"bark")
                    _line(p+U*2.3,p+U*3.15-cross*signum*.77,.085,"timber")
                _line(p+U*3.12,p+U*3.12-cross*signum*half,.113,"timber3")
                if j%2==1 and not bay_open:
                    if absf(p.x+6.5)<2.64:
                        # Portal frame over the sea-level boardwalk. Transfer
                        # the upper load to either side, not through the visitor.
                        var headbeam:=Vector3(-6.5,p.y-.97,p.z)
                        _line(headbeam-Vector3.RIGHT*2.65,headbeam+Vector3.RIGHT*2.65,.36,"bark")
                        for edge:float in [-1.,1.]:
                            var foot:=headbeam+Vector3.RIGHT*2.54*edge
                            _line(foot,Vector3(foot.x,-.5,foot.z),.265,"bark",true)
                            _line(foot-U*1.8,headbeam+Vector3.RIGHT*1.16*edge,.18,"timber2")
                            _line(foot-U*.55,foot-U*.46,.312,"gold",true)
                        _line(p-U*.12,headbeam,.31,"bark",true)
                        _line(headbeam-U*.194-Vector3.RIGHT*1.55,headbeam-U*.194+Vector3.RIGHT*1.55,.035,"warm")
                    else:_line(p-U*.12,Vector3(p.x,-.5,p.z),.24,"bark",true)
                    var pendant:Vector3=p+U*2.47-cross*signum*.67
                    _line(pendant,pendant+U*.61,.021,"bark")
                    _line(pendant-U*.20,pendant+U*.13,.145,"warm",true)
                    _line(pendant+U*.13,pendant+U*.17,.23,"gold",true)
                if int(signum)+j%3==0 and not bay_open:
                    _herbs(p+U*.88+.21*cross*signum,j)
            for j in range(38):
                var p:=ra.lerp(rb,(j+.5)/38)
                _box(p+U*3.23-cross*signum*half*.5,Vector3(half+.05,.05,.125),"timber2",upright)
        elif i==4:
            for j in range(4):
                var p:=ra.lerp(rb,(j+.5)/4)
                _box(p+U*.48,Vector3(.31,.92,d/4-.04),"stone",slope_basis)
                _box(p+U*.52-cross*signum*.162,Vector3(.02,.087,d/4-.23),"ice",slope_basis)
            _line(ra+U*1.01,rb+U*1.01,.07,"gold",true)
        elif i==5:
            # The archive authors this dark-room's curtains and star cards
            # in its own scene; these edge beams are outside its envelope.
            _line(ra-U*.44,rb-U*.44,.18,"night")
        elif i==6:
            for j in range(7):
                var p:=ra.lerp(rb,(j+.5)/7)
                var fold:float=maxf(0.,1.-j/4.5)
                _line(p,p+U*(1.26+3.09*fold),.12,"slate",true)
                if fold>0.:
                    _box(p+U*2.18,Vector3(.13,4.39,d/7+.08),"night",slope_basis)
                    _line(p+U*(3.5+fold*.6),p+U*(3.5+fold*.6)-signum*cross*half,.108,"slate")
                else:
                    _line(p+U*.96,p+U*1.32,.14,"warm",true)
                    _line(p+U*1.33,p+U*1.37,.18,"gold",true)
            for j in range(4):
                var p:=ra.lerp(rb,(j+.5)/4)
                _line(p+U*1.05,Vector3(p.x,-.6,p.z),.24,"bark",true)
            _line(ra+U*3.34,ra.lerp(rb,.35)+U*3.34,.044,"gold")
        elif i==7:
            for j in range(8):
                var p:=ra.lerp(rb,(j+.5)/8)
                var ht:=.23+.7*(7.-j)/7.
                if signum<0. and p.x>EBB_BAY.position.x-.15 and p.x<EBB_BAY.end.x+.15:continue
                _line(p-U*.32,p+U*ht,.15,"alabaster")
                _line(p+U*(ht-.06),p+U*ht,.177,"warm")
        var signpoint:=a.lerp(b,.16) if signum==1. else a.lerp(b,.84)
        var sign_offset:=minf(1.705,half-.39) if i==5 else half-.39
        var pos:Vector3=signpoint+cross*sign_offset*signum+U*1.39
        var outward:Vector3=-flat*signum
        var room:int=i+2 if signum==1. else i+1
        var back:=Basis(U,atan2(outward.x,outward.z))
        _box(pos,Vector3(1.20,.51,.048),"sign",back)
        _box(pos+U*.232,Vector3(1.20,.014,.055),"sign_gold",back)
        _line(pos-U*.23,pos-U*1.45,.07,"slate",true)
        _caption(pos+outward*.031+U*.089,outward,"%02d" % room,.092,Color(SIGNAGE.GOLD),null,1.00)
        _caption(pos+outward*.031-U*.082,outward,host.ROOMS[room-1],.135,Color(SIGNAGE.LIGHT),null,1.00)
        # Both faces of the freestanding guide must remain useful when the
        # visitor walks uphill, and when viewed from the bridge itself.
        var other:int=i+1 if signum==1. else i+2
        _caption(pos-outward*.031+U*.089,-outward,"%02d" % other,.092,Color(SIGNAGE.GOLD),null,1.00)
        _caption(pos-outward*.031-U*.082,-outward,host.ROOMS[other-1],.135,Color(SIGNAGE.LIGHT),null,1.00)
    if i in [0,2,3,4,6,7]:
        var eye:=center-cross*.68+U*1.53
        host.spot(i+1,rec[3],eye,b+flat*2.48+U*1.42)
    if i==3:
        var q:=center-ax+cross*.33-U*.215
        host.item(4,q+U*.68,"循水而下","从这里沿木廊往下走，会经过晒叶子的木架，走到艾拉写字的房间。",{"radius":4.85,"eye":center+cross*.34+U*1.24,"focus":q+U*.62})
    if i==7:
        host.item(8,center+ax+U*.90,"退潮刻度","坡边的灯柱越来越矮。跟着灯往低处走，就到了看海的长椅。",{"radius":4.2,"eye":center+U*1.22,"focus":b+flat*1.4+U*.67})

func _brook(a:Vector3,b:Vector3,cross:Vector3,glow:="ice") -> void:
    var span:=a.distance_to(b)
    if span<.07:return
    var tangent:=(b-a).normalized()
    var up:=tangent.cross(cross).normalized()
    if up.dot(U)<0.:up=-up
    var frame:=Basis(U.cross(tangent).normalized(),up,tangent)
    _line(a+U*.24,b+U*.24,.30,"bark")
    _box((a+b)*.5+U*.405,Vector3(.256,.059,span-.012),"eau",frame)
    for off:float in [-.168,.168]:
        _line(a+U*.398+cross*off,b+U*.398+cross*off,.093,"timber2")
    var bays:=maxi(1,ceili(span/1.84))
    for k in bays:
        _block_between(a.lerp(b,float(k)/bays),a.lerp(b,float(k+1)/bays),.49,.44)
    var marks:=ceili(span/.472)
    for j in marks:
        var q:=a.lerp(b,(j+.40)/marks)+U*.437+cross*.059*sin(j*4.5)
        _line(q,q+tangent*(.049+.072*absf(sin(j*1.39))),.011,glow)

func _edge_point(i:int,x:float,z:float) -> Vector3:
    var a:Vector3=LINKS[i][0]
    var b:Vector3=LINKS[i][1]
    return Vector3(x,lerpf(a.y,b.y,(x-a.x)/(b.x-a.x)),z)

func _shelf(i:int, rect:Rect2, wood:bool) -> void:
    var o:=rect.position
    var e:=rect.end
    var a:=_edge_point(i,o.x,o.y)
    var b:=_edge_point(i,e.x,o.y)
    var c:=_edge_point(i,e.x,e.y)
    var d:=_edge_point(i,o.x,e.y)
    _surface(a,b,c,d)
    var tangent:=(b-a).normalized()
    var up:=Vector3.BACK.cross(tangent)
    var basis:=Basis(tangent,up,Vector3.BACK)
    var w:=a.distance_to(b)
    var deep:=e.y-o.y
    _box((a+c)*.5-up*.203,Vector3(w,.298,deep),"bark" if wood else "ink",basis)
    _box((a+c)*.5-up*.374,Vector3(w-.18,.112,deep-.11),"timber3" if wood else "blueprint",basis)
    # Thin board edges cast their own rhythm; the smooth collision slope
    # follows the solid board tops, not the decorative millimetre joints.
    var count:=ceili(deep/(.285 if wood else .48))
    for k in count:
        var first:=a.lerp(d,(k+.5)/count)
        var last:=b.lerp(c,(k+.5)/count)
        var mat:String=["timber","timber2","timber","timber3","timber2"][k%5] if wood else ["chalk","alabaster","chalk","chalk"][k%4]
        _box((first+last)*.5-up*.038,Vector3(w,.076,deep/count-.008),mat,basis)
        for side:Vector3 in [first+tangent*.125,last-tangent*.125]:
            _ell(side+U*.002,Vector3(.031,.007,.031),"bark" if wood else "gold",basis)
    for edge:Array in [[a,d],[b,c],[d,c]]:
        var p:Vector3=edge[0]
        var q:Vector3=edge[1]
        _line(p-U*.13,q-U*.13,.147,"bark" if wood else "slate")
        _line(p+U*.019,q+U*.019,.026,"gold")
    for x in [o.x+.21,e.x-.21]:
        for z in [o.y+.5,e.y-.23]:
            var f:=_edge_point(i,x,z)
            var foot:=Vector3(f.x,-.48 if wood else -1.18,f.z)
            _line(foot,f-U*.35,.215 if wood else .285,"bark" if wood else "blueprint",true)
            _line(f-U*.47,f-U*.39,.278 if wood else .347,"gold",true)
            var mid:=(e.x+o.x)*.5
            var support:=_edge_point(i,lerpf(x,mid,.44),z)
            _line(f-U*(1.65 if wood else .77),support-U*.341,.128,"timber3" if wood else "slate")

func _herb_bay() -> void:
    _shelf(3,HERB_BAY,true)
    var r:=HERB_BAY
    var nw:=_edge_point(3,r.position.x,r.position.y)
    var ne:=_edge_point(3,r.end.x,r.position.y)
    var sw:=_edge_point(3,r.position.x,r.end.y)
    var se:=_edge_point(3,r.end.x,r.end.y)
    _fence(nw,sw,"bark")
    _fence(ne,se,"bark")
    _fence(sw,se,"bark")
    # The previous +Z channeled water bends OUTSIDE the two entrances. The
    # junction remains fully walkable and the source/exit share the old rill.
    var left:=nw-Vector3.BACK*.33
    var right:=ne-Vector3.BACK*.33
    var left2:=sw+Vector3.BACK*.241+Vector3.LEFT*.105
    var right2:=se+Vector3.BACK*.241+Vector3.RIGHT*.105
    _brook(left-Vector3.RIGHT*.13,left2,Vector3.RIGHT,"ice")
    _brook(left2,right2,Vector3.BACK,"ice")
    _brook(right2,right+Vector3.RIGHT*.13,Vector3.RIGHT,"ice")
    var beam:=se+Vector3.RIGHT*.035-Vector3.BACK*.273
    for turn:float in [.0,.85]:
        var p:=beam-Vector3.RIGHT*(5.64*turn)
        _line(p-U*.22,p+U*2.55,.122,"bark")
        _block_between(p-Vector3.RIGHT*.056,p+Vector3.RIGHT*.056,2.61,.14)
        _line(p+U*2.61,p-Vector3.BACK*1.32+U*2.82,.083,"timber2")
        _line(p+U*2.59,p-Vector3.BACK*1.31+U*2.80,.032,"warm")
    for i in 6:
        var pos:=_edge_point(3,lerpf(r.position.x+.41,r.end.x-.41,float(i)/5.),r.position.y+.117)
        _line(pos+Vector3.FORWARD*.068+U*.012,pos+Vector3.BACK*.068+U*.012,.019,"gold")
    var p:=_edge_point(3,-12.3,26.91)
    host.spot(4,"沿水到配茶台",p+U*1.51,Vector3(-12.3,12.336,30.11))

func _sound_baffle(a:Vector3,b:Vector3,h0:float,h1:float) -> void:
    var d:=(b-a)*Vector3(1,0,1)
    var length:=d.length()
    var side:=d.normalized()
    var norm:=U.cross(side)
    var frame:=Basis(side,U,side.cross(U))
    var n:=ceili(length/.147)
    # Layered, materially opaque planks, felt-shadow strips and a bronze cap.
    # The two faces are not painted signage or a screen covering the ocean.
    for k in n:
        var t:float=(k+.5)/n
        var p:=a.lerp(b,t)
        var h:=lerpf(h0,h1,t)
        _box(p+U*(h*.5),Vector3(length/n+.008,h,.166),"blueprint",frame)
        _box(p+U*(h*.5)+norm*.095,Vector3(length/n*.73,h-.161,.059),"timber3" if k%3 else "bark",frame)
        _box(p+U*(h*.5)-norm*.098,Vector3(length/n*.52,h-.204,.066),"slate",frame)
        if k%6==2:
            _line(p+U*.193+norm*.128,p+U*minf(.77,h-.14)+norm*.128,.018,"gold")
    _line(a+U*h0,b+U*h1,.101,"bark")
    _line(a+U*(h0+.046),b+U*(h1+.046),.028,"gold")
    _line(a+U*.125,b+U*.125,.113,"ink")
    for k in 3:
        var p:=a.lerp(b,k/3.)
        var q:=a.lerp(b,(k+1.)/3.)
        _block_between(p,q,maxf(lerpf(h0,h1,k/3.),lerpf(h0,h1,(k+1.)/3.)),.317)

func _ebb_bay() -> void:
    _shelf(7,EBB_BAY,false)
    var r:=EBB_BAY
    var a:=_edge_point(7,r.position.x,r.position.y)
    var b:=_edge_point(7,r.end.x,r.position.y)
    var c:=_edge_point(7,r.end.x,r.end.y)
    var d:=_edge_point(7,r.position.x,r.end.y)
    _fence(a,d,"slate")
    _fence(b,c,"slate")
    _fence(d,c,"slate")
    _sound_baffle(a+Vector3.BACK*.12,d-Vector3.BACK*.80,2.52,1.55)
    _sound_baffle(_edge_point(7,25.69,89.45),_edge_point(7,25.69,91.29),2.37,1.96)
    _sound_baffle(b+Vector3.BACK*.14,c-Vector3.BACK*2.10,1.82,1.18)
    # Bench back to the baffle, sea in front; no plaques or new keepsakes here.
    var m:=_edge_point(7,25.62,91.72)
    var span:=2.06
    for k in 4:
        _box(m+U*.435+Vector3.BACK*(k-1.5)*.113,Vector3(span,.046,.103),"timber2" if k%3 else "timber")
    for xmm:float in [-.80,.80]:
        var st:=m+Vector3.RIGHT*xmm
        var ground:=_edge_point(7,st.x,st.z)
        for z:float in [-.163,.163]:
            var shift:=Vector3.BACK*z
            _line(ground+shift,st+shift+U*.417,.068,"blueprint")
        _line(st+U*.401+Vector3.FORWARD*.193,st+U*.401+Vector3.BACK*.193,.073,"slate")
    host.solid(m+U*.165,Vector3(2.10,.59,.463))
    var eyep:=m+Vector3(0,1.085,.18)
    var aim:=Vector3(42.44,1.28,155.06)
    var seat_angle:=52.
    host.item(8,m+U*.49,"退潮停步","坐下来。脚下仍是同一片海，背后的声音已变得很远。",{"eye":eyep,"focus":aim,"fov":seat_angle,"type":"seat","radius":2.22,"coast_listener":eyep})
    host.spot(8,"退潮停步 · 椅上视角",eyep,aim,seat_angle)
    host.spot(8,"一线潮声",m+Vector3(-.86,1.56,1.09),Vector3(62.8,1.13,164.5))
    host.spot(8,"回望潮汐坡",_edge_point(7,28.15,92.62)+U*1.54,Vector3(4.66,3.12,86.96))
    for k in 5:
        var q:=_edge_point(7,23.52+.278*k,89.52+.642*k)
        var t:=_edge_point(7,26.74+.219*k,92.02-.617*k)
        _line(q+U*.012,q+U*.012+Vector3.RIGHT*.099,.025,"warm" if k<2 else "gold")
        _line(t+U*.012,t+U*.012+Vector3.RIGHT*.115,.018,"guide" if k<2 else "gold")

func _thresholds() -> void:
    # 01→02: the paper vault takes the geometry of a file folder; each
    # paper-white low wing is visibly separate from the existing ribs.
    for j in 7:
        var c:=Vector3(14.15+j*2.18,22.295,0)
        for s:float in [-1.,1.]:
            var a:=c+Vector3(-.115,.19,s*2.63)
            var b:=c+Vector3(0,.668,s*.196)
            _line(a,b,.064,"rim")
            _line(a+Vector3.RIGHT*.216,b+Vector3.RIGHT*.133,.032,"blueprint")
            _line(a+U*.015,b+U*.014,.014,"guide")
            var q:=Vector3(c.x,18.009,s*(1.88-.036*j))
            _box(q,Vector3(.041,.012,.414+.046*j),"gold")
            _box(q+Vector3.RIGHT*.051,Vector3(.012,.012,.262+.03*j),"ink")
    host.spot(2,"折页下的光",Vector3(16.21,19.54,-.71),Vector3(30.29,19.54,.38),43.)
    # 02→03: alternating highlights firm up into seams and cloth folds.
    # All folds are beyond the rail. The playable width and slope stay exact.
    for j in 11:
        var t:float=(j+.5)/11.
        var a:=Vector3(39,18.-2.5*t,8.+7.*t)
        for s:float in [-1.,1.]:
            var out:=Vector3.RIGHT*s
            var p:=a+out*(2.696+.048*sin(j))
            _box(p+U*1.875,Vector3(.032,1.342,.310),"silk" if j%3 else "rose",Basis(U,-s*(.20+.18*sin(j*.371))))
            _line(p+U*1.209,p+U*2.57,.036,"copper")
            _line(p+U*2.55,p+U*2.613,.047,"guide",true)
            _box(a+out*2.798+U*.535,Vector3(.17,1.07,.038),"rim")
            var tick:=a+out*(1.81+.237*absf(sin(j*1.27)))+U*.011
            _line(tick-Vector3.BACK*.039-out*.064,tick+Vector3.BACK*.039+out*.064,.014,"gold")
    host.spot(3,"走入衣料的折线",Vector3(39.7,18.43,11.33),Vector3(38.82,17.29,17.34),48.)
    # 03→04: greenhouse colors physically reach the last tension tower; a
    # low planter reads through the handrail and leaves the cross section open.
    for side:float in [1.]:
        var row:=Vector3(17.02,13.021,24.+side*2.74)
        _box(row+U*.043,Vector3(3.56,.276,.64),"teal")
        _box(row+U*.186,Vector3(3.47,.024,.55),"bark")
        _box(row+U*.201,Vector3(3.65,.039,.673),"gold")
        _box(row-U*.273,Vector3(3.81,.143,.512),"blueprint")
        for j in 8:
            _herbs(row+U*.291+Vector3((j-3.5)*.421,0,.077*cos(j*3.3)),j+int(side*5.))
        for j:float in [-1.2,1.2]:
            var p:=row+Vector3.RIGHT*j-U*.065
            _line(p+Vector3.BACK*.41*side,p-Vector3.BACK*.57*side-U*.51,.097,"teal")
    host.spot(4,"玻璃反光之前",Vector3(16.52,14.45,24.86),Vector3(7.85,14.37,23.91),46.)
    # 05→06: split the stone skin along the slope's actual bedding rather
    # than placing a freestanding block in every location in the corridor.
    for s:float in [-1.,1.]:
        for j in 9:
            var f:float=(j+.5)/9.
            var floor:=Vector3(-29.+s*2.936,10.5-2.25*f,32.+6.*f)
            var ht:=.78+.55*sin(.1+j*.37)
            _box(floor+Vector3.RIGHT*s*.22+U*(ht*.48),Vector3(.452,ht,.61),"stain",Basis(U,s*.036*sin(j)))
            _box(floor-Vector3.RIGHT*s*.03+U*(ht*.57),Vector3(.056,.094,.645),"chalk",Basis(U,s*.049*sin(j)))
            _box(floor-Vector3.RIGHT*s*.041+U*(ht*.907),Vector3(.038,.051,.603),"blueprint")
            if j%3==1:
                _herbs(floor+Vector3.RIGHT*s*.333+U*(ht*.91),j+10)
    host.spot(6,"山壁第一道刻痕",Vector3(-28.72,11.19,34.44),Vector3(-29.14,9.81,40.7),47.)
    # 07→08: a curved pocket opens first below your line of sight, leaving
    # the wheel intact beyond it. Seaward phase retains original deck and rail.
    for j in 9:
        var t:float=(j+.5)/9.
        var c:=Vector3(-21.+12.*t,5.5-3.5*t,87.)
        for side:float in [-1.,1.]:
            var p:=c+Vector3.BACK*side*(2.87+.075*sin(j*.34))
            var h:=lerpf(4.12,1.02,smoothstep(.22,.86,t))
            _line(p+U*.154,p+U*h,.073,"blueprint")
            _line(p+U*.159,p+U*h,.021,"gold" if j%3==1 else "slate")
            var e:=p+U*h
            _line(e,e+Vector3.FORWARD*side*.20+U*.028,.071,"chalk" if t>.67 else "ink")
    host.spot(7,"海风先到",Vector3(-17.86,6.13,86.84),Vector3(-.28,16.52,71.1),48.)
    host.spot(8,"走出海风帘",Vector3(-11.63,4.21,87.21),Vector3(0,17.94,70.),49.)

func _herbs(p:Vector3,k:int) -> void:
    _line(p-U*.13,p+U*.07,.26,"timber3",true)
    _line(p+U*.06,p+U*.11,.31,"timber2",true)
    for j in 7:
        var phi:float=k+j*2.4
        var stem:=Vector3(cos(phi),0,sin(phi))
        var tip:=p+stem*(.055+.08*absf(cos(j)))+U*(.18+.22*absf(sin(phi)))
        _line(p+U*.1,tip,.01,"fern",true)
        for l in 3:
            var q:=p.lerp(tip,.48+l*.20)
            var unit:=stem.rotated(U,2.55*l)
            _ell(q+unit*.036,Vector3(.045,.025,.105),"leaf2" if l==2 else "leaf",Basis(U,atan2(unit.x,unit.z))*Basis(Vector3.RIGHT,-.35))

func _walk_mesh(cx:float,cz:float,y:float,w:float,d:float,wood:=false) -> void:
    var base:=Vector3(cx,y,cz)
    host.solid(base-U*.13,Vector3(w,.26,d))
    _box(base-U*.17,Vector3(w,.22,d),"slate")
    var n:=ceili(d/(.375 if wood else .94))
    for j in n:
        var pt:=base+Vector3(0,-.036,d*((j+.5)/n-.5))
        var mat:String=["timber","timber2","timber3","timber"][j%4] if wood else "chalk"
        _box(pt,Vector3(w,.071,d/n-.012),mat)

func _fence(p:Vector3,q:Vector3,finish:="ink") -> void:
    _block_between(p,q,1.35,.14)
    var n:=ceili(p.distance_to(q)/1.9)
    _line(p+U*.95,q+U*.95,.049,"gold",true)
    _line(p+U*.07,q+U*.07,.12,finish)
    _line(p+U*.16,q+U*.16,.017,"ice")
    _line(p+U*.52,q+U*.52,.021,"rail",true)
    for k in range(n+1):
        var pt:=p.lerp(q,float(k)/n)
        _line(pt,pt+U*.96,.045,finish)

func _lift() -> void:
    # Three true landings opening in two different directions. Booth, shafts,
    # portal markers, access collision and movement all use the same coordinates.
    for x in [-2.04,2.04]:
        for z in [-2.04,2.04]:
            var r:Vector3=LIFT+Vector3(x,0,z)
            _line(r-U*.67,r+U*22.27,.18,"slate")
            _line(r+Vector3(x*.048,.04,z*.048),r+Vector3(x*.048,22.18,z*.048),.051,"gold")
            _line(r+Vector3(x*.024,1.8,z*.045),r+Vector3(x*.024,21.65,z*.045),.028,"ice")
    for i in [2.,5.5,9.,12.5,15.25,18.,21.68]:
        for j in 4:
            var u:=Vector3.RIGHT.rotated(U,j*PI*.5)
            var a:Vector3=LIFT+u*2.05+U*i
            var diff:=u.rotated(U,PI*.5)*2.06
            _line(a-diff,a+diff,.136,"slate")
            if i in [2.,12.5,18.]:
                _line(a+U*.17-diff,a+U*.17+diff,.042,"gold")
    _box(LIFT+U*22.02,Vector3(4.43,.32,4.43),"alabaster")
    _box(LIFT+U*21.78,Vector3(4.17,.08,4.17),"gold")
    for k in 3:
        var stop:Dictionary=STOPS[k]
        var face:=Vector3.FORWARD if k==0 else Vector3.RIGHT
        var right:=U.cross(face)
        var panel:Vector3=stop.aim
        var frame:=Basis(right,U,face)
        _block_between(panel-U*1.37-right*2.07,panel-U*1.37+right*2.07,2.3,.09)
        _box(panel-U*1.01,Vector3(3.88,.69,.036),"frost",frame)
        _box(panel+U*1.49,Vector3(4.11,.57,.15),"sign",frame)
        _caption(panel+U*1.49+face*.084,face,"崖壁升降梯",.176,Color(SIGNAGE.LIGHT),null,3.65)
        var signbase:=panel+right*1.32+face*.125
        _box(signbase,Vector3(.63,.92,.16),"sign",frame)
        _box(signbase+U*.355,Vector3(.49,.015,.18),"sign_gold",frame)
        _caption(signbase+face*.094+U*.13,face,"%02d" % stop.room,.21,Color(SIGNAGE.GOLD),null,.51)
        _caption(signbase+face*.094-U*.22,face,"Q  乘梯",.093,Color(SIGNAGE.LIGHT),null,.51)
        host.item(stop.room,panel,"玻璃升降梯","按 Q 叫梯，再选停靠点。升降梯停靠崖顶、温室露台和海边栈道。",{"lift":k,"radius":4.75})
        host.item(stop.room,signbase+face*.105,"玻璃升降梯","按 Q 叫梯，再选停靠点。升降梯停靠崖顶、温室露台和海边栈道。",{"lift":k,"radius":4.75})
    _walk_mesh(-9.75,8.625,18,4.2,1.25)
    for x in [-11.82,-7.68]:
        _fence(Vector3(x,18,8),Vector3(x,18,9.22))
    _walk_mesh(-2.97,11.25,12.5,9.44,3.5)
    _walk_mesh(0,14.5,12.5,3.50,3)
    _fence(Vector3(-7.68,12.5,9.5),Vector3(1.75,12.5,9.5))
    _fence(Vector3(-7.68,12.5,13),Vector3(-1.75,12.5,13))
    _fence(Vector3(-1.75,12.5,13),Vector3(-1.75,12.5,16))
    _fence(Vector3(1.75,12.5,9.5),Vector3(1.75,12.5,16))
    _walk_mesh(-6.50,11.25,2,4.50,3.50,true)
    _walk_mesh(-6.50,38.5,2,4.50,51,true)
    _fence(Vector3(-8.75,2,9.5),Vector3(-4.25,2,9.5))
    _fence(Vector3(-4.25,2,9.5),Vector3(-4.25,2,64))
    _fence(Vector3(-8.75,2,13.0),Vector3(-8.75,2,64))
    # Ground route framed by the underside of the greenhouse. Sequence of
    # five pairs of mooring lights rhythmically compresses towards the pier.
    for i in 14:
        for e in [-1.,1.]:
            var post:=Vector3(-6.5+e*2.21,2,13.75+i*3.71)
            _line(post-U*2.53,post+U*1.07,.22,"bark",true)
            _line(post+U*.91,post+U*1.23,.25,"gold",true)
            _line(post+U*1.2,post+U*(1.69 if i%3==0 else 1.34),.17,"sun",true)
            _line(post+U*.92,post+U*.97,.25,"rope",true)
            _line(post+U*.07+Vector3(0,0,-.42),post+U*.07+Vector3(0,0,.42),.02,"warm")
        if i in [1,4,7,10]:
            var arch:=Vector3(-6.5,2,13.75+i*3.71)
            for s in [-1.,1.]:
                var foot:Vector3=arch+Vector3(s*2.18,0,0)
                _line(foot,foot+U*3.91,.14,"slate")
                _line(foot+U*3.94,arch+U*4.75,.15,"slate")
                _line(foot+U*3.86,arch+U*4.67,.031,"sun")
            var panel:=arch+U*3.48
            _box(panel,Vector3(3.47,.57,.105),"sign")
            _caption(panel+Vector3.BACK*.058,Vector3.BACK,"崖壁升降梯",.176,Color(SIGNAGE.LIGHT),null,3.)
            _caption(panel+Vector3.FORWARD*.058,Vector3.FORWARD,"08  黄昏游园",.176,Color(SIGNAGE.GOLD),null,3.)
    # A high-frequency inlay along the water route. It diverts the eye not
    # the body: there are no compulsory camera movements on the promenade.
    for z in [19.,30.,41.,52.,60.]:
        for j in 5:
            _box(Vector3(-6.5-.10*j,2.012,z+.11*j),Vector3(.094,.017,.066),"sun")
            _box(Vector3(-6.5+.10*j,2.012,z+.11*j),Vector3(.094,.017,.066),"sun")
    cage=Node3D.new()
    cage.name="GlassCar"
    add_child(cage)
    for signum in [-1.,1.]:
        _car(Vector3(signum*1.80,1.51,0),Vector3(.022,2.90,3.58),"frost")
        _car(Vector3(0,1.51,signum*1.80),Vector3(3.58,2.90,.022),"frost")
        _car(Vector3(signum*1.78,.89,0),Vector3(.07,.075,3.57),"gold")
        _car(Vector3(0,.89,signum*1.78),Vector3(3.58,.075,.07),"gold")
        for other in [-1.,1.]:
            _car(Vector3(signum*1.78,1.52,other*1.78),Vector3(.08,3,.08),"slate")
    _car(-U*.09,Vector3(3.74,.18,3.74),"chalk")
    _car(U*2.94,Vector3(3.64,.09,3.64),"ivory")
    _car(U*3.04,Vector3(3.74,.15,3.74),"slate")
    for j in 3:
        _car(Vector3((j-1)*1.03,2.87,0),Vector3(.12,.035,3.52),"sun")
    set_car_y(18.)

func _car(p:Vector3,s:Vector3,m:String) -> void:
    var part:=MeshInstance3D.new()
    part.mesh=_boxmesh
    part.material_override=palette[m]
    part.position=p
    part.scale=s
    cage.add_child(part)

func set_car_y(y:float) -> void:
    cage.position=LIFT+U*y

func locate(p:Vector3, old:int) -> int:
    if preload("res://paper_gallery.gd").contains(p):return 10
    if p.y>8. and p.y<16. and HERB_BAY.grow(.12).has_point(Vector2(p.x,p.z)):return 4
    # Keep room identity stable while walking the acoustically quiet alcove.
    # This avoids light, score and labels flickering as one crosses its rim.
    if p.y>-.2 and p.y<4.:
        if EBB_BAY.grow(.10).has_point(Vector2(p.x,p.z)):return 8
        if p.x>20. and p.x<31. and absf(p.z-87.)<2.46:return 8
    if p.y>21. and p.z< -12.2 and absf(p.x)<1.85:return 1
    if p.y<6.5 and p.z<64.15 and p.z>8.55 and p.x< -3.6 and p.x> -11.92:return 8
    if p.y<16. and p.z>8.4 and p.z<16.1 and p.x> -12 and p.x<2.1:return 4
    for k in ROOMS:
        var d:Array=ROOMS[k]
        var q:Vector3=p-d[0]
        if absf(q.x)<=d[1]*.5 and absf(q.z)<=d[2]*.5 and q.y> -1.05:return k
    for i in LINKS.size():
        var d:Array=LINKS[i]
        var a:Vector3=d[0]
        var b:Vector3=d[1]
        var t:=clampf((p-a).dot(b-a)/(b-a).length_squared(),0.,1.)
        var e:=a.lerp(b,t)
        if (p-e).length_squared()<16.:
            if old==i+1 and t<.61:return old
            if old==i+2 and t>.39:return old
            return i+1 if t<.5 else i+2
    return old

func medium(p:Vector3) -> String:
    if p.y>8. and p.y<16. and HERB_BAY.grow(.12).has_point(Vector2(p.x,p.z)):return "wood"
    if p.z>13. and p.z<95. and p.x> -9. and p.x<20. and p.y<4.:return "pier"
    if p.z>21.35 and p.z<26.7 and p.x< -2.4 and p.x> -20.65:return "wood"
    if p.z>16. and p.z<32. and p.x< -20.:return "wood"
    if p.z>=75. and p.x>20.:return "tide"
    return "stone"

func walk_route(custom:Dictionary) -> Array[Vector3]:
    var path:Array[Vector3]=[]
    for j in range(1,13):path.append(_arc_pos(j/12.,10.))
    for index in LINKS.size():
        var d:Array=LINKS[index]
        path.append(d[0])
        if index==2:
            for xz:Vector2 in preload("res://paper_gallery.gd").WALK_XZ:
                var y:float=preload("res://paper_gallery.gd").route_floor(xz.x,xz.y)
                path.append(Vector3(xz.x,y,xz.y))
        path.append(d[1])
        var current:int=index+2
        if custom.has(current) and not custom[current].is_empty():
            for pt in custom[current]:path.append(pt)
        elif current==9: path.append(Vector3(40.8,.15,87))
        elif current!=8:path.append(ROOMS[current][0])
    return path


func _foyer() -> void:
    # The first threshold can be revisited. This narrow passage exists in
    # the same world as the lower plateau and presents a second angle on
    # the dial. The light strips lead to the left along the summit.
    var c:=Vector3(0,22.25,-15.69)
    var lo:=-19.11
    var hi:=-12.30
    var depth:=hi-lo
    c.z=(lo+hi)*.5
    _box(c-U*.148,Vector3(3.18,.296,depth),"night")
    _box(c+U*2.782,Vector3(3.39,.204,depth+.03),"night")
    host.solid(c-U*.148,Vector3(3.18,.296,depth))
    host.solid(c+U*2.782,Vector3(3.39,.204,depth+.03))
    var rear:=Vector3(0,23.58,lo)
    _box(rear,Vector3(3.42,2.86,.25),"ink")
    host.solid(rear,Vector3(3.42,2.86,.25))
    _box(rear+Vector3.BACK*.135,Vector3(2.92,2.5,.035),"night")
    _caption(rear+Vector3(0,.21,.161),Vector3.BACK,"I    S    L    A",.248)
    _caption(rear+Vector3(0,-.21,.161),Vector3.BACK,"8    1    9    2    0",.113,Color("#efd096"))
    for j in 13:
        var x:float=(j-6)*.161
        var p:=rear+Vector3(x,-.69,.165)
        _line(p,p+U*(.079 if j%3 else .156),.013,"warm")
    for s:float in [-1.,1.]:
        var side:=c+Vector3.RIGHT*s*1.676
        _box(side+U*1.352,Vector3(.181,2.78,depth+.04),"ink")
        host.solid(side+U*1.352,Vector3(.181,2.78,depth+.04))
        for j in range(17):
            var p:=Vector3(s*1.54,22.258,lerpf(lo+.16,hi-.08,float(j)/16.))
            _box(p+U*1.316,Vector3(.05,2.62,.203),"night")
            _box(p+U*.08,Vector3(.061,.095,.16),"gold")
            if j%4==0:
                _line(p,p+U*.74,.037,"guide")
                _line(p+U*2.61,p+U*1.95,.016,"warm")
        _box(c+Vector3(1.27*s,.007,0),Vector3(.027,.01,depth),"sun")
        _box(c+Vector3(1.465*s,2.62,0),Vector3(.047,.036,depth),"warm")
        _box(c+Vector3(.96*s,2.651,0),Vector3(.012,.021,depth),"gold")
    # The flared doorway opens onto both the level west apron and the
    # descending first chord. A tiny triangular fillet closes the inside corner.
    var ext:=SurfaceTool.new()
    ext.begin(Mesh.PRIMITIVE_TRIANGLES)
    for j in range(4):
        var b:=_arc_pos(j/48.,12.3)
        var d:=_arc_pos((j+1)/48.,12.3)
        var a:=Vector3(b.x,22.25,-12.57)
        var e:=Vector3(d.x,22.25,-12.57)
        _surface(a,b,d,e)
        for pt in [a,d,b,d,a,e]:
            ext.set_normal(U)
            ext.add_vertex(pt+U*.005)
    var mesh:=MeshInstance3D.new()
    mesh.mesh=ext.commit()
    mesh.name="VestibuleThreshold"
    var mat:StandardMaterial3D=palette.slate.duplicate()
    mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    mesh.material_override=mat
    add_child(mesh)
    var z0:=-12.22
    for k in 4:
        var mid:=Vector3(.36+.37*k,22.267-.077*k,z0+.167*k)
        _line(mid+Vector3(-.045,0,-.088),mid+Vector3(.05,0,0),.018,"warm")
        _line(mid+Vector3(-.045,0,.088),mid+Vector3(.05,0,0),.018,"warm")
    host.spot(1,"序厅 · 第一束光",Vector3(0,23.81,-16.42),Vector3(0,23.21,0))


func _outer_facades()->void:
    # This is the opposite face of the exhibition: the visitor sees the
    # envelope most clearly on the way up the wheel. Every roof is authored
    # to a different section; no projected scenery or duplicate shore.
    var trim:Dictionary={2:"blueprint",3:"copper",5:"timber3",6:"ink",7:"night"}
    var crest:Dictionary={2:"rim",3:"rose",5:"honey",6:"tan",7:"silver"}
    for r:int in [2,3,5,6,7]:
        var page:Array=ROOMS[r]
        var c:Vector3=page[0]
        var x:float=page[1]*.5
        var z:float=page[2]*.5
        var h:float={2:5.59,3:5.59,5:5.04,6:5.62,7:6.47}[r]
        var roof:Vector3=c+U*h
        var accent:String=crest[r]
        var skin:String=trim[r]
        for side:float in [-1.,1.]:
            for row in [[-.315,.41,skin],[.145,.13,accent],[h-.175,.24,skin],[h+.065,.205,accent],[h+.24,.122,skin]]:
                var y:float=row[0]
                var above:bool=y>1.0
                if y>0. and not above:continue
                var col:String=row[2]
                var t:float=row[1]
                _box(c+Vector3(side*(x+.13),y,0),Vector3(.275,t,z*2.+.38),col)
                _box(c+Vector3(0,y,side*(z+.13)),Vector3(x*2.+.55,t,.275),col)
            var dims:Array=[[Vector3(side*x,0,0),Vector3.RIGHT*side,z],[Vector3(0,0,side*z),Vector3.BACK*side,x]]
            for shape in dims:
                var mid:Vector3=c+shape[0]
                var out:Vector3=shape[1]
                var cross:Vector3=out.cross(U)
                var half:float=shape[2]
                var alongx:bool=absf(out.x)>.5
                # Hollow glass returns, doors and the arcades are intentionally
                # left open. Sills never cross the walked doorway.
                var glazed:bool=(r==3 and out.x<-.5) or (r==5 and out.x>.5) or (r==6 and out.x>.5)
                var doorway:bool=(r==2 and (out.x<-.5 or out.z>.5)) or (r==3 and (out.x<-.5 or out.z<-.5)) or (r==5 and (out.x>.5 or out.z>.5)) or (r==6 and absf(out.z)>.5) or (r==7 and (out.x>.5 or out.z<-.5))
                var face:=Basis(-cross,U,out)
                if not glazed:
                    for edge:float in [-1.,1.]:
                        var keep:=2.925 if doorway else 0.0
                        var center:Vector3=mid+cross*edge*(half+keep)*.5+out*.148
                        var span:float=half-keep
                        var width:float=span-.13
                        _box(center+U*(h*.48),Vector3(width,h*.91,.08),skin,face)
                        _box(center+U*.29+out*.069,Vector3(width,.31,.14),accent,face)
                        _box(center+U*.74+out*.094,Vector3(width,.087,.098),skin,face)
                        _box(center+U*(h-.47)+out*.125,Vector3(width,.034,.088),"sun" if r!=7 else "blue",face)
                        # Fixed louvers vary with orientation; like a file fan,
                        # folded skirt, wooden shutters or the studio blackout.
                        var pitch:float={2:.615,3:.383,5:1.106,6:.87,7:.91}[r]
                        var cnt:=maxi(1,roundi(width/pitch))
                        for j in cnt:
                            var dx:float=(float(j)+.5)/cnt-.5
                            var p:=center+cross*width*dx+out*.214
                            var col:String=accent
                            var tilt:=.214*sin(j*.392)
                            var dep:=.224
                            var w:=.084
                            if r==2:
                                tilt=.32
                                dep=.368
                                col="chalk" if j%4==0 else "blueprint2"
                            elif r==3:
                                tilt=.218*edge
                                dep=.225+.146*absf(sin(j*.466))
                                col="rose" if j%3 else "silk"
                                w=.134
                            elif r==5:
                                tilt=0.
                                col="timber"
                                w=.124
                            elif r==6:
                                tilt=.18
                                col="timber3"
                                dep=.32
                            elif r==7:
                                col="slat"
                                dep=.372
                                tilt=.17
                                w=.366
                            var upright:Basis=face*Basis(U,tilt)
                            _box(p+U*h*.53,Vector3(w,h-.97,dep),col,upright)
                            if r==7 and j%3==1:
                                var a:=p+U*(1.7+.97*sin(j*2.5))+out*.236
                                _ell(a,Vector3.ONE*.075,"blue")
                        if r==5:
                            for j in 12:
                                var y:=.59+(h-.97)*float(j)/12.
                                _box(center+U*y+out*.086,Vector3(width,.236,.069),"honey" if j%3 else "timber2",face)
                        if r==7:
                            for j in 3:
                                var s:=center+U*(1.5+.7*j)+out*.454
                                _line(s-cross*.68,s+cross*.68+U*(.145 if edge<0 else -.12),.017,"silver")
                var a:=mid+out*.29
                if doorway:
                    _box(a+U*(h-.503),Vector3(5.78,.40,.216),skin,face)
                    _box(a+U*(h-.756),Vector3(5.58,.036,.244),"warm" if r!=7 else "ice",face)
                    for s:float in [-1.,1.]:
                        _box(a+U*(h*.463)+cross*s*2.876,Vector3(.126,h*.93,.226),accent,face)
                if glazed:
                    if r==6:
                        for j in 9:
                            var p:=Vector3(c.x+x+.14,c.y,38.36+j*3.91)
                            _line(p-U*.12,p+U*(h+.25),.103,"timber3")
                            _line(p+U*(h-.6),p+Vector3(.89,h-.02,0),.093,"timber")
                            _line(p+U*.07,p-U*.68-Vector3.RIGHT*.75,.08,"gold")
                    else:
                        for s:float in [-1.,1.]:
                            for y in [h-.48,h-.69]:
                                _box(a+U*y+cross*(half*.5+1.52)*s,Vector3(half-3.,.056,.31),accent,face)
                            var q:=a+cross*s*(half-.29)
                            _line(q+U*.09,q+U*(h-.10),.125,skin)
                if r in [2,3,5,6]:
                    for s:float in [-1.,1.]:
                        var support:=mid+cross*s*(half-1.96)-out*.72-U*.48
                        _line(support,support-U*1.75-out*1.35,.20,"slate")
                        _line(support-U*.125,support+cross*(-1.33*s)-out*1.96-U*1.65,.16,"slate")
        if r==2:
            # A binder-shaped clerestory runs between two sloped lanterns.
            for s:float in [-1.,1.]:
                var a:=roof+Vector3(0,.275,s*8.02)
                var b:=roof+Vector3(0,1.105,s*.29)
                var dir:Vector3=(b-a).normalized()
                var across:=Vector3.RIGHT*s
                var frame:=Basis(across,dir.cross(across),dir)
                _box((a+b)*.5,Vector3(20.10,.127,a.distance_to(b)),"blueprint",frame)
                for i in 22:
                    var dx:=Vector3.RIGHT*((i-10.5)*.93)
                    _line(a+dx+U*.098,b+dx+U*.098,.057,"blueprint2")
                    if i%4==1:
                        _line(a+dx+U*.124,b+dx+U*.124,.031,"silver")
                _line(b-Vector3.RIGHT*10.01,b+Vector3.RIGHT*10.01,.13,"ice")
            _box(roof+U*1.08,Vector3(20.13,.159,.58),"gold")
        elif r==3:
            # A copper sun-fan around the same centre as the atelier chandelier.
            _box(roof+U*.174,Vector3(19.91,.108,17.90),"copper")
            var hub:=roof+Vector3(1.68,.33,1.05)
            _line(hub,hub+U*.137,9.7,"silk",true)
            _line(hub+U*.121,hub+U*.395,7.86,"rose",true)
            _line(hub+U*.378,hub+U*.58,4.88,"teal",true)
            for i in 48:
                var rot:=TAU*i/48.
                var d:=Vector3(cos(rot),0,sin(rot))
                var e:=d.rotated(U,-TAU/48.)
                _line(hub+d*2.451+U*.56,hub+d*4.875+U*.131,.057,"gold")
                _line(hub+d*2.448+U*.56,hub+e*2.448+U*.56,.045,"sun")
                _line(hub+d*4.875+U*.131,hub+e*4.875+U*.131,.10,"copper")
            for j in 21:
                for v:float in [-1.,1.]:
                    var q:=roof+Vector3((j-10)*.896,.245,v*8.)
                    _box(q,Vector3(.13,.121,1.553),"rose")
        elif r==5:
            # In the evening the warm eaves run straight into the garden lamps.
            for s:float in [-1.,1.]:
                var a:=roof+Vector3(s*8.83,.207,0)
                var b:=roof+Vector3(0,1.78,0)
                var along:=(b-a).normalized()
                var x_axis:=Vector3.BACK*s
                var plane:=Basis(x_axis,along.cross(x_axis),along)
                _box((a+b)*.5,Vector3(16.72,.14,a.distance_to(b)),"teal",plane)
                for j in 25:
                    var dd:=Vector3.BACK*((j-12)*.682)
                    _line(a+dd+U*.07,b+dd+U*.07,.045,"seaglass")
                for side:float in [-1.,1.]:
                    var edge:=Vector3.BACK*8.30*side
                    _line(a+edge,b+edge,.22,"timber3")
                    _line(a+edge-U*.08,b+edge-U*.08,.063,"warm")
                    for j in 14:
                        var q:=a.lerp(b,(j+.5)/14.)+edge
                        _line(q-U*.05,Vector3(q.x,roof.y+.17,q.z),.585,"honey")
                _line(a-Vector3.BACK*8.22,a+Vector3.BACK*8.22,.11,"gold")
            _line(roof+Vector3(0,1.776,-8.431),roof+Vector3(0,1.776,8.431),.19,"teal",true)
        elif r==6:
            # Thirteen bronze leaves over the thirteen bays; skyline reads as
            # a long wave and leaves the eye-level east sea gallery unobscured.
            for j in 13:
                var a:=roof+Vector3(0,.34,-15.98+32.*(j+.5)/13.)
                var h0:=.68+sin(j*.392)*.387
                for n in 10:
                    var phi:float=(n*.1-.5)*PI
                    var first:=a+Vector3(9.49*sin(phi),h0*cos(phi),0)
                    var last:=a+Vector3(9.49*sin(phi+PI/10.),h0*cos(phi+PI/10.),0)
                    var along:Vector3=(last-first).normalized()
                    var basis:=Basis(along,U if n==5 else Vector3.BACK.cross(along),Vector3.BACK)
                    _box((first+last)*.5,Vector3(first.distance_to(last)+.02,.106,2.407),"blueprint" if j%3 else "ink",basis)
                    _line(first+Vector3.BACK*1.216,last+Vector3.BACK*1.216,.091,"tan")
                _box(a+Vector3(9.33,-.065,0),Vector3(.58,.232,2.396),"timber3")
                _box(a+Vector3(9.33,-.214,0),Vector3(.26,.038,2.21),"warm")
        elif r==7:_dome(roof)

func _dome(c:Vector3)->void:
    # Slit observatory over the studio. The upper cap leaves the vertical
    # projection of the pier unobstructed when seen from the wheel.
    var origin:=c+U*.57
    _box(c+U*.173,Vector3(15.934,.13,15.943),"night")
    _line(c+U*.295,c+U*.597,12.8,"ink",true)
    var surface:=SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in 40:
        var a:float=i*TAU/40.
        for j in range(9):
            var b:float=j*PI/18.
            var p:=_observatory_point(origin,a,b)
            var q:=_observatory_point(origin,a+TAU/40.,b)
            var s:=_observatory_point(origin,a,b+PI/18.)
            var t:=_observatory_point(origin,a+TAU/40.,b+PI/18.)
            for v in [p,s,q,q,s,t]:
                var d:Vector3=v-origin
                d.y*=2.1
                surface.set_normal(d.normalized())
                surface.add_vertex(v)
            if i%2==0:_line(p,s,.091 if i%5 else .139,"blueprint2")
            if j in [0,2,7]:_line(p,q,.092 if j==2 else .12,"silver" if j==2 else "gold")
            if j==0 and i%2==0:_ell(p+U*.26,Vector3(.082,.059,.080),"blue")
    var part:=MeshInstance3D.new()
    part.mesh=surface.commit()
    part.name="07_Observatory"
    var finish:StandardMaterial3D=palette.slat.duplicate()
    finish.cull_mode=BaseMaterial3D.CULL_DISABLED
    part.material_override=finish
    add_child(part)
    for s:float in [-1.,1.]:
        var p0:Vector3
        for j in 25:
            var angle:=j*PI/24.
            var p:=origin+Vector3(.72*s,4.57*sin(angle),6.065*cos(angle))
            if j>0:_line(p0,p,.26,"blueprint2")
            p0=p
        for j in 8:
            var a:=j*.14+.213
            var b0:=origin+Vector3(.55*s,4.52*sin(a),6.094*cos(a))
            _line(b0,b0-Vector3.RIGHT*.55*s,.115,"glass")
    for i in 4:
        var p:=origin+Vector3.RIGHT.rotated(U,i*PI*.5)*5.48
        var q:=origin+U*6.58
        _line(q,p,.013,"rail")
    _line(origin+U*4.4,origin+U*6.58,.041,"silver")
    _ell(origin+U*6.58,Vector3.ONE*.157,"warm")

func _observatory_point(c:Vector3,a:float,t:float)->Vector3:
    return c+Vector3(6.12*cos(t)*cos(a),4.47*sin(t),6.12*cos(t)*sin(a))

