extends SceneTree
var scene
var failures:Array[String]=[]
var tests:=0
var kinds:Dictionary={}
var cases:Dictionary={}
var operations:=0
func _initialize()->void:run.call_deferred()
func check(condition:bool,why:String)->void:
    tests+=1
    if not condition:failures.append(why);print("FAIL: ",why)
func key(k:int)->void:
    var ev:=InputEventKey.new()
    ev.physical_keycode=k
    ev.keycode=k
    ev.pressed=true
    root.push_input(ev,true)
    ev=ev.duplicate()
    ev.pressed=false
    root.push_input(ev,true)
func fresh(k:int)->void:
    await process_frame
    key(k)
func fake_use()->String:
    operations+=1
    return ""
func set_target(t:Dictionary)->void:
    scene.near=t
    scene._scan_wait=10000.
func run()->void:
    scene=load("res://main.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    scene.set_physics_process(false)
    for p:Dictionary in scene.items:
        var kind:="note"
        for a in ["statue","object","episode","wheel","lift","feature_action","action","view_wall_art"]:
            if p.has(a):
                kinds[a]=int(kinds.get(a,0))+1
                if not cases.has(a):cases[a]=p
        var help:String=scene._focus_help(p)
        check(help.contains("F "),"F available for "+str(p.title))
        check(help.contains("E ")==(p.has("statue") or p.has("object")),"E help matches "+str(p.title))
        check(help.contains("Q ")==(not scene._operate_label(p).is_empty()),"Q help matches "+str(p.title))
        if p.get("type","")=="seat":cases.seat=p
        if p.get("type","")=="telescope":cases.telescope=p
    for name in ["statue","object"]:
        var e:Dictionary=cases[name]
        set_target(e);await fresh(KEY_F)
        check(scene.state=="note","F read "+name+" w/o orbit")
        await fresh(KEY_E)
        check(scene.state=="viewer","E opens orbit from F note: "+name)
        check(scene.viewer._is_item==(name=="object"),"real orbit type "+name)
        await fresh(KEY_E);check(scene.state=="walk","E closes own orbit")
        set_target(e);await fresh(KEY_E);check(scene.state=="viewer","E opens "+name)
        await fresh(KEY_ESCAPE);check(scene.state=="walk","Esc closes viewer")
    var t:Dictionary={"title":"测试见证","text":"查看不触发操作","point":Vector3.ZERO,"feature_action":fake_use,"feature_label":"操作"}
    set_target(t);await fresh(KEY_F)
    check(scene.state=="note" and operations==0,"F never performs Q action")
    key(KEY_Q);check(operations==0,"second primary in same frame is ignored")
    await fresh(KEY_Q);check(operations==1,"Q calls once from note")
    await fresh(KEY_F);check(scene.state=="walk","F leaves note")
    set_target(t);await fresh(KEY_Q);check(operations==2 and scene.state=="walk","Q works from walk w/o modal")
    set_target(cases.episode);await fresh(KEY_F);check(scene.state=="archive","F on a memory opens archive")
    await fresh(KEY_ESCAPE);check(scene.state=="walk","archive returns")
    set_target(cases.view_wall_art);await fresh(KEY_F);check(scene.state=="note" and scene._detail_in_place==false,"F wall art opens facing the painting")
    await fresh(KEY_F);check(scene.state=="walk","F closes wall art")
    set_target(cases.seat);await fresh(KEY_Q);check(scene.state=="seat","Q sits")
    await fresh(KEY_Q);check(scene.state=="walk","Q gets up")
    set_target(cases.telescope);await fresh(KEY_F);check(scene.state=="note" and scene._detail_active.type=="telescope","F telescope optics")
    await fresh(KEY_ESCAPE)
    set_target(cases.lift);await fresh(KEY_Q);check(scene.state=="lift","Q enters lift")
    await fresh(KEY_ESCAPE)
    set_target({});await fresh(KEY_E);check(scene.state=="viewer","E with empty reticle opens local Isla")
    await fresh(KEY_ESCAPE)
    var phase_results:Array=[]
    for phase in [0.,90.,180.,270.,359.]:
        scene._load_room(8)
        var station:=Vector3(.08,2.,74.08)
        scene._place(station,Vector3(.10,3.28,72.3))
        set_target(cases.wheel);await fresh(KEY_F);check(scene.state=="note","F station reads, no auto-board")
        await fresh(KEY_Q);check(scene.state=="wheel","Q directly boards at "+str(phase))
        scene._wheel_clock.phase=phase
        scene.coast.set_board_pose(phase,0.)
        scene._wheel_pose()
        var base:Vector3=scene.coast.cabin_floor(24)
        var aim:Vector3=base+Vector3(.748,1.108,.012)
        var direct:float=(-scene.tour.global_basis.z).dot((aim-scene.tour.global_position).normalized())
        check(direct>.999 and scene._wheel_has_isla and scene.coast._wheel_art.visible,"Isla directly opposite on board")
        var start:Vector3=scene.tour.global_position
        for i in 90:scene._wheel_walk_step(Vector2.RIGHT,1./60.)
        scene._wheel_pose()
        var a:Vector3=scene.tour.global_position
        for i in 180:scene._wheel_walk_step(Vector2.LEFT,1./60.)
        scene._wheel_pose()
        var b:Vector3=scene.tour.global_position
        check(absf(a.z-b.z)>1.35 and a.y-start.y>.3,"can stand and move across the cabin")
        for dir:Vector2 in [Vector2.UP,Vector2.DOWN,Vector2(1,1),Vector2(-1,-1)]:
            for i in 60:scene._wheel_walk_step(dir,1./30.)
            check(scene._coach_pos==scene._coach_pos.clamp(scene.COACH_MIN,scene.COACH_MAX),"contained by actual seats and panes")
        var before:Vector3=scene.tour.global_position
        var motion:=InputEventMouseMotion.new()
        motion.relative=Vector2(930.,-55.)
        root.push_input(motion,true)
        scene._wheel_pose()
        var heading:Vector3=-scene.tour.global_basis.z
        check(heading.x<0.12,"can look away from her in flight")
        var desk:Vector3=scene.tour.global_position
        var coord:Vector3=desk-base
        scene.coast.set_board_pose(fmod(phase+12.,360.),0.)
        scene._wheel_pose()
        check(coord.distance_to(scene.tour.global_position-scene.coast.cabin_floor(24))<.00002,"camera rides in local coach coordinates")
        phase_results.append({"degrees":phase,"travel_m":snappedf(a.distance_to(b),.001),"seat_faces_isla_dot":snappedf(direct,.0001)})
        await fresh(KEY_Q if phase!=270 else KEY_ESCAPE)
        check(scene.state=="walk" and scene.walk.global_position.distance_to(station)<.07 and scene.eye.current,"instant and safe exit at "+str(phase))
        check(not scene.coast._wheel_art.visible and not scene._wheel_clock.requested_exit,"no stale companion or pending exit")
    # Replay a held physical key through Godot's global Input rather than
    # calling _wheel_walk_step, and let the production _process callback drive it.
    scene._load_room(8)
    var launch:=Vector3(.11,2.,74.24)
    scene._place(launch,Vector3(.12,3.26,72.4))
    scene.walk.set_third_person(true,false)
    set_target(cases.wheel)
    await fresh(KEY_Q)
    var movement:=InputEventKey.new()
    movement.physical_keycode=KEY_D;movement.keycode=KEY_D;movement.pressed=true
    Input.parse_input_event(movement)
    await create_timer(.80).timeout
    check(Input.is_physical_key_pressed(KEY_D),"Godot held physical D is down")
    var shifted:Vector2=scene._coach_pos
    var phase_motion:float=scene._wheel_clock.phase
    check(not scene._coach_seated and shifted.y>.57 and phase_motion>.1,"live wheel animation + held WASD moves inside gondola")
    movement=movement.duplicate();movement.pressed=false
    Input.parse_input_event(movement)
    await create_timer(.35).timeout
    check(scene._coach_velocity.length()<.001,"foot stops after releasing movement")
    await fresh(KEY_R)
    await create_timer(.45).timeout
    check(scene._coach_stand<.01 and scene._coach_seated,"R sits back opposite Isla")
    await fresh(KEY_Q)
    check(scene.walk.third_person and scene.state=="walk" and scene.walk.global_position.distance_to(launch)<.07,"normal third person preference restored on exiting")
    scene.walk.set_third_person(false,false)
    var result:={"checks":tests,"failures":failures,"items":scene.items.size(),"hotspot_kinds":kinds,"wheel":phase_results}
    print("V11_INPUT_REPORT ",JSON.stringify(result))
    quit(0 if failures.is_empty() else 1)
