extends Node3D

const SIGNAGE := preload("res://assets/interface/spatial_sign.gd")
## A walk-through gallery linking the wardrobe rooms to the glasshouse.
## Its two doors open to separate landings; both directions are walkable.
## Eight framed artworks and a separate original study kiosk.
const ROOM:=10
const X_MIN:=15.77
const X_MAX:=27.79
const Z_NORTH:=10.92
const Z_WALL:=18.85
const Z_EDGE:=21.613
const GATES:=[Vector2(16.20,19.05),Vector2(24.54,27.39)]
const Y_SLOPE:=3.0/14.5
const LEVEL_Y:=14.0
const WALK_XZ := [Vector2(25.965,24.),Vector2(25.965,21.60),Vector2(25.965,18.85),Vector2(25.965,15.42),Vector2(21.60,15.42),Vector2(17.625,15.42),Vector2(17.625,18.85),Vector2(17.625,21.60),Vector2(17.625,24.)]
static func route_floor(x:float,z:float)->float:
	return lerpf(LEVEL_Y,bridge_floor(x),clampf((z-Z_WALL)/(21.60-Z_WALL),0.,1.))
const U:=Vector3.UP
const ROW_NORTH:=["private/right01","private/right02","private/right03","private/right04"]
const ROW_SOUTH:=["private/left01","private/left02","private/left03","private/left04"]
var _host
var _font:Font
var _mat:Dictionary={}
var _compare:Dictionary={}
var _stops:=[.30,.53,.74]
var _stop_index:=1

static func floor_at(_x:float)->float:
	return LEVEL_Y

static func bridge_floor(x:float)->float:
	return 12.5+Y_SLOPE*(x-14.5)

func _landing(x:float,z:float)->Vector3:
	return Vector3(x,route_floor(x,z),z)

static func contains(p:Vector3)->bool:
	if p.x<X_MIN-.09 or p.x>X_MAX+.09 or p.z<Z_NORTH-.12 or p.z>Z_EDGE+.014:
		return false
	if absf(p.y-floor_at(p.x))>4.12:return false
	if p.z<Z_WALL+.025:return true
	for gate:Vector2 in GATES:
		if p.x>=gate.x-.03 and p.x<=gate.y+.03:return true
	return false

func _at(x:float, h:float, z:float)->Vector3:
	return Vector3(x,floor_at(x)+h,z)

func _pigment(tint:String,shade:=true)->StandardMaterial3D:
	var key:=tint+str(shade)
	if _mat.has(key):return _mat[key]
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(tint)
	m.roughness=.86
	if not shade:m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	if m.albedo_color.a<1.:
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.disable_receive_shadows=true
	_mat[key]=m
	return m

func _box(p:Vector3,s:Vector3,tint:String,tilt:=Basis.IDENTITY,glow:=false)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.size=s
	node.mesh=mesh
	node.material_override=_pigment(tint,not glow)
	if glow or tint.length()==8:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.transform=Transform3D(tilt,p)
	add_child(node)
	return node

func _support(p:Vector3,s:Vector3,tilt:=Basis.IDENTITY)->void:
	var body:=StaticBody3D.new()
	var cs:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=s
	cs.shape=shape
	body.transform=Transform3D(tilt,p)
	body.add_child(cs)
	add_child(body)

func _text(p:Vector3,front:Vector3,value:String,m:float,c:String,width:=0.)->Label3D:
	var node:=Label3D.new()
	SIGNAGE.set_face(node,value,m,c,width,29.)
	node.transform=Transform3D(Basis.looking_at(-front,U),p)
	add_child(node)
	return node

func _plate(a:float,b:float,z0:float,z1:float,h:=0.,tint:="b4aba1",support:=true)->void:
	var slope:=Basis.IDENTITY
	var size:=Vector3((b-a)/slope.x.x,.188,z1-z0)
	var center:=_at((a+b)*.5,h,(z0+z1)*.5)-slope.y*.094
	_box(center,size,tint,slope)
	if support:_support(center,size,slope)

# Two short ramps accommodate the existing bridge crossfall; only the
# exposed transitions change level. Subdivision keeps triangle joins smooth.
func _transition(g:Vector2)->void:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces:=PackedVector3Array()
	for x:int in 12:
		for z:int in 12:
			var x0:=lerpf(g.x,g.y,x/12.)
			var x1:=lerpf(g.x,g.y,(x+1)/12.)
			var z0:=lerpf(Z_WALL-.009,Z_EDGE,z/12.)
			var z1:=lerpf(Z_WALL-.009,Z_EDGE,(z+1)/12.)
			var a:=_landing(x0,z0)
			var b:=_landing(x1,z0)
			var c:=_landing(x1,z1)
			var d:=_landing(x0,z1)
			var n:Vector3=(d-a).cross(b-a).normalized()
			for v:Vector3 in [a,b,c,a,c,d]:
				tool.set_normal(n)
				tool.add_vertex(v)
				faces.append(v)
	var mesh:=MeshInstance3D.new()
	mesh.name="GateTransition"
	mesh.mesh=tool.commit()
	mesh.material_override=_pigment("b4aba1")
	add_child(mesh)
	var body:=StaticBody3D.new()
	body.name="GateTransitionCollision"
	var shape:=ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision=true
	var collider:=CollisionShape3D.new()
	collider.shape=shape
	body.add_child(collider)
	add_child(body)

func _cross_wall(x:float,z0:float,z1:float)->void:
	var z:float=(z0+z1)*.50
	_box(_at(x,1.795,z),Vector3(.16,3.59,z1-z0),"96a2a2")
	_support(_at(x,1.795,z),Vector3(.161,3.59,z1-z0))
	for v:float in [z0+.06,z1-.06]:
		_box(_at(x,1.79,v),Vector3(.23,3.58,.062),"b09469")
	_box(_at(x,2.49,z),Vector3(.169,.056,z1-z0),"e5d1a8")

func _wall(a:float,b:float,z:float,h:=3.59,offset:=0.,south:=false)->void:
	var slope:=Basis.IDENTITY
	var p:=_at((a+b)*.50,h*.50+offset,z)
	var length:=(b-a)/slope.x.x
	var thick:=.146
	_box(p,Vector3(length,h*slope.x.x,thick),"b3ada0" if south else "334951",slope)
	_support(p,Vector3(length,h*slope.x.x,thick),slope)
	for level:float in [.055,.19,h-.13]:
		_box(_at((a+b)*.5,level+offset,z),Vector3(length,.029,thick+.036),"8e7656" if south else "b89a6d",slope)

func _guard(a:Vector3,b:Vector3)->void:
	var delta:=b-a
	var long:=delta.normalized()
	var side:=long.cross(U).normalized()
	var tilt:=Basis(side,side.cross(long).normalized(),long)
	var center:=(a+b)*.5
	_box(center+U*.515,Vector3(.019,.78,delta.length()-.052),"9abbb832",tilt)
	_box(center+U*.962,Vector3(.063,.085,delta.length()),"6b7d72",tilt)
	_box(center+U*.915,Vector3(.067,.012,delta.length()),"dfba78",tilt)
	_support(center+U*.60,Vector3(.141,1.42,delta.length()),tilt)
	for s:float in [0.,1.]:
		_box(a.lerp(b,s)+U*.515,Vector3(.083,1.03,.078),"5b706a")

func _lamp(p:Vector3,power:float)->void:
	var light:=OmniLight3D.new()
	light.position=p
	light.light_color=Color("ffe5bb")
	light.light_energy=power
	light.omni_range=4.9
	light.omni_attenuation=1.35
	light.shadow_enabled=false
	add_child(light)

func _canvas_material(key:String)->StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.roughness=.95
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var path:="res://assets/paper09/%s.jpg"%key
	if ResourceLoader.exists(path):mat.albedo_texture=load(path)
	else:
		mat.albedo_color=Color("ccc5ab")
		push_error("A paper gallery texture is missing: "+key)
	return mat

func _panel(p:Vector3,k:String)->MeshInstance3D:
	var piece:=MeshInstance3D.new()
	piece.name="Study_"+k.get_file()
	piece.position=p
	piece.material_override=_canvas_material(k)
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece

func _slice(panel:MeshInstance3D,w:float,h:float,normal:float,l:float,r:float)->void:
	var x:=Vector3.RIGHT*normal
	var a:=x*w*(l-.5)
	var b:=x*w*(r-.5)
	var verts:=PackedVector3Array([a+U*h*.5,b+U*h*.5,b-U*h*.5,a-U*h*.5])
	var uv:=PackedVector2Array([Vector2(l,0),Vector2(r,0),Vector2(r,1),Vector2(l,1)])
	var f:=[]
	f.resize(Mesh.ARRAY_MAX)
	f[Mesh.ARRAY_VERTEX]=verts
	f[Mesh.ARRAY_TEX_UV]=uv
	f[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,f)
	panel.mesh=mesh

func _artwork_frame(x:float,z:float,normal:float,w:float,h:float,key:String,order:int)->void:
	var p:=_at(x,1.745,z)
	var face:=Vector3.BACK*normal
	var unit:=.027
	_box(p,Vector3(w+unit*2.,h+unit*2.,.074),"79654e")
	# Slim rails fit the mounted paper exactly, with no oversized backing.
	for side:float in [-1.,1.]:
		_box(p+Vector3.RIGHT*side*(w+unit)*.5+face*.040,Vector3(unit,h+unit*2.,.034),"c6a871")
		_box(p+U*side*(h+unit)*.5+face*.040,Vector3(w,unit,.034),"c6a871")
	var painting:=_panel(p+face*.049,key)
	_slice(painting,w,h,normal,0.,1.)
	var label:="观画位 %02d"%order
	var front:=p+face*2.30
	_host.item(ROOM,p-U*.35+face*.11,label,"",{
		"radius":2.46, "view_wall_art":true, "feature_label":"正面看画", "feature_action":_face_picture.bind(label,p,front,w,h)})
	_host.spot(ROOM,label,_at(x,1.52,z+normal*2.30),p,42. if normal>0. else 39.)

func _face_picture(label:String,center:Vector3,front:Vector3,w:float,h:float)->String:
	# A framed illustration opens straight-on in the ordinary F view.
	var pixels:=get_viewport().get_visible_rect().size
	var aspect:=pixels.x/maxf(1.,pixels.y)
	var fit:=rad_to_deg(2.*atan(.56*maxf(h,w/aspect)/front.distance_to(center)))
	_host._study_item({"title":label,"text":"","point":center,"eye":front,"focus":center,"fov":fit})
	_host.hud.sidebar.hide()
	_host.hud.notice("滚轮调远近    F / Esc 返回",2.2)
	return ""

func _frame(x:float,z:float,normal:float,w:float,h:float,card:Array,compare:=false,height:=1.756)->void:
	var p:=_at(x,height,z)
	var face:=Vector3.BACK*normal
	var mount:=Basis.IDENTITY
	var across:=mount.x
	var up:=mount.y
	var stand:=p+face*.077
	# Physical 4.5 mm standoffs touch both the wall and the backing.
	for u:float in [-1.,1.]:
		for v:float in [-1.,1.]:
			_box(p+across*(w*.42*u)+up*(h*.42*v)-face*.03975,Vector3(.031,.031,.0045),"816646",mount)
	_box(p,Vector3(w+.198,h+.185,.075),"816646",mount)
	_box(p+face*.045,Vector3(w+.128,h+.125,.028),"eae0c9",mount)
	for side:float in [-1.,1.]:
		_box(p+across*(side*(w*.5+.085))+face*.04,Vector3(.019,h+.19,.034),"c8a877",mount)
		_box(p+up*(side*(h*.5+.085))+face*.04,Vector3(w+.197,.019,.034),"c8a877",mount)
	var color:=_panel(stand,card[0])
	color.basis=mount
	if compare:
		var ink:=_panel(stand+face*.001,"face_ink")
		ink.basis=mount
		var slider_home:=stand+face*.035-up*(h*.5+.047)
		var brass_home:=stand+face*.021
		var brass:=_box(brass_home,Vector3(.020,h+.041,.022),"937344",mount)
		var slide:=_box(slider_home,Vector3(.112,.063,.047),"c5a775",mount)
		_compare={"color":color,"ink":ink,"brass":brass,"slide":slide,"w":w,"h":h,"normal":normal,"axis":across,"brass_home":brass_home,"slider_home":slider_home}
		_apply_comparison()
	else:_slice(color,w,h,normal,0.,1.)
	var paper:=p+face*.071-up*(h*.50+.155)
	var dark:=normal>0.
	_box(paper,Vector3(w+.102,.171,.031),"273a41" if dark else "e4d5b7",mount)
	var title:=str(card[1])
	var caption:=_text(paper+face*.021,face,title,.075,"f0e2bd" if dark else "162b30")
	caption.basis=mount*caption.basis
	var focus:=stand-U*.06
	var eye:=_at(x,1.52,z+normal*2.32)
	var extra:={"radius":2.46}
	if compare:
		extra["feature_action"]=_next_layer
		extra["feature_label"]="移动铜尺"
	var record:=str(card[2])
	_host.item(ROOM,stand-U*.368+face*.063,card[1],record,extra)
	_host.spot(ROOM,card[1],eye,focus,42. if dark else 39.)

func _apply_comparison()->void:
	var axis:Vector3=_compare.axis
	var w:float=_compare.w
	var h:float=_compare.h
	var n:float=_compare.normal
	var cut:float=_stops[_stop_index]
	_slice(_compare.color,w,h,n,0.,cut)
	_slice(_compare.ink,w,h,n,cut,1.)
	var shift:=axis*((cut-.5)*w*n)
	_compare.brass.position=_compare.brass_home+shift
	_compare.slide.position=_compare.slider_home+shift

func _next_layer()->String:
	_stop_index=(_stop_index+1)%_stops.size()
	_apply_comparison()
	return ["线稿多一些。留意眼睛和鬓边的线。","线稿和色稿各占一半。可以从眼睛对照两边。","色稿多一些。看看发梢的颜色和脸上的光。"][_stop_index]

func _threshold(g:Vector2)->void:
	var x:float=(g.x+g.y)*.5
	var slope:=Basis.IDENTITY
	for xx:float in [g.x+.036,g.y-.036]:
		_box(_at(xx,1.493,Z_WALL),Vector3(.126,3.006,.204),"8b7654")
		_box(_at(xx,1.443,Z_WALL+.099),Vector3(.035,2.581,.047),"d6bd81")
		_support(_at(xx,1.493,Z_WALL),Vector3(.133,3.006,.204))
	_box(_at(x,2.996,Z_WALL),Vector3((g.y-g.x)/slope.x.x,.224,.228),"33494c",slope)
	_box(_at(x,2.860,Z_WALL),Vector3(2.387,.031,.086),"ead5ac",slope,true)
	# Separate level faces project past the hall beam and bookend fins.
	# At the room and bridge entrances, letters can no longer intersect beams.
	for side:float in [-1.,1.]:
		var toward:=Vector3.BACK*side
		var panel:=_at(x,2.973,Z_WALL+side*.374)
		_box(panel,Vector3(1.74,.375,.071),SIGNAGE.PANEL)
		_box(panel+toward*.039-U*.154,Vector3(1.67,.012,.016),SIGNAGE.GOLD)
		_text(panel+toward*.048,toward,"10  纸上艾拉",.154,SIGNAGE.LIGHT,1.49)

func build(host:Node3D)->void:
	_host=host
	if ResourceLoader.exists("res://assets/fonts/IslaSansV12.otf"):
		_font=load("res://assets/fonts/IslaSansV12.otf")
	_plate(X_MIN,X_MAX,Z_NORTH,Z_WALL)
	var slope:=Basis.IDENTITY
	for j:int in 22:
		var x:float=lerpf(X_MIN,X_MAX,(j+.5)/22.)
		_box(_at(x,.006,(Z_NORTH+Z_WALL)*.5),Vector3(.007,.007,Z_WALL-Z_NORTH-.06),"817b73",slope)
	for z:float in [Z_NORTH+.37,Z_WALL-.28]:
		_box(_at((X_MIN+X_MAX)*.5,.009,z),Vector3(12.03,.008,.024),"ac925f",slope)
	_plate(X_MIN-.051,X_MAX+.051,Z_NORTH-.031,Z_WALL+.067,3.54,"788883",true)
	_wall(X_MIN,X_MAX,Z_NORTH)
	_cross_wall(X_MIN,Z_NORTH,Z_WALL)
	_cross_wall(X_MAX,Z_NORTH,Z_WALL)
	_wall(X_MIN,GATES[0].x,Z_WALL,3.59,0.,true)
	_wall(GATES[0].y,GATES[1].x,Z_WALL,3.59,0.,true)
	_wall(GATES[1].y,X_MAX,Z_WALL,3.59,0.,true)
	for g:Vector2 in GATES:
		_transition(g)
		_threshold(g)
		_guard(_landing(g.x,Z_WALL+.086),_landing(g.x,Z_EDGE-.038))
		_guard(_landing(g.y,Z_WALL+.086),_landing(g.y,Z_EDGE-.038))
		for j:int in 4:
			_box(_landing((g.x+g.y)*.5,Z_WALL+.22+j*.63)+U*.008,Vector3(.118,.015,.034),"e4cc9f")
	for j:int in 8:
		var x:float=lerpf(X_MIN+.31,X_MAX-.31,j/7.)
		for z:float in [Z_NORTH+.159,Z_WALL-.166]:
			_box(_at(x,2.991,z),Vector3(.087,.22,.13),"9d855e")
		_box(_at(x,3.246,(Z_NORTH+Z_WALL)*.50),Vector3(.063,.213,Z_WALL-Z_NORTH-.24),"606b66")
		if j%2==1:
			_box(_at(x,3.105,(Z_NORTH+Z_WALL)*.5),Vector3(.035,.025,4.236),"efd8ac",slope,true)
			_lamp(_at(x,2.98,(Z_NORTH+Z_WALL)*.5),.56)
	for j:int in 4:
		_artwork_frame([17.69,20.40,23.10,25.81][j],Z_NORTH+.111,1.,1.70,1.30,ROW_NORTH[j],j+5)
	for j:int in 4:
		_artwork_frame([19.81,21.13,22.45,23.77][j],Z_WALL-.111,-1.,1.30*11./14.,1.30,ROW_SOUTH[j],j+1)
	# Keep the existing copper slider as a standalone study, not an extra wall picture.
	_box(_at(16.66,.456,13.09),Vector3(.98,.91,.55),"334951")
	_box(_at(16.66,.928,13.09),Vector3(1.04,.044,.59),"c8a877")
	_box(_at(16.66,1.239,12.98),Vector3(.89,.494,.08),"3c4d50")
	_support(_at(16.66,.48,13.09),Vector3(1.04,.96,.59))
	_frame(16.66,13.032,1.,.69,.46,["face","移动铜尺","按 Q 移动铜尺。左边是线稿，右边是色稿；对照眼睛和发丝，看看上色后哪些线条隐去了。"],true,1.247)
	_host.arrival(ROOM,_at(25.61,0.,17.19),_at(22.85,1.74,11.14))
