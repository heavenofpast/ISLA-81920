extends CanvasLayer
## A quiet, manual catalogue. Hotspot selection is the spoiler gate.
## 13 × 3 stills authored for this exhibition. Captions are curator texts,
## not translations and never passed off as dialogue.
signal dismissed
const BOOK := [
    ["搭档","入职终端服务部门的水柿司，与负责茶水的艾拉组成回收搭档。",
        "壶把朝着杯子。在工作分配之前，先留一点时间给她本来就在做的事情。","两只并排的资料夹，替一张工作分配表留下了两种颜色。","多摆一只茶杯，就把一张单人桌变成了两个人的位置。"],
    ["再练一次","接连的失误让司屡受责备。回到公司，他才知道艾拉在独自练习。",
        "这里的秒表不显示寿命。它只记录没人看见时，她又练了一次。","训练场上没有观众。长椅和跑道刻意错开，视线留在还亮着灯的房间。","格子被一行行勾掉。最后一项仍空着，秒针还在边缘。"],
    ["在家时的距离","搭档按规定住进同一间宿舍，工作时能交谈的艾拉，回到房间却一言不发。",
        "两只茶杯等大，朝向也一样。横在中间的窗影，才是这幅画里最宽的东西。","两张长椅，一张正对窗口，另一张退到暗处。共用一扇窗，也能看见不同的东西。","轮辐在玻璃另一面。和崖顶的圆窗一样，换一个站位，它就会从窗框后面露出来。"],
    ["门内的家人","司和艾拉这次要回收的玛莎，正是从小照顾少年的家人。",
        "从走廊看，屋里只有一条光缝。门开得不大，却已经足够照到门外。","一张画着小屋，一张画着两个人。把两张小画并排放在门边，就是这个孩子眼里的家。","生长刻度记下同一扇门旁的身高变化。有人一次次蹲下来，为孩子画上新的一笔。"],
    ["在雨里寻找","玛莎外出后一直未归。期限逼近，第一终端服务部的成员分头寻找。",
        "远近四盏灯都亮着。人的视线会从一处光圈跳到下一处，去看有没有人回来。","两条搜索路线在交叉口重叠。两队人从不同的路口出发，都在找同一个人。","雨丝经过钟面时最亮。时针不会因为有人还没回家而慢下来。"],
    ["留灯","玛莎事件后，艾拉在不安中醒来，发现司在维护期间一直陪着自己。",
        "冷色的窗外，暖色的桌边。留下的那个人，让光有了温度。","长椅上的小包占着一个位置。等到天亮，看起来似乎只隔了一层玻璃。","茶盘旁的信封没有打开。比起说什么，有时留下来就已经够了。"],
    ["怎样开口","知道艾拉剩余的时间后，司想约她出去，却找不到开口的时机。",
        "把邀约折进纸里，封好，再等它被递出去。信封只是这一念之间的形状。","计划写了又划掉。真正难的也许只有第一句。","两杯甜点同时上桌时，先前苦恼的时机就变成了眼前可以一起度过的下午。"],
    ["熟悉的光","艾尔认出了旧友的外貌。更换系统以后，对方已经以安迪的身份生活。",
        "一束烟花留在版画上，可以看很多次。第一次看它的那个人，却无法一并保存。","两样东西的纹路很像，底色却不同。试着遮住一边，再看看另一边。","水面上的倒影散成短线。望过去还能认出焰火，却再也拼不出它原来的轨迹。"],
    ["暂时分开","告白被拒后，司和艾拉都不知如何面对彼此。同事让两人暂时分开住。",
        "一扇暖，一扇冷。玻璃的尺寸和高度没有变，窗口却不再属于同一间房。","行李分向两边。中线只需留白，不必再画一堵墙。","第三集里那两只杯子又出现了。这一次，托住它们的不再是一张桌子。"],
    ["搭档以外","香月让艾拉与司解除工作搭档关系，自己再次和艾拉搭档。",
        "工作牌可以各自取下。此前的相处，却不能像胸牌那样整齐地收回。","屏幕仍亮着，桌边却空了。相同的办公用品，把两个位置的距离拉长。","工作夹摊开，一枚印章放在外面。画面把一份决定留在落笔之后。"],
    ["两份惊喜","成为恋人的两人各自在想，该怎样给对方一个惊喜。",
        "蛋包饭端上来，酱汁画得有点弯。比起漂亮，这里的盘子更像是专门给某个人准备的。","两份礼物都用缎带扎好，谁也没有先拆开。","最初的茶杯再次并排摆好。桌上的东西多了一些，杯子之间的缝隙却小了。"],
    ["赠予时间","离分别越来越近。同事们把电影票、餐厅邀请等可以两人同享的礼物送给他们。",
        "票根的重量很轻，真正送出去的是一段可以把工作放在一旁的时间。","整排座位中间留了两个位置，银幕是一片与海崖相接的天光。","餐桌上没有菜单，只放邀请函。吃什么、几点出发，都留给他们自己决定。"],
    ["回到圆心","回收日清晨，两人一起看日出。办公室的香月让他们离开，最后两人去了游乐园。",
        "圆环同时是远处的游具和眼前的刻度。走到海上，再回头找找入口的那扇窗。","画里的太阳刚好出现在两只杯口之间。和他们一起看过的那个清晨一样，天正一点点亮起来。","画面只留空长椅、一盏灯和一张票。你可以留在这一页，也可以沿着海边继续走。"]
]
const LAMP := Color("efc486")
const IVORY := Color("f7f2e5")
const MIST := Color("a8bfc9")
const MINT := Color("efca91")
const ACCENT := Color("404b60")
const REELS := preload("res://tide_reels.gd")
const IMAGE := "res://assets/memories/tide_%02d_%d.png"
var _font:Font
var _wall:ColorRect
var _page:Control
var _heading:Label
var _title:Label
var _caption:Label
var _essay:Label
var _mark:Label
var _stamp:Label
var _note:Label
var _frame:TextureRect
var _poster:TextureRect
var _poster_btn:Button
var _media:VideoStreamPlayer
var _side:ColorRect
var _rule:ColorRect
var _article:ScrollContainer
var _article_column:VBoxContainer
var _close:Button
var _back:Button
var _forward:Button
var _to_print:Button
var _sound:Button
var _parts:Array[Button]=[]
var _icons:Array[TextureRect]=[]
var _gap:ColorRect
var _subtitle:Label
var _active:=false
var _ep:=0
var _index:=0
# Browsing bookmark, intentionally ephemeral and never a media/autoplay state.
var _last_leaf_by_episode:Dictionary={}
var _mode:=""
var _media_ended:=false
var _quiet:=true
var _entry:Dictionary={}
var _clips:Button
var _strip:ProgressBar
var _time_label:Label
var _shelf:Label
var _film:Dictionary={}
var _previous_size:=Vector2.ZERO

func _ready() -> void:
    layer=76
    _font=load("res://assets/fonts/IslaSansV12.otf")
    _wall=ColorRect.new()
    _wall.name="TideReader"
    _wall.color=Color("141d2ffb")
    add_child(_wall)
    _wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _wall.visible=false
    _page=Control.new()
    _wall.add_child(_page)
    _page.size=Vector2(1360,806)
    _side=_fill(Color("202a3c"),Rect2(925,98,435,484))
    _rule=_fill(LAMP,Rect2(925,98,3,484))
    _gap=_fill(Color("071625"),Rect2(0,98,860,484))
    _frame=_image(Rect2(0,98,860,484))
    _media=VideoStreamPlayer.new()
    _media.name="OptInTheora"
    _media.expand=true
    _media.autoplay=false
    _media.volume_db=-80.
    _media.visible=false
    _media.finished.connect(_end_clip)
    _page.add_child(_media)
    _set_rect(_media,Rect2(0,98,860,484))
    _heading=_text("",17,MINT,Rect2(0,0,966,29))
    _title=_text("",39,IVORY,Rect2(0,28,1060,58))
    # The reader may receive a full publisher/edition pair. Real stacked
    # labels, bounded by one scrolling body, cannot cover the time code.
    _article=ScrollContainer.new()
    _article.name="TideArticle"
    _article.tooltip_text="滚轮或 ↑ ↓ 阅读这栏"
    _article.mouse_filter=Control.MOUSE_FILTER_STOP
    _article.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
    _article.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
    _article.clip_contents=true
    _page.add_child(_article)
    _set_rect(_article,Rect2(956,121,374,437))
    _article_column=VBoxContainer.new()
    _article_column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    _article_column.add_theme_constant_override("separation",14)
    _article.add_child(_article_column)
    _stamp=_article_text("剧情梗概",20,LAMP)
    _caption=_article_text("",23,IVORY)
    _mark=_article_text("",19,MINT,true)
    _essay=_article_text("",23,IVORY)
    _subtitle=_text("",25,IVORY,Rect2(0,588,860,90),true)
    _subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    _note=_text("",18,MIST,Rect2(0,740,900,62),true)
    _close=_button("返回回廊   Esc",Rect2(1154,15,206,55),dismiss)
    _back=_button("上一页",Rect2(0,630,126,62),_step.bind(-1))
    _forward=_button("下一页",Rect2(734,630,126,62),_step.bind(1))
    for j in 3:
        var x:=161.+j*183.
        var part:=_button("",Rect2(x,606,168,106),_set_index.bind(j))
        _parts.append(part)
        var icon:=_image(Rect2(x+6.,615,156,88))
        _icons.append(icon)
    _to_print=_button("返回版画   退格",Rect2(925,610,212,48),_set_index_current)
    _to_print.hide()
    _clips=_button("光影短片   C",Rect2(1148,610,212,48),_play_reel)
    _sound=_button("开启声音   M",Rect2(1162,672,198,47),_toggle_sound)
    _sound.visible=false
    _poster_btn=_button("纯画面   F",Rect2(1201,735,159,54),_focus_print.bind(true))
    _shelf=_text("",16,MIST,Rect2(925,745,264,43),true)
    _strip=ProgressBar.new()
    _strip.show_percentage=false
    _strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
    _strip.add_theme_stylebox_override("background",_flat(Color("233244")))
    _strip.add_theme_stylebox_override("fill",_flat(Color("d0b477"),Color("e4c689"),1))
    _page.add_child(_strip)
    _set_rect(_strip,Rect2(0,687,860,8))
    _strip.hide()
    _time_label=_text("",18,MIST,Rect2(0,705,860,31))
    _time_label.hide()
    _poster=TextureRect.new()
    _poster.name="SinglePrint"
    _poster.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    _poster.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    _poster.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
    _wall.add_child(_poster)
    _poster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _poster.visible=false
    _fit()
    set_process(false)

func _set_rect(ctrl:Control,r:Rect2) -> void:
    ctrl.position=r.position
    ctrl.size=r.size

func _fill(color:Color,r:Rect2) -> ColorRect:
    var shape:=ColorRect.new()
    shape.color=color
    shape.mouse_filter=Control.MOUSE_FILTER_IGNORE
    _page.add_child(shape)
    _set_rect(shape,r)
    return shape

func _text(val:String,pixels:int,col:Color,r:Rect2,wrap:=false) -> Label:
    var lab:=Label.new()
    lab.text=val
    lab.add_theme_font_override("font",_font)
    lab.add_theme_font_size_override("font_size",pixels)
    lab.add_theme_color_override("font_color",col)
    lab.add_theme_constant_override("line_spacing",4)
    lab.mouse_filter=Control.MOUSE_FILTER_IGNORE
    if wrap: lab.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    _page.add_child(lab)
    _set_rect(lab,r)
    return lab

func _article_text(val:String,pixels:int,col:Color,separate:=false)->Label:
    if separate:
        var divider:=HSeparator.new()
        var ink:=StyleBoxLine.new()
        ink.color=Color("365362")
        ink.thickness=1
        divider.add_theme_stylebox_override("separator",ink)
        divider.add_theme_constant_override("separation",5)
        divider.mouse_filter=Control.MOUSE_FILTER_IGNORE
        _article_column.add_child(divider)
    var lab:=Label.new()
    lab.text=val
    lab.add_theme_font_override("font",_font)
    lab.add_theme_font_size_override("font_size",pixels)
    lab.add_theme_color_override("font_color",col)
    lab.add_theme_constant_override("line_spacing",4)
    lab.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    lab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    lab.mouse_filter=Control.MOUSE_FILTER_IGNORE
    _article_column.add_child(lab)
    return lab

func _image(r:Rect2) -> TextureRect:
    var pic:=TextureRect.new()
    pic.mouse_filter=Control.MOUSE_FILTER_IGNORE
    pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    _page.add_child(pic)
    _set_rect(pic,r)
    return pic

func _flat(bg:Color,stroke:Color=Color("465268"),w:=1) -> StyleBoxFlat:
    var sty:=StyleBoxFlat.new()
    sty.bg_color=bg
    sty.border_color=stroke
    sty.set_border_width_all(w)
    sty.set_corner_radius_all(4)
    return sty

func _button(val:String,r:Rect2,cb:Callable) -> Button:
    var b:=Button.new()
    b.text=val
    b.focus_mode=Control.FOCUS_NONE
    b.add_theme_font_override("font",_font)
    b.add_theme_font_size_override("font_size",21)
    b.add_theme_color_override("font_color",IVORY)
    b.add_theme_stylebox_override("normal",_flat(Color("293447")))
    b.add_theme_stylebox_override("hover",_flat(ACCENT,MINT,2))
    b.add_theme_stylebox_override("pressed",_flat(Color("295865"),LAMP,2))
    b.add_theme_stylebox_override("disabled",_flat(Color("142735")))
    b.pressed.connect(cb)
    _page.add_child(b)
    _set_rect(b,r)
    return b

func _fit() -> void:
    var total:=get_viewport().get_visible_rect().size
    if total==_previous_size: return
    _previous_size=total
    var usable:=minf(total.x/1432.,total.y/866.)
    _page.scale=Vector2.ONE*usable
    _page.position=(total-_page.size*usable)*.5

func present(ep:int) -> void:
    if not is_node_ready() or ep<1 or ep>13: return
    _stop_media()
    _fit()
    _ep=ep
    _active=true
    _focus_print(false)
    _wall.visible=true
    _quiet=true
    _entry.clear()
    _film=REELS.card(_ep)
    for i in 3:
        _icons[i].texture=load(IMAGE % [_ep,i])
    _set_index(int(_last_leaf_by_episode.get(_ep,0)))
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    set_process(true)

func dismiss() -> void:
    if not _active: return
    _active=false
    _focus_print(false)
    _wall.visible=false
    set_process(false)
    _stop_media()
    _frame.texture=null
    for p in _icons: p.texture=null
    _entry.clear()
    dismissed.emit()

func is_active() -> bool:
    return _active

func _set_index(i:int) -> void:
    if i<0 or i>=3: return
    _stop_media()
    _index=i
    _last_leaf_by_episode[_ep]=i
    _article.scroll_vertical=0
    var page:Array=BOOK[_ep-1]
    _heading.text="潮汐图志     ·     %02d / 13" % _ep
    _title.text="第 %02d 集   ·   %s" % [_ep,page[0]]
    _stamp.text="剧情梗概"
    _caption.text=page[1]
    _mark.text="看画   %02d / 03" % (i+1)
    _essay.text=page[i+2]
    _frame.texture=_icons[i].texture
    if _poster.visible:_poster.texture=_frame.texture
    _frame.visible=true
    _media.visible=false
    _back.disabled=i==0
    _forward.disabled=i==2
    for j in 3:
        _parts[j].add_theme_stylebox_override("normal",_flat(Color("293447"),LAMP if j==i else Color("465268"),3 if j==i else 1))
        _icons[j].self_modulate=Color.WHITE if j==i else Color(.64,.72,.78)
    _note.text="← → 翻阅    ·    F 看大图    ·    Esc 返回回廊
朝向展台按 E，可单独转动这件实物。"
    _clips.visible=not _film.is_empty()
    _clips.text="光影短片   C"
    _shelf.text="本馆原创短片" if not _film.is_empty() else ("短片暂不可播放" if REELS.FILMS.has(_ep) else "本集有三幅原创版画")
    _to_print.hide()
    _strip.hide();_time_label.hide()
    _subtitle.text=""
    _subtitle.visible=false
    _sound.visible=false
    _controls(true)

func _focus_print(on:bool) -> void:
    if on and (not _active or not _mode.is_empty() or _frame.texture==null):return
    _poster.texture=_frame.texture if on else null
    _poster.visible=on
    _page.visible=not on
    # Opaque letterboxing: the gallery never bleeds through the print.
    _wall.color=Color("07141e") if on else Color("141d2ffb")

func _controls(show:bool) -> void:
    _poster_btn.visible=show
    _back.visible=show
    _forward.visible=show
    for x in _parts: x.visible=show
    for x in _icons: x.visible=show

func _step(n:int) -> void:
    _set_index(clampi(_index+n,0,2))

func _input(e:InputEvent) -> void:
    if not _active: return
    if e is InputEventKey and e.pressed and not e.echo:
        var k:int=e.physical_keycode if e.physical_keycode!=KEY_NONE else e.keycode
        match k:
            KEY_ESCAPE,KEY_TAB: dismiss()
            KEY_LEFT,KEY_A:
                if _mode.is_empty():_step(-1)
            KEY_RIGHT,KEY_D:
                if _mode.is_empty():_step(+1)
            KEY_UP,KEY_DOWN,KEY_PAGEUP,KEY_PAGEDOWN:
                if not _poster.visible:
                    var way:=1 if k in [KEY_DOWN,KEY_PAGEDOWN] else -1
                    _article.scroll_vertical+=way*(345 if k in [KEY_PAGEUP,KEY_PAGEDOWN] else 35)
            KEY_1,KEY_2,KEY_3:
                if _mode.is_empty():_set_index(k-KEY_1)
            KEY_F: _focus_print(not _poster.visible)
            KEY_C:
                if not _poster.visible:_play_reel()
            KEY_SPACE:
                if _mode=="reel":_pause_or_replay()
            KEY_M:
                if _mode=="reel":_toggle_sound()
            KEY_BACKSPACE:
                if _poster.visible:_focus_print(false)
                elif not _mode.is_empty():_set_index(_index)
        get_viewport().set_input_as_handled()
    elif e is InputEventMouseButton and e.pressed:
        if e.button_index==MOUSE_BUTTON_LEFT and _mode.is_empty():
            if _poster.visible or _frame.get_global_rect().has_point(e.position):
                _focus_print(not _poster.visible)
                get_viewport().set_input_as_handled()
        elif e.button_index==MOUSE_BUTTON_RIGHT:
            dismiss()
            get_viewport().set_input_as_handled()
        elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN or e.button_index==MOUSE_BUTTON_WHEEL_UP:
            if _article.is_visible_in_tree() and _article.get_v_scroll_bar().visible and _article.get_global_rect().has_point(e.position):
                return # native wheel scrolling, not a page turn over a long label
            if _mode.is_empty(): _step(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
            get_viewport().set_input_as_handled()

func _play_reel()->void:
    if _film.is_empty():return
    if _mode=="reel":
        _pause_or_replay()
        return
    _set_index(_index)
    _start_entry(_film.duplicate(true))

func _set_index_current()->void:
    if _active: _set_index(_index)

func _start_entry(data:Dictionary)->void:
    _entry=data
    _mode="reel"
    _article.scroll_vertical=0
    _media_ended=false
    _controls(false)
    _subtitle.visible=true
    _close.text="返回回廊   Esc"
    _poster_btn.visible=false
    _shelf.text=""
    _note.text="空格 暂停或继续   ·   M 开关声音   ·   退格 返回版画"
    _stamp.text="本馆原创   /   光影短片"
    _caption.text=String(data.source)
    _mark.text="展馆札记"
    _essay.text=String(data.essay)
    _clips.show()
    _to_print.show()
    # Only an exact entry from the compiled, three-work catalogue is playable.
    var known:Dictionary=REELS.card(_ep)
    if known.is_empty() or String(data.path)!=String(known.path):
        _reject("短片暂不可播放。");return
    var stream:=load(String(data.path)) as VideoStreamTheora
    if stream==null:_reject("没有找到这段短片。");return
    _media.stream=stream
    var dims:=Vector2(data.dimensions)
    var vector:=dims*minf(860./dims.x,484./dims.y)
    _set_rect(_media,Rect2(Vector2(430,340)-vector*.5,vector))
    _quiet=true
    _sound.visible=bool(data.get("audio",false))
    _media.volume_db=-80.
    _sound.text="开启声音   M"
    _frame.visible=false
    _media.visible=true
    _media.paused=false
    _media.play()
    if not _media.is_playing():_reject("无法播放这段视频。");return
    var dura:=_media.get_stream_length()
    if dura>0. and absf(dura*1000.-float(int(data.source_end_ms)-int(data.source_start_ms)))>240.:
        _reject("视频与标注时长不符。");return
    _strip.max_value=float(data.source_end_ms-data.source_start_ms)
    _strip.value=0.
    _strip.show();_time_label.show()
    _sync(0)
    _play_button(false,false)

func _play_button(paused:bool,ended:bool)->void:
    _clips.text=("从头播放" if ended else ("继续播放" if paused else "暂停"))+"   C"

func _pause_or_replay()->void:
    if _mode!="reel":return
    if _media_ended:
        var keep:=_entry.duplicate(true)
        _set_index(_index)
        _start_entry(keep)
    else:
        _media.paused=not _media.paused
        _play_button(_media.paused,false)
func _reject(reason:String) -> void:
    _set_index(_index)
    _note.text="仍可翻阅版画："+reason

func _stamp_time(ms:int) -> String:
    return "%02d:%02d.%03d" % [floori(ms/60000.),floori(ms/1000.)%60,ms%1000]

func _toggle_sound() -> void:
    if _mode!="reel" or _media_ended or not _sound.visible:return
    _quiet=not _quiet
    _sound.text="开启声音   M" if _quiet else "关闭声音   M"
    _media.volume_db=-80. if _quiet else -7.

func _sync(relative:int) -> void:
    if _entry.is_empty(): return
    var now:=int(_entry.source_start_ms)+relative
    var text:=""
    for cue in _entry.cues:
        if int(cue.from_ms)<=now and now<int(cue.to_ms):
            text=(String(cue.speaker)+"  /  " if not String(cue.speaker).is_empty() else "")+String(cue.text)
            break
    if _subtitle.text!=text: _subtitle.text=text
    if _strip.visible:
        _strip.value=relative
        _time_label.text=_stamp_time(relative)+"    /    "+_stamp_time(int(_strip.max_value))

func _process(_delta:float) -> void:
    _fit()
    if _mode=="reel" and not _media_ended:
        var ms:=floori(_media.stream_position*1000.)
        if ms>int(_entry.source_end_ms)-int(_entry.source_start_ms)+200:
            _end_clip()
            return
        _sync(ms)

func _end_clip() -> void:
    if _mode!="reel":return
    _media_ended=true
    if _media.is_playing():_media.stop()
    _sync(int(_strip.max_value))
    _subtitle.text="回到窗前，再看一次。"
    _play_button(false,true)
    _media.visible=false
    _frame.visible=true
    _sound.visible=false

func _stop_media() -> void:
    if _media==null: return
    _mode=""
    _media_ended=false
    _media.visible=false
    _media.paused=false
    if _media.stream!=null:
        _media.stop()
        _media.stream=null
    _media.volume_db=-80.
    _entry.clear()
