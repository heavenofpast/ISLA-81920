extends Node3D
const WAYFIND := preload("res://assets/interface/spatial_sign.gd")
## The same 06 → 07 slope, with a real dark optical passage around it.
## Geometry is authored in local X / elevation from sloping floor / Z.
const ORIGIN := Vector3(-29.0,8.25,70.0)
const LENGTH := 9.0
const DROP := 2.75
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const SCREEN := "101c2a"
const RIB := "1a2b3d"
const KNIT := "26364c"
const CEDAR := "664d42"
const NAVY := "13253c"
const WARM := "ba956d"
const PALE := "edce93"
const COOL := "91acd5"
const WHITE := "e9e4cb"
const EARTH := "393747"
var _host:Node3D
var _materials:Dictionary={}
var _groups:Dictionary={}
var _font:Font
var _axis:=Basis.IDENTITY
var _iris:Node3D
var _iris_leaves:Array[MeshInstance3D]=[]
var _well_light:StandardMaterial3D
var _meter:Label3D
var _fixed:=0
var _setting:=0.
var _target:=0.
var _cent:=Vector3.ZERO

func _p(x:float,h:float,z:float)->Vector3:
    return Vector3(x,h-DROP*z/LENGTH,z)

func _mat(hex:String,mode:String)->StandardMaterial3D:
    var id:=hex+":"+mode
    if _materials.has(id):return _materials[id]
    var m:=StandardMaterial3D.new()
    m.albedo_color=Color(hex)
    m.resource_name="暗室 · "+hex+" "+mode
    m.roughness=.85
    if mode=="brass":m.roughness=.43;m.metallic=.51
    elif mode=="light":
        m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
        m.emission_enabled=true;m.emission=Color(hex);m.emission_energy_multiplier=.25
    elif mode=="glass":
        m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
        m.roughness=.18
    _materials[id]=m
    return m

func _queue(form:String,p:Vector3,s:Vector3,m:String,mode:String="",r:=Basis.IDENTITY)->void:
    var id:=form+"|"+m+"|"+mode
    if not _groups.has(id):_groups[id]=[]
    _groups[id].append(Transform3D(r.scaled_local(s),p))

func _box(p:Vector3,s:Vector3,m:String,mode:String="",r:=Basis.IDENTITY)->void:
    _queue("b",p,s,m,mode,r)

func _pipe(a:Vector3,b:Vector3,r:float,m:String,mode:String="")->void:
    var d:=b-a
    if d.length_squared()<.0000001:return
    var y:=d.normalized()
    var x:=y.cross(X if absf(y.x)<.82 else Z).normalized()
    var basis:=Basis(x,y,x.cross(y))
    _queue("c",(a+b)*.5,Vector3(r*2,d.length()+r*.18,r*2),m,mode,basis)

func _flush()->void:
    var box:=BoxMesh.new();box.size=Vector3.ONE
    var tube:=CylinderMesh.new()
    tube.height=1.;tube.top_radius=.5;tube.bottom_radius=.5;tube.radial_segments=8;tube.rings=0
    for id in _groups:
        var key:=String(id).split("|")
        var mm:=MultiMesh.new()
        mm.transform_format=MultiMesh.TRANSFORM_3D
        mm.mesh=box if key[0]=="b" else tube
        var q:Array=_groups[id]
        mm.instance_count=q.size()
        for j in q.size():mm.set_instance_transform(j,q[j])
        if DisplayServer.get_name()=="headless":mm.set_meta("_lens_xforms",q.duplicate())
        var unit:=MultiMeshInstance3D.new()
        unit.name="Darkroom_"+key[1]+"_"+key[0]
        unit.multimesh=mm
        unit.material_override=_mat(key[1],key[2])
        unit.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if key[2] in ["light","glass"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
        unit.visibility_range_end=45.
        add_child(unit)
    _groups.clear()

func _text(at:Vector3,txt:String,world_size:float,tint:String,look:=Vector3.FORWARD)->Label3D:
    var s:=Label3D.new()
    s.font=_font;s.font_size=64;s.pixel_size=world_size/64.
    WAYFIND.set_face(s,txt,world_size,tint,1.00 if txt in ["星光留影","记忆回廊"] else 0.,16.)
    s.position=at;s.rotation.y=atan2(look.x,look.z)
    s.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    s.visibility_range_end=14.
    s.double_sided=false
    add_child(s)
    return s

func build(host:Node3D)->void:
    if is_instance_valid(_host):return
    _host=host
    top_level=true
    global_position=ORIGIN
    name="ShutterPassage"
    _font=load("res://assets/fonts/IslaSansV12.otf")
    var dz:=Vector3(0,-DROP/LENGTH,1).normalized()
    _axis=Basis(X,dz.cross(X),dz)
    # Absorbing walls behind the original rails; the ceiling and inlaid
    # tread stay wholly inside the two existing door planes.
    _box(_p(0.,4.07,4.5),Vector3(5.13,.15,9.13),SCREEN,"",_axis)
    for signum:float in [-1.,1.]:
        for i in 12:
            var z:float=.45+.735*i
            var point:=_p(2.518*signum,2.192,z)
            var tint:=RIB if i%3==1 else SCREEN
            _box(point,Vector3(.17,3.854,.798),tint,"",_axis)
            _host.solid(ORIGIN+_p(2.505*signum,2.105,z),Vector3(.195,3.62,.736))
            _box(_p(2.422*signum,2.182,z),Vector3(.024,3.691,.716),KNIT,"",_axis)
            for k in [0,1,2]:
                _box(_p(2.404*signum,2.428+.472*k,z-.252),Vector3(.019,.398,.014),SCREEN,"",_axis)
        _pipe(_p(2.407*signum,.345,.21),_p(2.407*signum,.345,8.79),.026,EARTH)
        _pipe(_p(2.289*signum,.092,.19),_p(2.289*signum,.092,8.83),.012,CEDAR)
    var z_stops:=[.29,1.44,2.53,3.66,4.95,6.10,7.18,8.61]
    for i in z_stops.size():
        var z:=float(z_stops[i])
        var rim:=WARM if i<3 else (RIB if i<5 else COOL)
        var dark:=lerpf(4.025,3.59,float(i)/7.)
        # Disparate bracket heights make the side light drop gently into the
        # dark and reveal a cool horizontal line before the studio doors.
        for s:float in [-1.,1.]:
            _box(_p(s*2.353,2.076,z),Vector3(.142,3.944,.143),RIB)
            _box(_p(s*2.252,1.45,z),Vector3(.061,2.233,.082),EARTH)
            _pipe(_p(2.362*s,3.823,z),_p(1.631*s,dark,z),.069,RIB)
            _pipe(_p(2.348*s,3.797,z),_p(1.643*s,dark-.055,z),.014,rim,"brass")
            if i in [0,1,6,7]:
                _box(_p(s*2.208,.467,z),Vector3(.019,.414,.039),rim,"light")
            for k in range(3 if i%2==0 else 2):
                _box(_p((2.08-.18*k)*s,.012,z),Vector3(.051,.005,.016),rim,"brass")
        _pipe(_p(-1.631,dark,z),_p(1.631,dark,z),.052,RIB)
        _pipe(_p(-1.52,dark-.061,z),_p(-1.52+minf(1.86,.47+i*.143),dark-.061,z),.016,rim,"light")
    for i in 32:
        var z:float=.195+.275*i
        var tone:=WARM if i<9 else (EARTH if i<22 else COOL)
        for s:float in [-1.,1.]:
            _box(_p(s*(1.77-.031*i),.009,z),Vector3(.022,.005,.142 if i%5 else .195),tone,
                "light" if (i<7 or i>25) and i%3==0 else "brass",_axis)
    # Put the wayfinding at the edge, not over the deliberately open
    # sightline from the warm archive to the statue on the studio stage.
    _sign(.402, -1.64, "星光留影", "", Vector3.FORWARD)
    _sign(8.566, 1.64, "记忆回廊", "", Vector3.BACK)
    _optical_cabinet()
    _flush()
    _update_optics(0.)
    set_process(true)

func _sign(z:float,x:float,title:String,subtitle:String,look:Vector3)->void:
    var face:=z + look.z*.052
    _box(_p(x,3.305,z),Vector3(1.20,.445,.063),WAYFIND.PANEL)
    _box(_p(x,3.108,face),Vector3(1.04,.010,.015),WAYFIND.GOLD,"brass")
    _text(_p(x,3.31 if subtitle.is_empty() else 3.382,face),title,.142,WAYFIND.LIGHT,look)
    if not subtitle.is_empty():_text(_p(x,3.223,face),subtitle,.085,"a6b9d2",look)

func _ring(p:Vector3,r:float,w:float,t:String,mode:String="")->void:
    var p0:=p+U*r
    for i in range(1,51):
        var a:=float(i)*TAU/50.
        var q:=p+U*(r*cos(a))+Z*(r*sin(a))
        _pipe(p0,q,w,t,mode)
        p0=q

func _optical_cabinet()->void:
    var z:=4.04
    _cent=_p(2.286,1.689,z)
    _box(_p(2.400,1.66,z),Vector3(.220,2.11,1.654),RIB)
    _box(_p(2.269,1.66,z),Vector3(.047,1.959,1.519),SCREEN)
    _box(_p(2.237,.795,z),Vector3(.113,.15,1.45),WARM,"brass")
    _host.solid(ORIGIN+_p(2.343,1.67,z),Vector3(.317,2.15,1.64))
    for s:float in [-1.,1.]:
        _pipe(_p(2.24,.806,z+.713*s),_p(2.24,2.59,z+.713*s),.014,WARM,"brass")
    _ring(_cent-X*.165,.721,.039,SCREEN)
    _ring(_cent-X*.180,.681,.035,WARM,"brass")
    _ring(_cent-X*.193,.665,.008,WHITE,"light")
    _ring(_cent-X*.209,.595,.013,EARTH,"brass")
    _ring(_cent-X*.21,.287,.008,COOL,"brass")
    # A shallow lens behind the moving leaves. Its highlight and 13 etched
    # points really disappear when the aperture changes, not a UI overlay.
    _iris=Node3D.new()
    _iris.name="PhysicalAperture"
    _iris.position=_cent-X*.137
    add_child(_iris)
    var circle:=CylinderMesh.new()
    circle.height=.019;circle.top_radius=.600;circle.bottom_radius=.600;circle.radial_segments=64;circle.rings=0
    var lens:=MeshInstance3D.new()
    lens.mesh=circle
    lens.rotation.z=PI*.5
    _well_light=StandardMaterial3D.new()
    _well_light.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    _well_light.albedo_color=Color("aac1d6")
    _well_light.emission_enabled=true;_well_light.emission=Color("a8b8d2")
    _well_light.emission_energy_multiplier=.21
    lens.material_override=_well_light
    lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _iris.add_child(lens)
    for i in 13:
        var a:=i*TAU/13.
        var rr:=.59 if i%4==0 else .518
        var p:=_cent-X*.226+U*(rr*cos(a))+Z*(rr*sin(a))
        _pipe(p,p+X*.002,.014 if i%4 else .021,PALE if i%4==0 else WHITE,"light")
    for i in 8:
        var leaf:=MeshInstance3D.new()
        leaf.name="DiaphragmLeaf%02d"%i
        leaf.material_override=_mat("263447" if i%2 else "1c2a38","brass")
        leaf.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _iris.add_child(leaf)
        _iris_leaves.append(leaf)
    _text(_cent-X*.192+U*.882,"透光盘",.130,WHITE,-X)
    _meter=_text(_cent-X*.128-U*.828,"全开",.109,PALE,-X)
    _host.item(6,_world(_cent-X*.206),"透光盘","转一格，看看光口怎样收窄。",{
        "radius":3.35,"eye":_world(_p(.34,1.56,z-.14)),"focus":_world(_cent-X*.20),
        "action":_turn,"action_hint":"转动光阑","shared_room":7})
    _host.spot(6,"透光盘",_world(_p(.30,1.63,z-.15)),_world(_cent))
    _host.spot(6,"从暖木廊到暗室",_world(_p(-.51,1.47,1.11)),_world(_p(.08,1.49,8.81)))

func _world(p:Vector3)->Vector3:return ORIGIN+p

func _turn()->String:
    _fixed=(_fixed+1)%3
    _target=float(_fixed)
    var labels:=["全开","半开","留一线"]
    _meter.text=labels[_fixed]
    return ["光阑全开。光又铺满了玻璃。","收进一半，只留中间这束光。","还剩一线。等一会儿，再走进星幕。"][_fixed]

func _slice(inner:float,i:int)->ArrayMesh:
    var points:=PackedVector3Array()
    var tri:=PackedInt32Array()
    var rr:=.588
    for c in range(9):
        var a:float=(float(i)+(float(c)/8.0)*1.028-.014)*TAU/8.
        var k:=float(c)/8.
        var drop:=inner+(.021+.052*(1.-inner/.54))*sin(PI*k*.93)
        points.append(Vector3(-.071+float(i)*.00037, drop*cos(a+.134),drop*sin(a+.134)))
        points.append(Vector3(-.069+float(i)*.00037, rr*cos(a),rr*sin(a)))
        if c>0:
            var j:=c*2
            tri.append_array(PackedInt32Array([j-2,j+1,j-1,j-2,j,j+1]))
    var data:=[];data.resize(Mesh.ARRAY_MAX)
    data[Mesh.ARRAY_VERTEX]=points
    data[Mesh.ARRAY_INDEX]=tri
    var m:=ArrayMesh.new()
    # Normal and two-sided visibility are independent of the side we enter.
    var ns:=PackedVector3Array()
    for _q in points:ns.append(-X)
    data[Mesh.ARRAY_NORMAL]=ns
    m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
    return m

func _update_optics(value:float)->void:
    var r:=lerpf(.532,.095,value*.5)
    _well_light.albedo_color=Color("809cae").lerp(Color("596e8c"),value*.5)
    for i in _iris_leaves.size():
        _iris_leaves[i].mesh=_slice(r,i)
        (_iris_leaves[i].material_override as BaseMaterial3D).cull_mode=BaseMaterial3D.CULL_DISABLED

func _process(delta:float)->void:
    if not is_equal_approx(_setting,_target):
        _setting=move_toward(_setting,_target,delta*2.7)
        _update_optics(_setting)
