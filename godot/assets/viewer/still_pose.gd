extends RefCounted
## A museum portrait may freeze a sculpture in a separate viewport.
## Keep the imported skeleton under the same node tree instead of flattening
## MeshInstances (which drops skin and current morph weights).
## This script never attaches tracks, writes materials or tracks a viewer.
const STUDIO_STAMP := &"_isla_independent_studio"
const BASE_WEIGHTS := &"_isla_still_weights"
const CLIPS := [&"TeaPause",&"WriteNote",&"PortraitBreath"]
const EXPRESSIONS := [&"SoftSmile",&"WarmSmile",&"Listen",&"Surprise",&"Worry",&"Resolve",&"Thinking",&"Shy",&"Savor",&"Downcast",&"Puzzled",&"QuietLaugh"]
const FACE_PARTS := [&"Face_Porcelain",&"Face_Expression",&"Face_Brows",&"Face_Lips",&"Eye_Sclera",&"Eye_RubyIris",&"Eye_Catchlight",&"Eye_Ink",&"Skin_OcularLip",&"Face_LipInterior",&"Eye_ClosedLash"]

static func sculpt_meshes(actor:Node3D) -> Array[MeshInstance3D]:
    var parts:Array[MeshInstance3D]=[]
    if actor is MeshInstance3D and actor.mesh:parts.append(actor as MeshInstance3D)
    for part in actor.find_children("*","MeshInstance3D",true,false):
        var mesh:=part as MeshInstance3D
        if mesh.mesh:parts.append(mesh)
    return parts

static func _source_is_internal(actor:Node3D,part:Node) -> bool:
    return part!=null and (part==actor or actor.is_ancestor_of(part))

static func mount(actor:Node3D,stage:Node3D) -> Node3D:
    if not is_instance_valid(actor) or not is_instance_valid(stage) or not actor.is_inside_tree() or not stage.is_inside_tree() or stage==actor or actor.is_ancestor_of(stage):return null
    if actor.find_children("*","Skeleton3D",true,false).is_empty():return null
    # This caller accepts authored static glTF nodes only. Disallow active
    # simulation, camera and IK controllers rather than clone side effects.
    for n in actor.find_children("*","",true,false):
        # Godot adds an empty internal compatibility simulator to imported
        # Skeleton3D nodes. It is not part of the authored tree or a rig driver.
        if n is PhysicalBoneSimulator3D and n.get_child_count(true)==0 and not n.get_parent().get_children().has(n):continue
        if n.get_script()!=null or n is SkeletonModifier3D or n is AnimationTree or n is PhysicsBody3D or n is Area3D or n is Camera3D:return null
    if actor.get_script()!=null:return null
    var copy:=actor.duplicate(0) as Node3D
    if not copy:return null
    # Stop before mounting so imported players cannot autoplay on _ready.
    for node in copy.find_children("*","AnimationPlayer",true,false):
        var player:=node as AnimationPlayer
        player.autoplay=&""
        player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
        player.stop()
    stage.add_child(copy)
    copy.global_transform=actor.global_transform
    copy.set_meta(STUDIO_STAMP,true)
    copy.visible=true
    for original in actor.find_children("*","Skeleton3D",true,false):
        var source:=original as Skeleton3D
        var sk:=copy.get_node_or_null(actor.get_path_to(source)) as Skeleton3D
        if not sk or sk.get_bone_count()!=source.get_bone_count():
            copy.free()
            return null
        for i in source.get_bone_count():
            sk.set_bone_pose_position(i,source.get_bone_pose_position(i))
            sk.set_bone_pose_rotation(i,source.get_bone_pose_rotation(i))
            sk.set_bone_pose_scale(i,source.get_bone_pose_scale(i))
        sk.force_update_all_bone_transforms()
    for src in sculpt_meshes(actor):
        var dst:=copy.get_node_or_null(actor.get_path_to(src)) as MeshInstance3D
        if not dst:
            copy.free()
            return null
        if src.skin:
            var rig:=src.get_node_or_null(src.skeleton) as Skeleton3D
            if not _source_is_internal(actor,rig):
                copy.free()
                return null
            var new_rig:=copy.get_node_or_null(actor.get_path_to(rig)) as Skeleton3D
            if not new_rig:
                copy.free()
                return null
            # Skin and ArrayMesh are immutable shared resources, but bone
            # pose and morph values live on the copied nodes.
            dst.skeleton=dst.get_path_to(new_rig)
        for i in src.get_blend_shape_count():
            dst.set_blend_shape_value(i,src.get_blend_shape_value(i))
        # Distances in the hall are not those in the cropped portrait.
        dst.visibility_range_begin=0.0
        dst.visibility_range_end=0.0
    _record(copy)
    return copy

static func _record(copy:Node3D) -> void:
    for mesh in sculpt_meshes(copy):
        var state:=PackedFloat32Array()
        for i in mesh.get_blend_shape_count():state.append(mesh.get_blend_shape_value(i))
        if not state.is_empty():mesh.set_meta(BASE_WEIGHTS,state)

static func _ink_piece(name:StringName) -> bool:
    # Four authored runs (two branches/sides), eight individual segments.
    # Nothing else, including similar prefixes or arbitrary properties.
    var parts:=String(name).split("_",false)
    if parts.size()!=5 or parts[0]!="Ink" or parts[1]!="WritingWet":return false
    var side:=parts[4].to_int()
    return parts[2] in ["00","01"] and parts[3] in ["00","01"] and side>=0 and side<8 and String(name)==("Ink_WritingWet_%s_%s_%02d"%[parts[2],parts[3],side])

static func _author_track(copy:Node3D,player:AnimationPlayer,clip:StringName,anim:Animation,i:int) -> bool:
    var root:=player.get_node_or_null(player.root_node)
    if root!=copy:return false
    var path:=anim.track_get_path(i)
    if path.is_absolute():return false
    var target:=String(path.get_concatenated_names())
    var node:=root.get_node_or_null(NodePath(target))
    if not _source_is_internal(copy,node):return false
    var kind:=anim.track_get_type(i)
    if kind==Animation.TYPE_SCALE_3D:
        # Track-kind and exact path are as important as the name: this
        # updates only the reveal size of an authored 3D ink segment.
        if clip!=&"WriteNote" or path.get_subname_count()!=0 or not node is MeshInstance3D or not node.mesh or node.skin or not _ink_piece(node.name) or target!="IslaRest/"+String(node.name):return false
        for k in anim.track_get_key_count(i):
            var v:Variant=anim.track_get_key_value(i,k)
            if not v is Vector3 or not v.is_finite() or absf(v.y-1.0)>.0001 or v.x<.00009 or v.x>1.0001 or v.z<.00009 or v.z>1.0001:return false
        return true
    if path.get_subname_count()!=1:return false
    var channel:=path.get_subname(0)
    match kind:
        Animation.TYPE_POSITION_3D,Animation.TYPE_ROTATION_3D:
            if target!="IslaRest/Skeleton3D" or not node is Skeleton3D or node.find_bone(channel)<0:return false
            if kind==Animation.TYPE_ROTATION_3D:return channel==&"Head" or (clip==&"TeaPause" and channel==&"ThumbEase")
            return channel==&"Chest" or (clip in [&"TeaPause",&"WriteNote"] and channel==&"ObjectGrip") or (clip==&"WriteNote" and channel==&"SideLockClearance")
        Animation.TYPE_BLEND_SHAPE:
            if not node is MeshInstance3D or not node.mesh or node.name not in FACE_PARTS or target!="IslaRest/Skeleton3D/"+String(node.name) or node.find_blend_shape_by_name(channel)<0:return false
            if clip==&"PortraitBreath":return channel in EXPRESSIONS or channel==&"Blink"
            return node.name!=&"Face_LipInterior" and channel in [&"SoftSmile",&"Thinking",&"Savor",&"Blink"]
        _:return false

static func sample_clip(copy:Node3D,clip:StringName,seconds:float) -> bool:
    if not is_instance_valid(copy) or not copy.has_meta(STUDIO_STAMP) or clip not in CLIPS or not is_finite(seconds):return false
    for n in copy.find_children("*","AnimationPlayer",true,false):
        var player:=n as AnimationPlayer
        if not player.has_animation(clip):continue
        var anim:=player.get_animation(clip)
        if not anim or anim.loop_mode!=Animation.LOOP_NONE:return false
        for i in anim.get_track_count():
            if not _author_track(copy,player,clip,anim,i):return false
        for current in copy.find_children("*","AnimationPlayer",true,false):current.stop()
        for rig in copy.find_children("*","Skeleton3D",true,false):rig.reset_bone_poses()
        for mesh in sculpt_meshes(copy):
            for i in mesh.get_blend_shape_count():mesh.set_blend_shape_value(i,0.0)
        player.play(clip)
        player.seek(clampf(seconds,0.0,anim.length),true,true)
        player.pause()
        for rig in copy.find_children("*","Skeleton3D",true,false):rig.force_update_all_bone_transforms()
        _record(copy)
        return true
    return false

static func choices(copy:Node3D) -> Array[StringName]:
    var matches:Array[StringName]=[]
    if not is_instance_valid(copy) or not copy.has_meta(STUDIO_STAMP):return matches
    var face:=copy.find_child("Face_Porcelain",true,false) as MeshInstance3D
    if not face or not face.mesh:return matches
    for id in EXPRESSIONS:
        if face.find_blend_shape_by_name(id)>=0:matches.append(id)
    return matches

static func set_expression(copy:Node3D,requested:StringName,strength:=1.0) -> int:
    if not is_instance_valid(copy) or not copy.has_meta(STUDIO_STAMP) or not is_finite(strength):return 0
    var id:=StringName(String(requested).trim_prefix("Face_"))
    if id!=&"" and id not in choices(copy):return 0
    var touched:=0
    for mesh in sculpt_meshes(copy):
        if mesh.name not in FACE_PARTS or not mesh.has_meta(BASE_WEIGHTS):continue
        var baseline:PackedFloat32Array=mesh.get_meta(BASE_WEIGHTS)
        if baseline.size()!=mesh.get_blend_shape_count():continue
        for i in mesh.get_blend_shape_count():
            var key:= (mesh.mesh as ArrayMesh).get_blend_shape_name(i)
            var value:float=baseline[i]
            if id!=&"" and (key in EXPRESSIONS or key==&"Blink"):
                value=clampf(strength,0.0,1.0) if key==id else 0.0
            mesh.set_blend_shape_value(i,value)
        touched+=1
    return touched

