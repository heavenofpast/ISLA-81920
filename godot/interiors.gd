extends Node3D

const SIGNAGE := preload("res://assets/interface/spatial_sign.gd")
## ISLA · 81920 / 海崖展线的五间室内馆。
## All measurements are metres. Furniture in 04 / 05 is assembled in the
## *same coordinate system* as the authored static exhibits, not eyeballed.
## No imported stills or episode dialogue; image-like wall pieces are geometry.
## Archive fact source: https://www.plastic-memories.jp/sp/character/
##
## Visitor sightlines:
## 02 west -> south; 03 north -> west; 04 east -> west (+ lift north);
## 05 east -> south; 07 north -> east.  Spans at thresholds are 5.50 x 4.30.
const ORIGINS := {
	2: Vector3(39,18,0), 3: Vector3(39,15.5,24), 4: Vector3(6,12.5,24),
	5: Vector3(-29,10.5,24), 7: Vector3(-29,5.5,87)
}
const CREAM = "f1e9d7"
const OYSTER = "ddd6c5"
const BONE = "fbf1d8"
const INK = "23354b"
const SLATE = "506177"
const NIGHT = "16213a"
const GOLD = "ba8c55"
const AMBER = "d8ab68"
const LIGHT = "ffecba"
const WOOD = "925937"
const OAK = "bd8758"
const NUT = "67422e"
const TEAL = "376c64"
const SEA = "9cbeb5"
const GARDEN = "356653"
const LEAF = "73a264"
const BLUE = "87bce0"
const ORANGE = "d57848"
const U = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
const F = Vector3.FORWARD
const WEST = Vector3.LEFT
const SEAT_Y = .460
# Occupied cushions keep the rail height. The insert contours differ just
# enough not to cut through either skirt. Shared with gallery supports.gd.
const TEA_PAD = Vector3(.438,.072,.414)
const TEA_PAD_CENTER = .4213
const WRITING_PAD = Vector3(.424,.076,.414)
const WRITING_PAD_CENTER = .4233
const RUNNER_DROP = .0725
const DESK_Y = .756
const DESK_EDGE = -.173
const ANCHOR_TEA = Vector3(1.25,0,4.067)
const ANCHOR_DESK = Vector3(5.20,0,3.80)
const TEA_ANGLE = -4.0
const DESK_ANGLE = -79.0
const TEA_Y = .728
const TEA_EDGE = -.256
const BLIND_TILT := [7.0,39.0,78.0]
const BLIND_TRANSMISSION := [1.0,.52,.18]
const DAY_WINDOW := [.66,1.0,.58,.07]
const CASE_SELECTIONS := [
	["Uniform_Undershell","Uniform_Sleeveless","Uniform_Tunic","Trim_Sleeveless","Trim_Armhole","Trim_Panel","Trim_Tunic","Trim_OrangePocket","Uniform_DarkStanding","Uniform_StandingReverse","Trim_StandingPiping","Uniform_NotchedReverse","Trim_LapelDarkTurn","Uniform_TieUnderlap","Uniform_TieFacing","Uniform_DarkCollar","Uniform_FoldedCollar","Trim_Collar","Trim_RedTie","Trim_UpperShoulder","Uniform_DarkHip","Trim_Belt"],
	["Uniform_Detached","Uniform_SleeveRolled","Uniform_SleeveTop","Uniform_DarkWrist","Uniform_Wrist","Trim_SleeveCuff","Trim_SleeveOrange","Trim_SleeveStitches","Trim_SleeveSide"],
	["Shoe_","Trim_Boot"]
]
var _host
var _room := 0
var _origin := Vector3.ZERO
var _ground: Node3D
var _bucket: Node3D
var _batches: Dictionary = {}
var _packets: Dictionary = {}
var _matrix := Transform3D.IDENTITY
var _mesh_bank: Dictionary = {}
var _materials: Dictionary = {}
var _textures: Dictionary = {}
var _font: Font
var _rng := RandomNumberGenerator.new()
var _cases: Array = []
var _blinds_state: Node3D
var _window_bounce: OmniLight3D
var _window_stripes: Node3D
var _window_day:=1.0
var _direct_sunlight:Array[Node3D]=[]
var _blind_blades:Array[Node3D]=[]
var _desk_folio:Dictionary={}

func build(host: Node3D) -> void:
	_host = host
	if ResourceLoader.exists("res://assets/fonts/IslaSansV12.otf"):
		_font = load("res://assets/fonts/IslaSansV12.otf") as Font
	for id in [2,3,4,5,7]:
		_room = id
		_origin = ORIGINS[id]
		_rng.seed = 81920 + 763 * id
		_ground = Node3D.new()
		_ground.name = "Gallery_%02d" % id
		_ground.position = _origin
		add_child(_ground)
		_bucket = _ground
		_matrix = Transform3D.IDENTITY
		match id:
			2: _first()
			3: _wardrobe()
			4:
				_greenhouse()
				_workbench_over_water()
			5: _writing_room()
			7: _camera_obscura()
		_bake(_ground,_batches)
		_buckets_clear()
	_host = null

func _buckets_clear() -> void:
	_batches.clear()
	_packets.clear()
	_cases.clear()

func _start(title: String, pos: Vector3, angle := 0.0) -> Node3D:
	# A curated exhibit is its own hierarchy. It keeps its local origin/axes when
	# isolated for the viewer; no table, labels or distant exhibits in its bounds.
	assert(_bucket == _ground)
	var obj := Node3D.new()
	obj.name = title
	_ground.add_child(obj)
	obj.position = pos
	obj.rotation.y = deg_to_rad(angle)
	_bucket = obj
	_matrix = obj.transform.affine_inverse()
	return obj

func _finish() -> Node3D:
	var o := _bucket
	_bake(o,_packets)
	_packets.clear()
	_bucket = _ground
	_matrix = Transform3D.IDENTITY
	return o

func _point(v: Vector3) -> Vector3:
	return _origin+v

func _solid(p: Vector3, dimensions: Vector3, angle := 0.0) -> void:
	_host.solid(_point(p),dimensions.max(Vector3.ONE * .12),angle)

func _plinth(floor_at:Vector3, radius:float, height:float) -> void:
	# Replace the host's common coarse box with a flush circular contact
	# surface. The sculpture's own vertical guard remains separate.
	var body = _host.solid(_point(floor_at+U*(height*.5)),Vector3(radius*2.,height,radius*2.))
	if body is StaticBody3D:
		var collider := body.get_child(0) as CollisionShape3D
		var support := CylinderShape3D.new()
		support.radius=radius
		support.height=height
		collider.shape=support
		body.add_to_group("interior_plinths")
		body.set_meta("plinth_room",_room)

func _statue(file: String, p: Vector3, angle: float, title: String, copy: String) -> Node3D:
	return _host.statue(_room,file,_point(p),angle,1.0,title,copy)

func _look(label: String, eye: Vector3, target: Vector3, fov := 49.) -> void:
	_host.spot(_room,label,_point(eye),_point(target),fov)

func _arrive(p: Vector3, target: Vector3) -> void:
	_host.arrival(_room,_point(p),_point(target))

func _item(p: Vector3, eye: Vector3, label: String, desc: String, object: Node3D = null, radius := 2.6, aim := Vector3.INF) -> void:
	var data := {"eye":_point(eye),"focus":_point(aim if aim.is_finite() else p),"radius":radius}
	if object != null:
		data["object"] = object
		if _room in [4,5] and label in ["一把白瓷壶","留给来客的杯子","薄荷茶罐","茶签还缺半行","两节铜臂灯","折起的页角","深蓝墨水","两只成对的杯子"]:
			data["keep_focus"] = true
	_host.item(_room,_point(p),label,desc,data)

func _seat(p: Vector3, eye: Vector3, focus: Vector3, label: String, desc: String) -> void:
	_host.item(_room,_point(p),label,desc,{"type":"seat","eye":_point(eye),"focus":_point(focus),"radius":2.05})

func _action(p:Vector3,title:String,desc:String,apply:Callable,hint:String,radius:=2.35)->void:
	_host.item(_room,_point(p),title,desc,{"action":apply,"action_hint":hint,"radius":radius})

func _moving(node:Node,property:NodePath,value:Variant,seconds:float)->void:
	var old:Tween=node.get_meta(&"_mechanical_tween") if node.has_meta(&"_mechanical_tween") else null
	if old!=null and old.is_valid():old.kill()
	if seconds<=0.:
		node.set_indexed(property,value)
		return
	var t:=node.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(node,property,value,seconds)
	node.set_meta(&"_mechanical_tween",t)

func set_scene_light(mood:int,seconds:=.21)->void:
	_window_day=DAY_WINDOW[clampi(mood,0,3)]
	for frame:Node3D in _direct_sunlight:
		_ray_gain(frame,_window_day,seconds)
	if is_instance_valid(_blinds_state):
		_window_flux(int(_blinds_state.get_meta(&"detent",0)),seconds)

func _ray_gain(frame:Node3D,gain:float,seconds:float)->void:
	# GL Compatibility ignores geometry-instance transparency. Fade actual
	# material alpha on one private override per daylight strip group instead.
	for n:MultiMeshInstance3D in frame.find_children("*","MultiMeshInstance3D",true,false):
		if n.material_override==null:
			n.material_override=_material("ray").duplicate()
		_moving(n,^"material_override:albedo_color:a",clampf(gain,0.,1.),seconds)

func bookmark_state(room:int)->Dictionary:
	if room!=5:return {}
	var data:Dictionary={}
	if not _desk_folio.is_empty():
		var variant:Node3D=_desk_folio.other
		data["folio"]="pressed_leaf" if variant.visible else "writing"
	if is_instance_valid(_blinds_state):
		data["blind"]=int(_blinds_state.get_meta(&"detent",0))
	return data

func restore_bookmark(room:int,data:Dictionary)->void:
	if room!=5:return
	var folio:Variant=data.get("folio",null)
	if folio is String and folio in ["writing","pressed_leaf"] and not _desk_folio.is_empty():
		_journal_apply(_desk_folio,folio=="pressed_leaf")
	var blind:Variant=data.get("blind",null)
	if blind is int and blind>=0 and blind<BLIND_TILT.size():
		_set_shutter(blind,0.)

# Repeated pieces share a mesh and material. The seating, rail and object
# geometries do not require thousands of nodes or 1 draw call per leaf.
func _material(code: String) -> StandardMaterial3D:
	if _materials.has(code):
		return _materials[code]
	var m := StandardMaterial3D.new()
	m.resource_name = "Pacific_" + code
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = .76
	match code:
		"brass":
			m.metallic = .39
			m.roughness = .32
		"glaze":
			m.metallic = .072
			m.roughness = .24
		"wood":
			m.albedo_texture = _grain()
			m.roughness = .64
		"matte":
			m.roughness = .90
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"foliage":
			m.roughness = .84
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.backlight_enabled = true
			m.backlight = Color(.092,.132,.084)
		"glow":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"glass","gauze","shadow","ray":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = .23 if code == "glass" else .83
			m.metallic = .035
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			if code == "shadow" or code == "ray":
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.albedo_texture = _fade()
				m.render_priority = -3 if code == "shadow" else -4
			elif code == "gauze":
				m.render_priority = -1
			else:
				m.render_priority = 1
	_materials[code] = m
	return m

func _grain() -> Texture2D:
	if _textures.has("timber"):
		return _textures.timber
	var im := Image.create(192,128,false,Image.FORMAT_L8)
	for j in 128:
		var y := TAU*float(j)/128.0
		for i in 192:
			var x := TAU*float(i)/192.0
			var k := y + .09*sin(x+y) + .044*sin(2.0*x-3.0*y) + .032*sin(4.0*x+1.3*sin(y))
			var g := .96+.026*sin(k*13.0)+.014*sin(k*35.0+.45*cos(y*11.0))-.063*pow(maxf(0.0,sin(k*9.0+.7*sin(3.0*k))),9.0)
			im.set_pixel(i,j,Color(g,g,g))
	im.generate_mipmaps()
	_textures.timber = ImageTexture.create_from_image(im)
	return _textures.timber

func _fade() -> Texture2D:
	if _textures.has("gradient"):
		return _textures.gradient
	var im := Image.create(64,64,false,Image.FORMAT_RGBA8)
	for j in 64:
		for i in 64:
			var d := (Vector2(i,j)-Vector2(31.5,31.5)).length()/31.5
			im.set_pixel(i,j,Color(1,1,1,1.0-smoothstep(.25,1.0,d)))
	im.generate_mipmaps()
	_textures.gradient = ImageTexture.create_from_image(im)
	return _textures.gradient

func _basic(shape: String, code: String) -> Mesh:
	var tag := shape+":"+code
	if _mesh_bank.has(tag):
		return _mesh_bank[tag]
	var base: PrimitiveMesh
	match shape:
		"b":
			var b := BoxMesh.new()
			b.size = Vector3.ONE
			base = b
		"c","r","p","t","f":
			var c := CylinderMesh.new()
			c.height = 1.0
			c.bottom_radius = .40 if shape == "f" else .5
			c.top_radius = .01 if shape == "p" else (.32 if shape == "t" else .5)
			c.radial_segments = 36 if shape in ["c","t","f"] else 7
			c.rings = 0
			base = c
		"s","l","d":
			var s := SphereMesh.new()
			s.radius = .5
			s.height = 1.0
			s.radial_segments = 20 if shape == "s" else (6 if shape == "d" else 9)
			s.rings = 10 if shape == "s" else (3 if shape == "d" else 5)
			base = s
		"leaf":
			var lf := _leaf_mesh()
			lf.surface_set_material(0,_material(code))
			_mesh_bank[tag] = lf
			return lf
		_:
			var q := QuadMesh.new()
			q.size = Vector2.ONE
			base = q
	base.material = _material(code)
	_mesh_bank[tag] = base
	return base

func _prim(shape: String, p: Vector3, size: Vector3, tint: String, code: String = "plain", b: Basis = Basis.IDENTITY) -> void:
	var page := _batches if _bucket == _ground else _packets
	var k := shape+"_"+code
	if not page.has(k):
		page[k] = [shape,code,[],[]]
	var xf := Transform3D(b.scaled_local(size),p)
	if _bucket != _ground:
		xf = _matrix*xf
	page[k][2].append(xf)
	page[k][3].append(Color(tint))

func _bake(n: Node3D, page: Dictionary) -> void:
	for k in page:
		var section: Array = page[k]
		var forms: Array = section[2]
		var colors: Array = section[3]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _basic(section[0],section[1])
		mm.instance_count = forms.size()
		for j in forms.size():
			mm.set_instance_transform(j,forms[j])
			mm.set_instance_color(j,colors[j])
		if DisplayServer.get_name()=="headless" or forms.size()<=256:
			mm.set_meta("_lens_xforms",forms.duplicate())
			mm.set_meta("_lens_colors",colors.duplicate())
		var nmm := MultiMeshInstance3D.new()
		nmm.name = k
		nmm.multimesh = mm
		if section[1] in ["glass","gauze","shadow","ray","glow","foliage"] or section[0] == "d":
			nmm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if n == _ground and (section[0] in ["leaf","d"] or section[1] == "shadow"):
			nmm.visibility_range_end = 45.0
			nmm.visibility_range_end_margin = 4.0
		n.add_child(nmm)

func _axis(v: Vector3) -> Basis:
	var y := v.normalized()
	var x := y.cross(X if absf(y.x)<.88 else F).normalized()
	return Basis(x,y,x.cross(y))

func _basis(deg: float) -> Basis:
	return Basis(U,deg_to_rad(deg))

func _box(p: Vector3, s: Vector3, c: String, m: String = "plain", b: Basis = Basis.IDENTITY) -> void:
	_prim("b",p,s,c,m,b)

func _ball(p: Vector3, s: Vector3, c: String, m: String = "plain", b: Basis = Basis.IDENTITY) -> void:
	_prim("s",p,s,c,m,b)

func _disk(p: Vector3, r: float, h: float, c: String, m: String = "plain", b: Basis = Basis.IDENTITY) -> void:
	_prim("c",p,Vector3(r*2.0,h,r*2.0),c,m,b)

func _rod(a: Vector3, b: Vector3, r: float, c: String, m: String = "plain") -> void:
	var v := b-a
	if v.length_squared()<.00000002:
		return
	_prim("r",(a+b)*.5,Vector3(2*r,v.length()+r*.31,2*r),c,m,_axis(v))

func _beam(a: Vector3, b: Vector3, d: float, h: float, c: String, m: String = "plain") -> void:
	var dir := b-a
	if dir.length_squared()<.00000002:
		return
	var v := dir.normalized()
	var third := v.cross(U if absf(v.y)<.95 else X).normalized()
	_box((a+b)*.5,Vector3(dir.length()+.002,h,d),c,m,Basis(v,third.cross(v),third))

func _arc(center: Vector3, a: Vector3, b: Vector3, tube: float, color: String, code := "brass", start := 0.0, end := TAU, count := 40) -> void:
	var prev := center+a*cos(start)+b*sin(start)
	for j in range(1,count+1):
		var q := lerpf(start,end,float(j)/count)
		var cur := center+a*cos(q)+b*sin(q)
		_rod(prev,cur,tube,color,code)
		prev = cur

func _ring(center: Vector3, r: float, tube: float, c: String, m := "brass", count := 32) -> void:
	_arc(center,X*r,Z*r,tube,c,m,0.0,TAU,count)

func _soft(p: Vector3, sx: float, sz: float, opacity := "75", b := Basis.IDENTITY) -> void:
	_prim("q",p+U*.003,Vector3(sx,sz,1),"271c24"+opacity,"shadow",b*Basis(X,-PI*.5))

func _ray(p: Vector3, sx: float, sz: float, c: String, b: Basis) -> void:
	_prim("q",p,Vector3(sx,sz,1),c,"ray",b*Basis(X,-PI*.5))

func _pane(p: Vector3, size: Vector2, c: String, b: Basis) -> void:
	_prim("q",p,Vector3(size.x,size.y,1),c,"glass",b)

func _light(p: Vector3, r: float, strength: float, tint: String) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = Color(tint)
	light.light_energy = strength
	light.omni_range = r
	light.omni_attenuation = 1.3
	light.distance_fade_enabled = true
	light.distance_fade_begin = 28
	light.distance_fade_length = 7
	light.shadow_enabled = false
	_ground.add_child(light)

func _sign(p:Vector3,line:String,height:float,c:String,front:=Z,along:=U,width:=0.) -> void:
	var text := Label3D.new()
	text.transform=_matrix*Transform3D(Basis.looking_at(-front.normalized(),along),p)
	SIGNAGE.set_face(text,line,height,c,width)
	_bucket.add_child(text)

# Curved wall panels, kiln-turned objects and pressed leaves share one
# parametric patch routine. Explicit normals keep the fold and rolled rim soft.
func _patch(rows: Array, colors: Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var pigments := PackedColorArray()
	var indices := PackedInt32Array()
	var uv := PackedVector2Array()
	var m := rows.size()
	var n: int = rows[0].size()
	for j in m:
		for i in n:
			vertices.append(rows[j][i])
			var dx: Vector3 = rows[j][mini(n-1,i+1)]-rows[j][maxi(0,i-1)]
			var dy: Vector3 = rows[mini(m-1,j+1)][i]-rows[maxi(0,j-1)][i]
			var norm := dy.cross(dx).normalized()
			normals.append(U if norm.is_zero_approx() else norm)
			pigments.append(colors[j][i])
			uv.append(Vector2(float(i)/(n-1),float(j)/(m-1)))
			if i>0 and j>0:
				var a := (j-1)*n+i-1
				indices.append_array(PackedInt32Array([a,a+1,a+n, a+1,a+n+1,a+n]))
	var fields := []
	fields.resize(Mesh.ARRAY_MAX)
	fields[Mesh.ARRAY_VERTEX] = vertices
	fields[Mesh.ARRAY_NORMAL] = normals
	fields[Mesh.ARRAY_COLOR] = pigments
	fields[Mesh.ARRAY_TEX_UV] = uv
	fields[Mesh.ARRAY_INDEX] = indices
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,fields)
	return surface

func _skin(tag: String, rows: Array, colors: Array, code: String, two_sided := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = tag
	var skin := _patch(rows,colors)
	var surface := _material(code)
	if two_sided and surface.cull_mode != BaseMaterial3D.CULL_DISABLED:
		surface = surface.duplicate() as StandardMaterial3D
		surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	skin.surface_set_material(0,surface)
	node.mesh = skin
	node.transform = _matrix
	_bucket.add_child(node)
	if code in ["glass","gauze","glow"]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _leaf_mesh() -> ArrayMesh:
	# Midrib ridge, tapered shoulders and edge curling, not a green ellipse.
	var rows := []
	var colors := []
	for j in 7:
		var t := float(j)/6.0
		var row := []
		var shades := []
		for i in 3:
			var side := float(i)-1.0
			var width := .46*pow(maxf(.015,sin(t*PI)),.76)*(.94+.16*cos(t*PI))
			row.append(Vector3(side*width+.04*sin(t*PI),t,.16*sin(t*PI)-.095*absf(side)+.10*t*t))
			shades.append(Color("f7ffe9") if i==1 else (Color("e3f1df") if i==0 else Color("d7e1cd")))
		rows.append(row)
		colors.append(shades)
	return _patch(rows,colors)

func _vessel(p: Vector3, profile: Array, color: String, code := "glaze", b := Basis.IDENTITY, n := 32) -> void:
	var rows := []
	var colors := []
	for pt in profile:
		var row := []
		var pigments := []
		var t := Color(color) if pt.size()==2 else Color(pt[2])
		for i in range(n+1):
			var a := TAU*float(i)/n
			row.append(p+b*Vector3(float(pt[1])*cos(a),pt[0],float(pt[1])*sin(a)))
			pigments.append(t)
		rows.append(row)
		colors.append(pigments)
	_skin("Wheel_thrown",rows,colors,code)

func _pleat(p: Vector3, across: Vector3, height: float, width: float, count: int, color: String, edge: String, amp := .058, fan := .15, sheer := false) -> void:
	var rows := []
	var colors := []
	var v := across.normalized()
	var out := v.cross(U)
	for j in 10:
		var t := float(j)/9.0
		var row := []
		var pigment := []
		for i in range(count*7+1):
			var w := float(i)/(count*7)-.5
			var a := w*TAU*count + .19*sin(w*13.0+t*3.0)
			var drape := amp*sin(a)*(1.3-.32*t)+.015*sin(2*a)
			var location := p+v*(width*w*(1+fan*(1-t)))+out*drape+U*(t*height+.035*(1-t)*cos(6*w+3.4*sin(a)))
			row.append(location)
			pigment.append(Color(edge).lerp(Color(color),.50+.39*cos(a-.36)))
		rows.append(row)
		colors.append(pigment)
	_skin("Drapery",rows,colors,"gauze" if sheer else "matte")

func _cove(p: Vector3, yaw: float, radius: float, lower: float, upper: float, half: float, tint: String, keep: bool = false) -> void:
	# Open concave dress alcove. Local front is -Z, rear lining panel at +Z.
	var b := _basis(yaw)
	var rows := []
	var colors := []
	for y in [lower,(lower+upper)*.5,upper]:
		var row := []
		var pigments := []
		for i in 41:
			var a := lerpf(-half,half,float(i)/40.0)
			row.append(p+U*y+b*Vector3(sin(a)*radius,0,cos(a)*radius))
			pigments.append(Color(tint).darkened(.08*pow(absf(a/half),2.0)+.035*pow(sin(a*16.0),2.0)))
		rows.append(row)
		colors.append(pigments)
	_skin("Pleat_wall",rows,colors,"matte")
	for y in [lower+.034, upper-.034]:
		_arc(p+U*y,b.z*radius,b.x*radius,.030,GOLD,"brass",-half,half,38)
	for s: int in [-1,1]:
		var q := p+b*Vector3(radius*sin(half)*s,0,radius*cos(half))
		_rod(q+U*lower,q+U*upper,.031,AMBER,"brass")
	if keep:
		for i in 8:
			var a := lerpf(-half,half,(float(i)+.5)/8)
			var mid := p+b*Vector3(sin(a)*radius,(lower+upper)*.5,cos(a)*radius)
			_solid(mid,Vector3(radius*half*.25+.05,upper-lower,.14),yaw+rad_to_deg(a))

func _inlay(p: Vector3, w: float, d: float, h: float, c: String, b := Basis.IDENTITY) -> void:
	for s: int in [-1,1]:
		_box(p+b*Vector3(0,0,s*d*.5),Vector3(w+h,.004,h),c,"brass",b)
		_box(p+b*Vector3(s*w*.5,0,0),Vector3(h,.004,d),c,"brass",b)

func _slab(w: float, d: float, c: String) -> void:
	_box(Vector3(0,-.16,0),Vector3(w,.31,d),c)
	for s: int in [-1,1]:
		_box(Vector3(0,-.19,s*(d*.5+.003)),Vector3(w,.061,.03),GOLD,"brass")
		_box(Vector3(s*(w*.5+.003),-.19,0),Vector3(.03,.061,d),GOLD,"brass")

func _tile(w: float,d: float,nx: int,nz: int,tones: Array, kind: String = "plain") -> void:
	_slab(w,d,"776e62")
	var start := Vector3(-w*.5,-.022,-d*.5)
	var dx := w/nx
	var dz := d/nz
	for i in nx:
		for j in nz:
			var col: String = tones[(i*31+j*43+i*j*7)%tones.size()]
			_box(start+Vector3((i+.5)*dx,0,(j+.5)*dz),Vector3(dx-.0045,.044,dz-.0045),col,kind)

func _wall(p: Vector3, width: float, h: float, yaw: float, c: String, glass := false, sill := .16) -> void:
	# "p" is the wall's centre line at floor height; front (basis.z) looks inward.
	var b := _basis(yaw)
	if glass:
		_box(p+U*sill*.5,Vector3(width,sill,.15),c,"",b)
		_box(p+U*(sill+.02),Vector3(width,.042,.18),GOLD,"brass",b)
		_pane(p+U*((h+sill)*.5),Vector2(width-.02,h-sill),"c0e9ec26",b)
		var k := maxi(1,roundi(width/1.83))
		for j in range(k+1):
			_box(p+U*h*.5+b.x*((float(j)/k-.5)*width),Vector3(.060,h,.076),c,"",b)
		_box(p+U*(h-.08),Vector3(width,.148,.13),c,"",b)
	else:
		_box(p+U*h*.5,Vector3(width,h,.18),c,"",b)
		_box(p+U*.086+b.z*.093,Vector3(width,.171,.04),OYSTER,"",b)
		_box(p+U*.181+b.z*.099,Vector3(width,.014,.036),GOLD,"brass",b)
	_solid(p+U*h*.5,Vector3(width,h,.18),yaw)

func _opening(p: Vector3, width: float, h: float, yaw: float, c: String, frame: String, glazing := false, lintel := 4.30, gap := 5.5, offset := 0.0) -> void:
	var b := _basis(yaw)
	var pivot := p+b.x*offset
	for s: int in [-1,1]:
		var wing := (width-gap)*.5-s*offset
		var center := pivot+b.x*(s*(gap+wing)*.5)
		if wing>.014:
			_wall(center,wing,h,yaw,c,glazing)
		var upright := pivot+b.x*s*(gap*.5+.082)
		_box(upright+U*lintel*.5,Vector3(.162,lintel,.30),frame,"",b)
		_box(upright+U*lintel*.5+b.z*.155,Vector3(.026,lintel,.015),AMBER,"brass",b)
		_box(upright+U*.24,Vector3(.158,.48,.36),frame,"brass",b)
	var span := h-lintel
	if span>.003:
		_box(pivot+U*(lintel+span*.5),Vector3(gap+.03,span,.17),c,"",b)
		_solid(pivot+U*(lintel+span*.5),Vector3(gap,span,.18),yaw)
	_box(pivot+U*(lintel+.098),Vector3(gap+.34,.194,.31),frame,"",b)
	_box(pivot+U*(lintel+.023),Vector3(gap-.08,.023,.195),LIGHT,"glow",b)

func _pendant(p: Vector3, top: float, scale: float, warm := true) -> void:
	_rod(Vector3(p.x,top,p.z),p,.009*scale,INK)
	_disk(p+U*.123*scale,.070*scale,.180*scale,GOLD,"brass")
	_prim("t",p,Vector3(.50,.21,.50)*scale,TEAL if warm else INK,"brass")
	_disk(p-U*.109*scale,.233*scale,.02*scale,LIGHT if warm else "d9f0ff","glow")
	_ring(p-U*.11*scale,.243*scale,.011*scale,AMBER)
	_ball(p-U*.119*scale,Vector3(.24,.089,.24)*scale,"fff5cb" if warm else "c9e4fd","glow")

func _table(p: Vector3, b: Basis, w: float,d: float,h: float,wood: String = OAK, timber := .052) -> void:
	_soft(p,w*1.38,d*1.46,"56",b)
	_box(p+U*(h-timber*.5),Vector3(w,timber,d),wood,"wood",b)
	for s: int in [-1,1]:
		_box(p+U*(h-timber*.72)+b.x*s*(w*.5-.008),Vector3(.022,timber*.44,d),NUT,"wood",b)
		_box(p+U*(h-timber*.72)+b.z*s*(d*.5-.008),Vector3(w,timber*.44,.022),NUT,"wood",b)
		for r: int in [-1,1]:
			var foot := p+b*Vector3(s*(w*.5-.087),0,r*(d*.5-.096))
			var upper := p+b*Vector3(s*(w*.5-.135),h-timber+.005,r*(d*.5-.14))
			_rod(foot,upper,.034,NUT,"wood")
			_disk(foot+U*.028,.037,.054,GOLD,"brass")
			_soft(foot,.19,.19,"70")
	_solid(p+U*h*.5,Vector3(w,h,d),rad_to_deg(b.get_euler().y))

func _chair(p: Vector3, angle: float, cushion: String, tag: String = "") -> void:
	var b := _basis(angle)
	var chair := Node3D.new()
	chair.name = tag if tag!="" else "Guest_chair"
	chair.position = p
	chair.rotation.y = deg_to_rad(angle)
	var insert := Vector3(.51,.072,.414)
	var pad_y := SEAT_Y-.036
	if tag=="Tea_seat":
		insert=TEA_PAD
		pad_y=TEA_PAD_CENTER
	elif tag=="Writing_seat":
		insert=WRITING_PAD
		pad_y=WRITING_PAD_CENTER
	chair.set_meta("cushion_top",pad_y+insert.y*.5)
	_ground.add_child(chair)
	_soft(p,.99,.92,"80",b)
	_box(p+U*.392,Vector3(.52,.068,.42),WOOD,"wood",b)
	_ball(p+U*pad_y,insert,cushion,"matte",b)
	for s: int in [-1,1]:
		for r: int in [-1,1]:
			var a := p+b*Vector3(.245*s,.009,.20*r)
			var u := p+b*Vector3(.221*s,.409,.172*r)
			_rod(a,u,.0215,NUT,"wood")
			_disk(a+U*.011,.024,.026,GOLD,"brass")
		_rod(p+b*Vector3(s*.22,.392,.265),p+b*Vector3(s*.227,.946,.358),.021,NUT,"wood")
		_rod(p+b*Vector3(s*.21,.39,.164),p+b*Vector3(s*.219,.39,.283),.021,WOOD,"wood")
		_rod(p+b*Vector3(s*.228,.931,.34),p+b*Vector3(s*.228,.931,.372),.012,GOLD,"brass")
	_box(p+b*Vector3(0,.795,.346),Vector3(.46,.178,.055),WOOD,"wood",b)
	_box(p+b*Vector3(0,.795,.311),Vector3(.398,.134,.023),cushion,"matte",b)
	_solid(p+b*Vector3(0,.47,.051),Vector3(.575,.94,.71),angle)

func _plate(p: Vector3, r: float, tint: String) -> void:
	_soft(p,r*2.6,r*2.6,"55")
	_disk(p+U*.010,r*.82,.019,tint,"glaze")
	_disk(p+U*.019,r,.012,tint,"glaze")
	_ring(p+U*.026,r*.92,.0021,GOLD,"brass",28)

func _book(p: Vector3, b: Basis, s: float, c: String, strap := false) -> void:
	_box(p+U*.017*s,Vector3(.239,.031,.162)*s,CREAM,"",b)
	for sign_y in [-1,1]:
		_box(p+U*(.017+sign_y*.017)*s,Vector3(.247,.0036,.175)*s,c,"matte",b)
	_box(p+b*Vector3(0,.017,.083)*s,Vector3(.249,.037,.011)*s,c,"matte",b)
	for x0 in [-.091,.091]:
		_box(p+b*Vector3(x0,.017,.089)*s,Vector3(.01,.022,.0025)*s,AMBER,"brass",b)
	if strap:
		_box(p+b*Vector3(.074,.021,0)*s,Vector3(.014,.038,.178)*s,OAK,"wood",b)
		_box(p+b*Vector3(-.024,.036,0)*s,Vector3(.095,.002,.031)*s,GOLD,"brass",b)

func _stack(p: Vector3, b: Basis, n: int, s := 1.0) -> void:
	for j in n:
		_book(p+U*j*.038*s,b*_basis(sin(j*1.42)*5.0),s,[TEAL,"ac674b",SLATE,NUT,ORANGE][j%5],j==n-1)

func _carton(p: Vector3,b: Basis,w: float,h: float,d: float,c: String) -> void:
	_box(p+U*h*.49,Vector3(w,h*.98,d),c,"matte",b)
	_box(p+U*h*.945,Vector3(w+.011,h*.094,d+.011),Color(c).lightened(.095).to_html(false),"matte",b)
	_box(p+U*h*.495+b.z*(d*.5+.002),Vector3(w*.36,h*.31,.011),GOLD,"brass",b)
	_box(p+U*h*.495+b.z*(d*.5+.009),Vector3(w*.31,h*.228,.006),BONE,"",b)
	_box(p+U*h*.495+b.z*(d*.5+.013),Vector3(w*.22,h*.036,.002),INK,"",b)

# 02 · Unfolding files
# The ceiling fans open like a ring binder. Clothing cases contain the actual
# tunic, sleeve and shoe meshes from the classic uniform, not stand-in blocks.
func _first() -> void:
	_tile(20,16,12,10,["cdcfc7","d3d3c8","ced2cd","cbd0c7"])
	_opening(Vector3(-10,0,0),16,5.45,90,"a9c0c1",INK)
	_opening(Vector3(0,0,8),20,5.45,180,"a9c0c1",INK)
	_wall(Vector3(0,0,-8),20,5.45,0,"496672")
	_wall(Vector3(10,0,0),16,5.45,-90,"748e96")
	_box(Vector3(0,5.50,0),Vector3(20.18,.15,16.16),OYSTER)
	# The archive's tall "pages" fold inward toward a luminous central slit.
	for j in 23:
		var x := (j-11)*.86
		for s: int in [-1,1]:
			var a := Vector3(x,4.65+.19*cos(.55*j),7.9*s)
			var b := Vector3(x,5.205,1.03*s)
			var rise := (b-a).normalized()
			var side := X.cross(rise).normalized()
			var panel := Basis(X,rise,side)
			_box((a+b)*.5,Vector3(.73,a.distance_to(b),.084),CREAM if j%3 else OYSTER,"",panel)
			_rod(a-X*.38,b-X*.38,.020,"708d8e","brass")
			if j%4==1:
				_rod(a+X*.36-U*.075,b+X*.36-U*.075,.021,LIGHT,"glow")
	_box(Vector3(0,5.20,0),Vector3(19.72,.104,1.85),"e5f2ef","glow")
	for z in [-.96,.96]:
		_box(Vector3(0,5.14,z),Vector3(19.80,.096,.108),GOLD,"brass")
	for x in [-7.7,-4.4,-1.1,2.2,5.5,8.8]:
		_box(Vector3(x,5.13,0),Vector3(.041,.05,1.98),SLATE,"brass")
	# Silhouette framed by an open archive index, never by a screen.
	var p := Vector3(.38,.105,-1.65)
	_soft(p-U*.105,2.6,2.65,"59")
	_disk(p-U*.066,1.045,.078,INK)
	_disk(p-U*.025,1.015,.05,"e2dcce","glaze")
	_ring(p-U*.044,1.015,.016,LIGHT,"glow",58)
	_ring(p+U*.003,.91,.008,GOLD,"brass",76)
	_plinth(p-U*.105,1.045,.105)
	var archive_sculpt := _statue("isla_folder",p,86.0,"资料夹与回身","艾拉回过身，资料夹还抱在胸前。靠近一点，可以看见她的手指压在封边上。")
	_arrive(Vector3(-3.32,0,-.749),p+U*1.029)
	_archive_datum(p,archive_sculpt)
	_reception_desk(Vector3(3.652,0,2.482),-103.)
	_dispatch_wall()
	_look("从门口遇见她",Vector3(-4.70,1.57,-.24),p+U*1.20)
	_look("停下来的脚步",Vector3(-1.404,.88,-3.05),p+U*.818)
	_look("侧颜与资料夹",Vector3(-.98,1.49,-.05),p+U*1.25)
	_look("双马尾的背影",Vector3(2.20,1.64,-2.46),p+U*1.34)
	var panel := Vector3(4.08,0,-2.26)
	var b := _basis(-90)
	_soft(panel,1.05,5.12,"56")
	for k in 7:
		var d := k-3.0
		var h := 3.15+.62*cos(d*.51)
		_box(panel+b*Vector3(.57*d,h*.5,-.068*absf(d)),Vector3(.561,h,.11),"2e5061" if k%2==0 else "355868","matte",b)
		_box(panel+b*Vector3(.57*d,h-.016,-.068*absf(d)),Vector3(.56,.041,.13),GOLD,"brass",b)
	_box(panel+b*Vector3(0,2.58,.08),Vector3(3.39,.93,.095),SIGNAGE.PANEL,"",b)
	_sign(panel+b*Vector3(0,2.74,.138),"第一终端服务部",.232,SIGNAGE.LIGHT,WEST,U,3.0)
	_sign(panel+b*Vector3(0,2.39,.138),"02  搭档初成",.117,SIGNAGE.GOLD,WEST,U,2.9)
	_solid(panel+U*1.88,Vector3(.40,3.76,4.02))
	for s: int in [-1,1]:
		_box(panel+b*Vector3(1.654*s,2.577,.139),Vector3(.011,.868,.008),GOLD,"brass",b)
		_box(panel+b*Vector3(0,2.577+.42*s,.139),Vector3(3.306,.012,.008),GOLD,"brass",b)
		_box(panel+b*Vector3(1.89*s,1.53,-.142),Vector3(.016,2.967,.015),LIGHT,"glow",b)
	_box(panel+b*Vector3(0,.13,.073),Vector3(3.72,.036,.06),GOLD,"brass",b)
	_light(p+Vector3(-1.88,2.33,1.45),5.43,.69,"f7e5c5")
	# Fragments are lit from the top of the cases at human eye level.
	var classic: Node3D
	if ResourceLoader.exists("res://assets/character/isla.glb"):
		classic = (load("res://assets/character/isla.glb") as PackedScene).instantiate() as Node3D
	for j in 3:
		var stand := Vector3(-5.45+j*2.86,0,-5.96)
		_case(stand,j,classic)
	if classic:
		classic.free()
	_sign(Vector3(-2.59,3.03,-7.86),"制服分解",.182,SIGNAGE.LIGHT,Z,U,1.55)
	for ix in 4:
		var x := -6.87+ix*2.86
		_box(Vector3(x,2.08,-7.835),Vector3(.040,3.99,.11),AMBER,"brass")
		_box(Vector3(x,3.86,-7.752),Vector3(.027,.29,.03),LIGHT,"glow")
	_box(Vector3(-2.58,3.81,-7.83),Vector3(8.66,.022,.05),GOLD,"brass")
	_look("制服分解",Vector3(-2.59,1.421,-.56),Vector3(-2.59,1.624,-5.96))
	# Eastern wall: real filing drawers. The one open drawer holds an index.
	var chest := Vector3(8.62,0,-1.80)
	_archive_drawers(chest,b)
	# Matching pair of travel cases and the return log stand apart from the
	# files so the silhouettes can be read without labels.
	var table := Vector3(6.66,0,5.94)
	_table(table,Basis.IDENTITY,3.80,1.26,.866,"aa7952")
	var case_at := table+Vector3(.98,.866,0)
	_soft(case_at,1.095,.538,"65")
	_start("Travel_case",case_at,-8.0)
	_suitcase(case_at,_basis(-8.0))
	var bag := _finish()
	_item(case_at+U*.202,case_at+Vector3(-.54,.49,-.81),"两枚搭扣","旧栗色的皮箱，提手与四角都多缝了一层护皮。两枚搭扣藏在把手旁，合上它就可以出门了。",bag)
	var p2 := table+Vector3(-.715,.867,-.043)
	_start("Return_envelopes",p2,8.0)
	_stack(p2,_basis(8.0),2,.83)
	var files := _finish()
	_item(p2+U*.081,p2+Vector3(.215,.401,-.57),"归档封套","两只旧纸套收着外勤卡。封套边上空出的一小截，刚好能别住工牌。",files)
	var p3 := table+Vector3(-1.55,.870,.10)
	_start("Duty_tag",p3,20)
	_badge(p3,_basis(20.0))
	var badge := _finish()
	_item(p3+U*.036,p3+Vector3(-.03,.46,-.24),"双面工牌","正面朝外时能认出工牌。翻到背面，是一整块磨砂蓝。",badge,2.1)
	_look("归档之前",table+Vector3(.09,1.73,-2.42),table+Vector3(0,1.013,0))
	# Brass link diagram is a pair, not a wall of unverified biographical data.
	var rear := Vector3(-6.09,0,7.79)
	_box(rear+U*2.30,Vector3(5.27,3.76,.12),"e1ddcc")
	_box(rear+U*2.30+F*.08,Vector3(4.94,3.43,.049),INK)
	for s: int in [-1,1]:
		var at := rear+Vector3(1.04*s,2.12,-.132)
		_arc(at,X*.68,U*.68,.018,GOLD,"brass",0,TAU,48)
		_sign(at+F*.018,"艾拉" if s>0 else "水柿司",.219,BONE,F)
		_sign(at+F*.018-U*.30,"Giftia" if s>0 else "搭档",.086,SIGNAGE.GOLD,F,U,.92)
	_rod(rear+Vector3(-.36,2.12,-.14),rear+Vector3(.36,2.12,-.14),.014,LIGHT,"glow")
	_sign(rear+Vector3(0,3.39,-.139),"搭档",.229,SIGNAGE.GOLD,F,U,1.42)
	_solid(rear+U*1.98,Vector3(5.33,3.98,.34))
	_item(rear+Vector3(0,2.12,-.135),rear+Vector3(0,2.14,-3.21),"第一天的搭档","司刚到第一终端服务部时，对工作还不熟悉。和他搭档的，是已经在这里工作了一段时间的艾拉。",null,3.55)
	_look("搭档",rear+Vector3(0,1.71,-3.27),rear+Vector3(0,2.10,-.145))
	for i in range(11):
		var t := float(i)/10.0
		var a := X*lerpf(-9.56,-2.68,t)+Z*(.39+.36*t*t)
		_box(a+U*.009,Vector3(.13,.013,.022),AMBER,"brass")
	_arc(Vector3(-2.70,.008,3.42),F*2.67,X*2.67,.013,GOLD,"brass",0,PI*.5,28)
	_box(Vector3(-.031,.009,5.62),Vector3(.028,.012,4.39),GOLD,"brass")

func _case(q: Vector3, j: int, source: Node3D) -> void:
	var captions := ["领口与领带","分体袖与袖口","鞋面与靴底"]
	var texts := [
		"从同一套制服拆下的上衣。深色内层在领口露出很窄的一圈，红领带把视线向上引回脸部。",
		"袖片与无袖上衣分别成形。翻到背面，能看出橙色滚边怎样接回深色护腕。",
		"一双鞋朝向稍有不同。顺着鞋头往下看，可以辨认靴面、沿条和外底之间的三层轮廓。"
	]
	_soft(q,2.5,1.8,"64")
	_box(q+U*.085,Vector3(1.46,.17,1.03),INK)
	_box(q+U*.475,Vector3(1.62,.682,1.126),"e2dcc8")
	_box(q+U*.842,Vector3(1.706,.06,1.196),GOLD,"brass")
	_box(q+U*.882,Vector3(1.683,.024,1.15),INK)
	_ring(q+U*.897,.555 if j==1 else .438,.007,AMBER)
	_sign(q+Vector3(0,.515,.567),captions[j],.126,INK)
	_sign(q+Vector3(0,.304,.567),"%02d" % (j+1),.080,SIGNAGE.INK,Z,U,.63)
	for s: int in [-1,1]:
		for v: int in [-1,1]:
			_rod(q+Vector3(.828*s,.863,.569*v),q+Vector3(.828*s,2.028,.569*v),.011,GOLD,"brass")
		_pane(q+Vector3(0,1.427,.57*s),Vector2(1.63,1.117),"a6dae41b",Basis.IDENTITY)
		_pane(q+Vector3(.832*s,1.427,0),Vector2(1.104,1.117),"a6dbe620",_basis(90))
	_box(q+U*2.006,Vector3(1.706,.067,1.195),INK)
	_box(q+U*1.964,Vector3(1.40,.014,.86),"f3ecda","glow")
	_disk(q+U*.918,.535 if j==1 else .34,.048,"4b606b","brass")
	_solid(q+U*1.02,Vector3(1.719,2.05,1.22))
	if not source:
		return
	var group := _start("Wardrobe_cut_%d"%(j+1),q+U*.942,160.0-j*3.0)
	var pieces := []
	var bounds := AABB()
	for node in source.get_children():
		if not node is MeshInstance3D:
			continue
		for prefix in CASE_SELECTIONS[j]:
			if String(node.name).begins_with(prefix):
				var geo := node as MeshInstance3D
				var rect := geo.transform*geo.get_aabb()
				bounds = rect if pieces.is_empty() else bounds.merge(rect)
				pieces.append(geo)
				break
	if pieces.is_empty():
		push_error("Canonical uniform part names missing in study %d"%(j+1))
		_finish()
		return
	var zoom := minf(.735/bounds.size.y,1.008/bounds.size.x)
	var anchor := Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	var sh := StandardMaterial3D.new()
	sh.vertex_color_use_as_albedo = true
	sh.vertex_color_is_srgb = false
	sh.cull_mode = BaseMaterial3D.CULL_DISABLED
	sh.roughness = .87
	for src: MeshInstance3D in pieces:
		var piece := MeshInstance3D.new()
		piece.mesh = src.mesh
		piece.name = src.name
		piece.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*zoom),-anchor*zoom)*src.transform
		piece.material_override = sh
		group.add_child(piece)
	group.set_meta("source_mesh_count",pieces.size())
	group.set_meta("study_scale",zoom)
	_finish()
	_item(q+U*(.942+bounds.size.y*zoom*.5),q+Vector3(-.03,1.41,1.37),captions[j],texts[j],group,2.63)

func _archive_drawers(p: Vector3, b: Basis) -> void:
	_soft(p,2.2,10.8,"67")
	_box(p+U*1.91,Vector3(9.35,3.82,.92),"233948","",b)
	_box(p+U*3.858,Vector3(9.47,.094,1.028),AMBER,"brass",b)
	for x in 10:
		var k := (x-4.5)*.916
		for y in 8:
			var origin := p+b*Vector3(k,.312+y*.453,.49)
			var is_open := x==5 and y==1
			var c: String = ["456470","3f606d","345765"][posmod(x*17+y*29,3)]
			if is_open:
				_start("Isla_personnel_file",origin,-90.)
			var face := origin
			_box(face,Vector3(.895,.433,.079),c,"",b)
			_box(face+b*Vector3(0,.055,.045),Vector3(.344,.137,.023),GOLD,"brass",b)
			_box(face+b*Vector3(0,.055,.059),Vector3(.304,.112,.008),CREAM,"",b)
			if not is_open: _box(face+b*Vector3(0,.055,.064),Vector3(.212,.017,.005),INK,"",b)
			_rod(face+b*Vector3(-.093,-.088,.094),face+b*Vector3(.093,-.088,.094),.015,AMBER,"brass")
			for s: int in [-1,1]:
				_rod(face+b*Vector3(.085*s,-.088,.044),face+b*Vector3(.085*s,-.088,.094),.011,GOLD,"brass")
			if is_open:
				_box(origin+b*Vector3(0,-.18,-.276),Vector3(.84,.040,.53),OAK,"wood",b)
				for s: int in [-1,1]:
					_box(origin+b*Vector3(.398*s,0,-.276),Vector3(.04,.366,.53),OAK,"wood",b)
				for i in 7:
					var file := origin + b*Vector3(.0,-.003,-.48+i*.061)
					_box(file,Vector3(.732,.38,.038),OYSTER if i%2==0 else OAK,"",b)
					_box(file+b*Vector3((i%3-1)*.18,.212,.00),Vector3(.166,.074,.034),TEAL if i%2==0 else ORANGE,"",b)
				_sign(face+b*Vector3(.0,.057,.070),"I S L A",.073,INK,b.z)
				_box(face+b*Vector3(-.362,-.016,.049),Vector3(.026,.344,.019),AMBER,"glow",b)
				_box(face+b*Vector3(.362,-.016,.049),Vector3(.026,.344,.019),AMBER,"glow",b)
				var drawer := _finish()
				var point := _point(origin+b*Vector3(.010,.07,.109))
				var focus := _point(origin+b*Vector3(.026,.174,.268))
				var eye := _point(origin+b*Vector3(-.104,.977,1.511))
				_host.item(2,point,"艾拉的档案","艾拉是 SAI 开发的 Giftia，平时不太外露情绪。她和水柿司所在的部门负责接回即将到达使用期限的 Giftia。",{"eye":eye,"focus":focus,"radius":2.75,"drawer":drawer,"open_offset":b.z*.53})
				_solid(origin+b.z*.253,Vector3(.921,.488,.623),-90.)
	_solid(p+U*1.94,Vector3(9.40,3.89,1.133),-90.0)
	_look("档案抽屉",p+b*Vector3(.62,1.39,2.39),p+b*Vector3(.46,.914,.86))

func _suitcase(p: Vector3, b: Basis) -> void:
	_box(p+U*.183,Vector3(.594,.361,.202),"965e42","matte",b)
	for y in [.025,.344]:
		_box(p+U*y,Vector3(.603,.026,.211),WOOD,"wood",b)
	for s: int in [-1,1]:
		_box(p+b*Vector3(.189*s,.184,0),Vector3(.048,.365,.214),"633a2a","matte",b)
		for z in [-1,1]:
			_box(p+b*Vector3(.189*s,.255,.111*z),Vector3(.057,.060,.014),GOLD,"brass",b)
			_box(p+b*Vector3(.189*s,.266,.120*z),Vector3(.028,.025,.007),AMBER,"brass",b)
			for y in [.025,.342]:
				_ball(p+b*Vector3(.282*s,y,.091*z),Vector3(.054,.054,.047),NUT,"",b)
			for t in 9:
				var x := lerpf(-.16,.16,float(t)/8.0)
				_box(p+b*Vector3(x,.319,.103*z),Vector3(.012,.0022,.003),OYSTER,"",b)
		_box(p+b*Vector3(.081*s,.37,0),Vector3(.036,.029,.062),AMBER,"brass",b)
		_rod(p+b*Vector3(.081*s,.37,0),p+b*Vector3(.071*s,.429,0),.011,WOOD,"wood")
	_rod(p+b*Vector3(-.073,.428,0),p+b*Vector3(.073,.428,0),.0169,NUT,"wood")
	_box(p+b*Vector3(0,.179,-.104),Vector3(.093,.046,.01),AMBER,"brass",b)

func _badge(p: Vector3, b: Basis) -> void:
	_box(p+U*.027,Vector3(.196,.044,.129),INK,"",b)
	_box(p+U*.051,Vector3(.185,.01,.118),"ccd8d2","",b)
	_box(p+b*Vector3(-.054,.058,0),Vector3(.051,.004,.077),TEAL,"",b)
	for k in 4:
		_box(p+b*Vector3(.033,.058,-.031+.017*k),Vector3(.089-.012*k,.003,.006),SLATE,"",b)
	_arc(p+b*Vector3(0,.017,.133),b.x*.074,b.z*.068,.006,AMBER,"brass",0,TAU,26)
	_box(p+b*Vector3(0,.015,.059),Vector3(.043,.022,.018),GOLD,"brass",b)


# 03 · The atelier. All five looks share a plinth height and an equal-size
# pool of light. The bridge opening is left unframed at eye level.
func _wardrobe() -> void:
	_tile(20,18,8,8,["d8cabd","d5cabf","dacdc2","d6c6b6"])
	_opening(Vector3(0,0,-9),20,5.4,0,"d9ccbd","735949")
	_opening(Vector3(-10,0,0),18,5.4,90,"936c53","79533e",true)
	_wall(Vector3(0,0,9),20,5.4,180,"dbccbd")
	_wall(Vector3(10,0,0),18,5.4,-90,"c7b9b5")
	_box(Vector3(0,5.48,0),Vector3(20.18,.21,18.10),"f0e4d0")
	# Sidelight slots / ribbed vaulted lining. The seams are spaced exactly
	# like the brass stitching on the dressmakers' worktop.
	for s: int in [-1,1]:
		for j in 13:
			var p := Vector3(-8.84+1.47*j,5.035,4.95*s)
			_box(p,Vector3(.93,.124,7.22),"f2e6ce","matte",Basis(X,.037*s))
			_rod(p+Vector3(-.52,.066,-3.65),p+Vector3(-.52,-.066,3.65),.011,AMBER,"brass")
			_rod(p+Vector3(.52,.066,-3.65),p+Vector3(.52,-.066,3.65),.011,AMBER,"brass")
		_box(Vector3(0,5.12,1.144*s),Vector3(19.82,.112,.055),LIGHT,"glow")
		_pleat(Vector3(6.54*s,.10,8.73),X,4.77,5.84,26,"c9a094","926d68",.091,.105)
	for j: int in [0,3]:
		_box(Vector3(-9.82,2.60,(j-1.5)*3.62),Vector3(.09,4.84,.049),AMBER,"brass")
	for j in 66:
		var d := float(j)*TAU/66.0
		var t := Vector3(cos(d),0,sin(d))
		var at := Vector3(1.68,4.61,1.05)+t*2.39
		_rod(at,at+U*.26,.021 if j%3 else .028,GOLD,"brass")
		if j%6==0:
			_rod(at+U*.26,at+U*.79,.008,NUT)
	for y in [4.59,4.87]:
		_ring(Vector3(1.68,y,1.05),2.39,.046,AMBER,"brass",80)
	_ring(Vector3(1.68,4.58,1.05),2.354,.027,LIGHT,"glow",96)
	var hero := Vector3(1.68,0,1.05)
	_stage(hero,"c98968",false)
	_statue("isla_ribbon",hero+U*.105,21.0,"轻拢发梢","她抬手拢起一束银发，手腕停在侧脸旁，恰好露出一段袖口。杏色针织衫与百褶裙为同人设计。")
	_arrive(Vector3(.287,0,-2.634),hero+U*1.059)
	_cutroom(hero)
	_cloth_mockup(Vector3(2.47,0,-6.77))
	_salon_chair(Vector3(-4.115,0,-1.861))
	_look("抬手的瞬间",Vector3(.68,1.47,-1.81),hero+U*1.35)
	_look("袖口贴近侧脸",hero+Vector3(-.970,1.440,-.83),hero+Vector3(-.015,1.429,0),31.)
	_look("身后衣褶",hero+Vector3(-.45,1.46,2.13),hero+U*.97)
	# The archive and three alternate looks face the aisle, not a flat wall.
	var positions := [Vector3(-5.79,0,-4.13),Vector3(6.43,0,-4.27),Vector3(6.49,0,4.48),Vector3(-5.84,0,4.28)]
	var directions := [-128.0,128.0,49.0,-50.0]
	var coat := _has_pieces("isla_01","Uniform_WinterCoat")
	var tones := ["395865","65758c" if coat else "685366","455269","688373"]
	var sets := ["isla","isla_01","isla_02","isla_03"]
	var names := ["经典工作制服","冬季外套" if coat else "冬日执勤 · 工牌","训练服","日常便服"]
	var notes := [
		"先记住白色和深色内层的比例。走到下一座展龛时，可以从领口开始，看看袖子和靴子都有哪些变化。",
		"围巾从翻领上绕过，双排扣沿着前襟落下来。转到侧面，能看清发束和外套之间的空隙。冬季外套为同人设计。" if coat else "制服前多了一条红色挂绳，卡片从领结下方垂下来。再去搭档初成看看桌上的工牌，两张卡的颜色和夹扣并不一样。",
		"肩带的珊瑚色在腕带上重复了一次。看脚踝处，最后一道细窄的暖色把视线收住。",
		"荷叶领和短袖的边缘都收了一圈细褶。绕到这座展龛的窗边，深绿的裙褶会与玻璃房里的叶片连在一起。"
	]
	for j in 4:
		var p: Vector3 = positions[j]
		var ang: float = directions[j]
		var b := _basis(ang)
		_stage(p,tones[j],true)
		_statue(sets[j],p+U*.105,ang,names[j],notes[j])
		_cove(p,ang,2.056,.001,3.18,1.03,tones[j],true)
		var sign_at := p+b.z*2.027
		_box(sign_at+U*2.66,Vector3(1.566,.405,.048),SIGNAGE.PANEL,"",b)
		_sign(sign_at+U*2.673-b.z*.028,names[j],.132,SIGNAGE.LIGHT,-b.z,U,1.30)
		_pendant(p+U*3.51,5.25,1.16,true)
		for v: int in [-1,1]:
			_rod(p+b*Vector3(v*.73,3.18,1.925),p+b*Vector3(v*.73,4.95,1.925),.009,GOLD,"brass")
		_look(names[j]+" · 等高",p-b.z*2.834+U*1.368,p+U*1.077)
	_light(hero+Vector3(-1.40,2.78,-1.16),5.62,.79,"ffdfc8")
	# A miniature workbench between the alcoves. The swatches have identical
	# colours to the glazed alcove lining, in walking order.
	var p := Vector3(-.64,0,6.46)
	_table(p,Basis.IDENTITY,5.02,1.34,.85,"bc8c61")
	_box(p+U*.855,Vector3(4.77,.011,1.14),"e7ddcb","matte")
	for j in 42:
		var at := p+Vector3(-2.31+.112*j,.863,-.52)
		_box(at,Vector3(.007,.004,.056 if j%5==0 else .022),"937155")
	var sw := p+Vector3(-1.81,.864,-.08)
	_start("Swatches",sw,-5)
	for j in 4:
		var b := _basis(-24.+j*15.)
		var at := sw+U*(.017*j+.008)+b.z*.125
		_box(at,Vector3(.188,.016,.395),tones[j],"matte",b)
		_box(at+b*Vector3(0,.010,.11),Vector3(.178,.002,.012),AMBER,"brass",b)
		for m in 9:
			_box(at+b*Vector3((m-4)*.023,.002,.198),Vector3(.014,.007,.025),tones[j],"matte",b)
	_disk(sw-Z*.046+U*.041,.019,.082,GOLD,"brass")
	var swatches := _finish()
	_item(sw+U*.044+Z*.12,sw+Vector3(-.1,.59,-.35),"四张色样","按展台顺序看，四块布分别是制服的深青、%s、训练服的藏蓝和便服的草绿。"%("冬装的雾蓝" if coat else "执勤的烟紫"),swatches)
	var thread := p+Vector3(-1.00,.862,.04)
	_start("Thread_set",thread)
	for j in 3:
		var k := thread+Vector3((j-1)*.141,0,.085*cos(3*j))
		var c: String = [ORANGE,CREAM,INK][j]
		_disk(k+U*.095,.044,.161,c,"matte")
		for y in [.008,.181]:
			_disk(k+U*y,.06,.016,WOOD,"wood")
		for i in 12:
			_ring(k+U*(.03+i*.012),.044,.0021,Color(c).lightened(.16).to_html(false),"",10)
		_disk(k+U*.192,.013,.004,NUT)
	var spools := _finish()
	_item(thread+U*.111,thread+Vector3(.25,.28,-.54),"三色线轴","米白、藏蓝和橙色三卷线并排放着。制服袖口窄窄的那道边，用的就是这样的橙色。",spools)
	var paper := p+Vector3(-.10,.862,-.04)
	_start("Sewing_pattern",paper)
	_pattern(paper)
	var pattern := _finish()
	_item(paper+U*.021,paper+Vector3(.03,.67,-.37),"领片纸样","纸样上的两条曲线分别标出领片的外缘和缝份。沿领口贴合脖子的方向，弧度渐渐放缓。",pattern,2.36)
	var chalk := p+Vector3(.76,.86,-.247)
	_start("Chalk_and_rule",chalk)
	var rule := _basis(12.6)
	_box(chalk+U*.010,Vector3(.62,.018,.077),OAK,"wood",rule)
	for k in 41:
		_box(chalk+rule*Vector3((k-20)*.014,.02,-.021),Vector3(.003,.001,.026 if k%5==0 else .015),NUT,"",rule)
	_prim("t",chalk+Vector3(.024,.016,.112),Vector3(.092,.028,.082),BONE,"glaze")
	var yard := _finish()
	_item(chalk+U*.023,chalk+Vector3(.071,.486,-.31),"短尺和划粉","先用木尺量出袖口的宽度，再用划粉在布上做记号。转一下，可以看见尺边的刻线。",yard,2.38)
	var pin := p+Vector3(.631,.865,.27)
	_start("Pin_cushion",pin)
	_ball(pin+U*.058,Vector3(.244,.118,.194),"a3514d","matte")
	for j in 8:
		var theta := TAU*j/8
		var tip := pin+Vector3(.089*cos(theta),.156+.027*sin(3*theta),.076*sin(theta))
		_rod(pin+U*.046,tip,.0016,"dadfe0","brass")
		_ball(tip,Vector3.ONE*.017,CREAM if j%2 else GOLD,"glaze")
	var cushion := _finish()
	_item(pin+U*.093,pin+Vector3(-.13,.25,-.29),"针插","针尖都朝下，插在小小的朱红针包里。针头有暖金和瓷白两色，围成一圈。",cushion,2.2)
	var roll := p+Vector3(1.712,.863,.017)
	_start("Sleeve_binding",roll)
	for j in 2:
		var u := roll+X*(j-.5)*.385
		var c: String = [OYSTER,ORANGE][j]
		_disk(u+U*.040,.134,.08,c,"matte")
		_disk(u+U*.082,.046,.004,"c4a374","wood")
		_disk(u+U*.085,.033,.004,NUT)
		for i in 7:
			_ring(u+U*.082,.061+.011*i,.0016,Color(c).lightened(.147).to_html(false),"",28)
		_box(u+Vector3(.129,.040,-.177),Vector3(.008,.080,.351),c,"matte")
	var cuffs := _finish()
	_item(roll+U*.064,roll+Vector3(.17,.58,-.44),"袖口的两卷包边布","一卷米白，一卷橙色。把布条沿袖口折到内侧，正面只露出一道窄边。制服展柜里的袖片正好能看见接缝。",cuffs)
	_look("裁衣桌",p+Vector3(-1.35,1.76,-1.48),p+U*.913)
	# Tools along the east end of the room, hanging between two original brass rails.
	var hook := Vector3(9.23,0,.09)
	_soft(hook,1.29,4.61,"66")
	for s: int in [-1,1]:
		var foot := hook+Z*s*2.10
		_disk(foot+U*.033,.217,.066,"59473f","brass")
		_rod(foot,foot+U*2.18,.028,GOLD,"brass")
		_ball(foot+U*2.17,Vector3.ONE*.085,AMBER,"brass")
	_rod(hook+Vector3(0,2.142,-2.12),hook+Vector3(0,2.142,2.12),.025,GOLD,"brass")
	for i in 6:
		var hanger := hook+Z*((i-2.5)*.57)+U*2.035
		var angle:float=-40.+17.*cos(i*1.58)
		var coat_frame:=_basis(angle)
		_hanger(hanger,coat_frame,i%2==0)
		if i in [1,2,4]:
			var dye: String=tones[i%4]
			var height:=.87+.113*i
			_pleat(hanger-U*(height+.119),coat_frame.x,height,.452,6,Color(dye).lightened(.219).to_html(false),dye,.028,.184)
			for edge: int in [-1,1]:
				_rod(hanger+coat_frame*Vector3(edge*.206,-.146,0),hanger+coat_frame*Vector3(edge*.206,-.092,.0),.014,GOLD,"brass")
	_solid(hook+U*1.07,Vector3(.76,2.20,4.40))
	var rail_end:=hook+Vector3(-.076,1.785,-1.61)
	_box(rail_end+X*.030,Vector3(.014,.101,.196),GOLD,"brass")
	_sign(rail_end-X*.009,"肩 线",.048,CREAM,WEST)
	_item(rail_end,hook+Vector3(-1.836,1.681,-2.294),"衣架上的肩线","衣架是一道缓弧。回头看衣袖和肩膀相接的地方，衣料就是顺着这道弧线垂下来的。",null,2.83,hook+Vector3(0,1.931,-1.425))
	# A telephoto view from the unobstructed strip behind the final alcove.
	# It is the live table, chair and rose arch below the suspension bridge.
	_window_finder(Vector3(-9.08,1.66,6.70),ORIGINS[4]-ORIGINS[3]+ANCHOR_TEA+U*.976)
	var trim := Vector3(-.28,0,8.78)
	_box(trim+U*2.68,Vector3(4.48,1.81,.069),"81594a")
	_sign(trim+Vector3(0,2.98,-.038),"衣装百态",.285,SIGNAGE.LIGHT,F,U,2.42)
	_sign(trim+Vector3(0,2.58,-.038),"03",.14,SIGNAGE.GOLD,F,U,1.40)
	_pattern_wall(trim)
	_sign(trim+Vector3(0,2.19,-.038),"杏色针织衫与百褶裙  ·  同人设计",.108,CREAM,F)
	_secondary_atelier()

func _secondary_atelier()->void:
	# The inner ring stays the story of five familiar looks. Three small
	# installations run down the east shoulder, never across either doorway.
	# All three immutable sculptures already belong to the V07 collection.
	_sail_study(Vector3(4.76,0,-7.13),72.)
	_wind_study(Vector3(7.56,0,.10),90.)
	_evening_study(Vector3(3.68,0,7.10),24.)

func _atelier_base(p:Vector3,r:float,h:float,tint:String,edge:String)->void:
	_soft(p,r*2.87,r*2.66,"64")
	_disk(p+U*(h*.5-.012),r,h-.024,tint,"matte")
	_disk(p+U*(h-.012),r-.017,.024,tint,"matte")
	_ring(p+U*(h-.042),r-.008,.006,edge,"brass",56)
	_plinth(p,r,h)

func _atelier_caption(p:Vector3,b:Basis,title:String,tint:String)->void:
	_box(p,Vector3(.984,.164,.040),tint,"matte",b)
	_box(p-b.z*.024-U*.067,Vector3(.957,.005,.014),AMBER,"brass",b)
	_sign(p-b.z*.028+U*.011,title,.062,CREAM,-b.z)

func _sail_study(p:Vector3,yaw:float)->void:
	var b:=_basis(yaw)
	var pale:="b3bdb8"
	_atelier_base(p,.74,.107,"647b7c","bea789")
	_statue("isla_sailor",p+U*.107,yaw,"借海风 · 灯塔领连衣裙","翻到背面，白边沿着宽领绕成一个软角。带一点海水颜色的布衣，配的是低跟鞋。灯塔领连衣裙为同人设计。")
	# Half a low sail, cleared away at the open viewing side and from the ceiling.
	var rows:Array=[]
	var colors:Array=[]
	for j in 24:
		var depth:=float(j)/23.
		var line:Array=[]
		var shade:Array=[]
		for i in 31:
			var side:=float(i)/30.-.5
			line.append(p+b*Vector3(.03+side*(1.83-.94*depth),.44+2.51*depth,.79+.46*depth+.08*cos(side*PI)+.065*sin(side*TAU)*depth))
			var pigment:=Color(pale).lerp(Color("eef0d7"),depth*.80)
			shade.append(pigment if i not in [2,28] else Color(TEAL))
		rows.append(line)
		colors.append(shade)
	_skin("Pale_sail_cut",rows,colors,"matte")
	for i:int in [0,2,28,30]:
		for j in 23:
			_rod(rows[j][i],rows[j+1][i],.006,"b9c2ae" if i in [2,28] else AMBER,"matte")
	for j:int in [0,23]:
		for i in 30:_rod(rows[j][i],rows[j][i+1],.012,GOLD,"brass")
	for s:float in [-1.,1.]:
		_disk(p+b*Vector3(s*.9,.058,.84),.121,.116,TEAL,"brass")
		_rod(p+b*Vector3(s*.90,.10,.84),p+b*Vector3(s*.90,.43,.84),.014,GOLD,"brass")
	_solid(p+b*Vector3(0,1.66,.97),Vector3(1.85,2.52,.21),yaw)
	_atelier_caption(p+b*Vector3(.03,2.455,.97),b,"灯 塔 领",TEAL)
	var tab:=p+b*Vector3(-1.09,0,-.382)
	_tailor_stem(tab,b,.858,TEAL)
	var study:=tab+U*.888
	_start("Sailor_lapel_sample",study,yaw)
	for i in 5:
		_arc(study+U*(.007+.0014*i),b.x*(.166-.021*i),b.z*(.19-.02*i),.0042,CREAM,"matte",PI*.043,PI*1.045,28)
	_box(study,Vector3(.326,.014,.306),"426869","matte",b)
	_arc(study+U*.015,b.x*.139,b.z*.143,.0042,"d4aa73","brass",PI*.182,PI*.782,27)
	var fabric:=_finish()
	_item(study+U*.03,study+b*Vector3(.05,.275,-.32),"灯塔领的翻边","深色布片与内侧白边一层层叠合。领口转角处的白线不折成直角，成衣背后能看得最清楚。",fabric,1.96)
	_light(p+b*Vector3(-.17,2.87,-1.22),3.9,.68,"def1ef")
	_look("灯塔领 · 斜侧",p+b*Vector3(-.52,1.28,-2.42),p+U*.96,43.)

func _wind_study(p:Vector3,yaw:float)->void:
	var b:=_basis(yaw)
	_atelier_base(p,.80,.118,"876d55","d7a168")
	_statue("isla_mistral",p+U*.118,yaw,"风从玻璃边来 · 剪褶短风衣","前襟收住，翻到背后却留了一段向外打开的褶。她穿的是较轻的短风衣，不是厚毛呢冬装。短风衣为同人设计。")
	# An open fitting room rather than a solid backdrop: three hanging cloth
	# cuts frame the shoulder from behind, one leaving a clear side opening.
	var rail:=p+b*Vector3(0,2.88,1.01)
	_rod(rail-b.x*1.25,rail+b.x*1.25,.035,NUT,"wood")
	_rod(rail-b.x*1.15+U*.009,rail+b.x*1.15+U*.009,.016,AMBER,"brass")
	for s:float in [-1.,1.]:
		var foot:=rail+b.x*(1.16*s)-U*rail.y
		_rod(foot,foot+U*3.178,.038,NUT,"wood")
		_disk(foot+U*.030,.124,.060,"5d4b3d","brass")
		_ball(foot+U*3.179,Vector3.ONE*.092,AMBER,"brass")
	for j in 3:
		var top:=rail+b.x*((j-1)*.724)+b.z*.018-U*.040
		var h:=2.515-.29*j
		_pleat(top-U*h,b.x,h,.632,8,["a37956","aa8563","bf996e"][j],"e3c199",.049+.019*j,.098)
		for s:float in [-1.,1.]:
			_rod(top+b.x*(.23*s),top+b.x*(.23*s)+U*.06,.012,GOLD,"brass")
	_solid(p+b*Vector3(0,1.55,1.03),Vector3(2.46,3.08,.16),yaw)
	_atelier_caption(rail-b.z*.094+U*.247,b,"短 风 衣","715843")
	var tab:=p+b*Vector3(1.09,0,-.316)
	_tailor_stem(tab,b,.81,"8b654b")
	var study:=tab+U*.843
	_start("Box_pleat_sample",study,yaw)
	for i in 7:
		var x:float=(i-3)*.025
		_rod(study+b*Vector3(x,.009,.13),study+b*Vector3(x*(1.65 if i%2==0 else 1.35),.028+(i%2)*.015,-.146),.008,AMBER if i%2==0 else "ab8563","matte")
	_box(study,Vector3(.329,.011,.321),"7f5f4a","matte",b)
	var cloth:=_finish()
	_item(study+U*.033,study+b*Vector3(-.032,.298,-.315),"风衣背面的褶量","布样一端钉在同一条线，另一端摊开。背后的活动褶正是用这点多出的布做出来的。",cloth,1.98)
	_light(p+b*Vector3(-.45,2.51,-1.52),4.1,.75,"fff1ce")
	_look("短风衣 · 衣摆",p+b*Vector3(.30,1.32,-2.37),p+U*.951,43.)

func _evening_study(p:Vector3,yaw:float)->void:
	var b:=_basis(yaw)
	_atelier_base(p,.79,.121,"464b69","cba66f")
	_statue("isla_stargazer_cuff",p+U*.121,yaw,"夜航星绣 · 整理腕带","右手抬到左腕边，留出一截金线绣缘。裙摆未抬起，前后长度却不相同。夜航星绣礼服为同人设计。")
	# Dark blue scalloped mounting, a shallow astronomical line diagram
	# and no imitation sky. This matches the nearby sewing table scale.
	var panel:=p+b*Vector3(0,1.39,.91)
	_box(panel,Vector3(2.318,2.23,.074),NIGHT,"wood",b)
	_box(panel-b.z*.043,Vector3(2.256,2.15,.016),"515777","matte",b)
	for xx:float in [-1.13,1.13]:
		_rod(panel+b*Vector3(xx,-1.07,-.053),panel+b*Vector3(xx,1.08,-.053),.009,AMBER,"brass")
	for i in 3:
		var r:=.28+.17*i
		_arc(panel+b*Vector3(.46,.35,-.057),b.x*r,b.y*r,.004,"b18757","brass",.16,PI*1.64,40)
	for j in 13:
		var at:=panel+b*Vector3(-.93+.028*((j*37)%67),-.82+.024*((j*61)%75),-.058)
		_ball(at,Vector3.ONE*(.014 if j%3==0 else .009),AMBER,"glow")
	for s:float in [-1.,1.]:
		_box(panel+b*Vector3(s*.94,-1.21,-.02),Vector3(.13,.36,.38),NIGHT,"wood",b)
	_solid(panel,Vector3(2.31,2.23,.11),yaw)
	_atelier_caption(panel+b*Vector3(0,1.31,0),b,"夜 航 星 绣",NIGHT)
	var tab:=p+b*Vector3(1.12,0,-.38)
	_tailor_stem(tab,b,.833,"3b425d")
	var study:=tab+U*.868
	_start("Three_stitched_stars",study,yaw)
	_box(study,Vector3(.355,.020,.317),"232f54","matte",b)
	for j in 3:
		var at:=study+b*Vector3((j-1)*.093,.012,.036*sin(j*2.18))
		var length:=.028+(.015 if j==1 else 0.)
		for k in 6:
			var axis:=b.x*cos(k*TAU/6.)+b.z*sin(k*TAU/6.)
			_rod(at,at+axis*length,.0019,AMBER,"brass")
		_ball(at+U*.003,Vector3.ONE*.011,LIGHT,"brass")
	_rod(study+b*Vector3(-.162,.013,.104),study+b*Vector3(.162,.013,.104),.0025,GOLD,"brass")
	var embroidery:=_finish()
	_item(study+U*.024,study+b*Vector3(-.028,.27,-.349),"袖口的三枚星针","中间一枚星稍长，和两侧短针都用同一根金线。抬起的袖口让这点绣样有了近看的角度。",embroidery,2.0)
	_light(p+b*Vector3(-.54,2.53,-1.05),3.8,.62,"dce7ff")
	_look("夜航星绣 · 腕带",p+b*Vector3(.27,1.31,-2.26),p+U*.970,42.)

func _tailor_stem(p:Vector3,b:Basis,h:float,tint:String)->void:
	_soft(p,.618,.632,"77")
	_disk(p+U*.031,.183,.062,tint,"matte")
	_rod(p+U*.062,p+U*(h-.015),.026,GOLD,"brass")
	_box(p+U*h,Vector3(.405,.039,.376),tint,"wood",b)
	_solid(p+U*(h*.53),Vector3(.356,h,.330),rad_to_deg(atan2(b.z.x,b.z.z)))

func _stage(p: Vector3, tone: String, outer: bool) -> void:
	var r := .944 if outer else 1.13
	_soft(p,r*2.69,r*2.72,"78")
	_disk(p+U*.031,r,.062,tone,"matte")
	_disk(p+U*.082,r-.023,.046,CREAM)
	_ring(p+U*.066,r-.018,.012,LIGHT,"glow",50)
	for i in 24:
		var a := TAU*(i+.5)/24
		_arc(p+U*.108,X*(r-.133),Z*(r-.133),.005,GOLD,"brass",a-.057,a+.057,3)
	if not outer:
		_ring(p+U*.009,r+.36,.011,GOLD,"brass",74)
	_plinth(p,r,.105)

func _hanger(p: Vector3, b: Basis, dark: bool) -> void:
	var c := NUT if dark else OAK
	_arc(p+U*.093,b.x*.052,U*.052,.007,GOLD,"brass",-.12,PI*1.60,14)
	_rod(p+U*.044,p-U*.034,.007,GOLD,"brass")
	for s: int in [-1,1]:
		_rod(p-U*.022,p+b*Vector3(s*.263,-.119,0),.017,c,"wood")
	_rod(p+b*Vector3(-.268,-.121,0),p+b*Vector3(.268,-.121,0),.012,c,"wood")

func _pattern(p: Vector3) -> void:
	_box(p+U*.007,Vector3(.869,.014,.674),"d8c2a1")
	for s: int in [-1,1]:
		_arc(p+Vector3(.082*s,.018,-.03),X*.268,Z*.196,.0023,NUT,"plain",PI*.06,PI*.93,20)
		_arc(p+Vector3(.082*s,.018,-.03),X*.238,Z*.166,.0022,ORANGE,"plain",PI*.06,PI*.93,20)
		_rod(p+Vector3(s*.346,.018,.009),p+Vector3(s*.286,.018,-.246),.0024,NUT)
		_rod(p+Vector3(s*.159,.018,-.066),p+Vector3(s*.286,.018,-.246),.0024,NUT)
		_disk(p+Vector3(s*.361,.03,-.259),.037,.027,GOLD,"brass")
	for i in 10:
		_box(p+Vector3(0,.019,(i-4.5)*.053),Vector3(.004,.003,.026),INK)

# 04 · A small working orangery. The highest glazing is at local y=6.86.
# Only the side beds get tall planting. The closed-glass view of the table
# from 03, the east-west walk and the lift's return lane all stay clear.
func _greenhouse() -> void:
	_tile(17,16,17,16,["b5b596","bbb695","b7b397","c2bb9f"])
	_opening(Vector3(8.5,0,0),16,4.54,-90,TEAL,"285c53",true)
	_opening(Vector3(-8.5,0,0),16,4.54,90,TEAL,"285c53",true)
	_opening(Vector3(0,0,-8),17,4.54,0,TEAL,"28564f",true,3.30,3.50,-6.)
	_wall(Vector3(0,0,8),17,4.54,180,TEAL,true,.31)
	_roof()
	for s: int in [-1,1]:
		_box(Vector3(0,.008,s*1.066),Vector3(16.92,.013,.071),TEAL,"glaze")
		_box(Vector3(0,.011,s*1.004),Vector3(16.82,.011,.012),AMBER,"brass")
		for j in 16:
			_box(Vector3(-7.5+j,.019,1.066*s),Vector3(.042,.007,.074),SEA,"glaze")
	_start("Glasshouse_solar_strips",Vector3.ZERO)
	for i in 7:
		_ray(Vector3((i-3)*2.21,.006,0),2.25,17.5,"fff4b22c",_basis(-17))
	_direct_sunlight.append(_finish())
	# Pots are clustered at the end of the row where a pick can reach them.
	var nursery := Vector3(-.21,0,-4.96)
	_nursery(nursery)
	_water_tap(Vector3(-6.81,0,3.34))
	_garden_table()
	_blend_tea_station(Vector3(-4.957,0,-4.40))
	var bed_points := [
		[Vector3(5.70,0,-5.64),Vector2(3.42,3.12),1,87],
		[Vector3(3.74,0,6.54),Vector2(3.12,1.53),2,47],
		[Vector3(-1.72,0,6.33),Vector2(4.91,1.82),0,78],
		[Vector3(-3.43,0,3.19),Vector2(3.72,1.17),1,68],
		[Vector3(.03,0,-7.09),Vector2(6.0,.91),3,48]
	]
	for i in bed_points.size():
		var v: Array = bed_points[i]
		_herb_bed(v[0],v[1],v[2],v[3])
	_rose_wall(Vector3(-2.385,0,5.794),-54.)
	# A small conservatory rill is aligned with the paired wood path to 05.
	for ix in 3:
		var x := 5.73+.78*ix
		_plant_pot(Vector3(x,0,6.77),.268+.03*ix,"b5724b",ix,9,true)
	_solid(Vector3(6.49,.57,6.77),Vector3(2.46,1.13,.80))
	for j in 4:
		var x := -6.15+4.10*j
		_hanging_pot(Vector3(x,3.24+.21*sin(j*2.5),5.94),Vector3(x,5.99,5.94))
	for x in [-6.38,-2.12,2.12,6.38]:
		_pendant(Vector3(x,4.14,-2.22),6.61,.81)
	# Decorative frames have real plants in front, not printed flower cards.
	for j in 3:
		var x := 5.25+j*1.03
		var s := Vector3(x,.58,-2.92)
		_plant_pot(s,.19+j*.016,["af704c","ae825c",TEAL][j],j,8)
		_box(Vector3(x,.27,-2.92),Vector3(.138,.54,.138),NUT,"wood")
		_disk(Vector3(x,.558,-2.92),.342,.044,WOOD,"wood")
		_solid(Vector3(x,.602,-2.92),Vector3(.64,1.207,.65))
	_item(Vector3(5.33,1.04,-2.91),Vector3(4.90,1.31,-2.07),"分株台","矮凳上排着刚分盆的幼苗，个头比花畦里的成株小得多。")
	_item(Vector3(5.14,.98,-4.37),Vector3(4.57,1.22,-3.54),"薰衣草","窄叶、直立的花序和一段裸露的茎，在玻璃温室里形成一小片紫色。它与桌上刚剪下的薄荷不同。")
	_item(Vector3(-1.05,.89,5.65),Vector3(-.93,1.25,4.54),"勿忘我","五片蓝花瓣围着黄心。开场雕塑脚下的颜色，在离茶桌几步远的地方又出现了。")
	_item(Vector3(2.88,1.09,5.95),Vector3(3.13,1.48,4.96),"洋甘菊","白花瓣围着凸起的黄花心。旁边蓝色的勿忘我比它小，只有五片花瓣。")
	_light(Vector3(3.11,2.90,1.84),5.53,.70,"ffdfaf")
	_light(Vector3(-2.50,2.60,-4.79),5.98,.40,"ecffdc")
	_look("沿窗初见",Vector3(5.84,1.449,1.382),ANCHOR_TEA+U*.981,45.)
	_look("借花看她",Vector3(4.45,1.304,5.13),ANCHOR_TEA+U*.968,34.)
	_look("温室长拱",Vector3(-6.55,1.59,-1.17),Vector3(3.65,2.24,1.94))
	_look("香草尽头",Vector3(3.25,1.52,-3.60),Vector3(6.03,1.02,-5.52))
	_look("隔窗一瞥",Vector3(9.86,2.01,3.75),ANCHOR_TEA+U*.965,27.)
	_arrive(Vector3(5.88,0,1.136),ANCHOR_TEA+U*1.007)

func _roof_point(x: float, t: float) -> Vector3:
	return Vector3(x,4.54+2.27*sin(t),-8*cos(t))

func _roof() -> void:
	var dark := "315c52"
	for j in 9:
		var x := (j-4)*2.125
		var prev := _roof_point(x,0)
		for i in range(1,33):
			var q := _roof_point(x,PI*i/32.0)
			_rod(prev,q,.049 if j%2==0 else .031,dark,"brass")
			prev = q
		for s: int in [-1,1]:
			if not (s==-1 and absf(x+6.)<1.82):
				_box(Vector3(x,2.27,7.946*s),Vector3(.094,4.54,.101),dark,"brass")
				_box(Vector3(x,.225,7.912*s),Vector3(.206,.45,.151),GOLD,"brass")
				_rod(Vector3(x,3.61,7.94*s),Vector3(x,5.59,7.07*s),.039,dark)
				_arc(Vector3(x,4.10,7.864*s),Z*(-.516*s),U*.812,.017,GOLD,"brass",0,PI/2,13)
		if j%2==0:
			_rod(Vector3(x,4.54,-7.84),Vector3(x,4.54,7.84),.036,dark)
			for k in range(1,8):
				var t := PI*float(k)/8
				var pt := _roof_point(x,t)
				_rod(pt,Vector3(x,4.54,pt.z),.010,GOLD,"brass")
			for s: int in [-1,1]:
				_rod(Vector3(x,4.54,6.05*s),Vector3(x,6.15,5.66*s),.024,dark)
	var rows := []
	var colors := []
	for j in range(33):
		var row := []
		var rgb := []
		var t := PI*j/32.0
		for x in [-8.5,8.5]:
			row.append(_roof_point(x,t))
			rgb.append(Color("b0e8de2c").lerp(Color("f4fbe91f"),sin(t)))
		rows.append(row)
		colors.append(rgb)
	_skin("Laminated_roof",rows,colors,"glass")
	for j in range(1,16):
		var q := _roof_point(0,PI*j/16.0)
		_rod(q-X*8.5,q+X*8.5,.026 if j!=8 else .055,TEAL,"brass")
	for x: float in [-8.5,8.5]:
		var shape := [[],[]]
		var rgb := [[],[]]
		for i in 33:
			var q := _roof_point(x,i*PI/32.0)
			shape[0].append(Vector3(x,4.54,q.z))
			shape[1].append(q)
			rgb[0].append(Color("bee5e234"))
			rgb[1].append(Color("f6ffee20"))
		_skin("Lunette",shape,rgb,"glass")
		for j in range(1,8):
			var q := _roof_point(x,j*PI/8)
			_rod(Vector3(x,4.56,0),q,.021,TEAL,"brass")
		_arc(Vector3(x,4.57,0),Z*2.5,U*1.14,.039,TEAL,"brass",0,PI,36)
		_arc(Vector3(x,4.57,0),Z*2.30,U*1.00,.016,AMBER,"brass",0,PI,36)

func _foliage(base: Vector3, end: Vector3, w: float, c: String, twist := 0.0) -> void:
	var d := end-base
	if d.length_squared()<.00001:
		return
	var y := d.normalized()
	var x := y.cross(U if absf(y.y)<.94 else X).normalized()
	var basis := Basis(x,y,x.cross(y))*Basis(U,twist)
	_prim("leaf",base,Vector3(w,d.length(),w),c,"foliage",basis)

func _flower(stem: Vector3, n: Vector3, diameter: float, typ: int) -> void:
	var b := _axis(n)
	var count := 5 if typ==0 else 9
	for j in count:
		var a := j*TAU/count
		var u := b.x*sin(a)+b.z*cos(a)
		var m := Basis(n.normalized().cross(u),n.normalized(),u)
		_prim("d",stem+u*(.325*diameter),diameter*(Vector3(.42,.14,.45) if typ==0 else Vector3(.167,.14,.55)),"7fb5dc" if typ==0 else "fcf3d5","",m)
	_prim("d",stem+b.y*diameter*.075,diameter*(Vector3(.25,.168,.25) if typ==0 else Vector3(.51,.28,.51)),"f1b354","",b)

func _sprig(p: Vector3, height: float, typ: int, turn: float) -> void:
	var radial := Vector3(cos(turn),0,sin(turn))
	var bend := radial*height*(.11+.16*sin(4.6*turn))
	var top := p+U*height+bend
	var mid := p+U*(height*.47)+bend*.14
	_rod(p,mid,.0046 if height<.6 else .0077,GARDEN)
	_rod(mid,top,.0038 if height<.6 else .0065,GARDEN)
	var col: String = ["53885d","66926a","65945c","8ba44e","548357"][posmod(int(turn*775),5)]
	for j in 6:
		var side := j*2.397+turn
		var t := .10+.131*j
		var q := p.lerp(mid,t/.47) if t<=.47 else mid.lerp(top,(t-.47)/.53)
		var w := height*(.30-.017*j) if typ!=1 else height*(.42-.034*j)
		var out := Vector3(cos(side),.35+(.11*j if typ==1 else 0),sin(side))
		_foliage(q,q+out*w,w*(.64 if typ==3 else (.17 if typ==1 else .36)),col,.43*sin(j*2.4))
	if typ==1:
		for k in 8:
			var a := 2.41*k
			var q := top+Vector3(.021*cos(a),.021*k,.021*sin(a))*height
			_prim("d",q,Vector3(.063,.076,.063)*height,["7b6799","a681ba","c3a2d7"][k%3])
	elif typ==3:
		for s: int in [-1,1]:
			_foliage(top,top+(U*.128+s*radial*.193)*height,.12*height,LEAF)
	else:
		var tilt := (U*.74+radial*.61).normalized()
		_flower(top,tilt,clampf(height*.182,.047,.121),typ)

func _herb_bed(p: Vector3, wh: Vector2, typ: int, count: int) -> void:
	_soft(p,wh.x+.83,wh.y+.88,"6b")
	_box(p+U*.212,Vector3(wh.x,.424,wh.y),"a5714e","wood")
	_box(p+U*.436,Vector3(wh.x-.06,.029,wh.y-.06),"594537")
	for s: int in [-1,1]:
		_box(p+Vector3(s*(wh.x-.026)*.5,.443,0),Vector3(.088,.105,wh.y+.056),OAK,"wood")
		_box(p+Vector3(0,.443,s*(wh.y-.026)*.5),Vector3(wh.x+.056,.105,.088),OAK,"wood")
		for y in [.126,.272]:
			_box(p+Vector3(s*wh.x*.5,y,0),Vector3(.009,.009,wh.y),NUT)
			_box(p+Vector3(0,y,s*wh.y*.5),Vector3(wh.x,.009,.009),NUT)
		for v: int in [-1,1]:
			var q := p+Vector3((wh.x*.5-.049)*s,.238,(wh.y*.5-.049)*v)
			_box(q,Vector3(.124,.482,.122),NUT,"wood")
			_box(q+U*.25,Vector3(.128,.032,.126),AMBER,"brass")
	for i in count:
		var pos := p+Vector3(_rng.randf_range(-.44,.44)*wh.x,.444,_rng.randf_range(-.42,.42)*wh.y)
		var h := _rng.randf_range(.27,.58) if typ==0 else _rng.randf_range(.36,.76)
		_sprig(pos,h,typ,2.399*i+typ)
		if typ==0 and i%2==1:
			_sprig(pos+X*.082,h*.78,0,i*2.399+1.57)
	# Leaf rosettes collect under the stalks; a strip of soil remains visible
	# at the rim. Keep a local seed so headline stems don't wander on edit.
	var foliage_rng := RandomNumberGenerator.new()
	foliage_rng.seed = 5510+typ*35+count
	for k in range(roundi(wh.x*wh.y*17)):
		var q := p+Vector3(foliage_rng.randf_range(-.45,.45)*(wh.x-.1),.448,foliage_rng.randf_range(-.46,.46)*(wh.y-.1))
		var radius := foliage_rng.randf_range(.102,.203)
		for j in 6:
			var a := k*2.397+TAU*j/6
			var tip := q+Vector3(cos(a),.29+.19*cos(a*2)+j*.06,sin(a))*radius
			var color: String = ["4d7851","487255","73954c","79a35d","729a66","548466"][(j+k)%6]
			_foliage(q,tip,radius*(.31 if typ==1 else .65),color,.37*sin(1.79*k+j))
	_solid(p+U*.431,Vector3(wh.x+.057,.86,wh.y+.06))

func _plant_pot(p: Vector3, r: float, tint: String, typ: int, count: int, broad := false) -> void:
	_soft(p,2.27*r,2.27*r,"69")
	_prim("f",p+U*.648*r,Vector3(2.0,1.296,2.0)*r,tint,"glaze")
	_disk(p+U*r*1.21,r*1.049,r*.182,tint,"glaze")
	_disk(p+U*r*1.303,r*.926,.009,"4f4232")
	_ring(p+U*r*1.037,r*.947,.012,AMBER,"brass",22)
	for j in count:
		var a := 2.399*j
		var stem := p+(U*1.301+Vector3(cos(a),0,sin(a))*.52)*r
		var h := r*(2.41 if broad else 1.82)*_rng.randf_range(.7,1.35)
		_sprig(stem,h,typ,a)
		if broad:
			var tip := stem+r*Vector3(1.64*cos(a),1.31,1.7*sin(a))
			_foliage(stem,tip,r*.932,LEAF if j%2 else TEAL)

func _hanging_pot(p: Vector3, peak: Vector3) -> void:
	_prim("f",p,Vector3(.50,.266,.50),"bc8357","glaze")
	_disk(p+U*.112,.27,.055,"bb8055","glaze")
	_ring(p-U*.067,.224,.011,AMBER)
	for j in 3:
		var a := j*TAU/3
		_rod(p+Vector3(.252*cos(a),.12,.252*sin(a)),peak,.008,GOLD,"brass")
	_rod(peak,peak+U*.116,.017,TEAL)
	for j in 10:
		var u := Vector3(cos(j*2.399),0,sin(j*2.399))
		var last := p+U*.123+u*.235
		for i in 8:
			var q := p+u*(.274+.045*sin(i*.81)) + U*(.143-i*(.083+.024*cos(j*4.23)))
			_rod(last,q,.005,GARDEN)
			_foliage(q,q+u*.087+Vector3(sin(i*2.64+j)*.11,-.146,cos(i*2.64+j)*.11),.095,LEAF if i%2 else "4a8057")
			last = q

func _pottery_cup(p: Vector3, face: Basis) -> void:
	_plate(p,.088,CREAM)
	var k := p+U*.025
	_vessel(k,[[0,.024],[.006,.029],[.012,.029],[.023,.038],[.040,.046],[.057,.049],[.062,.048],[.062,.045],[.044,.042],[.022,.032],[.010,.012],[.011,.001]],BONE)
	_ring(k+U*.062,.0463,.0018,AMBER)
	_disk(k+U*.052,.044,.002,"af6728","glaze")
	_arc(k+face*Vector3(.047,.038,0),face.x*.024,U*.019,.0041,CREAM,"glaze",-PI*.64,PI*.62,21)
	for j in 3:
		_foliage(k+U*.053,k+U*.054+Vector3(.011*cos(2*j),0,.014*sin(2*j)),.007,TEAL)

func _pottery_pot(p: Vector3, b: Basis) -> void:
	_vessel(p,[[.001,.083],[.008,.098],[.017,.099],[.025,.118],[.036,.126],[.076,.135],[.114,.129],[.146,.107],[.164,.073],[.166,.069],[.166,.008]],BONE)
	_arc(p+b*Vector3(.119,.102,0),b.x*.078,U*.065,.012,TEAL,"glaze",-PI*.58,PI*.54,34)
	_ring(p+U*.033,.124,.0038,TEAL,"glaze")
	_ring(p+U*.160,.081,.0032,GOLD)
	_vessel(p,[[.165,.077],[.171,.082],[.177,.081],[.188,.056],[.192,.001]],CREAM)
	_disk(p+U*.196,.015,.015,TEAL,"glaze")
	_ball(p+U*.211,Vector3(.040,.027,.040),TEAL,"glaze")
	var path := [Vector3(-.089,.071,0),Vector3(-.123,.078,0),Vector3(-.160,.094,0),Vector3(-.178,.137,0),Vector3(-.213,.162,0),Vector3(-.228,.166,0)]
	for j in range(path.size()-1):
		var k := p+b*Vector3(path[j])
		var z := p+b*Vector3(path[j+1])
		var r := .039-.0052*j
		_rod(k,z,r,CREAM,"glaze")
		if j<4:
			_ball(z,Vector3.ONE*r*1.81,CREAM,"glaze")
	var q := p+b*Vector3(path[-1])
	var axis := _axis(b*(Vector3(path[-1])-Vector3(path[-2])))
	_disk(q,.0184,.003,AMBER,"brass",axis)
	_disk(q+axis.y*.002,.0144,.002,"5c503f","matte",axis)

func _tea_tin(p: Vector3, r: float, h: float, color: String, b: Basis) -> void:
	_disk(p+U*h*.47,r,h*.94,color,"matte")
	_disk(p+U*h*.948,r*1.055,h*.103,GOLD,"brass")
	_ring(p+U*h*.114,r+.0008,.0035,GOLD)
	_ring(p+U*h*.798,r+.0008,.0029,GOLD)
	_box(p+b*Vector3(0,h*.473,r+.001),Vector3(1.034*r,.45*h,.004),CREAM,"",b)
	_box(p+b*Vector3(0,h*.40,r+.0037),Vector3(.68*r,.025*h,.0015),NUT,"",b)
	_box(p+b*Vector3(0,h*.47,r+.0037),Vector3(.50*r,.027*h,.0015),NUT,"",b)
	_arc(p+b*Vector3(0,h*.58,r+.0039),b.x*r*.135,U*r*.114,.0016,GARDEN,"",0,TAU,11)

func _mint_piece(p: Vector3, b: Basis) -> void:
	# Repeated exactly once on the window desk in 05. The fork, three pairs
	# of leaves and short cut are the visual continuity between the two rooms.
	_rod(p+U*.006,p+b*Vector3(.021,.009,-.183),.0027,GARDEN)
	for j in 3:
		var stem := p+b*Vector3(.007*(j+1),.0085,-.046*(j+1))
		for s: int in [-1,1]:
			var tip := stem+b*Vector3((.073-.012*j)*s,.008+.005*j,-.042)
			_foliage(stem,tip,.043-.007*j,"6d9a5b" if j!=1 else "538a59",s*.25)
			_rod(stem+U*.005,tip+U*.006,.0009,"abc67a")

func _garden_table() -> void:
	var p := ANCHOR_TEA
	var b := _basis(TEA_ANGLE)
	var table := p+b*Vector3(0,0,TEA_EDGE-.858)
	_table(table,b,1.472,1.716,TEA_Y,"ba8459")
	_chair(p,TEA_ANGLE,"568778","Tea_seat")
	var pose := "isla_tea_seated" if ResourceLoader.exists("res://assets/character/isla_tea_seated.glb","PackedScene") else "isla_tea"
	_statue(pose,p,TEA_ANGLE,"温室里的花茶","她坐在桌边。白瓷杯和茶壶都有一道琥珀色的细边，温室的光落在茶面上。")
	# The cup stays on this shallow saucer. Other stations on the table are independent.
	_vessel(p+b*Vector3(0,0,-.286),[[.74456,.0001],[.74456,.033],[.742,.039],[.737,.043],[.732,.037],[.732,.0001]],CREAM,"glaze",b,64)
	_ground.set_meta("tea_reference",_point(p))
	_ground.set_meta("tea_transform",Transform3D(b,_point(p)))
	_ground.set_meta("tea_top",TEA_Y)
	_ground.set_meta("tea_edge",TEA_EDGE)
	var guest := p+b*Vector3(0,0,-2.293)
	_chair(guest,TEA_ANGLE+180,"c69865")
	var visitor := guest+U*1.152+b.z*.064
	_seat(guest+U*.635,visitor,p+b*Vector3(0,1.048,-.081),"茶桌对面","坐在这把椅子上，先看她的眼睛，再看杯口反着的光。")
	_look("坐到对面",visitor,p+b*Vector3(0,1.052,-.081))
	_look("手心与杯沿",p+b*Vector3(.330,1.118,-.796),p+b*Vector3(.005,.904,-.309),48.)
	_look("花与侧颜",p+b*Vector3(-.935,1.164,-.263),p+b*Vector3(0,1.015,-.086))
	_look("花园茶席",p+b*Vector3(-1.92,1.48,-2.24),p+U*.973)
	_look("留给你的座位",p+b*Vector3(.52,1.144,-1.63),p+b*Vector3(.028,.976,-.195),27.)
	# A woven runner, narrow and off-centre to leave the eye-to-eye axis open.
	_box(table+b*Vector3(0,TEA_Y+.002,-.136),Vector3(.391,.004,1.461),"e6ddbc","matte",b)
	for side:int in [-1,1]:
		_box(table+b*Vector3(.164*side,TEA_Y+.005,-.136),Vector3(.008,.002,1.462),TEAL,"matte",b)
	_box(table+b*Vector3(0,TEA_Y+(.0035-RUNNER_DROP)*.5,-.866),Vector3(.390,RUNNER_DROP+.0035,.009),"e6ddbc","matte",b)
	_box(table+b*Vector3(0,TEA_Y-.0565,-.872),Vector3(.388,.008,.005),TEAL,"matte",b)
	var pot := p+b*Vector3(-.42,TEA_Y+.001,-1.13)
	_soft(pot,.408,.353,"78")
	_start("Porcelain_teapot",pot,TEA_ANGLE+7)
	_pottery_pot(pot,b*_basis(7.0))
	var kettle := _finish()
	_item(pot+U*.116,pot+b*Vector3(-.16,.292,-.434),"一把白瓷壶","壶口朝外，避开客人的衣袖。琥珀色的窄线绕过壶嘴和壶盖，和小杯上的花纹相呼应。",kettle,2.24)
	var cup := p+b*Vector3(.079,TEA_Y+.005,-1.72)
	_start("Second_cup",cup,TEA_ANGLE)
	_pottery_cup(cup,b)
	var porcelain := _finish()
	_item(cup+U*.084,cup+b*Vector3(-.11,.297,-.194),"留给来客的杯子","茶汤上浮着三小片叶。杯耳偏在桌边，像是刚刚把它转到容易拿起的方向。",porcelain,2.13,cup+U*.049)
	var stain := p+b*Vector3(.351,TEA_Y+.001,-.498)
	_arc(stain+U*.001,b.x*.064,b.z*.061,.0022,"7b5a3c","glaze",-.58,5.08,48)
	for j in 4:
		_ball(stain+b*Vector3(.078+.019*j,.002,.03*sin(j+.3)),Vector3(.013,.004,.009),"c9d9c83c","glass",b)
	_item(stain,stain+b*Vector3(.181,.317,-.111),"桌上的杯印","桌面留了一圈浅浅的杯印，边上还有几滴水。茶壶和白瓷杯就在旁边。",null,1.91)
	var scone := p+b*Vector3(.424,TEA_Y+.001,-1.056)
	_start("Tea_plate",scone,TEA_ANGLE)
	_plate(scone,.143,CREAM)
	for j in 3:
		var at := scone+b*Vector3(.076*cos(2.094*j),.039,.076*sin(2.094*j))
		_disk(at,.046,.026,"c68c44","matte")
		_disk(at+U*.014,.041,.006,"dfb566","matte")
		for i in 7:
			_disk(at+b*Vector3(.028*cos(.8976*i),.018,.028*sin(.8976*i)),.0021,.001,"965a2e")
	var plate := _finish()
	_item(scone+U*.055,scone+b*Vector3(.135,.384,.203),"三枚茶点","金边小碟上放了三枚烤饼。每一枚都有一圈不显眼的针孔，放大后才能看清。",plate,1.91)
	var canister := p+b*Vector3(-.481,TEA_Y+.001,-.466)
	_start("Tin_mint",canister,TEA_ANGLE)
	_tea_tin(canister,.061,.158,TEAL,b*_basis(180))
	var tin := _finish()
	_item(canister+U*.081,canister+b*Vector3(-.088,.15,-.32),"薄荷茶罐","深绿色的罐身、浅色的纸签。走出温室，沿水槽往前，在窗边的架子上还能找到同样的罐子。",tin)
	var cloth := p+b*Vector3(-.413,TEA_Y+.001,-1.64)
	_box(cloth+U*.005,Vector3(.24,.01,.178),"ccd4c6","matte",b)
	_box(cloth+U*.012,Vector3(.183,.008,.163),CREAM,"matte",b)
	_box(cloth+b*Vector3(.043,.017,0),Vector3(.015,.003,.164),TEAL,"matte",b)
	_rod(cloth+b*Vector3(-.113,.014,.142),cloth+b*Vector3(.102,.014,.141),.0046,GOLD,"brass")
	_ball(cloth+b*Vector3(.122,.013,.141),Vector3(.057,.010,.028),AMBER,"brass",b)

func _nursery(p: Vector3) -> void:
	_table(p,Basis.IDENTITY,5.35,1.40,.878,"9d6544")
	var pot := p+Vector3(-1.58,.878,-.09)
	_start("Pinched_mint",pot)
	_plant_pot(pot,.188,"b16446",3,6)
	var stem := pot+Vector3(.094,.25,.142)
	_rod(stem,stem+U*.155,.0055,GARDEN)
	_disk(stem+U*.155,.0054,.0031,"acd689","matte")
	for s: int in [-1,1]:
		_foliage(stem+U*.07,stem+Vector3(.058*s,.125,.03),.037,LEAF)
	var herb := _finish()
	_item(pot+Vector3(.025,.355,.049),pot+Vector3(.249,.481,.528),"少了一枝薄荷","最靠前的短茎留着一个浅色切口。顺着水槽走，先经过晾叶台，再在书桌上找找缺掉的那一枝。",herb)
	var shear := p+Vector3(-.978,.883,.218)
	_start("Pruning_shears",shear,26)
	_shears(shear,_basis(26))
	var scissors := _finish()
	_item(shear+U*.015,shear+Vector3(.116,.389,.25),"修枝剪","剪口旁掉着一片叶子。旁边那枝薄荷的茎上，还看得见刚剪开的一点浅色。",scissors)
	for j in 3:
		var x := -.84+.091*j
		_foliage(p+Vector3(x,.886,-.063),p+Vector3(x+.035,.89,-.136+.022*j),.040,LEAF)
	var seed := p+Vector3(.182,.879,.075)
	_start("Propagation_tray",seed)
	_box(seed+U*.026,Vector3(.768,.052,.492),"7d563f","wood")
	for x in 4:
		for j in 3:
			var base := seed+Vector3((x-1.5)*.176,.051,(j-1)*.15)
			_prim("f",base+U*.058,Vector3(.134,.117,.134),"b97c51")
			_disk(base+U*.116,.062,.006,"513e30")
			if x==0 and j==2: continue
			var u := base+U*(.15+.032*sin(j*4.7+x))
			_rod(base+U*.115,u,.0039,GARDEN)
			_foliage(u,u+Vector3(.064,.045,.026),.029,LEAF)
			_foliage(u,u+Vector3(-.027,.031,-.046),.026,TEAL)
	var tray := _finish()
	_item(seed+U*.166,seed+Vector3(.157,.56,.537),"十二个小陶盆","育苗盘里有一格暂时还没有新芽。每一盆都有位置，只有生长的速度不一样。",tray)
	var can := p+Vector3(1.807,.878,.063)
	_start("Watering_can",can)
	_water_can(can)
	var wcan := _finish()
	_item(can+U*.164,can+Vector3(-.31,.361,.65),"铜嘴浇水壶","扁长的壶嘴能越过前排花盆。壶身的绿漆和一点露出的铜色，也用在水槽的阀门上。",wcan)
	for j in 3:
		var q := p+Vector3(.911+.132*j,.878,-.267)
		_tea_tin(q,.050,.116+j*.037,GARDEN,Basis.IDENTITY)
	_look("嫩芽的分寸",Vector3(-2.43,1.492,-3.640),pot+U*.344)

func _shears(p: Vector3, b: Basis) -> void:
	for s: int in [-1,1]:
		var r := b*_basis(s*13.0)
		_rod(p+U*.011,p+r*Vector3(0,.010,.093),.0057,GOLD,"brass")
		_rod(p+U*(.011+s*.004),p+r*Vector3(0,.010+s*.004,-.099),.0061,"a3aea9","brass")
		_arc(p+r*Vector3(0,.011,.133),r.x*.023,r.z*.044,.0052,TEAL,"glaze",0,TAU,28)
	_disk(p+U*.017,.012,.019,GOLD,"brass")
	_box(p+U*.027,Vector3(.018,.0016,.002),NUT,"",b)

func _water_can(p: Vector3) -> void:
	_vessel(p,[[0,.113],[.018,.135],[.200,.134],[.224,.116],[.229,.092],[.229,.087],[.055,.092]],TEAL,"brass")
	_ring(p+U*.222,.114,.007,AMBER)
	_ring(p+U*.014,.135,.007,NUT)
	_arc(p+U*.212,X*.129,U*.134,.009,AMBER,"brass",-.04,PI+.04,31)
	_arc(p+X*.127+U*.145,X*.107,U*.086,.011,TEAL,"brass",-1.68,1.68,25)
	var q := p+Vector3(-.338,.265,0)
	var diff := (q-p-Vector3(-.083,.042,0)).normalized()
	_rod(p+Vector3(-.083,.042,0),q,.020,TEAL,"brass")
	var b := _axis(diff)
	_prim("f",q,Vector3(.103,.045,.103),GOLD,"brass",b)
	_disk(q+diff*.026,.051,.007,AMBER,"brass",b)
	for j in 9:
		var small := q+b*Vector3(.035*cos(.698*j),.031,.035*sin(.698*j))
		_disk(small,.003,.002,NUT,"",b)

func _water_tap(p: Vector3) -> void:
	var brass := "997442"
	_box(p+U*.16,Vector3(1.68,.315,.66),"795d47","wood")
	_box(p+U*.321,Vector3(1.58,.018,.577),"437e77","glaze")
	for s: int in [-1,1]:
		_box(p+Vector3(0,.339,.314*s),Vector3(1.75,.085,.073),"996847","wood")
		_box(p+Vector3(.823*s,.34,0),Vector3(.091,.094,.678),"966442","wood")
	_ring(p+Vector3(.32,.337,0),.073,.003,"9ab7a1","glaze")
	_ring(p+Vector3(.32,.337,0),.145,.002,"719e95","glaze")
	var a := p+Vector3(.32,0,.428)
	_rod(a,a+U*1.024,.037,brass,"brass")
	for h in [.126,.875,1.02]:
		_disk(a+U*h,.049,.055,AMBER,"brass")
	var tap := p+Vector3(.32,1.008,0)
	_rod(a+U*1.008,tap,.037,brass,"brass")
	_rod(tap,tap-U*.092,.037,brass,"brass")
	_disk(tap-U*.091,.047,.031,GOLD,"brass")
	_ball(tap-U*.111,Vector3(.026,.039,.026),"a3deda89","glass")
	_rod(a+U*1.063,a+U*1.168,.016,brass,"brass")
	_ring(a+U*1.179,.117,.013,TEAL,"brass")
	for j in 4:
		_rod(a+U*1.179,a+U*1.179+X.rotated(U,j*PI*.5)*.117,.007,TEAL,"brass")
	_solid(p+U*.496,Vector3(1.76,1.00,.92))
	_item(p+Vector3(.107,.652,.039),p+Vector3(-1.386,1.435,-1.688),"浇灌水槽","水槽贴着木廊向下伸。站在阀门旁，能看清水往哪一头流。")

# 05 · The last unfinished label
# Visits are arranged around a desk, not an oversized podium. This is a
# curatorial still life. There is no visitor message / letter-writing feature.
func _writing_room() -> void:
	var h := 4.87
	_tile(17,16,5,53,["a96e4b","ad7956","975d40","bb8055","a96f4e","b97d58"],"wood")
	_opening(Vector3(8.5,0,0),16,h,-90,WOOD,NUT,true)
	_opening(Vector3(0,0,8),17,h,180,"dfc9a8",NUT)
	_wall(Vector3(0,0,-8),17,h,0,"dbccae")
	_wall(Vector3(-8.5,0,0),16,h,90,"e1d4bb")
	_box(Vector3(0,h+.067,0),Vector3(17.15,.17,16.17),"eadbc0","matte")
	# The change in headroom from the glasshouse is made by low wooden beams,
	# a deep reveal at the window, and twin bands of thin paper up-lights.
	for j in 9:
		var z := (j-4)*1.951
		_box(Vector3(0,4.72,z),Vector3(16.96,.249,.147),NUT,"wood")
		_box(Vector3(0,4.592,z),Vector3(16.66,.012,.055),OAK,"wood")
	for s: int in [-1,1]:
		_box(Vector3(s*7.36,4.602,0),Vector3(.133,.183,16.04),WOOD,"wood")
		_box(Vector3(s*7.16,4.588,0),Vector3(.189,.042,15.73),LIGHT,"glow")
		_window_bay(s)
	# Two woven mats connect the desk to the reading corner. Subtle geometric
	# borders get shorter toward the walkway. No collision height is introduced.
	_rug(Vector3(5.174,.007,4.125),4.87,4.43,TEAL,"d1ad6c")
	_rug(Vector3(-5.0,.007,4.16),5.72,4.86,"aa745d","e6c498")
	_rug(Vector3(-2.9,.007,-4.08),6.73,3.64,"587375","dfb76f")
	_start("North_window_solar_strips",Vector3.ZERO)
	for j in 5:
		var x := 4.92-j*.94
		_ray(Vector3(x,.019,-4.28),1.11,6.7,"ffedb12b",_basis(-34))
	_direct_sunlight.append(_finish())
	_warm_lining()
	_window_desk()
	_library_wall()
	_rest_alcove()
	_wardrobe_rail(Vector3(3.37,0,-6.80))
	_sideboard(Vector3(5.76,0,-3.63))
	_herb_volume(Vector3(2.12,0,-3.77))
	_lantern(Vector3(-3.94,2.92,-4.28),4.59,.536)
	_lantern(Vector3(-4.82,2.57,3.73),4.59,.398)
	_lantern(Vector3(2.84,3.11,3.86),4.59,.313)
	_light(Vector3(-3.94,2.17,-4.28),5.76,1.12,"f6cf92")
	_light(Vector3(-4.82,2.0,3.73),5.23,.86,"ffda99")
	_light(Vector3(4.51,2.46,-4.7),5.34,.61,"ffd9a3")
	_light(Vector3(2.54,2.09,2.52),5.71,.51,"ddd8c0")
	var chair := Vector3(6.18,0,5.94)
	_chair(chair,-75.0,"97ac95","Window_guest")
	var window_eye := chair+Vector3(.051,1.155,-.037)
	var garden := Vector3(36.25,3.058,2.95)
	_seat(chair+U*.66,window_eye,garden,"回望温室","从窗边顺着木廊往回看，屋顶更高的那一座玻璃房，正是刚才的温室。")
	_look("向着温室的座位",window_eye,garden)
	_look("床角日光",Vector3(-1.568,1.42,2.254),Vector3(-6.829,1.10,4.532))
	_look("夜读书架",Vector3(-.19,1.29,-2.03),Vector3(-3.53,1.33,-6.25))
	_look("窗边的午后",Vector3(1.48,1.56,.66),ANCHOR_DESK+U*.836)
	_arrive(Vector3(5.91,0,.22),ANCHOR_DESK+Vector3(.11,.978,0))

func _rug(p: Vector3, w: float, d: float, c: String, edge: String) -> void:
	_box(p-U*.003,Vector3(w,.010,d),c,"matte")
	for s: int in [-1,1]:
		for off in [.088,.145]:
			_box(p+Vector3(0,.003,s*(d*.5-off)),Vector3(w-off*2,.003,.012),edge,"matte")
			_box(p+Vector3(s*(w*.5-off),.003,0),Vector3(.012,.003,d-off*2),edge,"matte")
		for j in 68:
			var q := p+Vector3(s*w*.5,-.001,(float(j)/68-.49)*(d-.20))
			_box(q+X*s*.047,Vector3(.106,.006,.025),edge,"matte",_basis(4*sin(j*.85)))
		for j in 13:
			var q := p+Vector3((float(j)/12-.5)*(w-.47),.0028,s*(d*.5-.222))
			_box(q,Vector3(.043,.002,.043),edge,"matte",_basis(45))

func _window_bay(s: int) -> void:
	var p := Vector3(8.5,0,s*5.375)
	_box(p+Vector3(-.084,.411,0),Vector3(.152,.822,5.222),"d2b692","wood")
	_box(p+Vector3(-.170,.840,0),Vector3(.509,.050,5.22),OAK,"wood")
	_box(p+Vector3(-.041,3.64,0),Vector3(.084,.059,5.18),WOOD,"wood")
	_box(p+Vector3(-.143,4.23,0),Vector3(.284,.208,5.23),NUT,"wood")
	_solid(p+Vector3(-.154,.433,0),Vector3(.49,.866,5.22))
	for side: int in [-1,1]:
		var curtain := p+Vector3(-.515,.092,side*2.25)
		_pleat(curtain,Z,4.068,.542,6,"ecd5ac","b38a68",.053,.31)
		_box(curtain+U*1.59,Vector3(.21,.088,.69),GOLD,"matte")
		_pleat(curtain+Vector3(.174,.074,-side*.482),Z,3.984,.62,6,"efe7d741","f8dfbc76",.052,.16,true)
		_solid(curtain+U*1.992,Vector3(.23,4.10,.69))
	var stem := p+Vector3(-.248,.865,-s*1.141)
	_start("Windowsill_scent" if s>0 else "Windowsill_green",stem)
	_plant_pot(stem,.132,"a06043",0 if s>0 else 3,6)
	var plant := _finish()
	if s>0:
		_item(stem+U*.284,stem+Vector3(-.707,.451,.120),"开在玻璃边","花盆刚好避开了帘脚。蓝花挨着茶罐摆在窗台，光落到桌面以前，先穿过这一簇叶子。",plant,2.13)
		var tin := p+Vector3(-.259,.865,-.788)
		_tea_tin(tin,.061,.158,TEAL,_basis(-90))
		_tea_tin(tin+Z*.163,.053,.129,"a77558",_basis(-78))
		_item(tin+U*.089,tin+Vector3(-.384,.184,.232),"同一只茶罐","绿色罐子又出现了。标签上的一线金色与薄荷剪口旁的小剪刀一样，旁边的棕罐稍矮。",null,2.01)
		_venetian_bay(p)
	else:
		_plant_pot(stem-Z*1.813,.167,"937151",2,7)
		_plant_pot(stem-Z*2.185,.109,"b26f50",1,5)

func _lantern(p: Vector3, upper: float, r: float) -> void:
	_rod(p+U*(r*.92),Vector3(p.x,upper,p.z),.008,NUT)
	_disk(p+U*r*.946,r*.194,.081,WOOD,"wood")
	_disk(p-U*r*.946,r*.194,.055,NUT,"wood")
	_ball(p,Vector3(2*r,1.91*r,2*r),"ffdfa2","glow")
	for j in range(-5,6):
		var y := j*.166
		_ring(p+U*(y*r*.955),sqrt(1.0-y*y)*r+.002,.005,"c88f53","wood",24)

func _window_desk() -> void:
	var p := ANCHOR_DESK
	var b := _basis(DESK_ANGLE)
	var center := p+b*Vector3(0,0,DESK_EDGE-.685)
	_table(center,b,2.60,1.37,DESK_Y,"b87955",.050)
	_chair(p,DESK_ANGLE,"60776f","Writing_seat")
	var note_pose:=_statue(_installed_pose("isla_writing"),p,DESK_ANGLE,"笔尖停在纸面","右手执笔，左手压着纸。最小的一片薄荷叶还没画完，笔尖停在叶脉旁。")
	var work_record:Dictionary=_host.items.back()
	_motion_tab(note_pose,p+b*Vector3(.717,DESK_Y+.002,-.743),b,"落 笔","落笔的片刻","WriteNote")
	var brief:Dictionary=_host.items.back()
	_set_up_journal_leaf(note_pose,work_record,brief,p+b*Vector3(-.962,DESK_Y+.002,-.697),b)
	_ground.set_meta("writing_reference",_point(p))
	_ground.set_meta("writing_transform",Transform3D(b,_point(p)))
	_ground.set_meta("writing_top",DESK_Y)
	_ground.set_meta("writing_edge",DESK_EDGE)
	for s: int in [-1,1]:
		var tray := p+b*Vector3(s*.933,.625,-.636)
		_box(tray,Vector3(.382,.158,.816),NUT,"wood",b)
		_box(tray+b.z*.425,Vector3(.369,.137,.033),OAK,"wood",b)
		_rod(tray+b*Vector3(-.075,.01,.461),tray+b*Vector3(.075,.01,.461),.011,GOLD,"brass")
		for i: int in [-1,1]:
			_rod(tray+b*Vector3(i*.065,.01,.439),tray+b*Vector3(i*.065,.01,.461),.008,GOLD,"brass")
	# Leave x in [-.34,.34] clear: figure already includes the sheet, pen and hand.
	var lamp := p+b*Vector3(.917,DESK_Y,-1.102)
	_start("Counterweighted_desk_lamp",lamp,DESK_ANGLE)
	_articulated_lamp(lamp,b)
	var light_obj := _finish()
	_item(lamp+b*Vector3(-.205,.371,.049),lamp+b*Vector3(-.33,.555,1.334),"两节铜臂灯","底座压在桌子的外角。两段平行铜臂让罩口伸到纸面上方，不必把沉重的底座挪到手边。",light_obj)
	_light(lamp+b*Vector3(-.413,.29,.137),2.13,.63,"ffd69b")
	_light(p+b*Vector3(-.76,1.983,-1.367),3.41,.39,"ffecce")
	var tin := p+b*Vector3(-.933,DESK_Y,-1.167)
	_stack(tin,b*_basis(6),4,1.37)
	_book(tin+U*.2082,b*_basis(-9),1.04,TEAL,true)
	var inkwell := p+b*Vector3(-.633,DESK_Y,-.92)
	_start("Dip_pen_rest",inkwell,DESK_ANGLE)
	_disk(inkwell+U*.04,.059,.08,INK,"glaze")
	_disk(inkwell+U*.083,.042,.026,NIGHT,"glaze")
	_disk(inkwell+U*.102,.043,.015,GOLD,"brass")
	_box(inkwell+b*Vector3(0,.049,.058),Vector3(.051,.027,.002),CREAM,"matte",b)
	_box(inkwell+b*Vector3(.13,.016,.042),Vector3(.057,.032,.162),TEAL,"glaze",b)
	_rod(inkwell+b*Vector3(.029,.041,.032),inkwell+b*Vector3(.224,.041,.078),.007,NIGHT,"brass")
	_rod(inkwell+b*Vector3(.057,.041,.039),inkwell+b*Vector3(.067,.041,.041),.0085,AMBER,"brass")
	var ink := _finish()
	_item(inkwell+b*Vector3(.069,.051,.028),inkwell+b*Vector3(-.08,.196,.343),"深蓝墨水","墨水瓶盖着盖。旁边的备用笔搁在瓷架上，笔尖没碰到桌面。",ink,2.29)
	var herbs := p+b*Vector3(.547,DESK_Y,-.459)
	_start("Mint_and_unfinished_label",herbs,DESK_ANGLE)
	_box(herbs+U*.001,Vector3(.294,.0019,.240),"ddc798","matte",b)
	_box(herbs+U*.0024,Vector3(.279,.0017,.227),CREAM,"matte",b)
	var label := herbs+b*Vector3(.059,.004,.003)
	_box(label,Vector3(.079,.002,.139),"c69d66","matte",b)
	_box(label+U*.0015,Vector3(.071,.002,.132),"eee3c5","matte",b)
	_disk(label+U*.003+b.z*.048,.007,.001,GOLD,"brass")
	_disk(label+U*.004+b.z*.048,.004,.001,NUT)
	_arc(label+b*Vector3(.021,.005,.076),b.x*.031,b.z*.034,.0012,"92653e","matte",-2.28,4.05,20)
	for i in 3:
		var length_line := .045 if i<2 else .023
		_box(label+b*Vector3(-.021+length_line*.5,.0035,-.032+.021*i),Vector3(length_line,.001,.002),TEAL,"matte",b)
	_mint_piece(herbs+b*Vector3(-.068,.004,.093),b*_basis(-5.0))
	var clipping := _finish()
	_item(herbs+U*.013,herbs+b*Vector3(.075,.493,.148),"茶签还缺半行","纸边压着三对叶片，最上面一对最小。来自温室的那一枝已经画到末笔，旁边的茶签还缺半行。",clipping,2.45)
	var cards := p+b*Vector3(-.711,DESK_Y+.001,-.444)
	for k in 4:
		_box(cards+U*(.0018*k),Vector3(.302,.0018,.174),CREAM if k%2 else OYSTER,"matte",b*_basis(-7.52+k*4.9))
	_box(cards+U*.009,Vector3(.017,.003,.193),TEAL,"matte",b)
	_disk(cards+U*.014,.019,.007,"a04034","glaze")
	_look("落笔",p+b*Vector3(.00265,1.147,-.30714),p+b*Vector3(.01767,.761,-.43156),42.)
	_look("窗边侧脸",p+b*Vector3(-1.16,1.107,-.320),p+b*Vector3(.003,.982,-.182))
	_look("从桌子对面",p+b*Vector3(.013,1.243,-2.142),p+b*Vector3(.004,.972,-.182))
	_look("茶签与笔记",herbs+b*Vector3(.19,.397,.21),herbs)

func _articulated_lamp(p: Vector3, b: Basis) -> void:
	_disk(p+U*.018,.141,.036,TEAL,"brass")
	_disk(p+U*.036,.126,.016,GOLD,"brass")
	_prim("t",p+U*.061,Vector3(.229,.038,.229),TEAL,"brass")
	var base := p+U*.089
	var hinge := p+b*Vector3(.063,.461,-.065)
	var reach := p+b*Vector3(-.317,.664,.074)
	var end := p+b*Vector3(-.411,.540,.101)
	for s: int in [-1,1]:
		_rod(base+b.z*s*.016,hinge+b.z*s*.016,.012,GOLD,"brass")
		_rod(hinge+b.z*s*.016,reach+b.z*s*.016,.013,GOLD,"brass")
	for joint in [base,hinge,reach]:
		_rod(joint-b.z*.042,joint+b.z*.042,.029,TEAL,"brass")
		_rod(joint+b.z*.041,joint+b.z*.047,.012,AMBER,"brass")
	_rod(reach,end,.024,NUT,"brass")
	var shade_b := b*Basis(Z,-.30)
	_prim("t",end,Vector3(.267,.168,.267),TEAL,"brass",shade_b)
	_disk(end-shade_b.y*.083,.136,.015,GOLD,"brass",shade_b)
	_disk(end-shade_b.y*.092,.127,.009,"fff1bd","glow",shade_b)

func _library_wall() -> void:
	var q := Vector3(-3.645,0,-7.535)
	_soft(q,8.14,1.63,"6f")
	_box(q+Vector3(0,1.448,-.264),Vector3(7.62,2.873,.078),NUT,"wood")
	_box(q+Vector3(0,.172,0),Vector3(7.72,.344,.63),WOOD,"wood")
	_box(q+Vector3(0,2.924,0),Vector3(7.83,.117,.71),OAK,"wood")
	_solid(q+U*1.491,Vector3(7.76,2.982,.694))
	for i in 7:
		_box(q+Vector3((i-3)*1.266,1.586,0),Vector3(.065,2.602,.647),OAK,"wood")
	for j in 6:
		var y := .349+j*.498
		_box(q+U*y,Vector3(7.64,.048,.642),WOOD,"wood")
		_box(q+U*(y-.036)+Z*.264,Vector3(7.43,.016,.049),LIGHT,"glow")
		if j==5: continue
		for i in 6:
			var shelf := q+Vector3((i-2.5)*1.266,y+.024,.002)
			if j==2 and i==3:
				_plant_pot(shelf+X*.206,.089,"ad7245",3,5)
				_stack(shelf-X*.269,Basis.IDENTITY,4,1.419)
			elif j==3 and i==1:
				var cube := shelf+Vector3(.032,0,.062)
				_start("Mechanical_timer",cube)
				_clock(cube,Basis.IDENTITY,.119,false)
				var analog := _finish()
				analog.set_meta("portrait_yaw",180.)
				_item(cube+U*.142,cube+Vector3(-.281,.199,.416),"书格里的小钟","书架里和床头各有一只钟。两只都停住了，指针却停在不同的位置。",analog)
			elif j==0 or (i==j and j!=1) or (j==4 and i%2==0):
				for s: int in [-1,1]:
					_carton(shelf+X*s*.268,Basis.IDENTITY,.49,.316+.033*s,.424,["557171","bca07c","6b795d"][(i+j+s+1)%3])
			else:
				for k in 13:
					var w := .069+.008*cos(k*1.959+i*7)
					var h := .322+.072*sin(k*1.338+i*1.727-j*3.654)
					var c: String = ["a37055","c29364","446962","53666c","b89664","955e4f","967f66","c5b59c"][(j*3+i*5+k*k+k*3+(i+j)%3)%8]
					var a := shelf+Vector3((k-6)*.079,.5*h,.061+.023*sin(k*1.86))
					_box(a,Vector3(w,h,.301),c,"matte")
					_box(a+Vector3(0,.28*h,.151),Vector3(.68*w,.054,.004),CREAM)
					for u in [-.393,-.331]:
						_box(a+Vector3(0,u*h,.152),Vector3(w,.007,.004),GOLD,"brass")
	var sedd := Vector3(-3.35,0,-3.864)
	_box(sedd+U*.270,Vector3(3.176,.372,1.01),NUT,"wood")
	_box(sedd+Vector3(0,.678,-.361),Vector3(3.119,.711,.279),"b57d4b","matte")
	_soft(sedd,4.88,1.76,"83")
	for i: int in [-1,0,1]:
		var sup := sedd+X*i*.935
		_pad(sup+U*.48,Vector3(.952,.214,.893),Basis.IDENTITY,"bf905c","e4b075")
		_pad(sup+Vector3(0,.797,-.171),Vector3(.947,.274,.616),Basis(X,1.422),"d5ad77","a57650")
	for s: int in [-1,1]:
		_box(sedd+X*s*1.514+U*.551,Vector3(.184,.475,1.008),WOOD,"wood")
		_pad(sedd+X*s*1.139+U*.768+Z*.102,Vector3(.433,.211,.418),Basis(Z,.177*s)*Basis(X,1.31),TEAL if s>0 else "a05e4a","d6ad74")
	_solid(sedd+U*.519,Vector3(3.22,1.06,1.035))
	_seat(sedd+U*.752,sedd+U*1.212,Vector3(4.51,1.048,3.44),"坐一会儿","从靠垫之间望过去，另一头是斜放的书桌。去往长廊的门留着一道光。")
	var coffee := sedd+Vector3(.351,0,1.067)
	_table(coffee,Basis.IDENTITY,1.943,.777,.422,WOOD,.042)
	var folio := coffee+U*.426
	_start("Folded_page",folio,-15.)
	_open_book(folio,_basis(-15.))
	var page := _finish()
	_item(folio+U*.032,folio+Vector3(.136,.568,.524),"折起的页角","一根扁书签留在书缝，右页上角向内折了一小块。这里用线条表示笔记，旁边是采叶时画的枝脉。",page,2.37)
	_stack(folio+X*.599,_basis(14),3,1.131)
	_pottery_cup(folio+Vector3(-.604,0,.072),_basis(118.))

func _open_book(p: Vector3, b: Basis) -> void:
	var rows := []
	var cols := []
	_box(p,Vector3(.506,.010,.325),TEAL,"matte",b)
	for s: int in [-1,1]:
		_box(p+b*Vector3(.126*s,.017,0),Vector3(.240,.028,.309),"e2d7c1","matte",b)
		rows.clear()
		cols.clear()
		for z0 in [-.154,.154]:
			var row := []
			var col := []
			for i in 17:
				var t := float(i)/16
				row.append(p+b*Vector3((.003+.235*t)*s,.033+.019*sin(t*PI),z0))
				col.append(Color("f2e6cb").darkened(.108*(1.-t)))
			rows.append(row)
			cols.append(col)
		_skin("Page",rows,cols,"matte")
		for k in 10:
			if s==1 and k<6: continue
			var n := 5 if k%4==0 else 6
			var from := Vector3.ZERO
			for i in range(n+1):
				var t := .144+i*.114
				var q := p+b*Vector3((.003+.235*t)*s,.035+.019*sin(t*PI),-.113+k*.024)
				if i: _rod(from,q,.0018,SLATE)
				from=q
	_box(p+b*Vector3(.002,.037,.045),Vector3(.009,.003,.371),ORANGE,"matte",b)
	var fold := p+b*Vector3(.206,.042,-.123)
	_box(fold,Vector3(.044,.0023,.046),"c6ad81","matte",b*_basis(45))
	var twig := p+b*Vector3(.109,.057,.007)
	_rod(twig,twig+b*Vector3(.024,.002,-.105),.002,GARDEN)
	for j in 3:
		for s: int in [-1,1]:
			var a := twig+b*Vector3(j*.007,.002,-j*.03)
			_foliage(a,a+b*Vector3(.041*s,.004,-.019),.022,LEAF)

func _clock(p: Vector3, b: Basis, r: float, dawn: bool) -> void:
	var c := p+U*r*1.240
	var axis := b*Basis(X,PI*.5)
	for s: int in [-1,1]:
		_rod(c+b*Vector3(s*.49,-.72,0)*r,c+b*Vector3(s*.707,-1.211,0)*r,r*.066,GOLD,"brass")
	_disk(c,r,r*.446,TEAL,"brass",axis)
	_disk(c+b.z*r*.234,r*.889,r*.026,CREAM,"matte",axis)
	_arc(c+b.z*r*.241,b.x*r*.935,U*r*.935,r*.042,AMBER,"brass")
	var front := c+b.z*r*.261
	for k in 12:
		var dir := b.x*sin(PI*k/6.)+U*cos(PI*k/6.)
		_rod(front+dir*r*.672,front+dir*r*.837,r*.015,NUT)
	_rod(front,front+(b.x*.227+U*.61 if dawn else b.x*.49-U*.353)*r,r*.021,NUT)
	_rod(front,front+(-b.x*.247-U*.389 if dawn else b.x*.35+U*.276)*r,r*.027,NUT)
	_disk(front+b.z*r*.013,r*.068,r*.037,GOLD,"brass",axis)

func _wardrobe_rail(p: Vector3) -> void:
	_soft(p,3.68,1.56,"7d")
	var rail := p+U*1.974
	_rod(rail-X*1.45,rail+X*1.45,.026,GOLD,"brass")
	_box(p+U*.155,Vector3(2.802,.066,.711),WOOD,"wood")
	for s: int in [-1,1]:
		_rod(p+X*1.367*s,rail+X*1.367*s,.033,NUT,"wood")
		_disk(p+X*1.367*s+U*.046,.161,.082,NUT,"wood")
		_ball(rail+X*1.426*s,Vector3.ONE*.094,GOLD,"brass")
	_solid(p+U*1.038,Vector3(2.87,2.077,.775))
	for j in 6:
		var q := rail+X*(-.998+.315*j)-U*.121
		_hanger(q,_basis(69.0+(j%2)*10.0),j%2==0)
		if j<3:
			var b := _basis(69.0+(j%2)*10.0)
			_pleat(q-U*(1.16+j*.134),b.x,.997+j*.134,.502,5,["64857e","a68973","c8b984"][j],["4d6663","7c634e","94845c"][j],.041,.17)
			_rod(q-b.x*.235-U*.157,q+b.x*.235-U*.157,.028,["64857e","a68973","c8b984"][j],"matte")
	for j in 2:
		_carton(p+X*(.214+j*.611)+U*.188,Basis.IDENTITY,.55,.31,.416,TEAL if j==0 else OYSTER)
	_botanical_frame(p+Vector3(3.008,2.074,-1.017),0,1)

func _sideboard(p: Vector3) -> void:
	var b := _basis(-28.)
	var h := .889
	_soft(p,3.92,1.87,"71",b)
	_box(p+U*.451,Vector3(2.614,.775,.71),NUT,"wood",b)
	_box(p+U*.858,Vector3(2.761,.062,.793),OAK,"wood",b)
	_solid(p+U*.445,Vector3(2.75,.89,.801),-28.)
	for j in 4:
		var q := p+b*Vector3((j-1.5)*.643,.46,.363)
		_box(q,Vector3(.615,.69,.029),WOOD,"wood",b)
		_rod(q+b*Vector3(.174,-.096,.044),q+b*Vector3(.174,.096,.044),.014,GOLD,"brass")
	for j in 3:
		_tea_tin(p+b*Vector3(-.826+.238*j,h,-.099),.086,.196-.021*j,[TEAL,"965842","778c8c"][j],b)
	var tray := p+b*Vector3(.464,h,-.033)
	_start("Rattan_service_tray",tray,-28.)
	_box(tray+U*.012,Vector3(.808,.024,.46),"b48147","wood",b)
	for j in 18:
		_box(tray+b*Vector3(0,.024,j*.024-.213),Vector3(.799,.006,.009),OAK,"wood",b)
	for s: int in [-1,1]:
		_box(tray+b*Vector3(0,.035,.226*s),Vector3(.821,.06,.013),NUT,"wood",b)
		_box(tray+b*Vector3(.399*s,.035,0),Vector3(.022,.068,.442),NUT,"wood",b)
		_arc(tray+b.x*.398*s,b.z*.109,U*.138,.009,GOLD,"brass",.44,2.70,18)
		_pottery_cup(tray+b*Vector3(s*.161,.029,0),b*_basis(-17.0+121.0*s))
	var ceramics := _finish()
	_item(tray+U*.089,tray+b*Vector3(.118,.731,.791),"两只成对的杯子","同样的金边白杯，一只杯耳朝左，一只朝右。它们和温室茶桌上的杯子是一套。",ceramics,2.48)

func _rest_alcove() -> void:
	var p := Vector3(-6.71,0,4.312)
	_soft(p,3.870,2.53,"8f")
	_box(p+U*.248,Vector3(2.324,.331,1.568),NUT,"wood")
	_box(p+U*.381,Vector3(2.394,.164,1.654),WOOD,"wood")
	_box(p+U*.508,Vector3(2.284,.206,1.516),"d6cfbb","matte")
	_box(p+U*.618,Vector3(2.292,.047,1.533),CREAM,"matte")
	_box(p+Vector3(-1.212,.633,0),Vector3(.121,1.26,1.722),WOOD,"wood")
	_box(p+Vector3(-1.145,.836,0),Vector3(.05,.711,1.472),"c9b491","matte")
	_solid(p+Vector3(-.057,.437,0),Vector3(2.473,.875,1.679))
	for s: int in [-1,1]:
		_pad(p+Vector3(-.787,.753,s*.338),Vector3(.615,.227,.681),Basis(Z,-.238),"e9dfc9","c4a677")
		_box(p+Vector3(s*1.023,.095,.656),Vector3(.127,.19,.132),NUT,"wood")
		_box(p+Vector3(s*1.023,.095,-.656),Vector3(.127,.19,.132),NUT,"wood")
		for side: int in [-1,1]:
			var q := p+Vector3((1.11 if s>0 else -1.22),0,side*.803)
			_rod(q,q+U*2.721,.031,NUT,"wood")
			_ball(q+U*2.745,Vector3.ONE*.117,GOLD,"brass")
		_rod(p+Vector3(-1.22,2.72,.803*s),p+Vector3(1.11,2.72,.803*s),.027,NUT,"wood")
		_pleat(p+Vector3(-.906,.075,.842*s),X,2.643,.417,5,"f9ecca95","fbe6c89f",.031,.48,true)
	for i in [-1.22,1.11]:
		_rod(p+Vector3(i,2.72,-.803),p+Vector3(i,2.72,.803),.027,NUT,"wood")
	# The folded bed cover shares topology between the striped hems and body.
	# The overhanging panels droop under gravity rather than forming a box.
	var rows := []
	var cols := []
	for j in 65:
		var z0 := j/32.-1.
		var dz := clampf(z0,-.812,.812)
		var hem := smoothstep(.735,.975,absf(z0))
		var row := []
		var color := []
		for i in 49:
			var ax := float(i)/48
			var x := -.44+1.648*ax
			var shift := .014*sin(ax*6.55+2.3*z0)+.012*cos(29.2*z0+ax*3.157)+.009*cos(ax*17.4-z0)
			var y := .684+shift-.27*hem-.076*smoothstep(.922,1.,ax)
			# The cloth falls only after clearing the actual .6415m mattress top.
			# Leave a fabric-thickness margin at the rounded box edge.
			if x<1.151 and absf(dz)<.772:y=maxf(y,.650)
			row.append(p+Vector3(x,y,dz))
			var shade := "84a698" if j%9<2 else "769993"
			if i in [3,4,40,42] or j in [3,4,60,61]: shade="e3c690"
			if i<3: shade="e4dcc9"
			color.append(Color(shade).darkened(.11*absf(sin(ax*7.77+2.68*z0))))
		rows.append(row)
		cols.append(color)
	_skin("Turned_quilt",rows,cols,"matte")
	# The close look belongs on the actual double-sewn edge, not deep inside
	# the mattress collider. The dashed backstitch follows the quilt ripples.
	for column:int in [40,42]:
		for row:int in range(48,59,2):
			var a:Vector3=rows[row][column]
			var b:Vector3=rows[row+1][column]
			_rod(a+U*.003,b+U*.003,.0018,"bc925c","matte")
	var seam:Vector3=(rows[53][40]+rows[53][42])*.5+U*.016
	_item(seam,p+Vector3(1.762,1.102,.51),"被角的两道线","从床脚这边看，两道金线都是短小的回针，顺着被面的褶一起起落。",null,2.24)
	_botanical_frame(Vector3(-8.33,1.796,4.307),90,0)
	var side := Vector3(-7.071,0,2.668)
	_table(side,Basis.IDENTITY,.899,.774,.618,OAK,.048)
	_stack(side+Vector3(-.146,.622,-.088),_basis(-8.),3,1.172)
	var alarm := side+Vector3(.223,.618,.102)
	_start("Morning_alarm",alarm,131.)
	_clock(alarm,_basis(131),.119,true)
	var face := _finish()
	face.set_meta("portrait_yaw",180.)
	_item(alarm+U*.149,alarm+Vector3(.496,.296,-.359),"早晨的那一只钟","床头这只刚过七点。再去书架那边看看，两只钟指着同一个时刻吗？",face)
	# The lower shelf by the exit carries three shapes which repeat along 06:
	# pot, clock and cup. Only object-study silhouettes, not extra chapter labels.
	var shelf := Vector3(5.19,0,7.5)
	_box(shelf+U*.456,Vector3(3.452,.860,.525),NUT,"wood")
	_box(shelf+U*.908,Vector3(3.582,.044,.603),OAK,"wood")
	_solid(shelf+U*.463,Vector3(3.58,.931,.61))
	for j in 5:
		_box(shelf+Vector3((j-2)*.672,.449,-.271),Vector3(.656,.788,.034),WOOD,"wood")
		_rod(shelf+Vector3((j-2)*.672,.549,-.313),shelf+Vector3((j-2)*.672,.702,-.313),.014,GOLD,"brass")
	_book(shelf+Vector3(.868,.93,.024),_basis(166.),1.611,TEAL,true)
	_plant_pot(shelf+Vector3(-1.236,.93,0),.174,"bd814d",1,6)
	for j in 3:
		var frame := shelf+Vector3((1-j)*.944,1.916,.338)
		_box(frame,Vector3(.801,1.197,.056),NUT,"wood")
		_box(frame+F*.033,Vector3(.742,1.14,.015),CREAM,"matte")
		_box(frame+F*.042,Vector3(.58,.913,.014),["356758","a66a45","47536a"][j],"matte")
		var mid := frame+F*.056
		if j==1:
			_arc(mid,X*.197,U*.197,.007,CREAM,"matte")
			_rod(mid,mid+U*.136,.006,CREAM)
			_rod(mid,mid+Vector3(.079,-.062,0),.006,CREAM)
		else:
			var r := .154 if j==0 else .121
			_arc(mid,X*r,U*r*.85,.007,CREAM,"matte",PI*.92,TAU+.22,29)
			_rod(mid-X*r,mid+X*r,.007,CREAM)
			_arc(mid+X*r,U*.057,X*.065,.008,CREAM,"matte",.01,PI,17)
			if j==0:
				_arc(mid,X*.123,U*.063,.008,CREAM,"matte",.02,PI,20)
				_rod(mid+U*.059,mid+U*.101,.016,CREAM)
				_rod(mid+Vector3(-.13,-.044,0),mid+Vector3(-.217,.074,0),.008,CREAM)
	_item(shelf+Vector3(.0,1.916,.263),shelf+Vector3(-.38,1.712,-2.323),"去往长廊的三件小事","壶、钟、杯子。出门后，它们会按这里的顺序再次出现。墙上只留轮廓，故事留到长廊里读。")

func _botanical_frame(p: Vector3, yaw: float, index: int) -> void:
	var b := _basis(yaw)
	_box(p,Vector3(1.184,1.884,.062),NUT,"wood",b)
	_box(p+b.z*.037,Vector3(1.127,1.816,.025),CREAM,"matte",b)
	_box(p+b.z*.056,Vector3(.933,1.586,.018),"3b5662" if index==0 else "386357","matte",b)
	for j in 3:
		var stem := p+b*Vector3(-.144,-.582,.077)
		var top := p+b*Vector3(.298*cos(.86+j*2.234),.458+.166*sin(j*3.86),.081)
		_rod(stem,top,.0069,"ebdbb9")
		for k in 7:
			var base := stem.lerp(top,.137+k*.118)
			var end := base+b*Vector3((.125+.043*sin(j*1.32+k*.64))*(1 if k%2 else -1),.147,.0)
			_arc((base+end)*.5,(end-base)*.5,(end-base).cross(b.z)*.144,.0035,"ebdbb9","matte",.0,TAU,13)
			_rod(base,end,.0026,CREAM)
		for k in 5:
			var d := U*cos(1.257*k)+b.x*sin(1.257*k)
			_arc(top+d*.035,d*.036,b.z.cross(d)*.022,.0045,CREAM,"matte",.001,TAU,11)

# 07 · A darkroom big enough to enter
# A shutter, the silver crescent and the thirteen guide stars sit at
# independent depths. At the door they register as a single portrait plate.
const POLARIS := Vector3(-1.42,0,1.60)
const ORBIT_YAW := -18.
const STAGE_LEVEL := .126
const RUTHENIUM := "354052"
const IRON := "263044"
const VOID := "111929"
const NEBULA := "88b5db"

func _camera_obscura() -> void:
	var h := 6.28
	var p := POLARIS
	var b := _basis(ORBIT_YAW)
	_tile(16,16,8,8,["1c243c","202a41","1d293e","202b43"])
	_wall(Vector3(-8,0,0),16,h,90,NIGHT)
	_wall(Vector3(0,0,8),16,h,180,NIGHT)
	_opening(Vector3(0,0,-8),16,h,0,NIGHT,IRON)
	_opening(Vector3(8,0,0),16,h,-90,NIGHT,IRON)
	_box(Vector3(0,h+.076,0),Vector3(16.17,.188,16.16),VOID)
	for s: int in [-1,1]:
		_pleat(Vector3(5.35*s,.118,-7.709),X,5.62,4.746,19,"293754","171d36",.132,.041)
		_pleat(Vector3(7.708,.119,5.35*s),Z,5.62,4.764,22,"372c4d","191e35",.122,.03)
		_solid(Vector3(5.35*s,2.86,-7.715),Vector3(4.831,5.67,.260))
		_solid(Vector3(7.715,2.86,5.35*s),Vector3(.268,5.67,4.839))
		var stripe := Vector3(6.79,.005,s*1.611)
		_box(stripe,Vector3(2.263,.008,.028),AMBER,"glow")
		for j in 5:
			var a := stripe-X*(1.459+.223*j)
			_box(a,Vector3(.081,.008,.038),"efa96a","glow")
		_box(Vector3(7.74,2.116,2.865*s),Vector3(.112,4.232,.068),"efba78","glow")
	_pleat(Vector3(-7.682,.093,3.316),F,5.66,8.624,29,"293a62","16213d",.121,.066)
	_pleat(Vector3(0,.094,7.652),WEST,5.64,14.52,43,"353357","161e36",.155,.041)
	_solid(Vector3(-7.688,2.84,3.332),Vector3(.288,5.65,8.766))
	_solid(Vector3(0,2.839,7.661),Vector3(14.849,5.647,.336))
	# Four lighting ladders over the cyclorama. A solid mullion never crosses
	# either threshold or the centre camera path.
	for j in 4:
		var z := -5.94+3.96*j
		for side in [-.125,.125]:
			_rod(Vector3(-7.89,5.72,z+side),Vector3(7.89,5.72,z+side),.033,RUTHENIUM,"brass")
		for k in 24:
			var x := -7.58+k*.657
			_rod(Vector3(x,5.715,z-.124),Vector3(x+.31,5.715,z+.124),.021,RUTHENIUM,"brass")
			_rod(Vector3(x+.31,5.715,z+.124),Vector3(x+.63,5.715,z-.124),.021,RUTHENIUM,"brass")
		for k in 2:
			if j==3 and k==0: continue
			var pos := Vector3(-3.88+k*7.76,5.506,z)
			_rod(pos+U*.020,pos+U*.736,.032,IRON,"brass")
			_gobo(pos,p+U*1.03,"ffe0a3" if k==1 else "b5cfea")
	# Worn tape marks are restricted to the working side of the studio.
	for i in 6:
		var q := p+b*Vector3((-.458 if i%2 else .458),.008,-2.076-floori(i*.5)*.573)
		_box(q,Vector3(.156,.005,.023),"9a846a","matte",b)
		_box(q+b.z*.048,Vector3(.021,.005,.094),"9a846a","matte",b)
	_soft(p,3.94,3.94,"91")
	_disk(p+U*.042,1.295,.084,VOID,"brass")
	_disk(p+U*.092,1.267,.018,AMBER,"brass")
	_disk(p+U*.113,1.265,.026,"253451","glaze")
	_ring(p+U*.073,1.298,.009,"cedfff","glow",67)
	_ring(p+U*.128,1.085,.0045,AMBER,"brass",66)
	_ring(p+U*.008,1.954,.009,"758eab","brass",77)
	_ring(p+U*.008,1.991,.003,"b38e55","brass",77)
	_plinth(p,1.295,STAGE_LEVEL)
	var evening := _has_pieces("isla_stars","Uniform_Stars")
	var caption := "月白色的肩饰衬出银白发束，下方深蓝的裙摆一边略长。沿着金线向上看，星绣会与背后的光弧相接。星空礼服为同人设计。" if evening else "光从一侧落到银发，另一侧只留一条窄边。站到地面的短线之间，人物、月牙与星弧会落在同一幅竖构图里。"
	_statue("isla_stars",p+U*STAGE_LEVEL,ORBIT_YAW,"银白与深蓝",caption)
	_polar_sky(p,b)
	var leftbox := Vector3(-4.677,0,-.876)
	var rightbox := Vector3(2.511,0,2.567)
	_light_stand(leftbox,p+U*1.159,2.264,true)
	_light_stand(rightbox,p+U*1.172,1.895,false)
	_light(Vector3(-3.427,2.834,-.273),5.428,.86,"ffddb7")
	_light(Vector3(.387,1.835,.992),3.552,.40,"9dbcec")
	_light(Vector3(-1.626,2.045,3.783),4.086,1.23,"9db4ff")
	_light(Vector3(-5.964,2.697,-4.475),4.651,.56,"dfd4fa")
	_light(Vector3(4.181,2.495,-3.514),5.42,.76,"dcdeff")
	_field_camera(Vector3(-2.143,0,-3.256),p+U*1.159)
	_negative_table(Vector3(-6.936,0,-4.683))
	_optics_bench(Vector3(4.954,0,-4.836))
	_studio_trunks(Vector3(5.456,0,4.688))
	_mirror_stand()
	var subject := p+b*Vector3(0,1.464,-.045)
	_look("星幕全身",p+b*Vector3(.087,1.339,-3.529),p+U*.978)
	_look("发梢弧光",p+b*Vector3(.914,1.461,-.341),subject)
	_look("月下斜侧",p+b*Vector3(-1.167,1.565,-1.272),p+U*1.330)
	_look("脚下的刻度",p+b*Vector3(1.781,2.34,-2.188),p+U*.686)
	_look("拱顶与衣摆",p+b*Vector3(.194,.732,-5.309),p+U*1.706)
	_look("灯后回望",Vector3(.744,1.669,4.321),p+U*1.293)
	_arrive(p+b*Vector3(.071,0,-3.808),p+U*1.168)

func _polar_sky(p: Vector3,b: Basis) -> void:
	var rows := []
	var colors := []
	for j in 33:
		var y := .033+5.71*j/32.
		var row := []
		var col := []
		for k in 79:
			var angle := -1.302+2.604*float(k)/78
			var a := p+b*Vector3(4.803*sin(angle),y,4.803*cos(angle))
			var fog := (exp(-.49*pow(y-1.3-.72*sin(angle*2.94),2.0))*.541+.21*exp(-5.4*pow(angle-.73,2)))
			var c := Color("101731").lerp(Color("70587e"),minf(fog*1.11,1.))
			c = c.lerp(Color("365f83"),.345+.189*sin(3.6*angle+y*1.35))
			row.append(a)
			col.append(c)
		rows.append(row)
		colors.append(col)
	_skin("Night_cyclorama",rows,colors,"glow")
	for y in [.041,5.751]:
		_arc(p+U*y,b.z*4.807,b.x*4.807,.036,GOLD,"brass",-1.30,1.30,61)
	for s: int in [-1,1]:
		var edge := p+b*Vector3(4.803*sin(1.30*s),0,4.803*cos(1.30*s))
		_rod(edge,edge+U*5.783,.032,AMBER,"brass")
		_solid(edge+U*2.856,Vector3(.171,5.736,.171))
	for j in 17:
		var a := -1.302+2.604*(j+.50)/17.
		var mid := p+b*Vector3(4.80*sin(a),2.867,4.80*cos(a))
		_solid(mid,Vector3(.794,5.744,.133),ORBIT_YAW+rad_to_deg(a))
	# Three depths of light give real parallax on either side of the camera mark.
	for i in 646:
		var a := _rng.randf_range(-1.293,1.293)
		var y := .066+_rng.randf()*5.614
		var depth := 4.716-_rng.randf_range(.022,.467)*(1.-absf(a)*.67)
		var star := p+b*Vector3(depth*sin(a),y,depth*cos(a))
		var scale0 := .008+pow(_rng.randf(),4.0)*.032
		var tint: String = ["8ba7d1","ffd998","c9d4f5","a1b8dc","92aecb","567c9e"][i%6]
		_prim("d",star,Vector3.ONE*scale0,tint,"glow")
		if i%35==0:
			_rod(star-U*.067,star+U*.067,.004,"b4d0f3","glow")
			_rod(star-b.x*.043,star+b.x*.043,.004,"d7e7fe","glow")
	# Blue rim, aperture blades, and a projected crescent. The ring is a real
	# structure on two feet, not a screen-space billboard stuck to the avatar.
	var center := p+b*Vector3(0,2.486,3.317)
	for r in [2.179,2.311,2.374]:
		_arc(center,b.x*r,U*r,.016 if r==2.179 else .009,AMBER if r<2.374 else NEBULA,"glow",.0,TAU,97)
	for s: int in [-1,1]:
		var foot := center+b*Vector3(s*1.729,-2.442,0)
		_disk(foot,.201,.087,VOID,"brass")
		_rod(foot,foot+U*1.108,.026,GOLD,"brass")
		_solid(foot+U*.515,Vector3(.362,1.115,.36))
	_solid(center,Vector3(4.79,4.876,.191),ORBIT_YAW)
	for j in 12:
		var a := j*TAU/12+.019
		var end := a+.476
		var r1 := b.x*cos(a)+U*sin(a)
		var r2 := b.x*cos(end)+U*sin(end)
		var r3 := b.x*cos(a+.151)+U*sin(a+.151)
		_skin("Aperture_blade",[[center+r1*2.196,center+r2*2.196],[center+r3*2.289,center+r2*2.289]],[[Color("936942"),Color("523d42")],[Color("d3b367"),Color("9c7745")]],"brass")
	for j in 61:
		var a := TAU*j/61.
		var dir := b.x*cos(a)+U*sin(a)
		_rod(center+dir*2.349,center+dir*(2.39 if j%5 else 2.447),.008,AMBER,"brass")
	# The thirteen main guides trace an open trajectory, rising in the direction
	# of the next room. Unconnected background stars are deliberately dimmer.
	var prev := Vector3.ZERO
	for j in 13:
		var a := lerpf(-.456,3.554,j/12.)
		var r := 1.767+.182*sin(4.11*a+.42)
		var v := center+(b.x*cos(a)+U*sin(a))*r-b.z*(.218+.112*sin(j*1.735))
		if j>0: _rod(prev,v,.005,"718aac","glow")
		_prim("l",v,Vector3.ONE*(.071 if j%4 else .120),"fce1a0","glow")
		_rod(v-U*.129,v+U*.129,.005,LIGHT,"glow")
		_rod(v-b.x*.087,v+b.x*.087,.005,LIGHT,"glow")
		prev=v
	var moon := center+b*Vector3(.706,.432,-.578)
	# One continuous, concave face; the background shows through the crescent.
	rows.clear()
	colors.clear()
	for k in 35:
		var y := -.996+1.992*k/34.
		var start := -.524*sqrt(1.-y*y)
		var tip := -.201*sqrt(1.-y*y)+.077*(1.-y*y)
		var frame := b*Basis(Z,.545)
		rows.append([moon+frame*Vector3(start,y*.524,0),moon+frame*Vector3(tip,y*.524,0)])
		colors.append([Color("f9da92"),Color("fff4cd")])
	_skin("Moon_phase",rows,colors,"glow")
	_item(center-U*1.19-b.z*.11,p+b*Vector3(.327,4.113,-3.837),"十三颗引星","沿着月牙外侧最亮的一段连线，可以数到十三颗主星。试着从台前走向侧面，星点会与背后的圆弧慢慢错开。",null,2.71,center+U*.279)

func _gobo(p: Vector3,target: Vector3,color: String) -> void:
	var b := _axis(target-p)
	_disk(p,.158,.33,VOID,"brass",b)
	_disk(p+b.y*.173,.147,.024,IRON,"brass",b)
	_disk(p+b.y*.193,.127,.018,color,"glow",b)
	for j in 4:
		var spin := b*Basis(U,j*PI*.5)
		_box(p+spin*Vector3(.171,.252,0),Vector3(.013,.173,.196),IRON,"matte",spin*Basis(Z,-.366))

func _tripod(p: Vector3, b: Basis, h: float, r: float, tint: String) -> void:
	_soft(p,r*2.89,r*2.734,"77",b)
	_disk(p+U*.71*h,.051,.494*h,IRON,"brass")
	for j in 3:
		var d := b*Vector3(sin(j*TAU/3),0,cos(j*TAU/3))
		var foot := p+d*r+U*.03
		var hinge := p+d*.06+U*.637*h
		var mid := hinge.lerp(foot,.62)
		_rod(hinge,mid,.027,tint,"brass")
		_rod(mid,foot,.018,GOLD,"brass")
		_rod(mid,p+U*.392*h,.010,RUTHENIUM,"brass")
		_disk(foot,.049,.051,VOID,"matte")
		_ball(mid,Vector3.ONE*.073,RUTHENIUM,"brass")
	for level in [.45,.61,.669,.876]:
		_disk(p+U*level*h,.066,.055,RUTHENIUM,"brass")
	_rod(p+U*.756*h,p+U*h,.023,RUTHENIUM,"brass")

func _light_stand(p: Vector3,target: Vector3,h: float,key: bool) -> void:
	var b := Basis.looking_at(target-(p+U*h),U)
	var pivot := p+U*h
	_tripod(p,Basis.IDENTITY,h,.482,IRON)
	_solid(p+U*.315,Vector3(.912,.631,.883))
	_solid(p+U*(h*.5+.189),Vector3(.131,h-.332,.131))
	var plane_angle := rad_to_deg(atan2(b.z.x,b.z.z))
	_solid(pivot-b.z*(.598 if key else .177),Vector3(1.34 if key else 1.442,1.344,.226 if key else .154),plane_angle)
	if key: _solid(pivot,Vector3(.418,.475,.446),plane_angle)
	if key:
		_box(pivot,Vector3(.398,.464,.381),VOID,"brass",b)
		_disk(pivot-b.z*.258,.241,.207,IRON,"brass",b*Basis(X,PI*.5))
		var rows := []
		var colors := []
		for z in [-.238,-.689]:
			var row := []
			var col := []
			for i in range(9):
				var a := PI*(i*.25+.125)
				var rim := .23 if z>-.50 else .719
				row.append(pivot+b*Vector3(rim*cos(a),rim*sin(a),z))
				col.append(Color(RUTHENIUM if i%2 else VOID))
			rows.append(row)
			colors.append(col)
		_skin("Softbox_skirt",rows,colors,"matte")
		var face := pivot-b.z*.687
		for j in 8:
			var a := PI*(j*.25+.125)
			var v := face+(b.x*cos(a)+b.y*sin(a))*.718
			var w := face+(b.x*cos(a+PI*.25)+b.y*sin(a+PI*.25))*.718
			var tint := Color("ffe2b5")
			_skin("Diffuser",[[face,face+(v-face)*.001],[w,v]],[[Color("ffefcb"),Color("ffefcb")],[tint,tint]],"glow")
			_rod(v,w,.015,IRON,"brass")
		_item(pivot-b.z*.691,pivot+b*Vector3(1.074,-.197,-3.019),"八角柔光箱","柔光箱有八条边。想比较左右来光的差别，可以去旁边的灯位台换一盏灯。",null,2.97)
	else:
		var reflector := pivot-b.z*.177
		_rod(pivot,reflector,.038,GOLD,"brass")
		_disk(reflector,.718,.039,"9eb9d6","matte",b*Basis(X,PI*.5))
		_disk(reflector-b.z*.023,.678,.019,"e3edef","glow",b*Basis(X,PI*.5))
		_arc(reflector,b.x*.716,b.y*.716,.022,IRON,"brass")
		_rod(pivot+U*.019,pivot+U*.816,.016,GOLD,"brass")
		_rod(pivot+U*.758,reflector+U*.707,.016,GOLD,"brass")
		_item(reflector-b.z*.055,reflector+b*Vector3(-.824,.31,-2.451),"冷色反光板","面朝人物的一侧偏蓝白色。它把光反射到脸上的暗处，不用再开一盏主灯。",null,2.76)

func _field_camera(p: Vector3, target: Vector3) -> void:
	var head := p+U*1.326
	var b := Basis.looking_at(target-head,U)
	var yaw := rad_to_deg(b.get_euler().y)
	_tripod(p,_basis(yaw),1.192,.611,WOOD)
	_rod(p+U*1.151,head-b.y*.116,.053,GOLD,"brass")
	_solid(p+U*.765,Vector3(1.042,1.561,.937),yaw)
	_start("Bellows_camera",head,yaw)
	_box(head-b.y*.141,Vector3(.318,.032,.461),WOOD,"wood",b)
	_box(head+b.z*.159,Vector3(.341,.287,.058),WOOD,"wood",b)
	_box(head+b.z*.194,Vector3(.291,.238,.013),GOLD,"brass",b)
	_box(head+b.z*.205,Vector3(.253,.211,.014),IRON,"matte",b)
	for i in 19:
		var t := float(i)/18.
		var r := lerpf(.289,.213,t)+(.013 if i%2 else 0.)
		_box(head+b*Vector3(0,0,.129-.294*t),Vector3(r,r*.811,.017),IRON if i%2 else VOID,"matte",b)
	_box(head-b.z*.168,Vector3(.246,.216,.034),OAK,"wood",b)
	var ax := b*Basis(X,-PI*.5)
	var front := head-b.z*.204
	_barrel(front,ax,.93,TEAL)
	for s: int in [-1,1]:
		var end := head+b*Vector3(s*.146,-.101,-.209)
		_rod(head+b*Vector3(s*.146,-.101,.167),end,.009,GOLD,"brass")
		_rod(end,end+b.y*.199,.008,GOLD,"brass")
		_rod(end+b.y*.177,end+b.y*.177+X*s*.033,.013,AMBER,"brass")
		_box(head+b*Vector3(.153*s,0,.192),Vector3(.024,.121,.018),GOLD,"brass",b)
	var dial := head+b*Vector3(.149,-.101,.112)
	_disk(dial,.053,.049,GOLD,"brass",b*Basis(Z,-PI*.5))
	_disk(dial+b.x*.029,.037,.012,RUTHENIUM,"brass",b*Basis(Z,-PI*.5))
	var camera := _finish()
	camera.set_meta("portrait_yaw",-23.)
	_item(head,head+b*Vector3(.576,.311,-.707),"伸缩皮腔相机","两条铜轨之间是深浅相间的皮腔。转到前面，镜片里有一条弯曲的青色亮边；转到背后，能看到方形的磨砂取景框。",camera)
	var view := head-b.z*.682
	_look("老相机的视线",view,target)

func _barrel(p: Vector3,b: Basis,s: float,tint: String) -> void:
	for j in range(5):
		var r := [.089,.082,.097,.089,.099]
		_disk(p+b.y*(.020+.036*j)*s,r[j]*s,.0371*s,[GOLD,IRON,tint,VOID,IRON][j],"brass",b)
	for j in 28:
		var a := TAU*j/28.
		var d := b.x*cos(a)+b.z*sin(a)
		_rod(p+(.075*b.y+.097*d)*s,p+(.104*b.y+.097*d)*s,.0021*s,RUTHENIUM,"brass")
	for j in 12:
		var a := TAU*j/12.
		var d := b.x*cos(a)+b.z*sin(a)
		_rod(p+(.154*b.y+.099*d)*s,p+(.174*b.y+.099*d)*s,.0024*s,CREAM,"matte")
	_disk(p+b.y*.185*s,.097*s,.011*s,AMBER,"brass",b)
	_disk(p+b.y*.193*s,.092*s,.009*s,VOID,"brass",b)
	_disk(p+b.y*.198*s,.078*s,.005*s,"1a4455","glaze",b)
	_disk(p+b.y*.201*s,.066*s,.004*s,VOID,"glaze",b)
	_arc(p+b.y*.205*s,b.x*.062*s,b.z*.061*s,.003*s,"7ac0da","glow",.227,1.816,18)
	_ball(p+b*Vector3(.017,.205,.025)*s,Vector3(.017,.004,.009)*s,"bbd4ed","glow",b)

# Two low, front-facing title plaques provide fair targets from a low
# over-shoulder camera without moving or substituting the artifacts.
func _negative_label(table:Vector3,z:float,caption:String)->Vector3:
	var stem:=Vector3(table.x+.564,table.y+.908,z)
	var face:=stem+Vector3(.020,.148,0.)
	_box(stem,Vector3(.063,.023,.23),RUTHENIUM,"brass")
	_box(stem+U*.08,Vector3(.021,.154,.102),RUTHENIUM,"brass")
	_box(face,Vector3(.038,.149,.281),IRON,"matte")
	_box(face+Vector3(.022,-.047,0.),Vector3(.008,.009,.246),AMBER,"brass")
	_sign(face+X*.021+U*.014,caption,.048,CREAM,X)
	return face+X*.028

func _negative_table(p: Vector3) -> void:
	var b := _basis(90.)
	_table(p,b,4.553,1.173,.897,RUTHENIUM)
	var top := p+U*.898
	var worktop := top+b*Vector3(.241,0,.084)
	_box(worktop+U*.041,Vector3(1.934,.08,.815),IRON,"brass",b)
	_start("Lightbox_neutral",worktop)
	_box(worktop+U*.088,Vector3(1.849,.012,.731),"c5dbe5","glow",b)
	for z in [-.354,.354]:_rod(worktop+b*Vector3(-.881,.095,z),worktop+b*Vector3(.881,.095,z),.0017,"d6e2e5","glow")
	var white:=_finish()
	_start("Lightbox_amber",worktop)
	_box(worktop+U*.088,Vector3(1.849,.012,.731),"bd7145","glow",b)
	for z in [-.354,.354]:_rod(worktop+b*Vector3(-.881,.095,z),worktop+b*Vector3(.881,.095,z),.0017,"ffb478","glow")
	var amber:=_finish()
	amber.hide()
	var switch_at:=worktop+b*Vector3(.784,.047,.435)
	_box(switch_at,Vector3(.195,.091,.134),NUT,"wood",b)
	_box(switch_at+b.z*.064,Vector3(.171,.077,.015),RUTHENIUM,"brass",b)
	_start("Contact_sheet_lever",switch_at,90.)
	_disk(switch_at+b.z*.088,.032,.022,AMBER,"brass",b*Basis(X,PI*.5))
	_rod(switch_at+b.z*.101,switch_at+b*Vector3(0,.068,.146),.011,GOLD,"brass")
	_ball(switch_at+b*Vector3(0,.068,.146),Vector3.ONE*.024,CREAM,"matte")
	var lever:=_finish()
	_action(switch_at+b*Vector3(0,.09,.154),"接触印样灯",
		"扳一下灯箱拨杆，光只从薄片背面变暖，馆里的灯位不变。青白时看光弧，琥珀色时看孔眼。",
		_print_lamp.bind(white,amber,lever),"拨灯",2.22)
	var roll := worktop+b*Vector3(.319,.095,.023)
	_start("Film_contact_sheet",roll,90)
	for i in 3:
		var row := roll+b.x*(-.813+.174*i)
		_box(row+U*.002,Vector3(.149,.004,.622),"7c522c","matte",b)
		for k in 5:
			var cell := row+b.z*(.120*k-.24)
			_box(cell+U*.004,Vector3(.112,.003,.104),"27394f","matte",b)
			var disc := cell+U*.006
			_arc(disc,b.x*.037,b.z*.037,.003,GOLD,"brass",.42*i,.42*i+1.83+.423*k,16)
			for j in 5:
				var dot := disc+b*Vector3(.019*sin(i+k+j*2.141),.002,.019*cos(.961*j+i*1.5))
				_disk(dot,.0028,.001,CREAM,"glow")
		for s: int in [-1,1]:
			for j in 24:
				_box(row+b*Vector3(.066*s,.004,.025*j-.29),Vector3(.009,.002,.013),CREAM,"glow",b)
	var strips := _finish()
	_item(roll-b.x*.642,roll+b*Vector3(-.702,.605,.277),"十五格试光片","从左往右，光弧的长度一直在变。每格里的五个小点，可以用来对照深浅。",strips,2.64)
	var loupe := worktop+b*Vector3(.473,.095,.034)
	_start("Inspecting_loupe",loupe,90)
	_vessel(loupe,[[0,.092],[.079,.083],[.122,.051],[.146,.051],[.146,.041],[.112,.041],[.072,.069],[0,.080],[0,.092]],VOID,"brass")
	_ring(loupe+U*.139,.051,.0044,AMBER)
	_disk(loupe+U*.130,.043,.008,"8fbfe8ac","glass")
	var magnifier := _finish()
	magnifier.set_meta("portrait_pitch",36.)
	var loupe_name:=_negative_label(p,loupe.z,"放大镜")
	_item(loupe_name,loupe+b*Vector3(.068,.333,.196),"底片放大镜","把放大镜转过来：宽的一端贴着底片，窄的一端留给眼睛。黑色镜筒可以挡住侧光。",magnifier,2.47,loupe+U*.081)
	var spool := top+b*Vector3(1.688,0,.152)
	_start("Spindle_and_cross",spool,90)
	for q in [spool,spool+b*Vector3(.13,.053,-.233)]:
		var base: Vector3 = q-U*(.053 if q!=spool else .0)
		_disk(base+U*.119,.077,.218,RUTHENIUM,"matte")
		for y in [.011,.218]:
			_disk(base+U*y,.098,.022,GOLD,"brass")
		_disk(base+U*.239,.032,.023,IRON,"brass")
		_disk(base+U*.251,.017,.003,VOID,"matte")
		_box(base+b*Vector3(0,.116,.077),Vector3(.081,.076,.002),CREAM,"matte",b)
		_box(base+b*Vector3(0,.106,.079),Vector3(.058,.011,.002),SLATE,"matte",b)
	var reels := _finish()
	var spool_name:=_negative_label(p,spool.z,"卷轴")
	_item(spool_name,spool+b*Vector3(.361,.298,.324),"一对卷轴","从上面看，能看到黄铜圆片中间的卷轴。两头的圆片夹住底片，让它不容易散开。",reels,2.66,spool+U*.112)
	_carton(top-b.x*1.445,b,.763,.246,.517,SLATE)
	_carton(top-b.x*1.471+U*.248,b,.619,.217,.418,IRON)
	for i in 2:
		var strand := p+b*Vector3(.111,1.738+.538*i,-.536)
		_rod(strand-b.x*2.14,strand+b.x*2.14,.005,GOLD,"brass")
		for j in 5:
			var sheet := strand+b*Vector3((j-2)*.746,-.208,0)
			_box(sheet,Vector3(.527,.374,.012),OYSTER,"matte",b)
			_box(sheet+b.z*.008,Vector3(.454,.311,.012),[NIGHT,TEAL,IRON][(j+i)%3],"matte",b)
			_box(sheet+b*Vector3(.0,.193,.01),Vector3(.047,.071,.031),OAK,"wood",b)
			var disc := sheet+b.z*.020
			_arc(disc,b.x*.104,U*.104,.006,GOLD,"brass",j*.36,j*.36+2.065+i*2.383,27)
			for k in 9:
				var a := k*.68+j*.33
				var q := disc+b*Vector3(.176*cos(a),.091*sin(a*1.2),.017)
				_prim("d",q,Vector3.ONE*.013,AMBER,"glow")
	_sign(p+b*Vector3(0,2.818,-.733),"黑白底片",.123,SIGNAGE.GOLD,b.z,U,1.44)

func _optics_bench(p: Vector3) -> void:
	var b := _basis(-49.)
	_table(p,b,3.922,1.143,.924,"424056",.046)
	var top := p+U*.926
	_box(top+U*.006,Vector3(3.702,.011,.973),"69778b","matte",b)
	top+=U*.012
	var set_1 := top+b*Vector3(-1.161,0,.143)
	_start("Three_focal_barrels",set_1,-49.)
	for j in 3:
		var q := set_1+b.x*(j-1)*.294
		_barrel(q,b,.822+j*.193,[TEAL,IRON,"695144"][j])
		_soft(q,.342,.346,"8f")
	var lenses := _finish()
	_item(set_1+U*.123,set_1+b*Vector3(.142,.43,.710),"并排的三枚镜头","从斜上方能看清每一只压圈。拍同样大小的脸时，换用更长的焦距并退后，鼻尖与耳朵之间的远近差会变小。",lenses)
	var board := top+b*Vector3(.042,.004,-.092)
	_start("Exposure_card",board,-49.)
	_box(board+U*.007,Vector3(.893,.015,.584),VOID,"matte",b)
	var ink := ["cad5ee","b2b7cf","7c819c","353456","782134","a84348","932736","e88272","f1ac83","f1d1a1","693b52","825f7e","644e72","313052","20273a","f4eff0","bfc0bb","969394","5e6366","222633"]
	for i in 20:
		_box(board+b*Vector3((i%5-2)*.172,.017,(floori(i/5.)-1.5)*.137),Vector3(.150,.005,.118),ink[i],"matte",b)
	var colorcard := _finish()
	_item(board+U*.038,board+b*Vector3(.118,.832,.409),"银发、红瞳与深蓝","这张配色卡从发丝的银白排到夜幕的深蓝，最后一排只看明暗。试着把补光降下一格，检查浅色之间是否还留着层次。",colorcard)
	var frame := top+b*Vector3(1.148,.003,.012)
	_start("Composition_frames",frame,-49.)
	for i in 3:
		var center := frame+b*Vector3((-1+i)*.351,.229,0)
		var width: float = [.306,.199,.203][i]
		var h: float = [.172,.326,.203][i]
		for s: int in [-1,1]:
			_box(center+b.x*width*.5*s,Vector3(.014,h,.031),GOLD,"brass",b)
			_box(center+U*h*.5*s,Vector3(width+.015,.014,.031),GOLD,"brass",b)
		_rod(center-U*h*.5,center-U*.215,.011,RUTHENIUM,"brass")
		_disk(center-U*.218,.083,.023,RUTHENIUM,"brass")
	var frames := _finish()
	_item(frame+U*.228,frame+b*Vector3(.317,.421,.882),"横幅、竖幅、方幅","把远处的月牙放在小框里，看看裁到肩、裁到腰和保留全身有什么不同。要拍一张照片，可在角色鉴赏中打开摄影设置。",frames)
	# No screen UI is reproduced here. The integrated photography panel owns
	# its shortcuts, settings and resolution; labels above the bench stay valid.
	_sign(p+b*Vector3(0,1.758,-.652),"取景练习",.136,SIGNAGE.GOLD,b.z,U,1.45)
	_box(p+b*Vector3(0,1.75,-.684),Vector3(3.08,.484,.044),IRON,"matte",b)
	for s: int in [-1,1]:
		_rod(p+b*Vector3(1.431*s,.901,-.504),p+b*Vector3(1.431*s,1.769,-.692),.018,GOLD,"brass")

func _studio_trunks(p: Vector3) -> void:
	var b := _basis(-134.)
	_soft(p,3.91,1.922,"82",b)
	for j in 3:
		var q := p+b*Vector3(.0,.302+j*.475,0)
		var w := 2.121 if j<2 else 1.461
		_box(q,Vector3(w,.465,.813),[IRON,VOID,TEAL][j],"matte",b)
		for s: int in [-1,1]:
			_box(q+U*.21*s,Vector3(w+.012,.041,.829),RUTHENIUM,"brass",b)
			_box(q+b.x*s*(w*.5-.011),Vector3(.034,.401,.831),SLATE,"brass",b)
			_box(q+b*Vector3(s*w*.362,.067,.425),Vector3(.108,.172,.032),GOLD,"brass",b)
			_box(q+b*Vector3(s*w*.362,.068,.444),Vector3(.068,.106,.018),IRON,"brass",b)
			_rod(q+b*Vector3(.166*s,0,.426),q+b*Vector3(.166*s,0,.501),.023,GOLD,"brass")
		_rod(q+b*Vector3(.166,0,.501),q+b*Vector3(-.166,0,.501),.027,VOID,"matte")
	for s: int in [-1,1]:
		for t: int in [-1,1]:
			_disk(p+b*Vector3(s*.916,.043,t*.317),.052,.086,VOID,"matte")
	_solid(p+U*.751,Vector3(2.161,1.51,1.026),-134.)
	var meter := p+b*Vector3(-.276,1.49,.072)
	_start("Light_meter",meter,-134.)
	_box(meter+U*.061,Vector3(.158,.121,.248),IRON,"brass",b)
	_box(meter+b*Vector3(0,.124,.046),Vector3(.129,.011,.111),GOLD,"brass",b)
	_disk(meter+b*Vector3(0,.132,.046),.049,.009,CREAM,"matte")
	_rod(meter+b*Vector3(.0,.139,.061),meter+b*Vector3(-.023,.139,.013),.002,ORANGE)
	_ball(meter+b*Vector3(0,.116,-.081),Vector3(.108,.116,.105),"ddeafa","glaze")
	_arc(meter+b*Vector3(.121,.022,.192),b.x*.113,b.z*.084,.005,NIGHT,"matte",-2.431,3.612,24)
	var handheld := _finish()
	_item(meter+U*.091,meter+b*Vector3(.136,.352,.204),"手持测光表","白色半球测量落到人物身上的光。可以转过表身看刻度。",handheld)

# 04 · Rose arbour and angled espalier; the arch sits between the two beds,
# aligned to the view from the vacant seat. It screens the roof edge of 06.
func _rose_wall(p: Vector3,yaw: float) -> void:
	var b := _basis(yaw)
	var spring := p+U*1.876
	var r := 1.824
	var trellis := "a99a69"
	var moss := ["537a53","3b6957","688f58","7b9d60","385947","567f5d","85a770"]
	for z in [-.14,.14]:
		for s: int in [-1,1]:
			var q := p+b*Vector3(r*s,0,z)
			_rod(q,q+U*1.885,.037,TEAL,"brass")
			_rod(q+U*1.69,q+U*1.90,.045,GOLD,"brass")
			_rod(q+U*.478,q+U*.533,.046,GOLD,"brass")
		_arc(spring+b.z*z,b.x*r,U*1.018,.042,TEAL,"brass",0.,PI,38)
		_arc(spring+b.z*z,b.x*(r-.108),U*.931,.014,GOLD,"brass",0.,PI,38)
	for j in 17:
		var x := r*(float(j)/8-1)
		var t := acos(clampf(x/r,-1.,1.))
		var q := spring+b.x*x+U*1.013*sin(t)
		_rod(q-b.z*.149,q+b.z*.148,.018,GOLD,"brass")
		var stem := p+b*Vector3(x,.048,.107)
		var peak := 1.463+.076*sin(j*.955)+.372*pow(x/r,4.0)
		_rod(stem,stem+U*peak,.011,trellis,"wood")
		_rod(stem,stem+b*Vector3(clampf(x+.88,-r,r)-x,.937,-.029),.012,trellis,"wood")
		_rod(stem,stem+b*Vector3(clampf(x-.88,-r,r)-x,.937,-.015),.012,trellis,"wood")
		for k in 13:
			var q0 := stem+U*(.153+peak*k/12.)+b.z*(.048*sin(.911*(j+k)))
			var half := k%2*2.-1.
			for off in [-1,1]:
				var v := b*Vector3((.183+.07*sin(j*1.98+k))*half,.186*cos(j*.711+k*.765)+.076,-.206*off)
				_foliage(q0,q0+v,.184,moss[(k+2*j+off+1)%7],.73*half)
	for y in [.218,.622,1.076]:
		_rod(p+b*Vector3(-r,y,.118),p+b*Vector3(r,y,.118),.0175,trellis,"wood")
	# Side vines and pale blossoms. The asymmetry echoes the taller of the
	# two existing lavender beds without obscuring the view of the harbour.
	for side: int in [-1,1]:
		var a := p+b.x*r*side
		for j in 31:
			var t := PI*j/52.
			var q := a+U*(j*.093) if j<20 else spring+b.x*r*side*cos(t-1.17)+U*1.021*sin(t-1.17)
			var zig := 1.611*j
			var end := q+b*Vector3(.14*cos(zig),.156,-.16*sin(zig))
			_rod(q,end,.013,"675937","wood")
			for k in 6:
				var u := 1.94*k+j
				var tip := end+b*Vector3(.228*cos(u),.217*sin(u),-.109+.076*cos(u*1.52))
				_foliage(end,tip,.155,moss[(j+2*k)%7],.51*sin(zig))
			if j in [7,9,13,19,22,26,28,30]:
				_garden_rose(end-b.z*.133,b,.64+.27*cos(j*.919),j+side)
	for j in 47:
		var t := PI*j/46.
		var q := spring+b.x*r*cos(t)+U*1.014*sin(t)
		var stem := q+b*Vector3(.08*cos(j*.97),.11*sin(j*.608),-.137)
		_rod(q,stem,.014,"63573a")
		for k in 7:
			var u := 1.883*k+j
			var end := stem+b*Vector3(.231*cos(u),.184*sin(u),-.106+.131*cos(u*1.859))
			_foliage(stem,end,.163,moss[(4*k+j)%7],.69*sin(u))
		if j%4==1:_garden_rose(stem-b.z*.119,b,.74+.211*sin(j*.665),j)
		if j in [3,6,12,18,25,29,41]:
			var v := .336+.226*sin(j*3.683)
			_rod(stem,stem-U*v,.005,GARDEN)
			for k in 6:
				var leaf := stem-U*v*k*.169
				_foliage(leaf,leaf+b*Vector3(.106*(k%2*2-1),-.119,-.086),.123,moss[(j+k)%7],.38498)
	_solid(p+U*.815,Vector3(3.747,1.621,.332),yaw)
	_item(p+b*Vector3(1.587,1.482,-.265),p+b*Vector3(.771,1.613,-2.029),"蔷薇花架","蔷薇沿着两重弧形铁架向上攀。坐在桌子对面，花架刚好把远处的海和茶桌框在一起。",null,2.56)

func _garden_rose(p: Vector3,b: Basis,s: float,k: int) -> void:
	var tones := ["e1a59a","f0cfac","e1aa93","ddb1ab","efd9bd"]
	var c: Color = Color(tones[posmod(k,5)])
	for j in 12:
		var a := 2.401*j
		var phi := b*Basis(Z,a)
		var r := .082*(1-.059*j)*s
		var at := p+phi*Vector3(r,0,-.010*j*s)
		var tint := c.lightened(.235*(1-j/12.)).darkened(.026*j).to_html(false)
		_prim("l",at,Vector3(.132,.091,.054)*(s*(1-j*.044)),tint,"matte",phi*Basis(U,.52))
	_prim("l",p-b.z*.132*s,Vector3.ONE*.055*s,"d6ac60","matte")

# 05 · The west wall is read from just above desk height. Tobacco-coloured
# panels keep the bright doorway from swallowing the pen and the pale hair.
func _warm_lining() -> void:
	var wall := Vector3(-8.367,0,0)
	var b := _basis(90.)
	_wainscot(wall,b,15.67,17)
	_wainscot(Vector3(-5.661,0,7.878),_basis(180.),5.436,6)
	_wainscot(Vector3(5.661,0,7.878),_basis(180.),5.436,6)
	_wainscot(Vector3(.637,0,-7.882),Basis.IDENTITY,15.136,17)
	# A luminous paper sleeve, not another opening in the cliff-facing wall.
	# There is a sea-coloured fan pressed into the lower part of each panel.
	for j in 3:
		var hinge := Vector3(-8.289,1.024,(j-1)*1.321-.682)
		_box(hinge+U*1.213,Vector3(.149,2.472,1.362),NUT,"wood")
		_box(hinge+U*1.213+X*.079,Vector3(.023,2.317,1.214),"e4cca0","glow")
		for k in 5:
			_box(hinge+Vector3(.106,.285+k*.471,0),Vector3(.021,.019,1.231),WOOD,"wood")
		for s: int in [-1,1]:
			_box(hinge+Vector3(.109,1.213,s*.219),Vector3(.018,2.31,.013),OAK,"wood")
			var shell := hinge+Vector3(.119,.115,s*.273)
			for k in 3:
				_arc(shell,Z*(.148+.04*k),U*(.148+.04*k),.004,TEAL,"matte",.0,PI,19)
	_box(Vector3(-8.18,.982,-.681),Vector3(.317,.083,4.168),OAK,"wood")
	_box(Vector3(-8.212,3.518,-.681),Vector3(.21,.107,4.16),WOOD,"wood")
	_wall_lamp(Vector3(-8.289,2.164,2.376),b)
	_wall_lamp(Vector3(-8.289,2.164,-3.787),b)
	_wall_lamp(Vector3(-3.342,2.314,7.823),_basis(180.))
	# A door-side low bench holds a pressed leaf and two related herb drawings.
	var chest := Vector3(-5.679,0,7.216)
	_soft(chest,4.26,1.66,"6d")
	_box(chest+U*.226,Vector3(3.144,.353,.684),NUT,"wood")
	_box(chest+U*.429,Vector3(3.236,.064,.731),OAK,"wood")
	_pad(chest+U*.506,Vector3(1.858,.119,.676),Basis.IDENTITY,"bac0a8","7b8f78")
	_solid(chest+U*.282,Vector3(3.248,.562,.738))
	_stack(chest+Vector3(1.299,.467,.04),_basis(171.),4,1.262)
	_plant_pot(chest+Vector3(-1.246,.463,.115),.172,"9f6444",3,7,true)
	for j in 3:
		var frame := Vector3(-5.736+(j-1)*1.104,2.248,7.824)
		_press_frame(frame,_basis(180.),j)
	for k in 9:
		var panel := Vector3(-8.231,2.111,-4.88-.292*k)
		_box(panel,Vector3(.042,2.255,.24),"c9b490" if k%2 else "bd9e73","wood")
		for s: int in [-1,1]:
			_rod(panel+Vector3(.026,1.076*s,0),panel+Vector3(.13,1.076*s,0),.025,GOLD,"brass")
	_box(Vector3(-7.991,1.108,-5.992),Vector3(.494,.079,2.977),WOOD,"wood")
	for i in 3:
		var pot := Vector3(-7.865,1.149,-5.292-.606*i)
		_plant_pot(pot,.109+.015*i,"a06c4c",i,6)
	_solid(Vector3(-8.17,1.35,-5.982),Vector3(.632,2.74,3.12))
	_light(Vector3(-7.367,1.894,-.68),5.260,.55,"f4c486")

func _wainscot(p:Vector3,b:Basis,w:float,count:int)->void:
	_box(p+U*.572,Vector3(w,1.102,.079),"735039","wood",b)
	for j in count:
		var pos:=p+b.x*((float(j)+.50)/count-.5)*w
		_box(pos+b*Vector3(0,.558,.044),Vector3(w/count-.062,.807,.022),"aa7d59","wood",b)
		_box(pos+b*Vector3(0,.558,.058),Vector3(w/count-.136,.726,.012),"976343","wood",b)
	for y in [.075,.982,1.096]:
		_box(p+b*Vector3(0,y,.072),Vector3(w,.056,.112),NUT,"wood",b)
		_box(p+b*Vector3(0,y+.021,.131),Vector3(w,.006,.012),GOLD,"brass",b)
	_box(p+b*Vector3(0,3.783,.054),Vector3(w,.159,.106),WOOD,"wood",b)
	_box(p+b*Vector3(0,3.712,.093),Vector3(w,.026,.083),GOLD,"brass",b)

func _wall_lamp(p:Vector3,b:Basis)->void:
	_disk(p,.169,.082,GOLD,"brass",b*Basis(X,.50*PI))
	var hook:=p+b*Vector3(.0,.127,.311)
	_rod(p,p+b.z*.29,.022,NUT,"wood")
	_rod(p+b.z*.29,hook+U*.198,.017,GOLD,"brass")
	var c:=hook+U*.178
	_prim("t",c,Vector3(.404,.362,.404),LIGHT,"glow",b)
	for side: int in [-1,1]:
		_ring(c+U*.181*side,.202 if side<0 else .131,.009,GOLD,"brass",26)
	_light(c+b.z*.08,2.69,.51,"ffb565")

func _press_frame(p:Vector3,b:Basis,j:int)->void:
	_box(p,Vector3(.936,1.413,.069),NUT,"wood",b)
	_box(p+b.z*.037,Vector3(.873,1.342,.018),CREAM,"matte",b)
	_box(p+b.z*.051,Vector3(.732,1.185,.013),"d6c398","matte",b)
	_box(p+b.z*.061,Vector3(.702,1.156,.011),["e6d8b9","dbcbae","e6d8bc"][j],"matte",b)
	var t := p+b*Vector3(-.016,-.413,.076)
	var hue:String = ["6c8654","41705e","7b8452"][j]
	for k in 3:
		var apex := t+b*Vector3((k-1)*.184,.80-.139*absf(k-1),0)
		var shade := Color(hue).lightened(.057*k).to_html(false)
		_rod(t,apex,.004,shade)
		for n in 4:
			for s: int in [-1,1]:
				var start:=t.lerp(apex,.23+n*.172)
				var end:=start+b*Vector3(.109*s,.112,.0)
				_arc((end+start)*.5,(end-start)*.5,(end-start).cross(b.z)*.159,.006,shade,"matte",.0,TAU,15)
				_rod(start,end,.003,shade)
		if j==1:
			for n in 5:
				var a := b.x*cos(1.257*n)+U*sin(1.257*n)
				_arc(apex+a*.035,a*.038,b.z.cross(a)*.021,.009,"6d97b1","matte",.0,TAU,12)
			_prim("l",apex,Vector3(.031,.031,.011),"c7a158","matte")
		elif j==2:
			for n in 7:
				var a := apex+U*(.02*n-.064)+b.x*(.019*(n%2*2-1))
				_prim("d",a,Vector3(.041,.054,.008),"8873a3","matte")
	_box(p+b*Vector3(.0,-.472,.073),Vector3(.249,.009,.003),hue,"matte",b)
	if j==1:
		_item(p+b.z*.091,p+b*Vector3(.177,.071,3.096),"三张压花标本","窄长的是薰衣草，五瓣的是勿忘我。旁边的叶片成对生长，正是茶签上的薄荷。",null,2.96)

func _pad(p:Vector3,size:Vector3,b:Basis,tint:String,piping:String)->void:
	# A piped, rounded-corner cushion: superellipse sections and a sewn welt.
	var rows := []
	var cols := []
	for j in 13:
		var a := lerpf(-1.566,1.566,float(j)/12.)
		var h := signf(sin(a))*pow(absf(sin(a)),.584)
		var span := pow(absf(cos(a)),.432)
		if j in [0,12]:span=.004
		var row := []
		var colors := []
		for i in 33:
			var t := TAU*i/32.
			var u := signf(cos(t))*pow(absf(cos(t)),.43)
			var v := signf(sin(t))*pow(absf(sin(t)),.43)
			var pinched := 1.-.032*cos(4*t)*pow(absf(sin(a)),.73)
			var q := p+b*(Vector3(u*span,h*pinched,v*span)*size*.50)
			row.append(q)
			colors.append(Color(tint).darkened(.046*absf(cos(a))+.119*(1.-h)))
			if j==6 and i>0:_rod(row[i-1],q,.0036,piping,"matte")
		rows.append(row)
		cols.append(colors)
	_skin("Stitched_padding",rows,cols,"matte")

# 02 · A working counter. Its register and seal are paired with the orange
# index tabs on the drawer, a continuous trail from the desk to the file.
func _archive_datum(p:Vector3,art:Node3D)->void:
	if not is_instance_valid(art):return
	var head := -INF
	var foot := INF
	for node: MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
		var local_xf:=art.global_transform.affine_inverse()*node.global_transform
		var aabb:=local_xf*node.get_aabb()
		head=maxf(head,aabb.end.y)
		foot=minf(foot,aabb.position.y)
	if not is_finite(head) or head<=foot:return
	var q:=p+Vector3(.052,foot,.83)
	var b:=_basis(-90.)
	var height:=head-foot
	_disk(q+U*.017,.086,.034,INK,"brass")
	_box(q+U*.882,Vector3(.036,1.756,.018),GOLD,"brass",b)
	for i in 35:
		var w:=.099 if i%10==0 else (.065 if i%2==0 else .035)
		var c:=INK if i%2 else GOLD
		_box(q+b*Vector3(.008+w*.5,i*.05,.004),Vector3(w,.004,.004),c,"brass",b)
		if i%10==0 and i>0:
			_box(q+b*Vector3(.165,i*.05,.003),Vector3(.107,.056,.009),INK,"matte",b)
			_sign(q+b*Vector3(.165,i*.05,.012),"%d"%int(i*5),.038,CREAM,WEST)
	_box(q+b*Vector3(-.052,height,0),Vector3(.178,.019,.055),ORANGE,"glaze",b)
	_box(q+b*Vector3(.241,height,.003),Vector3(.406,.111,.042),INK,"brass",b)
	_sign(q+b*Vector3(.238,height,.027),"%.1f  cm"%(height*100.),.052,BONE,WEST)
	_item(q+U*1.232,q+b*Vector3(-.43,1.446,2.207),"发梢与刻度","从靴底量到最高的发梢，这尊雕塑约高 %.1f 厘米。"%(height*100.),null,2.26,p+Vector3(0,1.161,.411))
	_look("与刻度并肩",p+Vector3(-2.65,1.357,.271),p+Vector3(0,.91,.179))

func _reception_desk(p:Vector3,yaw:float)->void:
	var b:=_basis(yaw)
	var half:=1.154
	_soft(p,4.73,1.915,"88",b)
	for row in [[.067,.134,.438,INK,"matte"],[.514,.785,.443,"436574","matte"],[.905,.029,.462,GOLD,"brass"],[.956,.081,.526,CREAM,"glaze"]]:
		var section:=p+U*float(row[0])
		_box(section,Vector3(half*2,float(row[1]),float(row[2])*2),row[3],row[4],b)
		for s: int in [-1,1]:
			_disk(section+b.x*half*s,row[2],row[1],row[3],row[4])
	for k in 31:
		var x:=half*(k/15.-1.)
		_box(p+b*Vector3(x,.506,.451),Vector3(.028,.712,.027),"527583","matte",b)
	for s: int in [-1,1]:
		for k in 15:
			var a:=PI*(k+.5)/15.
			var q:=p+b*Vector3((half+.451*sin(a))*s,.506,.451*cos(a))
			_rod(q-U*.366,q+U*.366,.011,"739095","brass")
	_box(p+b*Vector3(0,.545,.476),Vector3(1.066,.328,.057),INK,"matte",b)
	_box(p+b*Vector3(0,.545,.509),Vector3(1.019,.294,.024),GOLD,"brass",b)
	_box(p+b*Vector3(0,.545,.523),Vector3(.993,.269,.009),INK,"matte",b)
	_sign(p+b*Vector3(0,.545,.533),"登记处",.105,SIGNAGE.LIGHT,b.z,U,.71)
	_solid(p+U*.503,Vector3(3.301,1.006,1.039),yaw)
	var upper:=p+U*.997
	var mat:=upper+b*Vector3(.063,.004,.113)
	_box(mat,Vector3(.883,.006,.621),"325260","matte",b)
	var ledger:=mat+b*Vector3(-.09,.008,.019)
	var register:=_open_register(ledger,b)
	_host.item(_room,_point(ledger+U*.159+b.z*.19),"打孔登记册","右页记录\n早班：未登记\n晚班：未登记",{"radius":2.26})
	var book_entry:Dictionary=_host.items.back()
	_look("读登记册",ledger+b*Vector3(-.034,.630,.656),ledger+b*Vector3(.055,.043,.030),35.)
	_archive_press(upper+b*Vector3(.487,0.003,.095),b,yaw,register,book_entry)
	var stamp:=upper+b*Vector3(.935,.001,-.106)
	_start("Archive_seal",stamp,yaw)
	_box(stamp+U*.025,Vector3(.134,.05,.101),NUT,"wood",b)
	_box(stamp+U*.028,Vector3(.144,.016,.109),GOLD,"brass",b)
	_disk(stamp+U*.058,.045,.021,GOLD,"brass")
	_vessel(stamp+U*.068,[[0,.032],[.017,.032],[.043,.023],[.067,.029],[.086,.042],[.107,.041],[.121,.028],[.124,0]],"7f4729","wood",b,22)
	var inkpad:=stamp-b.x*.184
	_box(inkpad+U*.016,Vector3(.155,.032,.116),IRON,"brass",b)
	_box(inkpad+U*.034,Vector3(.141,.008,.096),"a94737","matte",b)
	_box(inkpad-b.z*.131+U*.009,Vector3(.162,.017,.121),GOLD,"brass",b)
	var seal:=_finish()
	seal.set_meta("portrait_pitch",28.)
	seal.set_meta("portrait_yaw",133.)
	_item(stamp-b.x*.072+U*.08,stamp+b*Vector3(.193,.25,.316),"红色印台","木柄中间收窄，方便握住。把印台转过来，还能看到盒盖上的铜箍。",seal,2.18)
	var files:=upper+b*Vector3(-.838,0,-.035)
	var sliding_card:Node3D
	for j in 4:
		var tray:=files+U*(.098*j)
		if j==3:_start("Transit_card_slide",tray,yaw)
		_box(tray+U*.011,Vector3(.514,.022,.619),INK,"brass",b)
		_box(tray+b*Vector3(0,.058,-.279),Vector3(.501,.083,.044),RUTHENIUM,"brass",b)
		for s: int in [-1,1]:
			_box(tray+b*Vector3(.249*s,.058,-.037),Vector3(.018,.084,.545),SLATE,"brass",b)
		for i in 3:
			var slip:=tray+b*Vector3(-.013*i,.027+i*.010,.042+.013*i)
			_box(slip,Vector3(.402,.010,.498),CREAM if i<2 else "cbaf85","matte",b)
			_box(slip+b*Vector3((i-1)*.114,.001,.251),Vector3(.081,.008,.062),[ORANGE,TEAL,AMBER][i],"matte",b)
		if j==3:
			for i in 4:
				_box(tray+b*Vector3(.005,.065,-.174+.047*i),Vector3(.293-.025*i,.0016,.0017),TEAL,"matte",b)
			_ring(tray+b*Vector3(.129,.068,.187),.030,.0024,"b25943","matte",18)
			_rod(tray+b*Vector3(-.062,.035,.320),tray+b*Vector3(.062,.035,.320),.009,GOLD,"brass")
			sliding_card=_finish()
	var grasp:=files+b*Vector3(.0,.322,.358)
	_action(grasp,"待归档的外勤卡","把托盘拉出来，就能看见待登记和已登记的卡片。",
		_cycle_card.bind(sliding_card,sliding_card.position,b.z),"拉出／收回",2.16)
	var bell:=upper+b*Vector3(1.367,0,.068)
	_disk(bell+U*.018,.092,.036,INK,"brass")
	_ball(bell+U*.069,Vector3(.16,.104,.16),GOLD,"brass")
	_disk(bell+U*.123,.016,.019,INK,"brass")
	_disk(bell+U*.139,.028,.014,AMBER,"brass")
	_box(bell+b*Vector3(0,.069,.079),Vector3(.092,.011,.013),NUT,"matte",b)
	for j in 2:
		var pos:=p+b*Vector3((j-.5)*1.747,2.661,-.016)
		_pendant(pos,4.964,.795)
	_light(p+U*2.329,3.68,.61,"ffe1a8")
	_look("柜台一角",p+b*Vector3(1.35,1.621,1.389),p+b*Vector3(.16,1.164,.035))
	if ResourceLoader.exists("res://assets/character/isla_offer_archive.glb","PackedScene"):
		var counter_side:=p+b*Vector3(-.070,0.,-.920)
		var receiving:=_statue("isla_offer_archive",counter_side,yaw+180.0,"柜台前递来的资料",
			"封套从柜台边递过来。顺着右侧的色签看，桌上那叠是和它配套的登记卡。")
		if is_instance_valid(receiving):
			_look("档案伸过台沿",p+b*Vector3(.359,1.507,1.419),counter_side+Vector3.UP*1.203+b.z*.142,35.)

func _register_line(p:Vector3,b:Basis,line:String,ink:=INK,span:=.030)->Label3D:
	var label:=Label3D.new()
	label.position=p
	label.basis=Basis.looking_at(-U,-b.z)
	label.text=line
	if _font: label.font=_font
	label.font_size=64
	label.pixel_size=span/64.
	label.outline_size=0
	label.shaded=false
	label.modulate=Color(ink)
	label.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bucket.add_child(label)
	return label

func _open_register(p:Vector3,b:Basis)->Array[Label3D]:
	_box(p+U*.005,Vector3(.629,.011,.462),NUT,"wood",b)
	var logs:Array[Label3D]=[]
	for side:int in [-1,1]:
		var paper:=p+b.x*side*.153
		_box(paper+U*.022,Vector3(.281,.033,.416),OYSTER,"matte",b)
		var rows:=[]
		var shades:=[]
		for z in [-.208,.208]:
			var row:=[]
			var colors:=[]
			for i in 13:
				var t:=i/12.
				row.append(p+b*Vector3((.016+.278*t)*side,.041+.015*exp(-9.*t)+.014*pow(t,9.),z))
				colors.append(Color(CREAM).darkened(.07*exp(-9.*t)))
			rows.append(row)
			shades.append(colors)
		_skin("Register_page",rows,shades,"matte")
		var captions:=["外勤登记","蓝签：早班","橙签：晚班","打孔后归档"] if side<0 else ["本页记录","早班　未登记","晚班　未登记","第一终端服务部"]
		for k in captions.size():
			var pos:=paper+b*Vector3(0,.057,-.134+.079*k)
			var line:=_register_line(pos,b,captions[k],INK if k==0 else "3e5860",.033 if k==0 else .025)
			if side>0 and k in [1,2]:logs.append(line)
			if k in [1,2]:
				_box(pos+U*.001+b.z*.030,Vector3(.212,.0010,.0013),"a39b83","matte",b)
	_arc(p+b*Vector3(-.102,.057,.135),b.x*.045,b.z*.036,.0025,"aa412d","matte",.21,TAU,26)
	for i in 6:
		_arc(p+b*Vector3(0,.041,.060*(i-2.5)),b.x*.029,U*.031,.0033,GOLD,"brass",.0,TAU,17)
	return logs

func _physical_holed_card(p:Vector3,b:Basis,tint:String,z_hole:float)->void:
	# Two true open annuli tile the card, plus extension strips that place
	# their row closer to one end. They are not painted dark circles.
	var radius:=.014
	var cell:=Vector2(.065,.049)
	for side:int in [-1,1]:
		var c:=p+b*Vector3(.065*side,.002,z_hole)
		var rings:=[[],[]]
		var shades:=[[],[]]
		var angle:=atan2(cell.y,cell.x)
		var points:Array[float]=[]
		for i in 32: points.append(TAU*i/32.)
		for q:float in [angle,PI-angle,PI+angle,TAU-angle]:points.append(q)
		points.sort()
		points.append(TAU)
		for phase:float in points:
			var direction:=Vector2(cos(phase),sin(phase))
			var edge:=minf(cell.x/maxf(absf(direction.x),.00001),cell.y/maxf(absf(direction.y),.00001))
			for row:int in [0,1]:
				var f:=direction*(radius if row==0 else edge)
				rings[row].append(c+b*Vector3(f.x,0.,f.y))
				shades[row].append(Color(tint))
		_skin("Actual_paper_hole_left" if side<0 else "Actual_paper_hole_right",rings,shades,"matte")
	var inset_lo:=-.099
	var inset_hi:=.099
	for axis:Vector2 in [Vector2(inset_lo,z_hole-cell.y),Vector2(z_hole+cell.y,inset_hi)]:
		if axis.y>axis.x:
			_box(p+b*Vector3(0,0.,(axis.y+axis.x)*.50),Vector3(.260,.004,axis.y-axis.x),tint,"matte",b)

func _archive_press(q:Vector3,b:Basis,yaw:float,logs:Array[Label3D],book_entry:Dictionary)->void:
	_box(q+U*.011,Vector3(.431,.022,.365),NUT,"wood",b)
	_box(q+b*Vector3(0,.023,.032),Vector3(.298,.006,.286),INK,"brass",b)
	_box(q+b*Vector3(0,.082,-.130),Vector3(.322,.137,.060),IRON,"brass",b)
	for side:int in [-1,1]:
		_disk(q+b*Vector3(.065*side,.030,.009),.019,.014,"141f29","matte")
		_rod(q+b*Vector3(.065*side,.094,-.072),q+b*Vector3(.065*side,.094,.012),.019,AMBER,"brass")
	var lever_origin:=q+b*Vector3(0,.174,-.119)
	_start("Archive_press_lever",lever_origin,yaw)
	for side:int in [-1,1]:
		_rod(lever_origin+b.x*.104*side,lever_origin+b*Vector3(.104*side,.012,.225),.016,GOLD,"brass")
	_rod(lever_origin+b*Vector3(-.116,.012,.225),lever_origin+b*Vector3(.116,.012,.225),.024,NUT,"wood")
	var lever:=_finish()
	var stock:Array[Node3D]=[]
	for j:int in [0,1]:
		var card:=q+b*Vector3(0,.032,.082)
		for is_open:bool in [false,true]:
			var label:="Archive_card_%d_%s"%[j,"punched" if is_open else "blank"]
			_start(label,card,yaw)
			var tint:="bbd0d6" if j==0 else "e6c199"
			if is_open:_physical_holed_card(card,b,tint,-.030 if j==0 else .034)
			else:_box(card,Vector3(.260,.004,.198),tint,"matte",b)
			_box(card+b*Vector3(0,.0035,.075),Vector3(.245,.0016,.019),TEAL if j==0 else ORANGE,"matte",b)
			var item:=_finish()
			item.visible=stock.is_empty()
			stock.append(item)
	var data:={"phase":0,"edition":0,"recorded":[false,false],"stock":stock,"logs":logs,"book_entry":book_entry,"lever":lever}
	_host.item(_room,_point(q+b*Vector3(.035,.174,.262)),"外勤卡打孔机","蓝签早班，橙签晚班。先送卡，再压柄，最后取出。两种卡的孔位不同，右页会留下相应记录。",
		{"feature_action":_cycle_archive_press.bind(data),"feature_label":"送卡／压柄／取卡","radius":2.22})

func _cycle_archive_press(data:Dictionary)->String:
	var step:int=data.phase
	var edition:int=data.edition
	var stock:Array=data.stock
	var logs:Array=data.logs
	var shift:=["早班","晚班"]
	if step==0:
		for j:int in range(stock.size()):stock[j].visible=j==edition*2
		_moving(stock[edition*2],^"position",stock[edition*2].get_meta("press_home",stock[edition*2].position),0.)
		stock[edition*2].set_meta("press_home",stock[edition*2].position)
		var from:Vector3=stock[edition*2].position
		var axis:Vector3=stock[edition*2].basis.z
		stock[edition*2].position=from+axis*.052
		_moving(stock[edition*2],^"position",from,.27)
		data.phase=1
		return "%s卡已送入。再按 Q 压柄。"%shift[edition]
	if step==1:
		var lever:Node3D=data.lever
		if lever.has_meta("_mechanical_tween"):
			var old:Tween=lever.get_meta("_mechanical_tween")
			if old.is_valid():old.kill()
		var t:=lever.create_tween().set_trans(Tween.TRANS_SINE)
		lever.set_meta("_mechanical_tween",t)
		t.tween_property(lever,^"rotation:x",deg_to_rad(31.),.24)
		t.tween_property(lever,^"rotation:x",0.,.34)
		stock[edition*2].visible=false
		stock[edition*2+1].visible=true
		data.recorded[edition]=true
		logs[edition].text="%s　双孔已录"%shift[edition]
		data.book_entry.text="右页记录\n早班：%s\n晚班：%s"%[
			"双孔已录" if data.recorded[0] else "未登记",
			"双孔已录" if data.recorded[1] else "未登记"]
		data.phase=2
		return "%s卡已打两孔，登记册已记录。"%shift[edition]
	stock[edition*2+1].visible=false
	data.edition=1-edition
	data.phase=0
	stock[int(data.edition)*2].visible=true
	return "%s卡已取出。另一批卡等着入机。"%shift[edition]

func _dispatch_wall()->void:
	# A diagram of an outing, not a map of a real district: four side streets
	# branch off a brass line that returns to the central office.
	var p:=Vector3(6.463,2.556,7.813)
	_box(p,Vector3(5.278,3.104,.097),INK,"matte")
	_box(p+F*.052,Vector3(5.153,2.925,.017),"375566","matte")
	_sign(p+Vector3(.0,1.131,-.083),"外勤路线",.173,SIGNAGE.LIGHT,F,U,1.32)
	var stops:=[Vector2(-2.137,-.748),Vector2(-1.382,-.748),Vector2(-1.002,-.368),Vector2(-1.002,.061),Vector2(-.382,.681),Vector2(.735,.681),Vector2(1.431,-.015),Vector2(1.431,-.605),Vector2(1.776,-.95),Vector2(2.21,-.95)]
	for i in 14:
		var x:float=-2.316+.355*i
		_rod(p+Vector3(x,-1.166,-.068),p+Vector3(x,.842,-.068),.004,"567581")
	for i in 6:
		var y:float=-1.135+i*.384
		_rod(p+Vector3(-2.321,y,-.069),p+Vector3(2.314,y,-.069),.004,"567581")
	for i in range(1,stops.size()):
		var q:=p+Vector3(stops[i-1].x,stops[i-1].y,-.082)
		var end:=p+Vector3(stops[i].x,stops[i].y,-.082)
		_rod(q,end,.018,AMBER,"brass")
		if i in [1,4,6,9]:
			_arc(end,X*.084,U*.084,.016,CREAM,"matte",.0,TAU,21)
			_prim("l",end,Vector3.ONE*.095,ORANGE,"glow")
	var table:=Vector3(6.66,0,5.94)
	for j in 3:
		var shelf:=table+Vector3((j-1)*1.305,2.988,.31)
		_box(shelf,Vector3(.937,.095,.111),INK,"brass")
		_box(shelf-U*.051,Vector3(.824,.012,.092),LIGHT,"glow")
		for s: int in [-1,1]:
			_rod(shelf+X*.312*s,shelf+X*.312*s+U*1.96,.008,GOLD,"brass")
	_item(p+F*.10,p+Vector3(-.121,-1.121,-5.053),"外勤路线图","铜线上有四个站点，从登记台一路排到旧皮箱上方。这里画的是展馆里的路线。",null,3.88)
	var bench:=Vector3(-8.472,0,5.143)
	_box(bench+U*.172,Vector3(1.036,.342,3.057),INK,"matte")
	_box(bench+U*.371,Vector3(1.104,.055,3.228),OAK,"wood")
	for j in 3:
		_pad(bench+Vector3(0,.438,(j-1)*1.018),Vector3(.958,.153,.945),Basis.IDENTITY,"4e7376","a0865c")
	_solid(bench+U*.253,Vector3(1.11,.511,3.23))
	_seat(bench+U*.711,bench+U*1.166,Vector3(.39,1.433,-1.65),"等候的长椅","在长椅坐下，正好能看见柜台和抱着资料夹的艾拉。")
	for j in 6:
		var panel:=Vector3(-9.817,2.07,3.24+j*.798)
		_box(panel,Vector3(.067,3.47,.684),["365969","638487","819d9a"][j%3],"matte")
		_box(panel+Vector3(.044,.46,.302),Vector3(.015,2.342,.016),AMBER,"brass")
	for s: int in [-1,1]:
		var q:=Vector3(-9.764,1.954,-5.447+s*1.558)
		_box(q,Vector3(.116,3.556,.095),GOLD,"brass")
		_box(q+X*.064,Vector3(.024,3.474,.04),LIGHT,"glow")
	var wing:=Vector3(-9.788,2.135,-5.447)
	_box(wing,Vector3(.118,3.273,2.821),INK,"matte")
	_sign(wing+X*.074+U*.944,"终端档案",.243,BONE,X)
	_uniform_plate(Vector3(4.803,2.284,-7.819))
	_sign(wing+X*.074+U*.602,"外勤记录",.105,SIGNAGE.GOLD,X,U,1.32)
	for j in 6:
		var q:=wing+Vector3(.078,.157-.222*j,.405)
		_box(q,Vector3(.029,.012,1.153),GOLD,"brass")
		_prim("l",q+Z*.691,Vector3.ONE*.076,AMBER,"brass")
	var chair:=Vector3(-8.258,0,-5.723)
	_plant_pot(chair,.38,TEAL,3,13,true)
	_solid(chair+U*.641,Vector3(.834,1.301,.839))
	# Bound the undersides of the folded ceiling with two rows of brass rails.
	for s: int in [-1,1]:
		var q:=Vector3(0,4.346,s*7.821)
		_box(q,Vector3(19.74,.105,.112),INK,"matte")
		_box(q-U*.048,Vector3(19.68,.019,.123),GOLD,"brass")

func _uniform_plate(p:Vector3)->void:
	_box(p,Vector3(4.288,3.184,.116),"2b4559","matte")
	for s: int in [-1,1]:
		_box(p+Vector3(s*2.036,0,.062),Vector3(.018,3.019,.019),GOLD,"brass")
		_box(p+Vector3(0,s*1.489,.062),Vector3(4.081,.017,.019),GOLD,"brass")
	for i in 15:
		_rod(p+Vector3(-1.833,.972-.161*i,.063),p+Vector3(1.833,.972-.161*i,.063),.0029,"526e74","matte")
	for i in 20:
		_rod(p+Vector3(-1.789+i*.188,-1.282,.063),p+Vector3(-1.789+i*.188,.953,.063),.003,"55727d","matte")
	_sign(p+Vector3(.0,1.219,.068),"领片与分袖",.146,SIGNAGE.LIGHT,Z,U,1.44)
	var q:=p+Vector3(0,-.183,.083)
	var edge:=[Vector2(.0,.735),Vector2(.256,.794),Vector2(.35,.638),Vector2(.441,.601),Vector2(.452,.343),Vector2(.550,.158),Vector2(.428,-.384),Vector2(.545,-.78),Vector2(.0,-.689)]
	var sleeve:=[Vector2(.99,.391),Vector2(1.349,.431),Vector2(1.440,-.432),Vector2(1.369,-.612),Vector2(1.059,-.620),Vector2(1.01,-.448),Vector2(.99,.391)]
	for s: int in [-1,1]:
		for poly in [edge,sleeve]:
			for j in range(1,poly.size()):
				var origin_point:Vector2=poly[j-1]
				var destination:Vector2=poly[j]
				var v:=q+Vector3(origin_point.x*s,origin_point.y,0)
				var end:=q+Vector3(destination.x*s,destination.y,0)
				_rod(v,end,.012,CREAM,"matte")
		_rod(q+X*.324*s+U*.67,q+U*.284,.018,SEA,"matte")
		_rod(q+Vector3(1.034*s,-.466,0),q+Vector3(1.422*s,-.431,0),.026,ORANGE,"matte")
		_rod(q+Vector3(.248*s,-.186,0),q+Vector3(.447*s,-.056,0),.031,ORANGE,"matte")
		for k in 6:
			_rod(q+Vector3((.572+.069*k)*s,.341,0),q+Vector3((.604+.069*k)*s,.341,0),.007,SEA,"matte")
		for v in [Vector2(.451,.349),Vector2(.425,-.367),Vector2(1.368,-.432)]:
			var pin:=q+Vector3(v.x*s,v.y,.014)
			_arc(pin,X*.046,U*.046,.007,AMBER,"brass",.0,TAU,17)
	_rod(q+U*.643,q-U*.185,.026,"ca5548","matte")
	_item(p+Z*.09,p+Vector3(.508,.091,4.893),"制服纸样的接缝","袖子和上衣是分开的两片。对照旁边玻璃柜里的袖口，就能找到这道橙边缝在哪里。",null,3.304)

func _has_pieces(outfit:String,piece_prefix:String)->bool:
	var path:="res://assets/character/%s.glb"%outfit
	if not ResourceLoader.exists(path):return false
	var attire := load(path) as PackedScene
	if not attire:return false
	var state:=attire.get_state()
	for i in state.get_node_count():
		if String(state.get_node_name(i)).begins_with(piece_prefix):return true
	return false

# 03 · A suspended fabric canopy and two dressmakers' tools. The brass guide at
# the wall shares its three notch heights with the swatches on the worktable.
func _cutroom(hero:Vector3)->void:
	var b:=_basis(21.)
	# A short folding screen on the inner shoulder of the fitting circle.
	# Varying heights and an origami-like tilt keep the face backed by a midtone.
	var center:=hero+b.z*2.898
	for side: int in [-1,0,1]:
		var angle:=21.+29.*side
		var frame:=_basis(angle)
		var q:=center+b*Vector3(.914*side,0,-.227*abs(side))
		var h:=2.555-.337*absf(side)
		_box(q+U*h*.5,Vector3(.967,h,.072),"6e4e53","wood",frame)
		_box(q+U*h*.5-frame.z*.041,Vector3(.894,h-.173,.014),"654951" if side==0 else "86666c","matte",frame)
		_box(q+U*h*.5+frame.z*.041,Vector3(.898,h-.171,.014),"b99d81","matte",frame)
		for s: int in [-1,1]:
			_box(q+frame*Vector3(.442*s,h*.5,-.053),Vector3(.009,h-.175,.012),AMBER,"brass",frame)
			_box(q+frame*Vector3(.0,h*.5+s*(h*.5-.091),-.053),Vector3(.886,.011,.013),AMBER,"brass",frame)
			_rod(q+frame*Vector3(.47*s,0,0),q+frame*Vector3(.47*s,h+.009,0),.018,GOLD,"brass")
			_ball(q+frame*Vector3(.47*s,h+.031,0),Vector3.ONE*.059,AMBER,"brass")
			_box(q+frame*Vector3(.344*s,.047,.033),Vector3(.065,.095,.42),NUT,"wood",frame)
		_solid(q+U*h*.5,Vector3(.986,h,.134),angle)
		if side:
			var base:=q+frame*Vector3(-.147*side,.274,-.066)
			for arc in 3:
				var start:=base+frame.x*arc*.127*side
				var end:=start+U*(1.373-.254*arc)+frame.x*side*.132
				_rod(start,end,.005,"b1987c","brass")
				for k in 6:
					var leaf:=start.lerp(end,.271+.123*k)
					var to:=leaf+frame*Vector3((1 if k%2 else -1)*.091,.099,.0)
					_arc((leaf+to)*.5,(leaf-to)*.5,(leaf-to).cross(frame.z)*.147,.0038,"d4af80","brass",.0,TAU,12)
	# A broad fabric curve rather than a second overhead mechanical ring.
	for j in 2:
		var rows:=[]
		var cols:=[]
		for k in 83:
			var a:=lerpf(-2.203,2.203,k/82.)
			var r:=2.213+j*.306
			var y:=3.66+.534*sin(1.862*a+.51)+j*.255
			var mid:=hero+b*Vector3(r*sin(a),y,r*cos(a))
			var across:Vector3=(b*Vector3(sin(a)*.54*cos(a*1.79),1,cos(a)*.60*sin(a*1.613))).normalized()
			var w:=.146 if j==0 else .037
			rows.append([mid-across*w,mid,mid+across*w])
			var c:=Color("e5b476" if j==1 else "ab6256").darkened(.079*cos(2*a)+.059)
			cols.append([c.lightened(.064),c,c.darkened(.121)])
			if k in [0,16,33,49,66,82]:
				_rod(mid+across*w,Vector3(mid.x,4.962,mid.z),.005,AMBER,"brass")
		_skin("Suspended_canopy",rows,cols,"matte")
	# Work light over the tools, reading as a softer edge against the paper.
	for j in 2:
		var q:=Vector3(-2.962+4.614*j,2.463,6.664)
		_pendant(q,4.966,.811)
		_light(q-U*.23,2.983,.404,"ffe4bb")
	# Flat swatch pairs on brass spines tell the alternation of linings before
	# the viewer reaches the rack. Do not seal the glazed wall to 04.
	for i in 7:
		var c:String=["977b74","84665f","4c6374","735261","59767a","95735c","976f54"][i]
		var q:=Vector3(9.811,1.993,(i-3)*.849)
		_box(q,Vector3(.095,3.896,.819),c,"matte")
		_box(q+Vector3(-.054,0,.384),Vector3(.017,3.885,.009),AMBER,"brass")
		for j in 3:
			var f:=q+Vector3(-.055,.77-.397*j,0)
			_box(f,Vector3(.021,.257,.455),Color(c).lightened(.126+.147*j).to_html(false),"matte")
			_box(f+Vector3(-.013,.101,.0),Vector3(.006,.021,.453),GOLD,"brass")
	var hem:=Vector3(8.844,.198,.049)
	_box(hem,Vector3(.628,.217,3.618),WOOD,"wood")
	_box(hem+U*.122,Vector3(.636,.034,3.684),OAK,"wood")
	for j in 6:
		var q:=hem+Vector3(0,.179,(j-2.5)*.547)
		var c:String=["92a39b","76666d","52536a","b98372","b88a64","455c68"][j]
		for k in 3:
			_box(q+U*k*.059,Vector3(.493,.057,.351),Color(c).lightened(k*.139).to_html(false),"matte",_basis(sin(k*3.6+j*.66)*3.9))
		_box(q+U*.063,Vector3(.528,.187,.045),GOLD,"matte")
	_solid(hem+U*.061,Vector3(.697,.515,3.741))
	_dress_form(Vector3(1.575,0,4.955),38.)
	_dress_form(Vector3(-3.851,0,6.348),-23.)
	for i in 4:
		var edge:=Vector3(-9.677,0,-7.364+i*.469)
		_plant_pot(edge,.163+sin(i*3.11)*.023,"996641",i,5)
	_solid(Vector3(-9.670,.512,-6.651),Vector3(.525,1.035,1.998))

func _dress_form(p:Vector3,yaw:float)->void:
	var b:=_basis(yaw)
	var blue:=p.x<0.
	_soft(p,1.228,1.251,"72")
	var anchor:=p+U*.874
	_start("Pattern_form_left" if blue else "Pattern_form_right",anchor,yaw)
	_disk(p+U*.044,.319,.088,NUT,"wood")
	_disk(p+U*.097,.253,.036,GOLD,"brass")
	_rod(p+U*.094,p+U*1.688,.029,WOOD,"wood")
	_ball(p+U*1.751,Vector3(.083,.132,.083),GOLD,"brass")
	# Dress form, deliberately not a character. Bare linen with tape pinned
	# to the centre line of the canvas shell, collar/armholes unfilled.
	var rows:=[]
	var colors:=[]
	var profile := [[.746,.218,.158],[.841,.206,.129],[.914,.192,.132],[1.062,.151,.098],[1.169,.166,.118],[1.327,.209,.142],[1.445,.251,.101],[1.491,.217,.082],[1.522,.103,.068],[1.569,.072,.069],[1.645,.071,.069]]
	for t in profile:
		var row:=[]
		var col:=[]
		for i in 33:
			var a:=TAU*i/32.
			row.append(p+b*Vector3(float(t[1])*sin(a),t[0],float(t[2])*cos(a)))
			var shade:Color=Color("d9bb8b" if blue else "eed5ae").darkened(.071*absf(cos(6.0*a)))
			col.append(shade)
		rows.append(row)
		colors.append(col)
	_skin("Linen_form",rows,colors,"matte")
	_disk(p+U*1.654,.079,.021,NUT,"wood")
	_disk(p+U*.744,.171,.026,NUT,"wood")
	for j in range(1,profile.size()):
		for a in [0.,PI*.5,PI,PI*1.5]:
			var point1:=p+b*Vector3(sin(a)*float(profile[j][1]),profile[j][0],cos(a)*float(profile[j][2]))
			var point0:=p+b*Vector3(sin(a)*float(profile[j-1][1]),profile[j-1][0],cos(a)*float(profile[j-1][2]))
			_rod(point0,point1,.0038,ORANGE,"matte")
	for y in [1.024,1.038,1.052]:
		_arc(p+U*y,b.x*.165,b.z*.113,.0085,TEAL if blue else "a95542","matte")
	var q:=p+b*Vector3(0,1.032,-.116)
	_rod(q,q+b*Vector3(.144,-.358,-.118),.011,TEAL if blue else "a95542","matte")
	_rod(q,q+b*Vector3(-.037,-.179,-.096),.011,TEAL if blue else "a95542","matte")
	var stand:=_finish()
	stand.set_meta("portrait_yaw",32. if blue else -32.)
	_solid(p+U*.876,Vector3(.683,1.79,.664))
	if blue:
		_item(p+U*1.248,p+b*Vector3(.259,1.247,-1.099),"制衣人台","从领口往下，布面上有一条直线。腰上的蓝带把直线遮住了一截。",stand,2.44)

func _pattern_wall(w:Vector3)->void:
	_box(w+Vector3(0,.834,-.202),Vector3(5.172,1.566,.287),"84573d","wood")
	_box(w+Vector3(0,1.639,-.207),Vector3(5.264,.054,.419),OAK,"wood")
	for j in 13:
		var x:float=(j-6)*.371
		for k in 4:
			var q:=w+Vector3(x,.284+k*.368,-.342)
			_box(q,Vector3(.339,.326,.036),"a77b57","wood")
			_rod(q+Vector3(-.061,.013,-.037),q+Vector3(.061,.013,-.037),.013,GOLD,"brass")
	_solid(w+Vector3(.0,.836,-.188),Vector3(5.23,1.658,.504))
	for s: int in [-1,1]:
		_box(w+Vector3(2.231*s,2.686,-.044),Vector3(.017,1.732,.019),AMBER,"brass")
		_box(w+Vector3(0,2.685+s*.856,-.044),Vector3(4.469,.016,.019),AMBER,"brass")
		for j in 3:
			var pos:=w+Vector3((1.365+.314*j)*s,1.677,-.20)
			_disk(pos+U*.269,.089,.533,["526b73","b3886b","7c5364"][j],"matte")
			for y in [.022,.496]:
				_ring(pos+U*y,.09,.003,AMBER,"brass",22)
	for j in 8:
		var mark:=Vector3(-8.77+j*(17.54/7.),1.603,-8.793)
		if absf(mark.x)<2.944:continue
		_box(mark,Vector3(2.326,3.147,.079),["987074","a6776c","7e7377","9f786e"][j%4],"matte")
		_box(mark+U*1.566,Vector3(2.346,.046,.081),GOLD,"brass")

func _salon_chair(p:Vector3)->void:
	var b:=_basis(39.)
	_soft(p,2.944,1.892,"6d",b)
	_box(p+U*.324,Vector3(1.821,.156,.614),NUT,"wood",b)
	_pad(p+U*.449,Vector3(1.828,.192,.634),b,"88636c","e3b579")
	for side: int in [-1,1]:
		for edge: int in [-1,1]:
			var q:=p+b*Vector3(.785*side,0,.251*edge)
			_rod(q,q+U*.306,.021,GOLD,"brass")
			_disk(q+U*.019,.039,.038,GOLD,"brass")
		_rod(p+b*Vector3(side*.91,.27,.253),p+b*Vector3(side*.91,.668,.253),.025,GOLD,"brass")
		_rod(p+b*Vector3(side*.91,.27,-.253),p+b*Vector3(side*.91,.668,-.253),.025,GOLD,"brass")
		_rod(p+b*Vector3(side*.91,.669,-.254),p+b*Vector3(side*.91,.669,.254),.027,WOOD,"wood")
	_solid(p+U*.332,Vector3(1.884,.665,.691),39.)
	_seat(p+U*.58,p+U*1.221,Vector3(1.68,1.147,1.05),"试衣凳","坐下时正对她拢起银发的手。向左转一点，能看见另一侧挂着的三块面料。")


# A brass gallery sight. Both optical centres and the tea room share an exact
# axis. The three annuli are open geometry; neither a player-facing plane nor a
# second render of the destination is necessary. The mount fits the strip behind
# the last wardrobe cove, away from the walking line onto the suspension bridge.
func _window_finder(eye:Vector3, focus:Vector3) -> void:
	var axis := (focus-eye).normalized()
	var b := Basis.looking_at(axis,U)
	var c := eye+axis*.464
	var ft := c-U*c.y
	var hue := "916638"
	var face := "d9ae69"
	var front := "4a3932"
	var yaw := rad_to_deg(atan2(b.z.x,b.z.z))
	var turn := _basis(yaw)
	_soft(ft,.72,.6,"9e",turn)
	_disk(ft+U*.031,.166,.059,front,"wood")
	_disk(ft+U*.065,.144,.022,face,"brass")
	_disk(ft+U*.102,.107,.055,hue,"brass")
	_disk(ft+U*.706,.05,1.177,front,"wood")
	for h in [.168,.889,.956,1.239,1.275]:
		_disk(ft+U*h,.063,.023,face,"brass")
	_disk(ft+U*1.351,.037,.179,hue,"brass")
	for side: int in [-1,1]:
		var axle := c+b.x*(.114*side)
		var arm := c+b.x*(.156*side)
		_rod(ft+U*1.353,arm-U*.052,.017,hue,"brass")
		_rod(arm-U*.056,arm,.018,hue,"brass")
		_rod(axle,arm,.018,face,"brass")
		_disk(arm,.037,.016,face,"brass",b*Basis(Z,PI*.5))
		_rod(arm+b.x*.009*side-b.y*.023,arm+b.x*.009*side+b.y*.023,.003,hue,"brass")
	for i in 3:
		var t:float=[.333,.464,.558][i]
		var at := eye+axis*t
		var r:float=[.083,.115,.133][i]
		_arc(at,b.x*r,b.y*r,.008,face if i!=1 else hue,"brass",0,TAU,44)
		_arc(at-b.z*.014,b.x*r,b.y*r,.005,hue,"brass",0,TAU,44)
		for j in 24:
			var n := b.x*cos(j*TAU/24.)+b.y*sin(j*TAU/24.)
			if j%3==0:_rod(at+n*r,at+n*r-b.z*.014,.004,face,"brass")
			if i==0:
				_rod(at+n*(r+.008),at+n*(r+(.019 if j%3==0 else .012)),.0019,face,"brass")
	for s: int in [-1,1]:
		for t: int in [-1,1]:
			var dir := (b.x*s+b.y*t).normalized()
			_rod(eye+axis*.333+dir*.084,eye+axis*.464+dir*.115,.005,hue,"brass")
			_rod(eye+axis*.464+dir*.115,eye+axis*.569+dir*.134,.005,face,"brass")
	var card := ft+turn*Vector3(0,1.115,.064)
	_box(card,Vector3(.339,.139,.023),face,"brass",turn)
	_box(card+turn.z*.013,Vector3(.319,.119,.006),TEAL,"matte",turn)
	_sign(card+turn.z*.017,"温室",.075,SIGNAGE.LIGHT,turn.z,U,.53)
	_solid(ft+U*.821,Vector3(.348,1.657,.271),yaw)
	var sleeve_center:=eye+axis*.581
	_start("Brass_eyecup",sleeve_center)
	_arc(sleeve_center,b.x*.145,b.y*.145,.0077,hue,"brass",0.,TAU,42)
	_arc(sleeve_center+axis*.036,b.x*.139,b.y*.139,.0072,face,"brass",0.,TAU,42)
	for tooth in 32:
		var a:=TAU*tooth/32.
		var n:=b.x*cos(a)+b.y*sin(a)
		_rod(sleeve_center+n*.145,sleeve_center+axis*.037+n*.143,.002,face,"brass")
	var sleeve:=_finish()
	var dial:=c+b.x*.233-b.y*.132
	_rod(c-b.y*.132,dial,.019,front,"wood")
	_disk(dial,.046,.037,hue,"brass",b*Basis(Z,PI*.5))
	_start("Finding_detent",dial,yaw)
	_disk(dial+b.x*.026,.050,.027,face,"brass",b*Basis(Z,PI*.5))
	for i in 19:
		var a:=i*TAU/19.
		var off:Vector3=(b.z*cos(a)+b.y*sin(a))*.049
		_rod(dial+off,dial+off+b.x*.044,.0025,hue,"brass")
	_rod(dial+b.x*.041,dial+b.x*.044+b.y*.04,.003,TEAL,"glaze")
	var focus_dial:=_finish()
	_host.item(3,_point(eye+axis*.331),"窗边的铜取景器","铜筒朝着对面温室。旁边的铜钮可以在艾拉的茶桌和整座玻璃温室之间切换。",{"eye":_point(eye),"focus":_point(focus),"radius":2.81,"fov":14.})
	var info:Dictionary=_host.items.back()
	_look("下一座玻璃房",eye,focus,14.)
	var spot:Dictionary=_host.spots[3].back()
	_action(dial+b.x*.058,"取景器的铜钮","拨动铜钮，先看茶桌边的艾拉，再看看把整座玻璃温室留进画面，两种景别差在哪里。",
		_cycle_finder.bind(sleeve,focus_dial,info,spot,sleeve.position,axis),"拨动",1.92)

# 05: Venetian shutter. Brass worm screw moves the actual horizontal slats;
# their classroom-cut strips of bounced light follow by a separate gain.
# Main calls set_scene_light(), leaving the hand position where the guest left it.
func _venetian_bay(bay:Vector3)->void:
	var frame:=bay+Vector3(-.273,3.733,0)
	_box(frame,Vector3(.147,.135,4.22),NUT,"wood")
	_box(frame-X*.077,Vector3(.018,.088,4.19),AMBER,"brass")
	for z in [-2.06,2.06]:
		_box(frame+Vector3(0,-1.329,z),Vector3(.13,2.697,.067),WOOD,"wood")
		_box(frame+Vector3(-.077,-1.328,z),Vector3(.021,2.633,.036),GOLD,"brass")
	for z in [-1.677,0.,1.677]:
		for x in [-.079,.079]:
			_rod(frame+Vector3(x,-.105,z),frame+Vector3(x,-2.702,z),.0036,"8f7757","matte")
	_blind_blades.clear()
	for i in 19:
		var at:=frame-U*(.215+.1367*i)
		_start("Shutter_slat_%02d"%i,at)
		_box(at,Vector3(.177,.016,4.065),"b4845c" if i%4!=2 else "be8d63","wood")
		_box(at+X*.087+U*.005,Vector3(.011,.009,4.047),"deb488","matte")
		for z in [-1.677,1.677]:
			_disk(at+Z*z,.021,.019,NUT,"matte")
		var slat:=_finish()
		slat.rotation_degrees.z=BLIND_TILT[0]
		_blind_blades.append(slat)
	var knob:=bay+Vector3(-.522,1.40,-2.343)
	_rod(bay+Vector3(-.272,3.739,-2.075),knob+Vector3(.0,.218,0),.008,NUT,"wood")
	_box(knob+X*.103,Vector3(.225,.257,.186),TEAL,"wood")
	_box(knob+X*.006,Vector3(.023,.215,.171),AMBER,"brass")
	_disk(knob-X*.026,.066,.037,NUT,"wood",Basis(Z,PI*.5))
	_start("Blind_winding_key",knob)
	var arm:=knob-X*.066
	_rod(knob-X*.019,arm,.018,GOLD,"brass")
	_rod(arm-U*.092,arm+U*.092,.012,AMBER,"brass")
	for side in [-1.,1.]:
		_rod(arm+U*.092*side,arm+U*.092*side-X*.032,.012,GOLD,"brass")
		_disk(arm+U*.092*side-X*.046,.024,.031,WOOD,"wood",Basis(Z,PI*.5))
	_blinds_state=_finish()
	_blinds_state.set_meta(&"detent",0)
	_start("Window_bands",bay)
	for i in 15:
		var p:=bay+Vector3(-2.47-.32*i,.020,-.74-.132*i)
		_ray(p,.105+.015*i,3.65+.216*i,"ffecb72c",_basis(-28.))
	_window_stripes=_finish()
	_window_bounce=OmniLight3D.new()
	_window_bounce.name="Scattered_window_light"
	_window_bounce.position=bay+Vector3(-1.79,2.23,-.603)
	_window_bounce.light_color=Color("ffdeb8")
	_window_bounce.light_energy=.49
	_window_bounce.omni_range=5.51
	_window_bounce.omni_attenuation=1.4
	_window_bounce.shadow_enabled=false
	_ground.add_child(_window_bounce)
	_sign(knob+Vector3(-.019,.17,.0),"百叶窗",.068,SIGNAGE.LIGHT,WEST,U,.32)
	_action(knob-X*.039,"书桌边的百叶",
		"转动铜柄，百叶会换一个角度。看看落在书桌上的窗光有多宽。",
		_cycle_shutter,"转动",2.13)

func _window_flux(detent:int,time:float)->void:
	var gain:float=BLIND_TRANSMISSION[detent]*_window_day
	if is_instance_valid(_window_bounce):
		_moving(_window_bounce,^"light_energy",.49*gain,time)
	if is_instance_valid(_window_stripes):
		_ray_gain(_window_stripes,gain,time)

func _set_shutter(index:int,time:float)->void:
	if not is_instance_valid(_blinds_state):return
	_blinds_state.set_meta(&"detent",index)
	var angle:float=BLIND_TILT[index]
	for n:Node3D in _blind_blades:
		_moving(n,^"rotation_degrees:z",angle,time)
	_moving(_blinds_state,^"rotation_degrees:x",55.*index,time)
	_window_flux(index,time)

func _cycle_shutter()->String:
	var index:=posmod(int(_blinds_state.get_meta(&"detent",0))+1,3)
	_set_shutter(index,.44)
	return ["百叶 · 敞开","百叶 · 柔光","百叶 · 遮光"][index]

func _cycle_finder(sleeve:Node3D,focus_dial:Node3D,item_record:Dictionary,spot_record:Dictionary,base:Vector3,axis:Vector3)->String:
	var wide:=not bool(focus_dial.get_meta(&"wide",false))
	focus_dial.set_meta(&"wide",wide)
	_moving(focus_dial,^"rotation_degrees:x",68.0 if wide else 0.0,.31)
	_moving(sleeve,^"position",base+axis*(.033 if wide else 0.0),.31)
	item_record["fov"]=22.0 if wide else 14.0
	spot_record["fov"]=item_record.fov
	return "铜取景器 · 花房全景 22°" if wide else "铜取景器 · 茶桌近景 14°"

const HERB_FOOT_LOCAL := Vector3(-18.3,-1.041888889,6.58)
const HERB_LEAF_POINT := Vector3(.046,.920,-.639)

func _cove_floor(x:float)->float:
	return (x+8.50)/9.0

func _cycle_card(tray:Node3D,base:Vector3,direction:Vector3)->String:
	var open:=not bool(tray.get_meta(&"open",false))
	tray.set_meta(&"open",open)
	_moving(tray,^"position",base+direction*(.203 if open else 0.),.35)
	return "外勤卡 · 顶层已拉出" if open else "外勤卡 · 已归架"

func _print_lamp(white:Node3D,amber:Node3D,lever:Node3D)->String:
	var warm:=not amber.visible
	white.visible=not warm
	amber.visible=warm
	_moving(lever,^"rotation_degrees:x",34. if warm else 0.,.21)
	return "接触印样 · 琥珀背光" if warm else "接触印样 · 青白背光"

func _workbench_over_water()->void:
	# Coast owns the sloping deck, opening at y=(x+2.5)/9+12.5.
	# The table aligns with an external optional statue but is a finished
	# piece of exhibition furniture with or without it.
	var p:=HERB_FOOT_LOCAL
	var desk:=p+F*.915
	var aim:=p+HERB_LEAF_POINT
	_ground.set_meta(&"herb_foot",_point(p))
	_ground.set_meta(&"herb_plane",_point(aim))
	_ground.set_meta(&"herb_lip",_point(p+Vector3(0,.920,-.430)))
	_box(desk+U*.890,Vector3(2.645,.060,.970),"b28158","wood")
	_box(desk+Vector3(.0,.835,.466),Vector3(2.63,.056,.046),NUT,"wood")
	_box(desk+Vector3(.0,.835,-.467),Vector3(2.64,.056,.048),NUT,"wood")
	_box(desk+Vector3(0,.714,.006),Vector3(2.21,.027,.61),WOOD,"wood")
	for sx in [-1.,1.]:
		for sz in [-1.,1.]:
			var leg:=desk+Vector3(1.146*sx,0,.358*sz)
			var floor_at:=Vector3(leg.x,_cove_floor(leg.x),leg.z)
			var head:=leg+Vector3(-.019*sx,.866,-.016*sz)
			_rod(floor_at,head,.047,NUT,"wood")
			_disk(floor_at+U*.028,.054,.058,"698174","brass")
			_rod(head-U*.279,desk+Vector3(.653*sx,.787,.357*sz),.026,WOOD,"wood")
		for z in [-.343,.343]:
			_box(desk+Vector3(sx*.86,.919,z),Vector3(.148,.005,.019),GOLD,"brass")
	var floor_center:=Vector3(desk.x,_cove_floor(desk.x),desk.z)
	_solid(Vector3(desk.x,.5*(floor_center.y+desk.y+.92),desk.z),Vector3(2.65,desk.y+.92-floor_center.y,.984))
	# The pose dais is ten short, bevelled cedar pieces on a wedged black base,
	# not a first-person obstacle. It levels the shoes independently of the slope.
	for i in 7:
		var q:=p+Vector3(.068*(i-3),-.011,0)
		var rock:=_cove_floor(q.x)-.012
		_box(Vector3(q.x,.5*(p.y-.007+rock),q.z),Vector3(.067,p.y-.007-rock,.453),"65492f","wood")
		_box(q+U*.006,Vector3(.066,.010,.453),["a77d55","b0825c","916b4f"][i%3],"wood")
	var pad_half:=.236
	var feet_floor:=_cove_floor(p.x)
	var base_y:=feet_floor-.022
	_host.solid(_point(Vector3(p.x,.5*(p.y+base_y-.003),p.z)),Vector3(pad_half*2.,p.y-base_y-.003,.453))
	# Colour-sorting tray for original specimens, with two removable laths.
	var tray:=desk+Vector3(-.885,.925,.033)
	_start("Herb_press_screen",tray)
	_box(tray+U*.026,Vector3(.81,.054,.653),NUT,"wood")
	_box(tray+U*.055,Vector3(.682,.012,.532),"dcd6b3","matte")
	for side in [-1.,1.]:
		_box(tray+Vector3(.374*side,.083,0),Vector3(.064,.060,.632),OAK,"wood")
		_box(tray+Vector3(0,.079,side*.296),Vector3(.741,.058,.054),OAK,"wood")
	for i in 31:
		_rod(tray+Vector3(.021*(i-15),.062,-.257),tray+Vector3(.021*(i-15),.062,.257),.00135,"bda486")
	for i in 23:
		_rod(tray+Vector3(-.321,.064,.023*(i-11)),tray+Vector3(.321,.064,.023*(i-11)),.00135,"c4ac85")
	for i in 4:
		var a:=tray+Vector3(-.218+.14*i,.072,-.188+.025*cos(i*2.91))
		_rod(a,a+Z*.346,.0025,LEAF)
		for j in 3:
			var k:=a+Z*(.085+.087*j)
			_foliage(k,k+Vector3(.089*pow(-1.,float(i+j)),.014,.054),.039-.006*j,["83a878","608957","c29d63","789c73"][i])
	var drying:=_finish()
	drying.set_meta("portrait_pitch",36.)
	_item(tray+U*.084,tray+Vector3(.084,.514,-.258),"木架上的四枝叶","薄筛绷在木框上。四枝叶摊开，刚放上去的呈深绿，边上那一枝已经开始卷边。",drying,2.02)
	var cup:=desk+Vector3(.871,.922,-.088)
	_start("Infusion_sample",cup)
	_plate(cup,.166,"f4e1bd")
	_pottery_cup(cup+U*.014,_basis(22.))
	_rod(cup+Vector3(-.20,.021,.139),cup+Vector3(.108,.022,.136),.0058,GOLD,"brass")
	_ball(cup+Vector3(.140,.021,.138),Vector3(.074,.013,.039),AMBER,"brass")
	var reading:=_finish()
	_item(cup+U*.091,cup+Vector3(.31,.38,-.263),"一盏淡一些的茶","杯耳侧着转开。托盘上只留一只小勺，好让来人先看看这道比温室那杯淡一点的颜色。",reading,2.21)
	var press:=cup+Vector3(-.03,.006,.327)
	_box(press+U*.016,Vector3(.281,.029,.191),"566e60","wood")
	_rod(press+Vector3(-.125,.042,.0),press+Vector3(.126,.042,.0),.0052,AMBER,"brass")
	_box(press+U*.058,Vector3(.22,.006,.151),CREAM,"matte")
	_sign(press+Vector3(.001,.061,.021),"叶脉",.043,TEAL,U,Vector3.FORWARD)
	# Keep the near half of the tabletop clear under the shears and wrists.
	var board:=desk+Vector3(.025,.924,-.246)
	_box(board+U*.008,Vector3(.562,.016,.329),"c69f70","wood")
	_box(board+U*.016,Vector3(.523,.002,.288),"eee1b7")
	_box(board+Vector3(.196,.018,.048),Vector3(.076,.004,.104),TEAL,"matte")
	_mint_piece(board+Vector3(-.144,.018,.119),_basis(8.))
	_item(board+U*.030,board+Vector3(.157,.441,-.601),"小心地留住叶脉","小卡片压在茎边。到了下一间屋子，书桌上有一幅还没画完的薄荷叶，可以对着看。",null,2.11)
	var plinth:=desk+Vector3(0,.741,-.51)
	_box(plinth,Vector3(.94,.226,.034),TEAL,"wood")
	_box(plinth+F*.022,Vector3(.908,.193,.010),NUT,"matte")
	_sign(plinth+F*.028,"晾叶台",.090,SIGNAGE.GOLD,F,U,.53)
	# A bench for the visitor, with a real sightline toward the bay.
	var seat:=Vector3(-20.512,_cove_floor(-20.512),4.375)
	_chair(seat,180.0,"7d9484","Rill_guest")
	for z in [-.2,.2]:
		var pin:=seat+Vector3(-.245,0,z)
		var level:=_cove_floor(pin.x)
		var gain:=pin.y-level+.003
		_disk(Vector3(pin.x,level+gain*.50,pin.z),.030,gain,"927351","wood")
	var vis:=seat+Vector3(.028,1.157,.033)
	var sea:=Vector3(-15.18,-8.630,56.80)
	_seat(seat+U*.647,vis,sea,"临海的小椅","从这把椅子望过去，视线刚好越过栏杆。低头看，水槽从脚边一直伸到坡下。")
	_look("木廊上晾叶",desk+Vector3(1.04,1.468,-2.16),desk+U*.955,42.)
	_look("木廊临海座",vis,sea,49.)
	_light(desk+Vector3(.22,2.16,-.31),3.57,.35,"ffe1ad")
	if ResourceLoader.exists("res://assets/character/isla_herb_prune.glb","PackedScene"):
		_statue("isla_herb_prune",p,0.,"风里的剪枝","剪刀停在茎上方，另一只手轻扶叶尖。压好的样本留给窗边书桌，叶脉在那里还少最后一笔。")
		_look("剪枝时低下的额角",p+Vector3(.958,1.548,-1.629),p+Vector3(.012,1.127,-.495),36.)
		_look("指间的修枝剪",p+Vector3(.50,1.662,-.920),p+Vector3(.02,1.022,-.460),34.)


func _installed_pose(stem:String)->String:
	var live:=stem+"_living"
	return live if ResourceLoader.exists("res://assets/character/"+live+".glb","PackedScene") else stem

func _motion_tab(art:Node3D,p:Vector3,b:Basis,short_label:String,title:String,clip:String)->void:
	if not is_instance_valid(art) or not _host.has_method("motion_exhibit"):return
	var fitted:=false
	for actor:AnimationPlayer in art.find_children("*","AnimationPlayer",true,false):
		if actor.has_animation(clip):fitted=true
	if not fitted:return
	_box(p+U*.010,Vector3(.221,.020,.116),NUT,"wood",b)
	_box(p+U*.022,Vector3(.212,.006,.109),GOLD,"brass",b)
	_box(p+U*.027,Vector3(.191,.006,.094),TEAL,"matte",b)
	_sign(p+U*.031+b.x*.024,short_label,.045,BONE,U,b.z)
	var brass:=p+b*Vector3(-.069,.034,.018)
	_disk(brass,.014,.008,AMBER,"brass")
	_disk(brass+U*.004,.010,.006,CREAM,"glaze")
	_rod(brass+b*Vector3(-.005,.009,-.004),brass+b*Vector3(.004,.009,0),.0016,TEAL,"matte")
	_rod(brass+b*Vector3(.004,.009,0),brass+b*Vector3(-.005,.009,.004),.0016,TEAL,"matte")
	_host.motion_exhibit(_room,art,_point(p+U*.044),title,"观看",clip)

func _mirror_stand()->void:
	if not ResourceLoader.exists("res://assets/character/isla_living.glb","PackedScene"):return
	var p:=Vector3(-4.84,0,-6.027)
	var yaw:=-143.
	var b:=_basis(yaw)
	_soft(p,2.19,2.26,"86")
	_ring(p+U*.007,.848,.014,"9c8a7a","brass",78)
	_ring(p+U*.006,.895,.004,"ecd5a6","brass",78)
	for j in 15:
		var s:=j/15.
		_arc(p+U*.008,b.x*.819,b.z*.819,.0033,"bbc6dc","glaze",TAU*s,TAU*s+.142,3)
	var metal:=p+b.z*.971
	var frame:=metal+U*1.419
	_prim("c",frame,Vector3(1.621,.092,2.429),"3e475c","brass",b*Basis(X,PI*.5))
	_prim("c",frame-b.z*.052,Vector3(1.510,.019,2.311),"8295a6","glaze",b*Basis(X,PI*.5))
	_arc(frame-b.z*.081,b.x*.79,U*1.194,.024,"b5a78e","brass",0.,TAU,92)
	_arc(frame-b.z*.067,b.x*.742,U*1.133,.013,"c8b99c","brass",0.,TAU,82)
	_arc(frame-b.z*.068,b.x*.709,U*1.069,.0035,"b7c4c8","glaze",.09,1.823,38)
	for si in [-1.,1.]:
		var q:Vector3=metal+b.x*.547*si
		_box(q-U*.001,Vector3(.141,.099,.713),VOID,"brass",b)
		_box(q+U*.046,Vector3(.126,.009,.683),GOLD,"brass",b)
		_rod(q-b.z*.192+U*.07,q+U*1.182,.029,IRON,"brass")
		_rod(q+b.z*.214+U*.07,q+U*.817,.019,IRON,"brass")
		_rod(q+U*1.182,q+b.x*.194*si+U*1.333,.030,GOLD,"brass")
	_box(metal+U*2.822,Vector3(1.486,.276,.040),VOID,"matte",b)
	_box(metal+U*2.822-b.z*.024,Vector3(1.441,.242,.015),IRON,"brass",b)
	_sign(metal+U*2.822-b.z*.034,"制服近照",.098,SIGNAGE.LIGHT,-b.z,U,.76)
	_solid(frame,Vector3(1.593,2.51,.16),yaw)
	_light(p+b*Vector3(1.29,1.84,-1.05),3.05,.641,"d4e3ff")
	_light(p+b*Vector3(-1.35,1.726,-.851),2.99,.378,"f2ceba")
	_statue("isla_living",p,yaw,"铜镜台 · 经典制服","礼服的光弧留在另一边。这里的冷光贴着白色衣领，转到侧边还能看到袖口留亮的窄线。")
	_look("冷光中的制服",p+b*Vector3(.466,1.484,-1.746),p+U*1.135,43.)


const MINT_REVIEW_SCENE:="res://assets/character/isla_mint_study.glb"

func _set_up_journal_leaf(day:Node3D,record:Dictionary,brief:Dictionary,tab:Vector3,b:Basis)->void:
	if not is_instance_valid(day) or not ResourceLoader.exists(MINT_REVIEW_SCENE,"PackedScene"):return
	if not record.has("statue") or not record.statue==day:return
	var model:=load(MINT_REVIEW_SCENE) as PackedScene
	if model==null:return
	var variant:=model.instantiate() as Node3D
	if variant==null:return
	var guard:=_host._body_root.get_node_or_null("Base_"+str(day.name)) as StaticBody3D
	if not is_instance_valid(guard):
		variant.free()
		return
	variant.name="05_isla_mint_study"
	variant.hide()
	day.get_parent().add_child(variant)
	variant.global_transform=day.global_transform
	_host.viewer.style_exhibit(variant)
	for n:MeshInstance3D in variant.find_children("*","MeshInstance3D",true,false):
		n.visibility_range_end=68.
		n.visibility_range_end_margin=2.
	var night_iris:=variant.find_child("Eye_RubyIris",true,false) as MeshInstance3D
	var aim:Vector3=night_iris.to_global(night_iris.get_aabb().get_center()) if night_iris else record.iris
	var info:Dictionary={"host":_host,"day":day,"other":variant,"record":record,"original":record.duplicate(),
		"guard":guard,"aim":aim,"index":_host.exhibits[5].find(day)}
	_desk_folio=info
	_host.exhibit_files[variant]="isla_mint_study"
	info["zoom"]=Vector3.INF
	info["zoom_eye"]=Vector3.INF
	info["view_mark"]={}
	var leaf:=variant.find_child("Prop_MintHeldLeaf",true,false) as MeshInstance3D
	if leaf:
		info["zoom"]=leaf.to_global(leaf.get_aabb().get_center())
		info["zoom_eye"]=variant.to_global(Vector3(.293,1.207,-.751))
	_box(tab+U*.011,Vector3(.227,.022,.124),NUT,"wood",b)
	_box(tab+U*.024,Vector3(.213,.005,.111),GOLD,"brass",b)
	_box(tab+U*.028,Vector3(.194,.007,.095),"365764","matte",b)
	_sign(tab+U*.034+b.x*.025,"翻页",.049,SIGNAGE.LIGHT,U,b.z,.15)
	_rod(tab+b*Vector3(-.083,.037,-.022),tab+b*Vector3(-.061,.037,-.026),.0037,AMBER,"brass")
	_rod(tab+b*Vector3(-.068,.036,-.030),tab+b*Vector3(-.077,.037,.017),.0032,AMBER,"brass")
	var offset:=tab+b*Vector3(-.064,.040,.022)
	_ball(offset,Vector3(.021,.009,.011),"9fa972","glaze",b)
	_action(tab+U*.054,"翻至另一页","按 Q 换个姿势：艾拉会放下笔，举起薄荷对着窗看。再按一次，她就回到书桌前。",_journal_turn.bind(info),"端详薄荷",2.25)
	info["tab"]=_host.items.back()
	if brief.get("title","")=="落笔的片刻" and brief.has("action"):
		var previous:Callable=brief.action
		brief["action"]=_journal_write.bind(info,previous)

func _journal_apply(info:Dictionary,show_leaf:bool)->void:
	var h=info.host
	var day:Node3D=info.day
	var other:Node3D=info.other
	if not is_instance_valid(h) or not is_instance_valid(day) or not is_instance_valid(other):return
	if other.visible==show_leaf:return
	if h.has_method("_stop_motion"):h._stop_motion()
	day.visible=not show_leaf
	other.visible=show_leaf
	var live:Node3D=other if show_leaf else day
	info.guard.name="Base_"+str(live.name)
	if int(info.index)>=0:h.exhibits[5][info.index]=live
	h.exhibit_nodes[5]=live
	if h.slot==5:
		h.model=live
		h.anchor=live.global_position
	var record:Dictionary=info.record
	record["statue"]=live
	record["title"]="端详一片薄荷" if show_leaf else info.original.title
	record["text"]="纸还摊开着，左手把一枝薄荷提到光下。右手握着笔，离着尚未填满的叶脉。" if show_leaf else info.original.text
	record["file"]="isla_mint_study" if show_leaf else info.original.file
	record["iris"]=info.aim if show_leaf else info.original.iris
	if info.has("tab"):info.tab["action_hint"]="回到落笔" if show_leaf else "端详薄荷"
	if info.view_mark.is_empty():
		for mark:Dictionary in h.spots[5]:
			if mark.name=="落笔":
				info["view_mark"]=mark
				info["view_default"]=mark.duplicate()
				break
	if not info.view_mark.is_empty() and info.zoom.is_finite() and info.zoom_eye.is_finite():
		info.view_mark["name"]="提叶" if show_leaf else info.view_default.name
		info.view_mark["eye"]=info.zoom_eye if show_leaf else info.view_default.eye
		info.view_mark["focus"]=info.zoom if show_leaf else info.view_default.focus
		info.view_mark["fov"]=31.0 if show_leaf else info.view_default.fov

func _journal_turn(info:Dictionary)->String:
	var variant:Node3D=info.other
	var leaf:=not variant.visible
	_journal_apply(info,leaf)
	return "窗边手札 · 端详薄荷" if leaf else "窗边手札 · 落笔"

func _journal_write(info:Dictionary,previous:Callable)->String:
	_journal_apply(info,false)
	return str(previous.call())


# 03 · Six study pieces authored from the exact original uniform components.
func _cloth_mockup(p:Vector3)->void:
	var source_path:="res://assets/character/isla.glb"
	if not ResourceLoader.exists(source_path,"PackedScene"):return
	var b:=_basis(180.)
	_table(p,b,1.78,.804,.756,"b08262")
	_box(p+U*.759,Vector3(1.629,.008,.771),"d8ccb0","matte",b)
	var bare:=_start("Tailor_joining_study",p+U*.786,180.)
	var reference:Node3D=(load(source_path) as PackedScene).instantiate()
	var holder:=Node3D.new()
	holder.name="Frozen_uniform_geometry"
	holder.position=Vector3(0,-.735,0)
	bare.add_child(holder)
	var controls:Array=[]
	var shell:=StandardMaterial3D.new()
	shell.vertex_color_use_as_albedo=true
	shell.vertex_color_is_srgb=false
	shell.cull_mode=BaseMaterial3D.CULL_DISABLED
	shell.roughness=.84
	var around:=[Vector3(.08,.045,-.11),Vector3(.12,.08,-.13),Vector3(.198,.034,-.052)]
	for src:Node in reference.get_children():
		if not src is MeshInstance3D:continue
		var c:MeshInstance3D=src
		var nm:=String(c.name)
		var motion:=-1
		var copy:=false
		for prefix:String in ["Uniform_Sleeveless","Uniform_Undershell","Uniform_Tunic","Trim_Sleeveless","Trim_Tunic","Trim_Armhole","Trim_Panel","Trim_UpperShoulder","Uniform_DarkHip","Trim_Belt"]:
			if nm.begins_with(prefix):copy=true;break
		for prefix:String in ["Uniform_DarkStanding","Uniform_StandingReverse","Uniform_Tie","Uniform_FoldedCollar","Uniform_NotchedReverse","Uniform_DarkCollar","Trim_Standing","Trim_Lapel","Trim_Collar","Trim_RedTie"]:
			if nm.begins_with(prefix):copy=true;motion=0;break
		for prefix:String in ["Uniform_DetachedSleeves","Uniform_Sleeve","Uniform_DarkWrist","Uniform_Wrist","Trim_Sleeve"]:
			if nm.begins_with(prefix):copy=true;motion=1;break
		for prefix:String in ["Trim_OrangePocket"]:
			if nm.begins_with(prefix):copy=true;motion=2;break
		if not copy:continue
		var mesh:=MeshInstance3D.new()
		mesh.name=c.name
		mesh.mesh=c.mesh
		mesh.material_override=shell
		mesh.transform=c.transform
		holder.add_child(mesh)
		if motion>=0:
			controls.append([mesh,mesh.position,motion])
			mesh.position+=Vector3(around[motion])
	reference.free()
	_finish()
	var board:=p+b*Vector3(0,.864,-.337)
	_box(board,Vector3(1.01,.143,.028),NUT,"wood",b)
	_sign(board-b.z*.017,"拼一套制服",.093,SIGNAGE.LIGHT,-b.z,U,.94)
	var data:={"state":0,"controls":controls,"offsets":around}
	_host.item(_room,_point(p+b*Vector3(.066,1.103,-.451)),"拼一套制服","按 Q 依次加上衣领、袖子和橙色袋边。按 E 转动样衣，看看它们接在什么位置。",
		{"feature_action":_cycle_cloth_mockup.bind(data),"feature_label":"装上一组衣片","object":bare,"radius":2.22})
	_look("拼一套制服",p+b*Vector3(.125,1.45,-1.685),p+U*1.115,36.)

func _cycle_cloth_mockup(d:Dictionary)->String:
	var phase:int=posmod(int(d.state)+1,4)
	d.state=phase
	var labels:=["衣片重新分开。","领片和领带对准领窝。","分袖贴回肩线。","橙色袋边对合，三组拼齐。"]
	for p:Array in d.controls:
		var i:int=p[2]
		var at:Vector3=p[1]
		if phase<=i:at+=Vector3(d.offsets[i])
		_moving(p[0],^"position",at,.32)
	return labels[phase]

# 05 · Two dried ingredients, a flowing spout and a visible infusion level.
# Scent is an exhibit description, not a simulated physical output.
func _blend_tea_station(p:Vector3)->void:
	_table(p,Basis.IDENTITY,2.085,1.038,.836,"a87350")
	var center:=p+Vector3(.259,.839,-.006)
	_box(p+Vector3(0,.840,.011),Vector3(1.866,.007,.797),"5b7765","matte")
	var tray:=p+Vector3(-.521,.842,.087)
	_box(tray+U*.010,Vector3(.695,.020,.360),NUT,"wood")
	for j:int in 2:
		var cup:=tray+Vector3((j-.50)*.296,.030,0)
		_vessel(cup,[[0,.079],[.018,.087],[.079,.124],[.088,.120],[.084,.109],[.020,.060]],AMBER,"brass",Basis.IDENTITY,32)
		_sign(cup+Vector3(0,.120,.126),"薄荷" if j==0 else "薰衣草",.064,CREAM)
		for k:int in 5:
			var loc:=cup+Vector3(-.072+k*.031,.060,-.016+.036*sin(k*5.2))
			if j==0:_foliage(loc,loc+Vector3(.033,.025,.052),.027,LEAF)
			else:
				_rod(loc,loc+Vector3(.025,.019,.037),.0018,LEAF)
				_ball(loc+Vector3(.020,.019,.029),Vector3(.014,.010,.028),"8f78a3","matte")
	_box(center+U*.013,Vector3(.356,.028,.408),WOOD,"wood")
	var glass1:=center+U*.028
	_vessel(glass1,[[0,.081],[.013,.099],[.147,.114],[.155,.115],[.155,.11],[.150,.109],[.016,.092]],"bfd0b853","glass",Basis.IDENTITY,48)
	_arc(glass1+Vector3(.125,.087,0),X*.067,U*.050,.008,"c3d4c4","glaze",-1.48,1.48,34)
	var spout:=center+Vector3(0,.383,-.04)
	var pillar:=center+Vector3(0,.0,-.284)
	_disk(pillar+U*.031,.072,.058,INK,"brass")
	_rod(pillar+U*.055,pillar+U*.395,.021,GOLD,"brass")
	_rod(pillar+U*.395,spout,.020,GOLD,"brass")
	_rod(spout,spout-U*.061,.019,GOLD,"brass")
	var liquid:=MeshInstance3D.new()
	liquid.name="Infusion_volume"
	var dm:=CylinderMesh.new()
	dm.height=1.
	dm.top_radius=.094
	dm.bottom_radius=.081
	dm.radial_segments=40
	liquid.mesh=dm
	var dye:=StandardMaterial3D.new()
	dye.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	dye.roughness=.23
	dye.albedo_color=Color("aeb96fda")
	liquid.material_override=dye
	liquid.position=center+U*.031
	liquid.scale.y=.006
	_ground.add_child(liquid)
	var stream:=MeshInstance3D.new()
	stream.name="Infusion_water_stream"
	var shape:=CylinderMesh.new()
	shape.height=.225
	shape.top_radius=.0065
	shape.bottom_radius=.0034
	shape.radial_segments=14
	stream.mesh=shape
	stream.material_override=dye
	stream.position=spout-U*.170
	stream.visible=false
	_ground.add_child(stream)
	var steam:=_start("Infusion_wisps",center+U*.16)
	for i in 3:
		for j in 11:
			var a:float=float(j)/11.
			var v:float=float(j+1)/11.
			var u:=center+Vector3((i-1)*.043+.010*cos(a*5.),.163+a*.166,-.018+.008*sin(a*4.))
			var q:=center+Vector3((i-1)*.043+.010*cos(v*5.),.163+v*.166,-.018+.008*sin(v*4.))
			_rod(u,q,.0026*(1.-.62*a),"f6edce35","glass")
	_finish()
	steam.visible=false
	var dial:=p+Vector3(.762,.850,.207)
	_start("Infusion_ratio_pointer",dial)
	_box(dial+U*.091+Z*.040,Vector3(.017,.014,.103),AMBER,"brass")
	var pointer:=_finish()
	_disk(dial+U*.048,.086,.091,TEAL,"glaze")
	_disk(dial+U*.083,.078,.018,INK,"brass")
	for i in 3:
		var a:float=deg_to_rad(36.*(i-1))
		_box(dial+U*.082+Basis(U,a).z*.092,Vector3(.009,.010,.016),LIGHT,"glow",Basis(U,a))
	var states:={"phase":0,"mix":2,"dye":dye,"stream":stream,"liquid":liquid,"steam":steam,"pointer":pointer,"center":center,"ticket":0}
	_host.item(_room,_point(p+Vector3(.58,1.016,.462)),"配一盏香草茶","先选薄荷偏多、薰衣草偏多或等量，再用铜嘴冲泡。三种配方的茶色、水位各不相同。",
		{"feature_action":_cycle_blend.bind(states),"feature_label":"选配比／冲泡","radius":2.32})
	_light(p+Vector3(0,1.72,.18),2.65,.36,"f8ebbf")
	_look("看茶色",p+Vector3(.16,1.38,1.29),center+U*.110,33.)

func _cycle_blend(d:Dictionary)->String:
	var names:=["薄荷多些","薰衣草多些","薄荷与薰衣草等量"]
	var notes:=["清凉，草木香先到","淡花香，尾段较柔","青草与花香先后出现"]
	var liquid:MeshInstance3D=d.liquid
	var steam:Node3D=d.steam
	var stream:MeshInstance3D=d.stream
	var center:Vector3=d.center
	if int(d.phase)==0:
		d.mix=posmod(int(d.mix)+1,3)
		d.phase=1
		d.ticket=int(d.ticket)+1
		stream.visible=false
		steam.visible=false
		if liquid.has_meta("water_tween"):
			var prior:Tween=liquid.get_meta("water_tween")
			if prior.is_valid():prior.kill()
		liquid.scale.y=.006
		liquid.position=center+U*.031
		_moving(d.pointer,^"rotation_degrees:y",(int(d.mix)-1)*36.,.27)
		return "配比：%s。再按 Q 冲泡。"%names[d.mix]
	var mix:int=d.mix
	var dye:StandardMaterial3D=d.dye
	dye.albedo_color=[Color("ae9f5fda"),Color("a47d9be0"),Color("cea062df")][mix]
	var depth:float=[.106,.084,.094][mix]
	var tween:=liquid.create_tween().set_parallel(true)
	liquid.set_meta("water_tween",tween)
	tween.tween_property(liquid,^"scale:y",depth,.93)
	tween.tween_property(liquid,^"position",center+U*(.029+depth*.5),.93)
	stream.visible=true
	steam.visible=true
	var active:int=d.ticket
	get_tree().create_timer(.94).timeout.connect(func()->void:
		if d.ticket==active and is_instance_valid(stream):stream.visible=false)
	get_tree().create_timer(6.4).timeout.connect(func()->void:
		if d.ticket==active and is_instance_valid(steam):steam.visible=false)
	d.phase=0
	return "%s：%s。"%[names[mix],notes[mix]]

# 06 · Archive the same species as dried specimen, apart from the occupied desk.
func _herb_volume(p:Vector3)->void:
	_table(p,Basis.IDENTITY,1.384,.784,.850,"b07750")
	var center:=p+U*.853
	_box(center+U*.024,Vector3(.709,.048,.553),NUT,"wood")
	_box(center+U*.056,Vector3(.588,.016,.477),"d5c59f","matte")
	var tray_base:=center+Vector3(0,.073,0)
	_start("Leaf_press_tray",tray_base)
	_box(tray_base,Vector3(.568,.011,.446),CREAM,"matte")
	for j:int in 4:
		_box(tray_base+Vector3(.20,.007,-.115+j*.051),Vector3(.058,.0018,.0017),"a08e70","matte")
	_sign(tray_base+Vector3(-.169,.009,-.157),"薄荷",.043,TEAL,U,F)
	var tray:=_finish()
	var leaf_base:=tray_base+Vector3(-.046,.009,.105)
	_start("Press_original_leaf",leaf_base)
	_mint_piece(leaf_base,Basis.IDENTITY)
	var leaf:=_finish()
	leaf.visible=false
	_start("Press_inked_veins",leaf_base)
	_rod(leaf_base,leaf_base+Vector3(.021,.003,-.207),.00165,"647554")
	for j:int in 3:
		var a:=leaf_base+Vector3(.007*(j+1),.003,-.049*(j+1))
		for side:int in [-1,1]:
			var q:=a+Vector3((.063-j*.011)*side,0,-.043)
			_rod(a,q,.0013,"758560")
			_rod(a.lerp(q,.45),a.lerp(q,.62)+Vector3(-side*.013,0,-.019),.0008,"9ba47b")
			_rod(a.lerp(q,.56),a.lerp(q,.68)+Vector3(side*.009,0,.015),.0008,"9ba47b")
	var marks:=_finish()
	marks.visible=false
	var joint:=center+Vector3(0,.122,-.246)
	_start("Leaf_press_hinged_lid",joint)
	_box(joint+Vector3(0,0,.263),Vector3(.671,.057,.521),OAK,"wood")
	_box(joint+Vector3(0,.034,.253),Vector3(.617,.013,.454),NUT,"wood")
	_rod(joint+Vector3(-.319,.017,.502),joint+Vector3(.319,.017,.502),.009,AMBER,"brass")
	_box(joint+Vector3(0,.040,.415),Vector3(.166,.069,.051),GOLD,"brass")
	var lid:=_finish()
	lid.rotation_degrees.x=-63.
	for i:int in [-1,1]:
		_rod(joint+Vector3(i*.18,0,-.019),joint+Vector3(i*.31,0,-.019),.026,GOLD,"brass")
	var state:={"phase":0,"lid":lid,"leaf":leaf,"ink":marks,"paper":tray,"center":tray_base,"leaf_base":leaf_base}
	_host.item(_room,_point(center+Vector3(.096,.211,.307)),"薄荷压页","把叶子放上纸，合上木板，再揭开。纸上留下了一条主叶脉和两侧的细纹。",
		{"feature_action":_cycle_herb_volume.bind(state),"feature_label":"放叶／压页／揭开","radius":2.22})
	_look("把叶脉留住",center+Vector3(-.343,.75,.984),tray_base,35.)

func _cycle_herb_volume(d:Dictionary)->String:
	var phase:int=d.phase
	var p:Vector3=d.center
	var leaf_base:Vector3=d.leaf_base
	var leaf:Node3D=d.leaf
	var marks:Node3D=d.ink
	var lid:Node3D=d.lid
	match phase:
		0:
			leaf.visible=true
			leaf.position=leaf_base+Z*.102
			_moving(leaf,^"position",leaf_base,.34)
			_moving(d.paper,^"position",p,.23)
		1:
			_moving(lid,^"rotation_degrees:x",0.,.44)
		2:
			leaf.visible=false
			marks.visible=true
			_moving(lid,^"rotation_degrees:x",-63.,.42)
		3:
			marks.visible=false
			_moving(d.paper,^"position",p+Z*.050,.26)
	d.phase=posmod(phase+1,4)
	return ["已送入一枝薄荷。","压板已合上。","翻开后，纸上的叶脉留了下来。","取出上一页。"][phase]
