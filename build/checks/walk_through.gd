extends SceneTree
## Physical passage test. Only the initial visitor placement is authored.
## The capsule walks each segment, including all switchbacks, in both views.
var scene
var walk
var cliff
var errors:=0
var room:=1
var trace:Array[int]=[]
var max_error:=0.
var speed_limit:=0.
var metrics:=PackedStringArray()
var distance:=0.
var log_path:=""
var bare:=false
var controls_count:=0
var third_walk:=0
var first_walk:=0
var faults:Array=[]
var prev_point:=Vector3.ZERO
var anchor:=Vector3.ZERO
var rawscene:Node3D
var in_reverse:=false
class Shell:
    extends Node3D
    const ROOMS := ["永恒之厅", "初遇之厅", "她的模样", "温室花园", "日常生活", "记忆长廊", "星空摄影棚", "黄昏游乐园", "时间尽头"]
    var paths:Dictionary={}
    func item(_id:int,_p:Vector3,_name:String,_info:String,_details:Dictionary={}) -> void:
        pass
    func spot(_id:int,_name:String,_eye:Vector3,_target:Vector3,_fov:float=49.) -> void:
        pass
    func solid(center:Vector3,size:Vector3,yaw:float=0.) -> void:
        var body:=StaticBody3D.new()
        var cs:=CollisionShape3D.new()
        var box:=BoxShape3D.new()
        box.size=size
        cs.shape=box
        body.position=center
        body.rotation.y=deg_to_rad(yaw)
        body.add_child(cs)
        add_child(body)

func _initialize() -> void:
    var u:=OS.get_cmdline_user_args()
    bare=u.has("--shell")
    for a:String in u:
        if a.begins_with("--trace="):log_path=a.trim_prefix("--trace=")
    call_deferred("_begin")

func ck(ok:bool, reason:String) -> void:
    if not ok:
        errors+=1
        printerr("FAIL ",reason)
        faults.append(reason)
func _begin() -> void:
    if bare:
        scene=Shell.new()
        root.add_child(scene)
        cliff=load("res://cliff.gd").new()
        scene.add_child(cliff)
        cliff.build(scene)
        walk=load("res://walk_controller.gd").new()
        walk.save_preferences=false
        scene.add_child(walk)
        walk.bind_room(Callable(),Vector3(0,23.81,-10),Vector3(0,23.81,0))
    else:
        scene=load("res://main.tscn").instantiate()
        root.add_child(scene)
        await process_frame
        await physics_frame
        cliff=scene.passage
        walk=scene.walk
        walk.save_preferences=false
        scene.set_physics_process(false)
    walk.set_physics_process(false)
    walk.set_process(false)
    await physics_frame
    await physics_frame
    for _k in 10: walk.physics_step(1./60.,Vector2.ZERO)
    ck(walk.is_on_floor(),"opening platform does not support visitor")
    var path:Array[Vector3]=cliff.walk_route(scene.paths)
    ck(path.size()>=35,"route points missing")
    var start:Vector3=walk.global_position
    var forward_nodes:Array[Vector3]=[]
    forward_nodes.append(start)
    forward_nodes.append_array(path)
    for back in [false,true]:
        in_reverse=back
        walk.set_third_person(back,false)
        trace.clear()
        trace.append(room)
        if back:forward_nodes.reverse()
        for index in range(1,forward_nodes.size()):
            var pt:=forward_nodes[index]
            var found:=_go(pt)
            if not found:
                printerr("BLOCK ",index,"/ ",forward_nodes.size()," target=",pt," actual=",walk.global_position," room=",room," reverse=",back)
                if walk.get_slide_collision_count()>0:
                    for j in walk.get_slide_collision_count():
                        var c:KinematicCollision3D=walk.get_slide_collision(j)
                        var coll:=c.get_collider() as Node3D
                        if coll:printerr("  COLLIDER ",coll.get_path()," ",coll.global_position," normal=",c.get_normal()," shape=",coll.get_child(0).shape if coll.get_child_count() else "")
                ck(false,"blocked on continuous route")
                break
            if index%5==0:await physics_frame
        var expected:Array[int]=[1,2,3,10,4,5,6,7,8,9]
        if back:expected.reverse()
        ck(trace==expected,"wrong order "+str(trace)+" expected "+str(expected))
        print("TRAVERSE: ","reverse third-person" if back else "forward first-person"," rooms=",trace," cumulative distance=",snappedf(distance,.01)," max error=",snappedf(max_error,.001))
        if errors>0:break
    if errors==0:
        var jump_y:float=walk.global_position.y
        var maxy:=jump_y
        for i in 30:walk.physics_step(1./60.,Vector2.ZERO)
        walk.request_jump()
        for i in 76:
            walk.physics_step(1./60.,Vector2.ZERO)
            maxy=maxf(walk.global_position.y,maxy)
        ck(maxy-jump_y>.69 and walk.is_on_floor(),"jump/landing failed")
        print("JUMP height=",snappedf(maxy-jump_y,.001)," third-person boom=",snappedf(walk._camera_limit,.01))
        ck(absf(walk.global_position.y-22.25)<.12,"return start elevation")
        for s in [0,1,2]:
            var point:Dictionary=cliff.STOPS[s]
            walk.bind_room(Callable(),point.feet+Vector3.UP*walk.eye_height,point.away)
            for _j in 12:walk.physics_step(1./60.,Vector2.ZERO)
            ck(walk.is_on_floor() and absf(walk.global_position.y-point.floor)<.08,"lift landing ground "+str(s))
            ck(walk.global_position.distance_to(point.feet)<.20,"lift landing overlaps wall or shaft "+str(s)+" at "+str(walk.global_position))
            if s==0:ck(_go(Vector3(-9.75,18,5.8)),"upper lift exit")
            if s==1:
                ck(_go(Vector3(0,12.5,11.25)),"middle lift corner")
                ck(_go(Vector3(0,12.5,17.2)),"middle lift entrance")
            if s==2:
                ck(_go(Vector3(-6.5,2,64.8)),"sea-level walkway")
        print("LIFT-LANDINGS: monitored all three exits and the under-gallery shore walk")
        walk.set_third_person(false,false)
        walk.bind_room(Callable(),Vector3(0,23.81,-17.372),Vector3(0,23.65,0))
        for _j in 10:walk.physics_step(1./60.,Vector2.ZERO)
        room=1
        ck(_go(Vector3(0,22.25,-10)),"dark foyer exit and clock landing")
        ck(_go(Vector3(0,22.25,-18.10)),"dark foyer re-entry")
        print("FOYER physical threshold in both directions")
    if not log_path.is_empty():
        var out:=FileAccess.open(log_path,FileAccess.WRITE)
        if out:
            out.store_string("x,y,z,room,grounded,camera\n"+"\n".join(metrics)+"\n")
            out.close()
    if not bare:
        scene.sound.shutdown()
        scene.set_process(false)
    scene.queue_free()
    await process_frame
    var drain_end:=Time.get_ticks_msec()+160
    while Time.get_ticks_msec()<drain_end:
        OS.delay_msec(8)
        await process_frame
    print("COAST-WALK: shell=",bare," simulated steps=",controls_count," first=",first_walk," third=",third_walk," total m=",snappedf(distance,.01)," failures=",errors)
    quit(0 if errors==0 else 1)

func _go(pt:Vector3) -> bool:
    var speed:=3.58 if in_reverse else 3.1
    var total:=int(120+walk.global_position.distance_to(pt)*70./speed*1.6)
    var ok_count:=0
    for i in total:
        var here:Vector3=walk.global_position
        var delta:Vector3=(pt-here)*Vector3(1.,0.,1.)
        if delta.length()<.23:
            var vertical:float=absf(pt.y-here.y)
            max_error=maxf(max_error,vertical)
            if vertical>.29:
                printerr("ELEVATION ERROR ",pt," vs ",here)
                return false
            return true
        var unit:=delta.normalized()
        walk._yaw_goal=atan2(-unit.x,-unit.z)
        walk.view_yaw=walk._yaw_goal
        var approach:=clampf(delta.length()*3.8/speed,.15,1.)
        walk.physics_step(1./60.,Vector2(0.,-approach),in_reverse)
        walk._draw_view(1./60.)
        controls_count+=1
        if walk.third_person:third_walk+=1
        else:first_walk+=1
        if not walk.is_on_floor():
            ok_count+=1
            if ok_count>20:
                printerr("NO SUPPORT ",walk.global_position)
                return false
        else:ok_count=0
        var p:Vector3=walk.global_position
        distance+=p.distance_to(here)
        room=cliff.locate(p,room)
        if room!=trace.back():trace.append(room)
        if controls_count%5==0:metrics.append("%f,%f,%f,%d,%s,%s" % [p.x,p.y,p.z,room,walk.is_on_floor(),"3" if walk.third_person else "1"])
    return false

