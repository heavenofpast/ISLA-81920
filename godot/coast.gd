extends Node3D

const SIGNAGE := preload("res://assets/interface/spatial_sign.gd")
## ISLA / House of the Tide — 01, 08 and 09 share ONE world horizon.
## All positions in metres. Looking seaward means +Z. No screen-space copy,
## portal camera, proxy wheel or duplicate silhouette at the distant window.
##
## Anchor eye 0,23.81,-10. The wheel axis and window centre are collinear.
## 19.90 * 18 / 80 = 4.4775 m to the suspension points on the opening.
const SKY_SHADER = preload("res://assets/hall/coast_sky.gdshader")
const SEA_SHADER = preload("res://assets/hall/coast_sea.gdshader")
const STRATA_SHADER = preload("res://assets/hall/coast_strata.gdshader")
const BASIN_SHADER = preload("res://assets/hall/coast_basin.gdshader")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const HALL := Vector3(0,18,0)
const EYE := Vector3(0,23.81,-10)
const WINDOW := Vector3(0,23.81,8)
const AXLE := Vector3(0,23.81,70)
const RADIUS := 19.9
const N_CABS := 24
const WHEEL_VISITOR_EYE := Vector3(-.749,1.195,.06)
const WHEEL_VISITOR_FEET := Vector3(-.802,0.,0.)
const WHEEL_ISLA_FEET := Vector3(.802,0.,0.)
const WHEEL_STORY_ART := "res://assets/character/isla_ferris_smile.glb"
const GLAZING := 4.68
const TIDE := Vector3(43,.15,87)
const PIER := Vector3(7,2,79)
const SCOPE_DOCK := Vector3(-4.4,2,91.36)
const SCOPE_CUTTER := Vector3(77.,2.68,168.)
const SCOPE_HEIGHT := 1.477
const SCOPE_FOV := 18.
const TIDE_SEAT_BASE := TIDE+Vector3(-1.054,0.,-.795)
const TIDE_SEAT_EYE := TIDE_SEAT_BASE+Vector3(.021,1.145,.039)
const TIDE_SEAT_AIM := TIDE+Vector3(-.109,1.077,.013)
const TIDE_SEAT_YAW := -130.6
const TIDE_SEAT_FOV := 51.
const MIRROR := Basis(Vector3.RIGHT,Vector3.DOWN,Vector3.BACK)
# Sky, water, key, fill, ambient, distant city.
const SEASONS := [
    [Color("4067a1"),Color("ffbeac"),Color("ffe7c9"),Color("fff0d3"),Color("8f97bb"),Color("38658a"),Color("86b6c0"),Color("ffd7a1"),Vector3(-0.42,0.16,0.91),0.46,0.0,Color("ffdbb3"),1.15,Color("dce9fa"),0.52,Color("b4c8df"),0.71,Color("898bae")],
    [Color("2f70a7"),Color("88c9e9"),Color("dff3fe"),Color("fffef8"),Color("83a3bd"),Color("185480"),Color("4dbbc1"),Color("fffce8"),Vector3(0.4,0.6,0.69),0.0,0.0,Color("fff2ce"),1.45,Color("ebf3ff"),0.58,Color("b5cbe2"),0.77,Color("779bb0")],
    [Color("42456e"),Color("ed8792"),Color("ffc783"),Color("ffe7ac"),Color("835c86"),Color("2b4463"),Color("739bb0"),Color("ffc568"),Vector3(0.48,0.108,0.871),1.0,0.0,Color("ffbc83"),1.23,Color("ffd6bd"),0.58,Color("adaecf"),0.69,Color("815e79")],
    [Color("050d24"),Color("293d68"),Color("486786"),Color("91a8d5"),Color("233457"),Color("08162d"),Color("2b5073"),Color("b7ddfb"),Vector3(0.86,0.32,0.41),0.0,1.0,Color("a2c6ff"),0.65,Color("b3c9ed"),0.5,Color("7388b2"),0.51,Color("192d4b")]
]
const SKY_KEYS := ["zenith","middle","horizon","cloud_lit","cloud_shade","deep","coast","light_ink","sun_dir","twilight","night"]
var _host
var _rng := RandomNumberGenerator.new()
var _mats := {}
var _bins := {}
var _mirrors := {}
var _pads := {}
var _spots := {}
var _rotor: Node3D
var _cabins: Array[MultiMesh] = []
var _turn := 0.0
var _wheel_rendered := -INF
var _board_car:Node3D
var _board_barrier:StaticBody3D
var _board_doors:Array[Node3D]=[]
var _board_origin:=Vector3(0.,2.,72.18)
var _stock_doors:Array[MultiMesh]=[]
var _wheel_art:Node3D
var _wheel_art_cabin:=-1
var _last_sidelined:=-2
var _sky := ShaderMaterial.new()
var _sea := ShaderMaterial.new()
var _coast_time:=0.
const GAUGE_WATER := Vector2(16.44,94.38)
var _gauge_float:Node3D
var _gauge_needle:Node3D
var _gauge_mark:Node3D
var _gauge_knob:Node3D
var _gauge_stop:=false
var _gauge_saved:=0.
var _pool := ShaderMaterial.new()
var _env := Environment.new()
var _sun := DirectionalLight3D.new()
var _fill := DirectionalLight3D.new()
var _lighting := false
var _mix_tween: Tween
var _last_palette: Array = []
var _angle := 0.0
var _font: Font

# Packed facets. Sweep paths are mitred, not chains of overlapping boxes.
# The order of indices matches Godot's clockwise convention.
class Facets:
    var v := PackedVector3Array()
    var n := PackedVector3Array()
    var i := PackedInt32Array()

    func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3) -> void:
        var norm := (b-a).cross(c-a)
        if norm.length_squared()<1e-17:
            norm=(c-a).cross(d-a)
        if norm.length_squared()<1e-17: return
        norm=norm.normalized()
        var j:=v.size()
        v.append(a);v.append(b);v.append(c);v.append(d)
        n.append(norm);n.append(norm);n.append(norm);n.append(norm)
        i.append(j);i.append(j+2);i.append(j+1)
        i.append(j);i.append(j+3);i.append(j+2)

    func tri(a:Vector3,b:Vector3,c:Vector3) -> void:
        var norm := (b-a).cross(c-a).normalized()
        var j:=v.size()
        v.append(a);v.append(b);v.append(c)
        n.append(norm);n.append(norm);n.append(norm)
        i.append(j);i.append(j+2);i.append(j+1)

    func mesh(m:Material) -> ArrayMesh:
        var arrays:=[]
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX]=v
        arrays[Mesh.ARRAY_NORMAL]=n
        arrays[Mesh.ARRAY_INDEX]=i
        var res:=ArrayMesh.new()
        res.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
        res.surface_set_material(0,m)
        return res

func build(host:Node3D) -> void:
    if _host != null:
        return
    _host=host
    _rng.seed=8192006
    if ResourceLoader.exists("res://assets/fonts/IslaSansV12.otf"):
        _font=load("res://assets/fonts/IslaSansV12.otf")
    _palette()
    _atmosphere()
    _horizon()
    _cliffs()
    _rng.seed=819201
    _hall_floor()
    _hall()
    _cornice()
    _oculus()
    _seaward()
    _deck()
    _prow()
    _observation()
    _sail_roundabout()
    _wheel()
    _epilogue()
    _views()
    set_atmosphere(2)

func _mat(k:String,html:String,rough:=.68,metal:=.0,glow:=.0,alpha:=1.,flat:=false) -> void:
    var m:=StandardMaterial3D.new()
    m.resource_name=k
    m.albedo_color=Color(Color(html),alpha)
    m.roughness=rough
    m.metallic=metal
    m.cull_mode=BaseMaterial3D.CULL_DISABLED
    if glow>0:
        m.emission_enabled=true
        m.emission=Color(html)
        m.emission_energy_multiplier=glow
    if alpha<1:
        m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
        m.render_priority=-3
    if flat:
        m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    _mats[k]=m

func _palette() -> void:
    _mat("SignNavy",SIGNAGE.PANEL,.90,.0,.0,1.,true)
    _mat("SignGold",SIGNAGE.GOLD,.80,.0,.0,1.,true)
    _mat("Ivory","f4efe2",.37,.035)
    _mat("Porcelain","d5e3e8",.29,.13)
    _mat("Frame","7590a2",.31,.41)
    _mat("BlueSteel","3e5671",.39,.38)
    _mat("Ink","1c3046",.32,.34)
    _mat("Brass","c0945e",.32,.58)
    _mat("Gold","f5c379",.29,.39,.15)
    _mat("GoldLeaf","ffd292",.49,.17,.39)
    _mat("Ribbon","ffeac2",.48,.0,1.07)
    _mat("Halo","d9faff",.32,.0,1.2)
    _mat("Amber","ffb86d",.37,.0,.86)
    _mat("Ice","a6d6e9",.20,.15,.07,.087)
    _mat("Frost","c1deea",.23,.09,.0,.175)
    _mat("Opal","fff4cb",.28,.21,.08,.26)
    _mat("Turquoise","217886",.26,.26)
    _mat("Aegean","214863",.31,.27)
    _mat("Plum","86495a",.27,.34)
    _mat("Koi","c35b4e",.27,.11)
    _mat("Fir","475c59",.85)
    _mat("Forest","327465",.77)
    _mat("Leaf","488b75",.75)
    _mat("NewLeaf","76ab7c",.78)
    _mat("Bog","1c4c50",.86)
    _mat("Bell","5089dd",.72,.0,.12)
    _mat("Meadow","8abaff",.61,.0,.16)
    _mat("Petal","becfff",.61,.0,.19)
    _mat("Pollen","ffdb83",.63,.0,.26)
    _mat("Ash1","b77952",.68)
    _mat("Ash2","b78262",.63)
    _mat("Ash3","a97053",.71)
    _mat("Ash4","bf8f6e",.65)
    _mat("Teak","805239",.56)
    _mat("Spar","583d33",.74)
    _mat("Weft","c5a079",.9)
    _mat("Moss","5a8060",.83)
    _mat("RidgeAir","ac927d",1.,.0,.0,1.,true)
    _mat("RidgeMist","9f7f79",1.,.0,.0,1.,true)
    _mat("RidgeFall","80667b",1.,.0,.0,1.,true)
    _mat("RidgeVeil","af9e95",1.,.0,.0,1.,true)
    _mat("Strata0","505666",.9)
    _mat("Strata1","676570",.9)
    _mat("Strata2","776f6c",.9)
    _mat("Strata3","99908a",.9)
    _mat("Strata4","afa492",.86)
    for idx:int in 5:
        var key:="Strata%d"%idx
        var strata:=ShaderMaterial.new()
        strata.shader=STRATA_SHADER
        strata.resource_name=key
        strata.set_shader_parameter("body_tint",_mats[key].albedo_color)
        _mats[key]=strata
    _mat("Polished","283953",.38,.32)
    _mat("Distant","dcc0b7",.98,.0,.0,1.,true)
    _mat("Harbor","815e79",.98,.0,.0,1.,true)
    _mat("Slate","6f6473",.98,.0,.0,1.,true)
    _mat("Cabinet","ffd09e",1.,.0,.0,1.,true)
    _mat("Haze","ffdcbf",1.,.0,.0,1.,true)
    _mat("CutterLinen","fde9bd",.84)
    _mat("CutterJib","e8cfab",.86)
    _mat("CutterStitch","ccb895",.82)
    _mat("CutterHull","202c3b",.64)
    _mat("CutterSide","afc2c2",.58)
    _mat("CutterTrim","edd3a2",.62)
    _mat("CutterDeck","b79068",.75)
    _mat("CutterRig","6e6960",.78)
    _mat("Lace","97becd",1.,.0,.0,1.,true)
    _mat("Spark","beddf7",.68,.0,.77)
    _mat("Milk","cde3ff",1.,.0,.0,.027,true)
    _mat("Mist","79c7f2",1.,.0,.0,.016,true)

func _atmosphere() -> void:
    _sky.shader=SKY_SHADER
    _sea.shader=SEA_SHADER
    _pool.shader=BASIN_SHADER
    _pool.render_priority=-1
    var vault:=Sky.new()
    vault.sky_material=_sky
    vault.radiance_size=Sky.RADIANCE_SIZE_128
    vault.process_mode=Sky.PROCESS_MODE_INCREMENTAL
    _env.background_mode=Environment.BG_SKY
    _env.sky=vault
    _env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    _env.ambient_light_sky_contribution=.0
    _env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
    _env.tonemap_mode=Environment.TONE_MAPPER_ACES
    _env.tonemap_exposure=1.05
    _env.tonemap_white=5.
    var world:=WorldEnvironment.new()
    world.environment=_env
    world.name="Over the Sea"
    add_child(world)
    _sun.name="Raking skylight"
    _sun.shadow_enabled=true
    _sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    _sun.directional_shadow_max_distance=45.
    _sun.shadow_bias=.045
    _sun.shadow_normal_bias=1.13
    _sun.shadow_opacity=.51
    _sun.light_specular=.65
    add_child(_sun)
    _fill.name="Portrait light"
    _fill.shadow_enabled=false
    _fill.light_specular=.26
    add_child(_fill)

func set_atmosphere(i:int) -> void:
    if not is_instance_valid(_sun) or _sun.get_parent()==null: return
    var target:Array=SEASONS[posmod(i,SEASONS.size())]
    if is_instance_valid(_mix_tween): _mix_tween.kill()
    if not _lighting or not is_inside_tree() or DisplayServer.get_name()=="headless":
        _lighting=true
        _apply_season(1.,target,target)
        return
    var source:=_last_palette.duplicate()
    _mix_tween=create_tween()
    _mix_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _mix_tween.tween_method(_apply_season.bind(source,target),0.,1.,1.3)

func _apply_season(f:float,a:Array,b:Array) -> void:
    var p:=[]
    for j in a.size():
        p.append(lerp(a[j],b[j],f))
    p[8]=(p[8] as Vector3).normalized()
    _last_palette=p
    for j in SKY_KEYS.size():
        if j not in [5,6,7]: _sky.set_shader_parameter(SKY_KEYS[j],p[j])
        if j in [2,5,6,7,8,10]:
            _sea.set_shader_parameter(SKY_KEYS[j],p[j])
            _pool.set_shader_parameter(SKY_KEYS[j],p[j])
    _sun.light_color=p[11]
    _sun.light_energy=p[12]
    _fill.light_color=p[13]
    _fill.light_energy=p[14]
    _env.ambient_light_color=p[15]
    _env.ambient_light_energy=p[16]
    var far:Color=p[17]
    var horizon:Color=p[2]
    var lights:Color=p[7]
    _mats.RidgeAir.albedo_color=far.lerp(horizon,.728)
    _mats.RidgeMist.albedo_color=far.lerp(horizon,.516)
    _mats.RidgeFall.albedo_color=far.lerp(horizon,.282)
    _mats.RidgeVeil.albedo_color=far.lerp(horizon,.475)
    _mats.Harbor.albedo_color=far.lerp(horizon,.16)
    _mats.Slate.albedo_color=far.lerp(horizon,.03)
    _mats.Distant.albedo_color=far.lerp(horizon,.52)
    _mats.Cabinet.albedo_color=lights.lerp(far,.52-.45*float(p[10]))
    _mats.Haze.albedo_color=horizon.lerp(lights,.34)
    _mats.CutterLinen.albedo_color=Color("fbead0").lerp(lights,.24)
    _mats.CutterJib.albedo_color=Color("dacbb5").lerp(far,.16)
    _mats.CutterStitch.albedo_color=Color("c2ae91").lerp(far,.17)
    _mats.CutterSide.albedo_color=Color("aabfc8").lerp(far,.22)

    _mats.Lace.albedo_color=(p[6] as Color).lerp(horizon,.28)
    _mats.Ribbon.emission_energy_multiplier=.84+.44*float(p[10])
    if _sun.is_inside_tree():
        _sun.look_at(_sun.global_position-(p[8] as Vector3),U)
    set_key_angle(_angle)

func set_key_angle(degrees:float) -> void:
    _angle=degrees
    if _fill.is_inside_tree():
        var dir:=Vector3(-.43,.52,-.85).normalized().rotated(U,deg_to_rad(_angle))
        _fill.look_at(_fill.global_position-dir,U)

func _new_layer(n:String,where:=Vector3.ZERO) -> Node3D:
    var layer:=Node3D.new()
    layer.name=n
    layer.position=where
    add_child(layer)
    return layer

func _part(id:String) -> Facets:
    if not _bins.has(id): _bins[id]=Facets.new()
    return _bins[id]

func _shadows(id:String) -> bool:
    return not id.begins_with("Cutter") and id not in ["RidgeAir","RidgeMist","RidgeFall","RidgeVeil","Frost","Ice","Opal","Ribbon","Halo","Amber","Haze","Lace","Milk","Mist","Cabinet","Spark","Petal","Pollen","Bell","Meadow","Harbor","Distant","Slate"]

func _flush(layer:Node3D,limit:float=0.) -> void:
    for id in _bins:
        var b:Facets=_bins[id]
        if b.v.is_empty(): continue
        var m:=MeshInstance3D.new()
        m.name=id
        m.mesh=b.mesh(_mats[id])
        if not _shadows(id): m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        if limit>0.:
            m.visibility_range_end=limit
            m.visibility_range_end_margin=2.
        layer.add_child(m)
    _bins.clear()

func _q(k:String,a:Vector3,b:Vector3,c:Vector3,d:Vector3) -> void:
    _part(k).quad(a,b,c,d)

func _t(k:String,a:Vector3,b:Vector3,c:Vector3) -> void:
    _part(k).tri(a,b,c)

func _sweep(k:String,path:PackedVector3Array,axis:Vector3,w:float,h:float,taper:=1.) -> void:
    if path.size()<2: return
    var last:=path.size()-1
    var loop:=path[0].is_equal_approx(path[last]) and last>2
    var prev:=PackedVector3Array()
    for j in last+1:
        var a:=path[last-1] if loop and j==0 else path[maxi(j-1,0)]
        var b:=path[1] if loop and j==last else path[mini(j+1,last)]
        var d:=(b-a).normalized()
        var u:=axis-d*axis.dot(d)
        if u.length_squared()<.00001:
            u=X if absf(d.x)<.61 else Z
            u=u-d*u.dot(d)
        u=u.normalized()
        var v:=d.cross(u).normalized()
        var f:=.5*lerpf(1.,taper,float(j)/last)
        var x:=u*w*f
        var y:=v*h*f
        var p:=path[j]
        var ring:=PackedVector3Array([p-x-y,p+x-y,p+x+y,p-x+y])
        if j==0 and not loop: _q(k,ring[3],ring[2],ring[1],ring[0])
        if j>0:
            for s in 4:
                var e:=(s+1)%4
                _q(k,prev[s],prev[e],ring[e],ring[s])
        if j==last and not loop: _q(k,ring[0],ring[1],ring[2],ring[3])
        prev=ring

func _bar(k:String,a:Vector3,b:Vector3,w:float,h:float=-1.,axis:=Vector3.UP) -> void:
    _sweep(k,PackedVector3Array([a,b]),axis,w,h if h>=0. else w)

func _box(k:String,p:Vector3,size:Vector3) -> void:
    _bar(k,p-Z*size.z*.5,p+Z*size.z*.5,size.y,size.x)

func _basis_axis(n:Vector3) -> Vector3:
    return (U if absf(n.y)<.80 else X).cross(n).normalized()

func _tube(k:String,a:Vector3,b:Vector3,r:float,rb:float=-1.,segments:=10,cap:=true) -> void:
    var n:=(b-a).normalized()
    var tx:=_basis_axis(n)
    var ty:=n.cross(tx)
    if rb<0.: rb=r
    var d:=tx
    for j in segments:
        var f:=TAU*(j+1)/segments
        var e:=tx*cos(f)+ty*sin(f)
        _q(k,a+d*r,a+e*r,b+e*rb,b+d*rb)
        if cap:
            _t(k,a,a+e*r,a+d*r)
            _t(k,b,b+d*rb,b+e*rb)
        d=e

func _disc(k:String,c:Vector3,r:float,depth:float,n:=U,segments:=48) -> void:
    _tube(k,c-n*depth*.5,c+n*depth*.5,r,r,segments)

func _arc(k:String,c:Vector3,dx:Vector3,dy:Vector3,r:float,width:float,depth:float,
        start:=.0,end:=TAU,steps:=96) -> void:
    var path:=PackedVector3Array()
    for j in steps+1:
        var f:=lerpf(start,end,float(j)/steps)
        path.append(c+(dx*sin(f)+dy*cos(f))*r)
    _sweep(k,path,dx.cross(dy),depth,width)

func _ring(k:String,c:Vector3,r:float,w:float,h:float,n:=92) -> void:
    _arc(k,c,X,Z,r,w,h,.0,TAU,n)

func _rad(a:float) -> Vector3:
    return X*sin(a)+Z*cos(a)

func _circle(a:float) -> Vector3:
    return X*sin(a)+U*cos(a)

func _solid(p:Vector3,size:Vector3,yaw:=0.) -> void:
    _host.solid(p,size,yaw)

func _wall(a:Vector3,b:Vector3,h:float,d:=.108) -> void:
    _solid((a+b)*.5+U*.5*h,Vector3(d,h,(b-a).length()),rad_to_deg(atan2(b.x-a.x,b.z-a.z)))

func _piece(title:String,pivot:Vector3,yaw:=0.,limit:=.0) -> Node3D:
    # Localise one already-built group, not a second decorative lookalike.
    # World-space positions and materials are unchanged in the gallery.
    var holder:=_new_layer(title,pivot)
    holder.rotation.y=deg_to_rad(yaw)
    var local:=holder.transform.affine_inverse()
    for batch:Facets in _bins.values():
        batch.v=local*batch.v
        if not is_zero_approx(yaw):
            for j in batch.n.size(): batch.n[j]=local.basis*batch.n[j]
    _flush(holder,limit)
    holder.set_meta("source_mesh_count",holder.get_child_count())
    return holder

func _item(k:int,p:Vector3,title:String,desc:String,eye:Vector3,focus:Vector3,reach:=2.8,thing:Node3D=null,details:Dictionary={}) -> void:
    var extra:={"eye":eye,"focus":focus,"radius":reach}
    if title in ["靠海长椅","并肩看海"]: extra["type"]="seat"
    if is_instance_valid(thing):
        extra["object"]=thing
        extra["keep_focus"]=true
    extra.merge(details,true)
    _host.item(k,p,title,desc,extra)

func _label(caption:String,point:Vector3,normal:Vector3,size:float,html:String,width:=0.) -> Label3D:
    var label:=Label3D.new()
    label.name="Engraving"
    SIGNAGE.set_face(label,caption,size,html,width)
    add_child(label)
    label.position=point
    label.look_at(point+normal,-Z if absf(normal.y)>.99 else U,true)
    return label

func _plane(k:String,p:Vector3,size:Vector2,material:Material) -> MeshInstance3D:
    var n:=MeshInstance3D.new()
    n.name=k
    var surface:=PlaneMesh.new()
    surface.size=size
    surface.material=material
    n.position=p
    n.mesh=surface
    n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(n)
    return n

func _bulb(p:Vector3,tint:String,r:float,energy:float) -> void:
    var lamp:=OmniLight3D.new()
    lamp.omni_range=r
    lamp.light_color=Color(tint)
    lamp.light_energy=energy
    lamp.shadow_enabled=false
    lamp.position=p
    add_child(lamp)

# Outside the gallery. A low horizontal band of distant land terminates the
# plane at grazing angles. Keep the two open water axes (+Z and +X) uncluttered.
func _horizon() -> void:
    # The ocean is a real 270×216 coarse wave lattice, not a screen overlay.
    var sheet:=_plane("Sea • Pacific light",Vector3(0,0,38),Vector2(604,554),_sea)
    var grid:=sheet.mesh as PlaneMesh
    grid.subdivide_width=269
    grid.subdivide_depth=215
    sheet.extra_cull_margin=.40
    var here:=Vector3(0,0,38)
    # Distance is conveyed by separate mountain crests. The three horizons
    # do not meet at one straight-edged plane; a very pale shore lies beneath.
    for layer in 3:
        var dist:=229.-35.*layer
        var tone:String=["RidgeAir","RidgeMist","RidgeFall"][layer]
        var last:=Vector3.ZERO
        var root:=Vector3.ZERO
        for j in 641:
            var a:=TAU*j/640.
            var dir:=_rad(a)
            var west:=smoothstep(.02,.63,-dir.x)
            var inland:=smoothstep(.06,.72,-dir.z)
            var weight:=west*.56+inland
            var shape:=a+.536*layer
            var h:=33.8-9.15*layer
            var escarpment:=.16*sin(shape*17.)+.19*cos(shape*11.)+.087*sin(shape*37.)
            escarpment+=.036*cos(shape*78.)+.021*sin(shape*103.)+.012*sin(shape*173.)
            var height:=(.036+weight*h)*(1.+escarpment)
            var base:=here+dir*(dist+3.2*sin(a*31.+layer*7.))-U*.43
            var top:=base+U*(.44+height)
            if j:
                _q(tone,root,base,top,last)
                if layer==2 and weight>.02:
                    var p:=root-dir*.62+U*(.65+.082*height)
                    var q:=base-dir*.62+U*(.65+.082*height)
                    _q("RidgeVeil",p-U*.87,q-U*.87,q,p)
            last=top
            root=base
    # Cascading roofs, blade-like high rises and individual gold-lit windows.
    for row in 2:
        var count:=105 if row==0 else 79
        var district:="Distant" if row==0 else "Harbor"
        for j in count:
            var a:=lerpf(-2.09,-.286,(j+_rng.randf_range(-.26,.26))/count)
            var dist:=_rng.randf_range(137.,163.) if row==0 else _rng.randf_range(101.,117.)
            var normal:=_rad(a)
            var side:=_rad(a+PI*.5)
            var foot:=here+normal*dist-U*.13
            var mass:=.5+.5*sin(3.98*a+.69)
            var wh:=_rng.randf_range(2.32,5.81)
            var dep:=_rng.randf_range(2.51,5.57)
            var height:=(3.19+mass*9.81)*_rng.randf_range(.61,1.97)*(.93 if row==0 else .65)
            if j%15==0:
                height*=1.57
            if a>-.61: height*=lerpf(.87,.41,smoothstep(-.61,-.27,a))
            var roof:=foot+U*height
            _bar(district,foot,roof,wh,dep,side)
            if j%7==1:
                var lip:=roof+U*(.25*wh)
                _bar(district,roof,lip,wh*.72,dep*.71,side)
                _bar("Cabinet",lip,lip+U*.071,wh*.72,dep*.72,side)
                _bar(district,lip,lip+U*wh*.71,.086,.086,side)
            if j%11==0:
                var tx:=side*wh*.47
                var tz:=normal*dep*.47
                var peak:=roof+U*wh*.89
                for s:float in [-1.,1.]:
                    _t(district,roof+tz*s+tx,roof+tz*s-tx,peak+tz*s+tx)
                _q(district,roof+tx-tz,roof+tx+tz,peak+tx+tz,peak+tx-tz)
                _q("Cabinet",roof-tx-tz,roof-tx+tz,peak+tx+tz,peak+tx-tz)
            if row==1:
                var edge:=foot-normal*(dep*.5+.054)
                if j%3==1:
                    var top:=edge+U*height
                    _q("Slate",edge+side*wh*.23,edge+side*wh*.45,top+side*wh*.45,top+side*wh*.23)
                    _bar("Cabinet",edge-side*wh*.40,top-side*wh*.40,.067,.077,side)
                for k in range(1,int(height*1.23)):
                    if _rng.randf()<.34: continue
                    var step:=edge+U*(.786*k)
                    for u in 4:
                        if _rng.randf()<.58: continue
                        var p:=step+side*wh*(.228*u-.395)
                        var q:=p+side*wh*.114
                        _q("Cabinet",p,q,q+U*.165,p+U*.165)
    # Two lit suspension towers and an industrial slice of the old harbor.
    var bridge:=Vector3(-72.85,3.22,64.2)
    _bar("Slate",bridge-Z*41.,bridge+Z*41.,.79,2.1)
    _bar("Cabinet",bridge+X*1.063-Z*41.,bridge+X*1.063+Z*41.,.046,.092)
    for side:float in [-1.,1.]:
        var anchor:=bridge+Z*side*19.4
        _box("Harbor",anchor-U*2.5,Vector3(5.,3.41,2.52))
        for n:float in [-1.,1.]:
            var a:=anchor+X*1.71*n
            var b:=anchor+X*1.32*n+U*12.35
            _bar("Slate",a-U*2.3,b,.55,.64,X)
            _bar("Cabinet",b-U*.27,b+U*.15,.48,.59,X)
        _bar("Slate",anchor+U*10.9-X*1.31,anchor+U*10.9+X*1.31,.42,.46)
    for n:float in [-1.,1.]:
        var path:=PackedVector3Array()
        for i in 81:
            var z:=(i-40)*.97
            var h:=1.25+10.85*pow(1.-absf(absf(z)/19.4-1.),1.86)
            var p:=bridge+Z*z+X*1.37*n
            path.append(p+U*h)
            if i%2==0: _bar("Harbor",p,p+U*h,.033,.033,X)
        _sweep("Slate",path,X,.098,.16)
    # A distant cutter is examined through genuine telescope optics in 08.
    # Work to the telephoto silhouette: curved hull, seated canvas, rigging
    # and planked deck, not the triangles sufficient for an unzoomed horizon.
    for k in 3:
        var origin:Vector3=[Vector3(77,.071,168),Vector3(106,.069,153),Vector3(128,.061,27)][k]
        _cutter(origin,_rad(2.055+.16*k),[5.8,3.6,5.1][k])
    _flush(_new_layer("The old harbor"))

func _cutter(p:Vector3,d:Vector3,h:float) -> void:
    var side:=d.cross(U)
    var tops:Array[PackedVector3Array]=[]
    for signum:float in [-1.,1.]:
        var rail:=PackedVector3Array()
        var stripe:=PackedVector3Array()
        var wake:=PackedVector3Array()
        var old:=PackedVector3Array()
        for j in 31:
            var t:=j/30.
            var amp:=sin(PI*t)
            var girth:float=.149*h*pow(maxf(.006,amp),.73)*(1.032-.24*t)+.0005
            var deck_y:=h*(.078+.047*pow(t,4.)+.016*pow(1.-t,3.))
            var cent:=p+(t-.476)*d*h*.89
            var edge:=cent+side*girth*signum+U*deck_y
            var chine:=cent+side*girth*.79*signum+U*(deck_y-.215*h*.25)
            var water:=cent+side*girth*.57*signum-U*.07
            rail.append(edge)
            stripe.append(edge-U*.094+side*.002*signum)
            wake.append(water+side*.069*signum-U*.004)
            var current:=PackedVector3Array([water,chine,edge])
            if j>0:
                _q("CutterHull",old[0],current[0],current[1],old[1])
                _q("CutterSide",old[1],current[1],current[2],old[2])
            old=current
        _sweep("CutterTrim",rail,U,.034,.065)
        _sweep("CutterTrim",stripe,U,.017,.028)
        _sweep("Lace",wake,U,.009,.055)
        tops.append(rail)
    for j in range(1,31):
        _q("CutterDeck",tops[0][j-1],tops[0][j],tops[1][j],tops[1][j-1])
        if j%8==2:
            for signum:float in [-1.,1.]:
                var at:=tops[0 if signum<0. else 1][j]
                _tube("CutterHull",at,at+U*(.068*h),.014,.014,7)
    for k:float in [.26,.55,.76]:
        var stripe:=PackedVector3Array()
        for j in 31:
            stripe.append(tops[0][j].lerp(tops[1][j],k)+U*.006)
        _sweep("CutterTrim",stripe,U,.010,.017)
    var foot:=p-U*.023-d*h*.028
    var head:=foot+U*h+d*h*.031
    _tube("CutterRig",foot,head,.035,.018,12)
    _tube("CutterTrim",head-U*.031,head+U*.014,.026,.013,9)
    _bar("CutterRig",foot+U*h*.18-d*h*.365,foot+U*h*.196+d*h*.06,.025,.035)
    for signum:float in [-1.,1.]:
        var hull:=tops[0 if signum<0. else 1]
        _bar("CutterRig",hull[11]+U*.042,head-U*h*.209,.017,.017)
        _bar("CutterRig",hull[21]+U*.042,head-U*h*.14,.013,.013)
        var line:=PackedVector3Array()
        for j in range(8,24):
            line.append(hull[j]+U*h*.069)
        _sweep("CutterRig",line,U,.013,.013)
    for edge:Vector3 in [tops[0][0],tops[1][30]]:
        _bar("CutterRig",edge+U*h*.045,head,.014,.014)
    var cabin:=p-d*h*.184+U*h*.081
    _bar("CutterSide",cabin-d*h*.062,cabin+d*h*.084,h*.092,h*.162)
    _bar("CutterTrim",cabin+U*h*.043-d*h*.074,cabin+U*h*.043+d*h*.091,h*.026,h*.180)
    for k in 3:
        var q:=cabin+U*h*.018+d*h*((k-1)*.035+.009)
        for signum:float in [-1.,1.]:
            _bar("CutterHull",q+side*h*.083*signum,q+d*h*.018+side*h*.083*signum,h*.029,h*.013)
    _canvas(foot,d,side,h,true)
    _canvas(foot,d,side,h,false)

func _canvas_point(p:Vector3,d:Vector3,side:Vector3,h:float,main:bool,u:float,v:float) -> Vector3:
    var low:float=.163 if main else .169
    var span:float=.382 if main else .389
    var top:float=.963 if main else .806
    var direction:float=-1. if main else 1.
    var shape:=pow(maxf(.001,1.-v),.81)*(1.+.075*sin(PI*v))
    var lift:=lerpf(low,top,v)+(1.-v)*u*(.018 if main else .027)
    var billow:=sin(PI*u)*pow(maxf(0.,sin(PI*(v*.79+.13))),.72)*(1.-v*.43)
    return p+U*(h*lift)+d*(h*(.031*v+direction*span*shape*u))+side*(h*billow*(.086 if main else .068))

func _canvas(p:Vector3,d:Vector3,side:Vector3,h:float,main:bool) -> void:
    var canvas:="CutterLinen" if main else "CutterJib"
    for j in 18:
        var v0:=j/18.
        var v1:=(j+1.)/18.
        for k in 12:
            var u0:=k/12.
            var u1:=(k+1.)/12.
            var a:=_canvas_point(p,d,side,h,main,u0,v0)
            var b:=_canvas_point(p,d,side,h,main,u1,v0)
            var c:=_canvas_point(p,d,side,h,main,u1,v1)
            var e:=_canvas_point(p,d,side,h,main,u0,v1)
            _q(canvas,a,b,c,e)
    for v:float in [.237,.489,.747]:
        var seam:=PackedVector3Array()
        for k in 17:
            seam.append(_canvas_point(p,d,side,h,main,k/16.,v)+side*.007)
        _sweep("CutterStitch",seam,U,.013,.016)
    for edge:float in [.0,1.]:
        var leech:=PackedVector3Array()
        for j in 24:
            leech.append(_canvas_point(p,d,side,h,main,edge,j/23.))
        _sweep("CutterTrim",leech,U,.015,.015)
    var foot:=PackedVector3Array()
    for j in 17:
        foot.append(_canvas_point(p,d,side,h,main,j/16.,.0))
    _sweep("CutterTrim",foot,U,.021,.015)

# A stepped basalt promontory supports the great house. All of the low
# southern inlet, including the lift trail at x=-6.5, stays clear.
func _cliffs() -> void:
    var base:=Vector3(.0,-.14,-2.27)
    for j in 54:
        var a:=TAU*(float(j)/54.)
        var out:=_rad(a)
        var side:=_rad(a+PI*.5)
        var reach:=minf(11.9/maxf(.012,absf(out.x)),9.67/maxf(.012,absf(out.z)))
        var p:=base+out*reach
        var h:=_rng.randf_range(10.1,14.96)
        var radius:=_rng.randf_range(1.65,2.34)
        if p.z>6.:
            radius*=.68
            h=minf(h,9.613)
        _pillar(p,h,radius,j,side)
        var q:=p+out*_rng.randf_range(1.35,3.04)
        if q.z<6.54:
            var h2:=_rng.randf_range(3.2,9.8)
            _pillar(q,h2,radius*.81,j+1,side)
            if j%4==0: _bush(q+U*(h2-.12),.79,side)
    _rock_shelf()
    # Low outwash at the foot of the house. The glass lift occupies the far
    # western notch. Only the sea side of the east face can carry these reefs.
    for j in 21:
        var x:=-1.81+j*.812
        var foot:=Vector3(x,-.189,9.45+1.21*sin(j*.779))
        var y:=4.79+2.33*sin(j*.718)+1.8*cos(j*.66)
        var r:=.875+.307*sin(j*2.612)
        _pillar(foot,maxf(y,1.),r,j,X)
        if j%4==1:
            _rock_crown(foot+U*(maxf(y,1.)-.25),r*.707,.412,Z)
        var near:=foot+Z*(r+.9)+X*.285
        _pillar(near,1.3+.77*cos(.81*j),r*.69,j-1,Z)
        _arc("Lace",near+U*.203,X,Z,r*.89,.043,.008,-.64,.78,11)
    # Saltwater stacks away from the circulation route. Tiny crescents of
    # colored foam mark their contact with the sea rather than floating signs.
    for item in [[21.,43.,4.17,2.5],[25.,44.1,2.36,1.62],[51.,38.2,8.75,3.91],
            [51.,44.9,3.4,3.16],[64.,51.3,4.27,2.7],[-16.51,38.7,4.42,1.89],
            [-12.52,35.7,3.81,1.37],[-15.68,64.25,2.88,1.93],[68.3,133.,5.88,4.3],
            [73.,138.6,3.77,2.76],[43.,117.,1.91,1.39],[-49.,105.14,5.14,2.62],
            [9.7,105.6,1.32,1.96],[12.9,107.4,.84,1.29],[5.4,109.3,2.05,2.75]]:
        var p:=Vector3(item[0],-.07,item[1])
        var h:=float(item[2])
        var r:=float(item[3])
        _weathered_reef(p,h,r,int(h*17.))
        _weathered_reef(p+X*r-Z*r*.24,h*.48,r*.73,int(h*29.))
        # Salt-tolerant tufts break up the cap without hiding its silhouette.
        if h>3.2:
            _bush(p+U*h*.952+Vector3(.075*r,0.,-.13*r),.17*r,Z)
            if h>4.8:_bush(p+U*h*.921+Vector3(.23*r,0.,-.26*r),.095*r,X)
        # The sea now paints successive breakers at the base of these reefs;
        # unlike the old stationary arcs, they recede and dissolve offshore.
    _flush(_new_layer("Strata and surf"))

# The far peninsula is cut from a single set of cross-sections. Shared
# vertices keep each course unbroken, with rifts and recessed dark bedding.
# The terraces are shallow and salt-worn near the tide. Their tops carry
# sheltered growth, whereas the pines lean inland along the exposed ridge.
func _rock_shelf() -> void:
    var previous:=PackedVector3Array()
    var grades:=[.00,.042,.075,.147,.23,.247,.265,.278,.362,.441,.454,.47,.548,.63,.667,.71,.721,.754,.854,.922,.96,1.]
    var ledges:=[10.,9.41,7.98,7.64,7.29,7.16,5.19,5.69,5.43,4.26,3.86,3.49,4.22,4.13,3.91,2.85,2.06,2.48,2.16,1.86,.7,.14]
    var rock:=[0,1,2,2,3,2,0,1,2,3,1,0,1,2,3,1,0,1,2,3,4]
    for j in 201:
        var x:=-94.+j*.94
        var p:=Vector3(x,-.42,-34.7+2.36*sin(.184*x)+.62*sin(.59*x)+.39*cos(.77*x))
        var end:=1.-smoothstep(43.,95.,absf(x))
        var height:=(18.57+2.4*cos(.24*x)+.63*sin(.69*x)+3.12*sin(.099*x)+_rng.randf_range(-.24,.29))*end
        var cut:=clampf((cos(x*.92)+.41*sin(x*.53)-.92)*3.5,0.,1.)
        var t:=PackedVector3Array()
        for k in grades.size():
            var s:=float(grades[k])
            var z:=(float(ledges[k])+_rng.randf_range(-.29,.32))*end
            var dy:=.43*sin(x*.54+s*8.)+.27*cos(x*.29-s*11.)
            var tilt:=.79*sin(x*.31+s*6.)*(1.-s)
            var ledge:=p+X*tilt+U*(height*s+dy*end)+Z*(z-cut*(.8+.93*s))
            if k==0: ledge.y=-1.
            t.append(ledge)
            if k>0 and j>0:
                var stone:=int(rock[k-1])
                if cut>.73: stone=maxi(stone-1,0)
                elif (3*j+k)%9==1: stone=mini(stone+1,4)
                var cap:=(k==6 or k==10 or k==16 or k==20 or k==21)
                var tone:="Strata%d"%stone
                if cap and .59*cos(.431*x+k)+.41*sin(.217*x)>.046:
                    tone="Moss" if k<17 else ("Forest" if j%5 else "Leaf")
                _q(tone,previous[k-1],t[k-1],ledge,previous[k])
            if k in [6,16,20] and j%3==1 and end>.38 and sin(x*.64+k)>.23:
                _rock_crown(ledge-U*.14,.91+.21*cos(x),.57,Z)
        var summit:=t[-1]
        var high:=summit-Z*6.41+U*(.59+1.2*cos(x*.23))
        t.append(high)
        if j>0:
            _q("Moss" if j%7 else "Forest",previous[-2],summit,high,previous[-1])
        if end>.3:
            if j%2==0 or sin(.58*x)>.23: _rock_crown(summit-Z*.522,1.87,.66,Z)
            if sin(x*.117)+.57*cos(x*.21)>-.27 and j%3==1:
                _pine(summit-Z*_rng.randf_range(1.79,3.27)-U*.75,_rng.randf_range(4.16,7.89))
            if j%2==0:
                var foot:=t[2]+Vector3(.19,-1.94,2.4*_rng.randf_range(.35,1.37))
                foot.y=-.19
                var r:=_rng.randf_range(1.09,3.57)
                _pillar(foot,r*.87,r,j,X)
                if j%4==0:
                    _arc("Lace",foot+U*.237,X,Z,r*1.1,.092,.013,-.94,.92,11)
                    _arc("Lace",foot+U*.251,X,Z,r*1.21,.049,.009,-.47,.87,11)
        previous=t

# Bedrock is built from continuous uneven cross-sections. Wide upper
# shelves give way to undercut ledges and small fissures on the wet face.
func _weathered_reef(p:Vector3,h:float,r:float,seed:int)->void:
    var prev:=PackedVector3Array()
    const SEG:=40
    var grades:=[-.15,-.035,.052,.109,.163,.210,.245,.269,.310,.39,.445,.48,.515,.60,.677,.731,.76,.80,.865,.92,1.]
    var radii:=[1.16,1.13,1.01,.977,.915,.918,.867,.938,.92,.848,.828,.735,.777,.711,.653,.578,.626,.611,.512,.443,.038]
    for i:int in grades.size():
        var ring:=PackedVector3Array()
        var v:float=grades[i]
        var heading:=seed*.413
        var tilt:=Vector3(.13+.35*sin(heading),0.,-.19+.27*cos(heading*.83))
        var offset:=tilt*r*pow(maxf(v,0.),1.20)
        for j:int in SEG:
            var a:=TAU*j/SEG
            var d:=_rad(a)
            var base:=.135*sin(3.*a+.63*seed)+.095*cos(5.*a+.41*seed)+.048*sin(8.*a+v*.7+.29*seed)
            var seam:=maxf(0.,cos(4.*a+v*.59+seed)) 
            var recess:=.077*pow(seam,7.)*(.55+.45*cos(v*5.))
            # Freeze horizontal break lines on the lee side; a fault offsets
            # the sea-facing side only. Do not cut complete lathe-like rings.
            var shoulder:=smoothstep(-.66,.81,cos(a-heading*.69))
            var ncut:=.5+.5*sin(a*2.+heading+v*.61)
            var rough_r:float=lerpf(1.116-.69*maxf(0.,v),float(radii[i]),.30+.70*shoulder)
            if i==grades.size()-1:rough_r=.039
            var foot:float=r*maxf(.026,rough_r*(1.+base-recess-.072*ncut*maxf(v,0.)))
            var dip:=.12*cos(a-heading)+.055*cos(2.*a+heading)
            var dy:=h*(v+.029*sin(a*2.+seed)+.024*cos(3.*a+.36*seed)+dip*maxf(v,0.))
            ring.append(p+U*dy+offset+Vector3(d.x*1.12,0.,d.z*.79)*foot)
        if i>0:
            for j:int in SEG:
                var k:=(j+1)%SEG
                var tint:=clampi(1+floori(1.65*v+.51*sin(j*TAU/SEG*3.+seed)+.49*cos(6.*v+j*.10)),0,4)
                if i in [6,11,15] and sin(j*TAU/SEG*2.+seed+i*.48)>.41:tint=maxi(0,tint-1)
                _q("Strata%d"%tint,prev[j],prev[k],ring[k],ring[j])
                if i==grades.size()-1:
                    _t("Strata3",ring[j],ring[k],p+U*(h*1.006)+offset)
        prev=ring

func _pillar(p:Vector3,h:float,r:float,idx:int,side:Vector3) -> void:
    # Seven large fracture planes, each with two bevel transitions; this
    # keeps a broken outline without the repeated heptagonal extrusion.
    const SEG:=21
    var anchors:=PackedVector3Array()
    for k:int in 7:
        anchors.append(_rad(TAU*k/7.+idx*.41)*r*_rng.randf_range(.69,1.28))
    var corners:=PackedVector3Array()
    for k:int in SEG:
        var j:=floori(k/3.)
        var a:=anchors[j]
        var b:=anchors[(j+1)%7]
        var t:=float(k%3)/3.
        var c:=a.cubic_interpolate(b,anchors[(j+6)%7],anchors[(j+2)%7],t)
        corners.append(a.lerp(b,t).lerp(c,.7))
    var prev:=corners
    var layers:=[.075,.164,.226,.242,.263,.291,.381,.484,.542,.576,.659,.700,.727,.745,.821,.912,.965,1.]
    var width:=[1.04,1.008,.972,.917,.845,.925,.908,.864,.853,.895,.841,.786,.745,.812,.749,.623,.55,.424]
    var tone:=[0,1,2,1,0,2,2,2,1,2,3,2,1,2,2,3,3,4]
    for j:int in layers.size():
        var t:float=layers[j]
        var delta:=side*r*.34*t
        var row:=PackedVector3Array()
        for k:int in SEG:
            var a:=TAU*k/SEG
            var dip:=.028*sin(a+idx*.41)+.019*cos(2.*a+t*.71)
            var chip:=.034*cos(a*4.+idx+.88*t)+.018*cos(7.*a+idx*.27+1.8*t)
            row.append(corners[k]*(float(width[j])+chip)+U*h*(t+dip)+delta)
        for k:int in SEG:
            var b:=(k+1)%SEG
            var color:=clampi(int(tone[j])+floori(.6*sin(k*TAU/SEG*2.+idx)+.51),0,4)
            _q("Strata%d"%color,p+prev[k],p+prev[b],p+row[b],p+row[k])
            if j==layers.size()-1:
                _t("Moss" if h>2.63 else "Strata4",p+U*(h+.002)+delta,p+row[k],p+row[b])
        prev=row

# Wind-rounded crowns over the stepped strata.
func _rock_crown(p:Vector3,r:float,h:float,wind:Vector3) -> void:
    var skirt:=PackedVector3Array()
    var rim:=PackedVector3Array()
    var head:=PackedVector3Array()
    var offset:=_rng.randf_range(-.5,.5)
    for i in 9:
        var d:=_rad(TAU*i/9.+offset)
        var l:=r*_rng.randf_range(.78,1.11)
        var point:=Vector3(d.x,.0,d.z*.83)*l
        skirt.append(p+point*.72-U*h*.21)
        rim.append(p+point+U*h*_rng.randf_range(.08,.29)+wind*h*.118)
        head.append(p+point*.652+U*h*_rng.randf_range(.65,.84)+wind*h*.206)
    var top:=p+U*h+wind*h*.345
    for i in 9:
        var m:=(i+1)%9
        _t("Bog",p-U*h*.51,skirt[m],skirt[i])
        _q("Fir",skirt[i],skirt[m],rim[m],rim[i])
        _q("Forest" if i%3 else "Moss",rim[i],rim[m],head[m],head[i])
        _t("Leaf" if i%4 else "NewLeaf",top,head[i],head[m])

func _bush(p:Vector3,r:float,axis:Vector3) -> void:
    for k in 12:
        var a:=TAU*.618*k
        var q:=p+_rad(a)*r*.42
        var d:=_rad(a+.42)
        var tip:=q+(axis*.38+d*.73+U*_rng.randf_range(.31,1.))*r
        var mid:=q.lerp(tip,.51)
        var tangent:=_rad(a+PI*.5)*r*.33
        _q("Forest",q,mid+tangent,tip,mid+U*.16*r)
        _q("Leaf" if k%3 else "NewLeaf",q,mid+U*.16*r,tip,mid-tangent)

func _pine(p:Vector3,h:float) -> void:
    var toe:=p+U*h*.36+X*h*.04
    var bent:=p+U*h*.61+X*h*.13
    var tip:=p+U*h*.93+X*h*.089
    _tube("Spar",p,toe,.152,.103,6)
    _tube("Spar",toe,bent,.103,.081,6)
    _tube("Spar",bent,tip,.081,.028,6)
    for k in 7:
        var d:=_rad(k*2.399+sin(p.x))
        var a:=toe.lerp(tip,.04+.106*k)
        var b:=a+d*h*(.22-.018*k)+U*h*.11+X*.16
        _bar("Spar",a,b,.052)
        _rock_crown(b,h*(.20-.009*k),h*_rng.randf_range(.076,.135),X)
    _rock_crown(tip,h*.159,h*.134,X)


# The opening tide mirror is a genuine open well. The floor is not an opaque
# plane beneath a clear overlay, which would conceal any mirrored geometry.
func _hall_floor() -> void:
    var radius:=7.258
    var limits:=[Vector2(-12.5,-12.5),Vector2(-12.5,8.),Vector2(12.5,8.),Vector2(12.5,-12.5)]
    var angles:=PackedFloat32Array()
    for j in 168: angles.append(TAU*j/168.)
    for corner in limits: angles.append(fposmod(atan2(corner.x,corner.y),TAU))
    angles.sort()
    for j in angles.size():
        var a:=_rad(angles[j])
        var b:=_rad(angles[(j+1)%angles.size()])
        var ar:=minf(12.50/maxf(.0001,absf(a.x)),(8. if a.z>.0 else 12.50)/maxf(.0001,absf(a.z)))
        var br:=minf(12.50/maxf(.0001,absf(b.x)),(8. if b.z>.0 else 12.50)/maxf(.0001,absf(b.z)))
        var p:=HALL+U*.002
        _q("Porcelain",p+a*radius,p+a*ar,p+b*br,p+b*radius)
        _q("Ink",p+a*radius,p+b*radius,p+b*radius-7.84*U,p+a*radius-7.84*U)
        if j%7==0 and ar>7.671:
            _bar("Frame",p+a*7.67+U*.001,p+a*(ar-.015)+U*.001,.002,.014)
    _plane("01 • the silver basin",HALL,Vector2.ONE*radius*2.,_pool)
    _disc("Ink",HALL-U*7.85,radius,.14,U,144)
    for strip in [["Ink",7.31,.13],["Gold",7.23,.037],["Ivory",7.48,.28],["Brass",7.632,.019],["Ribbon",7.666,.015]]:
        _ring(strip[0],HALL+U*.006,strip[1],strip[2],.012,168)
    for j in 60:
        var a:=TAU*j/60
        var d:=_rad(a)
        var big:=j%5==0
        _bar("Brass" if not big else "GoldLeaf",HALL+U*.007+d*(6.82 if big else 7.02),
             HALL+U*.007+d*7.19,.012,.071 if big else .015)
        if big:
            _arc("GoldLeaf",HALL+U*.006,X,Z,6.764,.014,.009,a-.028,a+.028,6)
    var c:=HALL
    _disc("Frame",c+U*.019,2.079,.038,U,128)
    _disc("Bog",c+U*.039,1.989,.008,U,128)
    _disc("Ivory",c+U*.072,1.474,.076,U,128)
    _ring("Ivory",c+U*.052,2.03,.110,.077,128)
    _ring("Gold",c+U*.092,2.051,.025,.008,128)
    _ring("Ribbon",c+U*.047,2.086,.016,.027,128)
    _ring("Gold",c+U*.109,1.403,.017,.006,128)
    _ring("Brass",c+U*.109,1.368,.007,.005,128)
    _ring("Turquoise",c+U*.068,1.466,.028,.037,128)
    _ring("GoldLeaf",c+U*.004,2.239,.016,.004,128)
    # Set the 10.4 m reflecting wall further down than the lowest reflected hair.
    _disc("Frame",c-U*.082,1.473,.055,U,96)
    _ring("Ribbon",c-U*.047,2.086,.016,.027,92)
    _flush(_new_layer("01 • A plinth on water"))
    _ring("Bog",HALL+U*.039,1.73,.496,.013,132)
    _ring("Brass",HALL+U*.042,1.979,.022,.029,132)
    _ring("Brass",HALL+U*.042,1.483,.022,.029,132)
    for i in 382:
        var d:=_rad(TAU*(i+_rng.randf_range(.01,.9))/382.)
        var p:=HALL+d*_rng.randf_range(1.525,1.936)+U*.047
        _forget(p,d,_rng.randf_range(.177,.431),_rng.randf_range(.034,.067))
    var flowers:=_piece("01 • Myosotis",HALL,0.,29.)
    _mirrors[1]=_new_layer("01 • Beneath the dial")
    _pads[1]=HALL
    _item(1,HALL+Vector3(0,.21,-1.85),"勿忘我花环","沿水池绕半圈，花环另一侧就会让出艾拉的倒影。近看，蓝花瓣中间还有一点黄。",
        HALL+Vector3(-.61,.71,-2.89),HALL+Vector3(-.27,.292,-1.82),2.8,flowers)
    _item(1,HALL+Vector3(1.71,.32,.9),"浅水与刻度","较长的刻线每五格出现一次。隔着水池站到圆窗正前方，刻线和艾拉的倒影会落在一起。",
        HALL+Vector3(2.855,2.55,-4.51),HALL+Vector3(.0,-4.24,-.21))

func _forget(p:Vector3,d:Vector3,h:float,r:float) -> void:
    var s:=d.cross(U)
    var crown:=p+U*h+s*_rng.randf_range(-.074,.074)+d*_rng.randf_range(-.061,.061)
    var n:=(U+d*_rng.randf_range(-.49,1.69)+s*_rng.randf_range(-1.1,1.1)).normalized()
    var dx:=(s-n*s.dot(n)).normalized()
    var dy:=n.cross(dx)
    var hue:String=["Bell","Meadow","Petal","Bell","Meadow"][_rng.randi_range(0,4)]
    _q("Fir",p-s*.005,p+s*.005,crown+s*.0026,crown-s*.0026)
    for side:float in [-1.,1.]:
        var start:=p.lerp(crown,.22+.08*side)
        var end:=start+U*h*.29+dx*side*r*1.45-d*r*.73
        var mid:=start.lerp(end,.51)
        _q("Leaf" if side>0 else "Forest",start,mid+dy*.033,end,mid-dy*.033)
    var rot:=_rng.randf()*TAU
    for j in 5:
        var f:=rot+TAU*j/5.
        var ray:=(dx*cos(f)+dy*sin(f))*r
        var v:=n.cross(ray)
        var tip:=crown+ray*.88+n*r*.263
        var base:=crown+ray*.42+n*r*.136
        _q(hue,crown,base-v*.278,tip-v*.364,tip+ray*.165)
        _q(hue,crown,tip+ray*.165,tip+v*.365,base+v*.278)
    var center:=crown+n*.013
    _q("Pollen",center-dx*r*.205,center-dy*r*.205,center+dx*r*.205,center+dy*r*.205)

func set_sculpture(id:int,model:Node3D) -> void:
    if not _mirrors.has(id): return
    var layer:Node3D=_mirrors[id]
    for child in layer.get_children():
        layer.remove_child(child)
        child.queue_free()
    if not is_instance_valid(model) or not model.is_inside_tree(): return
    var pivot:Vector3=_pads[id]
    var refl:=Transform3D(MIRROR,U*2.*pivot.y)
    for raw in model.find_children("*","MeshInstance3D",true,false):
        var src:=raw as MeshInstance3D
        if not src.visible or src.mesh==null: continue
        var rem:=MeshInstance3D.new()
        rem.name="Reflected_"+str(src.name)
        rem.mesh=src.mesh
        rem.material_override=src.material_override
        rem.material_overlay=src.material_overlay
        rem.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        # Actual geometry, same pigments and local detail, never a portrait card.
        for i in src.get_surface_override_material_count():
            var m:=src.get_surface_override_material(i)
            if m!=null: rem.set_surface_override_material(i,m)
        rem.transform=refl*global_transform.affine_inverse()*src.global_transform
        rem.visibility_range_end=27.
        rem.visibility_range_end_margin=2.
        layer.add_child(rem)

func _vault(z:float,a:float) -> Vector3:
    return Vector3(12.59*cos(a),29.16+6.17*sin(a)+.63*sin(.152*(z+12.5)),z)

func _hall() -> void:
    # The stone courses carry the roof and enclose the mirror well. Keep the
    # vertical elevator and its sea lane clear at the south-west corner.
    for item in [[Vector3(0,13.83,7.645),Vector3(24.91,8.28,.62)],
                 [Vector3(0,13.6,-12.13),Vector3(24.91,8.75,.62)],
                 [Vector3(12.13,13.7,-2.25),Vector3(.62,8.52,19.71)],
                 [Vector3(-12.13,13.7,-2.25),Vector3(.62,8.52,19.71)]]:
        _box("BlueSteel",item[0],item[1])
    _box("Ink",Vector3(0,9.62,-2.25),Vector3(25.02,.17,20.44))
    for y:float in [15.87,17.23,17.71]:
        _box("Porcelain",Vector3(0,y,7.897),Vector3(25.10,.27,.212))
        _box("Ribbon",Vector3(0,y-.126,8.015),Vector3(25.09,.029,.028))
        for s:float in [-1.,1.]:
            _box("Frame",Vector3(12.46*s,y,-2.25),Vector3(.092,.21,20.34))
    # Backward route to the dark threshold: no facing boards, signs or
    # colliders inside the exact 3.20 x 2.70 m opening at the upper level.
    for s:float in [-1.,1.]:
        _wall(Vector3(1.607*s,18,-12.5),Vector3(12.50*s,18,-12.5),12.)
    _wall(Vector3(-1.61,18,-12.5),Vector3(1.61,18,-12.5),4.232)
    _wall(Vector3(-1.61,24.951,-12.5),Vector3(1.61,24.951,-12.5),5.05)
    _wall(Vector3(-12.5,18,-12.5),Vector3(-12.5,18,8.),12.)
    _wall(Vector3(12.5,18,-12.5),Vector3(12.5,18,-2.75),12.)
    _wall(Vector3(12.5,18,2.75),Vector3(12.5,18,8.),12.)
    _wall(Vector3(-12.5,18,8),Vector3(-11.9,18,8),12.)
    _wall(Vector3(-7.6,18,8),Vector3(12.5,18,8),12.)
    # Narrow ribs with double reveals reverse into the external loggia. The
    # middle pair split around the east arch, leaving the actual through-path.
    var bays:=[-12.50,-9.475,-6.45,-3.425,3.425,5.713,8.]
    for j in bays.size():
        var z:=float(bays[j])
        var span:=PackedVector3Array()
        var inlay:=PackedVector3Array()
        var edge:=PackedVector3Array()
        for k in 53:
            var a:=PI*k/52.
            var p:=_vault(z,a)
            var d:=Vector3(cos(a),sin(a),0)
            span.append(p)
            inlay.append(p-d*.332)
            edge.append(p-d*.383)
        _sweep("Ivory",span,Z,.398,.70)
        _sweep("Brass",inlay,Z,.268,.105)
        _sweep("Ribbon",edge,Z,.082,.028)
        for s:float in [-1.,1.]:
            var foot:=Vector3(s*12.36,18,z)
            var rail:=PackedVector3Array()
            var groove:=PackedVector3Array()
            for k in 17:
                var t:=k/16.
                var p:=foot+U*11.16*t+X*s*(.23*t-.141*sin(t*PI))
                rail.append(p)
                groove.append(p-X*s*(.342-.047*t))
            _sweep("Ivory",rail,Z,.61,.686,.81)
            _sweep("Gold",groove,Z,.134,.038,.71)
            for signum:float in [-1.,1.]:
                if (j==0 and signum<0) or (j==bays.size()-1 and signum>0): continue
                var strut:=PackedVector3Array()
                for k in 13:
                    var t:=k/12.
                    strut.append(foot+U*(5.91+4.69*t)+Z*signum*1.016*t*t-X*s*.184)
                _sweep("Porcelain",strut,X,.278,.273,.53)
        if j==0: continue
        var z0:=float(bays[j-1])
        var layers:=ceili((z-z0)/1.62)
        for strip in layers:
            var a0:=lerpf(z0,z,float(strip)/layers)
            var a1:=lerpf(z0,z,float(strip+1)/layers)
            for k in 26:
                var f:=PI*k/26.
                var g:=PI*(k+1)/26.
                _q("Ice" if (j+k)%7 else "Frost",_vault(a0,f),_vault(a0,g),_vault(a1,g),_vault(a1,f))
                if k%3==1: _bar("Frame",_vault(a0,f),_vault(a1,f),.048,.047)
            for s:float in [-1.,1.]:
                var jump:=s>0 and j==4
                var p0:=Vector3(12.596*s,24.01 if jump else 18.04,a0)
                var p1:=Vector3(p0.x,p0.y,a1)
                var p2:=Vector3(p1.x,29.241,a1)
                var p3:=Vector3(p0.x,29.241,a0)
                _q("Ice",p0,p1,p2,p3)
                _bar("Frame",p0,p3,.056,.061,X)
                if not jump:
                    _bar("Porcelain",p0-X*s*.25+U*.124,p1-X*s*.25+U*.124,.28,.61)
                    _bar("Brass",p0-X*s*.30+U*.281,p1-X*s*.30+U*.281,.034,.27)
        # The backing of the curved roof is framed by open lunettes.
    for z:float in [-12.501,8.001]:
        for k in 44:
            var a:=PI*k/44.
            var b:=PI*(k+1)/44.
            var p:=_vault(z,a)
            var q:=_vault(z,b)
            var u:=Vector3(p.x,29.16,z)
            var v:=Vector3(q.x,29.16,z)
            _q("Frost",u,v,q,p)
            if k%3==1: _bar("Porcelain",u,p,.082,.058,Z)
    # The upper landing enters from a dark corridor. The central ribs are
    # interrupted instead of painting a black patch over the rear stone.
    for s:float in [-1.,1.]:
        _box("BlueSteel",Vector3(7.118*s,23.52,-12.614),Vector3(11.024,11.32,.207))
    _box("BlueSteel",Vector3(0,20.044,-12.614),Vector3(3.22,4.368,.207))
    _box("BlueSteel",Vector3(0,27.073,-12.614),Vector3(3.22,4.244,.207))
    for j in 42:
        var x:=(float(j)-20.5)*.579
        var mat:="Frame" if j%3 else "Brass"
        if absf(x)<1.62:
            _box(mat,Vector3(x,20.13,-12.445),Vector3(.029,4.159,.099))
            _box(mat,Vector3(x,26.997,-12.445),Vector3(.029,4.028,.099))
        else: _box(mat,Vector3(x,23.55,-12.445),Vector3(.029,10.97,.099))
    _box("Ink",Vector3(0,26.12,-12.282),Vector3(5.372,1.78,.166))
    _box("Brass",Vector3(0,26.992,-12.15),Vector3(5.42,.065,.18))
    _box("Ribbon",Vector3(0,26.999,-12.023),Vector3(5.41,.028,.052))
    _label("I S L A   /   8 1 9 2 0",Vector3(0,26.12,-12.169),Z,.236,"f5d8ad")
    # Borrowed light on the next two thresholds. No transom runs below the
    # specified pedestrian clearances of 5.5 m and 4.5 m respectively.
    _frame_portal(Vector3(12.485,18,0),Z,-X,2.75,5.50)
    _frame_portal(Vector3(-9.75,18,8),X,-Z,2.15,4.50)
    _label("02  搭档初成",Vector3(12.202,23.797,0),-X,.215,SIGNAGE.LIGHT,4.6)
    _label("08  黄昏游园",Vector3(-9.75,22.793,7.718),-Z,.184,SIGNAGE.GOLD,3.8)
    for r in [[6.27,30.67,.123],[4.64,31.86,.102],[3.07,32.81,.076]]:
        var c:=Vector3(0,r[1],-1.08)
        var rad:=float(r[0])
        var w:=float(r[2])
        _ring("Ivory",c,rad,w*1.67,w,144)
        _ring("Ribbon",c-U*w*.6,rad,w*1.307,w*.32,144)
        _ring("Brass",c,rad-w*.86,w*.26,w*.7,144)
        for k in 8:
            var p:=c+_rad(TAU*(k+.5)/8.)*rad
            var high:=29.16+6.14*sqrt(1.-pow(p.x/12.59,2.))
            _bar("Frame",p,Vector3(p.x,high,p.z),.015,.014,X)
            _bar("Gold",p,p+U*.37,.041,.041,X)
    _flush(_new_layer("01 • The vaulted gallery"))

# The shell can be read at two scales. On the landward descent, small
# bronze reveals and opal pendants catch along the vertical ribs. At sea,
# recesses, projecting fins and bowed corbels keep the clock legible at 70 m.
func _cornice() -> void:
    for s:float in [-1.,1.]:
        var x:=12.257*s
        var inward:=-X*s
        for h in [[28.689,.107,.24,"Frame"],[28.799,.039,.303,"Gold"],
                  [28.957,.273,.408,"Ivory"],[29.111,.066,.489,"Brass"]]:
            _bar(h[3],Vector3(x,h[0],-12.409),Vector3(x,h[0],7.923),h[1],h[2])
        for z:float in [-9.475,-6.45,-3.425,3.425,5.713]:
            var core:=Vector3(x,18,z)
            var p:=core+inward*.283
            _box("Frame",core+U*.429,Vector3(.571,.827,.682))
            _box("Ivory",core+U*.881,Vector3(.632,.144,.73))
            _box("Gold",core+U*.968,Vector3(.66,.047,.736))
            _box("Brass",core+U*10.401,Vector3(.531,.084,.726))
            _box("Porcelain",core+U*10.566,Vector3(.66,.254,.779))
            _box("Ribbon",core+U*10.431,Vector3(.586,.045,.769))
            for k:float in [-1.,1.]:
                var f:=p+Z*k*.212+inward*.109
                _bar("Porcelain",f+U*.947,f+U*8.864,.084,.098,Z)
                _bar("Brass",f+inward*.061+U*1.12,f+inward*.061+U*8.72,.026,.026,Z)
            # A narrow glowing spindle, set above the visitor's head and
            # behind the outside edge of the descending ramp.
            var cord:=p+U*10.332+inward*.445
            _bar("Brass",p+U*10.332,cord,.061,.074)
            var neck:=cord-U*(1.31+.45*cos(.531*z))
            _tube("Frame",cord,neck,.014,.019,7)
            _tube("Gold",neck,neck-U*.234,.069,.119,9)
            _tube("Opal",neck-U*.21,neck-U*1.236,.166,.064,9,false)
            _tube("Ribbon",neck-U*.217,neck-U*1.21,.066,.039,10)
            _tube("Brass",neck-U*1.172,neck-U*1.371,.089,.009,10)
        for seg in [[-12.4,-3.51],[3.51,7.92]]:
            var p:=Vector3(x,18.02,seg[0])
            var q:=Vector3(x,18.02,seg[1])
            for step in [[.136,.166,.31,"Frame"],[.249,.049,.419,"Ribbon"],[.318,.106,.44,"Ivory"]]:
                _bar(step[3],p+U*float(step[0]),q+U*float(step[0]),step[1],step[2])
    # A translucent blue transom under a continuous terraced molding.
    for z:float in [8.18,-12.626]:
        var dir:=1. if z>0 else -1.
        var c:=Vector3(0,29.25,z)
        _bar("Ivory",c-X*12.662,c+X*12.662,.214,.329)
        _bar("Brass",c-X*12.731+Z*dir*.17+U*.098,c+X*12.731+Z*dir*.17+U*.098,.064,.103)
        _bar("Ribbon",c-X*12.521+Z*dir*.178-U*.091,c+X*12.521+Z*dir*.178-U*.091,.033,.055)
        for i in 12:
            var a:=Vector3(-11.612+i*2.111,29.383,z)
            var t:=(a.x/12.59)
            var h:=6.05*sqrt(1.-t*t)
            var peak:=a+U*h
            _bar("Brass",a,peak,.054,.063,Z)
            _bar("GoldLeaf",a+Z*.04*dir,a+U*minf(h,.24+.31*absf(t))+Z*.04*dir,.052,.089,Z)
    _flush(_new_layer("01 • Clerestory"))

func _seaward() -> void:
    # Quay behind the lift. The relief is structural, not a rectangular wall
    # wrapped around the glass well. All lower brackets clear the return dock.
    for i in 9:
        var x:=-6.48+i*2.308
        var p:=Vector3(x,9.78,8.01)
        _box("Ink",p+U*2.996,Vector3(2.15,5.95,.226))
        for j in 4:
            var m:=p+X*(j-1.5)*.479+U*.354+Z*.162
            _bar("BlueSteel",m,m+U*4.87,.069,.369,Z)
            _bar("Frame",m+Z*.044,m+U*4.82+Z*.044,.025,.017,Z)
        for j in 7:
            var h:=1.85+j*.439
            _bar("Frame",p+U*h-X*.969+Z*.21,p+U*h+X*.969+Z*.21,.102,.093)
        for k:float in [-1.,1.]:
            var z:=p+X*.983*k+Z*.294+U*5.411
            _bar("Porcelain",z-U*1.019,z-X*k*.587,.094,.169,Z)
            _bar("GoldLeaf",z-X*.493*k+U*.146,z-X*.874*k+U*.146,.044,.04)
        if i<8:
            var b:=p+X*1.154+Z*.219
            _bar("BlueSteel",b,b+U*5.839,.472,.264,Z)
            _bar("Brass",b+Z*.244+U*1.932,b+Z*.244+U*4.86,.057,.053,Z)
            _sweep("Porcelain",PackedVector3Array([b+U*3.14,b+Z*.04+U*4.08,b+Z*.19+U*4.81,
                b+Z*.448+U*5.317,b+Z*.778+U*5.813]),X,.264,.39,1.05)
    _box("Ivory",Vector3(2.761,15.666,8.534),Vector3(20.662,.178,1.161))
    _box("Brass",Vector3(2.761,15.772,9.045),Vector3(20.662,.068,.206))
    _box("Ribbon",Vector3(2.761,15.612,9.139),Vector3(20.662,.031,.034))
    for i in 41:
        var c:=Vector3(-7.09+i*.497,15.817,8.194)
        _bar("Frame",c,c+U*1.259,.063,.064,X)
        if i%3==0: _bar("Brass",c+Z*.069,c+Z*.069+U*1.24,.029,.139,X)
    for side:float in [-1.,1.]:
        # Two stepped pilasters have deep shadow gaps and a face of porcelain
        # reeds, a quiet inverse of the warm brass organ pipes in the gallery.
        var b:=Vector3(6.454*side,18.02,8.233)
        _box("Frame",b+U*5.576,Vector3(1.975,11.212,.13))
        _box("BlueSteel",b+U*5.453,Vector3(1.598,10.534,.196))
        for j in 7:
            var o:=b+X*(j-3)*.214+Z*.135
            var h:=9.237+.119*absf(j-3)
            _bar("Ivory",o+U*.955,o+U*h,.134,.105,X)
            _bar("Gold",o+U*h+Z*.078,o+U*10.118+Z*.078,.045,.064,X)
            _bar("Brass",o+U*.94+Z*.048,o+U*(1.868+j*.247)+Z*.048,.062,.073,X)
        for s:float in [-1.,1.]:
            var x:=b+X*s*.944+Z*.176
            _bar("Ivory",x,x+U*11.182,.251,.338,Z)
            _bar("Brass",x+Z*.145,x+U*11.182+Z*.145,.055,.111,Z)
        for m in [[.118,2.36,.24,"Ivory"],[.334,2.23,.192,"Gold"],[.586,2.16,.289,"Porcelain"],
                [.808,2.06,.074,"Brass"],[10.33,2.03,.11,"Brass"],[10.53,2.14,.265,"Porcelain"],
                [10.75,2.21,.133,"Gold"],[10.977,2.348,.262,"Ivory"]]:
            _box(m[3],b+U*float(m[0])+Z*.182,Vector3(m[1],m[2],.49))
        # Four filigreed spandrels, each only in the margin of the actual
        # square aperture; even from the sides nothing cuts across its glass.
        for signum:float in [-1.,1.]:
            var origin:=WINDOW+Z*.203
            var u:=X*side
            var v:=U*signum
            var outer:=origin+(u+v)*5.188
            _q("Porcelain",outer,outer-u*3.387,origin+(u+v)*3.973,outer-v*3.387)
            _bar("Brass",outer,outer-u*3.673,.055,.055,Z)
            _bar("Brass",outer,outer-v*3.673,.055,.055,Z)
            for j in 3:
                var p:=outer-(u+v)*(.167+.204*j)+Z*.069
                var w:=2.694-.649*j
                _bar("Gold" if j==1 else "Frame",p,p-u*w,.063,.062,Z)
                _bar("Gold" if j==1 else "Frame",p,p-v*w,.063,.062,Z)
            var pin:=outer-(u+v)*.852+Z*.076
            _disc("Brass",pin,.347,.088,Z,24)
            _disc("Ink",pin+Z*.057,.263,.063,Z,24)
            _q("GoldLeaf",pin+U*.226+Z*.096,pin+X*.124+Z*.096,pin-U*.226+Z*.096,pin-X*.124+Z*.096)
    # An open fan above the lift, similarly readable from behind. The bridges
    # stay transparent; this motif never repeats the circular opening itself.
    for dir:float in [-1.,1.]:
        var at:=Vector3(-9.761,23.193,8.04+dir*.172)
        _box("BlueSteel",at+U*.741,Vector3(4.206,1.517,.061))
        _bar("Brass",at-X*2.132+Z*dir*.087,at+X*2.132+Z*dir*.087,.096,.093)
        _bar("Brass",at-X*2.132+Z*dir*.087+U*1.491,at+X*2.132+Z*dir*.087+U*1.491,.083,.096)
        var prev:=Vector3.ZERO
        for k in 17:
            var f:=-PI*.5+k*PI/16.
            var end:=at+Z*.092*dir+U*1.39*cos(f)+X*1.949*sin(f)
            _bar("Brass" if k%2 else "Gold",at+Z*.092*dir,end,.036,.032,Z)
            if k>0: _bar("GoldLeaf",prev,end,.049,.043,Z)
            prev=end
        _disc("Brass",at+Z*.139*dir+U*.064,.249,.141,Z,28)
        _disc("Ribbon",at+Z*.222*dir+U*.064,.148,.062,Z,28)
    for i in 5:
        var p:=Vector3(-11.787+i*1.007,24.772,8.019)
        _bar("Frame",p,p+U*4.362,.048,.047,X)
        _bar("Gold",p+U*3.164,p+U*4.362,.087,.062,X)
    _flush(_new_layer("01 • Seaward facade"))

func _frame_portal(c:Vector3,side:Vector3,inward:Vector3,half:float,h:float) -> void:
    for s:float in [-1.,1.]:
        var a:=c+side*s*(half+.178)
        _bar("Ivory",a,a+U*(h+.57),.35,.406,side)
        _bar("Gold",a+inward*.208,a+inward*.208+U*(h+.57),.08,.043,side)
        _bar("Ribbon",a-side*s*.165+inward*.192,a-side*s*.165+inward*.192+U*h,.035,.047,side)
    var d:=side*(half+.334)
    _bar("Ink",c+U*(h+.284)-d,c+U*(h+.284)+d,.57,.43)
    _bar("Ribbon",c+U*(h+.028)-d+inward*.23,c+U*(h+.028)+d+inward*.23,.035,.057)
    _bar("Gold",c+U*(h+.577)-d,c+U*(h+.577)+d,.081,.51)


func _oculus() -> void:
    # The centre is genuinely open. The nearest decorative tick is outside the
    # projection of the far wheel: silhouettes remain visible from both sides.
    var c:=WINDOW
    var span:=5.344
    for j in 176:
        var a:=_circle(TAU*j/176.)
        var b:=_circle(TAU*(j+1)/176.)
        var f:=span/maxf(absf(a.x),absf(a.y))
        var g:=span/maxf(absf(b.x),absf(b.y))
        _q("Ivory" if j%22 else "Porcelain",c+a*GLAZING,c+b*GLAZING,c+b*g,c+a*f)
        _q("Ivory",c+a*GLAZING+Z*.132,c+a*f+Z*.132,c+b*g+Z*.132,c+b*GLAZING+Z*.132)
        _q("Frame",c+a*GLAZING,c+a*GLAZING+Z*.132,c+b*GLAZING+Z*.132,c+b*GLAZING)
    _box("Ivory",Vector3(0,18.233,8.058),Vector3(10.698,.477,.197))
    _box("Porcelain",Vector3(0,29.166,8.059),Vector3(10.698,.043,.197))
    for s:float in [-1.,1.]:
        var near:=c-Z*.067
        _bar("Ivory",Vector3(5.623*s,18,8.012),Vector3(5.623*s,29.126,8.012),.573,.56,X)
        _bar("Brass",Vector3(5.478*s,18,7.715),Vector3(5.478*s,29.126,7.715),.132,.061,X)
        _box("Ivory",Vector3(s*6.752,23.57,8.058),Vector3(1.684,11.14,.305))
        _box("Frost",Vector3(s*6.702,24.16,7.863),Vector3(1.35,9.11,.014))
        for u in 7:
            var x:=(6.081+u*.197)*s
            var y0:=19.57+u*.34
            _bar("Brass" if u%3 else "Gold",Vector3(x,y0,7.81),Vector3(x,28.41,7.81),.031,.063,X)
            _disc("Ribbon",Vector3(x,y0,7.789),.042,.099,Z,10)
        var p:Vector3=near+X*s*4.236+U*3.02
        var q:Vector3=near+X*s*5.376+U*4.65
        _bar("Gold",p,q,.083,.051,Z)
        _disc("Turquoise",q,.123,.037,Z,32)
    _box("Ice",Vector3(-9.741,26.95,7.993),Vector3(4.42,4.315,.032))
    _box("Ivory",Vector3(-9.741,23.899,8.041),Vector3(4.39,1.736,.136))
    _box("Frost",Vector3(9.953,23.54,7.993),Vector3(5.01,11.13,.043))
    for k in 4:
        var x:=8.095+k*1.351
        _bar("Frame",Vector3(x,18,8),Vector3(x,29.122,8),.072,.107,X)
    _flush(_new_layer("01 • The sun wall"))
    # Double-sided, enamel-edged chapter wheel. The twelve hour jewels sit on
    # a continuous indigo flange. No imitation central hands or fake background.
    var numerals:Array[Label3D]=[]
    for s:float in [-1.,1.]:
        var d:=Z*s
        var p:=c+Z*.056+d*.154
        _arc("Ink",p,X,U,4.954,.535,.182,.0,TAU,180)
        _arc("Gold",p+d*.104,X,U,4.671,.062,.098,.0,TAU,180)
        _arc("Ribbon",p+d*.172,X,U,4.704,.015,.032,.0,TAU,180)
        _arc("Brass",p+d*.138,X,U,5.179,.043,.082,.0,TAU,180)
        _arc("GoldLeaf",p+d*.127,X,U,5.229,.021,.058,.0,TAU,180)
        _arc("Porcelain",p+d*.048,X,U,5.278,.058,.049,.0,TAU,180)
        for j in 120:
            var a:=TAU*j/120.
            var major:=j%10==0
            var mid:=j%5==0
            var tick:=_circle(a)
            var inn:=4.748 if major else (4.814 if mid else 4.877)
            var out:=5.013 if major else (5.043 if mid else 4.968)
            var o:=p+d*.126
            _bar("GoldLeaf" if mid else "Porcelain",o+inn*tick,o+out*tick,.037,.058 if major else (.037 if mid else .017),Z)
            if not major: continue
            var left:=_circle(a-PI*.5)
            var gem:=o+tick*5.084+d*.053
            var radius:=.099 if j%30==0 else .062
            _q("Ribbon",gem+tick*radius,gem-left*radius*.7,gem-tick*radius,gem+left*radius*.7)
            _arc("Gold",o,X,U,5.336,.095,.111,a+.036,a+TAU/12.-.036,18)
            _arc("Halo",o+d*.062,X,U,5.337,.026,.029,a+.041,a+TAU/12.-.041,18)
            if j%30==0:
                var num:=posmod(roundi(s*j/10.),12)
                var np:=p+d*.253+tick*4.873
                _disc("Ink",np,.172,.091,Z,30)
                numerals.append(_label("%02d"%(12 if num==0 else num),np+d*.058,d,.141,"ffdeb1"))
    var dial:=_piece("01 • The hour aperture",c)
    for numeral in numerals: numeral.reparent(dial,true)
    # A long crescent of thirteen inset stars, one for each gallery chapter.
    for i in 13:
        var a:=lerpf(-1.15,1.15,i/12.)
        var star:=c+_circle(a)*5.57-Z*.122
        var size:=.077 if i%3 else .109
        _disc("Brass",star+Z*.04,size*.613,.152,Z,10)
        _disc("Ribbon",star-Z*.046,size*.411,.048,Z,10)
        _q("Gold",star-X*size*.41,star+U*size,star+X*size*.41,star-U*size)
        _q("GoldLeaf",star-X*size,star+U*size*.397,star+X*size,star-U*size*.397)
        if i>0:
            var prev:=c+_circle(a-2.30/12.)*5.57-Z*.117
            _bar("Brass",prev,star,.009,.011,Z)
    var pins:=_piece("01 • Thirteen pins",c+U*4.075)
    pins.set_meta("portrait_pitch",10.)
    _item(1,Vector3(0,19.1,7.759),"两重圆心","近处的圆窗不动，远处的摩天轮在转。沿弧道走几步，两只圆心就错开了。",
        EYE,WINDOW,3.21,dial)
    _item(1,Vector3(-6.18,19.71,7.778),"十三枚星钉","上弧的十三枚小星对应记忆回廊。抬头时能看到它们连成一条细线。",
        Vector3(0,24.991,-.81),WINDOW+U*4.271,2.7,pins)
    # A restrained version of the luminous window casts back into the lens
    # of the mirror. The sculpture reflection itself is generated by set_sculpture.
    var lower:=Vector3(0,12.19,6.97)
    _arc("BlueSteel",lower,X,U,4.91,.451,.072,.0,TAU,144)
    _arc("GoldLeaf",lower-Z*.084,X,U,4.69,.031,.017,.0,TAU,144)
    for j in 60:
        var n:=_circle(TAU*j/60.)
        _bar("Gold",lower-Z*.09+n*4.736,lower-Z*.09+n*4.996,.017,.038,Z)
    _flush(_new_layer("01 • The lower arc"),27.)


# 08. The boardwalk uses steel shoes with wooden board ends, grooved steps
# flush with the plate and a relief of the wheel laid into the landing zone.
func _deck() -> void:
    # Break the steel backing and five rows of cedar at a real observation
    # aperture between the bollard lights, not a blue decal glued to a floor.
    var opening:=Vector3(7,1.73,80.205357)
    _box("Ink",Vector3(5.5,1.73,71.767857),Vector3(29.,.386,15.535714))
    _box("Ink",Vector3(5.5,1.73,87.4375),Vector3(29.,.386,13.125))
    _box("Ink",Vector3(-1.715,1.73,opening.z),Vector3(14.57,.386,1.339286))
    _box("Ink",Vector3(14.215,1.73,opening.z),Vector3(11.57,.386,1.339286))
    var woods:=["Ash1","Ash2","Ash3","Ash4","Ash2","Ash3"]
    for j in 112:
        var z:=64.+30.*(j+.5)/112.
        var x:=-9.0
        var k:=0
        while x<20.-.002:
            var end:=minf(20.,x+4.72+_rng.randf_range(-.16,1.11))
            if k==0: end=x+1.238+(j%5)*.839
            if 20.-end<.65: end=20.
            var cuts:=[[x,end]]
            if j>=58 and j<63:
                cuts=[[x,minf(5.57,end)],[maxf(8.43,x),end]]
            for cut in cuts:
                var w:=float(cut[1])-float(cut[0])
                if w<.03: continue
                var xx:=float(cut[0])
                _box(woods[(k*5+j*7+(j%4))%woods.size()],Vector3(xx+w*.5,1.959,z),
                    Vector3(w-.009,.082,30./112.-.009))
                if j%2==0 and w>.152:
                    _box("Spar",Vector3(xx+.063,2.0009,z),Vector3(.015,.002,.012))
                    _box("Spar",Vector3(xx+w-.063,2.0009,z),Vector3(.015,.002,.012))
            x=end
            k+=1
    for j in 8:
        for i in 7:
            var p:=Vector3(-8.41+j*3.966,-1.,64.62+i*4.79)
            _tube("BlueSteel",p,p+U*2.62,.194,.164,10)
            _disc("Brass",p+U*2.16,.205,.09,U,10)
    _jetty_edge(Vector3(-8.96,2,64.09),Vector3(-8.75,2,64.09))
    _jetty_edge(Vector3(-4.25,2,64.09),Vector3(19.96,2,64.09))
    _jetty_edge(Vector3(-8.96,2,93.90),Vector3(19.96,2,93.90),Vector2(.2206,.3008))
    for x:float in [-8.97,19.97]:
        _jetty_edge(Vector3(x,2,64.10),Vector3(x,2,84.25))
        _jetty_edge(Vector3(x,2,89.75),Vector3(x,2,93.92))
    # Sunken bronze wayfinding line: a spur bends towards the boarding area.
    for d:float in [-1.,1.]:
        var z:=87.+d*1.582
        _bar("Brass",Vector3(-9.,2.006,z),Vector3(20.,2.006,z),.006,.038)
        for j in 12:
            var x:=-7.91+j*2.392
            _disc("Ribbon",Vector3(x,2.009,z),.038,.007,U,9)
    for j in 8:
        _bar("Gold",Vector3(-.048,2.007,75.74+j*1.21),Vector3(.048,2.007,75.74+j*1.21),.009,.43)
    var boarding:=Vector3(0,2.011,74.)
    _ring("BlueSteel",boarding,1.151,.079,.007,84)
    _ring("GoldLeaf",boarding,1.09,.015,.007,84)
    for i in 24:
        var d:=_rad(i*TAU/24.)
        _bar("GoldLeaf",boarding+d*.945,boarding+d*1.051,.008,.03)
    # Outside the yellow boarding circle; the player never walks through the board.
    _box("SignNavy",Vector3(1.56,3.44,74.31),Vector3(1.30,.61,.066))
    _box("SignGold",Vector3(1.56,3.705,74.351),Vector3(1.22,.014,.017))
    _tube("Brass",Vector3(1.56,2.03,74.31),Vector3(1.56,3.12,74.31),.033,.029,12)
    _label("摩天轮站台",Vector3(1.56,3.545,74.352),Z,.145,SIGNAGE.LIGHT,1.08)
    _label("进黄线后按 Q 登舱",Vector3(1.56,3.327,74.352),Z,.101,SIGNAGE.GOLD,1.08)
    _flush(_new_layer("08 • The cedar landing"))
    # Four blue bell lights are placed along the waterfront, not on top of the
    # main display or in the car's reverse sightline.
    var beacons:=[Vector3(-7.62,2,78.48),Vector3(-7.62,2,91.88),Vector3(17.94,2,91.88),
                  Vector3(17.94,2,78.48),Vector3(17.94,2,65.93)]
    for p:Vector3 in beacons:
        _lamp(p)
    for j in [0,1,2,3]:
        var a:Vector3=beacons[j]+U*3.83
        var b:Vector3=beacons[j+1]+U*3.83
        var len:=a.distance_to(b)
        var chain:=PackedVector3Array()
        var count:=ceili(len/.684)
        for i in count+1:
            var t:=float(i)/count
            var q:=a.lerp(b,t)-U*minf((4.*t*(1.-t))*.064*len,1.48)
            chain.append(q)
            if i==0 or i==count: continue
            _tube("Ink",q,q-U*.093,.016,.026,7)
            _tube("Amber" if i%3==1 else "Ribbon",q-U*.093,q-U*.157,.032,.041,7)
            _tube("Amber" if i%3==1 else "Ribbon",q-U*.157,q-U*.202,.041,.009,7)
        _sweep("Ink",chain,X,.015,.021)
    _flush(_new_layer("08 • Quayside festoon lights"))

func _jetty_edge(a:Vector3,b:Vector3,optical_span:=Vector2.ZERO) -> void:
    var delta:=(b-a)
    var d:=delta.normalized()
    var n:=ceili(delta.length()/2.31)
    if optical_span.is_zero_approx():
        _wall(a,b,2.12,.13)
    else:
        # The scope's true axis goes over the physical rail. Only that piece
        # has a matching lower capsule guard; the film of invisible fencing
        # must not act as a wall in the instrument's narrow clear aperture.
        var opening0:=a.lerp(b,optical_span.x)
        var opening1:=a.lerp(b,optical_span.y)
        _wall(a,opening0,2.12,.13)
        _wall(opening0,opening1,1.31,.13)
        _wall(opening1,b,2.12,.13)
    _bar("Ink",a-U*.32,b-U*.32,.428,.18)
    _bar("Weft",a-U*.133,b-U*.133,.076,.195)
    _bar("Teak",a+U*1.003,b+U*1.003,.061,.095)
    _bar("Brass",a+U*.963,b+U*.963,.034,.077)
    var first:=a
    for j in n+1:
        var p:=a.lerp(b,float(j)/n)
        _tube("BlueSteel",p,p+U, .055,.043,9)
        _disc("Brass",p+U*.061,.086,.12,U,10)
        _disc("Brass",p+U*.962,.078,.071,U,10)
        if j%3==1: _disc("Ribbon",p+U*1.053,.046,.058,U,9)
        if j>0:
            for h:float in [.316,.679]:
                var c:=(first+p)*.5+U*(h-.073)
                _sweep("Frame",PackedVector3Array([first+U*h,c,p+U*h]),d.cross(U),.014,.014)
        first=p

func _lamp(p:Vector3) -> void:
    _solid(p+U*1.82,Vector3(.266,3.64,.266))
    _disc("Ink",p+U*.093,.218,.186,U,14)
    _tube("BlueSteel",p+U*.18,p+U*.55,.157,.091,14)
    _tube("BlueSteel",p+U*.55,p+U*3.21,.078,.051,10)
    for h:float in [.53,2.96,3.11]:
        _disc("Gold",p+U*h,.095,.056,U,12)
    _tube("Ink",p+U*3.15,p+U*3.31,.079,.231,12)
    _tube("Ribbon",p+U*3.31,p+U*3.81,.149,.219,12)
    for k in 6:
        var d:=_rad(k*PI/3.)
        _bar("Brass",p+U*3.3+d*.199,p+U*3.82+d*.259,.025,.024,X)
    _tube("Ink",p+U*3.81,p+U*3.884,.265,.279,12)
    _tube("Turquoise",p+U*3.884,p+U*4.02,.276,.034,12)
    _tube("Gold",p+U*4.01,p+U*4.187,.038,.009,8)

func _prow() -> void:
    # One small observation bow cut into the long public pier. All trim stops
    # below ankle level. The rail and its original 100 mm hand fit are intact.
    var p:=PIER+Z*1.205357+U*.009
    _plane("08 • Keel window",p,Vector2(2.86,1.339286),_pool)
    var lip:=p-Z*.674
    for s:float in [-1.,1.]:
        var end:=p+X*1.446*s
        var cut:=p+Z*.676*s
        _bar("BlueSteel",end-Z*.701-U*.126,end+Z*.701-U*.126,.288,.155)
        _bar("BlueSteel",cut-X*1.533-U*.126,cut+X*1.533-U*.126,.288,.131)
        _bar("Gold",end-Z*.683+U*.023,end+Z*.683+U*.023,.013,.041)
        _bar("Gold",cut-X*1.463+U*.023,cut+X*1.463+U*.023,.013,.041)
        _bar("Porcelain",end-Z*.676-X*.056*s+U*.025,end+Z*.676-X*.056*s+U*.025,.011,.022)
        _bar("Porcelain",cut-X*1.402-Z*.047*s+U*.025,cut+X*1.402-Z*.047*s+U*.025,.011,.019)
        _bar("Ink",p+X*s*.722-Z*.67-U*.23,p+X*s*.722+Z*.67-U*.23,.087,.041)
        _bar("Ribbon",p+Z*.63*s-X*1.406-U*.134,p+Z*.63*s+X*1.406-U*.134,.025,.034)
        var q:=PIER+X*1.645*s+Z*.378
        var b:=q-Z*.644
        _solid(q-Z*.383+U*.349,Vector3(.537,.698,1.331))
        _disc("BlueSteel",q+U*.046,.182,.092,U,16)
        _tube("Aegean",q+U*.08,q+U*.381,.144,.091,16)
        _disc("Gold",q+U*.362,.119,.047,U,16)
        _tube("Ribbon",q+U*.385,q+U*.614,.08,.104,12)
        for j in 4:
            var d:=_rad(TAU*j/4.+.74)
            _bar("Brass",q+d*.089+U*.371,q+d*.117+U*.632,.013,.017,X)
        _disc("Brass",q+U*.629,.134,.047,U,16)
        _tube("Turquoise",q+U*.652,q+U*.737,.124,.016,16)
        _disc("GoldLeaf",q+U*.747,.03,.035,U,9)
        var start:=PIER+X*s*.778+Z*.406+U*.846
        for dy in [.0,.272]:
            var chain:=PackedVector3Array()
            for j in 12:
                var t:=float(j)/11.
                chain.append(start.lerp(q+U*.359,t)-U*(.119*sin(t*PI)+dy*(1.-.314*t)))
            _sweep("Brass" if dy<.1 else "Frame",chain,Z,.018,.022)
        # The blue flowers reappear deliberately only here, at the real-life
        # scale of the first plinth, close enough to see individual flowers.
        _box("BlueSteel",b+U*.149,Vector3(.527,.291,.808))
        _box("Bog",b+U*.301,Vector3(.491,.017,.764))
        for j in 7:
            var a:=b-U*.0+X*s*.266+Z*(j-3)*.111
            _box("Teak" if j%2 else "Ash1",a+U*.149,Vector3(.028,.28,.104))
        for z:float in [-1.,1.]:
            _box("Ash1",b+Z*z*.415+U*.143,Vector3(.535,.262,.031))
            _bar("Brass",b+Z*z*.41+U*.32-X*.291,b+Z*z*.41+U*.32+X*.291,.036,.047)
            _bar("Brass",b+X*z*.27+U*.32-Z*.409,b+X*z*.27+U*.32+Z*.409,.036,.047)
        for j in 39:
            var at:=b+X*_rng.randf_range(-.217,.217)+Z*_rng.randf_range(-.345,.345)+U*.299
            _forget(at,_rad(2.399*j),_rng.randf_range(.147,.306),_rng.randf_range(.028,.051))
        for j in 5:
            _bush(b+Z*(j-2)*.145+U*.312,.16+_rng.randf_range(.02,.064),X*s)
    _arc("Porcelain",lip+U*.013,X,Z,1.184,.015,.016,-PI*.5,PI*.5,88)
    _arc("Gold",lip+U*.019,X,Z,1.132,.021,.014,-PI*.5,PI*.5,88)
    for i in 25:
        var d:=_rad(PI*(i-12)/24.)
        _bar("GoldLeaf" if i%3==0 else "Porcelain",lip+U*.02+d*.986,lip+U*.02+d*(1.117 if i%3==0 else 1.05),.011,.018)
    for i in 3:
        var p0:=lip+U*.008+Z*.252
        var side:=.51-.085*i
        _bar("Gold" if i==0 else "Frame",p0+X*side,p0+Z*side*.925,.012,.019)
        _bar("Gold" if i==0 else "Frame",p0-X*side,p0+Z*side*.925,.012,.019)
    _flush(_new_layer("08 • The observation bow"),50.)

# An unpowered seaside fairground sculpture. Each boat has its own hollow
# shell, transom, seat, mast and gilded emblem. The repeating six blue sails
# borrow their tapered proportions from the little cutters on the horizon.
func _coast_height(p:Vector2,t:float)->float:
    var group:=.83+.17*cos(.079*p.x-.04*p.y-.22*t)
    var soft:=.31+.69*smoothstep(12.0,18.0,maxf(absf(p.x-43.),absf(p.y-87.)))
    return soft*(group*.149*sin(.312*p.x+.455*p.y-1.14*t+.35*sin(p.x*.075-.17*t))+.065*sin(-.505*p.x+.33*p.y-1.38*t)+.028*sin(.20*p.x+.753*p.y-1.63*t))

func _process(delta:float)->void:
    _coast_time+=delta
    _sea.set_shader_parameter("coast_time",_coast_time)
    _pool.set_shader_parameter("coast_time",_coast_time)
    if not is_instance_valid(_gauge_float):return
    var level:=_coast_height(GAUGE_WATER,_coast_time)
    _gauge_float.position.y=level+.036
    _gauge_needle.position.y=2.963+1.19*level

func _tide_gauge()->void:
    var water:=Vector3(GAUGE_WATER.x,0.,GAUGE_WATER.y)
    # Float is physically below the numbered shore gauge; cabinetry and
    # separate blue/red markers are native mesh, not attached HUD panels.
    _tube("Brass",water-U*.24,water+U*3.43,.031,.026,12)
    _disc("Ivory",water,.177,.086,U,22)
    _disc("Turquoise",water+U*.049,.165,.034,U,22)
    _ring("Brass",water+U*.056,.177,.019,.032,28)
    _gauge_float=_piece("Wheel pier • Wave float",water)
    var panel:=water+Vector3(0.,2.97,-.045)
    _box("BlueSteel",panel+Z*.042,Vector3(.356,.75,.08))
    _box("Ivory",panel-Z*.004,Vector3(.289,.67,.025))
    for i in 9:
        var h:=(i-4)*.073
        var length:=.143 if i%2==0 else .083
        _bar("Brass",panel+Vector3(-.071,h,-.022),panel+Vector3(-.071+length,h,-.022),.008,.006)
    _label("潮位",panel+Vector3(.0,.417,-.026),-Z,.074,"ead9b8")
    _flush(_new_layer("Wheel pier • The tidal datum"))
    _box("Turquoise",panel+Vector3(-.041,-.007,-.035),Vector3(.173,.023,.014))
    _gauge_needle=_piece("Wheel pier • Blue current reading",panel)
    _box("Koi",panel+Vector3(.044,-.007,-.043),Vector3(.150,.019,.017))
    _gauge_mark=_piece("Wheel pier • Red retained reading",panel)
    _gauge_mark.hide()
    var knob:=Vector3(GAUGE_WATER.x,2.67,93.16)
    _disc("BlueSteel",knob-U*.63,.165,.069,U,24)
    _tube("Brass",knob-U*.576,knob,.037,.040,10)
    _disc("Ivory",knob,.099,.094,U,24)
    _disc("BlueSteel",knob+U*.049,.078,.035,U,20)
    _flush(_new_layer("Wheel pier • Tidal marker station"),44.)
    _bar("Gold",knob-X*.072+U*.059,knob+X*.072+U*.059,.038,.047)
    _gauge_knob=_piece("Wheel pier • Tidal marker knob",knob)
    _solid(knob-U*.309,Vector3(.32,.667,.32))
    _host.item(8,knob+U*.085,"潮位尺","蓝针跟着水面移动。按 Q 在原处留下红标，再按一次即可清除。",{
        "radius":2.36,"feature_label":"留标或清除","feature_action":Callable(self,"_toggle_tidal_mark")})

func _toggle_tidal_mark()->String:
    if not is_instance_valid(_gauge_mark):return ""
    _gauge_stop=not _gauge_stop
    _gauge_knob.rotation.y=PI*.36 if _gauge_stop else 0.
    if _gauge_stop:
        _gauge_saved=_coast_height(GAUGE_WATER,_coast_time)
        _gauge_mark.position.y=2.963+1.19*_gauge_saved
        _gauge_mark.show()
        return "红标已留下，蓝针仍随海面移动。"
    _gauge_mark.hide()
    return "已清除红标。"

func _sail_roundabout() -> void:
    var b:=Vector3(14.55,2.,76.05)
    var step:=b+U*.187
    _disc("BlueSteel",b+U*.069,2.241,.136,U,72)
    _disc("Brass",b+U*.133,2.188,.073,U,72)
    _disc("Teak",step,2.131,.052,U,72)
    _ring("Amber",b+U*.08,2.249,.039,.028,80)
    _ring("GoldLeaf",step+U*.03,2.061,.027,.009,80)
    _ring("Gold",step+U*.03,.716,.024,.011,80)
    var core:=b+U*.226
    var crown:=b+U*2.746
    _tube("Turquoise",core,crown,.551,.402,24)
    _tube("BlueSteel",core,core+U*.18,.626,.585,24)
    _disc("Brass",core+U*.188,.609,.067,U,24)
    _disc("Brass",crown-U*.131,.532,.098,U,24)
    for j in 12:
        var a:=TAU*j/12.
        var d:=_rad(a)
        var side:=_rad(a+PI*.5)
        _bar("Gold",core+d*.539+U*.226,crown+d*.416-U*.094,.04,.042,side)
        _bar("Gold",core+d*.714,core+d*2.039,.007,.027)
        var edge:=crown+d*2.395
        _bar("Brass",crown+d*.41,edge-U*.172,.081,.066,side)
        _disc("Amber",edge-U*.223,.056,.111,U,8)
        _tube("Brass",edge-U*.271,edge-U*.359,.048,.014,8)
        var prev:=Vector3.ZERO
        for k in 9:
            var t:=k/8.
            var q:=crown+_rad(a+TAU*t/12.)*2.403-U*(.145+.138*sin(PI*t))
            if k>0: _bar("Ribbon",prev,q,.027,.032)
            prev=q
    _ring("BlueSteel",crown-U*.029,2.356,.104,.27,72)
    _ring("Brass",crown+U*.106,2.362,.143,.054,72)
    _ring("Gold",crown-U*.147,2.36,.122,.039,72)
    _tube("Ivory",crown+U*.116,crown+U*.184,2.489,2.47,72)
    for j in 48:
        var a:=TAU*j/48.
        var d:=_rad(a)
        var n:=_rad(a+TAU/48.)
        var tone:="Koi" if (j/2)%2==0 else "Ivory"
        for k in 5:
            var t0:=k*.2
            var t1:=(k+1)*.2
            var r0:=2.485-2.266*t0
            var r1:=2.485-2.266*t1
            var low:=crown+U*(.171+.956*pow(t0,1.93))
            var top:=crown+U*(.171+.956*pow(t1,1.93))
            _q(tone,low+d*r0,low+n*r0,top+n*r1,top+d*r1)
            if j%4==0: _bar("Gold",low+d*r0,top+d*r1,.033,.035)
        _disc("Ribbon" if j%2 else "Amber",crown+d*2.425-U*.03,.052,.066,d,8)
    _disc("Brass",crown+U*1.125,.238,.093,U,24)
    _tube("GoldLeaf",crown+U*1.172,crown+U*1.716,.067,.017,10)
    _t("Koi",crown+U*1.675,crown+U*1.463,crown+U*1.546+X*.512-Z*.14)
    for j in 6:
        var a:=TAU*j/6.+.265
        var d:=_rad(a)
        var tangent:=_rad(a+PI*.5)
        var foot:=core+d*1.416
        var hull:=foot+U*(.447+.11*sin(a*2.))
        var mast:=foot+U*2.432
        _tube("Brass",foot,mast,.032,.041,12)
        _disc("Gold",foot+U*.036,.069,.049,U,12)
        _disc("Amber",mast-U*.181,.052,.164,U,12)
        var paint:String=["Turquoise","Plum","Aegean"][j%3]
        for s:float in [-1.,1.]:
            var prev:=Vector3.ZERO
            var heel:=Vector3.ZERO
            for k in 13:
                var t:=k/12.
                var toe:=hull+tangent*(t-.5)*1.012+d*s*.111*sin(t*PI)
                var lip:=hull+tangent*(t-.5)*1.202+d*s*.225*sin(t*PI)+U*(.17+.135*pow(2.*t-1.,2.))
                if k>0:
                    _q(paint,heel,toe,lip,prev)
                    _bar("Gold",prev,lip,.021,.027)
                prev=lip
                heel=toe
            _bar("Ash4",hull+tangent*.195*s-d*.168+U*.144,hull+tangent*.195*s+d*.168+U*.144,.035,.112)
        var tip:=hull+U*1.485
        var heel:=hull+U*.45
        _t("Ivory",tip-tangent*.035,heel-tangent*.035,heel-tangent*.464+U*.031)
        _t("Meadow" if j%2 else "GoldLeaf",tip-U*.256+tangent*.048,heel+tangent*.048,heel+tangent*.332+U*.118)
        _bar("Brass",tip-tangent*.036,heel-tangent*.461+U*.026,.016,.019)
        _bar("Gold",heel-tangent*.461,heel+tangent*.061,.024,.033)
    for k in 12:
        var a:=_rad(TAU*k/12.)
        var n:=_rad(TAU*(k+1)/12.)
        _wall(b+2.137*a,b+2.137*n,2.678,.154)
    var memory:=_piece("08 • The six little cutters",b,180.,78.)
    _item(8,b+Vector3(-.676,.998,1.971),"六帆旋转台","转台停在海风里。六条小船各自带着一对帆，朝向外港的那条比邻船稍高一些。沿海边走到望远镜旁，还能看见远处的帆影。",
        b+Vector3(-2.673,1.519,3.953),b+Vector3(-.369,1.256,.694),3.14,memory)

func _observation() -> void:
    # This handrail is fit to the actual vertex envelope of the existing pose.
    # Top y = 2.995 and z in [79.355, 79.455], so neither fingers nor palms float.
    var hand:=PIER+Vector3(0,.995,.405)
    # Flush brass inlays separate the dark handrail from the similarly
    # coloured deck in grazing views; the complete 100 mm bearing stays flat.
    _box("Spar",hand-U*.031,Vector3(1.74,.062,.084))
    for edge:float in [-1.,1.]:
        _box("Gold",hand-U*.031+Z*(edge*.044),Vector3(1.74,.062,.004))
        _box("Teak",hand-U*.031+Z*(edge*.048),Vector3(1.74,.062,.004))
    _box("Teak",hand-U*.051,Vector3(1.82,.048,.117))
    for s:float in [-1.,1.]:
        _tube("Ash2",hand+Vector3(-.876,-.025,s*.046),hand+Vector3(.876,-.025,s*.046),.018)
        _tube("Brass",hand+Vector3(-.847,-.063,s*.041),hand+Vector3(.847,-.063,s*.041),.007)
        var leg:=PIER+Vector3(.763*s,0,.405)
        _disc("Brass",leg+U*.03,.072,.056,U,14)
        _tube("BlueSteel",leg+U*.041,leg+U*.937,.042,.039)
        _tube("Frame",leg+U*.414,leg+Vector3(-.126*s,.649,0),.019)
        _disc("Brass",leg+U*.923,.055,.062,U,12)
    _solid(hand-U*.497,Vector3(1.84,.995,.119))
    _bulb(PIER+Vector3(-.68,1.58,1.3),"ffe3c5",3.9,.46)
    var bench:=Vector3(4.59,2,90.82)
    _bench(bench)
    _item(8,bench+U*.63,"靠海长椅","坐下后，视野会低到两道栏杆之间。这里听得到海风，也能看见船帆从远处露出来。",
         bench+U*1.21,Vector3(23.4,3.63,133.4))
    var lens:=SCOPE_DOCK
    var tube_center:=lens+U*SCOPE_HEIGHT
    var axis:=_scope_axis(lens)
    _flush(_new_layer("08 • Viewing rail and seat"),53.)
    _scope(lens)
    var scope:=_piece("08 • Harbor telescope",lens,45.,49.)
    scope.set_meta("portrait_yaw",42.)
    var aim_mark:=tube_center-axis*.34
    # The window is the telescope's actual front optical plane, just outside
    # the glass. No skybox switch, duplicate ship, flat insert or reversed
    # view. Camera remains at the instrument when the visitor turns or zooms.
    var exit_pupil:=_scope_eye(lens)
    _item(8,aim_mark,"黄铜望远镜","对准海平线上的帆船，用鼠标调整方向，滚轮可以调焦。",
          exit_pupil,SCOPE_CUTTER,2.9,scope,{"type":"telescope","fov":SCOPE_FOV,"optical_min":8.,"optical_max":31.})
    _scope_landing(lens,axis)
    _tide_gauge()
    var tickets:=_kiosk(Vector3(-4.92,2,76.48))
    _item(8,Vector3(-4.864,3.12,77.08),"黄昏的票根","票根上的圆轮和前方那座摩天轮一样，有二十四个座舱。走到黄线里按 Q 登舱。舱内可走动，按 R 坐回艾拉对面，按 Q 或 Esc 随时回站台。",
         Vector3(-4.887,3.704,77.705),Vector3(-4.849,3.087,77.03),2.8,tickets)
    var mooring:=Vector3(16.09,2,70.14)
    for j in 2:
        var p:=mooring+X*1.51*j
        _disc("BlueSteel",p+U*.056,.246,.111,U,20)
        _tube("Ink",p+U*.108,p+U*.51,.112,.141,16)
        _disc("Gold",p+U*.515,.161,.053,U,20)
    var bight:=PackedVector3Array()
    var foot:=mooring+Vector3(.761,.032,.853)
    for i in 379:
        var t:=i/378.
        var a:=(-.54+TAU*(t-1.)*5.94)
        bight.append(foot+_rad(a)*(.078+.305*t))
    var start:=bight[-1]
    var finish:=mooring+Vector3(1.505,.139,.153)
    for k in range(1,37):
        var t:=k/36.
        bight.append(start.bezier_interpolate(start+X*.556+Z*.211,finish-X*.44+Z*.33,finish,t))
    for k in range(1,124):
        var t:=k/123.
        bight.append(mooring+Vector3(1.51,.139+.244*t,0)+_rad(-TAU*t*4.67)*.153)
    _hawser(bight)
    var loop:=PackedVector3Array()
    for i in 128:
        var t:=i/127.
        loop.append(mooring+U*(.117+.267*t)+_rad(4.869*TAU*t)*.155)
    _hawser(loop)
    _solid(mooring+Vector3(.755,.29,.4),Vector3(1.97,.58,1.49))
    var ropes:=_piece("08 • Brass bollards",mooring+X*.757,180.,53.)
    _item(8,mooring+Vector3(.69,.2,.73),"码头的绳结","系船的缆绳盘在码头边，末端还留在圈外。转过来看，能看清绳子是从哪一层绕上去的。",
        mooring+Vector3(1.45,1.46,2.53),mooring+Vector3(.716,.271,.457),2.8,ropes)

func _bench(p:Vector3) -> void:
    for k in 6:
        _box("Ash3" if k%2==0 else "Ash4",p+Vector3(0,.475,(k-2.5)*.088),Vector3(2.58,.048,.081))
    for k in 3:
        _box("Teak" if k%2==0 else "Ash1",p+Vector3(0,.68+k*.12,-.273-k*.022),Vector3(2.58,.108,.043))
    for s:float in [-1.,1.]:
        var q:=p+X*.94*s
        _bar("BlueSteel",q-Z*.201,q-Z*.176+U*.431,.068,.073,X)
        _bar("BlueSteel",q+Z*.201,q+Z*.176+U*.431,.068,.073,X)
        _bar("Ink",q+U*.414-Z*.25,q+U*.414+Z*.25,.07,.095)
        _bar("BlueSteel",q+U*.329-Z*.24,q+U*.981-Z*.372,.061,.052,X)
        _bar("Gold",q+U*.656-Z*.283,q+U*.656+Z*.19,.041,.057)
        _bar("Frame",q+U*.44+Z*.17,q+U*.637+Z*.19,.041,.038,X)
    _solid(p+U*.489,Vector3(2.62,.978,.623))

func _hawser(path:PackedVector3Array) -> void:
    # A pair of twisted strands share an uninterrupted outer lead, free end
    # and cleat. The deck coil lies next to, not underneath, the bollards.
    var n:=path.size()
    for s:float in [-1.,1.]:
        var strand:=PackedVector3Array()
        var length:=0.
        for i in n:
            if i: length+=path[i].distance_to(path[i-1])
            var v:=(path[mini(i+1,n-1)]-path[maxi(i-1,0)]).normalized()
            var side:=v.cross(U).normalized()
            var up:=side.cross(v)
            strand.append(path[i]+s*.0093*(sin(length*35.)*side+cos(length*35.)*up))
        _sweep("Weft" if s>0. else "Ash4",strand,U,.029,.028)
    for i in [0,n-1]:
        var d:=(path[i]-path[1 if i==0 else n-2]).normalized()
        _tube("Spar",path[i]-d*.022,path[i]+d*.039,.027,.026,9)

func _scope_axis(p:Vector3) -> Vector3:
    return (SCOPE_CUTTER-p-U*SCOPE_HEIGHT).normalized()

func _scope_eye(p:Vector3) -> Vector3:
    return p+U*SCOPE_HEIGHT+_scope_axis(p)*.438

func _scope(p:Vector3) -> void:
    _disc("BlueSteel",p+U*.051,.309,.101,U,24)
    _disc("Gold",p+U*.102,.266,.028,U,28)
    _tube("Turquoise",p+U*.114,p+U*.392,.154,.094,20)
    _tube("Aegean",p+U*.380,p+U*1.292,.097,.071,16)
    _disc("Brass",p+U*1.25,.137,.174,U,18)
    var c:=p+U*SCOPE_HEIGHT
    var d:=_scope_axis(p)
    var side:=d.cross(U)
    var up:=side.cross(d)
    _bar("BlueSteel",c-U*.183+side*.171,c-U*.183-side*.171,.084,.069)
    for signum:float in [-1.,1.]:
        _bar("Brass",c-U*.191+side*.157*signum,c+side*.157*signum,.044,.052,X)
        _tube("Gold",c+side*.128*signum,c+side*.2*signum,.059,.057,12)
    _tube("Brass",c-d*.234,c+d*.318,.107,.138,28,false)
    _tube("Aegean",c-d*.347,c-d*.221,.064,.082,20,false)
    _tube("Ink",c-d*.367,c-d*.342,.072,.067,20,false)
    _tube("GoldLeaf",c+d*.28,c+d*.374,.163,.163,28,false)
    _tube("Ink",c+d*.374,c+d*.396,.149,.149,28,false)
    _tube("Ice",c+d*.391,c+d*.396,.142,.142,28,true)
    _tube("Frost",c-d*.348,c-d*.344,.058,.058,24,true)
    _tube("Teak",c-d*.124,c-d*.057,.121,.121,28,false)
    _tube("Gold",c-d*.14,c-d*.125,.124,.127,28,false)
    _tube("Gold",c-d*.057,c-d*.039,.127,.12,28,false)
    for k in 32:
        var r:Vector3=side*cos(k*TAU/32.)+up*sin(k*TAU/32.)
        _bar("GoldLeaf" if k%4==0 else "Brass",c-d*.12+r*.126,c-d*.061+r*.126,.012,.008,r)
    for k in 8:
        var r:=_rad(k*TAU/8.)
        _disc("Brass",p+r*.232+U*.113,.014,.022,U,8)
    _solid(p+U*.832,Vector3(.63,1.664,.63))

func _scope_landing(p:Vector3,d:Vector3) -> void:
    # A small inlaid datum under the real barrel. No new popup is required
    # to see which end of the instrument a visitor approaches.
    var axis:=(d*Vector3(1,0,1)).normalized()
    var side:=axis.cross(U)
    for v:float in [-1.,1.]:
        var a:=p+U*.008+side*.39*v
        _bar("Gold",a-axis*.703,a+axis*.216,.012,.024)
        _bar("Porcelain",a-axis*.723,a-axis*.951,.009,.025)
        _disc("Brass",a-axis*.981,.052,.006,U,9)
    _arc("Brass",p+U*.009,X,Z,.579,.035,.014,-1.15,1.8,52)
    _arc("Frame",p+U*.007,X,Z,.533,.016,.012,-1.15,1.8,52)
    _flush(_new_layer("08 • Telescope datum"),29.)

func _kiosk(p:Vector3) -> Node3D:
    # A fan-shaped ticket office, with a punched sheet, an enamel service bell,
    # two brass slips and a vertically glazed roof, not a pile of spare props.
    _disc("BlueSteel",p+U*.071,1.051,.138,U,36)
    _tube("Aegean",p+U*.103,p+U*.968,.962,.945,36)
    for j in 36:
        var n:=_rad(TAU*j/36.)
        _bar("Turquoise" if j%3 else "Brass",p+n*.965+U*.137,p+n*.957+U*.95,.036,.024,n)
    _disc("Brass",p+U*.973,.997,.055,U,36)
    _disc("Ivory",p+U*1.02,1.035,.063,U,36)
    for k in 9:
        var angle:=PI*.39+k*(TAU-PI*.78)/8.
        var d:=_rad(angle)
        var q:=p+d*.916
        _tube("Brass",q+U*1.053,q+U*2.207,.033,.029,9)
        if k<8:
            var n:=p+_rad(angle+(TAU-PI*.78)/8.)*.916
            _q("Frost",q+U*1.056,n+U*1.056,n+U*2.192,q+U*2.192)
        _bar("Gold",q+U*2.207,p+U*2.86,.047,.047)
    _disc("Ink",p+U*2.27,1.279,.158,U,36)
    _ring("Ribbon",p+U*2.218,1.28,.043,.048,54)
    for j in 36:
        var d:=_rad(j*TAU/36.)
        var n:=_rad((j+1)*TAU/36.)
        _q("Turquoise" if j%2 else "Ivory",p+U*2.344+1.295*d,p+U*2.344+1.295*n,
            p+U*2.951+.285*n,p+U*2.951+.285*d)
    _disc("Gold",p+U*2.958,.302,.084,U,20)
    _tube("Brass",p+U*2.956,p+U*3.314,.077,.021,8)
    _label("游园票亭",p+Z*.032+U*1.917,Z,.14,SIGNAGE.LIGHT,1.29)
    _box("Ink",p+U*1.914,Vector3(1.63,.275,.042))
    _flush(_new_layer("08 • The ticket office"),72.)
    var stamps:Array[Label3D]=[]
    for j in 3:
        var q:=p+Vector3(-.28+.21*j,1.057,.554-.057*j)
        var accent:String=["Koi","Turquoise","BlueSteel"][j]
        _box("Brass",q-U*.002,Vector3(.195,.005,.268))
        _box("Ivory",q+U*.0007,Vector3(.192,.005,.264))
        _box(accent,q+Vector3(.0,.004,.024),Vector3(.178,.002,.046))
        for s:float in [-1.,1.]:
            _box(accent,q+Vector3(s*.088,.004,.0),Vector3(.002,.001,.246))
            _box(accent,q+Vector3(.0,.004,s*.123),Vector3(.178,.001,.002))
        for k in 8:
            _disc("Spar",q+Vector3((k-3.5)*.022,.004,-.071),.0033,.0019,U,7)
            _box("Frame",q+Vector3((k-3.5)*.018,.004,.091),Vector3(.009,.001,.026-.003*(k%3)))
        _ring(accent,q+Vector3(-.058,.004,-.037),.018,.002,.0019,24)
        for k in 12:
            var ox:=.022*k/12.
            _box("Ink",q+Vector3(-.027+ox*4.,.004,-.043),Vector3(.001+(k%3)*.001,.003,.038))
        stamps.append(_label("A 0%d    /    8 1 9 2 0"%(j+1),q+U*.0063-Z*.096,U,.0143,"294459"))
        stamps.append(_label("0 8     S U N S E T",q+U*.0063+Z*.024,U,.0142,"fff6e0"))
    var bell:=p+Vector3(.414,1.057,.598)
    _disc("Ink",bell+U*.024,.104,.045,U,24)
    _tube("Gold",bell+U*.043,bell+U*.1,.092,.066,20)
    _tube("Brass",bell+U*.1,bell+U*.119,.066,.018,20)
    _disc("Brass",bell+U*.129,.018,.026,U,10)
    _disc("GoldLeaf",bell+U*.146,.041,.012,U,16)
    _solid(p+U*1.322,Vector3(2.019,2.644,2.019))
    var batch:=_piece("08 • Ticket stubs",p+U*1.057+Z*.551,180.,32.)
    for mark in stamps: mark.reparent(batch,true)
    return batch


# One physical wheel, 24 suspended glazed compartments. The seating and shell
# use instanced meshes; rotating the crossbeams never tilts the seats or camera.
# Cantilever bearings carry both triangulated rings entirely seaward of the
# cabin. Even at the apex a reverse shot sees no crossbeam between both clocks.
func _wheel() -> void:
    for s:float in [-1.,1.]:
        var top:=AXLE+Z*(1.925+1.214*s)
        for k:float in [-1.,1.]:
            var base:=Vector3(k*3.56,2.,73.4125+s*1.4575)
            _box("BlueSteel",base+U*.186,Vector3(1.07,.37,1.02))
            _box("Brass",base+U*.385,Vector3(.941,.051,.87))
            for dx:float in [-.331,.331]:
                for dz:float in [-.32,.32]:
                    _disc("Ink",base+Vector3(dx,.437,dz),.047,.053,U,6)
            var brace:=PackedVector3Array([base+U*.407,base.lerp(top,.156)+X*.137*k,base.lerp(top,.84)+X*.21*k,top])
            _sweep("Ivory",brace,Z,.611,.72,.76)
            var trace:=PackedVector3Array()
            for q:Vector3 in brace:
                trace.append(q+Z*(s*.289))
            _sweep("Brass",trace,Z,.075,.225,.84)
            _sweep("Ribbon",trace,Z,.116,.043,.82)
            _solid(base+U*1.48,Vector3(.95,2.96,.957))
        for level:float in [.39,.69,.825]:
            var toe:=Vector3(3.56,2.,73.4125+s*1.4575)
            var p:=toe.lerp(top,level)
            _bar("Porcelain",Vector3(-p.x,p.y,p.z),p,.27,.257)
            _bar("Gold",Vector3(-p.x,p.y,p.z+s*.14),p+s*Z*.14,.062,.029)
    _tube("Ink",AXLE+Z*.284,AXLE+Z*3.566,.94,.94,56)
    for s:float in [-1.,1.]:
        var p:=AXLE+Z*(1.925+s*1.451)
        _disc("Gold",p,1.086,.24,Z,56)
        _disc("Turquoise",p+Z*s*.134,.804,.18,Z,56)
        _disc("GoldLeaf",p+Z*s*.237,.612,.074,Z,48)
        _disc("Ivory",p+Z*s*.291,.405,.066,Z,48)
        _arc("Amber",p+Z*s*.173,X,U,.941,.042,.059,.0,TAU,80)
    _solid(Vector3(0,3.057,69.95),Vector3(2.24,2.114,1.89))
    for s:float in [-1.,1.]:
        var e:=Vector3(s*1.51,2.,71.59)
        _tube("BlueSteel",e,e+U*1.001,.069,.047)
        _disc("Gold",e+U*.987,.097,.069,U,12)
        _tube("Ribbon",e+U*1.027,e+U*1.246,.062,.06,12)
        _disc("Turquoise",e+U*1.257,.087,.062,U,10)
        _solid(e+U*.641,Vector3(.19,1.282,.19))
    _flush(_new_layer("08 • The two pylons"))
    _rotor=_new_layer("08 • The astrolabe",AXLE)
    for s:float in [-1.,1.]:
        var p:=Z*(1.925+s*.555)
        _arc("Ivory",p,X,U,RADIUS,.231,.225,.0,TAU,240)
        _arc("Gold",p,X,U,RADIUS-.845,.114,.173,.0,TAU,240)
        _arc("Aegean",p,X,U,RADIUS-.559,.076,.116,.0,TAU,240)
        _arc("Ribbon",p+Z*s*.129,X,U,RADIUS,.109,.067,.0,TAU,240)
        _arc("Amber",p+Z*s*.138,X,U,RADIUS-.845,.055,.068,.0,TAU,240)
        _arc("BlueSteel",p,X,U,2.08,.376,.217,.0,TAU,108)
        _arc("GoldLeaf",p+Z*s*.146,X,U,2.218,.033,.071,.0,TAU,108)
        for j in N_CABS:
            var a:=TAU*j/N_CABS
            var d:=_circle(a)
            var side:=_circle(a+PI*.5)
            var start:=p+d*2.07
            var end:=p+d*(RADIUS-.04)
            _bar("Ivory",start,end,.111,.083,Z)
            _bar("GoldLeaf",start+Z*.058*s,end+Z*.058*s,.014,.023,Z)
            _bar("Brass",p+_circle(a-.36)*2.08,p+_circle(a+.13)*(RADIUS-.859),.029,.049,Z)
            _bar("Frame",p+_circle(a+.36)*2.08,p+_circle(a-.13)*(RADIUS-.859),.029,.047,Z)
            _bar("Ivory",p+d*.867,start,.187,.246,Z)
            _disc("Aegean",end,.273,.333,Z,14)
            _disc("Amber",end+Z*s*.182,.157,.053,Z,12)
            _disc("Ribbon",end+Z*s*.207,.083,.054,Z,10)
            _bar("Brass",start-side*.22,start+side*.22,.282,.135,Z)
            for t in 5:
                var d0:=_circle(a+t*(TAU/N_CABS)/5.)
                var d1:=_circle(a+(t+1.)*(TAU/N_CABS)/5.)
                var m:=_circle(a+(t+.5)*(TAU/N_CABS)/5.)
                _bar("Frame",p+d0*RADIUS,p+m*(RADIUS-.854),.046,.051,Z)
                _bar("Frame",p+m*(RADIUS-.854),p+d1*RADIUS,.046,.051,Z)
                if t!=0: _disc("Ribbon",p+d0*RADIUS+Z*.156*s,.069,.067,Z,7)
            if s>0:
                _tube("BlueSteel",d*RADIUS+Z*.951,d*RADIUS+Z*2.571,.104,.104,12)
                _bar("Ivory",d*(RADIUS-.83)+Z*1.37,d*(RADIUS-.83)+Z*2.48,.112,.13,d)
                _bar("Gold",d*RADIUS+Z*1.37,_circle(a+TAU/N_CABS)*RADIUS+Z*2.48,.068,.069,d)
    _flush(_rotor)
    _cabin()
    set_wheel_angle(0.)

func _cabin() -> void:
    # Height measured up from the cabin tread. In the centre the viewing
    # opening starts at .525 m and finishes at 2.20 m. At the highest point the
    # line to the cliff aperture is 1.26 m above the tread at the front pane.
    var pts:=[Vector3(-.94,0,-.984),Vector3(-1.07,0,-.706),Vector3(-1.07,0,.706),
        Vector3(-.79,0,.984),Vector3(.79,0,.984),Vector3(1.07,0,.706),
        Vector3(1.07,0,-.706),Vector3(.94,0,-.984)]
    for j in 8:
        var a:Vector3=pts[j]
        var b:Vector3=pts[(j+1)%8]
        _q("Aegean",a*.91-U*.152,b*.91-U*.152,b+U*.036,a+U*.036)
        if j!=3:
            _q("Turquoise",a+U*.036,b+U*.036,b+U*.466,a+U*.466)
            _bar("Brass",a+U*.064,b+U*.064,.051,.057)
            _bar("Gold",a+U*.486,b+U*.486,.049,.065)
            _bar("Ribbon",a+U*.516,b+U*.516,.027,.044)
            _q("Ice",a+U*.529,b+U*.529,b+U*2.227,a+U*2.227)
        _bar("Ivory",a+U*.503,a+U*2.268,.051,.064,X)
        _bar("Gold",a+U*2.239,b+U*2.239,.057,.071)
        _bar("Ribbon",a+U*2.201,b+U*2.201,.024,.033)
        _q("Ivory",a*1.036+U*2.258,b*1.036+U*2.258,b*.79+U*2.358,a*.79+U*2.358)
        _t("Porcelain",a*.79+U*2.358,b*.79+U*2.358,U*2.358)
        _t("Ink",U*.012,b+U*.012,a+U*.012)
        _t("Aegean",a*.91-U*.152,b*.91-U*.152,-U*.163)
    for s:float in [-1.,1.]:
        var a:=Vector3(s*.824,.359,0)
        _box("Teak",a,Vector3(.409,.127,1.286))
        _box("Ink",a+U*.082,Vector3(.414,.078,1.277))
        _box("BlueSteel",a+X*s*.18+U*.191,Vector3(.069,.377,1.277))
        _box("Brass",Vector3(0,.241,.988*s),Vector3(.426,.143,.014))
        _disc("Amber",Vector3(0,.244,1.005*s),.063,.027,Z,12)
    var pivot:=Vector3(0,1.91,.997)
    _disc("Ink",pivot,.215,.076,Z,24)
    _disc("Brass",pivot-Z*.035,.173,.094,Z,24)
    _disc("GoldLeaf",pivot-Z*.088,.103,.023,Z,24)
    for s:float in [-1.,1.]:
        _bar("Brass",pivot+X*s*.098,Vector3(s*.784,2.213,.989),.089,.077,Z)
    _bar("Brass",pivot+U*.131,pivot+U*.374,.114,.081,X)
    var shell:=_new_layer("Wheel • Twenty-four empty coaches",AXLE)
    _board_car=_new_layer("Wheel • Ready coach at the station",_board_origin)
    # A closed visible door keeps the visitor on the station. The same safety
    # plane remains while the physical gondola is away from its loading spot.
    _board_barrier=_host.solid(_board_origin+Vector3(0.,1.097,.982),Vector3(1.740,2.194,.090))
    _board_barrier.name="Wheel berth closed threshold"
    _wheel_instancing(shell,_cabins,_board_car)
    for sign:float in [-1.,1.]:
        var hinge:=Node3D.new()
        hinge.name="Station door hinge L" if sign<0. else "Station door hinge R"
        hinge.position=Vector3(sign*.79,0.,.987)
        _board_car.add_child(hinge)
        _board_doors.append(hinge)
        _door_panel(0.,-sign*.78,0.)
        _flush(hinge)
    for sign:float in [-1.,1.]:
        _door_panel(sign*.79,sign*.009,.987)
    _wheel_instancing(shell,_stock_doors)

func _door_panel(x0:float,x1:float,z:float)->void:
    var a:=Vector3(x0,0.,z)
    var b:=Vector3(x1,0.,z)
    _q("Turquoise",a+U*.037,b+U*.037,b+U*.464,a+U*.464)
    _q("Ice",a+U*.529,b+U*.529,b+U*2.210,a+U*2.210)
    _bar("Brass",a+U*.058,b+U*.058,.043,.05)
    _bar("Gold",a+U*.485,b+U*.485,.044,.058)
    _bar("Ribbon",a+U*.512,b+U*.512,.020,.036)
    _bar("Ivory",a+U*.051,a+U*2.225,.040,.058)
    _bar("Ivory",b+U*.051,b+U*2.225,.048,.057)
    _bar("Gold",a+U*2.216,b+U*2.216,.049,.056)
    var grip:=b.lerp(a,.22)+U*.814+Z*.034
    _bar("Brass",grip-U*.084,grip+U*.084,.027,.025)

func _wheel_instancing(root:Node3D,batches:Array[MultiMesh],replica:Node3D=null)->void:
    for id in _bins:
        var b:Facets=_bins[id]
        if b.v.is_empty():continue
        var mm:=MultiMesh.new()
        mm.transform_format=MultiMesh.TRANSFORM_3D
        mm.mesh=b.mesh(_mats[id])
        mm.instance_count=N_CABS
        var holder:=MultiMeshInstance3D.new()
        holder.name="Empty cabins "+str(id)
        holder.multimesh=mm
        if not _shadows(id):holder.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        root.add_child(holder)
        batches.append(mm)
        if is_instance_valid(replica):
            var car:=MeshInstance3D.new()
            car.name=id
            car.mesh=mm.mesh
            car.cast_shadow=holder.cast_shadow
            replica.add_child(car)
    _bins.clear()

func cabin_floor(cab:int)->Vector3:
    if cab==N_CABS:return _board_origin
    var angle:=_turn+TAU*cab/N_CABS
    return AXLE+(X*sin(angle)-U*cos(angle))*RADIUS-U*1.91

func set_board_pose(phase:float,doors:float)->void:
    var f:=fposmod(phase,360.)
    var a:=deg_to_rad(f)
    var lead:=2.18*(1.-smoothstep(0.,15.6,minf(f,360.-f)))
    _board_origin=AXLE+(X*sin(a)-U*cos(a))*RADIUS-U*1.91+Z*lead
    if is_instance_valid(_board_car):_board_car.position=_board_origin
    if is_instance_valid(_board_barrier):
        var closed:=doors<.75
        if (_board_barrier.collision_layer==1)!=closed:_board_barrier.collision_layer=1 if closed else 0
    for j in _board_doors.size():
        _board_doors[j].rotation.y=(-1. if j==0 else 1.)*clampf(doors,0.,1.)*1.53
    if is_instance_valid(_wheel_art) and _wheel_art_cabin==N_CABS:
        _wheel_art.position=_board_origin+WHEEL_ISLA_FEET

func set_wheel_angle(degrees:float)->void:
    if not is_instance_valid(_rotor):return
    var proposed:=deg_to_rad(fposmod(degrees,360.))
    var skip:=-1
    var min_d:=2.195
    if absf(_board_origin.z-AXLE.z)<1.49:
        for j in N_CABS:
            var a0:=proposed+TAU*j/N_CABS
            var p0:=AXLE+(X*sin(a0)-U*cos(a0))*RADIUS-U*1.91
            var d0:=p0.distance_to(_board_origin)
            if d0<min_d:
                min_d=d0
                skip=j
    if skip==_last_sidelined and absf(degrees-_wheel_rendered)<.055:return
    _wheel_rendered=degrees
    _last_sidelined=skip
    _turn=proposed
    _rotor.rotation.z=_turn
    var poses:Array[Transform3D]=[]
    for j in N_CABS:
        var pt:=cabin_floor(j)-AXLE
        if j==skip:pt.y=-155.
        poses.append(Transform3D(Basis.IDENTITY,pt))
    var dump:=DisplayServer.get_name()=="headless"
    for list:Array in [_cabins,_stock_doors]:
        for mm:MultiMesh in list:
            for j in N_CABS:mm.set_instance_transform(j,poses[j])
            if dump:mm.set_meta("_lens_xforms",poses.duplicate())

func ride_eye(cab:=N_CABS)->Vector3:
    return cabin_floor(cab)+WHEEL_VISITOR_EYE

func seat_wheel_isla(cab:int,styler:Callable)->bool:
    if cab!=N_CABS:return false
    if not is_instance_valid(_wheel_art):
        if not ResourceLoader.exists(WHEEL_STORY_ART,"PackedScene"):return false
        var source:=load(WHEEL_STORY_ART) as PackedScene
        if source==null:return false
        _wheel_art=source.instantiate() as Node3D
        if not is_instance_valid(_wheel_art):return false
        _wheel_art.name="Wheel • Isla"
        _wheel_art.rotation_degrees.y=90.
        add_child(_wheel_art)
        if styler.is_valid():styler.call(_wheel_art)
        for m:MeshInstance3D in _wheel_art.find_children("*","MeshInstance3D",true,false):
            m.visibility_range_end=59.
            m.visibility_range_end_margin=2.
    _wheel_art_cabin=cab
    _wheel_art.position=cabin_floor(cab)+WHEEL_ISLA_FEET
    _wheel_art.show()
    for player:AnimationPlayer in _wheel_art.find_children("*","AnimationPlayer",true,false):
        if player.has_animation(&"CabinSmileEaseIn"):
            player.play(&"CabinSmileEaseIn")
            # An authored still: already smiling when seen from the platform.
            player.seek(7.0/6.0,true)
            player.pause()
            break
    return true

func release_wheel_isla()->void:
    if is_instance_valid(_wheel_art):
        for player:AnimationPlayer in _wheel_art.find_children("*","AnimationPlayer",true,false):
            if player.has_animation(&"CabinSmileEaseIn"):player.stop()
        _wheel_art.hide()
    _wheel_art_cabin=-1


# 09. The station at the waterline. It has one warm patch of light, two
# familiar objects and a shoreward path. No automatic inscription or sound cue.
func _epilogue() -> void:
    _plane("09 • Midnight tidal lens",TIDE,Vector2(24.,24.),_pool)
    _box("Polished",TIDE-U*3.72,Vector3(24.,.08,24.))
    for s:float in [-1.,1.]:
        _box("Polished",TIDE+X*s*11.986-U*1.856,Vector3(.033,3.694,23.99))
        _box("Polished",TIDE+Z*s*11.986-U*1.856,Vector3(24.,3.694,.033))
    # A real lip above the basin marks the collision boundary. Keep it below
    # the sitting sightline; its one opening follows the same gap as the wall.
    var toe:=11.947
    for side:float in [-1.,1.]:
        var edge:=Z*side*toe
        _tide_lip(TIDE-X*toe+edge,TIDE+X*toe+edge)
        _wall(TIDE+Vector3(-12.,0,side*toe),TIDE+Vector3(12.,0,side*toe),2.13,.09)
    _tide_lip(TIDE+X*toe-Z*toe,TIDE+X*toe+Z*toe)
    _wall(TIDE+Vector3(toe,0,-12),TIDE+Vector3(toe,0,12.),2.13,.09)
    for side:float in [-1.,1.]:
        _tide_lip(TIDE-X*toe+Z*side*2.75,TIDE-X*toe+Z*side*toe)
    _wall(TIDE+Vector3(-toe,0,-12),TIDE+Vector3(-toe,0,-2.75),2.13,.09)
    _wall(TIDE+Vector3(-toe,0,2.75),TIDE+Vector3(-toe,0,12),2.13,.09)
    _flush(_new_layer("09 • Waterline lip"))
    # Gentle tide rings only. No scattering of unrelated memorial objects.
    for j in 9:
        var r:=1.69+.425*j+.073*j*j
        for k in 3:
            var a:=j*.61+k*TAU/3.
            var b:=a+.64+.46*sin(.92*j+.57*k)
            _arc("Lace" if (j+k)%3 else "Frame",TIDE+U*.004,X,Z,r,.012+j*.0007,.004,a,b,26)
    for j in 119:
        var a:=TAU*.618034*j
        var r:=_rng.randf_range(2.33,11.48)
        var p:=TIDE+_rad(a)*r+U*.008
        var t:=_rng.randf_range(.005,.023)
        _q("Spark" if j%5 else "GoldLeaf",p-Z*t*1.61,p+X*t,p+Z*t*1.61,p-X*t)
    var path:=PackedVector3Array()
    for j in 39:
        var f:=j/38.
        var p:=TIDE-X*11.989+Z*1.149+U*.023
        p+=X*(12.54*f)+Z*(2.62*pow(sin(f*PI*.5),2.))
        path.append(p)
    _sweep("BlueSteel",path,U,.044,1.032)
    var edge0:=PackedVector3Array()
    var edge1:=PackedVector3Array()
    for k in path.size():
        var a:=path[maxi(0,k-1)]
        var b:=path[mini(path.size()-1,k+1)]
        var v:=(b-a).normalized().cross(U)
        edge0.append(path[k]+v*.451+U*.024)
        edge1.append(path[k]-v*.451+U*.024)
        if k%4==1:
            _disc("Spark",path[k]+U*.026,.02,.009,U,8)
    _sweep("Brass",edge0,U,.004,.018)
    _sweep("GoldLeaf",edge1,U,.004,.012)
    _disc("BlueSteel",path[-1],.806,.043,U,52)
    _ring("Gold",path[-1]+U*.024,.727,.018,.004,70)
    _flush(_new_layer("09 • The ebb line"))
    var bench:=TIDE+X*.1525
    _box("Ink",bench+U*.187,Vector3(.553,.373,2.41))
    _box("Gold",bench+U*.367,Vector3(.623,.017,2.51))
    _box("Ivory",bench+U*.4175,Vector3(.675,.085,2.674))
    _box("GoldLeaf",bench-X*.339+U*.407,Vector3(.008,.017,2.648))
    _box("BlueSteel",bench-U*.187,Vector3(.553,.373,2.41))
    _box("Porcelain",bench-U*.4175,Vector3(.675,.085,2.674))
    _solid(bench+U*.228,Vector3(.675,.456,2.673))
    _flush(_new_layer("09 • The last bench"),36.)
    var cup:=bench+U*.46-Z*.951
    _cup(cup)
    var china:=_piece("09 • White china",cup,90.,36.)
    var tag:=bench+U*.46+Z*.94
    _mint(tag)
    var mint:=_piece("09 • A pressed leaf",tag,90.,36.)
    _item(9,cup+U*.075,"一只空杯","这只杯子和温室里的茶具同色。茶已经喝完了，对面的空位还在。",
        cup+Vector3(-.599,.34,-.211),cup+U*.041,1.82,china)
    _item(9,tag+U*.021,"一枝薄荷","这一枝薄荷压在纸上，一根细线把叶柄固定住了。还记得温室里那个留下剪口的地方吗？",
        tag+Vector3(-.411,.426,.139),tag+U*.023,1.92,mint,{"floor_reach":Vector2(1.48,1.92)})
    _visitor_stone_seat()
    _item(9,TIDE_SEAT_BASE+U*.457,"并肩看海","",
        TIDE_SEAT_EYE,TIDE_SEAT_AIM,2.21,null,{"fov":TIDE_SEAT_FOV,"floor_reach":Vector2(1.54,1.98)})
    _terminal_listen_marker(TIDE+Vector3(-2.49,0,2.10))
    # Numerals are physical swept strokes worked into the clock; an oblique
    # view reveals the shadow layer and the narrow ruled tracks behind them.
    var c:=TIDE+Vector3(4.221,2.723,0)
    var lettering:=_instrument(c,false)
    var hour:=_piece("09 • 81920 hours",c,90.)
    if lettering: lettering.reparent(hour,true)
    hour.set_meta("portrait_back",3)
    var reflection:=_new_layer("09 • submerged instrument")
    reflection.transform=Transform3D(MIRROR,U*.3)
    _instrument(c,true)
    _flush(reflection,29.)
    _item(9,c-U*1.82,"81,920 小时","81,920 小时，是 Giftia 的使用期限。站在圆盘前，透过刻线还能看见海。",
        TIDE+Vector3(1.21,1.53,-1.94),c+U*.551,3.17,hour)
    var light:=SpotLight3D.new()
    light.name="09 • Pool of white"
    light.position=TIDE+Vector3(-.4,8.72,.03)
    light.rotation_degrees.x=-90.
    light.spot_range=11.
    light.spot_angle=14.1
    light.spot_attenuation=1.62
    light.light_color=Color("f5fbff")
    light.light_energy=5.08
    add_child(light)
    var apex:=TIDE+U*8.619
    _ring("Halo",apex,.388,.037,.051,68)
    _ring("Brass",apex+U*.03,.411,.013,.037,68)
    for i in 3:
        _tube("Milk" if i==0 else "Mist",TIDE+U*.007,apex,1.06+i*.261,.244+.055*i,36,false)
    _flush(_new_layer("09 • Quiet light"))
    _mirrors[9]=_new_layer("09 • Beneath the water")
    _pads[9]=TIDE

func _visitor_stone_seat()->void:
    # Separate from the original bench: keep the author's existing Isla
    # pose/support, and put the visitor at a natural diagonal across from her.
    var d:=Z.rotated(U,deg_to_rad(TIDE_SEAT_YAW))
    _bar("BlueSteel",TIDE_SEAT_BASE+U*.187-d*.195,TIDE_SEAT_BASE+U*.187+d*.195,.374,.606)
    _bar("Gold",TIDE_SEAT_BASE+U*.378-d*.236,TIDE_SEAT_BASE+U*.378+d*.236,.018,.708)
    _bar("Ivory",TIDE_SEAT_BASE+U*.421-d*.248,TIDE_SEAT_BASE+U*.421+d*.248,.078,.745)
    _bar("GoldLeaf",TIDE_SEAT_BASE+U*.392-d*.219,TIDE_SEAT_BASE+U*.392+d*.219,.006,.73)
    _solid(TIDE_SEAT_BASE+U*.23,Vector3(.745,.46,.496),TIDE_SEAT_YAW)
    _flush(_new_layer("End • The visitor's stone seat"),36.)

func _tide_lip(a:Vector3,b:Vector3)->void:
    # Low brushed metal and a light hairline using the same palette as the
    # shallow basin rings. No fence or glow billboard to interrupt the horizon.
    _bar("Frame",a+U*.023,b+U*.023,.080,.105)
    _bar("Lace",a+U*.064,b+U*.064,.004,.017)
    var count:=maxi(3,roundi(a.distance_to(b)/1.78))
    for i in range(1,count):
        var p:=a.lerp(b,float(i)/count)+U*.066
        _disc("GoldLeaf",p,.017,.005,U,9)

func _terminal_listen_marker(p:Vector3) -> void:
    if not _host.has_method("toggle_terminal_audio"):return
    # One small stone and bronze sound datum, off the main line to the seat.
    # Its relief consists of three quiet ripples, not another digital panel.
    _disc("BlueSteel",p+U*.008,.281,.016,U,22)
    _disc("Brass",p+U*.031,.218,.044,U,22)
    _tube("Polished",p+U*.046,p+U*.331,.128,.101,18)
    _tube("Porcelain",p+U*.331,p+U*.541,.101,.128,18)
    var cap:=p+U*.573
    _disc("Brass",cap,.148,.064,U,22)
    _disc("BlueSteel",cap+U*.037,.124,.011,U,22)
    for j in 3:
        var r:=.049+j*.021
        _arc("GoldLeaf" if j==0 else "Porcelain",cap+U*.044,X,Z,r,.006,.006,-1.77,1.77,22)
    _solid(p+U*.307,Vector3(.306,.615,.306))
    _flush(_new_layer("09 • Listen to the ebb"),21.)
    _host.item(9,p+U*.574,"潮声刻度","按 Q 切换音量。安静下来以后，听听岸边的浪声。",{
        "action":Callable(_host,"toggle_terminal_audio"),"action_hint":"调声音","radius":1.85,"floor_reach":Vector2(1.42,1.93)})

func _cup(p:Vector3) -> void:
    _disc("Ivory",p+U*.004,.112,.008,U,32)
    _tube("Ivory",p+U*.006,p+U*.014,.106,.114,32,false)
    _ring("Gold",p+U*.014,.112,.0023,.002,32)
    _disc("Ivory",p+U*.015,.043,.018,U,25)
    _tube("Porcelain",p+U*.024,p+U*.095,.043,.078,30,false)
    _tube("Ivory",p+U*.024,p+U*.094,.040,.074,30,false)
    _ring("Gold",p+U*.095,.076,.004,.002,32)
    _ring("Turquoise",p+U*.087,.074,.003,.007,32)
    _arc("Ivory",p-Z*.075+U*.068,-Z,U,.031,.009,.009,-.22,PI*1.22,20)

func _mint(p:Vector3) -> void:
    _box("Teak",p+U*.004,Vector3(.173,.008,.271))
    _box("Ivory",p+U*.011,Vector3(.165,.007,.265))
    _box("Gold",p+U*.015,Vector3(.153,.002,.253))
    _box("Ivory",p+U*.016,Vector3(.148,.002,.248))
    # An actual pressed sprig sits under a brass-edged herbarium leaf.
    # Individual serrations, veins and a tied cotton loop survive macro view.
    var start:=p+U*.021-X*.059-Z*.101
    var end:=p+U*.022+X*.047+Z*.071
    _tube("Fir",start,end,.0018,.00094,8)
    for i in 6:
        var side:=1. if i%2==0 else -1.
        var root:=start.lerp(end,.213+.148*i)
        var d:=Vector3(.88*side,.0,.61 if i<5 else .87).normalized()
        if i==4: d=Vector3(.13,0,.991).normalized()
        var lateral:=d.cross(U)
        var length:=.046-.00143*i
        var w:=.015-.001*i
        var mid:=root
        var left:=root
        var right:=root
        for j in range(1,17):
            var t:=j/16.
            var f:=sin(PI*t)
            var m:=root+d*length*t+U*(.004*f+.001*t)
            var offset:=lateral*w*f*(1. if j%2 else .835)
            var l:=m-offset-U*.002*f
            var r:=m+offset-U*.0016*f
            _q("Leaf" if i%2 else "Moss",mid,m,l,left)
            _q("Forest" if i%2 else "Fir",mid,right,r,m)
            _bar("NewLeaf",mid+U*.00018,m+U*.00018,.00045,.00048)
            if j%4==1 and j>1:
                var a:=root.lerp(mid,.749)+U*.001
                _bar("NewLeaf",a,l+U*.00037,.00027,.00029)
                _bar("NewLeaf",a,r+U*.00037,.00027,.00029)
            mid=m
            left=l
            right=r
    for side:float in [-1.,1.]:
        var pos:=start+X*.005+Z*.012
        var loop:=PackedVector3Array()
        for i in 21:
            var a:=TAU*i/20.
            loop.append(pos+X*side*(.008-.008*cos(a))+Z*.0041*sin(a)+U*(.0011+.001*sin(a*.5)))
        _sweep("Weft",loop,U,.0014,.0012)
        _tube("Weft",pos+U*.002,pos+U*.001-X*.004+Z*.012*side,.0011,.0009,7)
    var stamp:=p+Vector3(.048,.018,-.084)
    _ring("Brass",stamp,.016,.0014,.0011,32)
    _ring("Gold",stamp,.012,.00064,.001,28)
    for i in 4:
        var r:=_rad(PI*.5*i)
        _t("Gold",stamp+U*.0006+r*.009,stamp+U*.0006+r.cross(U)*.004,stamp+U*.0006-r.cross(U)*.004)

func _instrument(c:Vector3,submerged:bool) -> Label3D:
    var cool:="Frame" if submerged else "Lace"
    var hot:="Gold" if submerged else "GoldLeaf"
    var bright:="Porcelain" if submerged else "Halo"
    _arc(cool,c,Z,U,2.607,.031,.043,-2.675,2.644,138)
    _arc(hot,c,Z,U,2.645,.012,.021,-2.164,.392,84)
    _arc(hot,c,Z,U,2.645,.012,.021,.459,2.67,72)
    _arc(cool,c,Z,U,2.241,.012,.023,-2.89,-.965,57)
    _arc(cool,c,Z,U,2.241,.012,.023,.965,2.89,57)
    for j in 60:
        if j in [27,28,29,30,31,32,33]: continue
        var a:=TAU*j/60.
        var d:=Z*sin(a)+U*cos(a)
        var p:=c+d*2.589
        _bar(bright if j%5==0 else cool,p,p-d*(.164 if j%5==0 else .075),.013,.018 if j%5==0 else .008,X)
        if j%15==0:
            _disc(hot,p+d*.046,.043,.053,X,12)
    for s:float in [-1.,1.]:
        var foot:=c-U*2.718+Z*s*1.217
        _bar("Brass",foot,foot+U*.491,.047,.055,X)
        _disc("Frame",foot+U*.012,.088,.029,U,17)
        _bar("Gold",c+U*.37+Z*s*1.31,c+U*.37+Z*s*2.576,.014,.016)
    var center:=c+U*.393-X*.076
    for j in 5:
        var p:=center+Z*(j-2)*.498
        _glyph([8,1,9,2,0][j],p+X*.033,"BlueSteel",.049)
        _glyph([8,1,9,2,0][j],p,bright,.027)
    var hub:=c+U*.373+Z*1.32
    _disc(hot,hub,.041,.056,X,12)
    _bar(hot,c-U*.086-Z*.762,c-U*.086+Z*.762,.014,.012)
    if not submerged:
        return _label("H   O   U   R   S",c-U*.283-X*.076,-X,.119,"ffe3bf")
    return null

func _glyph(number:int,p:Vector3,k:String,w:float) -> void:
    var pts:=PackedVector3Array()
    if number==0 or number==8 or number==9:
        if number==0:
            for j in 33:
                var f:=TAU*j/32.
                pts.append(p+Z*.166*sin(f)+U*.315*cos(f))
        elif number==8:
            for j in 45:
                var f:=TAU*j/44.
                pts.append(p+Z*.166*sin(f*2.)*(1.-.094*sin(f))+U*.315*sin(f))
        elif number==9:
            for j in 29:
                var f:=TAU*j/28.+PI*.5
                pts.append(p+Z*.164*sin(f)+U*(.149+.166*cos(f)))
            for j in 10:
                var f:=(j+1)/10.
                pts.append(p+Z*(.164-.241*f*f)+U*(.149-.47*f))
        _sweep(k,pts,X,.033,w)
    elif number==1:
        _sweep(k,PackedVector3Array([p-Z*.129+U*.196,p+Z*.025+U*.312,p+Z*.025-U*.31]),X,.033,w)
        _bar(k,p-Z*.128-U*.308,p+Z*.167-U*.308,w,.033)
    else:
        for j in 19:
            var f:=lerpf(-PI*.46,PI*.71,j/18.)
            pts.append(p+Z*.17*sin(f)+U*(.15+.166*cos(f)))
        pts.append(p-Z*.165-U*.311)
        pts.append(p+Z*.181-U*.311)
        _sweep(k,pts,X,.033,w)

func _spot(id:int,n:String,eye:Vector3,focus:Vector3,fov:=49.) -> void:
    if not _spots.has(id): _spots[id]=[]
    _spots[id].append({"name":n,"eye":eye,"focus":focus,"fov":fov})

func _views() -> void:
    _spot(1,"两圈重合",EYE,WINDOW)
    _spot(1,"圆窗错位",Vector3(3.78,22.78,-9.263),Vector3(0,22.25,.03))
    _spot(1,"沿弧而下",Vector3(6.39,22.115,-4.22),Vector3(0,21.415,0))
    _spot(1,"花与水",Vector3(-2.17,19.76,-9.616),Vector3(.31,21.11,0))
    _spot(1,"水下倒影",Vector3(-4.63,21.29,-6.29),Vector3(.15,14.78,-.2))
    _spot(1,"临窗回望",Vector3(-6.25,21.81,6.31),Vector3(0,21.56,0))
    _spot(1,"侧颜",Vector3(2.52,23.68,-1.45),Vector3(0,23.63,-.06))
    _spot(1,"钟下花环",Vector3(-1.13,18.51,-3.69),Vector3(-.51,18.33,-1.52))
    _spot(8,"海上观轮",Vector3(-12.8,5.71,119.28),Vector3(0,21.32,71.8))
    _spot(8,"掌心与木栏",Vector3(6.25,3.414,80.25),Vector3(7,3.17,79.41))
    _spot(8,"随她看海",Vector3(5.91,3.66,77.344),Vector3(8.796,3.82,82.41))
    _spot(8,"倚栏侧影",Vector3(8.61,3.43,79.87),Vector3(7,3.33,79.06))
    _spot(8,"海风拂面",Vector3(6.875,3.429,79.962),Vector3(7,3.365,79.099))
    _spot(8,"从镜筒看帆",_scope_eye(SCOPE_DOCK),SCOPE_CUTTER,SCOPE_FOV)
    _spot(8,"售票亭",Vector3(-5.53,3.67,81.13),Vector3(-4.92,3.562,76.48))
    _spot(8,"栈桥灯火",Vector3(14.24,3.371,82.73),Vector3(-4.72,4.101,75.9))
    _spot(9,"潮汐线",TIDE+Vector3(-7.75,1.56,.0),TIDE+Vector3(0,1.64,0))
    _spot(9,"八万一千九百二十",TIDE+Vector3(-4.32,1.09,0),TIDE+Vector3(0,1.39,0))
    _spot(9,"平视",TIDE+Vector3(-.793,1.133,.07),TIDE+Vector3(-.087,.986,.0))
    _spot(9,"水镜",TIDE+Vector3(-3.45,.779,1.06),TIDE+U*.07)
    _spot(9,"并肩看海 · 椅上视角",TIDE_SEAT_EYE,TIDE_SEAT_AIM,TIDE_SEAT_FOV)
    _spot(9,"同一座位的地平线",TIDE_SEAT_EYE,Vector3(76.85,1.22,167.9))
    _spot(9,"留下的茶杯",TIDE+Vector3(-.34,.87,-2.52),TIDE+Vector3(.122,.651,-.631))
    _spot(9,"回来的路",TIDE+Vector3(1.52,1.45,-1.55),TIDE+Vector3(-5.41,.98,.72))
    _spot(9,"帆影入夜",TIDE+Vector3(-1.68,1.07,-1.24),TIDE+Vector3(.05,.88,.66))

func get_spots(id:int) -> Array[Dictionary]:
    var list:Array[Dictionary]=[]
    for spot:Dictionary in _spots.get(id,[]): list.append(spot)
    return list

