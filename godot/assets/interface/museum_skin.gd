extends RefCounted
const NAVY:=Color("#141e2ff7")
const DEEP:=Color("#0e1727")
const FILM:=Color("#151e2feb")
const TILE:=Color("#2b3443")
const EDGE:=Color("#495161")
const GOLD:=Color("#efc989")
const IVORY:=Color("#f7eee2")
const QUIET:=Color("#b1bed1")
const SEL:=Color("#162235")
static func skin(bg:Color,margin:=0,corner:=8,line:=false)->StyleBoxFlat:
    var s:=StyleBoxFlat.new()
    s.bg_color=bg;s.set_content_margin_all(margin);s.set_corner_radius_all(corner)
    if line:s.border_color=EDGE;s.set_border_width_all(1)
    return s
static func box(p:Node,vertical:=true,gap:=6)->BoxContainer:
    var b:BoxContainer=VBoxContainer.new() if vertical else HBoxContainer.new()
    p.add_child(b);b.add_theme_constant_override("separation",gap)
    return b
static func panel(p:Node,margin:=16)->PanelContainer:
    var q:=PanelContainer.new();q.add_theme_stylebox_override("panel",skin(NAVY,margin,10,true));p.add_child(q);return q
static func caption(p:Node,t:String,sz:=16,c:Color=IVORY)->Label:
    var l:=Label.new();l.text=t;l.mouse_filter=Control.MOUSE_FILTER_IGNORE
    l.add_theme_font_size_override("font_size",sz);l.add_theme_color_override("font_color",c);p.add_child(l);return l
static func button(p:Node,t:String,cb:Callable,accent:=false,h:=33)->Button:
    var b:=Button.new();b.text=t;b.focus_mode=Control.FOCUS_ALL;b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
    b.custom_minimum_size.y=h;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    b.add_theme_font_size_override("font_size",15)
    b.add_theme_stylebox_override("hover",skin(Color("#415064"),6,5))
    b.add_theme_stylebox_override("pressed",skin(GOLD,6,5))
    b.add_theme_color_override("font_pressed_color",SEL)
    b.add_theme_color_override("font_hover_color",Color.WHITE)
    var focus:=skin(Color.TRANSPARENT,0,5);focus.border_color=GOLD;focus.set_border_width_all(2);b.add_theme_stylebox_override("focus",focus)
    chosen(b,accent);b.pressed.connect(cb);p.add_child(b);return b
static func chosen(b:Button,on:bool)->void:
    b.add_theme_stylebox_override("normal",skin(GOLD if on else TILE,6,5))
    b.add_theme_color_override("font_color",SEL if on else IVORY)
static func rule(p:Node)->void:
    var r:=ColorRect.new();r.color=EDGE;r.mouse_filter=Control.MOUSE_FILTER_IGNORE;r.custom_minimum_size.y=1;p.add_child(r)
static func grid(p:Node,n:int)->GridContainer:
    var g:=GridContainer.new();g.columns=n;g.add_theme_constant_override("h_separation",5);g.add_theme_constant_override("v_separation",5);p.add_child(g);return g
static func anchors(p:Control,l:float,t:float,r:float,b:float,x:int,y:int,z:int,w:int)->void:
    p.anchor_left=l;p.anchor_top=t;p.anchor_right=r;p.anchor_bottom=b;p.offset_left=x;p.offset_top=y;p.offset_right=z;p.offset_bottom=w
static func brand(p:Node)->void:
    var b=box(p,false,12)
    var icon:=TextureRect.new();icon.texture=load("res://assets/brand/isla.svg");icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.custom_minimum_size=Vector2(40,40);b.add_child(icon)
    var left=box(b,true,0);caption(left,"I S L A",21,IVORY);caption(left,"8 1 9 2 0   /   M U S E U M",10,GOLD)
