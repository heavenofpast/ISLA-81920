extends SceneTree
var fails:Array[String]=[]
func _initialize():call_deferred("go")
func ck(ok:bool,key:String)->bool:
    if not ok:fails.append(key);print("CATALOG FAIL ",key)
    return ok
func fr(n:=2)->void:
    for i in n:await process_frame
func chip(p:Node,txt:String,partial:=false)->Button:
    for b:Button in p.find_children("*","Button",true,false):
        if b.is_visible_in_tree() and not b.disabled and (b.text==txt or (partial and b.text.begins_with(txt+" · "))):return b
    return null
func click(p:Node,txt:String,partial:=false)->bool:
    var b:=chip(p,txt,partial)
    if b==null:return false
    b.pressed.emit();return true
func weights(actor:Node3D,shape:String)->bool:
    if not is_instance_valid(actor):return false
    var distinct:=0;var on:=0
    for m:MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
        if m.mesh==null:continue
        for i in m.get_blend_shape_count():
            var n:String=m.mesh.get_blend_shape_name(i)
            if not n.begins_with("V12"):continue
            distinct+=1
            if n==shape:on+=1
            if not is_equal_approx(m.get_blend_shape_value(i),1. if n==shape else 0.):return false
    return distinct>0 and (shape.is_empty() or on>0)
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
func settle_expression(v)->void:
    ck(await settle_painted_expression(v._frozen),"studio expression transition finishes")
    ck(await settle_painted_expression(v._onsite),"gallery expression transition finishes")
func detail_uses_graphic_paint(actor:Node3D)->bool:
    if not is_instance_valid(actor):return false
    for key in ["V12_LidLine","V12_MouthInterior","V12_TearFilm"]:
        var item:=actor.find_child(key,true,false) as MeshInstance3D
        if item==null or not item.material_override is ShaderMaterial:return false
        var m:=item.material_override as ShaderMaterial
        if int(m.get_shader_parameter("region"))!=2:return false
        if bool(m.get_shader_parameter("white_garment")):return false
    return true
func active_family_is_coherent(actor:Node3D)->bool:
    if not is_instance_valid(actor):return false
    for item:MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
        if not item.mesh:continue
        var active:Dictionary={}
        var total:=0.
        for i in item.get_blend_shape_count():
            var n:=str(item.mesh.get_blend_shape_name(i))
            var w:=item.get_blend_shape_value(i)
            if not n.begins_with("V12") or w<=.0001:continue
            active[n.get_slice("Step",0)]=true
            total+=w
        if total>1.0002:return false
        # Brows and mouth intentionally move continuously between two
        # states. Their paired oral meshes share one interpolation clock.
        if item.name in [&"Face_Brows",&"Face_Lips",&"V12_MouthInterior"]:continue
        if active.size()>1:
            # Only these two mutually compatible fully closed shapes
            # may blend without reopening. All other eye routes share
            # one aperture family between iris, sclera, lids and lashes.
            if active.size()!=2 or not active.has("V12Closed") or not active.has("V12LaughingEyes"):return false
    return true
func go()->void:
    root.size=Vector2i(1440,900);root.content_scale_size=Vector2i(1440,900)
    var g=load("res://main.tscn").instantiate();root.add_child(g);current_scene=g;await fr(4)
    g._load_room(1);g._set_recipe(6);g._enter_view(g.model);await fr(5)
    var v=g.viewer;var d=v._v12desk;var clicked:=0;var pc:=0
    print("CATALOG DISCOVERED ",[v._v12out.size(),v._v12express.size(),v._v12pose.size()])
    ck(v._v12out.size()==8,"8 imported garments");ck(v._v12express.size()==12,"12 unique expression ids")
    var paths:={}
    for row:Dictionary in v._v12out:
        if not ck(click(d.contents,row.title),"wardrobe button "+str(row.title)):continue
        await fr(2)
        ck(v._outfit_info(v._outfit)[1]==row.path and v._v12_look_family==row.id,"correct attached outfit "+str(row.id))
        paths[row.path]=true
        ck(d.hand_parts.size()==2 and click(d.contents,"看手部") and click(d.contents,"只看右手") and click(d.contents,"只看左手"),"two real hands on "+str(row.id))
        click(d.contents,"看全身")
        if not ck(v._v12_live_expression(v._frozen),"editable portrait copy "+str(row.id)):continue
        if v._back!=0:ck(click(d.contents,"展厅现场"),"real stage selectable")
        ck(is_instance_valid(v._onsite) and v._onsite_shown and not v._initial_target.visible,"one live original hidden "+str(row.id))
        ck(detail_uses_graphic_paint(v._frozen) and detail_uses_graphic_paint(v._onsite),"eye and mouth insert material stays face ink: "+str(row.id))
        for exp:Dictionary in v._v12express:
            if not ck(click(d.contents,exp.title),"expression chip "+str(row.id)+"/"+str(exp.id)):continue
            await fr(2)
            ck(active_family_is_coherent(v._frozen) and active_family_is_coherent(v._onsite), "synchronized eye transition and bounded expression weights "+str(row.id)+"/"+str(exp.id))
            await settle_expression(v)
            if ck(weights(v._frozen,exp.morph) and weights(v._onsite,exp.morph),"inspector+live facial weights "+str(row.id)+"/"+str(exp.id)):clicked+=1
        ck(click(d.contents,"净色") and click(d.contents,"微笑") and click(d.contents,"展厅现场"),"can change scene with selected expression "+str(row.id))
        await settle_expression(v)
        ck(weights(v._onsite,"V12Smile"),"expression persists between backdrops "+str(row.id))
        print("CATALOG GARMENT ",row.id," / ",clicked)
        await fr(2)
    ck(paths.size()==8,"8 distinct model paths")
    ck(v._v12pose.size()==15,"15 unique available poses")
    if not d.cross_looks:ck(click(d.contents,"其他衣装的姿态"),"show other compatible looks")
    for pose:Dictionary in v._v12pose:
        if not ck(click(d.contents,pose.title,true),"pose chip "+str(pose.title)):continue
        await fr(2)
        if ck(v._outfit_info(v._outfit)[1]==pose.path and v._outfit_caption==pose.title and v._v12_look_family in pose.compatible,"actual pose and clothing "+str(pose.id)):pc+=1
        ck(d.hand_parts.size()==2 and click(d.contents,"看手部") and click(d.contents,"只看右手") and click(d.contents,"只看左手"),"pose hand detail "+str(pose.id))
        click(d.contents,"看全身")
        if not str(pose.support).is_empty():ck(is_instance_valid(v._support) or bool(pose.get("embedded_support",false)) or not str(pose.get("support_path","")).is_empty(),"physical support for "+str(pose.id))
        print("CATALOG POSE ",pose.id," / ",pc)
    ck(click(d.contents,"还原展品") and v._initial_target.visible and not v._onsite_shown,"restore original")
    v.close();print("CATALOG_RESULT ",JSON.stringify({"pairs":clicked,"poses":pc,"failures":fails}));quit(0 if fails.is_empty() else 1)
