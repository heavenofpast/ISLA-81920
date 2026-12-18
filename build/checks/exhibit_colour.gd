extends SceneTree
## Colour and material round-trip for the real F/E inspection entry points.
## godot --headless --path godot --script "$PWD/qa/check_viewer_color.gd"
## Without --headless this also inspects the native viewport's RGBA output.
var gallery
var viewer
var checks:=0
var misses:=0
var entries:=["薄荷茶罐","一把白瓷壶","底片放大镜","红色印台","领口与领带"]

class Fixture:
    var parts:={}
    var look:={}
    func paint(html:String,vertex:=false) -> StandardMaterial3D:
        var m:=StandardMaterial3D.new()
        m.albedo_color=Color(html)
        m.cull_mode=BaseMaterial3D.CULL_DISABLED
        m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
        m.vertex_color_use_as_albedo=vertex
        return m
    func panel(mesh:ArrayMesh,centre:Vector3,w:float,h:float,m:Material,tint:=Color.TRANSPARENT) -> void:
        var a:=[]
        a.resize(Mesh.ARRAY_MAX)
        a[Mesh.ARRAY_VERTEX]=PackedVector3Array([
            centre+Vector3(-w,-h,0),centre+Vector3(w,-h,0),centre+Vector3(-w,h,0),centre+Vector3(w,h,0)])
        a[Mesh.ARRAY_NORMAL]=PackedVector3Array([Vector3.FORWARD,Vector3.FORWARD,Vector3.FORWARD,Vector3.FORWARD])
        a[Mesh.ARRAY_TEX_UV]=PackedVector2Array([Vector2(0,1),Vector2(1,1),Vector2.ZERO,Vector2(1,0)])
        a[Mesh.ARRAY_INDEX]=PackedInt32Array([0,2,1,1,2,3])
        if tint.a>.0:a[Mesh.ARRAY_COLOR]=PackedColorArray([tint,tint,tint,tint])
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
        mesh.surface_set_material(mesh.get_surface_count()-1,m)
    func mount(host:Node3D) -> Node3D:
        var group:=Node3D.new()
        group.name="IndependentColourFixture"
        host.add_child(group)
        group.global_position=Vector3(24.6,23.75,-41.8)
        group.set_meta("portrait_pitch",0.)
        var mixed:=MeshInstance3D.new()
        var mesh:=ArrayMesh.new()
        look.mesh=paint("a5202c")
        look.paper=paint("ffffff")
        var tex:=Image.create(8,8,false,Image.FORMAT_RGBA8)
        for y in 8:
            for x in 8:tex.set_pixel(x,y,Color("ffcb27") if x<4 else Color("214ee8"))
        look.paper.albedo_texture=ImageTexture.create_from_image(tex)
        look.paper.set_meta("_lens_image",tex)
        panel(mesh,Vector3(.63,.24,.0),.24,.24,look.mesh)
        panel(mesh,Vector3(0,.24,.0),.24,.24,look.mesh)
        panel(mesh,Vector3(-.63,.24,.0),.24,.24,null,Color(.035,.53,.19,1.))
        mixed.mesh=mesh
        mixed.set_surface_override_material(1,look.paper)
        parts.mixed=mixed
        group.add_child(mixed)
        var stacked:=MeshInstance3D.new()
        var over:=ArrayMesh.new()
        look.override=paint("793cef")
        look.overlay=paint("43002820")
        look.overlay.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
        panel(over,Vector3(.54,-.45,.025),.21,.18,look.mesh)
        panel(over,Vector3(0,-.45,.025),.21,.18,look.mesh)
        stacked.mesh=over
        stacked.set_surface_override_material(1,look.paper)
        stacked.material_override=look.override
        stacked.material_overlay=look.overlay
        parts.stacked=stacked
        group.add_child(stacked)
        var glass:=MeshInstance3D.new()
        var glass_mesh:=ArrayMesh.new()
        look.glass=paint("159ba36f")
        look.glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
        panel(glass_mesh,Vector3(-.59,-.46,0.),.20,.191,look.glass)
        glass.mesh=glass_mesh
        parts.glass=glass
        group.add_child(glass)
        var instanced:=MultiMeshInstance3D.new()
        var tile:=ArrayMesh.new()
        look.instance_pigment=paint("ffffff",true)
        panel(tile,Vector3(0,0,0),.083,.088,look.instance_pigment,Color.WHITE)
        panel(tile,Vector3(.20,0,0),.083,.088,look.mesh)
        var mm:=MultiMesh.new()
        mm.mesh=tile
        mm.transform_format=MultiMesh.TRANSFORM_3D
        mm.use_colors=true
        mm.instance_count=2
        var ts:=[Transform3D(Basis.IDENTITY,Vector3(.42,-.8,.043)),Transform3D(Basis.IDENTITY,Vector3(-.35,-.8,.043))]
        var cs:=[Color("36c238"),Color("df48aa")]
        for i in 2:
            mm.set_instance_transform(i,ts[i])
            mm.set_instance_color(i,cs[i])
        mm.set_meta("_lens_xforms",ts)
        mm.set_meta("_lens_colors",cs)
        instanced.multimesh=mm
        parts.batch=instanced
        group.add_child(instanced)
        return group

func _initialize() -> void:call_deferred("_run")
func ck(ok:bool,label:String) -> void:
    checks+=1
    if not ok:
        misses+=1
        printerr("VIEWER COLOR FAIL ",label)
func key(code:Key) -> InputEventKey:
    var e:=InputEventKey.new()
    e.keycode=code
    e.pressed=true
    return e
func _native_pixels() -> void:
    if DisplayServer.get_name()=="headless":
        print("VIEWER COLOR native_pixels=skipped --headless")
        return
    await RenderingServer.frame_post_draw
    await RenderingServer.frame_post_draw
    var image:Image=viewer._studio_vp.get_texture().get_image()
    ck(image!=null and not image.is_empty(),"native frame exists")
    if not image or image.is_empty():return
    var total:=0
    var vivid:=0
    var glass:=0
    for y in range(0,image.get_height(),5):
        for x in range(0,image.get_width(),5):
            var c:=image.get_pixel(x,y)
            if c.a>.85:
                total+=1
                if maxf(c.r,maxf(c.g,c.b))-minf(c.r,minf(c.g,c.b))>.31:vivid+=1
            elif c.a>.20:glass+=1
    ck(image.get_pixel(0,0).a<.02 and vivid>32 and glass>8,"native RGBA includes color, transparency, and opaque fill")
    print("VIEWER COLOR native opaque=",total," vivid=",vivid," semitransparent=",glass)

func _run() -> void:
    gallery=(load("res://main.tscn") as PackedScene).instantiate()
    root.add_child(gallery)
    await process_frame
    await process_frame
    viewer=gallery.viewer
    var fixture:=Fixture.new()
    var subject:=fixture.mount(gallery)
    gallery._load_room(4)
    gallery.near={"object":subject,"title":"Material QA","text":"","point":subject.global_position}
    gallery._unhandled_input(key(KEY_F))
    await process_frame
    ck(gallery.state=="note" and not viewer.is_open(),"F opens notes, never starts an orbit")
    gallery._unhandled_input(key(KEY_E))
    ck(gallery.state=="viewer" and viewer._finish==0 and not viewer._film.visible,"E begins on safe original colours")
    ck(viewer._surfaces.size()==4,"preserve each of four native draw nodes")
    if viewer._surfaces.size()!=4:
        quit(1)
        return
    var mixed:=viewer._surfaces[0] as MeshInstance3D
    var stacked:=viewer._surfaces[1] as MeshInstance3D
    var glass:=viewer._surfaces[2] as MeshInstance3D
    var batch:=viewer._surfaces[3] as MeshInstance3D
    ck(batch != null and batch.get_meta(&"authored_pigments_baked",false)
       and batch.mesh != null and batch.mesh.get_surface_count()==2,
       "supported MultiMesh batches freeze into two inspection surfaces")
    if not batch or not batch.mesh:quit(1);return
    var batch_mesh:Mesh=batch.mesh
    var colors:PackedColorArray=batch_mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
    ck(mixed.get_active_material(0)==fixture.look.mesh,"mesh slot colour stays intact")
    ck(mixed.get_active_material(1)==fixture.look.paper and mixed.get_active_material(1).albedo_texture==fixture.look.paper.albedo_texture,"slot override and texture")
    var fallback:=mixed.get_active_material(2) as BaseMaterial3D
    ck(fallback!=null and fallback.vertex_color_use_as_albedo and not fallback.vertex_color_is_srgb,"unassigned linear vertex colour visible")
    ck(stacked.get_active_material(0)==fixture.look.override and stacked.get_active_material(1)==fixture.look.override and stacked.material_overlay==fixture.look.overlay,"instance override and overlay precedence")
    ck(glass.get_active_material(0)==fixture.look.glass and is_equal_approx(glass.get_active_material(0).albedo_color.a,111./255.),"authored glass alpha")
    ck(colors.size()==8 and colors[0].g>colors[0].r+.4 and colors[4].r>colors[4].g+.4 and colors[4].b>colors[4].g+.25,"all surfaces and GPU instance colours retained")
    viewer._input(key(KEY_M))
    ck(viewer._finish==1 and mixed.material_override==viewer._clay and stacked.material_overlay==null,"white model deliberately overrides all slots")
    viewer._input(key(KEY_M))
    ck(viewer._finish==2 and mixed.get_active_material(1)==fixture.look.paper and batch.mesh==batch_mesh and stacked.material_overlay==fixture.look.overlay,"pencil does not erase nonvertex pigment")
    viewer._input(key(KEY_M))
    ck(viewer._finish==0 and mixed.get_active_material(2)==fallback and stacked.material_override==fixture.look.override and glass.get_active_material(0)==fixture.look.glass,"M returns exact original")
    viewer._change_meter(.61,9)
    ck(not viewer._film.visible,"inspection does not use screen/depth film")
    viewer._select_back(5)
    ck(viewer._studio_vp.transparent_bg and not viewer._paper.visible and not viewer._film.visible,"transparent handoff")
    ck(viewer._studio_vp.render_target_update_mode==SubViewport.UPDATE_ALWAYS and viewer._studio_vp.render_target_clear_mode==SubViewport.CLEAR_MODE_ALWAYS and viewer._display.texture==viewer._studio_vp.get_texture(),"freshly cleared active surface uses the current frame texture")
    await _native_pixels()
    viewer.close()
    ck(gallery.state=="walk" and not root.disable_3d and viewer._surfaces.is_empty() and viewer._studio_vp.render_target_update_mode==SubViewport.UPDATE_DISABLED,"close restores walking")
    for title in entries:
        var entry:={}
        for item in gallery.items:
            if item.title==title and item.has("object"):
                entry=item
                break
        ck(not entry.is_empty(),title+" exists")
        if entry.is_empty():continue
        gallery._load_room(entry.room)
        await process_frame
        gallery.near=entry
        gallery._unhandled_input(key(KEY_F))
        await process_frame
        if not viewer.is_open():
            ck(gallery.state in ["note","spot"],title+" opens its real inspection before E (got "+str(gallery.state)+")")
            gallery.near=entry
            gallery._unhandled_input(key(KEY_E))
        ck(viewer.is_open() and viewer._initial_target==entry.object and viewer._finish==0 and not viewer._film.visible and not viewer._studio_vp.transparent_bg,title+" returns to authored colours")
        viewer._input(key(KEY_M))
        ck(viewer._finish==1,title+" clay mode")
        viewer.close()
    gallery._load_room(1)
    gallery._enter_view()
    ck(viewer.is_open() and not viewer._is_item and viewer._finish==0 and not viewer._film.visible,"uniform also starts with a direct colour pass")
    ck(viewer._back==0,"in-hall appreciation defaults to actual surroundings")
    viewer._change_meter(.35,9)
    ck(not viewer._film.visible,"portrait film never composites stale studio data on top of shared in-hall world")
    viewer._select_back(1)
    viewer._change_meter(.35,9)
    ck(viewer._film.visible and viewer._studio_vp.msaa_3d==Viewport.MSAA_DISABLED,"in the actual studio, optional portrait film avoids MSAA feedback")
    viewer._reset_controls()
    ck(not viewer._film.visible and viewer._finish==0,"reset restores direct colour")
    viewer.close()
    gallery.sound.shutdown()
    gallery.queue_free()
    await process_frame
    var end:=Time.get_ticks_msec()+160
    while Time.get_ticks_msec()<end:
        OS.delay_msec(8)
        await process_frame
    print("VIEWER COLOR checks=",checks," failures=",misses)
    quit(1 if misses else 0)

