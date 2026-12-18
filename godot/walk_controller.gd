extends CharacterBody3D
## Native-physics visitor. Free look rotates the camera independently of the body.

signal controls_changed(third_person: bool, eye_height: float, sensitivity: float)
signal notice(text: String)

const WORLD_MASK := 1
const VISITOR_LAYER := 2
const DEFAULT_HEIGHT := 1.56
const MAX_PITCH := 1.37
const SAVE_PATH := "user://cliff-controls.cfg"

@export_range(.9, 2.1, .025) var eye_height := DEFAULT_HEIGHT
@export_range(.35, 3.0, .05) var look_sensitivity := 1.0
@export_range(1.4, 5.8, .05) var follow_distance := 3.55
@export var third_person := false
@export var save_preferences := true

var camera: Camera3D
var controls_active := true
var view_yaw := PI
var view_pitch := 0.0
var _yaw_goal := PI
var _pitch_goal := 0.0
var _eye_visual := DEFAULT_HEIGHT
var _spot_height := -1.0
var _guard: Callable
var _previous_feet := Vector3.ZERO
var _current_feet := Vector3.ZERO
var _jump_memory := 0.0
var _floor_memory := 0.0
var _camera_limit := 1.0
var _camera_extend := 0.0
var _last_landing := 0.0
var _save_delay := -1.0
var _visitor: Node3D
var _head: Node3D
var _upper: Node3D
var _limbs: Array[Node3D] = []
const THIRD_ACTOR := "res://assets/visitor/tsukasa.glb"
var _character_animations:AnimationPlayer
var _character_clip:StringName=&"Idle"
var _moving:=false
var _air_time:=0.
var _turn_cd:=0.
var _step := 0.0
var _visual_step_origin:=Vector3.ZERO
var _visual_speed:=0.
var _walk_request:=Vector3.ZERO
var _visual_ground:=1.
var _facing := PI
var _camera_probe: SphereShape3D
# A temporary telephoto view: never moves the visitor, persists no preference.
var close_look:=false
var look_scale:=1.0

func _ready() -> void:
    collision_layer = VISITOR_LAYER
    collision_mask = WORLD_MASK
    floor_snap_length = .23
    floor_constant_speed = true
    floor_max_angle = deg_to_rad(45.0)
    floor_stop_on_slope = true
    floor_block_on_wall = true
    safe_margin = .002
    max_slides = 6
    if save_preferences:
        _load_settings()
    var capsule := CapsuleShape3D.new()
    capsule.radius = .29
    capsule.height = 1.78
    var body_shape := CollisionShape3D.new()
    body_shape.shape = capsule
    body_shape.position.y = capsule.height*.5
    add_child(body_shape)

    _camera_probe = SphereShape3D.new()
    _camera_probe.radius = .18
    camera = Camera3D.new()
    camera.name = "VisitorCamera"
    camera.fov = 58.0
    camera.near = .045
    camera.far = 320.0
    add_child(camera)
    camera.top_level = true
    camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
    _make_visitor()
    _previous_feet = global_position
    _current_feet = global_position
    _visual_step_origin = global_position
    _eye_visual = eye_height
    _draw_view(1.0)
    camera.make_current()

func bind_room(can_walk: Callable, authored_eye: Vector3, focus: Vector3) -> void:
    close_look=false
    look_scale=1.
    _guard = can_walk
    teleport_view(authored_eye, focus, false, false)

func teleport_view(authored_eye: Vector3, focus: Vector3, exact_height: bool = true,
        force_first: bool = true) -> void:
    if not is_instance_valid(camera):
        return
    var feet := _nearest_legal(authored_eye - Vector3.UP * eye_height + Vector3.UP * .004)
    global_position = feet
    if force_first and third_person:
        set_third_person(false,false)
    _spot_height = clampf(authored_eye.y-feet.y,.32,2.65) if exact_height else -1.0
    _eye_visual = _preferred_eye()
    var direction := (focus-get_eye_position()).normalized()
    if direction.length_squared() > .0001:
        _yaw_goal = atan2(-direction.x,-direction.z)
        _pitch_goal = clampf(asin(direction.y),-MAX_PITCH,MAX_PITCH)
    view_yaw = _yaw_goal
    view_pitch = _pitch_goal
    _facing = view_yaw
    velocity = Vector3.ZERO
    _jump_memory = 0.
    _floor_memory = 0.
    _last_landing = 0.
    _camera_extend = 0.
    _previous_feet = feet
    _current_feet = feet
    _visual_step_origin = feet
    _visual_speed = 0.
    _visual_ground = 1.
    _moving=false
    _air_time=0.
    reset_physics_interpolation()
    if third_person: _measure_boom()
    _draw_view(.0)
    camera.reset_physics_interpolation()
    camera.make_current()

func get_eye_position() -> Vector3:
    return global_position+Vector3.UP*_preferred_eye()

func set_controls_active(active: bool) -> void:
    if not active:
        close_look=false
        look_scale=1.
    controls_active = active
    _jump_memory = 0.
    _floor_memory = 0.
    velocity.x = 0.
    velocity.z = 0.
    if active and is_instance_valid(camera):
        camera.make_current()

func set_eye_height(meters: float, announce: bool = true) -> void:
    eye_height = clampf(meters,.90,2.10)
    _spot_height = -1.
    _changed()
    if announce:
        notice.emit("视点高度  %.2f 米" % eye_height)

func set_look_sensitivity(scale_factor: float, announce: bool = true) -> void:
    look_sensitivity = clampf(scale_factor,.35,3.0)
    _changed()
    if announce:
        notice.emit("鼠标灵敏度  %.0f%%" % (look_sensitivity*100.0))

func set_third_person(on: bool, announce: bool = true) -> void:
    if third_person == on:
        return
    close_look=false
    look_scale=1.
    third_person = on
    _spot_height = -1.
    if on:
        _camera_extend = 0.
        _camera_limit = 0.
    _changed()
    if announce:
        notice.emit("第三人称 · 滚轮调整镜头距离" if on else "第一人称")

func request_jump() -> void:
    if controls_active:
        _jump_memory = .14

func apply_mouse_delta(pixels: Vector2) -> void:
    if not controls_active:
        return
    var gain := .00235*look_sensitivity*look_scale
    _yaw_goal = wrapf(_yaw_goal-pixels.x*gain,-PI,PI)
    _pitch_goal = clampf(_pitch_goal-pixels.y*gain,-MAX_PITCH,MAX_PITCH)

func _unhandled_input(event: InputEvent) -> void:
    if not controls_active or (DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED):
        return
    if event is InputEventMouseMotion:
        apply_mouse_delta(event.screen_relative if not event.screen_relative.is_zero_approx() else event.relative)
    elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and not third_person:
        close_look=event.pressed
    elif event is InputEventMouseButton and event.pressed and third_person:
        match event.button_index:
            MOUSE_BUTTON_WHEEL_UP: follow_distance = clampf(follow_distance-.30,1.40,5.80)
            MOUSE_BUTTON_WHEEL_DOWN: follow_distance = clampf(follow_distance+.30,1.40,5.80)
            _: return
        _changed()
    elif event is InputEventKey and event.pressed and not event.echo:
        var key: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
        match key:
            KEY_SPACE: request_jump()
            KEY_C: set_third_person(not third_person)
            KEY_BRACKETLEFT: set_eye_height(eye_height-.075)
            KEY_BRACKETRIGHT: set_eye_height(eye_height+.075)
            KEY_MINUS: set_look_sensitivity(look_sensitivity-.10)
            KEY_EQUAL, KEY_PLUS: set_look_sensitivity(look_sensitivity+.10)
            _: return
    else:
        return
    get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
    var keys := Vector2.ZERO
    var sprint := false
    if controls_active and (DisplayServer.get_name()=="headless" or Input.mouse_mode==Input.MOUSE_MODE_CAPTURED):
        keys = Vector2(
            int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),
            int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))
        )
        sprint = Input.is_physical_key_pressed(KEY_SHIFT)
    physics_step(delta,keys,sprint)

func physics_step(delta: float, move_axes: Vector2, sprint: bool = false) -> void:
    _previous_feet = _current_feet
    if not controls_active:
        _current_feet = global_position
        return
    var world_move := Vector3(move_axes.x,0,move_axes.y).limit_length(1.0).rotated(Vector3.UP,_yaw_goal)
    if world_move.length_squared() > .001:
        _spot_height = -1.
    var grounded := is_on_floor()
    var brake := 26. if grounded else 4.5
    # The visitor's third-person gait has measured stride lengths. First-person traversal stays quick.
    var travel_speed := (2.86 if sprint else 1.36) if third_person else (5.35 if sprint else 3.10)
    _walk_request = world_move
    if third_person and grounded and world_move.length_squared()>.01:
        var err:=absf(wrapf(atan2(-world_move.x,-world_move.z)-_facing,-PI,PI))
        # Pivot into a sharp reversal before committing a stride. The camera remains independent.
        travel_speed*=lerpf(1.,.12,smoothstep(.85,2.50,err))
    var travel := world_move*travel_speed
    var lateral := Vector3(velocity.x,0,velocity.z)
    var accel := (24. if grounded else 8.5) if not world_move.is_zero_approx() else brake
    lateral = lateral.move_toward(travel,accel*delta)
    velocity.x = lateral.x
    velocity.z = lateral.z
    _floor_memory = .105 if grounded else maxf(0.,_floor_memory-delta)
    if _jump_memory > 0. and _floor_memory > 0.:
        velocity.y = 5.25
        _jump_memory = 0.
        _floor_memory = 0.
        _spot_height = -1.
    elif grounded:
        velocity.y = -.42
    else:
        velocity.y = maxf(-23.,velocity.y-(16.5 if velocity.y>0. else 19.8)*delta)
    _jump_memory = maxf(0.,_jump_memory-delta)
    var before := global_position
    _respect_guard(delta)
    var fell := velocity.y
    move_and_slide()
    if not _legal(global_position) and _legal(before):
        global_position = Vector3(before.x,global_position.y,before.z)
        velocity.x = 0.
        velocity.z = 0.
    if not grounded and is_on_floor() and fell < -2.0:
        _last_landing = minf(.075,-fell*.013)

    _current_feet = global_position
    if third_person:
        _measure_boom()

func _respect_guard(delta: float) -> void:
    if not _guard.is_valid() or not _legal(global_position):
        return
    var p := global_position
    var x := Vector3(velocity.x*delta,0,0)
    var z := Vector3(0,0,velocity.z*delta)
    if _legal(p+x+z):
        return
    var pass_x := _legal(p+x)
    var pass_z := _legal(p+z)
    if pass_x and pass_z:
        if absf(velocity.x) >= absf(velocity.z): velocity.z = 0.
        else: velocity.x = 0.
    elif pass_x: velocity.z = 0.
    elif pass_z: velocity.x = 0.
    else:
        velocity.x = 0.
        velocity.z = 0.

func _legal(point: Vector3) -> bool:
    return not _guard.is_valid() or bool(_guard.call(point))

func _nearest_legal(feet: Vector3) -> Vector3:
    if _legal(feet):
        return feet
    for radius in range(1,18):
        for step_index in range(24):
            var a := TAU*float(step_index)/24.0
            var p := feet+Vector3(sin(a),0.,cos(a))*float(radius)*.18
            if _legal(p):
                return p
    return feet

func _preferred_eye() -> float:
    return _spot_height if _spot_height >= .0 else eye_height

func _look_basis(yaw: float, pitch: float) -> Basis:
    return Basis.from_euler(Vector3(pitch,yaw,0.))

func _desired_boom(basis: Basis) -> Vector3:
    return basis.z*follow_distance+basis.x*.48+Vector3.UP*.18

func _measure_boom() -> void:
    var space := get_world_3d().direct_space_state
    if space == null:
        return
    var pivot := global_position+Vector3.UP*maxf(.72,_eye_visual-.10)
    var boom := _desired_boom(_look_basis(view_yaw,view_pitch))
    var q := PhysicsShapeQueryParameters3D.new()
    q.shape = _camera_probe
    q.transform = Transform3D(Basis.IDENTITY,pivot)
    q.motion = boom
    q.collision_mask = WORLD_MASK
    q.exclude = [get_rid()]
    q.margin = .025
    var cast := space.cast_motion(q)
    var limit := cast[0] if cast.size()==2 else 1.0
    var ray := PhysicsRayQueryParameters3D.create(pivot,pivot+boom,WORLD_MASK,[get_rid()])
    ray.hit_from_inside = true
    var hit := space.intersect_ray(ray)
    if not hit.is_empty():
        limit = minf(limit,maxf(0.,pivot.distance_to(hit.position)-.13)/boom.length())
    if _guard.is_valid() and _legal(pivot):
        for i in range(1,17):
            var fraction := float(i)/16.0
            if fraction>limit: break
            if not _legal(pivot+boom*fraction):
                limit = minf(limit,float(i-1)/16.0)
                break
    _camera_limit = clampf(limit-.012 if limit<1.0 else 1.0,0.0,1.0)

func _process(delta: float) -> void:
    _draw_view(delta)
    if _save_delay >= 0.0:
        _save_delay -= delta
        if _save_delay <= 0.0 and save_preferences:
            _save_delay = -1.
            _store_settings()

func _draw_view(delta: float) -> void:
    if not is_instance_valid(camera):
        return
    var blend := 1.-exp(-37.*delta)
    view_yaw = lerp_angle(view_yaw,_yaw_goal,blend)
    view_pitch = lerpf(view_pitch,_pitch_goal,blend)
    _eye_visual = lerpf(_eye_visual,_preferred_eye(),1.-exp(-12.*delta))
    _last_landing *= exp(-14.*delta)
    var fraction:=clampf(Engine.get_physics_interpolation_fraction(),0.,1.)
    var feet := _previous_feet.lerp(_current_feet,fraction)
    var motion := feet-_visual_step_origin
    _visual_step_origin=feet
    var resolved_stride:=Vector2(_current_feet.x-_previous_feet.x,_current_feet.z-_previous_feet.z).length()*Engine.physics_ticks_per_second
    _visual_speed=lerpf(_visual_speed,resolved_stride,1.-exp(-14.*delta))
    _visual_ground=lerpf(_visual_ground,1. if is_on_floor() else 0.,1.-exp(-16.*delta))
    _visitor.global_position=feet
    var basis := _look_basis(view_yaw,view_pitch)
    if not third_person or not controls_active:
        _visitor.hide()
        camera.global_transform = Transform3D(basis,feet+Vector3.UP*(_eye_visual-_last_landing))
        return
    var pivot := feet+Vector3.UP*maxf(.72,_eye_visual-.10)
    _camera_extend = minf(_camera_extend,_camera_limit)
    _camera_extend = lerpf(_camera_extend,_camera_limit,1.-exp(-11.*delta))
    var boom := _desired_boom(basis)
    camera.look_at_from_position(pivot+boom*_camera_extend,pivot-basis.z*8.0,Vector3.UP)
    _visitor.visible = _camera_extend*boom.length() > .94
    _animate_visitor(delta,minf(.18,Vector2(motion.x,motion.z).length()))

func _mat(tint: String, metal: float = .0) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(tint)
    m.roughness = .82
    m.metallic = metal
    return m

func _round(parent: Node3D, p: Vector3, half: Vector3, material: Material) -> void:
    var mesh := SphereMesh.new()
    mesh.radius = .5
    mesh.height = 1.
    mesh.radial_segments = 16
    mesh.rings = 10
    var piece := MeshInstance3D.new()
    piece.mesh = mesh
    piece.material_override = material
    piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    piece.scale = half*2.0
    piece.position = p
    parent.add_child(piece)

func _part(parent: Node3D, p: Vector3) -> Node3D:
    var n := Node3D.new()
    n.position = p
    parent.add_child(n)
    return n

func _make_visitor() -> void:
    _visitor = _part(self,Vector3.ZERO)
    _visitor.name = "VisitorSilhouette"
    _visitor.top_level = true
    _visitor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    if ResourceLoader.exists(THIRD_ACTOR,"PackedScene"):
        var pack:=load(THIRD_ACTOR) as PackedScene
        var actor:=pack.instantiate() as Node3D
        actor.name="Tsukasa"
        _visitor.add_child(actor)
        for player:AnimationPlayer in actor.find_children("*","AnimationPlayer",true,false):
            if player.has_animation(&"Idle") and player.has_animation(&"Walk") and player.has_animation(&"Turn") and player.has_animation(&"Jump"):
                _character_animations=player
                player.get_animation(&"Idle").loop_mode=Animation.LOOP_LINEAR
                player.get_animation(&"Walk").loop_mode=Animation.LOOP_LINEAR
                if player.has_animation(&"Run"):
                    player.get_animation(&"Run").loop_mode=Animation.LOOP_LINEAR
                player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
                player.play(&"Idle")
                _visitor.name="VisitorTsukasa"
                _visitor.hide()
                return
        _visitor.remove_child(actor)
        actor.queue_free()
    var jacket := _mat("334758")
    var panel := _mat("506774")
    var sleeve := _mat("293946")
    var pants := _mat("2b303a")
    var boot := _mat("202633")
    var skin := _mat("b09179")
    var trim := _mat("bd9e71",.15)
    _upper = _part(_visitor,Vector3(0.,1.00,0.))
    _round(_upper,Vector3(0.,.18,0.),Vector3(.237,.36,.149),jacket)
    _round(_upper,Vector3(0.,.13,.116),Vector3(.146,.228,.049),panel)
    _round(_upper,Vector3(0.,-.115,0.),Vector3(.172,.13,.115),pants)
    _round(_upper,Vector3(0.,.47,0.),Vector3(.100,.088,.088),panel)
    _head = _part(_upper,Vector3(0.,.565,0.))
    _round(_head,Vector3(0.,.046,.012),Vector3(.139,.176,.127),sleeve)
    _round(_head,Vector3(0.,.018,-.055),Vector3(.119,.121,.084),skin)
    _round(_head,Vector3(.123,.014,.01),Vector3(.018,.048,.037),trim)
    _round(_head,Vector3(-.123,.014,.01),Vector3(.018,.048,.037),trim)
    for side in [-1.,1.]:
        var arm := _part(_upper,Vector3(side*.214,.327,0.))
        arm.rotation.z = side*.12
        _round(arm,Vector3(0.,-.185,0.),Vector3(.077,.260,.073),sleeve)
        _round(arm,Vector3(0.,-.435,0.),Vector3(.059,.099,.059),skin)
        _limbs.append(arm)
        var leg := _part(_visitor,Vector3(side*.105,.88,0.))
        _round(leg,Vector3(0.,-.275,0.),Vector3(.104,.373,.099),pants)
        _round(leg,Vector3(0.,-.631,0.),Vector3(.085,.208,.074),pants)
        _round(leg,Vector3(0.,-.815,-.05),Vector3(.095,.068,.155),boot)
        _limbs.append(leg)
    _visitor.hide()

func _animate_visitor(delta: float, distance: float) -> void:
    var horizontal := Vector3(velocity.x,0,velocity.z)
    var pace := horizontal.length()
    var weight := clampf(_visual_speed/3.2,0.,1.)
    var aim := atan2(-horizontal.x,-horizontal.z) if pace>.15 else view_yaw
    if _walk_request.length_squared()>.01:
        aim=atan2(-_walk_request.x,-_walk_request.z)
    _facing = rotate_toward(_facing,aim,delta*7.25) if _walk_request.length_squared()>.01 else lerp_angle(_facing,aim,1.-exp(-11.*delta))
    _visitor.rotation.y = _facing
    if is_instance_valid(_character_animations):
        _visitor.scale=Vector3.ONE
        _update_character_animation(delta,wrapf(aim-_facing,-PI,PI),distance)
        return
    _head.rotation.y = clampf(wrapf(view_yaw-_facing,-PI,PI),-.48,.48)
    _head.rotation.x = clampf(view_pitch*.19,-.20,.20)
    _visitor.scale.y = clampf(eye_height/DEFAULT_HEIGHT,.77,1.13)
    _step = fposmod(_step+distance*TAU/1.35,TAU)
    _upper.position.y = 1.0-absf(sin(_step))*.019*weight*_visual_ground
    for i in _limbs.size():
        var side := 1. if i<2 else -1.
        var limb := 1. if i%2==0 else -1.
        var swing := sin(_step)*weight*side*limb*(.36 if i%2==0 else .49)
        swing = lerpf(side*(.27 if i%2==0 else -.31),swing,_visual_ground)
        _limbs[i].rotation.x = lerpf(_limbs[i].rotation.x,swing,1.-exp(-19.*delta))

func _update_character_animation(delta:float, turning:float, distance:float)->void:
    # Pose styling may never set the physical body or either camera.
    _air_time=0. if is_on_floor() else minf(.75,_air_time+delta)
    _turn_cd=maxf(0.,_turn_cd-delta)
    _moving=_visual_speed>.18 if _moving else _visual_speed>.30
    var target:StringName=&"Idle"
    if _air_time>.055:
        target=&"Jump"
    elif _moving:
        var running := _character_animations.has_animation(&"Run") and _visual_speed>(1.97 if _character_clip==&"Run" else 2.20)
        target=&"Run" if running else &"Walk"
    elif absf(turning)>.82 and is_zero_approx(_turn_cd):
        target=&"Turn"
        _turn_cd=.76
    elif _character_clip==&"Turn" and _character_animations.is_playing():
        target=&"Turn"
    if target!=_character_clip:
        var from_locomotion:=_character_clip in [&"Walk",&"Run"]
        var phase:=0.
        if from_locomotion:
            phase=fposmod(_character_animations.current_animation_position/maxf(.001,_character_animations.current_animation_length),1.)
        _character_clip=target
        _character_animations.play(target,.12,1.)
        if from_locomotion and target in [&"Walk",&"Run"]:
            _character_animations.seek(phase*_character_animations.get_animation(target).length,true)
    # Advance exactly once from the same interpolated ground travel used by the camera and the model.
    # A pressed key while touching an immovable wall does not spin the character's feet.
    var tick:=delta
    if target==&"Walk":
        tick=distance*(134./120.)/1.29
    elif target==&"Run":
        tick=distance*(92./120.)/2.12
    _character_animations.advance(clampf(tick,0.,.18))

func _changed() -> void:
    controls_changed.emit(third_person,eye_height,look_sensitivity)
    if save_preferences:
        _save_delay = .65

func _load_settings() -> void:
    var conf := ConfigFile.new()
    if conf.load(SAVE_PATH) != OK:
        return
    eye_height = clampf(float(conf.get_value("walk","height",eye_height)),.90,2.10)
    look_sensitivity = clampf(float(conf.get_value("walk","sensitivity",look_sensitivity)),.35,3.0)
    follow_distance = clampf(float(conf.get_value("walk","follow_distance",follow_distance)),1.40,5.80)

func _store_settings() -> void:
    var conf := ConfigFile.new()
    conf.set_value("walk","height",eye_height)
    conf.set_value("walk","sensitivity",look_sensitivity)
    conf.set_value("walk","follow_distance",follow_distance)
    conf.save(SAVE_PATH)
