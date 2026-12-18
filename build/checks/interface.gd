extends SceneTree
var failures:Array[String]=[]
var dir:=OS.get_environment("ISLA_UI_PROOF")
var labels:Array=[]
var g
func _initialize():call_deferred("go")
func ck(ok:bool,subject:String)->void:
    print("UI ", "PASS " if ok else "FAIL ",subject)
    if not ok:failures.append(subject)
func frames(n:=3)->void:
    for i in n:await process_frame
func cname(c:Color)->String:return "#"+c.to_html(true)
func rect(r:Rect2)->Array:return [r.position.x,r.position.y,r.size.x,r.size.y]
func collect(n:Node,cut:Rect2)->void:
    if n is CanvasItem and not n.is_visible_in_tree():return
    if n is CanvasItem and n.modulate.a<.01:return
    if n is Control:
        var r:Rect2=n.get_global_rect()
        var o={"node":str(n.name),"rect":rect(r),"cut":rect(cut)}
        var sty:StyleBox
        if n is PanelContainer or n is Panel:sty=n.get_theme_stylebox("panel")
        elif n is Button:sty=n.get_theme_stylebox("normal")
        if sty is StyleBoxFlat:
            o["bg"]=cname(sty.bg_color);o["border"]=cname(sty.border_color);o["edge"]=sty.border_width_left;o["bottom_edge"]=sty.border_width_bottom;o["radius"]=sty.corner_radius_top_left
        elif n is ColorRect and n.material==null:o["bg"]=cname(n.color)
        if n is Button or n is Label:
            o["text"]=n.text;o["font"]=n.get_theme_font_size("font_size");o["ink"]=cname(n.get_theme_color("font_color"))
            o["align"]=int(n.horizontal_alignment) if n is Label else int(n.alignment)
            o["wrap"]=n is Label and n.autowrap_mode!=TextServer.AUTOWRAP_OFF
        if n is TextureRect and n.texture and not n.texture is ViewportTexture and n.texture.resource_path!="":o["img"]=n.texture.resource_path
        if n is HSlider:
            o["slider"]=(n.value-n.min_value)/max(1e-9,n.max_value-n.min_value)
        if not cut.intersects(r) and n.clip_contents:return
        if o.size()>3:labels.append(o)
        if n is ScrollContainer or n.clip_contents:cut=cut.intersection(r)
    for child in n.get_children():collect(child,cut)
func _ui_arrays(m:Mesh,part:int,src:MeshInstance3D)->Array:
    var ar:=m.surface_get_arrays(part)
    if not is_instance_valid(src) or not m is ArrayMesh or src.get_blend_shape_count()==0:return ar
    var active:Dictionary={}
    for i in src.get_blend_shape_count():
        var w:=src.get_blend_shape_value(i)
        if absf(w)>.00001:active[i]=w
    if active.is_empty():return ar
    var data:Array=(m as ArrayMesh).surface_get_blend_shape_arrays(part)
    var normalized:bool=(m as ArrayMesh).blend_shape_mode==Mesh.BLEND_SHAPE_MODE_NORMALIZED
    for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]:
        if ar[k]==null:continue
        var base:PackedVector3Array=ar[k]
        var out:PackedVector3Array=base.duplicate()
        for i:int in active:
            if i>=data.size() or data[i][k]==null:continue
            var step:PackedVector3Array=data[i][k]
            if step.size()!=out.size():continue
            var w:float=active[i]
            for j in out.size():out[j]+=(step[j]-base[j] if normalized else step[j])*w
        if k==Mesh.ARRAY_NORMAL:
            for j in out.size():out[j]=out[j].normalized()
        ar[k]=out
    return ar

func dump_screen(name:String,ui:Control,active=null)->void:
    labels.clear();var vp=ui.get_viewport_rect().size;collect(ui,Rect2(Vector2.ZERO,vp))
    var out={"size":[vp.x,vp.y],"command":name,"controls":labels}
    if active!=null:
        out["onsite"]=active._back==0;out["back_id"]=active._back
        var cam:Camera3D=active._current_camera()
        var t=cam.get_camera_transform()
        var matrix=[]
        for item in [t.basis.x,t.basis.y,t.basis.z,t.origin]:matrix.append([item.x,item.y,item.z])
        out["scene_rect"]=rect(active._display.get_global_rect())
        out["camera"]={"matrix":matrix,"fov":cam.fov,"size":cam.size,"ortho":cam.projection==Camera3D.PROJECTION_ORTHOGONAL}
        var stage=active._stage
        var f=FileAccess.open(dir+"/"+name+".tri",FileAccess.WRITE)
        var bcount:=0
        for n in stage.find_children("*","MeshInstance3D",true,false):
            var mi:=n as MeshInstance3D
            if not mi.mesh or not mi.is_visible_in_tree():continue
            for k in mi.mesh.get_surface_count():
                if mi.mesh.surface_get_primitive_type(k)!=Mesh.PRIMITIVE_TRIANGLES:continue
                var a=_ui_arrays(mi.mesh,k,mi)
                var pts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
                if pts.is_empty():continue
                var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
                if idx.is_empty():
                    idx.resize(pts.size())
                    for j in pts.size():idx[j]=j
                var nrm:PackedVector3Array=a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL]!=null else PackedVector3Array()
                if nrm.size()!=pts.size():nrm.resize(pts.size());nrm.fill(Vector3.UP)
                var vc:PackedColorArray=a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
                if vc.size()!=pts.size():
                    var mat=mi.get_active_material(k);var c=Color("#ae9e83")
                    if mat is StandardMaterial3D:c=mat.albedo_color
                    if mat is ShaderMaterial and mat.get_shader_parameter("albedo_color") is Color:c=mat.get_shader_parameter("albedo_color")
                    vc.resize(pts.size());vc.fill(c)
                var tf:Transform3D=mi.global_transform
                f.store_32(pts.size());f.store_32(idx.size())
                f.store_buffer((tf * pts).to_byte_array());var nm=Transform3D(tf.basis.inverse().transposed(),Vector3.ZERO)
                f.store_buffer((nm * nrm).to_byte_array());f.store_buffer(vc.to_byte_array());f.store_buffer(idx.to_byte_array())
                bcount+=1
        f.close();out["scene_primitives"]=bcount
    var ff=FileAccess.open(dir+"/"+name+".json",FileAccess.WRITE);ff.store_string(JSON.stringify(out));ff.close()
func press(p:Node,t:String)->bool:
    for b in p.find_children("*","Button",true,false):
        if b.text==t and b.is_visible_in_tree() and not b.disabled:
            b.pressed.emit();return true
    return false
func go()->void:
    if dir=="":push_error("Set ISLA_UI_PROOF");quit(2);return
    root.size=Vector2i(1440,900);root.content_scale_size=Vector2i(1440,900)
    var p=load("res://main.tscn");g=p.instantiate();root.add_child(g);current_scene=g
    await frames(4)
    g._set_directory(true);await frames(4)
    ck(g.hud.room_btn.size()==10,"十间展厅可达");dump_screen("01-map",g.hud.fog)
    ck(press(g.hud.nav_panel,"参观提示"),"帮助页按钮");await frames(3);dump_screen("02-help",g.hud.fog)
    ck(press(g.hud.nav_panel,"插画图录"),"图录页按钮");await frames(3)
    var guide=g.hud._v12guide
    var first=guide.album.texture
    ck(guide.arts.size()==8 and first!=null and press(g.hud.nav_panel,"下一幅") and guide.album.texture!=first,"原始比例8幅插画翻页")
    ck(press(g.hud.nav_panel,"音乐室"),"音乐室页面");await frames(3)
    guide.music_chips[3].pressed.emit();await frames(2)
    ck(guide.playback.stream!=null and guide.chosen_music==3 and g.sound.muted,"真实音轨试听隔离展厅混音");dump_screen("03-music",g.hud.fog)
    ck(press(g.hud.nav_panel,"继续参观  Esc"),"退出导览")
    ck(guide.playback.stream==null and g.sound.muted==g.muted,"离开后停止试听并恢复现场音量")
    g._load_room(1);g._set_recipe(6);g._enter_view(g.model);await frames(7)
    var v=g.viewer;var desk=v._v12desk
    ck(v._back==0,"从大厅鉴赏默认使用实际展馆世界")
    ck(g.state=="viewer" and desk.side.is_visible_in_tree(),"展馆入口打开人物右栏")
    ck(v._display.get_global_rect().end.x < desk.side.get_global_rect().position.x+1,"鉴赏不挡住模型")
    ck(v._v12_samples.size()==3,"三套新造型从有效资源清单读入")
    for r in v._v12_samples:
        var title=str(r.title).replace(" · ","\n")
        ck(press(desk.contents,title) and v._outfit_caption==r.title and v._is_v12_study(v._outfit),"切换完整雕塑 "+str(r.title))
        await frames(2)
    ck(press(desk.contents,"终端制服\n掌心"),"选择掌心小样")
    if v._back!=0:v._select_back(0)
    await frames(3)
    ck(v._back==0 and is_instance_valid(v._onsite) and v._onsite.is_visible_in_tree() and not v._initial_target.visible,"中央展台只显示一尊掌心雕塑")
    v._notify.hide()
    dump_screen("04-portrait",v._layout,v)
    ck(press(desk.contents,"净色") and v._back==8 and not v._onsite_shown and v._initial_target.visible,"一键净色，原现场还原")
    await frames(2);v._notify.hide()
    dump_screen("09-neutral",v._layout,v)
    var key:=InputEventKey.new();key.pressed=true;key.physical_keycode=KEY_B;key.keycode=KEY_B
    v._input(key)
    ck(v._back==0 and v._onsite_shown,"B键可从净色回到真实展台")
    ck(press(desk.contents,"净色") and press(desk.contents,"展厅现场") and v._back==0 and v._onsite_shown,"现场与净色按钮双向切换")
    ck(press(desk.contents,"看面部") and v._shot==2,"面部镜头")
    var old:Vector3=v._centre
    ck(press(desk.contents,"看手部") and v._centre.distance_to(old)>.04 and desk.hand_parts.size()==2,"从当前几何找到手部镜头")
    ck(press(desk.contents,"净色") and press(desk.contents,"只看右手"),"实际单侧手部镜头")
    var right:Vector3=v._centre
    ck(press(desk.contents,"只看左手") and v._centre.distance_to(right)>.10,"左右手不重复")
    v._notify.hide();await frames(2);dump_screen("11-hand",v._layout,v)
    ck(press(desk.contents,"还原展品") and v._shot==0 and v._outfit==v._initial_outfit,"恢复展品与原机位")
    ck(v._initial_target.visible and not is_instance_valid(v._onsite),"还原后原雕塑恢复，无残留替身")
    v._notify.hide()
    if v._v12out.size()==8:
        ck(press(desk.contents,"温柔") or (press(desk.contents,"用终端制服试神情") and press(desk.contents,"温柔")),"从原展品打开可调神情")
        await frames(3)
        ck(v._v12_live_expression(v._frozen) and v._v12express.size()==12,"12个已存在的表情混合形状")
        ck(press(desk.contents,"微笑") and v._v12_face_id=="smile","应用当前模型上的自然微笑")
        ck(press(desk.contents,"安静") and press(desk.contents,"净色"),"新衣可在净色设定中读全套神情")
        v._set_shot(1);await frames(3);v._notify.hide()
        dump_screen("10-wardrobe",v._layout,v);v._set_shot(0)
    else:
        if v._face_names.is_empty():ck(press(desk.contents,"换上工作制服试表情"),"切换真实表情模型")
        await frames(5)
        ck(v._face_names.size()==12,"12个已存在的表情混合形状")
        ck(press(desk.contents,"温柔地笑"),"应用当前模型上的温柔微笑")
    ck(press(desk.nav,"摄影工坊"),"摄影页入口");v._select_back(1);await frames(3)
    v._notify.hide()
    ck(v._tools.get_global_rect().position.y>desk.nav.get_global_rect().end.y,"摄影侧栏不压住顶栏")
    ck(v._tools.is_visible_in_tree() and v._which_tab==0 and v._photo_menu.item_count>9,"摄影页连接实际预设");dump_screen("05-studio",v._layout,v)
    ck(press(desk.nav,"光影材质"),"光影页入口");await frames(3)
    ck(v._tools.is_visible_in_tree() and v._which_tab==1,"实际灯光参数页");dump_screen("06-light",v._layout)
    v.close();await frames(2)
    var item=null
    for k in g.items:
        if k.get("object") is Node3D and is_instance_valid(k.object) and k.object.is_inside_tree():
            item=k;break
    if item!=null:
        g._set_state("viewer");v.open_object(item.object,str(item.get("artifact_title",item.title)),str(item.get("artifact_note",item.text)));await frames(4)
        ck(not desk.side.is_visible_in_tree() and v._is_item and v._surfaces.size()>0,"物品保留中景与原材质")
        dump_screen("07-item",v._layout,v);v.close()
    else:ck(false,"未找到实物")
    g._open_memory(1);await frames(4)
    ck(g.state=="archive" and g.memories.is_open(),"故事页保持独立图文阅读")
    var reader=g.memories._reader
    if reader!=null and reader.get("_wall")!=null:dump_screen("08-story",reader._wall)
    g.memories.close();g._load_room(9);await frames(4)
    ck(g.hud.where.modulate.a<.01 and not g.hud.nav_panel.visible,"终展厅没有常驻顶栏或名牌")
    print("UI_EVIDENCE ",JSON.stringify(failures));quit(0 if failures.is_empty() else 1)
