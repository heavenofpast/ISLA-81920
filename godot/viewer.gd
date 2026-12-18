extends Node3D
## Static gallery photography. Two cameras share one framing model.
## One looks into the live hall; the other sees only the exhibit's original meshes
## in an isolated World3D, never the hall's mirrored duplicate or its museum labels.
signal viewer_closed
signal key_angle_changed(degrees: float)
signal photo_saved(absolute_path: String)

const FONT_PATH := "res://assets/fonts/IslaSansV12.otf"
const SUPPORTS := preload("res://assets/viewer/supports.gd")
const PORTFOLIO := preload("res://assets/viewer/portfolio.gd")
const CYCLORAMA := preload("res://assets/viewer/paper.gdshader")
const OPAQUE_PAPER := preload("res://assets/viewer/paper_3d.gdshader")
const INSPECTION_MESH := preload("res://assets/viewer/inspection_mesh.gd")
const TOON := preload("res://assets/viewer/porcelain.gdshader")
const FACE_DETAIL_LAYERS := ["V12_LidLine", "V12_MouthInterior", "V12_TearFilm"]
const FABRICS := preload("res://assets/viewer/fabric_picker.gd")
const PENCIL := preload("res://assets/viewer/pencil.gdshader")
const OPTICS := preload("res://assets/viewer/optics.gdshader")
const SHOTS := ["全身", "半身", "面部", "双眼", "侧面", "背面", "斜侧"]
const SETS := ["展厅现场", "晨雾", "薄暮", "星空", "纯白", "透明", "海岸", "灯城", "净色"]
const FRAMES := ["随窗口", "16 : 9", "9 : 16", "21 : 9", "1 : 1", "2 : 3", "32 : 9"]
const RATIOS := [0.0, 16.0/9.0, 9.0/16.0, 21.0/9.0, 1.0, 2.0/3.0, 32.0/9.0]
const PIXELS := [1920, 2560, 3840]
const ORBIT_ZOOM_MIN := .22
const ORBIT_ZOOM_MAX := 3.70
const LIVE_CAMERA_MARGIN := .22
const TEA_OUTFIT := 6
const TEA_SEATED := "res://assets/character/isla_tea_seated.glb"
const OUTFITS := [
    ["经典制服","res://assets/character/isla.glb"],
    ["冬日执勤 · 工牌","res://assets/character/isla_01.glb"],
    ["训练服","res://assets/character/isla_02.glb"],
    ["日常便服","res://assets/character/isla_03.glb"],
    ["初遇 · 资料夹","res://assets/character/isla_folder.glb"],
    ["侧颜 · 拢发","res://assets/character/isla_ribbon.glb"],
    ["温室 · 茶席","res://assets/character/isla_tea.glb"],
    ["窗边 · 书写","res://assets/character/isla_writing.glb"],
    ["回望 · 廊桥","res://assets/character/isla_return.glb"],
    ["星空 · 礼服","res://assets/character/isla_stars.glb"],
    ["黄昏 · 倚栏","res://assets/character/isla_pier.glb"],
    ["终章 · 浅滩","res://assets/character/isla_tide.glb"],
    ["工作制服 · 表情","res://assets/character/v12_wardrobe_terminal.glb"],
]
const INK := Color("162235")
const PALE := Color("f7eee2")
const ACCENT := Color("efc989")
const MUTED := Color("aabfcc")

var _ink_library: Dictionary = {}
var _studio_inks: Dictionary = {}
var _museum_mood := 2
var _museum_key:=Vector3(-.43,.52,-.85).normalized()
var _catalog := false
var _is_item := false
var _active_room := 0
var _requested_profile: Dictionary = {}
var _item_text := ""
var _item_title := ""
var _caption: Label
var _heading_label: Label
var _header: PanelContainer
var _exit_panel: PanelContainer
var _toolbar: VBoxContainer
var _hint: Label
var _guide: Control
var _guide_btn: Button
var _grid_on := false
var _panel_tabs: Array[Button] = []
var _panels: Array[VBoxContainer] = []
var _which_tab := 0
var _exposure := 0.
var _vignette := .0
var _blur := .0
var _plane := .0
var _stroke := 1.
var _levels := 1.
var _highlight := 1.
var _film: MeshInstance3D
var _film_mat: ShaderMaterial
var _anchor_cache: Dictionary = {}
var _neutral_known:=false
var _neutral_inverse:=Basis.IDENTITY
var _opened := false
var _initial_target: Node3D
var _initial_outfit := 0
var _outfit := 0
var _outfit_caption := ""
var _wardrobe: Array[int] = []
var _style_bank:=preload("res://wardrobe_index.gd").new()
const STILL_POSE:=preload("res://assets/viewer/still_pose.gd")
const PORTRAIT_ALIASES:={"res://assets/character/isla_living.glb":"res://assets/character/isla.glb","res://assets/character/isla_writing_living.glb":"res://assets/character/isla_writing.glb"}
const EXPRESSION_LABELS:=["淡淡一笑","温柔地笑","认真倾听","有点惊讶","担心","下定决心","若有所思","有点害羞","闭眼回味","垂下目光","心里有疑问","忍不住笑"]
var _v12desk=preload("res://assets/interface/portrait_desk.gd").new()
var _v12_samples:Array[Dictionary]=[]
const V12_STUDY_POSES:={"v12_terminal_palms":"palm","v12_sage_pick":"flower_pick","v12_winter_give":"flower_offer"}
const V12_POSE_FACES:={"palm":"smile","flower_pick":"serious","flower_offer":"shy"}
var _v12out:Array[Dictionary]=[]
var _v12pose:Array[Dictionary]=[]
var _v12express:Array[Dictionary]=[]
var _v12_face_lib:Script
var _v12_look_family:=""
var _v12_face_id:=""
func _manifest_list(filename:String,key:String,glb:=true)->Array[Dictionary]:
    var rows:Array[Dictionary]=[]
    var src:="res://assets/character/"+filename+".json"
    if not FileAccess.file_exists(src):return rows
    var book:Variant=JSON.parse_string(FileAccess.get_file_as_string(src))
    if not book is Dictionary or not book.get(key) is Array:return rows
    var seen:={}
    for value:Variant in book[key]:
        if not value is Dictionary:continue
        var id:=str(value.get("id",""));var title:=str(value.get("title",""))
        if not id.is_valid_identifier() or seen.has(id) or title.strip_edges().is_empty():continue
        if glb:
            var file:=str(value.get("path",""));var stem:=file.get_file().get_basename()
            if not stem.is_valid_identifier() or file!="res://assets/character/"+stem+".glb" or not ResourceLoader.exists(file,"PackedScene"):continue
        seen[id]=true;rows.append(value)
    return rows
func _v12_new_index(which:String,i:int)->int:
    var start:=OUTFITS.size()+_style_bank.styles.size()+_style_bank.poses.size()+_v12_samples.size()
    return start+i if which=="outfit" else start+_v12out.size()+i
func _v12_record(index:int)->Dictionary:
    if _is_v12_study(index):return _v12_samples[index-OUTFITS.size()-_style_bank.styles.size()-_style_bank.poses.size()]
    var k:=index-_v12_new_index("outfit",0)
    if k>=0 and k<_v12out.size():return _v12out[k]
    k=index-_v12_new_index("pose",0)
    if k>=0 and k<_v12pose.size():return _v12pose[k]
    return {}
func _v12_family(index:int)->String:
    var row:=_v12_record(index)
    var k:=index-_v12_new_index("outfit",0)
    if k>=0 and k<_v12out.size():return str(row.id)
    if row.has("compatible") and row.compatible is Array and not row.compatible.is_empty():
        return _v12_look_family if _v12_look_family in row.compatible else str(row.compatible[0])
    if _is_v12_study(index):
        return str({"v12_terminal_palms":"terminal","v12_sage_pick":"sage","v12_winter_give":"winter"}.get(row.id,""))
    return "terminal" if index in [0,OUTFITS.size()-1] else ""
func _v12_live_expression(actor:Node3D)->bool:
    return is_instance_valid(actor) and _v12_face_lib!=null and _v12_face_lib.has_method("supports") and _v12_face_lib.call("supports",actor)
func _v12_expression(id:String)->bool:
    if not _opened or _busy or not _v12_live_expression(_frozen):return false
    var success:bool=_v12_face_lib.call("apply",_frozen,id)
    if success and _onsite_shown and _v12_live_expression(_onsite):_v12_face_lib.call("apply",_onsite,id)
    elif success and _back==0:_select_back(1)
    if success:_v12_face_id=id;_v12desk.refresh()
    return success
var _onsite:Node3D
var _onsite_shown:=false
var _source_was_visible:=true
func _fits_plinth(index:int)->bool:
    if _active_room!=1:return false
    var data:=_v12_record(index)
    if data.is_empty():return false
    # Only a standing, self-supporting study may replace the central sculpture.
    return data.get("kind","")=="stand" and str(data.get("support","")).is_empty()
func _onsite_mode(show_proxy:bool)->void:
    if not is_instance_valid(_onsite) or not is_instance_valid(_initial_target):return
    _onsite.visible=show_proxy
    if show_proxy==_onsite_shown:return
    _onsite_shown=show_proxy
    if show_proxy and not _v12_face_id.is_empty() and _v12_live_expression(_onsite):_v12_face_lib.call("apply",_onsite,_v12_face_id)
    _initial_target.visible=not show_proxy and _source_was_visible
    var g=get_parent()
    if _active_room==1 and g!=null and g.get("coast")!=null and g.coast.has_method("set_sculpture"):
        g.coast.set_sculpture(1,_onsite if show_proxy else _initial_target)
func _drop_onsite()->void:
    if not is_instance_valid(_onsite):return
    _onsite_mode(false)
    if _onsite.is_inside_tree():_onsite.get_parent().remove_child(_onsite)
    _onsite.queue_free();_onsite=null;_onsite_shown=false
func _v12_read_samples()->void:
    _v12out=_manifest_list("v12_wardrobe_catalog","outfits")
    _v12pose=_manifest_list("v12_pose_catalog","poses")
    _v12express=_manifest_list("v12_expression_catalog","expressions",false)
    var faces:="res://assets/character/v12_faces.gd"
    if ResourceLoader.exists(faces,"Script"):_v12_face_lib=load(faces)
    _v12_samples.clear()
    var path:="res://assets/character/v12_lookbook.json"
    if not FileAccess.file_exists(path):return
    var book:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
    if not book is Dictionary or not book.get("studies") is Array:return
    var seen:={}
    for row:Variant in book.studies:
        if not row is Dictionary:continue
        var title:=str(row.get("title","")).strip_edges()
        var id:=str(row.get("id",""))
        var file:=str(row.get("path",""))
        if title.is_empty() or id.is_empty() or not id.is_valid_identifier() or seen.has(id):continue
        var stem:=file.get_file().get_basename()
        if not stem.is_valid_identifier() or file!="res://assets/character/"+stem+".glb" or not ResourceLoader.exists(file,"PackedScene"):continue
        if not V12_STUDY_POSES.has(id) or file=="res://assets/character/"+id+".glb":continue
        var current:Dictionary={}
        for pose:Dictionary in _v12pose:
            if str(pose.id)==V12_STUDY_POSES[id]:current=pose;break
        if current.is_empty():continue
        # Curated entry must reuse the final sculpture, or a matching revision
        # baked from it solely to retain a specific facial expression.
        if file!=str(current.path) and (str(current.get("sha256","")).is_empty() or str(row.get("uses_pose_sha256",row.get("pose_source_sha256","")))!=str(current.sha256)):continue
        seen[id]=true
        _v12_samples.append(row)
func _is_v12_study(index:int)->bool:
    return index>=OUTFITS.size()+_style_bank.styles.size()+_style_bank.poses.size() and index<OUTFITS.size()+_style_bank.styles.size()+_style_bank.poses.size()+_v12_samples.size()

var _style_menu:OptionButton
var _face_menu:OptionButton
var _frozen:Node3D
var _face_names:Array[StringName]=[]

func _portrait_path(target:Node3D)->String:
    return PORTRAIT_ALIASES.get(target.scene_file_path,target.scene_file_path)

func _choose_expression(i:int)->void:
    if _busy or not is_instance_valid(_frozen) or i<0 or i>_face_names.size():return
    if _back==0:_select_back(1)
    var id:=_face_names[i-1] if i>0 else &"quiet"
    if _v12_live_expression(_frozen) and _v12_expression(str(id)):
        _studio_vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS

var _style_keys:PackedInt32Array=[]

func _outfit_info(i:int) -> Array:
    if i==TEA_OUTFIT and ResourceLoader.exists(TEA_SEATED,"PackedScene"):
        return [OUTFITS[i][0],TEA_SEATED]
    if i<OUTFITS.size():return OUTFITS[i]
    var row:Dictionary=_expanded_rows()[i-OUTFITS.size()]
    return [row.title,row.path]

func _expanded_rows()->Array:
    return _style_bank.styles+_style_bank.poses+_v12_samples+_v12out+_v12pose

func _fill_styles(target:Node3D)->void:
    _style_menu.clear()
    _style_menu.add_item("衣装册")
    _style_keys.clear()
    var pose:="stand"
    var source:=target.scene_file_path.get_file()
    if source.begins_with("isla_tea") or source.begins_with("isla_writing") or source.begins_with("isla_tide"):pose="sit"
    elif source.begins_with("isla_pier"):pose="lean"
    elif source.begins_with("isla_ribbon"):pose="reach"
    for entry in _style_bank.poses:
        if entry.path==target.scene_file_path:
            pose=entry.kind
            break
    if _is_item:
        _style_menu.hide()
        return
    for i in _style_bank.styles.size():
        var row:Dictionary=_style_bank.styles[i]
        if pose not in row.compatible:continue
        _style_menu.add_item(row.family+"　/　"+row.title)
        _style_keys.append(i+OUTFITS.size())
    _style_menu.visible=not _style_keys.is_empty()
    _style_menu.select(0)

func _open_studio_picker(menu:OptionButton)->void:
    if not _settings:_toggle_settings()
    _set_tab(0)
    # Showing the page and reflowing its option boxes can take a layout pass.
    # Do not try to anchor the menu until the control has a visible rectangle.
    await get_tree().process_frame
    await get_tree().process_frame
    if _opened and not _busy and _settings and _which_tab==0 and menu.is_visible_in_tree():
        menu.show_popup()

func _choose_style(i:int)->void:
    if i>0 and i<=_style_keys.size():_choose_outfit(int(_style_keys[i-1]))
    _style_menu.select(0)

var _busy := false
var _show_tools := true
var _settings := false
var _was_disabled := false
var _base := Vector3.ZERO
var _h := 1.6
var _shot := 0
var _back := 1
var _ratio := 0
var _pixels := 0
var _angle := 0.0
var _pitch := 0.0
var _yaw := 0.0
var _centre := Vector3.ZERO
var _seated := false # Kept for legacy tea and existing QA callers.
var _pose_profile: Dictionary = {}
var _pose_bounds := AABB()
var _pose_scale := 1.0
var _subject_heading := 0.0
var _heading := 0.0
var _extra := Vector3.ZERO
var _zoom := 1.0
var _span := 1.0
var _min_width := 0.0
var _ortho := false
var _finish := 0
var _pencil: ShaderMaterial
var _fov := 30.0
var _iso := 1.0
var _temperature := 0.0
var _moving := 0
var _last_saved := ""

var _scene_vp: SubViewport
var _studio_vp: SubViewport
var _scene_cam: Camera3D
var _studio_cam: Camera3D
var _display: TextureRect
var _stage: Node3D
var _support
var _support_btn:Button
var _with_support:=true
var _shell: CanvasLayer
var _paper: MeshInstance3D
var _frame_ticket:=0
var _awaiting_fresh_frame:=false
var _grid: ColorRect
var _lights: Array[DirectionalLight3D] = []
var _clay: StandardMaterial3D
var _surfaces: Array[GeometryInstance3D] = []
var _pencil_ready: Array[bool] = []
var _unassigned_paint: StandardMaterial3D
var _source_mats: Array[Material] = []
var _overlays: Array[Material] = []
var _layout: Control
var _hud: Control
var _info: Label
var _notify: Label
var _tools_scroll: ScrollContainer
var _tools: PanelContainer
var _projection_btn: Button
var _background_btn: Button
var _material_btn: Button
var _frame_btn: Button
var _quality_btn: Button
var _wardrobe_btn: Button
var _photo_menu: OptionButton
var _light_menu: OptionButton
var _key_rise := .62
var _fill := .30
var _edge := .78
var _offset_x := 0.0
var _folder_btn: Button
var _save_btn: Button
var _tool_btn: Button
var _options: Array[Button] = []
var _picked: StyleBoxFlat
var _plain: StyleBoxFlat
var _accent: StyleBoxFlat
var _hot: StyleBoxFlat
var _sliders: Array[HSlider] = []
var _meter_text: Array[Label] = []
var _notif_seq := 0

func set_museum_light(index: int) -> void:
    # The museum rig never changes a studio photograph mid-session.
    _museum_mood = clampi(index,0,3)
    for ink in _ink_library.values():
        ink.set_shader_parameter("museum_light",_museum_mood)

func set_museum_key_angle(degrees:float) -> void:
    # Same world-space direction as the second sun in coast.gd. Set the
    # four shared brushes, not a per-frame/per-triangle material copy.
    _museum_key=Vector3(-.43,.52,-.85).normalized().rotated(Vector3.UP,deg_to_rad(degrees))
    for ink in _ink_library.values():
        ink.set_shader_parameter("key_direction",_museum_key)

func style_exhibit(target: Node3D, outfit_source: String = "") -> void:
    var authored_source := target.scene_file_path
    if authored_source.begins_with("res://assets/character/") and authored_source.get_extension() == "glb":
        outfit_source = authored_source.get_file().get_basename()
    # Static sculpture only. Leave other assets and any non-coloured import alone.
    if target is MeshInstance3D:
        var part := target as MeshInstance3D
        var tag := String(part.name)
        if part.mesh != null and part.mesh.get_surface_count() > 0:
            var m := part.mesh.surface_get_material(0)
            var labelled := m != null and m.resource_name.contains("__Pigment")
            var painted: bool = part.mesh is ArrayMesh and ((part.mesh as ArrayMesh).surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR) != 0
            if painted and (labelled or tag in FACE_DETAIL_LAYERS or tag.begins_with("Eye_") or tag.begins_with("Hair_") or tag.begins_with("Face_") or tag.begins_with("Skin_")):
                var region := 0
                if tag.begins_with("Skin_") or tag=="Face_Porcelain": region = 1
                elif tag in FACE_DETAIL_LAYERS or tag.begins_with("Eye_") or tag.begins_with("Ink_") or tag.begins_with("Face_"): region = 2
                elif tag.begins_with("Hair_"): region = 3
                var textile: int = FABRICS.for_shell(tag,outfit_source) if labelled and region == 0 else 0
                var white_garment := region == 0 and tag.begins_with("Uniform_")
                var material_key := (30 if white_garment else region) if textile == 0 else 10 + textile
                if not _ink_library.has(material_key):
                    var ink := ShaderMaterial.new()
                    ink.shader = TOON if textile == 0 else FABRICS.CLOTH
                    ink.set_shader_parameter("region",region)
                    ink.set_shader_parameter("white_garment",white_garment)
                    if textile > 0:
                        ink.resource_name = "MatteTextile_%d" % textile
                        ink.set_shader_parameter("fabric_family",textile)
                    ink.set_shader_parameter("museum_light",_museum_mood)
                    ink.set_shader_parameter("key_direction",_museum_key)
                    _ink_library[material_key] = ink
                part.material_override = _ink_library[material_key]
    for child in target.get_children():
        if child is Node3D:
            style_exhibit(child,outfit_source)

func is_open() -> bool:
    return _opened

func open(target: Node3D, base_pos: Vector3, height: float) -> void:
    _open_model(target, base_pos, height, false)

func open_outfit(target: Node3D, base_pos: Vector3, height: float) -> void:
    _open_model(target, base_pos, height, true)

# Pose profile points are in authored asset-local metres, relative to base_pos.
# The optional heading turns the portrait orbit, never the anchor points.
# Existing 3-argument callers retain the tea pose's authored closeups.
func open_pose(target: Node3D, base_pos: Vector3, height: float, profile: Dictionary = {}) -> void:
    var data := profile.duplicate(true)
    if data.is_empty():
        var scale_y := maxf(.001,target.global_basis.y.length()) if is_instance_valid(target) else 1.
        data = {
            "full": Vector3(0,.52*height,-.15*height)/scale_y,
            "half": Vector3(0,.721*height,-.092*height)/scale_y,
            "face": Vector3(0,1.4448-.354,-.0352-.0135),
            "eyes": Vector3(0,1.4235-.354,-.089-.0135),
            "full_min": Vector2(1.34,.73)*height/scale_y,
            "half_size": Vector2(.705,.49)*height/scale_y,
        }
    _open_model(target, base_pos, height, false, data)

# Museum API. Work in the asset root frame, not world coordinates. This also
# lets a first visit to any gallery read one detached neutral bust without
# inserting a hidden exhibit or an additional visible light.
func _centroid(subject:Node3D, prefix:String) -> Vector3:
    var m := subject.find_child(prefix+"*",true,false) as MeshInstance3D
    if not is_instance_valid(m) or m.mesh == null or m.mesh.get_surface_count()==0:
        return Vector3.INF
    var id := m.mesh.get_instance_id()
    if not _anchor_cache.has(id):
        var arr := m.mesh.surface_get_arrays(0)
        var points:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
        if points.is_empty(): return Vector3.INF
        # Scalar GDScript floats accumulate in double precision. Summing all
        # positions into a 32-bit vector can drift on a detailed facial shell.
        var sx:=0.
        var sy:=0.
        var sz:=0.
        for v in points:
            sx+=v.x
            sy+=v.y
            sz+=v.z
        _anchor_cache[id]=Vector3(sx/points.size(),sy/points.size(),sz/points.size())
    var local:Vector3=_anchor_cache[id]
    var part:Node=m
    while part!=null and part!=subject:
        if part is Node3D: local=(part as Node3D).transform*local
        part=part.get_parent()
    return local if part==subject else Vector3.INF

func _can_orient(iris:Vector3,ear:Vector3,face:Vector3)->bool:
    if not iris.is_finite() or not ear.is_finite() or not face.is_finite():return false
    return (iris-ear).cross(face-ear).length_squared()>1.e-12

func _reference_neutral(target:Node3D)->void:
    if _neutral_known:return
    var path:=str(OUTFITS[0][1])
    var reference:=target
    if reference.scene_file_path!=path:
        if not ResourceLoader.exists(path,"PackedScene"):return
        var source:=load(path) as PackedScene
        if source==null:return
        reference=source.instantiate() as Node3D
        if reference==null:return
    var iris:=_centroid(reference,"Eye_RubyIris")
    var ear:=_centroid(reference,"Skin_Pinna")
    var face:=_centroid(reference,"Face_Porcelain")
    if reference!=target:reference.free()
    if _can_orient(iris,ear,face):
        _neutral_inverse=Basis.looking_at(iris-ear,face-ear).transposed()
        _neutral_known=true

func _gaze(iris:Vector3,ear:Vector3,face:Vector3)->Vector3:
    if not _neutral_known or not _can_orient(iris,ear,face):
        return Vector3.FORWARD
    # Compare two rigid head frames. The eye-to-ear vector is tilted even
    # on a straight head. Undo its native tilt before measuring yaw/pitch;
    # no fixed angle or assumption that the local roll is zero.
    var now:=Basis.looking_at(iris-ear,face-ear)
    return (now*_neutral_inverse*Vector3.FORWARD).normalized()

func _landmarks(target: Node3D, bounds: AABB) -> Dictionary:
    var centre:=bounds.get_center()
    var high:=maxf(bounds.size.y,.001)
    var iris:=_centroid(target,"Eye_RubyIris")
    var ear:=_centroid(target,"Skin_Pinna")
    var face:=_centroid(target,"Face_Porcelain")
    _reference_neutral(target)
    var delta:=_gaze(iris,ear,face)
    if not iris.is_finite(): iris=centre+Vector3(0,.39*high,-.05*high)
    if not face.is_finite(): face=iris+Vector3(0,.022,.061)
    var turn:=rad_to_deg(atan2(-delta.x,-delta.z))
    var look:=rad_to_deg(asin(clampf(delta.y,-1.,1.)))
    if absf(look)<.2:look=0.
    if absf(turn)<.2:turn=0.
    var focus:=face.lerp(iris,.31)
    var half:=focus.lerp(centre,.31)
    var portrait:=clampf(look*.75,-8.,26.)
    var narrow:=.96 if high<1.39 else 1.06
    return {"full":centre,"half":half,"face":focus,"eyes":iris,
        "full_min":Vector2(1.145,.68)*high,"half_size":Vector2(narrow,.69),
        "face_size":Vector2(.376,.372),"eyes_size":Vector2(.113,.204),
        "heading_degrees":turn,"portrait_pitch":portrait,
        "measured_pitch":look,"centroid":face}

func open_exhibit(target:Node3D, room:int=0, profile:Dictionary={}) -> void:
    if _busy or not is_instance_valid(target) or not target.is_inside_tree(): return
    var opts:=profile.duplicate(true)
    opts["_room"]=room
    opts["_catalog"]=true
    if not opts.has("studio_only"):
        # The live hall is optional. Seated/cabinet studies use the isolated
        # sculpture, so orbiting cannot run through a table or window.
        opts["studio_only"]=false
    _open_model(target,target.global_position,1.6*target.global_basis.y.length(),true,opts)

func open_object(target:Node3D, title:String, description:String="") -> void:
    if _busy or not is_instance_valid(target) or not target.is_inside_tree():return
    var profile:={"_item":true,"_title":title,"_description":description,"studio_only":true}
    # Art-directed first angles, attached to the actual object. No matching
    # against translated display names or stale room indices.
    if target.has_meta("portrait_yaw"):
        profile["heading_degrees"]=-float(target.get_meta("portrait_yaw"))
    if target.has_meta("portrait_pitch"):
        profile["item_pitch"]=clampf(float(target.get_meta("portrait_pitch")),-10.,66.)
    if target.has_meta("portrait_back"):
        profile["item_back"]=clampi(int(target.get_meta("portrait_back")),1,SETS.size()-1)
    _open_model(target,target.global_position,1.,false,profile)

func _read_subject(target:Node3D) -> void:
    _v12_look_family=_v12_family(_outfit);_v12_face_id=""
    _outfit_caption=str(_outfit_info(_outfit)[0])
    if _outfit==1 and target.find_child("Uniform_WinterCoat*",true,false)!=null:
        _outfit_caption="冬季外套"
    if not _is_item:_v12desk.track(target)
    _pose_scale=maxf(.0001,target.global_basis.y.length())
    _subject_heading=atan2(target.global_basis.z.x,target.global_basis.z.z)
    _pose_bounds=_local_mesh_bounds(target,_base,_subject_heading,_pose_scale)
    if _catalog:
        _pose_profile=_landmarks(target,_pose_bounds)
        if _outfit==_initial_outfit:
            _pose_profile.merge(_requested_profile,true)
        else: _pose_profile["studio_only"]=not _fits_plinth(_outfit)
        _h=maxf(.02,_pose_bounds.size.y*_pose_scale)
    elif _is_item:
        _pose_profile=_requested_profile.duplicate(true)
        _h=maxf(.01,_pose_bounds.size.length()*_pose_scale)
        _pose_profile["full"]=_pose_bounds.get_center()
        _pose_profile["full_min"]=Vector2(.42,.45)*(_h/_pose_scale)
    _seated=not _pose_profile.is_empty()
    _heading=_subject_heading+deg_to_rad(_pose_number("heading_degrees",0.))

func _open_model(target: Node3D, base_pos: Vector3, height: float, from_station: bool, profile: Dictionary = {}) -> void:
    if _busy or not is_instance_valid(target) or not target.is_inside_tree():
        return
    if not is_instance_valid(_shell):
        _setup_view()
    _base = base_pos
    _h = maxf(.1, height)
    _pose_profile = profile.duplicate(true)
    _requested_profile=profile.duplicate(true)
    _catalog=bool(profile.get("_catalog",false))
    _is_item=bool(profile.get("_item",false))
    _active_room=int(profile.get("_room",0))
    _item_text=str(profile.get("_description",""))
    _item_title=str(profile.get("_title",""))
    _drop_onsite()
    _initial_target = target
    _source_was_visible=target.visible
    if not _is_item and _style_bank.styles.is_empty():_style_bank.scan()
    if not _is_item and _style_bank.poses.is_empty():_style_bank.scan_poses()
    if not _is_item:_v12_read_samples()
    _fill_styles(target)
    _initial_outfit = 0
    if from_station:
        for i in OUTFITS.size()+_expanded_rows().size():
            if target.scene_file_path != "" and _portrait_path(target)==_outfit_info(i)[1]:
                _initial_outfit=i
                break
    _outfit=_initial_outfit
    _read_subject(target)
    _wardrobe.clear()
    _wardrobe.append(_initial_outfit)
    if (_catalog or not _seated) and not _is_item:
        for i in (OUTFITS.size() if _catalog else 4):
            if i!=_initial_outfit and ResourceLoader.exists(_outfit_info(i)[1],"PackedScene"): _wardrobe.append(i)
    if _catalog and not _is_item:
        for i in _style_bank.poses.size():
            var key:int=OUTFITS.size()+_style_bank.styles.size()+i
            if key!=_initial_outfit:_wardrobe.append(key)
    _wardrobe.sort()
    _wardrobe_btn.visible = _wardrobe.size()>1
    for i in _options.size():
        _options[i].visible=not _is_item or i in [0,4,5,6]
        _options[i].text=("%d  "%(i+1))+(("正面" if i==0 else ("侧面" if i==4 else SHOTS[i])) if _is_item else SHOTS[i])
    _caption.text=_item_text
    _caption.visible=_is_item and not _item_text.is_empty()
    _heading_label.text=_item_title if _is_item else ("07    /    星光留影" if _active_room==7 else "ISLA    /    81920      角色鉴赏")
    _photo_menu.visible=not _is_item
    _hint.text="左键环绕    右键平移    滚轮缩放    R 复位    B 背景    M 材质    G 构图线"
    if _wardrobe.size()>1: _hint.text+="    K 造型"

    # Withhold the previously presented texture until this subject renders.
    _frame_ticket+=1
    _awaiting_fresh_frame=true
    _display.texture=null
    _clear_stage()
    _with_support=true
    _copy_subject(target)
    _place_support(target)
    if _surfaces.is_empty():
        _back = 0
        if _is_item:
            _clear_stage()
            _initial_target=null
            _is_item=false
            _pose_profile.clear()
            _awaiting_fresh_frame=false
            if _opened:close()
            else:viewer_closed.emit()
            return
    if not _opened:
        _was_disabled = get_viewport().disable_3d
    _opened = true
    _settings = false
    _show_tools = true
    _v12desk.fresh()
    _moving = 0
    _ratio = 0
    _back = (3 if _active_room in [7,9] else (6 if _active_room==8 else 1)) if not _surfaces.is_empty() else 0
    if _is_item and not _surfaces.is_empty():_back=int(_pose_profile.get("item_back",1))
    if _catalog and not _is_item and not bool(_pose_profile.get("studio_only",false)) and _active_room!=7:_back=0
    _grid_on=false
    _guide.visible=false
    _which_tab=0
    _angle=0.
    _temperature=0.
    _fill=.30
    _edge=.78
    _key_rise=.62
    _fov=30.
    _iso=1.
    _exposure=0.
    _vignette=0.
    _plane=0.
    _blur=0.
    _stroke=1.
    _levels=1.
    _highlight=1.
    _sync_meters()
    _photo_menu.select(0)
    _light_menu.select(0)
    _set_tab(0)
    _finish = 0
    _apply_materials()
    _ortho = false
    _hud.visible = true
    _tools.visible = false
    _notify.visible = false
    _shell.visible = true
    # The two subviewports render without duplicating the parent walk camera.
    get_viewport().disable_3d = true
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    _set_shot(0)
    _select_back(_back)
    if _active_room==7:
        _load_lights(6)
        _select_back(3)
        _set_shot(1)
    if not _is_item and _active_room==7:_v12desk.go(3)
    _v12desk.sync()
    _window_resized()
    _present_new_subject()

func close() -> void:
    if not _opened or _busy:
        return
    _opened = false
    _frame_ticket+=1
    _awaiting_fresh_frame=false
    _display.texture=null
    _moving = 0
    _shell.visible = false
    _notif_seq += 1
    get_viewport().disable_3d = _was_disabled
    _studio_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
    _scene_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
    _film.hide()
    _clear_stage()
    _initial_target = null
    _pose_profile.clear()
    _seated = false
    _is_item=false
    _catalog=false
    _active_room=0
    _requested_profile.clear()
    _grid_on=false
    key_angle_changed.emit(0.0)
    viewer_closed.emit()

func _place_support(target:Node3D) -> void:
    if _is_item or _surfaces.is_empty():return
    var tag:=_portrait_path(target).get_file().get_basename()
    var mounted_tea:=tag=="isla_tea_seated"
    if _outfit>=OUTFITS.size():tag=str(_expanded_rows()[_outfit-OUTFITS.size()].get("support",""))
    if mounted_tea and tag=="isla_tea":tag="isla_tea_seated"
    if tag not in ["isla_tea","isla_tea_seated","isla_writing","isla_pier","isla_tide"]:return
    _support=SUPPORTS.new()
    _support.assemble(tag)
    _stage.add_child(_support)
    _support.global_transform=Transform3D(Basis(Vector3.UP,_subject_heading).scaled(Vector3.ONE*_pose_scale),_base)
    _support.visible=_with_support and _back!=0

func _toggle_support()->void:
    if _busy or not is_instance_valid(_support):return
    if _back==0:
        _toast("现场使用原展厅家具，请先按 B 切换棚景")
        return
    _with_support=not _with_support
    _apply_camera()
    _toast(_support.title+("已保留" if _with_support else "已隐藏"),1.3)

func _frame_bounds()->AABB:
    if is_instance_valid(_support) and _with_support and _back!=0:
        return _pose_bounds.merge(_support.envelope)
    return _pose_bounds

func _clear_stage() -> void:
    _drop_onsite()
    _anchor_cache.clear()
    _frozen=null
    _support=null
    _surfaces.clear()
    _pencil_ready.clear()
    _source_mats.clear()
    _overlays.clear()
    for old in _stage.get_children():
        _stage.remove_child(old)
        old.queue_free()

func _studio_material(m: Material) -> Material:
    if not m is ShaderMaterial or (m as ShaderMaterial).shader not in [TOON,FABRICS.CLOTH]:return m
    var key:=m.get_instance_id()
    if not _studio_inks.has(key):
        var ink:=m.duplicate() as ShaderMaterial
        ink.set_shader_parameter("studio",true)
        _studio_inks[key]=ink
    return _studio_inks[key]

func _has_vertex_paint(mesh:Mesh,surface:int) -> bool:
    return mesh is ArrayMesh and ((mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR)!=0

func _studio_source(material:Material,mesh:Mesh,surface:int) -> Material:
    if material:return _studio_material(material)
    if not _has_vertex_paint(mesh,surface):return null
    # A vertex-coloured surface without an explicit material otherwise
    # falls back to Godot's white default material.
    if not is_instance_valid(_unassigned_paint):
        _unassigned_paint=StandardMaterial3D.new()
        _unassigned_paint.resource_name="Studio_UnassignedPigment"
        _unassigned_paint.vertex_color_use_as_albedo=true
        _unassigned_paint.vertex_color_is_srgb=false
        _unassigned_paint.cull_mode=BaseMaterial3D.CULL_DISABLED
        _unassigned_paint.roughness=.78
    return _unassigned_paint

func _pigment_pencil(mesh:Mesh,surface:int,material:Material) -> bool:
    # The pencil shader reads linear per-vertex RGB only. It cannot replace
    # a texture, per-instance tint, base pigment, or translucent glazing.
    if not _has_vertex_paint(mesh,surface):return false
    if material is ShaderMaterial:return (material as ShaderMaterial).shader in [TOON,FABRICS.CLOTH]
    if material is BaseMaterial3D:
        var base:=material as BaseMaterial3D
        return base.vertex_color_use_as_albedo and not base.vertex_color_is_srgb and base.albedo_color==Color.WHITE and base.albedo_texture==null and base.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED
    return false

func _remember_piece(piece:GeometryInstance3D,xform:Transform3D,pencil_ready:bool) -> void:
    _stage.add_child(piece)
    piece.global_transform=xform
    if _is_item:piece.set_meta(&"inspection_target_id",_initial_target.get_instance_id())
    _surfaces.append(piece)
    _source_mats.append(piece.material_override)
    _overlays.append(piece.material_overlay)
    _pencil_ready.append(pencil_ready)

func _piece(src:MeshInstance3D) -> void:
    var piece:=MeshInstance3D.new()
    piece.name=src.name
    piece.mesh=src.mesh
    piece.cast_shadow=src.cast_shadow
    piece.material_override=_studio_material(src.material_override)
    piece.material_overlay=src.material_overlay
    piece.transparency=src.transparency
    var pencil_ready:=src.mesh.get_surface_count()>0 and is_zero_approx(src.transparency) and not src.material_overlay
    for surface in src.mesh.get_surface_count():
        # Resolve the effective source (node override > slot override >
        # the mesh's own material), not the first material in the mesh.
        var paint:=_studio_source(src.get_active_material(surface),src.mesh,surface)
        if not piece.material_override and paint!=src.mesh.surface_get_material(surface):
            piece.set_surface_override_material(surface,paint)
        pencil_ready=pencil_ready and _pigment_pencil(src.mesh,surface,paint)
    _remember_piece(piece,src.global_transform,pencil_ready)

func _batch_copy(src:MultiMeshInstance3D) -> void:
    var frozen:=INSPECTION_MESH.bake(src.multimesh,src.material_override)
    var piece:GeometryInstance3D
    if frozen:
        var m:=MeshInstance3D.new()
        m.mesh=frozen
        m.set_meta(&"authored_pigments_baked",true)
        for i in frozen.get_surface_count():
            if src.material_override==null and frozen.surface_get_material(i)==null:
                m.set_surface_override_material(i,_studio_source(null,frozen,i))
        piece=m
    else:
        # Unsupported or too large. Preserve the original source draw.
        var batch:=MultiMeshInstance3D.new()
        batch.multimesh=src.multimesh
        piece=batch
    piece.name=src.name
    piece.material_override=_studio_material(src.material_override)
    piece.material_overlay=src.material_overlay
    piece.transparency=src.transparency
    piece.cast_shadow=src.cast_shadow
    _remember_piece(piece,src.global_transform,false)

func _mm_transform(mm:MultiMesh,index:int) -> Transform3D:
    if mm.has_meta("_lens_xforms"):
        var list:Variant=mm.get_meta("_lens_xforms")
        if index<list.size():return list[index]
    return mm.get_instance_transform(index)

func _copy_subject(target:Node3D) -> void:
    if not _is_item and _v12_live_expression(target):
        var copy:=target.duplicate(0) as Node3D
        if copy:
            for ap in copy.find_children("*","AnimationPlayer",true,false):
                ap.autoplay=&"";ap.stop()
            _stage.add_child(copy);copy.global_transform=target.global_transform
            _frozen=copy
    elif not _is_item and target.scene_file_path in PORTRAIT_ALIASES:
        _frozen=STILL_POSE.mount(target,_stage)
    _face_menu.clear()
    _face_menu.add_item("此刻的神情")
    _face_names.clear()
    if _v12_live_expression(_frozen):
        for option in _v12express:
            var id:=str(option.get("id",""))
            if id.is_empty() or id=="quiet":continue
            _face_names.append(StringName(id))
            _face_menu.add_item(str(option.get("title",id)))
    _face_menu.visible=not _face_names.is_empty()
    _face_menu.select(0)
    if not is_instance_valid(_frozen):
        _copy_meshes(target)
        return
    for piece in STILL_POSE.sculpt_meshes(_frozen):
        if not piece.is_visible_in_tree() or not piece.mesh:continue
        piece.material_override=_studio_material(piece.material_override)
        var pencil_ready:=piece.mesh.get_surface_count()>0 and is_zero_approx(piece.transparency) and not piece.material_overlay
        for surface in piece.mesh.get_surface_count():
            var paint:=_studio_source(piece.get_active_material(surface),piece.mesh,surface)
            if not piece.material_override and paint!=piece.mesh.surface_get_material(surface):piece.set_surface_override_material(surface,paint)
            pencil_ready=pencil_ready and _pigment_pencil(piece.mesh,surface,paint)
        _surfaces.append(piece)
        _source_mats.append(piece.material_override)
        _overlays.append(piece.material_overlay)
        _pencil_ready.append(pencil_ready)

func _copy_meshes(n: Node) -> void:
    if n is MeshInstance3D:
        var src:=n as MeshInstance3D
        if src.mesh and src.is_visible_in_tree():
            _piece(src)
    elif _is_item and n is Label3D and n.is_visible_in_tree():
        # Keep authored lettering (stamp date, tea tags), not a room sign.
        var words:=(n as Label3D).duplicate(0) as Label3D
        _stage.add_child(words)
        words.global_transform=n.global_transform
        words.visibility_range_end=0.
        words.visibility_range_begin=0.
    elif _is_item and n is MultiMeshInstance3D and n.is_visible_in_tree():
        var batch:=n as MultiMeshInstance3D
        var mm:=batch.multimesh
        if mm and mm.mesh and mm.instance_count>0 and mm.visible_instance_count!=0:
            _batch_copy(batch)
    for child in n.get_children(): _copy_meshes(child)

func _cycle_outfit() -> void:
    if _busy or not _opened or _wardrobe.size()<2:return
    _choose_outfit(_wardrobe[(_wardrobe.find(_outfit)+1)%_wardrobe.size()])

func _choose_outfit(index:int)->void:
    if _busy or not _opened or _is_item or index<0 or index>=OUTFITS.size()+_expanded_rows().size():return
    var model:=_initial_target
    var loaded:=index!=_initial_outfit or not is_instance_valid(model)
    if loaded:
        var packed:=load(_outfit_info(index)[1]) as PackedScene
        if not packed:
            _toast("这件造型暂不可用")
            return
        var raw:=packed.instantiate()
        model=raw as Node3D
        if not model:
            raw.free()
            _toast("这件造型暂不可用")
            return
        _studio_vp.add_child(model)
        model.global_position=_base
        model.global_rotation.y=_subject_heading
        model.scale=Vector3.ONE*_pose_scale
        if not _has_visible_mesh(model):
            model.queue_free()
            _toast("这件造型暂不可用")
            return
        style_exhibit(model)
    var prior_yaw:=_yaw
    var prior_zoom:=_zoom
    var prior_pitch:=_pitch
    var old_pitch:=deg_to_rad(_pose_number("portrait_pitch",0.))
    var was_live:=_back==0
    _outfit=index
    _clear_stage()
    _pose_profile=_requested_profile.duplicate(true)
    _read_subject(model)
    _fill_styles(model)
    _copy_subject(model)
    var card:=_v12_record(index)
    var pose_key:String=str(card.get("id",""))
    if V12_STUDY_POSES.has(pose_key):pose_key=str(V12_STUDY_POSES[pose_key])
    if V12_POSE_FACES.has(pose_key):
        for study:Dictionary in _v12_samples:
            if V12_STUDY_POSES.get(str(study.id),"")==pose_key:card=study;break
        if not bool(card.get("baked_face",false)) and _v12_live_expression(_frozen):
            var face:=str(card.get("face_id",V12_POSE_FACES[pose_key]))
            if _v12_face_lib.call("apply",_frozen,face):_v12_face_id=face
    _place_support(model)
    if loaded:
        if _fits_plinth(index):
            var onsite_transform:=model.global_transform
            model.reparent(_scene_vp,false);model.global_transform=onsite_transform
            _onsite=model;_onsite.visible=false
            style_exhibit(_onsite)
            _onsite_mode(was_live)
        else:
            _studio_vp.remove_child(model);model.queue_free()
    if _back==0 and _outfit!=_initial_outfit and not is_instance_valid(_onsite):_select_back(1)
    elif _outfit==_initial_outfit and _catalog and _active_room!=7:_select_back(0)
    _set_shot(_shot)
    _yaw=prior_yaw
    _pitch=clampf(prior_pitch-old_pitch+deg_to_rad(_pose_number("portrait_pitch",0.)),deg_to_rad(-10.),deg_to_rad(66.)) if _shot in [2,3,4,6] else (_pitch if absf(prior_pitch)<.001 else prior_pitch)
    _zoom=prior_zoom
    _apply_materials()
    _apply_camera()
    if _v12desk:_v12desk.refresh()
    _toast(_outfit_caption,1.5)

func _has_visible_mesh(node: Node) -> bool:
    if node is MeshInstance3D and node.mesh and node.is_visible_in_tree():
        return true
    for child in node.get_children():
        if _has_visible_mesh(child):
            return true
    return false

func _new_viewport(separate_world: bool) -> SubViewport:
    var v := SubViewport.new()
    v.name = "PortraitStudio" if separate_world else "InSitu"
    v.render_target_update_mode = SubViewport.UPDATE_DISABLED
    v.size = Vector2i(16, 16)
    v.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
    # One color and one depth target, always cleared before any new draw.
    v.msaa_3d = Viewport.MSAA_DISABLED if separate_world else Viewport.MSAA_2X
    if separate_world:
        v.world_3d = World3D.new()
    add_child(v)
    return v

func _camera(v: SubViewport) -> Camera3D:
    var c := Camera3D.new()
    c.near = .008
    c.far = 1600.0
    c.keep_aspect = Camera3D.KEEP_HEIGHT
    v.add_child(c)
    c.current = true
    return c

func _paper_mat(style: int) -> ShaderMaterial:
    var mat := ShaderMaterial.new()
    mat.shader = CYCLORAMA
    mat.set_shader_parameter("finish", style)
    return mat

func _setup_view() -> void:
    _scene_vp = _new_viewport(false)
    _scene_cam = _camera(_scene_vp)
    _studio_vp = _new_viewport(true)
    _studio_cam = _camera(_studio_vp)
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0,0,0,0)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("e2e9f5")
    env.ambient_light_energy = .49
    env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
    _studio_cam.environment = env
    _paper = MeshInstance3D.new()
    _paper.name="StudioPaper"
    var flat:=QuadMesh.new()
    flat.size=Vector2.ONE
    _paper.mesh=flat
    _paper.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var paper_paint:=ShaderMaterial.new()
    paper_paint.shader=OPAQUE_PAPER
    _paper.material_override=paper_paint
    _studio_cam.add_child(_paper)
    _stage = Node3D.new()
    _studio_vp.add_child(_stage)
    for i in 3:
        var l := DirectionalLight3D.new()
        l.shadow_enabled = false
        _studio_vp.add_child(l)
        _lights.append(l)
    _film=MeshInstance3D.new()
    var quad:=QuadMesh.new()
    quad.size=Vector2(2,2)
    _film.mesh=quad
    _film.extra_cull_margin=10.
    _film.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _film_mat=ShaderMaterial.new()
    _film_mat.shader=OPTICS
    _film_mat.render_priority=120
    _film.material_override=_film_mat
    _studio_cam.add_child(_film)
    _film.position=Vector3(0,0,-1.)
    _film.hide()
    _pencil = ShaderMaterial.new()
    _pencil.shader = PENCIL
    _clay = StandardMaterial3D.new()
    _clay.albedo_color = Color("dbd9d1")
    _clay.roughness = .86
    _clay.cull_mode = BaseMaterial3D.CULL_DISABLED
    _shell = CanvasLayer.new()
    _shell.layer = 70
    add_child(_shell)
    _shell.visible = false
    _layout = Control.new()
    _layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _shell.add_child(_layout)
    _layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _layout.theme = Theme.new()
    if ResourceLoader.exists(FONT_PATH):
        _layout.theme.default_font = load(FONT_PATH)
    _layout.theme.default_font_size = 15
    var surround := ColorRect.new()
    surround.color = Color("0b111a")
    surround.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _layout.add_child(surround)
    surround.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _grid = ColorRect.new()
    _grid.material = _paper_mat(5)
    _grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _layout.add_child(_grid)
    _display = TextureRect.new()
    _display.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _display.stretch_mode = TextureRect.STRETCH_SCALE
    _layout.add_child(_display)
    _guide=Control.new()
    _guide.mouse_filter=Control.MOUSE_FILTER_IGNORE
    _layout.add_child(_guide)
    _guide.draw.connect(_draw_guide)
    _hud = Control.new()
    _hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _layout.add_child(_hud)
    _hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _make_ui()
    _v12desk.build(self)
    get_viewport().size_changed.connect(_window_resized)

func _box(color: Color, radius: int, dx: int, dy: int) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = color
    s.set_corner_radius_all(radius)
    s.content_margin_left = dx
    s.content_margin_right = dx
    s.content_margin_top = dy
    s.content_margin_bottom = dy
    s.anti_aliasing = true
    return s

func _label(parent: Control, caption: String, px: int, color: Color = PALE) -> Label:
    var t := Label.new()
    t.text = caption
    t.add_theme_font_size_override("font_size", px)
    t.add_theme_color_override("font_color", color)
    t.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(t)
    return t

func _button(parent: Control, caption: String, fn: Callable, big: bool = false) -> Button:
    var b := Button.new()
    b.text = caption
    b.focus_mode = Control.FOCUS_NONE
    b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    b.add_theme_stylebox_override("normal", _accent if big else _plain)
    b.add_theme_stylebox_override("hover", _picked if big else _hot)
    b.add_theme_stylebox_override("pressed", _picked)
    b.add_theme_color_override("font_color", INK if big else PALE)
    b.add_theme_color_override("font_hover_color", INK if big else ACCENT)
    b.add_theme_color_override("font_pressed_color", INK)
    b.add_theme_font_size_override("font_size", 15)
    b.pressed.connect(fn)
    parent.add_child(b)
    return b

func _selected(b: Button, on: bool) -> void:
    b.add_theme_stylebox_override("normal", _picked if on else _plain)
    b.add_theme_color_override("font_color", INK if on else PALE)

func _card(parent: Control, pad: int = 8) -> PanelContainer:
    var p := PanelContainer.new()
    p.add_theme_stylebox_override("panel", preload("res://assets/interface/museum_skin.gd").skin(Color("141e2ff7"), pad, 9, true))
    parent.add_child(p)
    return p

func _row(p: Control, gap: int = 4) -> HBoxContainer:
    var box := HBoxContainer.new()
    box.add_theme_constant_override("separation", gap)
    p.add_child(box)
    return box

func _col(p: Control, gap: int = 4) -> VBoxContainer:
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", gap)
    p.add_child(box)
    return box

func _align(p: Control, preset: int, delta: Vector2) -> void:
    p.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
    p.position += delta

func _meter(parent: Control, lo: float, hi: float, step: float, v: float, index: int) -> void:
    _meter_text.append(_label(parent, "", 13, MUTED))
    var s := HSlider.new()
    s.min_value = lo
    s.max_value = hi
    s.step = step
    s.value = v
    s.focus_mode = Control.FOCUS_NONE
    s.custom_minimum_size = Vector2(208, 20)
    s.value_changed.connect(_change_meter.bind(index))
    parent.add_child(s)
    _sliders.append(s)

func _picker(parent: Control, title: String, choices: Array, fn: Callable) -> OptionButton:
    var menu := OptionButton.new()
    menu.focus_mode = Control.FOCUS_NONE
    menu.fit_to_longest_item = false
    menu.custom_minimum_size = Vector2(224, 37)
    menu.clip_text = true
    menu.add_theme_stylebox_override("normal", _hot)
    menu.add_theme_stylebox_override("hover", _hot)
    menu.add_theme_stylebox_override("pressed", _plain)
    menu.add_theme_color_override("font_color", ACCENT)
    menu.add_theme_color_override("font_hover_color", PALE)
    menu.add_theme_font_size_override("font_size", 14)
    menu.add_item(title)
    for i in choices.size():
        menu.add_item("%02d   %s" % [i+1, choices[i][0]])
    menu.get_popup().max_size = Vector2i(400, 528)
    menu.item_selected.connect(fn)
    parent.add_child(menu)
    return menu

func _load_lights(id: int) -> void:
    if _busy or id <= 0:
        return
    var data: Array = PORTFOLIO.LIGHTS[id-1]
    if _back == 0:
        _select_back(1)
    _photo_menu.select(0)
    _light_menu.select(id)
    _angle = data[1]
    _iso = data[2]
    _temperature = data[3]
    _fill = data[4]
    _edge = data[5]
    _key_rise = data[6]
    _sync_meters()
    _apply_camera()

func _load_preset(id: int) -> void:
    if _busy or id <= 0 or _is_item:
        return
    var data: Array = PORTFOLIO.PRESETS[id-1]
    _finish = 0
    _apply_materials()
    _ratio = data[2]
    _load_lights(data[4]+1)
    _select_back(data[3])
    _set_shot(data[1])
    _yaw = deg_to_rad(data[5])
    _pitch = deg_to_rad(clampf(data[6]+(_pose_number("portrait_pitch",0.) if _shot in [2,3,4,6] else 0.),-10.,66.))
    _zoom = data[7]
    _extra.y = data[8]
    _fov = data[9]
    _ortho = data[10]
    _offset_x = data[11]
    _sliders[1].set_value_no_signal(_fov)
    _photo_menu.select(id)
    _apply_camera()
    _toast("%02d   /   %s" % [id,data[0]],1.7)

const LOCAL_STUDIO_PATH := "user://personal_studio.cfg"

func _save_studio()->bool:
    if _busy or _is_item or not _opened:return false
    var cfg:=ConfigFile.new()
    var shot:=Vector3i(_shot,_ratio,_pixels)
    var light:=Vector3i(_back,_finish,1 if _ortho else 0)
    cfg.set_value("studio","format",shot)
    cfg.set_value("studio","background",light)
    cfg.set_value("studio","camera",Vector3(wrapf(_yaw,-PI,PI),_pitch,_zoom))
    cfg.set_value("studio","pan",_extra)
    cfg.set_value("studio","crop",_offset_x)
    var meters:=PackedFloat32Array()
    for slider in _sliders:meters.append(slider.value)
    cfg.set_value("studio","meters",meters)
    var ok:=cfg.save(LOCAL_STUDIO_PATH)==OK
    _toast("已保存我的构图" if ok else "没能保存构图")
    return ok

func _recall_studio()->bool:
    if _busy or _is_item or not _opened:return false
    var cfg:=ConfigFile.new()
    if cfg.load(LOCAL_STUDIO_PATH)!=OK:
        _toast("还没记下构图，按 Shift + F4 保存")
        return false
    var shot:Variant=cfg.get_value("studio","format",null)
    var light:Variant=cfg.get_value("studio","background",null)
    var cam:Variant=cfg.get_value("studio","camera",null)
    var pan:Variant=cfg.get_value("studio","pan",null)
    var crop:Variant=cfg.get_value("studio","crop",null)
    var meters:Variant=cfg.get_value("studio","meters",null)
    if not shot is Vector3i or not light is Vector3i or not cam is Vector3 or not cam.is_finite() or not pan is Vector3 or not pan.is_finite() or not crop is float or not is_finite(crop) or not meters is PackedFloat32Array or meters.size()!=_sliders.size():
        return false
    for v:float in meters:
        if not is_finite(v):return false
    _pixels=clampi(shot.z,0,PIXELS.size()-1)
    _ratio=clampi(shot.y,0,RATIOS.size()-1)
    _select_back(clampi(light.x,0,SETS.size()-1))
    _set_shot(shot.x)
    _finish=clampi(light.y,0,2) if _back>0 else 0
    _ortho=light.z==1
    _yaw=wrapf(cam.x,-PI,PI)
    _pitch=clampf(cam.y,deg_to_rad(-10.),deg_to_rad(66.))
    _zoom=clampf(cam.z,ORBIT_ZOOM_MIN,ORBIT_ZOOM_MAX)
    _extra=pan.clamp(Vector3(-.75,-1.,-.75),Vector3(.75,1.,.75))
    _offset_x=clampf(crop,-.48,.48)
    for i in _sliders.size():
        _sliders[i].value=meters[i]
    _photo_menu.select(0)
    _apply_materials()
    _window_resized()
    _apply_camera()
    _toast("已换回我的构图")
    return true

func _make_ui() -> void:
    _plain = _box(Color(0,0,0,0), 6, 10, 8)
    _picked = _box(ACCENT, 6, 10, 8)
    _accent = _box(ACCENT, 6, 16, 8)
    _hot = _box(Color("304859"), 6, 10, 8)
    _header = _card(_hud, 13)
    var heading := _col(_header, 2)
    _heading_label=_label(heading,"ISLA    /    81920      角色鉴赏",16)
    _info = _label(heading,"000°    /    透视    /    晨雾",13,MUTED)
    _align(_header,Control.PRESET_TOP_LEFT,Vector2(20,16))
    _exit_panel = _card(_hud)
    var nav := _row(_exit_panel)
    _support_btn=_button(nav,"U  道具",_toggle_support)
    _support_btn.tooltip_text="保留或隐藏摄影棚里的桌椅、木栏或低台。透明导出也遵从此开关。"
    _support_btn.hide()
    _guide_btn=_button(nav,"G  构图线",_toggle_grid)
    _button(nav,"H  隐藏",_toggle_hud)
    _button(nav,"Esc  返回展馆",close)
    _align(_exit_panel,Control.PRESET_TOP_RIGHT,Vector2(-20,16))
    _exit_panel.grow_horizontal=Control.GROW_DIRECTION_BEGIN
    _toolbar=_col(_hud,6)
    _toolbar.alignment=BoxContainer.ALIGNMENT_END
    _caption=_label(_toolbar,"",15,ACCENT)
    _caption.custom_minimum_size=Vector2(640,0)
    _caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    _caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    _caption.max_lines_visible=2
    _caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
    _caption.hide()
    _hint=_label(_toolbar,"左键环绕    右键平移    滚轮缩放    R 复位    B 背景    M 材质",14,MUTED)
    _hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    var deck:=_card(_toolbar,7)
    var line:=_row(deck,3)
    for i in SHOTS.size():
        _options.append(_button(line,"%d  %s"%[i+1,SHOTS[i]],_set_shot.bind(i)))
    _label(line,"   /   ",14,MUTED)
    _projection_btn=_button(line,"O  透视",_projection)
    _tool_btn=_button(line,"I  摄影设置",_toggle_settings)
    _save_btn=_button(line,"P  保存 PNG",_capture,true)
    _align(_toolbar,Control.PRESET_CENTER_BOTTOM,Vector2(0,-15))
    _toolbar.grow_horizontal=Control.GROW_DIRECTION_BOTH
    _toolbar.grow_vertical=Control.GROW_DIRECTION_BEGIN
    _tools=_card(_hud,14)
    _tools_scroll=ScrollContainer.new()
    _tools_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
    _tools_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
    _tools_scroll.custom_minimum_size.x=254
    _tools.add_child(_tools_scroll)
    var panel:=_col(_tools_scroll,8)
    panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    _label(panel,"STUDIO    /    摄影设置",15,ACCENT)
    var tabs:=_row(panel,4)
    for i in 3:
        var b:=_button(tabs,["镜头","光色","质感"][i],_set_tab.bind(i))
        b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
        _panel_tabs.append(b)
    for i in 3:
        var t:=_col(panel,6)
        t.custom_minimum_size=Vector2(238,0)
        _panels.append(t)
    var view:VBoxContainer=_panels[0]
    var light:VBoxContainer=_panels[1]
    var finish:VBoxContainer=_panels[2]
    _photo_menu=_picker(view,"精选镜头    /    %d"%PORTFOLIO.PRESETS.size(),PORTFOLIO.PRESETS,_load_preset)
    _wardrobe_btn=_button(view,"",_cycle_outfit)
    _wardrobe_btn.tooltip_text="原件不动，仅切换摄影棚中的静态造型"
    _wardrobe_btn.hide()
    _style_menu=_picker(view,"衣装册",[],_choose_style)
    _style_menu.hide()
    _face_menu=_picker(view,"此刻的神情",[],_choose_expression)
    _face_menu.hide()
    _background_btn=_button(view,"",_next_back)
    _frame_btn=_button(view,"",_next_ratio)
    _quality_btn=_button(view,"",_resolution)
    _material_btn=_button(finish,"",_material)
    _light_menu=_picker(light,"棚灯方案    /    %d"%PORTFOLIO.LIGHTS.size(),PORTFOLIO.LIGHTS,_load_lights)
    _meter(light,-180,180,5,_angle,0)
    _meter(view,15,55,1,_fov,1)
    _meter(light,.35,1.8,.05,_iso,2)
    _meter(light,-1.,1.,.05,_temperature,3)
    _meter(light,0.,1.20,.05,_fill,4)
    _meter(light,0.,1.60,.05,_edge,5)
    _meter(light,.05,2.5,.01,_key_rise,6)
    _meter(finish,-1.0,1.0,.05,_exposure,7)
    _meter(finish,0.,.85,.05,_vignette,8)
    _meter(view,0.,1.,.05,_blur,9)
    _meter(view,-.36,.36,.005,_plane,10)
    _meter(finish,0.,1.75,.05,_stroke,11)
    _meter(finish,0.,1.65,.05,_levels,12)
    _meter(finish,0.,1.80,.05,_highlight,13)
    _sliders[9].tooltip_text="焦点默认为当前镜头中心。透明和现场背景不叠加景深。"
    _sliders[10].tooltip_text="焦距前后微调。零位对焦当前特写的画面中心。"
    _sliders[11].tooltip_text="只改变摄影棚副本的线条，不会改动展厅原件。"
    _button(panel,"记下这一组参数  Shift + F4",_save_studio)
    _button(panel,"重用我的构图  F4",_recall_studio)
    _button(panel,"恢复默认参数",_reset_controls)
    _folder_btn=_button(panel,"打开照片文件夹",_show_folder)
    var capture_row:=_row(panel,6)
    _button(capture_row,"构图线",_toggle_grid)
    _button(capture_row,"保存 PNG",_capture,true)
    _align(_tools,Control.PRESET_CENTER_RIGHT,Vector2(-18,0))
    _tools.grow_horizontal=Control.GROW_DIRECTION_BEGIN
    _tools.grow_vertical=Control.GROW_DIRECTION_BOTH
    _tools.visible=false
    _notify=_label(_layout,"",15,PALE)
    _notify.add_theme_stylebox_override("normal",_box(Color("102230ef"),9,17,10))
    _notify.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    _notify.grow_horizontal=Control.GROW_DIRECTION_BOTH
    _align(_notify,Control.PRESET_CENTER_TOP,Vector2(0,86))
    _notify.visible=false

func _set_tab(i:int) -> void:
    if _busy:return
    _which_tab=clampi(i,0,2)
    for j in _panels.size():
        _panels[j].visible=j==_which_tab
        _selected(_panel_tabs[j],j==_which_tab)
    _tools.reset_size()
    var minimum:=_tools.get_combined_minimum_size()
    _tools.offset_right=-18.
    _tools.offset_left=-18.-minimum.x
    # Bound even the longest page to the space below the navigation strip.
    # Internal scrolling keeps the title and bottom actions reachable at 720p.
    _tools.anchor_top=0.;_tools.anchor_bottom=1.
    _tools.offset_top=89.;_tools.offset_bottom=-22.
    _tools_scroll.scroll_vertical=0

func _sync_meters() -> void:
    var values:=[_angle,_fov,_iso,_temperature,_fill,_edge,_key_rise,_exposure,_vignette,_blur,_plane,_stroke,_levels,_highlight]
    for i in _sliders.size():_sliders[i].set_value_no_signal(values[i])

func _draw_guide() -> void:
    var dims:=_guide.size
    for u in [1./3.,2./3.]:
        for k in [0,1]:
            var tint:=Color(1,1,1,.53) if k==1 else Color(.025,.05,.08,.43)
            _guide.draw_line(Vector2(dims.x*u+k,0),Vector2(dims.x*u+k,dims.y),tint,1.)
            _guide.draw_line(Vector2(0,dims.y*u+k),Vector2(dims.x,dims.y*u+k),tint,1.)

func _toggle_grid() -> void:
    _grid_on=not _grid_on
    _guide.visible=_grid_on and _show_tools
    _guide.queue_redraw()
    _selected(_guide_btn,_grid_on)

func _pose_number(key: String, fallback: float) -> float:
    var field: Variant = _pose_profile.get(key,fallback)
    if field is float or field is int:
        return float(field) if is_finite(float(field)) else fallback
    return fallback

func _pose_point(key: String, fallback: Vector3) -> Vector3:
    var field: Variant = _pose_profile.get(key,fallback)
    return field if field is Vector3 and field.is_finite() else fallback

func _pose_size(key: String, fallback: Vector2) -> Vector2:
    var field: Variant = _pose_profile.get(key,fallback)
    return field if field is Vector2 and field.is_finite() and field.x>.015 and field.y>.015 else fallback

func _local_mesh_bounds(target: Node3D, base_pos: Vector3, heading: float, unit_scale: float) -> AABB:
    var nodes: Array[Node] = [target]
    nodes.append_array(target.find_children("*","MeshInstance3D",true,false))
    if _is_item:nodes.append_array(target.find_children("*","MultiMeshInstance3D",true,false))
    var result:=AABB()
    var any:=false
    for node in nodes:
        if not node is GeometryInstance3D or not node.is_visible_in_tree():continue
        var transforms:Array[Transform3D]=[]
        var bounds:=AABB()
        if node is MeshInstance3D and node.mesh:
            transforms.append(node.global_transform)
            bounds=node.get_aabb()
        elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
            var mm:=node.multimesh as MultiMesh
            var count:=mm.instance_count if mm.visible_instance_count<0 else mm.visible_instance_count
            if count<=0:continue
            var authored:=mm.get_aabb()
            if not mm.has_meta("_lens_xforms") and authored.is_finite() and authored.has_surface():
                # A native aggregate avoids hundreds of GL buffer readbacks
                # per click. It is conservative in another camera frame.
                transforms.append(node.global_transform)
                bounds=authored
            else:
                for i in count:transforms.append(node.global_transform*_mm_transform(mm,i))
                bounds=mm.mesh.get_aabb()
        for t in transforms:
            for i in 8:
                var endpoint:=t*bounds.get_endpoint(i)
                var local:Vector3=(endpoint-base_pos).rotated(Vector3.UP,-heading)/unit_scale
                result=result.expand(local) if any else AABB(local,Vector3.ZERO)
                any=true
    return result

func _pose_shot(default_centre: Vector3) -> void:
    if not _seated:
        _centre = default_centre
        return
    var h_asset := _h/_pose_scale
    var center := _pose_bounds.get_center()
    if not _pose_bounds.has_volume():
        center = Vector3(0.,.52*h_asset,0.)
    var chosen := center
    var size := Vector2(_span,_min_width)*h_asset
    if _shot in [0,5] or _is_item:
        chosen = _pose_point("full",center)
        var d1 := _pose_bounds.position-chosen
        var d2 := _pose_bounds.end-chosen
        # Conservative radial bound fits an oblique angle too. Explicit
        # full_min sets the artistic floor, never clips the fitted geometry.
        var radial := Vector2(maxf(absf(d1.x),absf(d2.x)),maxf(absf(d1.z),absf(d2.z))).length()
        var required := Vector2(maxf(absf(d1.y),absf(d2.y))*2.18,radial*2.24)
        var minimum := _pose_size("full_min",Vector2(h_asset*1.19,h_asset*.80))
        size = minimum if _is_item else Vector2(maxf(required.x,minimum.x),maxf(required.y,minimum.y))
    elif _shot == 1:
        chosen = _pose_point("half",center+Vector3.UP*h_asset*.19)
        size = _pose_size("half_size",Vector2(.89,.74))
    elif _shot == 3:
        chosen = _pose_point("eyes",_pose_point("face",center+Vector3.UP*h_asset*.36)+Vector3(0,.012,-.03))
        size = _pose_size("eyes_size",Vector2(.117,.216))
        _pitch = deg_to_rad(clampf(_pose_number("portrait_pitch",0.),-10.,40.))
    else:
        chosen = _pose_point("face",center+Vector3.UP*h_asset*.34)
        size = _pose_size("face_size",Vector2(.398,.393))
        _pitch = deg_to_rad(clampf(_pose_number("portrait_pitch",0.),-10.,40.))
    _centre = chosen*_pose_scale/_h
    _span = size.x*_pose_scale/_h
    _min_width = size.y*_pose_scale/_h

func _set_shot(index: int) -> void:
    if _v12desk:_v12desk.hand_mode=false
    if _busy:
        return
    _photo_menu.select(0)
    _offset_x = 0.
    _shot = clampi(index, 0, SHOTS.size()-1)
    if _is_item and _shot in [1,2,3]: _shot=0
    _zoom = 1.0
    _extra = Vector3.ZERO
    _pitch = 0.0
    _yaw = 0.0
    # Heights relative to a 1.60 m sculpture. The fourth view pivots at the iris
    # plane rather than the centre of the head, so changing lenses preserves focus.
    var cy := .5
    var cz := 0.0
    _span = 1.34
    _min_width = .73
    match _shot:
        1:
            cy = .744
            _span = .705
            _min_width = .49
        2,4,6:
            cy = .903
            cz = -.022
            _span = .249
            _min_width = .247
            _yaw = (PI * .5 if _shot == 4 else (PI * .25 if _shot == 6 else 0.0))
        3:
            cy = 1.4235/1.60
            cz = -.089/1.60
            _span = .073
            _min_width = .135
        5:
            _yaw = PI
    _pose_shot(Vector3(0,cy,cz))
    # Look just over the front edge so low desks and rails never hide
    # the paper or resting palms when the user first opens a full shot.
    if is_instance_valid(_support) and _with_support and _shot in [0,1]:
        match _support.title:
            "写字桌椅":_pitch=deg_to_rad(15. if _shot==0 else 9.)
            "木栏":_pitch=deg_to_rad(7. if _shot==0 else 3.)
            _:_pitch=deg_to_rad(4. if _shot==0 else 2.)
    if _is_item:
        # Low plinth pieces, tickets and pressed flowers start face-on,
        # not edge-on. A standing object still starts at tabletop height.
        var dims:=_pose_bounds.size
        var start:=42. if dims.y<maxf(dims.x,dims.z)*.42 else 12.
        _pitch=deg_to_rad(_pose_number("item_pitch",start))
    if (_shot == 5 or _shot == 4 or _shot == 6) and _back == 0 and not _surfaces.is_empty():
        _select_back(1)
        _toast("已切至摄影棚，避免展厅装置遮挡镜头")
    _apply_camera()

func _current_view() -> SubViewport:
    return _scene_vp if _back == 0 else _studio_vp

func _current_camera() -> Camera3D:
    return _scene_cam if _back == 0 else _studio_cam

func _get_aspect() -> float:
    if _ratio > 0:
        return RATIOS[_ratio]
    var screen := get_viewport().get_visible_rect().size
    if _show_tools and not _is_item and is_instance_valid(_v12desk):screen=_v12desk.view_size(screen)
    return maxf(screen.x,1.0) / maxf(screen.y,1.0)

func _make_size(side: int) -> Vector2i:
    var aspect := _get_aspect()
    return Vector2i(side, maxi(1, roundi(side/aspect))) if aspect >= 1.0 else Vector2i(maxi(1,roundi(side*aspect)),side)

func _window_resized() -> void:
    if _opened and not _busy:
        _fit_preview()
        _apply_camera()

func _fit_preview() -> void:
    var screen:=get_viewport().get_visible_rect().size
    var origin:=Vector2.ZERO
    var available:=screen
    if _show_tools:
        var footer:=149. if _is_item and not _item_text.is_empty() else 104.
        origin=Vector2(14,97)
        available=screen-Vector2(28.,origin.y+footer)
        if _settings:available.x-=296.
        if not _is_item:
            origin=Vector2(18,89)
            available=_v12desk.view_size(screen)
    available.x=maxf(96.,available.x)
    available.y=maxf(96.,available.y)
    var aspect:=_get_aspect()
    var frame:=Vector2(minf(available.x,available.y*aspect),minf(available.y,available.x / aspect))
    _display.position=(origin+(available-frame)*.5).round()
    _display.size=frame.round()
    _grid.position=_display.position
    _grid.size=_display.size
    _grid.visible=_back==5
    _guide.position=_display.position
    _guide.size=_display.size
    _guide.visible=_grid_on and _show_tools
    _guide.queue_redraw()
    var scale_pixels:=get_viewport().get_screen_transform().get_scale().abs()
    var longest:=clampi(roundi(maxf(frame.x*scale_pixels.x,frame.y*scale_pixels.y)),320,2560)
    var v:=_current_view()
    v.size=_make_size(longest)
    (_paper.material_override as ShaderMaterial).set_shader_parameter("frame_aspect",aspect)
    if not _awaiting_fresh_frame:_display.texture=v.get_texture()

func _present_new_subject() -> void:
    if not _opened:return
    if DisplayServer.get_name()=="headless":
        _awaiting_fresh_frame=false
        _display.texture=_current_view().get_texture()
        return
    var ticket:=_frame_ticket
    _current_view().render_target_update_mode=SubViewport.UPDATE_ALWAYS
    await RenderingServer.frame_post_draw
    if not _opened or _frame_ticket!=ticket:return
    _awaiting_fresh_frame=false
    _display.texture=_current_view().get_texture()

func _select_back(index: int) -> void:
    if _busy:
        return
    _back = 0 if _surfaces.is_empty() else clampi(index,0,SETS.size()-1)
    if _back == 0 and not _surfaces.is_empty() and bool(_pose_profile.get("studio_only",false)):
        _back = 1
    if _back == 0 and _outfit != _initial_outfit and not is_instance_valid(_onsite) and not _surfaces.is_empty():
        _back = 1
        _toast("切换的服装仅在摄影棚显示")
    _scene_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
    _studio_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
    _onsite_mode(_back==0)
    if _back == 0:
        key_angle_changed.emit(_angle)
        _finish = 0
        _apply_materials()
    _studio_vp.transparent_bg = _back == 5
    _paper.visible = _back not in [0,5]
    (_paper.material_override as ShaderMaterial).set_shader_parameter("finish", _back)
    _fit_preview()
    _apply_camera()
    if _v12desk and _opened and not _is_item and _v12desk.mode==0:_v12desk.refresh()

func _next_back() -> void:
    _photo_menu.select(0)
    var index := (_back+1)%SETS.size()
    if index == 0 and bool(_pose_profile.get("studio_only",false)):
        index = 1
    _select_back(index)

func _next_ratio() -> void:
    if _busy:
        return
    _photo_menu.select(0)
    _ratio = (_ratio+1)%FRAMES.size()
    _window_resized()

func _projection() -> void:
    if _busy:
        return
    _photo_menu.select(0)
    _ortho = not _ortho
    _apply_camera()

func _resolution() -> void:
    if not _busy:
        _pixels = (_pixels+1)%PIXELS.size()
        _refresh()

func _material() -> void:
    if _busy or _surfaces.is_empty():
        return
    if _back == 0:
        _select_back(1)
        _toast("材质鉴赏使用摄影棚灯光")
    _photo_menu.select(0)
    _finish = (_finish + 1) % 3
    _apply_materials()
    _apply_camera()

func _apply_materials() -> void:
    if is_instance_valid(_support):_support.show_clay(_finish==1,_clay)
    for i in _surfaces.size():
        match _finish:
            1: _surfaces[i].material_override = _clay
            2: _surfaces[i].material_override = _pencil if _pencil_ready[i] else _source_mats[i]
            _: _surfaces[i].material_override = _source_mats[i]
        _surfaces[i].material_overlay = null if _finish==1 or (_finish==2 and _pencil_ready[i]) else _overlays[i]

func _change_meter(value:float,i:int) -> void:
    if _busy:return
    _photo_menu.select(0)
    if i in [0,2,3,4,5,6]:_light_menu.select(0)
    match i:
        0: _angle=value
        1: _fov=value
        2: _iso=value
        3: _temperature=value
        4: _fill=value
        5: _edge=value
        6: _key_rise=value
        7: _exposure=value
        8: _vignette=value
        9: _blur=value
        10:_plane=value
        11:_stroke=value
        12:_levels=value
        13:_highlight=value
    if i==0 and _back==0:key_angle_changed.emit(_angle)
    _apply_camera()

func _reset_controls() -> void:
    if _busy:return
    _load_lights(1)
    _fov=30.
    _exposure=0.
    _vignette=0.
    _blur=0.
    _plane=0.
    _stroke=1.
    _levels=1.
    _highlight=1.
    _sync_meters()
    _ratio=0
    _pixels=0
    _with_support=true
    _ortho=false
    _finish=0
    _apply_materials()
    _select_back(3 if _active_room==7 else 1)
    _set_shot(0)

func _lights_for_view() -> void:
    # Key, soft fill and edge light move as a rig around the subject.
    var powers := [.93,_fill,_edge]
    var offsets := [-32.0,53.0,153.0]
    var rise := [_key_rise,.17,.52]
    var key_color := Color("ffeddd").lerp(Color("bdd9ff"), maxf(0.0,-_temperature))
    key_color = key_color.lerp(Color("ffbf83"), maxf(0.0,_temperature))
    var colors := [key_color, Color("cadaff"), Color("fff0db")]
    for i in _lights.size():
        var a: float = _yaw + deg_to_rad(offsets[i]) + (deg_to_rad(_angle) if i==0 else 0.0)
        var light := _lights[i]
        var pos := _base + Vector3(sin(a),rise[i],-cos(a)).rotated(Vector3.UP,_heading)*_h
        light.look_at_from_position(pos, _base, Vector3.UP)
        light.light_color = colors[i]
        light.light_energy = powers[i] * _iso
    _studio_cam.environment.ambient_light_energy = .47*_iso
    for brush in _studio_inks.values():
        brush.set_shader_parameter("key_direction",_lights[0].global_basis.z.normalized())
        brush.set_shader_parameter("fill_direction",_lights[1].global_basis.z.normalized())
        brush.set_shader_parameter("edge_direction",_lights[2].global_basis.z.normalized())
        brush.set_shader_parameter("strength",_iso)
        brush.set_shader_parameter("warmth",_temperature)
        brush.set_shader_parameter("fill_strength",_fill)
        brush.set_shader_parameter("edge_strength",_edge)
        brush.set_shader_parameter("ink_weight",_stroke)
        brush.set_shader_parameter("tone_weight",_levels)
        brush.set_shader_parameter("gloss_weight",_highlight)
    if _finish == 2:
        _pencil.set_shader_parameter("key_direction",_lights[0].global_basis.z.normalized())
        _pencil.set_shader_parameter("strength",_iso)
        _pencil.set_shader_parameter("warmth",_temperature)
        _pencil.set_shader_parameter("fill_strength",_fill)
        _pencil.set_shader_parameter("edge_strength",_edge)

# Exact corner constraints, including vertical orbit, orthographic views and
# off-centre wallpaper crops. User-directed zoom and pan still permit cropping.
func _fit_geometry(point:Vector3,offset:Vector3,span:float) -> float:
    var axes:=Basis.looking_at(-offset,Vector3.UP)
    var tan_y:=tan(deg_to_rad(_fov)*.5)
    var aspect:=_get_aspect()
    var required:=span
    var safe:=.85 if _is_item else .94
    var geometry:=_frame_bounds()
    for i in range(8):
        var corner:=_base+(geometry.get_endpoint(i)*_pose_scale).rotated(Vector3.UP,_subject_heading)
        var p:=axes.transposed()*(corner-point)
        var ext:=0. if _ortho else 2.*p.z*tan_y*safe
        required=maxf(required,(2.*absf(p.y)+ext)/safe)
        required=maxf(required,(2.*p.x/aspect+ext)/maxf(.06,safe+2.*_offset_x))
        required=maxf(required,(-2.*p.x/aspect+ext)/maxf(.06,safe-2.*_offset_x))
    return required

# The working set in 07 has a real curved backdrop and walls. A live
# photograph may see the set, but a user-driven orbit must not put its
# camera behind that cloth. The isolated studio worlds need no such limit.
func _live_occluder(space:PhysicsDirectSpaceState3D,from:Vector3,to:Vector3,art_name:String)->Dictionary:
    var query:=PhysicsRayQueryParameters3D.create(from,to,1)
    var hit:=space.intersect_ray(query)
    if not hit.is_empty() and is_instance_valid(hit.get("collider")) and String(hit.collider.name)==art_name:
        # Shifted crops can begin outside the exhibit's narrow collider.
        # Do not ignore nearby objects, only the exhibit being photographed.
        query.exclude=[hit.rid]
        hit=space.intersect_ray(query)
    return hit

func _live_camera_position(point:Vector3,wanted:Vector3)->Vector3:
    var world:=get_world_3d()
    if world==null or not is_instance_valid(_initial_target):return wanted
    var delta:=wanted-point
    var distance:=delta.length()
    if distance<.0001:return wanted
    var unit:=delta/distance
    var space:=world.direct_space_state
    var art_name:="Base_"+String(_initial_target.name)
    var eye_local:=_centroid(_initial_target,"Eye_RubyIris")
    var probes:Array[Vector3]=[point]
    if eye_local.is_finite():probes.append(_initial_target.to_global(eye_local))
    var usable:=distance
    var end:=wanted+unit*LIVE_CAMERA_MARGIN
    for look in probes:
        var hit:=_live_occluder(space,look,end,art_name)
        if not hit.is_empty():
            usable=minf(usable,maxf(.0,(Vector3(hit.position)-point).dot(unit)-LIVE_CAMERA_MARGIN))
    var least:=minf(distance,maxf(.29,_h*.29))
    # The second ray catches a lamp behind or above the framing centre.
    # Recheck from the shortened camera for grazing corners. Should no
    # legal view remain, explicitly offer a clean isolated studio instead.
    for lap in 5:
        if usable<least:return Vector3.INF
        var candidate:=point+unit*usable
        var blocked:=false
        for look in probes:
            if not _live_occluder(space,look,candidate,art_name).is_empty():
                blocked=true
                break
        if not blocked:return candidate
        usable-=LIVE_CAMERA_MARGIN
    return Vector3.INF

func _apply_camera() -> void:
    if not _opened:return
    if is_instance_valid(_support):_support.visible=_with_support and _back!=0
    var cam:=_current_camera()
    var span:=maxf(_span,_min_width/_get_aspect())*_zoom*_h
    var pv:=cos(_pitch)
    var offset:=Vector3(sin(_yaw)*pv,sin(_pitch),-cos(_yaw)*pv).rotated(Vector3.UP,_heading)
    var right:=Vector3(-cos(_yaw),0.,-sin(_yaw)).rotated(Vector3.UP,_heading)
    var pivot:=_base+(_centre+_extra).rotated(Vector3.UP,_subject_heading)*_h
    var fit_full:bool=(_is_item or _shot in [0,5]) and (not _v12desk or not _v12desk.hand_mode) and _pose_bounds.has_surface() and _zoom>=.87 and absf(_extra.y)<=.035 and absf(_extra.x)<.003 and absf(_extra.z)<.003
    if _is_item and _pose_bounds.has_surface():
        # Photograph the face in view, not a sphere around a long tray.
        # Zoom and pan stay continuous, even when crossing the safety fit.
        var neutral:=_base+_centre.rotated(Vector3.UP,_subject_heading)*_h
        span=_fit_geometry(neutral,offset,span/_zoom)*_zoom
    elif fit_full:span=_fit_geometry(pivot,offset,span)
    var point:=pivot+right*(_offset_x*span*_get_aspect())
    var distance:=maxf(_h*(.50 if _is_item else .30),span/(2.*tan(deg_to_rad(_fov)*.5)))
    if _ortho:distance=maxf(_h*.86,distance)
    var pos:=point+offset*distance
    # A photograph can be low without swinging under the character.
    if not _is_item:pos.y=maxf(pos.y,_base.y+_h*(.12 if _v12desk and _v12desk.hand_mode else .48))
    if _back==0 and _active_room>0:
        pos=_live_camera_position(point,pos)
        if not pos.is_finite():
            _select_back(1)
            _toast("现场装置遮住镜头，已切至摄影棚")
            return
    # A 5 mm near plane wastes much of the depth precision of a desktop
    # compatibility buffer. Fit to the nearest corner in this camera's own
    # coordinates, so the painted iris and eyelid layers cannot z-fight.
    var near_z:=minf(.02,maxf(.0004,_h*.012))
    if _back!=0 and _pose_bounds.has_surface():
        var front:=(point-pos).normalized()
        var nearest:=INF
        var geometry:=_frame_bounds()
        for i in 8:
            var p:=_base+(geometry.get_endpoint(i)*_pose_scale).rotated(Vector3.UP,_subject_heading)
            nearest=minf(nearest,(p-pos).dot(front))
        if nearest>near_z:near_z=maxf(near_z,nearest*.58)
    var far_z:=1600. if _back==0 else maxf(6.,distance+_h*3.)
    cam.look_at_from_position(pos,point,Vector3.UP)
    if _ortho:cam.set_orthogonal(span,near_z,far_z)
    else:
        var vfov:=rad_to_deg(2.*atan(span/(2.*maxf(.0001,pos.distance_to(point)))))
        cam.set_perspective(clampf(vfov,1.1,110.0),near_z,far_z)
    if _back!=0:_lights_for_view()
    # Default colour always draws directly. An authored object, cutout or
    # portrait preview must not rely on an OpenGL screen/depth texture copy.
    # Film is an optional portrait effect only, not the base colour pass.
    var film_allowed:=not _is_item and _back!=0 and _back!=5
    var depth_ink:=_stroke if _finish==0 else 0.
    _film.visible=film_allowed and (_vignette>.001 or absf(_exposure)>.001 or _blur>.001)
    if _back!=0:
        # An opaque 3D plate is drawn after the clear, never a retained Canvas
        # layer. The plane follows the active camera and stays behind all art.
        var paper_distance:=minf(far_z*.955,maxf(near_z*1.12,distance+_h*2.20))
        var height:=cam.size if _ortho else 2.*paper_distance*tan(deg_to_rad(cam.fov)*.5)
        _paper.position=Vector3(cam.h_offset,cam.v_offset,-paper_distance)
        _paper.scale=Vector3(height*_get_aspect()*1.025,height*1.025,1.)
    if _film.visible:
        _film.position.z=-maxf(near_z*1.05,.08)
        _film_mat.set_shader_parameter("depth_ink",depth_ink)
        _film_mat.set_shader_parameter("ev",_exposure)
        _film_mat.set_shader_parameter("vignette",_vignette)
        _film_mat.set_shader_parameter("focus_distance",maxf(near_z*1.2,pos.distance_to(point)+_plane*_h))
        _film_mat.set_shader_parameter("subject_height",_h)
        _film_mat.set_shader_parameter("aperture",_blur)
    # Opening, toggling a material, and resizing may happen on the same
    # frame. As long as the texture is onscreen, its next draw must be fresh.
    _current_view().render_target_update_mode=SubViewport.UPDATE_ALWAYS
    _refresh()

func _refresh() -> void:
    var cam:=_current_camera()
    var projection:="正交" if _ortho else "透视"
    var lens:="正交" if _ortho else "%d mm  ·  %d°"%[roundi(12./tan(deg_to_rad(cam.fov)*.5)),roundi(cam.fov)]
    var model:="" if _is_item else "    /    "+_outfit_caption
    _info.text="%03d°    /    %s    /    %s%s"%[posmod(roundi(rad_to_deg(_yaw)),360),lens,SETS[_back],model]
    _support_btn.visible=is_instance_valid(_support) and _back!=0
    if _support_btn.visible:
        _support_btn.text="U  "+_support.title
        _selected(_support_btn,_with_support)
    _projection_btn.text="O  "+projection
    _projection_btn.tooltip_text="切换正交和透视；镜头毫米数按 24 mm 画高换算"
    _background_btn.text="B    背景    "+SETS[_back]+"   >"
    _material_btn.text="M    材质    "+["原色","白模","彩铅"][_finish]+"   >"
    _wardrobe_btn.text="K   造型   "+_outfit_caption+"  >"
    _frame_btn.text="C    画幅    "+FRAMES[_ratio]+"   >"
    var actual:=_make_size(PIXELS[_pixels])
    _quality_btn.text="Q    输出    %d × %d   >"%[actual.x,actual.y]
    var effects:=not _is_item and _back!=0 and _back!=5
    var surface_settings:=_back!=0 and _finish==0 and not _is_item
    var values:=[
        "主光方位    /    %+d°"%roundi(_angle),
        "透视视角上限    /    %d°"%roundi(_fov) if not _ortho else "正交投影    /    无透视变形",
        "棚灯强度    /    %.2f"%_iso,
        "色温偏移    /    %+.2f"%_temperature,
        "补光    /    %.2f"%_fill,
        "轮廓光    /    %.2f"%_edge,
        "主光俯角    /    %d°"%roundi(rad_to_deg(atan(_key_rise))),
        "曝光    /    %+.2f EV"%_exposure if effects else "曝光    /    仅限不透明棚景",
        "暗角    /    %d%%"%roundi(_vignette*100.) if effects else "暗角    /    仅限不透明棚景",
        "景深虚化    /    %d%%"%roundi(_blur*100.) if effects else "景深    /    仅限不透明棚景",
        "焦平面偏移    /    %+.1f cm"%(_plane*_h*100.) if _blur>.001 and effects else "焦平面偏移    /    先开启景深",
        "描边    /    %.2f"%_stroke if surface_settings else "描边    /    仅限原色角色",
        "明暗色阶    /    %.2f"%_levels if surface_settings else "明暗色阶    /    仅限原色角色",
        "发丝高光    /    %.2f"%_highlight if surface_settings else "发丝高光    /    仅限原色角色"]
    for i in _meter_text.size():
        _meter_text[i].text=values[i]
        _sliders[i].editable=_back!=0
    _sliders[1].editable=not _ortho
    for i in [7,8,9]:_sliders[i].editable=effects
    _sliders[10].editable=effects and _blur>.001
    for i in [11,12,13]:_sliders[i].editable=surface_settings
    for i in _options.size(): _selected(_options[i],i==_shot)
    _selected(_guide_btn,_grid_on)
    _selected(_tool_btn,_settings)

func _toggle_settings() -> void:
    if _busy:
        return
    if not _is_item and is_instance_valid(_v12desk):
        _v12desk.go(1 if _settings else 3)
        return
    _settings = not _settings
    _tools.visible = _settings
    _show_tools = true
    _hud.visible = true
    _set_tab(_which_tab)
    _window_resized()

func _toggle_hud() -> void:
    _show_tools = not _show_tools
    _hud.visible = _show_tools
    _notify.visible = false
    _window_resized()

func _toast(msg: String, seconds: float = 3.2) -> void:
    _notif_seq += 1
    var token := _notif_seq
    _notify.text = msg
    _notify.visible = true
    await get_tree().create_timer(seconds).timeout
    if token == _notif_seq:
        _notify.visible = false

func _save_dir() -> String:
    var pictures := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
    if not pictures.is_empty() and pictures.is_absolute_path():
        var folder := pictures.path_join("ISLA 81920")
        if DirAccess.make_dir_recursive_absolute(folder) == OK:
            return folder
    var fallback := ProjectSettings.globalize_path("user://Photos")
    if DirAccess.make_dir_recursive_absolute(fallback) == OK:
        return fallback
    return ""

func _show_folder() -> void:
    var folder := _last_saved.get_base_dir() if not _last_saved.is_empty() else _save_dir()
    if folder.is_empty() or OS.shell_show_in_file_manager(folder,false) != OK:
        _toast("照片目录：" + folder if not folder.is_empty() else "无法打开照片目录")

# Shared by the graphical capture path and the headless PNG round-trip
# check. This function only encodes an actual image with the requested size.
func _write_photo(img:Image, out:Vector2i, filepath:String) -> String:
    if img==null or img.is_empty() or img.get_size()!=out or not filepath.is_absolute_path():return ""
    if img.save_png(filepath)==OK:return filepath
    var alt:=ProjectSettings.globalize_path("user://Photos")
    if DirAccess.make_dir_recursive_absolute(alt)==OK:
        var second:=alt.path_join(filepath.get_file())
        if second!=filepath and img.save_png(second)==OK:return second
    return ""

func _capture() -> void:
    if _busy or not _opened:
        return
    if DisplayServer.get_name() == "headless":
        _toast("无图形输出，无法拍照")
        return
    var folder := _save_dir()
    if folder.is_empty():
        _toast("无法写入图片目录")
        return
    var v := _current_view()
    var out := _make_size(PIXELS[_pixels])
    var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T","_")
    var stem:="ISLA_%s_%d"%[stamp,Time.get_ticks_msec()]
    var filepath:=folder.path_join(stem+".png")
    var count:=1
    while FileAccess.file_exists(filepath):
        filepath=folder.path_join(stem+"_%d.png"%count)
        count+=1
    _busy = true
    _moving = 0
    _hud.mouse_filter = Control.MOUSE_FILTER_STOP
    _tools.visible = false
    _save_btn.disabled = true
    _toast("正在输出   %d × %d" % [out.x,out.y])
    # Only the picture viewport is ever read. The HUD, save notice, alpha
    # checkerboard, cursor, guide buttons and black sidebars live on other layers.
    var sample_count := v.msaa_3d
    if PIXELS[_pixels] > 2560 and v.msaa_3d!=Viewport.MSAA_DISABLED:
        v.msaa_3d = Viewport.MSAA_2X
    v.size = out
    v.render_target_update_mode = SubViewport.UPDATE_ONCE
    await get_tree().process_frame
    v.render_target_update_mode = SubViewport.UPDATE_ONCE
    await RenderingServer.frame_post_draw
    var img := v.get_texture().get_image()
    filepath=_write_photo(img,out,filepath)

    v.msaa_3d = sample_count
    _busy = false
    _save_btn.disabled = false
    _tools.visible = _settings
    _hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _window_resized()
    if not filepath.is_empty():
        _last_saved = filepath
        photo_saved.emit(filepath)
        _toast("已保存   %s    ·    I 打开摄影设置查看目录" % filepath.get_file(), 4.5)
    else:
        _toast("保存失败，请降低分辨率或检查磁盘权限")

func _input(ev: InputEvent) -> void:
    if not _opened:
        return
    if _busy:
        get_viewport().set_input_as_handled()
        return
    if ev is InputEventMouseButton and not ev.pressed and ev.button_index == _moving:
        _moving = 0
        get_viewport().set_input_as_handled()
        return
    if ev is InputEventMouseMotion and _moving != 0:
        if not Input.is_mouse_button_pressed(_moving):
            _moving = 0
            return
        _photo_menu.select(0)
        var delta: Vector2 = ev.relative
        if _moving == MOUSE_BUTTON_LEFT:
            _yaw = wrapf(_yaw - delta.x*.0065,-PI,PI)
            _pitch = clampf(_pitch+delta.y*.005,deg_to_rad(-10),deg_to_rad(66))
        else:
            var m := maxf(_span,_min_width/_get_aspect())*_zoom/maxf(_display.size.y,1.0)
            var axes := _current_camera().global_basis
            # Camera axes are in world space; convert panning into subject space.
            _extra += (axes.y*delta.y-axes.x*delta.x).rotated(Vector3.UP,-_subject_heading)*m
            _extra.x = clampf(_extra.x,-.34,.34)
            _extra.z = clampf(_extra.z,-.34,.34)
            _extra.y = clampf(_extra.y,-.48,.48) if _is_item else clampf(_extra.y,.42-_centre.y,1.07-_centre.y)
        _apply_camera()
        get_viewport().set_input_as_handled()
        return
    if not (ev is InputEventKey) or not ev.pressed or ev.echo:
        return
    if _photo_menu.get_popup().visible or _light_menu.get_popup().visible or _style_menu.get_popup().visible or _face_menu.get_popup().visible:
        return
    if ev.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
        _photo_menu.select(0)
    var k:int=ev.physical_keycode if ev.physical_keycode!=KEY_NONE else ev.keycode
    match k:
        KEY_BRACKETRIGHT: _load_preset((_photo_menu.selected % PORTFOLIO.PRESETS.size())+1)
        KEY_BRACKETLEFT: _load_preset(posmod(maxi(1,_photo_menu.selected) - 2, PORTFOLIO.PRESETS.size())+1)
        KEY_ESCAPE, KEY_TAB, KEY_E: close()
        KEY_H: _toggle_hud()
        KEY_G: _toggle_grid()
        KEY_U: _toggle_support()
        KEY_I: _toggle_settings()
        KEY_R: _set_shot(_shot)
        KEY_O: _projection()
        KEY_L:
            if _back==0:_select_back(1)
            _sliders[0].value=wrapf(_angle+30.,-180.,180.)
        KEY_B: _next_back()
        KEY_M: _material()
        KEY_K:
            if ev.shift_pressed and _style_menu.visible:
                _open_studio_picker(_style_menu)
            else:_cycle_outfit()
        KEY_F4:
            if ev.shift_pressed:_save_studio()
            else:_recall_studio()
        KEY_J:
            if _face_menu.visible:
                _open_studio_picker(_face_menu)
        KEY_P: _capture()
        KEY_C: _next_ratio()
        KEY_Q: _resolution()
        KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7: _set_shot(k-KEY_1)
        KEY_LEFT: _yaw -= PI/12.0; _apply_camera()
        KEY_RIGHT: _yaw += PI/12.0; _apply_camera()
        KEY_UP: _pitch = minf(deg_to_rad(66),_pitch+PI/36.0); _apply_camera()
        KEY_DOWN: _pitch = maxf(deg_to_rad(-10),_pitch-PI/36.0); _apply_camera()
        _: return
    get_viewport().set_input_as_handled()

func _unhandled_input(ev: InputEvent) -> void:
    if not _opened or _busy or not (ev is InputEventMouseButton) or not ev.pressed:
        return
    if not _display.get_global_rect().has_point(ev.position):return
    match ev.button_index:
        MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
            _moving = ev.button_index
        MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
            _photo_menu.select(0)
            _zoom = clampf(_zoom * (.887 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else 1.1274),ORBIT_ZOOM_MIN,ORBIT_ZOOM_MAX)
            _apply_camera()
        _: return
    get_viewport().set_input_as_handled()
