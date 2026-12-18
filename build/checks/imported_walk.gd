extends SceneTree
# Read the imported Godot skeleton actually used by the third-person controller.
# This is not an aesthetic score: the full-body render and planted-shoe checks
# are separate. Audit two complete animation loops at fixed normalized phases.
var fails:Array[String]=[]
func ck(test:bool, msg:String)->void:
    if not test: fails.append(msg)
func _initialize()->void:
    call_deferred("_run")
func pos(s:Skeleton3D,b:int)->Vector3:
    return (s.global_transform*s.get_bone_global_pose(b)).origin
func _run()->void:
    var actor:=load("res://assets/visitor/tsukasa.glb").instantiate() as Node3D
    root.add_child(actor)
    await process_frame
    var sks=actor.find_children("*","Skeleton3D",true,false)
    var aps=actor.find_children("*","AnimationPlayer",true,false)
    if sks.size()!=1 or aps.size()!=1:
        push_error("Expected one skeleton and one animation player");quit(1);return
    var sk:Skeleton3D=sks[0]
    var ap:AnimationPlayer=aps[0]
    var bs:Dictionary={}
    for name in ["Pelvis","Chest","Thigh_L","Shin_L","Foot_L","Thigh_R","Shin_R","Foot_R","UpperArm_L","Forearm_L","Wrist_L","UpperArm_R","Forearm_R","Wrist_R"]:
        bs[name]=sk.find_bone(name)
        ck(bs[name]>=0,"missing "+name)
    if not fails.is_empty():
        print("BONES ",fails);quit(1);return
    var out={}
    for clip:StringName in [&"Walk",&"Run"]:
        if not ap.has_animation(clip):
            ck(false,"missing clip "+clip);continue
        var a=ap.get_animation(clip)
        ap.play(clip,0.0,1.0)
        var series:Array=[]
        var leg_ext:float=0
        var legs=PackedFloat64Array()
        var base_knee:Quaternion
        var base_pel:Quaternion
        var pelvis_delta:=0.0
        var knee_delta:=0.0
        var low:=1000.;var high:=-1000.
        var step_min:=1000.;var step_max:=-1000.
        for i in 65:
            ap.seek(a.length*float(i)/65.,true)
            ap.advance(0.)
            var hip=pos(sk,bs.Thigh_L)
            var knee=pos(sk,bs.Shin_L)
            var ankle=pos(sk,bs.Foot_L)
            var opp=pos(sk,bs.Foot_R)
            var f:float=rad_to_deg((knee-hip).angle_to(ankle-knee))
            var p=sk.get_bone_pose_rotation(bs.Pelvis)
            var k=sk.get_bone_pose_rotation(bs.Shin_L)
            low=minf(low,f);high=maxf(high,f)
            step_min=minf(step_min,ankle.z-opp.z);step_max=maxf(step_max,ankle.z-opp.z)
            if i==0:
                base_pel=p;base_knee=k;leg_ext=hip.distance_to(knee)+knee.distance_to(ankle)
            pelvis_delta=maxf(pelvis_delta,rad_to_deg(base_pel.angle_to(p)))
            knee_delta=maxf(knee_delta,rad_to_deg(base_knee.angle_to(k)))
            legs.append(absf(hip.distance_to(knee)+knee.distance_to(ankle)-leg_ext))
            ck(hip.is_finite() and knee.is_finite() and ankle.is_finite(),"nonfinite pose "+clip)
            if i%8==0:
                series.append({"phase":snapped(float(i)/65.,.001),"knee_bend_deg":snapped(f,.1),"ankle_left_minus_right_z_m":snapped(ankle.z-opp.z,.001)})
        var largest_len_error:float=legs[0]
        for v in legs:largest_len_error=maxf(largest_len_error,v)
        ck(largest_len_error<.001,"leg segment lengths vary "+clip)
        ck(step_min<-.12 and step_max>.12,"no alternating feet "+clip)
        ck(knee_delta>20,"knee not bending "+clip)
        ck(pelvis_delta>1.5,"pelvis not rotating "+clip)
        out[clip]={"clip_seconds":a.get_length(),"track_count":a.get_track_count(),"max_pelvis_angle_change_deg":snapped(pelvis_delta,.01),"max_leg_length_error_m":largest_len_error,"left_knee_range_deg":[snapped(low,.01),snapped(high,.01)],"signed_ankle_separation_z_m":[snapped(step_min,.001),snapped(step_max,.001)],"phases":series}
    var report={"godot":Engine.get_version_info().get("string"),"skeleton":sk.name,"clips":out,"failures":fails}
    print("IMPORTED_GAIT ",JSON.stringify(report))
    actor.queue_free()
    await process_frame
    quit(0 if fails.is_empty() else 1)
