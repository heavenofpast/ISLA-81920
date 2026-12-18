extends RefCounted
const S=preload("res://assets/interface/museum_skin.gd")
const MUSIC:=[["光穿过穹顶","eternal"],["玻璃后的初遇","archive"],["光在衣褶间","silk"],["午后的薄荷","tea"],["整理好的书页","journal"],["十三道光","seasons"],["静止的星轨","orrery"],["海面上的华尔兹","carousel"],["长夜的回音","afterlight"],["暗房","reprise"]]
var owner_ui
var gallery
var tabs:Array[Button]=[]
var pages:Array[Control]=[]
var album:TextureRect
var count:Label
var arts:Array[String]=[]
var at:=0
var chosen_music:=-1
var playback:AudioStreamPlayer
var audio_label:Label
var music_chips:Array[Button]=[]
var active:=0
func build(hud)->void:
    owner_ui=hud;gallery=hud.gallery
    var panel=S.panel(hud.fog,22);hud.nav_panel=panel;panel.name="MuseumGuideV12"
    S.anchors(panel,.5,.5,.5,.5,-501,-317,501,317)
    var col=S.box(panel,true,13)
    var mast=S.box(col,false,13);S.brand(mast)
    var spring:=Control.new();spring.size_flags_horizontal=Control.SIZE_EXPAND_FILL;mast.add_child(spring)
    var resume=S.button(mast,"继续参观  Esc",gallery._set_directory.bind(false),false,34);resume.size_flags_horizontal=Control.SIZE_SHRINK_END
    S.rule(col)
    var tabs_row=S.box(col,false,7)
    for i in 4:tabs.append(S.button(tabs_row,["展馆导览","参观提示","插画图录","音乐室"][i],show_page.bind(i),i==0))
    for i in 4:
        var page=S.box(col,true,11);page.size_flags_vertical=Control.SIZE_EXPAND_FILL;page.visible=i==0;pages.append(page)
    var map=pages[0];S.caption(map,"GUIDE     /     沿崖而下",14,S.GOLD)
    hud.nav_title=S.caption(map,"展馆导览",26)
    S.caption(map,"点一个展厅直接前往，也可以沿着门外的灯慢慢走。",16,S.QUIET)
    var g=S.grid(map,5)
    hud.room_btn.resize(gallery.ROOM_ORDER.size())
    for i in [0,1,2,3,4,9,8,7,6,5]:
        var room:int=gallery.ROOM_ORDER[i]
        var b=S.button(g,"%02d   %s"%[i+1,gallery.ROOMS[room-1]],gallery._load_room.bind(room),false,52);hud.room_btn[i]=b
    S.caption(map,"上排从左向右，下排沿海岸折返。纸上艾拉就在衣装厅和温室之间。",15,S.QUIET)
    var go=S.box(map,false,7);S.button(go,"从序厅出发",gallery._load_room.bind(0));S.button(go,"退出展馆",gallery._quit_exhibit)
    var help=pages[1];S.caption(help,"FIELD NOTES     /     参观提示",14,S.GOLD);S.caption(help,"走近一点，再按键。",27)
    for pair in [["E    鉴赏","绕着人物或展品看；左键拖动旋转，滚轮拉近。"],["F    查看","读展签、看一幅画，或翻一页故事。"],["Q    操作","按物件旁的提示配茶、压印或登上摩天轮。"],["摩天轮座舱","WASD 走动，R 坐回艾拉对面，Q 或 Esc 随时下车。"],["移动与镜头","WASD 行走，Shift 加快，空格跳跃，C 切换人称，[ ] 调高度。"],["构图与藏起界面","H 隐藏，P 留影，Shift + P 保存 4K，F4 重看自己保存的构图。"]]:
        var row=S.box(help,false,14);var l=S.caption(row,pair[0],17,S.GOLD);l.custom_minimum_size.x=194;S.caption(row,pair[1],17)
    var alb=pages[2];var ar=S.box(alb,false,8);S.caption(ar,"PLATES     /     纸上艾拉",16,S.GOLD)
    count=S.caption(ar,"",15,S.QUIET);count.size_flags_horizontal=Control.SIZE_EXPAND_FILL;count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
    for wall in ["left","right"]:
        for i in range(1,5):
            var path:="res://assets/paper09/private/%s%02d.jpg"%[wall,i]
            if ResourceLoader.exists(path):arts.append(path)
    album=TextureRect.new();album.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;album.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;album.size_flags_vertical=Control.SIZE_EXPAND_FILL;alb.add_child(album)
    var actions=S.box(alb,false,8);S.button(actions,"上一幅",step.bind(-1));S.button(actions,"下一幅",step.bind(1));S.button(actions,"走到展墙",gallery._load_room.bind(10));step(0)
    if arts.is_empty():tabs[2].hide()
    var m=pages[3];S.caption(m,"LISTENING ROOM     /     81920",14,S.GOLD);S.caption(m,"在这里听一首。",26);audio_label=S.caption(m,"点一首馆内配乐开始试听。",17,S.QUIET)
    var mg=S.grid(m,2);playback=AudioStreamPlayer.new();playback.name="V12ListeningRoom";hud.add_child(playback);playback.volume_db=-6.
    for i in MUSIC.size():
        var path:="res://assets/audio/"+str(MUSIC[i][1])+".ogg"
        if ResourceLoader.exists(path):
            var chip=S.button(mg,"%02d    %s"%[i+1,MUSIC[i][0]],hear.bind(i),false,45);chip.set_meta("cue",i);music_chips.append(chip)
    playback.finished.connect(stop_music)
    var actions_music=S.box(m,false,8);S.button(actions_music,"停止试听",stop_music)
    panel.hide()
func step(dir:int)->void:
    if arts.is_empty():return
    at=posmod(at+dir,arts.size())
    album.texture=load(arts[at]);count.text="%02d    /    %02d"%[at+1,arts.size()]
func show_page(i:int)->void:
    if i!=3:stop_music()
    active=clampi(i,0,3)
    for j in pages.size():
        pages[j].visible=j==active;S.chosen(tabs[j],j==active)
func hear(i:int)->void:
    if i<0 or i>=MUSIC.size():return
    if chosen_music==i:
        playback.stream_paused=not playback.stream_paused
    else:
        var sample=load("res://assets/audio/"+str(MUSIC[i][1])+".ogg") as AudioStreamOggVorbis
        if not sample:return
        playback.stop();var copy:=sample.duplicate() as AudioStreamOggVorbis;copy.loop=false
        playback.stream=copy;playback.stream_paused=false;playback.play();chosen_music=i
    if is_instance_valid(gallery.sound):gallery.sound.set_muted(true)
    audio_label.text=("已暂停" if playback.stream_paused else "正在播放")+"   /   "+str(MUSIC[i][0])
    for b in music_chips:S.chosen(b,b.get_meta("cue")==i)
func stop_music()->void:
    if chosen_music<0:return
    playback.stop();playback.stream_paused=false;playback.stream=null;chosen_music=-1
    audio_label.text="点一首馆内配乐开始试听。"
    if is_instance_valid(gallery.sound):gallery.sound.set_muted(gallery.muted)
    for b in music_chips:S.chosen(b,false)
