extends SceneTree
var fail:Array[String]=[]
func _initialize():call_deferred("go")
func tick(n:=3)->void:
    for i in n:await process_frame
func ck(ok:bool,t:String)->void:
    print("FEATURE ", "PASS " if ok else "FAIL ",t)
    if not ok:fail.append(t)
func click(p:Node,t:String,other:=false)->bool:
    for b:Button in p.find_children("*","Button",true,false):
        if b.is_visible_in_tree() and (b.text==t or (other and b.text.begins_with(t+" · "))):b.pressed.emit();return true
    return false
func digest(v)->String:
    var c:=HashingContext.new();c.start(HashingContext.HASH_SHA256)
    for piece:GeometryInstance3D in v._surfaces:
        if not piece is MeshInstance3D or not piece.mesh:continue
        c.update(str(piece.name).to_utf8_buffer())
        var weights:=PackedFloat32Array()
        for i in piece.get_blend_shape_count():weights.append(piece.get_blend_shape_value(i))
        if not weights.is_empty():c.update(weights.to_byte_array())
        for i in piece.mesh.get_surface_count():
            var r:PackedVector3Array=piece.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
            if not r.is_empty():c.update(r.to_byte_array())
    return c.finish().hex_encode()
func go()->void:
    root.size=Vector2i(1440,900);root.content_scale_size=Vector2i(1440,900)
    var g=load("res://main.tscn").instantiate();root.add_child(g);current_scene=g;await tick(4)
    var from_hall:Dictionary={}
    for room in [1,3]:
        g._load_room(room)
        ck(is_instance_valid(g.model),"gallery "+str(room)+" has a live sculpture")
        if not is_instance_valid(g.model):continue
        g._enter_view(g.model);await tick(5)
        await study_entrances(g,room,from_hall)
        g.viewer.close();await tick(2)
    print("FEATURE_RESULT ",JSON.stringify(fail));quit(0 if fail.is_empty() else 1)
func settle_painted_expression(actor:Node3D)->bool:
    if not is_instance_valid(actor):return true
    if not actor.has_meta("_isla_face_tween"):return true
    var pending:=actor.get_meta("_isla_face_tween") as Tween
    if pending==null:return true
    var until:=Time.get_ticks_msec()+8000
    # A slow headless frame advances real wall time without advancing game
    # time by the same amount. Wait for the actual animation, not its estimate.
    while pending.is_running() and Time.get_ticks_msec()<until:
        await process_frame
    return not pending.is_running()
func study_entrances(g,room:int,from_hall:Dictionary)->void:
    var v=g.viewer;var d=v._v12desk
    ck(v._active_room==room,"portrait uses actual gallery "+str(room))
    ck(v._v12_samples.size()==3,"three qualified curated studies")
    for r:Dictionary in v._v12_samples:
        var key:String=v.V12_STUDY_POSES[r.id]
        var which:Dictionary={}
        for row:Dictionary in v._v12pose:
            if str(row.id)==key:which=row;break
        ck(r.path==which.path,"curated shares final pose asset "+key)
        ck(click(d.contents,str(r.title).replace(" · ","\n")),"click curated "+key)
        ck(await settle_painted_expression(v._frozen),"curated face reaches endpoint "+key)
        var p:String=v._outfit_info(v._outfit)[1]
        ck(p==which.path and not p.ends_with("/"+str(r.id)+".glb"),"no old path "+key)
        var face:=str(r.get("face_id",""));var baked:=bool(r.get("baked_face",false))
        ck(not face.is_empty() and (baked or v._v12_face_id==face),"real current face "+key+"/"+face)
        var from_curated:=digest(v)
        if not d.cross_looks:ck(click(d.contents,"其他衣装的姿态"),"other looks")
        ck(click(d.contents,which.title,true),"click pose grid "+key)
        ck(await settle_painted_expression(v._frozen),"pose grid face reaches endpoint "+key)
        ck(v._outfit_info(v._outfit)[1]==which.path and digest(v)==from_curated,"identical vertices and facial values from both entrances "+key)
        if room==1:from_hall[key]=from_curated
        else:ck(from_curated==from_hall.get(key,""),"both rooms match final geometry and facial values "+key)
        print("FEATURE DIGEST room=",room," ",key," ",from_curated)

