extends SceneTree
const Controller=preload("res://walk_controller.gd")
var fails:Array[String]=[]
func ck(v:bool,what:String)->void:
    if not v:fails.append(what)
func _initialize()->void:call_deferred("run")
func box(parent:Node3D,dim:Vector3,at:Vector3)->void:
    var body=StaticBody3D.new()
    var collider=CollisionShape3D.new()
    var shape=BoxShape3D.new()
    shape.size=dim;collider.shape=shape;body.add_child(collider);body.position=at;parent.add_child(body)
func run()->void:
    var stage=Node3D.new()
    root.add_child(stage);box(stage,Vector3(40,1,40),Vector3(0,-.5,0));box(stage,Vector3(10,3,.16),Vector3(0,1.5,-3))
    var v=Controller.new()
    v.save_preferences=false;stage.add_child(v);v.set_physics_process(false);v.set_process(false)
    v.set_third_person(true,false);v.teleport_view(Vector3(0,1.56,0),Vector3(0,1.56,-20),true,false)
    var samples=0;var distance=0.;var anim_dist=0.;var onwall=Vector3.ZERO;var checks={}
    var prev_pos=Vector3.ZERO;var prev_t=0.;var prev_clip=&""
    var legs:Array[StringName]=[];var modes:Array[StringName]=[];var air_max=0.;var reverse_progress=0.
    var expected_stride={"Walk":1.29,"Run":2.12}
    for k in 550:
        await physics_frame
        var key=Vector2.ZERO;var sprint=false
        if k>=26 and k<100:key=Vector2(0,-.42)
        if k>=100 and k<235:key=Vector2(0,-1.)
        if k>=235 and k<390:key=Vector2(0,1.)
        if k>=330 and k<435:key=Vector2(0,1.);sprint=true
        if k==402:v.request_jump()
        v.physics_step(1./60.,key,sprint)
        v._draw_view(1./60.)
        var pos:Vector3=v._visitor.global_position;var t:float=v._character_animations.current_animation_position
        var clip:StringName=v._character_clip
        var mt:float=v._character_animations.current_animation_length
        if not modes.has(clip):modes.append(clip)
        if clip==prev_clip and clip in [&"Walk",&"Run"] and k>37 and k<383:
            var dist=Vector2(pos.x-prev_pos.x,pos.z-prev_pos.z).length()
            var ft=fposmod(t-prev_t,mt)
            if ft>.8*mt and dist<.0001:ft=0.
            anim_dist+=ft/mt*float(expected_stride[clip]);distance+=dist;samples+=1
        if k==72:checks["slow_walk"]=clip==&"Walk" and pos.z<-.1
        if k==211:onwall=v.global_position
        if k==234:checks["idle_against_wall"]=clip==&"Idle" and v.global_position.distance_to(onwall)<.0005
        if k==310:reverse_progress=v.global_position.z-onwall.z;checks["turn_back_then_walk"]=clip==&"Walk" and abs(wrapf(v._facing-PI,-PI,PI))<.04 and reverse_progress>1.
        if k==375:checks["accelerates_to_run"]=clip==&"Run"
        if k>=402:air_max=maxf(air_max,v.global_position.y)
        if k==549:checks["stops_after_landing"]=clip==&"Idle" and v.is_on_floor()
        prev_pos=pos;prev_clip=clip;prev_t=t
    for st in checks:ck(checks[st],st)
    ck(air_max>.4 and modes.has(&"Jump"),"jump transitions")
    var err=absf(distance-anim_dist)
    ck(samples>120 and distance>4. and err<.025,"distance / phase mismatch")
    var out={"samples":samples,"traveled_m":distance,"distance_from_anim_m":anim_dist,"difference_m":err,"max_jump_m":air_max,"reverse_progress_m":reverse_progress,"modes":modes,"cases":checks,"failures":fails}
    print("THIRD_PERSON_TRANSITIONS ",JSON.stringify(out))
    stage.queue_free();await process_frame
    quit(0 if fails.is_empty() else 1)
