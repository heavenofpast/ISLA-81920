extends Node3D
## ISLA · 81920 / 潮汐美术馆
## The interconnected galleries coexist in a single World3D. Location detection changes
## captions and score only. The walking controller is never moved by a threshold.
const ROOMS := ["初见艾拉","搭档初成","衣装百态","温室茶叙","寻常日子","记忆回廊","星光留影","黄昏游园","潮声未歇","纸上艾拉"]
const ROOM_ORDER := [1,2,3,10,4,5,6,7,8,9]

func room_number(id:int)->int:
    return ROOM_ORDER.find(id)+1

const LIGHTS := ["晨曦","午后","黄昏","深夜"]
const LIGHT_RECIPE := ["晨雾","西风初明","东窗薄光","午后","斜照花房","午后侧逆光","金色潮线","落日背光","余晖侧影","深夜","月映海崖","星窗"]
const SLOT_RECIPE := [0,2,3,4,5,6,9,6,10,2]
# F3 postcards are photographic readings of the real exhibits. Each card
# temporarily borrows a light preset; no images, substitutions or teleports.
const CARDS := [
    ["钟窗与晚霞",Vector3(0,23.81,-10),Vector3(0,23.37,0),22.,7],
    ["转身之前",Vector3(37.99,19.57,-0.33),Vector3(39.255,19.36,-1.767),26.,2],
    ["抬手拢发",Vector3(39.865,17.012,23.6),Vector3(40.795,16.891,24.92),28.,3],
    ["留给你的座位",Vector3(7.882436,13.644,26.477244),Vector3(7.291534,13.476,27.874428),27.,4],
    ["一页未完的薄荷笔记",Vector3(-23.17,11.624,26.209),Vector3(-23.486,11.472,27.75),31.,5],
    ["回望十三扇窗",Vector3(-26.86,9.75,52.38),Vector3(-24.55,9.34,54.784),38.,6],
    ["星幕上的弯月",Vector3(-29.247,6.839,85.271),Vector3(-30.42,6.741,88.6),39.,9],
    ["和她一起看海",Vector3(8.48,3.47,78.32),Vector3(7.054,3.228,79.592),32.,6],
    ["海平线上的时间",Vector3(38.68,1.24,87),Vector3(43,1.26,87),45.,10],
    ["从画廊回望",Vector3(24.6,16.8,18.2),Vector3(20,16.2,15.4),45.,2],
]
const PRINT_SIZE:=Vector2i(3840,2160)
const CLIFF = preload("res://cliff.gd")
const WALK = preload("res://walk_controller.gd")
const VISITOR_UI = preload("res://visitor_ui.gd")
const SOUND = preload("res://assets/audio/gallery_sound.gd")
const FOOTFALL = preload("res://footfall.gd")
const SELECTION := 0.68
const WHEEL_BOARD := Vector3(0,2,74)
const WHEEL_CLOCK = preload("res://wheel_coach.gd")
const WHEEL_TIME := WHEEL_CLOCK.LAP
const LIFT_STOPS := CLIFF.STOPS

var coast
var interiors
var memories
var viewer
var walk
var hud
var sound
var passage
var steps
var eye:Camera3D
var tour:Camera3D
var model:Node3D
var scene_bank:Dictionary={}
var exhibit_nodes:Dictionary={}
var exhibits:Dictionary={}
var exhibit_heights:Dictionary={}
var exhibit_files:Dictionary={}
var items:Array[Dictionary]=[]
var spots:Dictionary={}
var arrivals:Dictionary={}
var paths:Dictionary={}
var anchor:=Vector3.ZERO
var slot:=0
var atmosphere:=0
var recipe:=0
var manual_sky:=false
var spot_idx:=-1
var clean:=false
var muted:=false
var low_preview:=false
var state:="walk"
var near:Dictionary={}
var missing:Array[String]=[]
var reserved_input:=false
var _scan_wait:=0.0
var _digit_timer:=0.
var _spectator_angles:=Vector2.ZERO
var _look_spot:Dictionary={}
var _wheel_clock:=WHEEL_CLOCK.new()
var _wheel_has_isla:=false
# Coordinates below are metres on the upright moving coach, not in the world.
# Each side seat occupies x=[.617,1.03] or its mirror. The usable aisle
# leaves a visitor radius, the seated character's knees, and both end panes clear.
const COACH_MIN:=Vector2(-.40,-.72)
const COACH_MAX:=Vector2(.26,.72)
var _coach_pos:=Vector2(-.40,.06)
var _coach_velocity:=Vector2.ZERO
var _coach_stand:=0.0
var _coach_seated:=true
var _last_primary_frame:=-3
var _wheel_entry_eye:=Vector3.ZERO
var _wheel_entry_basis:=Basis.IDENTITY
var _wheel_return_feet:=Vector3.ZERO
var _wheel_optics:=55.
var _lift_from:=0
var _lift_to:=0
var _lift_pos:=0.
var _lift_sec:=0.
var _lift_duration:=1.
var _photo_busy:=false
var _saved_card_light:=Vector2i(-1,0)
var _composition_restore_room:=0
var _composition_restore_interior:Dictionary={}
var _setting_up:=true
var _shutting_down:=false
var _last_room:=1
var _unload_lock:=false
var _body_root:Node3D
var _objects_root:Node3D
var _hashes:Dictionary={}
var _fallback_from_spot:=false
var _detail_active:Dictionary={}
var _detail_in_place:=false
var _motion_player:AnimationPlayer
var _motion_room:=0
var _terminal_quiet:=true
var _animated_drawer:Node3D
var _drawer_home:Vector3
var _drawer_travel:Tween
var _last_reveal:=-1

func _ready() -> void:
    get_tree().auto_accept_quit=false
    RenderingServer.set_default_clear_color(Color("#172939"))
    _body_root=Node3D.new()
    _body_root.name="SightlineCollisions"
    add_child(_body_root)
    _objects_root=Node3D.new()
    _objects_root.name="SculptureCollection"
    add_child(_objects_root)
    for r in ROOM_ORDER:
        exhibits[r]=[]
        spots[r]=[]
        paths[r]=[]
    walk=WALK.new()
    walk.name="Visitor"
    add_child(walk)
    eye=walk.camera
    eye.fov=55.
    eye.make_current()
    tour=Camera3D.new()
    tour.name="SeatedObserver"
    tour.fov=50.
    tour.near=.028
    tour.far=500.
    add_child(tour)
    viewer=load("res://viewer.gd").new()
    viewer.name="PortraitStudio"
    add_child(viewer)
    viewer.connect("viewer_closed",_exit_view)
    sound=SOUND.new()
    sound.name="GallerySound"
    add_child(sound)
    steps=FOOTFALL.new()
    steps.name="Footsteps"
    add_child(steps)
    hud=VISITOR_UI.new()
    hud.name="Wayfinding"
    add_child(hud)
    hud.setup(self)
    walk.notice.connect(hud.notice)
    passage=CLIFF.new()
    passage.name="TheCliffs"
    add_child(passage)
    passage.build(self)
    coast=load("res://coast.gd").new()
    coast.name="Headland"
    add_child(coast)
    coast.build(self)
    passage.settle_on_rocks(coast)
    var hero:=statue(1,"isla",Vector3(0,18.11,0),0.,4.,"艾拉的工作制服","侧光照亮了银色双马尾。从水池对面看，深色内衬上还看得见两道橙边。")
    var pier:=statue(8,"isla_pier",Vector3(7,2,79),180.,1.,"海风之后","她把手搭在木栏上。从这里看，海风是对着岸吹的。")
    var tide_asset:="isla_tide_view" if ResourceLoader.exists("res://assets/character/isla_tide_view.glb","PackedScene") else "isla_tide"
    var tide:=statue(9,tide_asset,Vector3(43,.15,87),90.,1.,"海平线","坐在她身边，月亮和那一排数字都映在水上。")
    if hero:coast.set_sculpture(1,hero)
    if pier:coast.set_sculpture(8,pier)
    if tide:coast.set_sculpture(9,tide)
    for r in [1,8,9]:
        for mark in coast.get_spots(r):
            spot(r,mark.name,mark.eye,mark.focus,float(mark.get("fov",49.)))
    var clock_study:=preload("res://clock_study.gd").new()
    add_child(clock_study)
    clock_study.install(self)
    interiors=load("res://interiors.gd").new()
    interiors.name="LivingExhibition"
    add_child(interiors)
    interiors.build(self)
    var studio_controls:=preload("res://studio_controls.gd").new()
    studio_controls.name="StudioControls"
    add_child(studio_controls)
    studio_controls.install(self)
    memories=load("res://memories.gd").new()
    memories.name="MemoryWalk"
    add_child(memories)
    memories.build(self)
    memories.connect("archive_closed",_exit_view)
    if ResourceLoader.exists("res://paper_gallery.gd"):
        var paper:Node3D=load("res://paper_gallery.gd").new()
        paper.name="PaperGallery"
        add_child(paper)
        paper.build(self)
    item(8,Vector3(0,3.38,73.81),"乘坐摩天轮","走到站台黄线内，按 Q 登舱。想下车时，按 Q 就能回到站台。",{"wheel":true,"radius":2.4})
    arrival(1,Vector3(0,22.25,-10),Vector3(0,coast.WINDOW.y,0))
    arrival(8,Vector3(4.32,2,82.24),Vector3(7.4,3.37,76.91))
    arrival(9,Vector3(37.45,.15,87),Vector3(43,1.43,87))
    # Useful even without a sign: return route ends just below the summit.
    spot(8,"从海上看崖顶",Vector3(-4.56,3.69,49.44),Vector3(-.60,20.7,7.8),41.)
    spot(8,"沿着栈道",Vector3(-6.50,3.70,26.8),Vector3(-5.61,9.12,60.9),53.)
    _load_room(1)
    _set_capture(true)
    _setting_up=false
    print("EXHIBITION_READY rooms=",arrivals.size()," items=",items.size()," assets=",scene_bank.size()," missing=",missing)
    if not missing.is_empty(): hud.notice("有展品未载入，请完整解压原始安装包。",6.)

func solid(center:Vector3, size:Vector3, yaw:float=0.) -> StaticBody3D:
    var body:=StaticBody3D.new()
    body.collision_layer=1
    body.collision_mask=0
    body.position=center
    body.rotation.y=deg_to_rad(yaw)
    var piece:=CollisionShape3D.new()
    var box:=BoxShape3D.new()
    box.size=size.abs().max(Vector3.ONE*.01)
    piece.shape=box
    body.add_child(piece)
    _body_root.add_child(body)
    return body

func statue(room:int,file:String,feet:Vector3,yaw_deg:float=0.,factor:float=1.,caption:String="",text:String="") -> Node3D:
    var path:String="res://assets/character/"+file.trim_suffix(".glb")+".glb"
    if not ResourceLoader.exists(path,"PackedScene"):
        missing.append(path)
        push_error("Missing static artwork: "+path)
        return null
    if not scene_bank.has(path): scene_bank[path]=load(path)
    var art:Node3D=scene_bank[path].instantiate() as Node3D
    art.name="%02d_%s" % [room,file]
    art.position=feet
    art.rotation.y=deg_to_rad(yaw_deg)
    for player:AnimationPlayer in art.find_children("*","AnimationPlayer",true,false):
        player.autoplay=""
        player.stop()
    art.scale=Vector3.ONE*factor
    _objects_root.add_child(art)
    viewer.style_exhibit(art)
    var focal:=Vector3(0,1.26,0)
    var skin:=art.find_child("Eye_RubyIris",true,false) as MeshInstance3D
    if skin:focal=art.to_local(skin.to_global(skin.get_aabb().get_center()))
    for n:MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
        n.visibility_range_end=155. if room==1 else (68. if room==4 or room==5 else 44.)
        n.visibility_range_end_margin=2.
    var radius:=1.92 if room==1 else .18*factor
    var body:=StaticBody3D.new()
    body.name="Base_"+art.name
    body.collision_layer=1
    body.collision_mask=0
    var cylinder:=CylinderShape3D.new()
    cylinder.radius=radius
    cylinder.height=maxf(1.25,focal.y*factor+.12)
    var cs:=CollisionShape3D.new()
    cs.shape=cylinder
    body.add_child(cs)
    body.position=feet+Vector3.UP*(cylinder.height*.5-.04)
    _body_root.add_child(body)
    exhibits[room].append(art)
    if not exhibit_nodes.has(room):
        exhibit_nodes[room]=art
        exhibit_heights[room]=cylinder.height
    exhibit_files[art]=file
    var point:Vector3=art.to_global(focal*.74)
    item(room,point,caption if not caption.is_empty() else "艾拉 · "+ROOMS[room-1],text,
        {"statue":art,"radius":15.30 if room==1 else 4.6,"file":file,"iris":art.to_global(focal)})
    return art

func item(room:int,point:Vector3,cap:String,text:String,extra:Dictionary={}) -> void:
    var info:={"room":room,"point":point,"title":cap,"text":text,"radius":2.85}
    info.merge(extra,true)
    items.append(info)

func motion_exhibit(room:int, art:Node3D, point:Vector3, title:String, hint:String, clip:String) -> void:
    if not is_instance_valid(art):return
    for player:AnimationPlayer in art.find_children("*","AnimationPlayer",true,false):
        if not player.has_animation(clip):continue
        item(room,point,title,"",{"action":_play_motion.bind(player,clip,room),"action_hint":hint,"radius":2.3})
        return

func _stop_motion()->void:
    var last:=_motion_player
    _motion_player=null
    _motion_room=0
    if is_instance_valid(last):
        if not last.current_animation.is_empty():last.seek(0.,true)
        last.stop()

func _play_motion(player:AnimationPlayer, clip:String, room:int)->String:
    if not is_instance_valid(player):return ""
    if _motion_player==player and player.is_playing():
        _stop_motion()
        return ""
    _stop_motion()
    _motion_player=player
    _motion_room=room
    player.play(clip)
    player.seek(0.,true)
    return ""

func spot(room:int,cap:String,from:Vector3,focus:Vector3,fov:float=49.) -> void:
    if not from.is_equal_approx(focus):
        spots[room].append({"name":cap,"eye":from,"focus":focus,"fov":clampf(fov,14.,86.)})

func route(room:int,p:Vector3) -> void:
    paths[room].append(p)

func arrival(room:int,feet:Vector3,focus:Vector3) -> void:
    arrivals[room]={"feet":feet,"focus":focus}

func _set_capture(on:bool) -> void:
    if DisplayServer.get_name()!="headless":
        Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

func _set_state(label:String, at_current_view:=false) -> void:
    if _saved_card_light.x>=0:
        manual_sky=bool(_saved_card_light.y)
        _set_recipe(_saved_card_light.x)
        _saved_card_light.x=-1
    if not _composition_restore_interior.is_empty():
        var previous:=_composition_restore_interior
        var was_room:=_composition_restore_room
        _composition_restore_interior={}
        _composition_restore_room=0
        if is_instance_valid(interiors):interiors.restore_bookmark(was_room,previous)
    if state=="wheel" and label!="wheel":
        _wheel_clock.reset()
        coast.set_board_pose(0.,0.)
        coast.release_wheel_isla()
    if state in ["note","seat"] and label!=state:
        _drawer_close()
    _detail_active={}
    state=label
    _detail_in_place=label=="note" and at_current_view
    walk.set_controls_active(state=="walk")
    if label=="walk" or _detail_in_place: eye.make_current()
    elif label in ["spot","note","seat","wheel","riding"]: tour.make_current()
    hud.mode(label,clean)
    if label not in ["viewer","archive"]:
        _set_capture(label not in ["directory","lift"])
    hud.prompt("")
    near={}
    _scan_wait=0.

func _load_room(id:int) -> void:
    var r:=clampi(id,1,10)
    if not arrivals.has(r):
        push_error("Missing arrival: "+str(r))
        return
    _set_state("walk")
    var pos:Dictionary=arrivals[r]
    if id==0:
        _place(Vector3(0,22.25,-17.372),Vector3(0,23.65,0))
    else:_place(pos.feet,pos.focus)
    _activate(r,true)
    eye.fov=55.
    if id==0:hud.notice("沿着灯往前。左手边有一条下行弧坡。",4.)
    eye.make_current()

func _place(feet:Vector3, focus:Vector3) -> void:
    var p:Vector3=feet+Vector3.UP*walk.eye_height
    walk.bind_room(Callable(),p,focus)
    steps.reset(feet)

func _activate(id:int,quiet:=false) -> void:
    if id==slot and not quiet:return
    if id!=_motion_room:_stop_motion()
    _last_room=slot
    slot=id
    model=exhibit_nodes.get(slot)
    anchor=model.global_position if is_instance_valid(model) else Vector3.ZERO
    spot_idx=-1
    if not manual_sky:_set_recipe(SLOT_RECIPE[slot-1])
    hud.location(room_number(slot),ROOMS[slot-1],"","")
    if is_instance_valid(sound):sound.set_room(3 if slot==10 else slot)
    if not quiet and slot==8 and _last_room==7:
        hud.notice("摩天轮在栈桥前方，往右可以直接走向浅水。",4.)

func _set_recipe(index:int) -> void:
    recipe=posmod(index,12)
    atmosphere=floori(recipe/3.)
    coast.set_atmosphere(atmosphere)
    if is_instance_valid(interiors) and interiors.has_method("set_scene_light"):interiors.set_scene_light(atmosphere)
    if viewer.has_method("set_museum_light"):viewer.set_museum_light(atmosphere)
    var angle:float=[0.,-55.,54.][recipe%3]
    coast.set_key_angle(angle)
    viewer.set_museum_key_angle(angle)
    hud.light(recipe,LIGHT_RECIPE[recipe],manual_sky)

func _apply_light(index:int) -> void:
    _set_recipe(3*posmod(index,4))

func _manual_light(detail:bool=false) -> void:
    manual_sky=true
    if detail:_set_recipe(floori(recipe/3.)*3+posmod(recipe+1,3))
    else:_apply_light(atmosphere+1)
    hud.notice("%s   /   %s     ·     Y 恢复随展区变化" % [LIGHTS[atmosphere],LIGHT_RECIPE[recipe]])

func _exit_view() -> void:
    if _shutting_down:return
    _last_primary_frame=Engine.get_process_frames()
    _set_state("walk")
    sound.set_studio(false)
    sound.set_muted(muted)

func _enter_view(target:Node3D=null) -> void:
    var sculpture:Node3D=target if is_instance_valid(target) else model
    if not is_instance_valid(sculpture):return
    _set_state("viewer")
    if slot==7:sound.set_studio(true)
    viewer.open_exhibit(sculpture,slot)

func _set_directory(value:bool) -> void:
    _set_state("directory" if value else "walk")
    if value:hud.directory_open(slot)

func _open_memory(ep:int) -> void:
    _set_state("archive")
    sound.set_muted(true)
    memories.open_archive(ep)

func _interact(selected:Dictionary={}) -> void:
    var part:Dictionary=selected if not selected.is_empty() else near
    if part.is_empty():return
    var action:Callable=part.get("action",Callable())
    if action.is_valid():
        var response:Variant=action.call()
        if response is String and not response.is_empty():hud.notice(response)
        return
    if part.has("episode"):
        _open_memory(int(part.episode))
    elif part.has("lift"):
        _lift_from=int(part.lift)
        passage.set_car_y(LIFT_STOPS[_lift_from].floor)
        _set_state("lift")
        hud.lift_open(_lift_from)
    elif part.has("wheel"):
        _start_wheel()
    elif part.has("statue"):
        _enter_view(part.statue)
    elif part.get("type","") in ["telescope","seat"] or (part.get("keep_focus",false) and part.has("eye")):
        _study_item(part)
    else:_browse_item(part)

func _inspect_target(part:Dictionary)->void:
    if part.is_empty():return
    if part.has("episode"):_open_memory(int(part.episode))
    elif part.get("type","")=="telescope" or (part.get("keep_focus",false) and part.has("eye") and part.get("type","")!="seat"):
        _study_item(part)
    elif part.get("view_wall_art",false):
        _use_feature(part)
    else:
        _browse_item(part)

func _orbit_target(part:Dictionary)->void:
    if part.has("statue") and is_instance_valid(part.statue):_enter_view(part.statue)
    elif part.has("object") and is_instance_valid(part.object):_orbit_item(part)

func _operate_target(part:Dictionary)->void:
    if part.is_empty() or part.get("view_wall_art",false):return
    if part.has("feature_action"):_use_feature(part)
    elif part.has("action") or part.has("lift") or part.has("wheel") or part.get("type","")=="seat":_interact(part)

func _operate_label(part:Dictionary)->String:
    if part.get("view_wall_art",false):return ""
    if part.has("feature_action"):return str(part.get("feature_label","操作"))
    if part.has("action"):return str(part.get("action_hint","操作"))
    if part.has("wheel"):return "登舱"
    if part.has("lift"):return "乘梯"
    if part.get("type","")=="seat":return "坐下"
    return ""

func _focus_help(part:Dictionary)->String:
    var options:PackedStringArray=[]
    if part.has("statue"):options.append("E 鉴赏艾拉")
    elif part.has("object"):options.append("E 环绕实物")
    options.append("F "+("看故事" if part.has("episode") else ("看画" if part.get("view_wall_art",false) else ("瞄准" if part.get("type","")=="telescope" else "查看"))))
    var use:=_operate_label(part)
    if not use.is_empty():options.append("Q "+use)
    return "　　".join(options)

func _browse_item(part:Dictionary) -> void:
    # Reading information does not move the visitor or take over their lens.
    _set_state("note",true)
    _detail_active=part
    _drawer_open(part)
    var help:="F / Esc 返回"
    if part.has("statue"):help="E 鉴赏艾拉    "+help
    elif part.has("object") and is_instance_valid(part.object):help="E 环绕实物    "+help
    var use:=_operate_label(part)
    if not use.is_empty():help="Q "+use+"    "+help
    hud.card(part.title,part.text,help)

func _orbit_item(part:Dictionary)->void:
    if not part.has("object") or not is_instance_valid(part.object):return
    _set_state("viewer")
    viewer.open_object(part.object,str(part.get("artifact_title",part.title)),str(part.get("artifact_note",part.text)))

func _drawer_open(part:Dictionary)->void:
    if not part.has("drawer") or not is_instance_valid(part.drawer):return
    if _drawer_travel and _drawer_travel.is_valid():_drawer_travel.kill()
    _animated_drawer=part.drawer
    if not _animated_drawer.has_meta("rest"):
        _animated_drawer.set_meta("rest",_animated_drawer.position)
    _drawer_home=_animated_drawer.get_meta("rest")
    var target:Vector3=_drawer_home+part.open_offset
    _drawer_travel=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _drawer_travel.tween_property(_animated_drawer,"position",target,.47)

func _drawer_close()->void:
    if not is_instance_valid(_animated_drawer):return
    if _drawer_travel and _drawer_travel.is_valid():_drawer_travel.kill()
    _drawer_travel=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _drawer_travel.tween_property(_animated_drawer,"position",_drawer_home,.34)
    _animated_drawer=null

func _study_item(part:Dictionary) -> void:
    var pos:Vector3=part.point
    var here:Vector3=walk.get_eye_position()
    var local_cam:Vector3=here.move_toward(pos,maxf(0.,here.distance_to(pos)-.82))
    var from:Vector3=part.get("eye",local_cam)
    var to:Vector3=part.get("focus",pos)
    var seat:bool=part.get("type","")=="seat"
    _set_state("seat" if seat else "note")
    _detail_active=part
    _drawer_open(part)
    tour.fov=clampf(part.get("fov",51. if seat else 39.),14.,86.)
    _look_spot={"eye":from,"focus":to}
    _spectator_angles=Vector2.ZERO
    _point_camera(from,to)
    if seat and part.has("coast_listener") and is_instance_valid(sound):
        # E moves this observation to the authored chair, but must not move
        # the visitor. Evaluate the acoustic listener there until standing.
        sound.set_quiet_weight(_coast_quiet(part.coast_listener))
    var help:="移动鼠标看四周   ·   Q / Esc 起身" if seat else "鼠标环视    滚轮变焦    F / Esc 返回"
    if part.get("type","")=="telescope":help="鼠标瞄准    滚轮调焦    E 看镜筒    F / Esc 退出"
    elif part.has("object"):help="E 环绕实物    "+help
    hud.card(part.title,part.text,help)

func _postcard() -> void:
    if _saved_card_light.x>=0:
        _set_state("walk")
        return
    if state not in ["walk","spot"]:return
    var c:Array=CARDS[slot-1]
    _set_state("spot")
    _saved_card_light=Vector2i(recipe,1 if manual_sky else 0)
    _look_spot={"eye":c[1],"focus":c[2],"fov":c[3]}
    tour.fov=c[3]
    _spectator_angles=Vector2.ZERO
    _point_camera(_look_spot.eye,_look_spot.focus)
    manual_sky=false
    _set_recipe(c[4])
    hud.card("%02d   /   明信片     %s" % [room_number(slot),c[0]],"",
        "滚轮变焦    T 换光    Shift + P 保存 4K    F3 / Esc 返回")

func _print_frame(source:Camera3D) -> SubViewport:
    # A single-use window into the current gallery, with a 16:9 gate independent
    # of the user's screen and travel render scale.  Never resize the main window
    # or copy the visitor HUD. No animation or alteration of artwork is involved.
    var v:=SubViewport.new()
    v.name="GalleryPrint"
    v.gui_disable_input=true
    v.size=PRINT_SIZE
    v.render_target_update_mode=SubViewport.UPDATE_DISABLED
    v.msaa_3d=Viewport.MSAA_DISABLED
    v.world_3d=get_world_3d()
    add_child(v)
    var c:=Camera3D.new()
    c.keep_aspect=source.keep_aspect
    c.set_perspective(source.fov,source.near,source.far)
    c.cull_mask=source.cull_mask
    c.h_offset=source.h_offset
    c.v_offset=source.v_offset
    c.environment=source.environment
    v.add_child(c)
    c.global_transform=source.global_transform
    c.make_current()
    return v

func _cycle_spot(step:=1) -> void:
    var options:Array=spots[slot]
    if options.is_empty():return
    spot_idx=posmod((0 if step<0 and spot_idx<0 else spot_idx)+step,options.size())
    _look_spot=options[spot_idx]
    _set_state("spot")
    tour.fov=_look_spot.get("fov",49.)
    _detail_active=_scope_at_view(_look_spot.eye)
    _spectator_angles=Vector2.ZERO
    _point_camera(_look_spot.eye,_look_spot.focus)
    hud.card("%02d   /   %02d     %s" % [spot_idx+1,options.size(),_look_spot.name],"","R 下一处    Shift + R 上一处    滚轮变焦    F / Esc 返回")

func _point_camera(from:Vector3,aim:Vector3) -> void:
    var direction:Vector3=(aim-from).normalized()
    if direction.is_zero_approx():direction=Vector3.FORWARD
    var yaw:float=atan2(-direction.x,-direction.z)+_spectator_angles.x
    var pitch:float=clampf(asin(clampf(direction.y,-1.,1.))+_spectator_angles.y,-1.548,1.548)
    tour.global_transform=Transform3D(Basis.from_euler(Vector3(pitch,yaw,0)),from)

func _start_wheel() -> void:
    if state!="walk" or slot!=8:return
    var feet:Vector3=walk.global_position
    if absf(feet.x)>.78 or absf(feet.y-WHEEL_BOARD.y)>.35 or feet.z<73.39 or feet.z>75.55:
        hud.notice("走到站台黄线内，再按 Q 登舱。",2.2)
        return
    _wheel_return_feet=feet
    _wheel_entry_eye=eye.global_position
    _wheel_entry_basis=eye.global_basis.orthonormalized()
    _wheel_optics=eye.fov
    _spectator_angles=Vector2.ZERO
    _coach_seated=true
    _coach_stand=0.0
    _coach_pos=Vector2(-.40,.06)
    _coach_velocity=Vector2.ZERO
    _wheel_clock.begin()
    _set_state("wheel")
    tour.fov=_wheel_optics
    _wheel_has_isla=coast.seat_wheel_isla(24,Callable(viewer,"style_exhibit"))
    _wheel_pose()
    hud.ride("摩天轮","WASD 在舱内走动　 鼠标环视　 R 坐回艾拉对面　 Q / Esc 随时回站台")

func _wheel_tick(delta:float)->void:
    var finished:=_wheel_clock.tick(delta)
    coast.set_board_pose(_wheel_clock.phase,_wheel_clock.door_amount())
    coast.set_wheel_angle(_wheel_clock.outer_phase)
    if state!="wheel":return
    if finished:
        _wheel_leave()
        return
    var axes:=Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)), int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W)))
    _wheel_walk_step(axes,delta)
    _wheel_pose()

func _wheel_walk_step(axes:Vector2,dt:float)->void:
    var seated_direction:Vector3=(Vector3(.748,1.108,.012)-coast.WHEEL_VISITOR_EYE).normalized()
    var yaw:=atan2(-seated_direction.x,-seated_direction.z)+_spectator_angles.x
    var direction:=Vector3(axes.x,0.,axes.y).limit_length(1.).rotated(Vector3.UP,yaw)
    if not axes.is_zero_approx():_coach_seated=false
    if _coach_seated:
        _coach_velocity=Vector2.ZERO
    else:
        var wish:=Vector2(direction.x,direction.z)*1.05
        _coach_velocity=_coach_velocity.move_toward(wish,dt*(7.5 if axes.is_zero_approx() else 5.5))
        _coach_pos=(_coach_pos+_coach_velocity*dt).clamp(COACH_MIN,COACH_MAX)
    _coach_stand=move_toward(_coach_stand,0.0 if _coach_seated else 1.0,dt*2.9)

func _wheel_pose()->void:
    var base:Vector3=coast.cabin_floor(24)
    var seat:Vector3=coast.WHEEL_VISITOR_EYE
    var direction:Vector3=(Vector3(.748,1.108,.012)-seat).normalized()
    var weight:=smoothstep(0.,1.,_coach_stand)
    var standing:=Vector3(_coach_pos.x,clampf(walk.eye_height,1.05,1.91),_coach_pos.y)
    var eye_local:=seat.lerp(standing,weight)
    # Fixed direction, not a tracking camera: turning and stepping never 
    # drags the eye back to the character or through the cabin glass.
    _point_camera(base+eye_local,base+eye_local+direction)
    walk.global_position=base+(Vector3(coast.WHEEL_VISITOR_FEET).lerp(Vector3(_coach_pos.x,0.,_coach_pos.y),weight))
    hud.ride_value(clampf(_wheel_clock.phase/360.,0.,1.),"离地 %.1f 米" % maxf(0.,base.y-WHEEL_BOARD.y))

func _wheel_leave() -> void:
    _set_state("walk")
    _place(_wheel_return_feet,_wheel_return_feet+Vector3.UP*walk.eye_height-_wheel_entry_basis.z)
    eye.fov=_wheel_optics
    hud.notice("回到栈桥   /   沿暖色灯柱走向潮声未歇。",2.6)

func choose_lift(to:int) -> void:
    if state!="lift":return
    if to<0 or to>=3 or to==_lift_from:
        _set_state("walk")
        return
    _lift_to=to
    _lift_sec=0.
    _lift_duration=1.2+absf(float(LIFT_STOPS[_lift_from].floor)-float(LIFT_STOPS[_lift_to].floor))*.34
    _set_state("riding")
    _spectator_angles=Vector2.ZERO
    tour.fov=62.
    hud.ride("玻璃升降梯   /   "+LIFT_STOPS[to].name,"鼠标环视   ·   Q 直接抵达   ·   Esc 原站下梯")
    _ride_lift()

func _ride_lift() -> void:
    var t:=clampf(_lift_sec/_lift_duration,0.,1.)
    _lift_pos=lerpf(LIFT_STOPS[_lift_from].floor,LIFT_STOPS[_lift_to].floor,smoothstep(0.,1.,t))
    passage.set_car_y(_lift_pos)
    var p:Vector3=passage.LIFT+Vector3.UP*(_lift_pos+1.56)
    _point_camera(p,p+Vector3(-.86,-.22,1.8))
    hud.ride_value(t,"高度   %.1f m" % _lift_pos)

func _finish_lift(dest:int) -> void:
    var stop:Dictionary=LIFT_STOPS[dest]
    passage.set_car_y(stop.floor)
    _set_state("walk")
    _place(stop.feet,stop.away)
    _activate(stop.room,true)
    hud.notice("已抵达    "+stop.name,2.8)

func toggle_terminal_audio() -> String:
    _terminal_quiet=not _terminal_quiet
    if is_instance_valid(sound):
        sound.set_terminal_quiet(_terminal_quiet)
    return "已调低环境音量。" if _terminal_quiet else "恢复原来的音量。"

func _coast_quiet(pos:Vector3) -> float:
    if pos.y>3. or pos.z<84.4 or pos.z>100.:return 0.
    var along:=smoothstep(20.8,29.6,pos.x)
    if pos.x>22.65 and pos.x<29.1 and pos.z>89.375:
        var edge:=minf(smoothstep(22.65,23.15,pos.x),1.-smoothstep(28.7,29.1,pos.x))
        along=maxf(along,edge*smoothstep(89.375,92.75,pos.z)*.92)
    return along

func _curtain_quiet(pos:Vector3)->float:
    if pos.x< -31.69 or pos.x> -26.31 or pos.z<=70. or pos.z>=79.:return 0.
    var floor_y:=lerpf(8.25,5.5,(pos.z-70.)/9.)
    if absf(pos.y-floor_y)>1.61:return 0.
    var wall_falloff:=smoothstep(-31.69,-31.32,pos.x)*(1.-smoothstep(-26.68,-26.31,pos.x))
    return wall_falloff*smoothstep(70.,72.41,pos.z)*(1.-smoothstep(76.69,79.,pos.z))

func _physics_process(delta:float) -> void:
    if _setting_up or _shutting_down:return
    if state!="walk":return
    var p:Vector3=walk.global_position
    if p.y < -1.25:
        _load_room(slot)
        hud.notice("已返回本展区入口")
        return
    if is_instance_valid(sound):
        sound.set_quiet_weight(_coast_quiet(p))
        sound.set_shelter_duck(_curtain_quiet(p))
    var place:int=passage.locate(p,slot)
    if place!=slot:_activate(place)
    if not muted:steps.update_surface(p,walk.is_on_floor(),passage.medium(p),walk.velocity.length())
    _scan_wait-=delta
    if _scan_wait>0.:return
    _scan_wait=.07
    near=_pick_target()
    var prompt:=""
    if not near.is_empty():
        prompt="%s　/　%s" % [near.title,_focus_help(near)]
    elif p.y<4. and p.z>10. and p.z<63. and absf(p.x+6.5)<2.7:
        prompt="崖壁升降梯   %d m      /      游乐园   %d m" % [roundi(p.z-11.),roundi(64.-p.z)]
    if near.is_empty() and is_instance_valid(model):
        prompt+=("　　" if not prompt.is_empty() else "")+"E 鉴赏本厅艾拉"
    hud.prompt(prompt)

func _visible_target(t:Dictionary,src:Vector3,dst:Vector3)->bool:
    var ray:=PhysicsRayQueryParameters3D.create(src,dst,1)
    var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
    if hit.is_empty():return true
    # Glass cases use the same protective box as an occupied plinth. Permit
    # the final centimetres inside that case, never a different room or wall.
    if t.has("statue"):
        if is_instance_valid(hit.collider) and str(hit.collider.name)=="Base_"+str(t.statue.name):return true
    var tolerance:=.56
    if t.has("object") and is_instance_valid(t.object) and t.object.has_meta("source_mesh_count"):
        tolerance=1.105
    return hit.position.distance_to(dst)<=tolerance

func _pick_target() -> Dictionary:
    # Angular priority instead of nearest-object selection. A statue behind
    # a small hand-held exhibit must not swallow a closer inspection prompt.
    var src:Vector3=eye.global_position
    var user:Vector3=walk.get_eye_position()
    var direction:Vector3=-eye.global_basis.z
    var best:Dictionary={}
    var highest:float=-INF
    for t:Dictionary in items:
        # A physical object in a connector may belong to both of its adjacent
        # rooms without doubling the object or defeating room hysteresis.
        if t.room!=slot and int(t.get("shared_room",0))!=slot and not (t.has("lift") or t.has("wheel")):continue
        var v:Vector3=t.point-user
        var d:=v.length()
        if t.has("floor_reach"):
            # Low coastal pieces have the same practical reach across all
            # supported eye heights. The normal aim and occlusion tests below
            # still use the actual camera/player eye; other exhibits are unchanged.
            var reach:Vector2=t.floor_reach
            if Vector2(v.x,v.z).length_squared()>reach.x*reach.x or absf(v.y)>reach.y:continue
        elif d>float(t.radius):continue
        var off:Vector3=t.point-src
        var delta:=direction.dot(off.normalized())
        var angle:float=.83 if d>.88 else .47
        if t.has("statue"):
            var q:Vector3=t.iris-src
            delta=maxf(delta,direction.dot(q.normalized()))
            angle=.80
        var boost:=0.
        if t.has("lift") or t.has("wheel"):
            angle=.40 if d>1.4 else -.95
            boost=.26
        elif t.get("type","")=="seat":boost=.014
        if delta<angle:continue
        var score:float=delta-.036*d+boost
        if slot==9 and (t.has("floor_reach") or t.get("type","")=="seat"):
            # From the shoulder camera the two adjacent bench reticles can
            # overlap. When centred, prefer the one actually aimed at, not
            # the seat's generic proximity bonus. Keep assisted aim at edges.
            score=lerpf(score,delta-.002*d,smoothstep(.960,.990,delta))
        if t.has("statue"):score-=.095
        if score>highest:
            var aim:Vector3=t.get("iris",t.point)
            if not _visible_target(t,user,aim):continue
            best=t
            highest=score
    return best

func _process(delta:float) -> void:
    if _setting_up or _shutting_down:return
    _wheel_tick(delta)
    if state=="walk":
        # Dolly optics are tied to the visitor's position, not a timed cut.
        # Looking away, leaving the threshold or switching to third person
        # restores the normal walk angle without overriding player control.
        var wanted:=55.
        var base_tangent:=tan(deg_to_rad(wanted)*.5)
        if walk.close_look:
            # Same pinhole, 2.5x focal length. Scale angular sensitivity with
            # the live zoom so a slight mouse motion does not throw off framing.
            wanted=2.*rad_to_deg(atan(base_tangent/2.5))
        var speed:=16. if walk.close_look or walk.look_scale<.985 else 5.8
        eye.fov=lerpf(eye.fov,wanted,1.-exp(-speed*delta))
        walk.look_scale=clampf(tan(deg_to_rad(eye.fov)*.5)/base_tangent,.39,1.)
    elif state=="riding":
        _lift_sec+=delta
        if _lift_sec>=_lift_duration:_finish_lift(_lift_to)
        else:_ride_lift()
    elif state in ["seat","spot","note"] and not _detail_in_place:
        _point_camera(_look_spot.eye,_look_spot.focus)

func _display_quality(lightweight:bool) -> void:
    # The main viewport only. Menus keep their native resolution; the portrait
    # subviewport and exported studio PNG sizes are independent of this switch.
    low_preview=lightweight
    var wnd:=get_viewport()
    wnd.msaa_3d=Viewport.MSAA_DISABLED if lightweight else Viewport.MSAA_2X
    wnd.scaling_3d_scale=.78 if lightweight else 1.
    hud.notice("漫游  /  轻量预览     F2 恢复原画质" if lightweight else "漫游  /  原画质")
    if state=="directory":hud.directory_open(slot)

func _unhandled_input(evt:InputEvent) -> void:
    if _setting_up or state in ["viewer","archive"] or _shutting_down:return
    if evt is InputEventMouseMotion:
        if state in ["riding","wheel","spot","note","seat"] and not _detail_in_place:
            var move:Vector2=evt.screen_relative if evt.screen_relative.length_squared()>0. else evt.relative
            var optical:=1.
            if _detail_active.get("type","")=="telescope":optical=tan(deg_to_rad(tour.fov)*.5)/tan(deg_to_rad(39.)*.5)
            _spectator_angles-=move*(.0022*walk.look_sensitivity*optical)
            _spectator_angles.y=clampf(_spectator_angles.y,-1.48,1.48)
        return
    if evt is InputEventMouseButton and evt.pressed:
        if state in ["riding","spot","note","seat"] and not _detail_in_place:
            var low:=14.
            var high:=86.
            var stride:=3.
            if _detail_active.get("type","")=="telescope":
                low=clampf(float(_detail_active.get("optical_min",8.)),5.,tour.fov)
                high=clampf(float(_detail_active.get("optical_max",31.)),tour.fov,86.)
                stride=2.
            if evt.button_index==MOUSE_BUTTON_WHEEL_UP: tour.fov=maxf(low,tour.fov-stride)
            elif evt.button_index==MOUSE_BUTTON_WHEEL_DOWN:tour.fov=minf(high,tour.fov+stride)
        return
    if not (evt is InputEventKey and evt.pressed and not evt.echo):return
    var k:int=evt.physical_keycode if evt.physical_keycode!=KEY_NONE else evt.keycode
    var back:bool=k==KEY_ESCAPE or k==KEY_TAB
    var primary:=k in [KEY_E,KEY_F,KEY_Q]
    if primary:
        var frame:=Engine.get_process_frames()
        if frame==_last_primary_frame:
            get_viewport().set_input_as_handled()
            return
        _last_primary_frame=frame
    if k==KEY_M:
        muted=not muted
        sound.set_muted(muted)
        hud.notice("已静音" if muted else "环境声与音乐已开启")
    elif k==KEY_F2:
        _display_quality(not low_preview)
    elif k==KEY_F11:
        var mode:=DisplayServer.window_get_mode()
        DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
    elif state=="directory":
        if back or k==KEY_F1:_set_directory(false)
        elif k==KEY_0:_load_room(9)
        elif k>=KEY_1 and k<=KEY_9:_load_room(ROOM_ORDER[k-KEY_1])
    elif state=="lift":
        if back:_set_state("walk")
        elif k>=KEY_1 and k<=KEY_3: choose_lift(k-KEY_1)
    elif k==KEY_H:
        clean=not clean
        hud.visible=not clean
    elif k==KEY_P:
        _snap(evt.shift_pressed)
    elif k==KEY_F4 and state in ["walk","spot","seat","note"]:
        if evt.shift_pressed:_save_composition()
        else:_recall_composition()
    elif k==KEY_F3 and state in ["walk","spot"]:
        _postcard()
    elif k==KEY_T:
        _manual_light(evt.shift_pressed)
    elif k==KEY_Y:
        manual_sky=false
        _set_recipe(SLOT_RECIPE[slot-1])
        hud.notice("已恢复随展区变化的光照")
    elif state=="riding":
        if back:_finish_lift(_lift_from)
        elif k==KEY_Q:_finish_lift(_lift_to)
    elif state=="wheel":
        if back or k==KEY_Q:
            _wheel_leave()
        elif k==KEY_R:
            _coach_seated=true
            _spectator_angles=Vector2.ZERO
            _wheel_pose()
    elif state in ["spot","note","seat"]:
        if k==KEY_E:_orbit_target(_detail_active)
        elif k==KEY_Q and state=="seat":_set_state("walk")
        elif k==KEY_Q and state=="note":
            var previous:=_detail_active.duplicate()
            if previous.has("wheel") or previous.has("lift") or previous.get("type","")=="seat":_set_state("walk")
            _operate_target(previous)
        elif back or k==KEY_F or k in [KEY_W,KEY_A,KEY_S,KEY_D]:_set_state("walk")
        elif k==KEY_R:_cycle_spot(-1 if evt.shift_pressed else 1)
    elif state=="walk":
        if back or k==KEY_F1:_set_directory(true)
        elif k==KEY_E:
            if near.is_empty():_enter_view()
            else:_orbit_target(near)
        elif k==KEY_F:_inspect_target(near)
        elif k==KEY_Q:_operate_target(near)
        elif k==KEY_R:_cycle_spot(-1 if evt.shift_pressed else 1)
        elif k==KEY_HOME:_load_room(slot)
        else:return
    get_viewport().set_input_as_handled()

func _use_feature(target:Dictionary)->bool:
    var callback:Variant=target.get("feature_action",null)
    if not callback is Callable or not callback.is_valid():return false
    var response:Variant=callback.call()
    if response is String and not response.is_empty():hud.notice(response)
    return true

const COMPOSITIONS_PATH := "user://gallery_compositions.cfg"

func _scope_at_view(at:Vector3) -> Dictionary:
    # Associate the optics with the real, fixed eyepoint. This also recovers
    # legacy F4 saves without a newly introduced setting or metadata field.
    if slot!=8:return {}
    for part:Dictionary in items:
        if part.get("type","")!="telescope":continue
        var anchor:Vector3=part.get("eye",Vector3.INF)
        if anchor.distance_squared_to(at)<.000025:return part
    return {}

func _save_composition() -> bool:
    var source:=get_viewport().get_camera_3d()
    if not is_instance_valid(source):return false
    var cfg:=ConfigFile.new()
    cfg.load(COMPOSITIONS_PATH)
    var section:="gallery_%02d" % slot
    cfg.set_value(section,"eye",source.global_position)
    cfg.set_value(section,"forward",-source.global_basis.z.normalized())
    cfg.set_value(section,"fov",source.fov)
    cfg.set_value(section,"light",recipe)
    if is_instance_valid(interiors):
        var context:Dictionary=interiors.bookmark_state(slot)
        if not context.is_empty():cfg.set_value(section,"interior_v1",context)
    var ok:=cfg.save(COMPOSITIONS_PATH)==OK
    hud.notice("已记下这处构图，按 F4 回来看。" if ok else "没能保存这处构图。")
    return ok

func _recall_composition() -> bool:
    var cfg:=ConfigFile.new()
    var section:="gallery_%02d" % slot
    if cfg.load(COMPOSITIONS_PATH)!=OK or not cfg.has_section(section):
        hud.notice("还没记下这处构图。按 Shift + F4 保存。")
        return false
    var pos:Variant=cfg.get_value(section,"eye",null)
    var facing:Variant=cfg.get_value(section,"forward",null)
    var field:Variant=cfg.get_value(section,"fov",49.)
    var light:Variant=cfg.get_value(section,"light",-1)
    var context:Variant=cfg.get_value(section,"interior_v1",{})
    if not pos is Vector3 or not facing is Vector3 or not pos.is_finite() or not facing.is_finite() or absf(facing.length()-1.)>.01 or pos.length()>200.:
        return false
    if not (field is float or field is int) or not is_finite(float(field)) or not light is int or light<0 or light>=12:
        return false
    _set_state("spot")
    _saved_card_light=Vector2i(recipe,1 if manual_sky else 0)
    _look_spot={"eye":pos,"focus":pos+facing}
    _spectator_angles=Vector2.ZERO
    _detail_active=_scope_at_view(pos)
    var low:float=_detail_active.get("optical_min",14.)
    var high:float=_detail_active.get("optical_max",86.)
    tour.fov=clampf(float(field),low,high)
    _point_camera(_look_spot.eye,_look_spot.focus)
    manual_sky=false
    _set_recipe(light)
    if slot==5 and context is Dictionary and not context.is_empty() and is_instance_valid(interiors):
        _composition_restore_room=slot
        _composition_restore_interior=interiors.bookmark_state(slot)
        interiors.restore_bookmark(slot,context)
    hud.card("上回记下的构图","", "Shift + F4 记下新的构图    Shift + P 保存照片    Esc 返回")
    return true

func _snap(wallpaper:bool=false) -> void:
    if DisplayServer.get_name()=="headless" or _photo_busy:return
    _photo_busy=true
    var was:bool=hud.visible
    var shot:Image
    var room:=slot
    var stamp:=Time.get_datetime_string_from_system().replace(":","-")
    if wallpaper:
        var frame:=_print_frame(get_viewport().get_camera_3d())
        hud.notice("正在保存    3840 × 2160")
        frame.render_target_update_mode=SubViewport.UPDATE_ONCE
        await RenderingServer.frame_post_draw
        frame.render_target_update_mode=SubViewport.UPDATE_ONCE
        await RenderingServer.frame_post_draw
        shot=frame.get_texture().get_image()
        frame.queue_free()
    else:
        hud.hide()
        await RenderingServer.frame_post_draw
        shot=get_viewport().get_texture().get_image()
        hud.visible=was and not clean
    if _shutting_down or not is_inside_tree():return
    var folder:String=viewer._save_dir()
    var name_id:="ISLA-%02d-%s%s-%d" % [room,stamp,"-4K" if wallpaper else "",Time.get_ticks_msec()]
    var path:=""
    if shot and not shot.is_empty() and not folder.is_empty():
        var filename:=folder.path_join(name_id+".png")
        var serial:=0
        while FileAccess.file_exists(filename):
            serial+=1
            filename=folder.path_join(name_id+"-%d.png"%serial)
        path=viewer._write_photo(shot,PRINT_SIZE if wallpaper else shot.get_size(),filename)
    hud.notice("已保存   "+path if not path.is_empty() else "未能写入图片，请检查目标文件夹或改用 P 保存窗口大小。",4.0)
    _photo_busy=false

func _notification(what:int) -> void:
    if _setting_up or _shutting_down:return
    if what==NOTIFICATION_APPLICATION_FOCUS_OUT and state=="walk" and DisplayServer.get_name()!="headless":
        _set_directory(true)
    elif what==NOTIFICATION_WM_CLOSE_REQUEST:
        _quit_exhibit()

func _quit_exhibit() -> void:
    if _shutting_down:return
    _shutting_down=true
    if is_instance_valid(sound):sound.shutdown()
    await get_tree().create_timer(.175,true,false,true).timeout
    get_tree().quit()

