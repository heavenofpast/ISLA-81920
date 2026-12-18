extends RefCounted
const CATALOG := "res://assets/character/v12_expression_catalog.json"
const BROWS:=1
const MOUTH:=2
const ORBIT:=3
# Fully closed forms share the same sclera and lash topology.
const TWO_EYES: Array[String] = ["V12Closed","V12LaughingEyes"]
const BLINK: Array[String] = ["V12Closed","V12LaughingEyes","V12Playful"]

static func choices() -> Array:
    if not FileAccess.file_exists(CATALOG): return []
    var c:Variant=JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
    return c.expressions if c is Dictionary and c.get("expressions") is Array else []

static func supports(actor:Node3D) -> bool:
    if not is_instance_valid(actor): return false
    var face:=actor.find_child("Face_Porcelain",true,false) as MeshInstance3D
    return face!=null and face.mesh!=null and face.find_blend_shape_by_name("V12Smile")>=0

static func _shape(actor:Node3D,id:String) -> String:
    for row:Dictionary in choices():
        if str(row.id)==id: return str(row.morph)
    return "_missing"

static func _shape_weights(m:MeshInstance3D,shape:String,a:float)->Dictionary:
    var mid:=not shape.is_empty() and m.find_blend_shape_by_name(shape+"Step25")>=0
    var i0:=floori(a*4.)
    var w:=a*4.-i0
    var alpha:Dictionary={}
    var bridge:=(m.name==&"V12_LidLine" or m.name==&"Eye_Ink") and mid and a>=.75 and m.find_blend_shape_by_name(shape+"Step80")>=0
    if bridge:
        var times:=[.75,.80,.83,.87,.94,1.]
        var tags:=[shape+"Step75",shape+"Step80",shape+"Step83",shape+"Step87",shape+"Step94",shape]
        for j in range(times.size()-1):
            if a<=times[j+1]:
                var pulse:=inverse_lerp(times[j],times[j+1],a)
                alpha[tags[j]]=1.-pulse
                alpha[tags[j+1]]=pulse
                break
    elif mid and i0<4:
        if i0>0:alpha[shape+"Step"+str(25*i0)]=1.-w
        if i0==3:alpha[shape]=w
        else:alpha[shape+"Step"+str(25*(i0+1))]=w
    elif not shape.is_empty():alpha[shape]=a
    return alpha

static func _rig(actor:Node3D)->Array:
    if actor.has_meta("_isla_morph_rig"):
        return actor.get_meta("_isla_morph_rig")
    var meshes:Array=[]
    for m:MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
        if not m.mesh:continue
        var names:Array[String]=[]
        var indices:Array[int]=[]
        var map:Dictionary={}
        for i in m.get_blend_shape_count():
            var key:=str((m.mesh as ArrayMesh).get_blend_shape_name(i))
            if not key.begins_with("V12"):continue
            map[key]=names.size();names.append(key);indices.append(i)
        if names.is_empty():continue
        var group:=ORBIT
        if m.name==&"Face_Brows":group=BROWS
        elif m.name==&"Face_Lips" or m.name==&"V12_MouthInterior":group=MOUTH
        meshes.append({"mesh":m,"names":names,"indices":indices,"map":map,"group":group})
    actor.set_meta("_isla_morph_rig",meshes)
    return meshes

static func _write(m:MeshInstance3D,index:int,value:float)->void:
    var before:=m.get_blend_shape_value(index)
    if (before!=value if value==0. or value==1. else not is_equal_approx(before,value)):
        m.set_blend_shape_value(index,value)

static func _show_eye(rig:Dictionary,weights:Array)->void:
    var m:MeshInstance3D=rig.mesh
    var values:=PackedFloat32Array();values.resize(rig.names.size())
    for line:Dictionary in weights:
        if str(line.shape).is_empty() or float(line.a)<=0. or float(line.share)<=0.:continue
        var alpha:=_shape_weights(m,str(line.shape),float(line.a))
        for key:String in alpha:
            if rig.map.has(key):
                var j:=int(rig.map[key])
                values[j]+=float(line.share)*float(alpha[key])
    for j in values.size():_write(m,int(rig.indices[j]),values[j])

static func set_strength(actor:Node3D,shape:String,strength:float) -> void:
    if not is_instance_valid(actor):return
    var a:=clampf(strength,0.,1.)
    var q:=[{"shape":shape,"a":a,"share":1.}] if not shape.is_empty() and a>0. else []
    for row:Dictionary in _rig(actor):_show_eye(row,q)
    _record_eyes(actor,q)

static func _record_eyes(a:Node3D,weights:Array)->void:
    a.set_meta("_isla_eye_mix",weights)
    var best:Dictionary={"shape":"","a":0.,"share":0.}
    for x:Dictionary in weights:
        if float(x.a)*float(x.share)>float(best.a)*float(best.share):best=x
    a.set_meta("_isla_face_current",best.shape)
    a.set_meta("_isla_face_strength",float(best.a)*float(best.share))

static func _morph_clock(p:float,skew:float,live:bool)->float:
    # Skew changes the relative timing without pauses, overshoot or
    # a new neutral-pose tween. All values finish at precisely 1.
    if p<=0.:return 0.
    if p>=1.:return 1.
    var x:=p+skew*sin(PI*p)
    return x*x*(3.-2.*x)+(.26 if live else 0.)*x*(1.-x)*(1.-x)

static func _ocular(plan:Dictionary,a:float)->Array:
    var old:Array=plan.eye
    var goal:String=plan.shape
    var closure:=bool(plan.closure)
    if a>=1.:return [{"shape":goal,"a":1.,"share":1.}] if not goal.is_empty() else []
    if a<=0.:return old
    if closure:
        # One expression that already has BOTH eyes closed may change
        # eyelid curvature to another without opening them in the middle.
        var result:Array=[];var found:=false
        for x:Dictionary in old:
            var s:=float(x.share)*(1.-a)
            if x.shape==goal:s+=a;found=true
            result.append({"shape":x.shape,"a":1.,"share":s})
        if not found:result.append({"shape":goal,"a":1.,"share":a})
        return result
    if old.is_empty():return [{"shape":goal,"a":a,"share":1.}] if not goal.is_empty() else []
    if old.size()==1 and old[0].shape==goal:
        return [{"shape":goal,"a":lerpf(float(old[0].a),1.,a),"share":1.}]
    var old_span:float=plan.span
    var fall:=old_span-(old_span+(0. if goal.is_empty() else 1.))*a
    if fall<=0.:
        return [{"shape":goal,"a":-fall,"share":1.}] if not goal.is_empty() else []
    var together:Array=[]
    for x:Dictionary in old:
        together.append({"shape":x.shape,"a":float(x.a)*fall/old_span,"share":x.share})
    return together

static func _animate(p:float,actor:Node3D,plan:Dictionary)->void:
    if not is_instance_valid(actor):return
    var qe:=_morph_clock(p,float(plan.bend_eye),bool(plan.live))
    var qb:=_morph_clock(p,float(plan.bend_brow),bool(plan.live))
    var qm:=_morph_clock(p,float(plan.bend_mouth),bool(plan.live))
    var vision:=_ocular(plan,qe)
    for row:Dictionary in plan.rig:
        if row.group==ORBIT:
            _show_eye(row,vision)
            continue
        var m:MeshInstance3D=row.mesh
        var old:PackedFloat32Array=plan.body[m.get_instance_id()]
        var u:=qb if row.group==BROWS else qm
        for j in old.size():
            var goal:=1. if row.names[j]==plan.shape else 0.
            _write(m,int(row.indices[j]),lerpf(old[j],goal,u))
    _record_eyes(actor,vision)
    actor.set_meta("_isla_face_clock",p)
    actor.set_meta("_isla_face_goal",plan.shape)

static func apply(actor:Node3D,id:String) -> bool:
    if not supports(actor):return false
    var shape:=_shape(actor,id)
    if shape=="_missing":return false
    var old:Tween=actor.get_meta("_isla_face_tween",null) as Tween if actor.has_meta("_isla_face_tween") else null
    var live:=old!=null and old.is_valid() and float(actor.get_meta("_isla_face_clock",1.))<.999
    if old!=null and old.is_valid():old.kill()
    if not actor.is_inside_tree() or Engine.is_editor_hint():
        set_strength(actor,shape,0. if shape.is_empty() else 1.)
        return true
    var eye:Array=actor.get_meta("_isla_eye_mix",[])
    if eye.is_empty() and not actor.has_meta("_isla_eye_mix"):
        var carry:=str(actor.get_meta("_isla_face_current",""))
        var w:=float(actor.get_meta("_isla_face_strength",0.))
        if not carry.is_empty() and w>0.:eye=[{"shape":carry,"a":w,"share":1.}]
    var rig:=_rig(actor)
    var snapshot:Dictionary={}
    var closure:=not eye.is_empty() and shape in TWO_EYES
    var span:=0.
    var old_blink:=false
    for x:Dictionary in eye:
        closure=closure and x.shape in TWO_EYES and float(x.a)>.99999
        old_blink=old_blink or x.shape in BLINK
        span=maxf(span,float(x.a))
    for row:Dictionary in rig:
        if row.group==ORBIT:continue
        var values:=PackedFloat32Array()
        var m:MeshInstance3D=row.mesh
        for j:int in row.indices:values.append(m.get_blend_shape_value(j))
        snapshot[m.get_instance_id()]=values
    var brow:=.056
    var eyelid:=-.022
    var mouth:=-.043
    var duration:=.264
    if shape in BLINK or old_blink:
        duration=.277
        # A smile's existing lip posture remains while the eyes finish
        # their stroke; a resting close lands its eyelids before the mouth.
        eyelid=.057
        if shape in TWO_EYES:mouth=.027; eyelid=-.024
        if shape=="V12Playful":eyelid=.043;mouth=-.045
        if shape=="V12Closed":mouth=-.058;eyelid=.062
    if shape=="V12Surprise" or shape=="V12Joy":
        brow=.119;eyelid=.065;mouth=-.077;duration=.291
    if shape=="V12Gentle" or shape=="V12Shy":
        brow=.066;eyelid=.014;mouth=-.076;duration=.279
    if closure:duration=.225
    if live:
        # Read actual visible current weights before scheduling a retarget.
        # Do not inject the previous intended endpoint even for one frame.
        duration*=.88
    if eye.size()==1 and eye[0].shape==shape:
        duration=maxf(.145,duration*(1.-.46*float(eye[0].a)))
    if eye.is_empty() and shape.is_empty():duration=.145
    var plan:Dictionary={
        "shape":shape,"eye":eye,"span":maxf(span,0.0001),"closure":closure,"rig":rig,"body":snapshot,
        "bend_eye":eyelid,"bend_brow":brow,"bend_mouth":mouth,"live":live
    }
    actor.set_meta("_isla_face_clock",0.)
    var tween:=actor.create_tween().set_trans(Tween.TRANS_LINEAR)
    tween.tween_method(_animate.bind(actor,plan),0.,1.,duration)
    actor.set_meta("_isla_face_tween",tween)
    return true
