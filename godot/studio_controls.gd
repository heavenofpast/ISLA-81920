extends Node3D

const HOME:=Vector3(-29,5.5,87)
const MODEL:=Vector3(-30.42,6.96,88.6)
const MARKS:=[Vector3(-33.0,8.3,86.3),Vector3(-30.3,8.6,85.3),Vector3(-27.1,8.3,86.3)]
var lamp:SpotLight3D
var tokens:Array[StandardMaterial3D]=[]
var grade:=StandardMaterial3D.new()
var mark:=0
var showing:=false
var lamp_move:Tween
var bath:Tween

func install(host:Node3D)->void:
    position=HOME
    var console:=Vector3(-4.63,1.07,-1.02)
    var tray:=Vector3(-6.20,.97,-4.38)
    _box(console-Vector3.UP*.54,Vector3(.57,1.08,.48),_mat("233d50"))
    host.solid(HOME+console-Vector3.UP*.54,Vector3(.57,1.08,.48))
    _box(console,Vector3(.64,.06,.52),_mat("d2b788"))
    for i in 3:
        var m:=_mat("3b565d")
        tokens.append(m)
        _box(console+Vector3((i-1)*.132,.043,0),Vector3(.083,.026,.083),m)
    lamp=SpotLight3D.new()
    lamp.light_color=Color("f8e1c4")
    lamp.light_energy=1.75
    lamp.spot_range=8.
    lamp.spot_angle=28.
    lamp.spot_attenuation=2.
    add_child(lamp)
    _set_mark(MARKS[0])
    _select()
    _box(tray-Vector3.UP*.49,Vector3(.69,.96,.53),_mat("403934"))
    host.solid(HOME+tray-Vector3.UP*.49,Vector3(.69,.96,.53))
    _box(tray,Vector3(.71,.066,.57),_mat("b58a68"))
    _box(tray+Vector3.UP*.037,Vector3(.51,.010,.38),_mat("354b60"))
    grade.albedo_color=Color("223b4f")
    grade.roughness=.86
    _box(tray+Vector3.UP*.043,Vector3(.435,.006,.316),grade)
    host.item(7,HOME+console,"三处灯位","按 Q 把灯移到正面，再移到另一侧。看艾拉的鼻影落在哪边，银发上哪一处最亮。",{"feature_action":_toggle_light,"feature_label":"换灯位","radius":2.6})
    host.item(7,HOME+tray,"显影盘","按 Q 放进相纸，等它慢慢变蓝。再按一次，把相纸取出来。",{"feature_action":_develop,"feature_label":"放入／取出相纸","radius":2.45})

func _mat(tint:String)->StandardMaterial3D:
    var m:=StandardMaterial3D.new()
    m.albedo_color=Color(tint)
    m.roughness=.79
    return m

func _box(at:Vector3,size:Vector3,mat:Material)->void:
    var box:=BoxMesh.new()
    box.size=size
    var node:=MeshInstance3D.new()
    node.mesh=box
    node.material_override=mat
    node.position=at
    add_child(node)

func _set_mark(at:Vector3)->void:
    lamp.global_position=at
    lamp.look_at(MODEL)

func _select()->void:
    for i in tokens.size():
        tokens[i].albedo_color=Color("ffe5a5") if i==mark else Color("3b565d")
        tokens[i].emission_enabled=i==mark
        tokens[i].emission=Color("eba25c")

func _toggle_light()->String:
    mark=(mark+1)%3
    _select()
    if is_instance_valid(lamp_move):lamp_move.kill()
    lamp_move=create_tween()
    lamp_move.tween_method(_set_mark,lamp.global_position,MARKS[mark],.52)
    return ["灯在她左前方。","灯移到正面。","灯在她右前方。"][mark]

func _develop()->String:
    showing=not showing
    if is_instance_valid(bath):bath.kill()
    bath=create_tween()
    bath.tween_property(grade,"albedo_color",Color("b9d9df") if showing else Color("223b4f"),1.7 if showing else .36)
    return "相纸上的蓝色慢慢浮出来。" if showing else "显影盘空出来了。"
