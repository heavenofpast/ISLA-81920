extends SceneTree
## Runtime proof: qa script is outside res://, works on the authored project or PCK.
var museum
var visitor
var errors:=0
var supports:=0
var journeys:=0
var steps:=0
var presses:=0

func _initialize()->void:call_deferred("_run")

func _check(ok:bool,text:String)->void:
	if not ok:
		errors+=1
		printerr("INTERIOR V09 FAIL: ",text)

func _point(x:float,z:float)->Vector3:
	return Vector3(x,lerpf(14.,12.5+(x-14.5)*3./14.5,clampf((z-18.85)/2.75,0.,1.)),z)

func _keyboard(k:Key)->void:
	var ev:=InputEventKey.new()
	ev.keycode=k
	ev.pressed=true
	museum._unhandled_input(ev)

func _item(title:String)->Dictionary:
	for part:Dictionary in museum.items:
		if part.title==title:return part
	_check(false,"missing runtime item "+title)
	return {}

func _path(points:Array, third:bool)->bool:
	var start:Vector3=points[0]
	visitor.set_third_person(third,false)
	visitor.teleport_view(start+Vector3.UP*visitor.eye_height+Vector3.UP*.019,points[1]+Vector3.UP*visitor.eye_height,false,false)
	await physics_frame
	for j in 12:visitor.physics_step(1./60.,Vector2.ZERO)
	for j in range(1,points.size()):
		var destination:Vector3=points[j]
		var stable:=false
		var lost:=0
		for i in 380:
			var delta:Vector3=(destination-visitor.global_position)*Vector3(1,0,1)
			if delta.length()<.19:
				stable=absf(destination.y-visitor.global_position.y)<.22
				break
			var unit:=delta.normalized()
			visitor._yaw_goal=atan2(-unit.x,-unit.z)
			visitor.view_yaw=visitor._yaw_goal
			visitor.physics_step(1./60.,Vector2(0,-clampf(delta.length()*1.52,.14,1.)))
			visitor._draw_view(1./60.)
			steps+=1
			if not visitor.is_on_floor():lost+=1
			else:lost=0
			if lost>20:break
		if not stable:
			printerr("WALK FAIL ",destination," at ",visitor.global_position," third=",third)
			return false
	return true

func _run()->void:
	var scene:=load("res://main.tscn") as PackedScene
	museum=scene.instantiate()
	root.add_child(museum)
	await process_frame
	await physics_frame
	museum.set_physics_process(false)
	visitor=museum.walk
	visitor.save_preferences=false
	visitor.set_physics_process(false)
	visitor.set_process(false)
	var paper:Node3D=museum.get_node("PaperGallery")
	var points:Array=[Vector3(30.05,15.5,24.),Vector3(29.,15.5,24.)]
	for xz:Vector2 in paper.WALK_XZ:
		points.append(Vector3(xz.x,paper.route_floor(xz.x,xz.y),xz.y))
	points.append(Vector3(14.5,12.5,24.))
	points.append(Vector3(13.60,12.5,24.))
	var space:=paper.get_world_3d().direct_space_state
	var floors_checked:=0
	for i in range(1,points.size()):
		for tick in range(11):
			var pt:Vector3=points[i-1].lerp(points[i],tick*.1)
			var ray:=PhysicsRayQueryParameters3D.create(pt+Vector3.UP*.22,pt-Vector3.UP*.22,1)
			var hit:=space.intersect_ray(ray)
			_check(not hit.is_empty() and absf(hit.position.y-pt.y)<.14,"main footway floor "+str(pt))
			floors_checked+=1
	var gap_clear:=0
	for x in [19.35,20.35,21.75,23.15,24.2]:
		for z in [21.89,23.09,24.29,25.49,26.11]:
			var pos:=Vector3(x,paper.bridge_floor(x),z)
			var ray:=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*.28,pos-Vector3.UP*.39,1)
			var clear:=space.intersect_ray(ray).is_empty()
			_check(clear,"no old shortcut collider "+str(pos))
			gap_clear+=int(clear)
	var official:=false
	for v in museum.passage.walk_route({}):
		if paper.contains(v) and v.z<17.:official=true
	_check(official,"authored ground route passes paintings")
	for third:bool in [false,true]:
		for reverse:bool in [false,true]:
			_check(await _path(points,third),"walk main route both directions "+str(third)+str(reverse))
			journeys+=1
			points.reverse()
	var painted:=0
	for side:String in ["left","right"]:
		for i:int in range(1,5):
			var panel=paper.get_node("Study_%s%02d"%[side,i]);var pic=panel.material_override.albedo_texture
			var size:Vector3=panel.mesh.get_aabb().size
			var ratio=float(pic.get_width())/pic.get_height()
			_check(absf(size.x/size.y-ratio)<.001,"original art aspect")
			painted+=1
	var strips:Array=[];var woods:Array=[]
	for batch in museum.memories.get_children():
		if not (batch is MultiMeshInstance3D):continue
		var mm=batch.multimesh
		var frames=mm.get_meta("_lens_xforms",[])
		for tf:Transform3D in frames:
			if absf(tf.origin.y-.002)>.0001:continue
			var sz:=tf.basis.get_scale()
			if absf(sz.z-1.988)<.001 and sz.x>12.:strips.append(tf)
			if absf(sz.z-.49)<.001 and absf(sz.x-5.31)<.001:woods.append(tf)
	_check(strips.size()==16 and woods.size()==64,"all wood/stone segments")
	var gap:float=INF
	for st:Transform3D in strips:
		for wd:Transform3D in woods:
			if absf(st.origin.z-wd.origin.z)<1.0:
				gap=minf(gap,(wd.origin.x-wd.basis.x.length()*.5)-(st.origin.x+st.basis.x.length()*.5))
	_check(gap>0.0007 and gap<.0013,"one nonoverlapping surface over full 32m")
	var low:=INF;var high:=-INF
	for i:int in 120:
		var t:=i*.125
		museum.coast._coast_time=t
		museum.coast._process(0.)
		var level:float=museum.coast._gauge_float.position.y
		low=minf(low,level);high=maxf(high,level)
		_check(absf(level-(museum.coast._coast_height(museum.coast.GAUGE_WATER,t)+.036))<.0001,"height drives float")
	_check(high-low>.23 and high-low<.50,"visible controlled swell "+str(high-low))
	var m=FileAccess.open(OS.get_environment("ISLA_ROUTE_RESULT"),FileAccess.WRITE)
	if m:
		m.store_string(JSON.stringify({"runtime":"Godot 4.8, V11 main scene","walkthroughs":journeys,"walk_physics_steps":steps,"support_rays":floors_checked,"retired_bridge_void_rays":gap_clear,"pictures":painted,"slate_rows":strips.size(),"timber_ends":woods.size(),"smallest_joint_m":gap,"wave_float_range_m":high-low,"failures":errors}, "  "))
		m.close()
	print("SEA_ROUTE_V11_RESULT paths=",journeys," steps=",steps," supports=",floors_checked," gap_rays=",gap_clear," pictures=",painted," wood_to_slate_gap=",gap," float_range=",high-low," failures=",errors)
	museum.sound.shutdown()
	museum.queue_free()
	await process_frame
	quit(0 if errors==0 else 1)
