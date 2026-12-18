extends CanvasLayer
## Typography and interaction are deliberately separate from scene building.
const CREAM := Color("f5f1e6")
const PEARL := Color("c9dcde")
const MIST := Color("aabbd1")
const INK := Color("141e2ff2")
const CHAMPAGNE := Color("efc989")
const GOLD := Color("e5bb78")
const STROKE := Color("485266")
const DARK := Color("131d2ef7")
var gallery
var face:Font
var root_panel:Control
var where:PanelContainer
var loc_number:Label
var loc_name:Label
var loc_teaser:Label
var loc_tween:Tween
var lamp:Label
var cross:Label
var contextual:PanelContainer
var action_text:Label
var toast:Label
var toast_tween:Tween
var first:PanelContainer
var current_mode:="walk"
var first_timer:=0.
var _rest:=0.
var action_cache:=""
var sidebar:PanelContainer
var side_head:Label
var side_value:Label
var side_keys:Label
var ride_meter:ProgressBar
var ride_counter:Label
var subtitle:PanelContainer
var lift_panel:PanelContainer
var nav_panel:PanelContainer
var room_btn:Array[Button]=[]
var lift_btn:Array[Button]=[]
var fog:ColorRect
var nav_title:Label
var _dir_mode:=false

func _skin(bg:Color,border:Color=Color.TRANSPARENT,margin:=16.,corner:=9) -> StyleBoxFlat:
    var s:=StyleBoxFlat.new()
    s.bg_color=bg
    s.set_corner_radius_all(corner)
    s.set_content_margin_all(margin)
    s.set_border_width_all(1)
    s.border_color=border
    return s

func _txt(parent:Node,text:String,sz:int,clr:Color=CREAM) -> Label:
    var l:=Label.new()
    l.text=text
    l.mouse_filter=Control.MOUSE_FILTER_IGNORE
    l.add_theme_font_override("font",face)
    l.add_theme_font_size_override("font_size",sz)
    l.add_theme_color_override("font_color",clr)
    l.add_theme_constant_override("line_spacing",4)
    parent.add_child(l)
    return l

func _anch(node:Control,ax:float,ay:float,l:float,t:float,r:float,b:float) -> void:
    node.anchor_left=ax
    node.anchor_right=ax
    node.anchor_top=ay
    node.anchor_bottom=ay
    node.offset_left=l
    node.offset_right=r
    node.offset_top=t
    node.offset_bottom=b

func _panel(parent:Node,bg:Color,stroke:Color,margin:=14.,corner:=9) -> PanelContainer:
    var p:=PanelContainer.new()
    parent.add_child(p)
    p.mouse_filter=Control.MOUSE_FILTER_IGNORE
    p.add_theme_stylebox_override("panel",_skin(bg,stroke,margin,corner))
    return p

func _stack(parent:Node,padding:=7) -> VBoxContainer:
    var p:=VBoxContainer.new()
    parent.add_child(p)
    p.add_theme_constant_override("separation",padding)
    p.mouse_filter=Control.MOUSE_FILTER_IGNORE
    return p

func _button(parent:Node,text:String,size:=16,h:=55.) -> Button:
    var btn:=Button.new()
    parent.add_child(btn)
    btn.text=text
    btn.focus_mode=Control.FOCUS_NONE
    btn.alignment=HORIZONTAL_ALIGNMENT_LEFT
    btn.custom_minimum_size=Vector2(0,h)
    btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    btn.add_theme_font_override("font",face)
    btn.add_theme_font_size_override("font_size",size)
    btn.add_theme_color_override("font_color",CREAM)
    btn.add_theme_color_override("font_hover_color",Color.WHITE)
    btn.add_theme_color_override("font_disabled_color",MIST)
    btn.add_theme_stylebox_override("normal",_skin(Color("1b3242"),STROKE,12.,6))
    btn.add_theme_stylebox_override("hover",_skin(Color("315262"),CHAMPAGNE,12.,6))
    btn.add_theme_stylebox_override("pressed",_skin(Color("365561"),GOLD,12.,6))
    btn.add_theme_stylebox_override("disabled",_skin(Color("1c2a36"),Color("365363"),12.,6))
    return btn

func _rule(parent:Node) -> void:
    var line:=ColorRect.new()
    line.color=STROKE
    line.custom_minimum_size=Vector2(0,1)
    parent.add_child(line)

func setup(guest:Node) -> void:
    gallery=guest
    layer=5
    face=load("res://assets/fonts/IslaSansV12.otf")
    root_panel=Control.new()
    root_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
    add_child(root_panel)
    root_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    where=_panel(root_panel,Color("141e2fcb"),Color("deebd12f"),17.,6)
    _anch(where,0,0,32,29,343,147)
    var box:=_stack(where,1)
    loc_number=_txt(box,"",13,CHAMPAGNE)
    loc_name=_txt(box,"",26)
    loc_teaser=_txt(box,"",14,PEARL)
    lamp=_txt(root_panel,"",15)
    lamp.add_theme_constant_override("outline_size",6)
    lamp.add_theme_color_override("font_outline_color",Color("10213294"))
    lamp.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
    _anch(lamp,1.,0.,-345,30,-34,66)
    cross=_txt(root_panel,"·",26,Color("ffffffad"))
    cross.add_theme_constant_override("outline_size",2)
    cross.add_theme_color_override("font_outline_color",Color("131927c8"))
    cross.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    _anch(cross,.5,.5,-11,-23,11,16)
    contextual=_panel(root_panel,INK,STROKE,11.,6)
    _anch(contextual,.5,1.,-238,-96,238,-45)
    action_text=_txt(contextual,"",16,CREAM)
    action_text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    contextual.hide()
    toast=_txt(root_panel,"",16,CREAM)
    toast.add_theme_constant_override("outline_size",8)
    toast.add_theme_color_override("font_outline_color",Color("102132b5"))
    toast.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    _anch(toast,.5,1.,-650,-149,650,-111)
    toast.modulate.a=0.
    first=_panel(root_panel,Color("0e1c28d0"),STROKE,12.,5)
    _anch(first,.0,1.,32,-111,440,-27)
    var intro:=_txt(first,"A 向左走下弧坡    WASD 移动    按住右键细看\nE 鉴赏／环绕     F 查看     Q 操作     Tab 导览     H 隐藏界面",15,CREAM)
    intro.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    first_timer=8.5
    sidebar=_panel(root_panel,INK,STROKE,21.,7)
    _anch(sidebar,0.,1.,38,-240,494,-36)
    var notes:=_stack(sidebar,9)
    side_head=_txt(notes,"",22,CREAM)
    side_head.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    side_value=_txt(notes,"",16,PEARL)
    side_value.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    ride_meter=ProgressBar.new()
    notes.add_child(ride_meter)
    ride_meter.custom_minimum_size=Vector2(338,4)
    ride_meter.show_percentage=false
    ride_meter.add_theme_stylebox_override("background",_skin(Color("415465"),Color.TRANSPARENT,0.,2))
    ride_meter.add_theme_stylebox_override("fill",_skin(CHAMPAGNE,Color.TRANSPARENT,0.,2))
    ride_counter=_txt(notes,"",14,CHAMPAGNE)
    side_keys=_txt(notes,"",14,CHAMPAGNE)
    side_keys.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    sidebar.hide()
    fog=ColorRect.new()
    root_panel.add_child(fog)
    fog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    fog.color=Color("101724a8")
    fog.mouse_filter=Control.MOUSE_FILTER_STOP
    root_panel.theme=Theme.new();root_panel.theme.default_font=face
    _make_directory()
    _make_lift()
    fog.hide()

var _v12guide=preload("res://assets/interface/gallery_guide.gd").new()
func _make_directory() -> void:
    _v12guide.build(self)
func v12_page(index:int)->void:
    _v12guide.show_page(index)

func _make_lift() -> void:
    lift_panel=_panel(fog,DARK,STROKE,24.,10)
    _anch(lift_panel,.5,.5,-277,-210,277,210)
    var col:=_stack(lift_panel,12)
    _txt(col,"C L I F F S I D E    /    8 1 9 2 0",14,CHAMPAGNE)
    _txt(col,"玻璃升降梯",27)
    _txt(col,"选择停靠台   /   Esc 返回",16,PEARL)
    _rule(col)
    for i in 3:
        var stop:Dictionary=gallery.LIFT_STOPS[i]
        var b:=_button(col,"%d     %s     /     %.1f m" % [i+1,stop.name,stop.floor],18,54.)
        b.pressed.connect(gallery.choose_lift.bind(i))
        lift_btn.append(b)
    var back:=_button(col,"留在这一层",16,45.)
    back.pressed.connect(gallery.choose_lift.bind(-1))
    lift_panel.hide()

func mode(label:String,clean:bool) -> void:
    if label!="directory" and _v12guide:_v12guide.stop_music()
    current_mode=label
    _rest=0.
    fog.visible=label in ["directory","lift"]
    visible=fog.visible or (not clean and label not in ["viewer","archive"])
    nav_panel.visible=label=="directory"
    lift_panel.visible=label=="lift"
    sidebar.visible=label in ["seat","note","spot","riding","wheel"]
    cross.visible=label=="walk"
    where.visible=label=="walk"
    lamp.visible=label=="walk"
    if label!="walk":
        contextual.hide()
        first.hide()
        first_timer=0.
        toast.modulate.a=0.

func directory_open(r:int) -> void:
    _v12guide.show_page(0)
    nav_title.text="现在的位置    /    %02d  %s" % [gallery.room_number(r),gallery.ROOMS[r-1]]
    if gallery.low_preview:nav_title.text+="    ·    轻量预览"
    for i in room_btn.size():
        var code:int=gallery.ROOM_ORDER[i]
        room_btn[i].disabled=not gallery.arrivals.has(code)
        var selected:bool=code==r
        preload("res://assets/interface/museum_skin.gd").chosen(room_btn[i],selected)

func lift_open(id:int) -> void:
    for j in lift_btn.size():
        lift_btn[j].disabled=j==id

func location(code:int,caption:String,_sub:String,_desc:String) -> void:
    if is_instance_valid(gallery) and gallery.slot==9:
        where.modulate.a=0.;lamp.modulate.a=0.;first.hide();return
    loc_number.text="%02d   /   ISLA" % code
    loc_name.text=caption
    loc_teaser.hide()
    where.modulate.a=1.
    lamp.modulate.a=1.
    if loc_tween and loc_tween.is_valid():loc_tween.kill()
    loc_tween=create_tween()
    loc_tween.tween_interval(5.5)
    loc_tween.tween_property(where,"modulate:a",.0,1.20)
    loc_tween.parallel().tween_property(lamp,"modulate:a",.0,1.20)

func light(index:int,cap:String,manual:bool) -> void:
    lamp.text=("%02d / 12     " % [index+1])+cap+("    手动" if manual else "")

func notice(value:String,duration:float=2.6) -> void:
    if toast_tween and toast_tween.is_valid():toast_tween.kill()
    toast.text=value
    toast.modulate.a=1.
    toast_tween=create_tween()
    toast_tween.tween_interval(duration)
    toast_tween.tween_property(toast,"modulate:a",.0,.50)

func card(caption:String,content:String,keys:String) -> void:
    side_head.text=caption
    side_value.text=content
    side_value.visible=not content.is_empty()
    side_keys.text=keys
    ride_meter.hide()
    ride_counter.hide()
    sidebar.show()
    var height:=124+clampi(ceili(float(content.length())/21.)*26,0,350)
    _anch(sidebar,0,1.,38,-height-36,510,-36)

func ride(caption:String,keys:String) -> void:
    card(caption,"",keys)
    ride_meter.show()
    ride_counter.show()
    _anch(sidebar,0,1.,38,-226,538,-36)

func ride_value(f:float,text:String) -> void:
    ride_meter.value=f*100.
    ride_counter.text=text

func prompt(value:String) -> void:
    if action_cache!=value:_rest=0.
    action_cache=value
    if value.is_empty() or first_timer>0. or current_mode!="walk":
        contextual.hide()
        return
    action_text.text=value
    contextual.show()

func _input(event:InputEvent) -> void:
    if current_mode!="walk":return
    if event is InputEventMouseMotion:
        if event.relative.length_squared()>1.:_rest=0.
    elif event is InputEventMouseButton or event is InputEventKey:_rest=0.

func _process(dt:float) -> void:
    if current_mode=="walk":
        if is_instance_valid(gallery.walk) and gallery.walk.velocity.length_squared()>.022:_rest=0.
        else:_rest+=dt
        var reveal:=1.-smoothstep(3.7,5.1,_rest)
        contextual.modulate.a=reveal
        cross.modulate.a=reveal*(0. if first_timer>0. else 1.)
    if first_timer<=0.:return
    first_timer-=dt
    if first_timer<.9:first.modulate.a=maxf(.0,first_timer/.90)
    if first_timer<=0.:
        first.hide()
        prompt(action_cache)

