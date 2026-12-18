extends SceneTree
const INK=preload("res://assets/interface/spatial_sign.gd")
var fails:Array[String]=[]
func ck(t:bool,s:String)->void:if not t:fails.append(s)
func vec(p:Vector3)->Array:return [p.x,p.y,p.z]
func _initialize()->void:call_deferred("go")
func go()->void:
    var dest:=OS.get_cmdline_user_args()[0];var g=load("res://main.tscn").instantiate()
    root.add_child(g);await process_frame;await process_frame
    var records:Array=[];var targets:Array=[];var labels:Array[Node]=g.find_children("*","Label3D",true,false);var hits={}
    var visits={"第一终端服务部":[2,"counter",3.20,.06],"摩天轮站台":[8,"platform",3.50,-.05],"10  纸上艾拉":[10,"paper-gate",3.0,-.1],"内侧看展  ·  海边直行":[6,"memory-door",5.4,.22]}
    for lab:Label3D in labels:
        var key=lab.text
        if not lab.has_meta("guide_readable_width"):continue
        var sz=0.
        for line in lab.text.split("\n"):
            sz=maxf(sz,lab.font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,lab.font_size).x*lab.pixel_size)
        var allowed:float=lab.get_meta("guide_readable_width")
        ck(sz<=allowed+.001,"text outside sign "+key)
        ck(lab.font==INK.FONT,"wrong typeface "+key)
        ck(lab.font_size==64 and lab.pixel_size>.0001,"type size "+key)
        for i in key.length():
            if key.unicode_at(i)>127:ck(lab.font.has_char(key.unicode_at(i)),"missing glyph "+key[i])
        records.append({"text":key,"width_m":sz,"available_m":allowed,"face_m":lab.pixel_size*lab.font_size,"origin":vec(lab.global_position)})
        if not visits.has(key) or hits.has(key):continue
        var v=visits[key];var normal:=lab.global_basis.z.normalized();var focus:=lab.global_position+Vector3.UP*float(v[3]);var eye:Vector3=focus+normal*float(v[2])+lab.global_basis.x*.32
        eye.y-=.26 if key!="摩天轮站台" else .34
        targets.append({"name":v[1],"room":v[0],"eye":vec(eye),"focus":vec(focus),"fov":47})
        hits[key]=true
    for key in visits:ck(hits.has(key),"unseen route marker "+key)
    var tea_anchor:=Vector3(7.25,12.5,28.067);var focus_tea=tea_anchor+Vector3(0,.851,-.262)
    targets.append({"name":"tea-front","room":4,"eye":vec(focus_tea+Vector3(.18,.28,-1.52)),"focus":vec(focus_tea),"fov":39})
    targets.append({"name":"tea-side","room":4,"eye":vec(focus_tea+Vector3(1.24,.31,-.74)),"focus":vec(focus_tea),"fov":38})
    var output=FileAccess.open(dest.path_join("display-positions.json"),FileAccess.WRITE);output.store_string(JSON.stringify(records));output.close()
    output=FileAccess.open(dest.path_join("photo-viewpoints.json"),FileAccess.WRITE);output.store_string(JSON.stringify(targets));output.close()
    print("IN_WORLD_SIGNS ",JSON.stringify({"scene_labels":labels.size(),"fitted_guide_labels":records.size(),"photographed":hits.keys(),"failures":fails}))
    g.sound.shutdown();g.queue_free();await process_frame;quit(0 if fails.is_empty() else 1)
