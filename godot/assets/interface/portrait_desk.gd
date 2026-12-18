extends RefCounted
const S=preload("res://assets/interface/museum_skin.gd")
var v
var nav:PanelContainer
var tabs:Array[Button]=[]
var side:PanelContainer
var contents:VBoxContainer
var mode:=0
var all_styles:=false
var cross_looks:=false
var sample_switch:=false
var hand_bounds:=AABB()
var hand_parts:Array[AABB]=[]
var hand_angles:Array[Vector3]=[]
var hand_mode:=false
var hand_catalog:Dictionary={}

var face_index:=0
var items:=false
const WIDTH:=416
func build(owner_node)->void:
    v=owner_node
    var uri:="res://assets/character/v12_hand_framing.json"
    if FileAccess.file_exists(uri):
        var catalog:Variant=JSON.parse_string(FileAccess.get_file_as_string(uri))
        if catalog is Dictionary:hand_catalog=catalog.get("models",{})
    nav=S.panel(v._hud,9);nav.name="MuseumSectionsV12"
    S.anchors(nav,0,0,1,0,18,12,-18,76)
    var h=S.box(nav,false,8);S.brand(h)
    var spacer:=Control.new();spacer.custom_minimum_size.x=11;h.add_child(spacer)
    for id in 7:
        tabs.append(S.button(h,["展馆导览","人物鉴赏","光影材质","摄影工坊","插画图录","故事长廊","音乐室"][id],go.bind(id),false,36))
    S.button(h,"返回展馆",v.close,false,36)
    side=S.panel(v._hud,18);side.name="PortraitInspectorV12"
    S.anchors(side,1,0,1,1,-WIDTH-18,89,-18,-22)
    var holder=S.box(side,true,9)
    S.caption(holder,"PORTRAIT     /     01",13,S.GOLD)
    S.caption(holder,"人物鉴赏",29);S.rule(holder)
    var sc:=ScrollContainer.new();sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;sc.size_flags_vertical=Control.SIZE_EXPAND_FILL;holder.add_child(sc)
    contents=S.box(sc,true,9);contents.size_flags_horizontal=Control.SIZE_EXPAND_FILL
func go(id:int)->void:
    if not v._opened or v._busy:return
    if id in [1,2,3]:
        mode=id-1;v._settings=mode!=0
        if mode==1:v._set_tab(1)
        if mode==2:v._set_tab(0)
        v._show_tools=true;v._hud.show();sync();v._window_resized()
        return
    var g=v.get_parent()
    if not g or not g.has_method("_set_directory"):return
    v.close()
    if id==5:g._open_memory(1)
    else:
        g._set_directory(true)
        if g.hud.has_method("v12_page"):g.hud.v12_page({0:0,4:2,6:3}.get(id,0))
func sync()->void:
    if not is_instance_valid(side):return
    items=v._is_item;nav.visible=not items;side.visible=not items and mode==0
    v._header.visible=items;v._exit_panel.visible=items;v._toolbar.visible=items
    v._tools.visible=v._settings
    if not items and mode!=0:
        v._tools.anchor_left=1.;v._tools.anchor_right=1.;v._tools.anchor_top=0.;v._tools.anchor_bottom=1.;v._tools.offset_top=89.;v._tools.offset_bottom=-22.
    for i in tabs.size():
        var b:=tabs[i]
        var selected:=i==mode+1
        var st=S.skin(Color.TRANSPARENT,6,0)
        if selected:st.border_width_bottom=2;st.border_color=S.GOLD
        b.add_theme_stylebox_override("normal",st)
        b.add_theme_color_override("font_color",S.GOLD if selected else S.IVORY)
    if not items and mode==0:refresh()
func fresh()->void:
    mode=0;all_styles=false;cross_looks=false;face_index=0;sync()
func track(t:Node3D)->void:
    hand_bounds=AABB();hand_parts.clear();hand_angles.clear();hand_mode=false
    if not is_instance_valid(t):return
    var from_world:=t.global_transform.affine_inverse()
    var known:Dictionary=hand_catalog.get(t.scene_file_path,{})
    for r:Dictionary in known.get("hands",[]):
        var skin:=t.find_child(str(r.mesh),true,false) as MeshInstance3D
        if not skin or not skin.mesh:continue
        var lo:=Vector3(r.low[0],r.low[1],r.low[2]);var hi:=Vector3(r.high[0],r.high[1],r.high[2])
        var accepted:=AABB(lo,hi-lo).grow(.0008)
        var idx:=0;var part:=AABB()
        for surface in skin.mesh.get_surface_count():
            var pts:PackedVector3Array=skin.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
            for raw:Vector3 in pts:
                if accepted.has_point(raw):
                    if idx==0:part=AABB(raw,Vector3.ZERO)
                    else:part=part.expand(raw)
                    idx+=1
        if idx<30:continue
        part=(from_world*skin.global_transform)*part
        if not part.has_volume():continue
        if hand_parts.is_empty():hand_bounds=part
        else:hand_bounds=hand_bounds.merge(part)
        hand_parts.append(part)
        var angle:Array=r.get("view",[.28,.4,-.87])
        hand_angles.append(((from_world*skin.global_transform).basis*Vector3(angle[0],angle[1],angle[2])).normalized())
    if not hand_parts.is_empty():
        face_index=0;return
    var has:=false
    for n in t.find_children("*","MeshInstance3D",true,false):
        var m:=n as MeshInstance3D
        var key=String(m.name).to_lower()
        if not m.mesh or not m.visible:continue
        if not (key.begins_with("skin_") and (key.contains("palm") or key.contains("hand") or key.contains("herbgrip") or key.contains("herbstabilizer")) or key.contains("writingpenbody")):continue
        var a:AABB=(from_world*m.global_transform)*m.get_aabb()
        # Parts such as 'TeaSeatedHands' may include the whole sleeve-to-palm
        # chain. Frame the hands rather than a sharp crop across the knuckles.
        if has:hand_bounds=hand_bounds.merge(a)
        else:hand_bounds=a;has=true
    face_index=0
func hand(which:=-1)->void:
    var framing:AABB=hand_parts[which] if which>=0 and which<hand_parts.size() else hand_bounds
    if not framing.has_volume():return
    hand_mode=true
    var c:=framing.get_center()
    v._photo_menu.select(0);v._offset_x=0.;v._extra=Vector3.ZERO;v._zoom=1.;v._pitch=deg_to_rad(13.);v._yaw=deg_to_rad(18.)
    if which>=0 and which<hand_angles.size():
        var view:Vector3=hand_angles[which].rotated(Vector3.UP,v._subject_heading-v._heading)
        v._pitch=clampf(asin(clampf(view.y,-1.,1.)),deg_to_rad(-10.),deg_to_rad(70.))
        v._yaw=atan2(view.x,-view.z)
    v._centre=c*v._pose_scale/v._h
    v._span=maxf(.17,framing.size.y*1.45)*v._pose_scale/v._h
    v._min_width=maxf(.17,maxf(framing.size.x,framing.size.z)*1.38)*v._pose_scale/v._h
    v._apply_camera();refresh()
func label(text:String)->void:
    S.caption(contents,text,17,S.GOLD)
func switch_to(i:int)->void:
    v._choose_outfit(i)
    refresh()
func expression(i:int)->void:
    v._choose_expression(i);v._face_menu.select(i);face_index=i;refresh()
func try_face(index:int,id:String)->void:
    v._choose_outfit(index)
    v._v12_expression(id)

func reset()->void:
    v._choose_outfit(v._initial_outfit)
    if v._v12express.is_empty() and v._face_names.size()>0:v._choose_expression(0);v._face_menu.select(0)
    v._set_shot(0);face_index=0;refresh()
func view_size(screen:Vector2)->Vector2:
    if v._is_item:return screen-Vector2(28,246 if not v._item_text.is_empty() else 201)
    return screen-Vector2((WIDTH+54) if mode==0 else 339,108)
func refresh()->void:
    if not is_instance_valid(contents) or v._is_item:return
    for n in contents.get_children():contents.remove_child(n);n.queue_free()
    if not v._v12_samples.is_empty():
        label("本次展品");var sg=S.grid(contents,3)
        for i in v._v12_samples.size():
            var sample:Dictionary=v._v12_samples[i]
            var sid:int=v.OUTFITS.size()+v._style_bank.styles.size()+v._style_bank.poses.size()+i
            var chip=S.button(sg,str(sample.title).replace(" · ","\n"),switch_to.bind(sid),v._outfit==sid,44)
            chip.tooltip_text=str(sample.get("expression",""))+"  /  "+str(sample.get("pose",""))
        S.rule(contents)
    var hr=S.box(contents,false,8);S.caption(hr,"衣装",17,S.GOLD)
    var space:=Control.new();space.size_flags_horizontal=Control.SIZE_EXPAND_FILL;hr.add_child(space)
    if v._v12out.is_empty() and v._style_keys.size()>8:S.button(hr,"收起" if all_styles else "全部衣装",func():all_styles=not all_styles;refresh(),false,26)
    if not v._v12out.is_empty():
        var garments=S.grid(contents,4)
        for i in v._v12out.size():
            var row:Dictionary=v._v12out[i]
            S.button(garments,str(row.title),switch_to.bind(v._v12_new_index("outfit",i)),str(row.id)==v._v12_look_family,30)
    elif v._style_keys.size()>0:
        var g=S.grid(contents,3)
        for j in (v._style_keys.size() if all_styles else mini(8,v._style_keys.size())):
            var id:int=v._style_keys[j]
            var raw:String=v._outfit_info(id)[0]
            var title:=raw.split(" · ")[-1]
            var chip=S.button(g,title,switch_to.bind(id),id==v._outfit,32)
            chip.tooltip_text=raw;chip.clip_text=true
    else:S.caption(contents,v._outfit_caption,15)
    label("神情")
    if v._v12_live_expression(v._frozen) and v._v12express.size():
        var expressions=S.grid(contents,4)
        for row in v._v12express:
            var id=str(row.id)
            S.button(expressions,str(row.title),v._v12_expression.bind(id),v._v12_face_id==id or (v._v12_face_id.is_empty() and str(row.get("morph","?")).is_empty()),28)
    elif not v._v12out.is_empty() and not v._v12express.is_empty():
        var garment:=0
        for i in v._v12out.size():
            if v._v12out[i].id==v._v12_look_family:garment=i;break
        var idx:int=v._v12_new_index("outfit",garment)
        if v._is_v12_study(v._outfit):
            var study:Dictionary=v._v12_record(v._outfit)
            S.caption(contents,str(study.get("expression","")),16)
        elif v._outfit!=v._initial_outfit or v._v12_look_family.is_empty():
            S.caption(contents,"这件展品保留原有神情。",14,S.QUIET)
        if v._outfit==v._initial_outfit and not v._v12_look_family.is_empty():
            S.caption(contents,"选一种神情，会切换到可调表情的"+str(v._v12out[garment].title)+"。",13,S.QUIET)
            var faces=S.grid(contents,4)
            for row:Dictionary in v._v12express:
                S.button(faces,str(row.title),try_face.bind(idx,str(row.id)),false,28)
        else:S.button(contents,"用"+str(v._v12out[garment].title)+"试神情",switch_to.bind(idx),false,30)
    elif v._face_names.size():
        var f=S.grid(contents,3)
        for i in v._face_names.size():
            S.button(f,v.EXPRESSION_LABELS[v.STILL_POSE.EXPRESSIONS.find(v._face_names[i])],expression.bind(i+1),face_index==i+1,30)
    elif v._is_v12_study(v._outfit):
        var sample:Dictionary=v._v12_samples[v._outfit-v.OUTFITS.size()-v._style_bank.styles.size()-v._style_bank.poses.size()]
        S.caption(contents,str(sample.get("expression","")),16)
    elif ResourceLoader.exists("res://assets/character/isla_living.glb"):
        S.caption(contents,"这件展品保留原有神情。",14,S.QUIET)
        S.button(contents,"换上工作制服试表情",switch_to.bind(v.OUTFITS.size()-1),false,32)
    var pose_header=S.box(contents,false,8);S.caption(pose_header,"展品姿态",17,S.GOLD)
    if not v._v12pose.is_empty():
        var spread:=Control.new();spread.size_flags_horizontal=Control.SIZE_EXPAND_FILL;pose_header.add_child(spread)
        S.button(pose_header,"当前衣装" if cross_looks else "其他衣装的姿态",func():cross_looks=not cross_looks;refresh(),false,26)
        var poses=S.grid(contents,3);var count:=0
        for i in v._v12pose.size():
            var row:Dictionary=v._v12pose[i]
            var compatible:bool=row.get("compatible",[]).has(v._v12_look_family)
            if not compatible and not cross_looks:continue
            var title:String=str(row.title)
            if not compatible:
                for outfit in v._v12out:
                    if outfit.id in row.get("compatible",[]):title+=" · "+str(outfit.title);break
            var b=S.button(poses,title,switch_to.bind(v._v12_new_index("pose",i)),v._outfit==v._v12_new_index("pose",i),29);b.tooltip_text=title;b.clip_text=true
            count+=1
        if count==0:S.caption(contents,"这件衣装沿用原姿态。",14,S.QUIET)
    var p=S.grid(contents,3)
    for j in (0 if not v._v12pose.is_empty() else v._style_bank.poses.size()):
        var id:int=v.OUTFITS.size()+v._style_bank.styles.size()+j
        var title:String=v._style_bank.poses[j].title
        var b=S.button(p,title,switch_to.bind(id),id==v._outfit,32);b.clip_text=true;b.tooltip_text=title
    S.rule(contents);label("近看细节")
    var h=S.box(contents,false,6);S.button(h,"看面部",v._set_shot.bind(2));if hand_bounds.has_volume():S.button(h,"看手部",hand)
    S.button(h,"看全身",v._set_shot.bind(0))
    if hand_mode and hand_parts.size()==2:
        var hh=S.box(contents,false,6)
        var right:=0 if hand_parts[0].get_center().x>=hand_parts[1].get_center().x else 1
        S.button(hh,"双手",hand);S.button(hh,"只看左手",hand.bind(1-right));S.button(hh,"只看右手",hand.bind(right))

    label("取景背景")
    var backs=S.box(contents,false,6)
    if v._catalog and v._active_room>0 and (v._outfit==v._initial_outfit or is_instance_valid(v._onsite)):
        S.button(backs,"展厅现场",v._select_back.bind(0),v._back==0,30)
    S.button(backs,"净色",v._select_back.bind(8),v._back==8,30)
    S.button(backs,"调光",go.bind(2),false,30)
    var bottom=S.box(contents,false,6);S.button(bottom,"还原展品",reset);S.button(bottom,"收起界面 · H",v._toggle_hud)
