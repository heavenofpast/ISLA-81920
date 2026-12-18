extends SceneTree
var fails:Array[String]=[]
func ck(ok:bool,label:String):
	if not ok:
		fails.append(label)
		push_error(label)
func _initialize():
	call_deferred("_run")
func hit(g:Node,k:Key,shift:=false):
	var a:=InputEventKey.new()
	a.keycode=k
	a.physical_keycode=k
	a.pressed=true
	a.shift_pressed=shift
	g._unhandled_input(a)
func _run():
	# Running a user-supplied --script bypasses the usual main scene but should
	# still instantiate the project's autoload. Check before touching resources.
	ck(root.has_node("IslaMediaMount"),"stock startup autoload")
	ck(ResourceLoader.exists("res://assets/hall/coast_strata.gdshader","Shader") and load("res://assets/hall/coast_strata.gdshader") is Shader,"coast strata shader")
	var actors:=0
	for folder:String in ["res://assets/character","res://assets/visitor"]:
		for f:String in ResourceLoader.list_directory(folder):
			if not f.ends_with(".glb"):continue
			var s:=ResourceLoader.load(folder+"/"+f,"PackedScene") as PackedScene
			if s==null:
				ck(false,"actor "+f+" could not be loaded")
				continue
			var actor:=s.instantiate()
			ck(actor.find_children("*","MeshInstance3D",true,false).size()>0,"real mesh "+f)
			actor.free()
			actors+=1
			s=null
	ck(actors>=10,"runtime character coverage "+str(actors))
	var g=load("res://main.tscn").instantiate()
	root.add_child(g); current_scene=g
	await process_frame
	await process_frame
	ck(g.missing.is_empty(),"gallery missing "+str(g.missing))
	var seen:Array[int]=[]
	for i in 10:
		g._set_directory(true)
		hit(g,KEY_0 if i==9 else KEY_1+i)
		await process_frame
		ck(g.slot==g.ROOM_ORDER[i],"directory stop "+str(i+1)+" actual="+str(g.slot))
		seen.append(g.slot)
	g._load_room(1)
	hit(g,KEY_F4,true)
	var save:=ConfigFile.new()
	ck(save.load("user://gallery_compositions.cfg")==OK and save.has_section("gallery_01"),"F4 camera bookmark")
	g.walk._store_settings()
	ck(FileAccess.file_exists("user://cliff-controls.cfg"),"settings path")
	var folder:String=g.viewer._save_dir()
	ck(folder.is_absolute_path() and not folder.begins_with(OS.get_executable_path().get_base_dir()+"/"),"photo location")
	var photo:=Image.create(11,7,false,Image.FORMAT_RGBA8)
	photo.fill(Color("#803822"));photo.set_pixel(0,0,Color("#1a9933"))
	var file:String=g.viewer._write_photo(photo,Vector2i(11,7),folder.path_join("V12-写真校验.png"))
	ck(file!="" and FileAccess.file_exists(file),"PNG writer")
	if file!="":
		var back:=Image.load_from_file(file)
		ck(back!=null and back.get_size()==Vector2i(11,7) and back.get_data()==photo.get_data(),"PNG pixel round-trip")
	var source:String=g.viewer._save_dir()
	print("V12_DIST_QA ",JSON.stringify({"actors":actors,"rooms":seen,"settings":ProjectSettings.globalize_path("user://cliff-controls.cfg"),"png":file,"photo_directory":source,"failures":fails}))
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if fails.is_empty() else 1)
