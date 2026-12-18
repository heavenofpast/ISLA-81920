extends Node3D
## The small optical model is inset on the ground-floor west side. Its sliding
## foreground peephole reveals why the two independent rings cease to overlap.
const LOC:=Vector3(-9.5,18.,-2.15)
var _dial:Node3D
var _slot:=0
var _hand:Node3D
var _sweep:Tween
var _materials:Dictionary={}
const VALUES:=[0.,.235,-.235]

func install(host:Node3D)->void:
    name="钟窗的小模型"
    position=LOC
    var brass:=_mat("brass","#c9934c",.51)
    var slate:=_mat("slate","#264451",.1)
    var milk:=_mat("paper","#b7beb1",0.)
    var gold:=_mat("ticks","#e2be7d",.09)
    _box(self,Vector3(0,.48,0),Vector3(1.03,.96,.57),slate)
    _box(self,Vector3(0,.978,0),Vector3(1.19,.038,.68),brass)
    _box(self,Vector3(0,1.004,0),Vector3(1.14,.022,.64),slate)
    _box(self,Vector3(0,1.023,-.17),Vector3(.87,.013,.027),gold)
    _box(self,Vector3(0,1.025,-.19),Vector3(.87,.012,.014),brass)
    for i in 9:
        var x:=(i-4)*.092
        _box(self,Vector3(x,1.024,-.232),Vector3(.008,.005,.044 if i==4 else .025),gold)
    _dial=Node3D.new()
    add_child(_dial)
    _ring(_dial,Vector3(0,1.27,-.145),.213,brass)
    _box(_dial,Vector3(0,1.042,-.145),Vector3(.22,.042,.077),brass)
    _ring(self,Vector3(0,1.29,.216),.29,slate)
    for i in 12:
        var a:=i*TAU/12.
        var d:=Vector3(cos(a),sin(a),0.)
        _rod(self,Vector3(0,1.29,.216)+d*.026,Vector3(0,1.29,.216)+d*.281,.007,gold)
        if i%3==0:_box(self,Vector3(0,1.29,.226)+d*.281,Vector3(.022,.022,.022),milk)
    _box(self,Vector3(0,1.068,.216),Vector3(.042,.092,.04),brass)
    _hand=Node3D.new()
    _hand.position=Vector3(0.,1.29,.247)
    add_child(_hand)
    _rod(_hand,Vector3.ZERO,Vector3(0.,.173,0.),.009,milk)
    var stamp:=Label3D.new()
    stamp.text="圆窗与轮心"
    stamp.font=load("res://assets/fonts/IslaSansV12.otf")
    stamp.font_size=68
    stamp.pixel_size=.00091
    stamp.position=Vector3(0,.854,-.289)
    stamp.rotation.y=PI
    stamp.modulate=Color("e2be7d")
    add_child(stamp)
    host.solid(LOC+Vector3(0,.49,0),Vector3(1.14,.98,.63))
    host.item(1,LOC+Vector3(0,1.175,-.18),"圆窗的小模型","拨一下滑尺，近处的窗框会从远处的轮心边移开。再拨几次，看它们什么时候重新对齐。",
        {"feature_action":_shift,"feature_label":"拨动滑尺","radius":2.25})
    host.spot(1,"两只圆环",LOC+Vector3(-.015,1.47,-.98),LOC+Vector3(0,1.24,.015),41.)

func _shift()->String:
    _slot=(_slot+1)%VALUES.size()
    if is_instance_valid(_sweep):_sweep.kill()
    _sweep=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _sweep.tween_property(_dial,"position:x",VALUES[_slot],.44)
    _sweep.parallel().tween_property(_hand,"rotation:z",float(_slot)*.36,.44)
    return "圈又合上了。去真圆窗前横走两步，也能看到同一件事。" if _slot==0 else "近处先动，远轮还在原地。"

func _mat(key:String,color:String,metal:float)->StandardMaterial3D:
    var m:=StandardMaterial3D.new()
    m.resource_name="Clock Study / "+key
    m.albedo_color=Color(color)
    m.metallic=metal
    m.roughness=.48 if metal>.1 else .78
    _materials[key]=m
    return m

func _box(at:Node3D,p:Vector3,size:Vector3,m:Material)->void:
    var box:=BoxMesh.new()
    box.size=size
    var part:=MeshInstance3D.new()
    part.position=p
    part.material_override=m
    part.mesh=box
    at.add_child(part)

func _rod(at:Node3D,a:Vector3,b:Vector3,width:float,m:Material)->void:
    var t:=b-a
    var mesh:=CylinderMesh.new()
    mesh.radial_segments=7
    mesh.top_radius=width
    mesh.bottom_radius=width
    mesh.height=t.length()
    var piece:=MeshInstance3D.new()
    piece.mesh=mesh
    piece.material_override=m
    piece.position=(a+b)*.5
    piece.quaternion=Quaternion(Vector3.UP,t.normalized())
    at.add_child(piece)

func _ring(at:Node3D,center:Vector3,radius:float,m:Material)->void:
    var torus:=TorusMesh.new()
    torus.inner_radius=radius-.012
    torus.outer_radius=radius+.012
    torus.rings=32
    torus.ring_segments=12
    var part:=MeshInstance3D.new()
    part.mesh=torus
    part.position=center
    part.rotation.x=PI*.5
    part.material_override=m
    at.add_child(part)
