extends RefCounted
## These three files are entirely original to this exhibition.
const FOLDER := "res://assets/memories/reels/"
const FILMS := {
    3:{
        "source":"窗影落在两杯之间","essay":"窗杆的影子从两只杯子之间慢慢挪开。回到温室的对坐位，还能再见这组杯沿和窗框。",
        "source_end_ms":10500,
        "cues":[[1250,4380,"窗格的影子慢慢移过桌面。"],[5700,9850,"两只杯子都摆好了，对面的位子还空着。"]]},
    8:{
        "source":"照亮水的一瞬","essay":"亮点从海岸升起，水面比天空晚一点暗下来。转回实体小室，可以看见焰心装置的线是怎么伸出的。",
        "source_end_ms":12000,
        "cues":[[1170,3820,"焰火先把天空照亮。"],[5950,11120,"焰火落下去，水上的亮纹还没有散。"]]},
    13:{
        "source":"远处的圆心","essay":"前景玻璃不动，轮架与它错开。沿遮光坡道穿过摄影棚，之后在海边能绕到真正的大轮下面。",
        "source_end_ms":11000,
        "cues":[[1190,4770,"隔着窗格，能看见向前转的轮。"],[6850,10400,"再往前走，转动的不再是画里的轮。"]]}
}

static func card(ep:int)->Dictionary:
    if not FILMS.has(ep):return {}
    var p:String=FOLDER+("v07_fold_%02d.ogv"%ep)
    if not ResourceLoader.exists(p,"VideoStreamTheora"):return {}
    var data:Dictionary=FILMS[ep].duplicate(true)
    var cues:Array[Dictionary]=[]
    for q in data.cues:cues.append({"from_ms":q[0],"to_ms":q[1],"speaker":"","text":q[2]})
    data.cues=cues
    data["dimensions"]=Vector2i(960,540)
    data["source_start_ms"]=0
    data["path"]=p
    data["kind"]="ogv"
    data["audio"]=true
    return data
