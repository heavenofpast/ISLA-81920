extends RefCounted
## Shared contract for extended wardrobe. The original twelve scene studies stay
## separate, so changing a coat doesn't implicitly turn a seated pose upright.
const SOURCE:="res://assets/character/wardrobe_v07.json"
const POSE_SOURCE:="res://assets/character/poses_v07.json"
const ROOT:="res://assets/character/"
const POSITIONS:=["stand","sit","lean","reach","walk","kneel","step"]
var styles:Array[Dictionary]=[]
var issues:PackedStringArray=[]
var poses:Array[Dictionary]=[]

func scan_poses(path:=POSE_SOURCE)->int:
    poses.clear()
    if not FileAccess.file_exists(path):return 0
    var pack:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
    if not pack is Dictionary or not pack.get("poses") is Array:
        issues.append("Invalid pose index")
        return 0
    var seen:={}
    var safe:=RegEx.new()
    safe.compile("^[a-z0-9_]+$")
    for row:Variant in pack.poses:
        if not row is Dictionary:continue
        var key:=str(row.get("id",""))
        var src:=str(row.get("path",""))
        var kind:=str(row.get("kind",""))
        var title:=str(row.get("title","")).strip_edges()
        var support:=str(row.get("support",""))
        if not safe.search(key) or seen.has(key) or title.is_empty() or key+".glb"!=src.get_file() or src!=ROOT+key+".glb" or kind not in POSITIONS or support not in ["","isla_tea","isla_writing","isla_tide","isla_pier"] or not ResourceLoader.exists(src,"PackedScene"):
            issues.append("Invalid stance: "+key)
            continue
        seen[key]=true
        poses.append({"id":key,"title":title,"path":src,"kind":kind,"style":str(row.get("style","")),"support":support})
    return poses.size()


func scan(path:=SOURCE)->int:
    styles.clear()
    issues.clear()
    if not FileAccess.file_exists(path):return 0
    var json:=JSON.new()
    if json.parse(FileAccess.get_file_as_string(path))!=OK or not json.data is Dictionary:
        issues.append("Invalid wardrobe index")
        return 0
    var rows:Variant=json.data.get("styles",[])
    if not rows is Array:
        issues.append("Wardrobe styles are not a list")
        return 0
    var valid_id:=RegEx.new()
    valid_id.compile("^[a-z0-9_]+$")
    var ids:={}
    var files:={}
    for row:Variant in rows:
        if not row is Dictionary:
            issues.append("Invalid wardrobe row")
            continue
        var id:=str(row.get("id",""))
        var outfit_name:=str(row.get("title","")).strip_edges()
        var family:=str(row.get("family","")).strip_edges()
        var src:=str(row.get("path",""))
        var support:=str(row.get("support",""))
        if support not in ["","isla_tea","isla_writing","isla_tide","isla_pier"]:
            issues.append("Invalid support: "+id)
            continue
        var poses:Variant=row.get("compatible",[])
        var relative:=src.trim_prefix(ROOT).trim_suffix(".glb")
        if not valid_id.search(id) or not valid_id.search(relative) or src!=ROOT+relative+".glb" or outfit_name.is_empty() or family.is_empty() or ids.has(id) or files.has(src):
            issues.append("Incomplete or duplicate wardrobe style: "+id)
            continue
        if not ResourceLoader.exists(src,"PackedScene"):
            issues.append("Missing wardrobe mesh: "+id)
            continue
        if not poses is Array or poses.is_empty() or poses.any(func(p:Variant)->bool:return p not in POSITIONS):
            issues.append("Invalid pose compatibility: "+id)
            continue
        ids[id]=true
        files[src]=true
        styles.append({"id":id,"title":outfit_name,"family":family,"path":src,"compatible":poses.duplicate(),"support":support})
    return styles.size()

func fits(pose:String="")->Array[Dictionary]:
    var rows:Array[Dictionary]=[]
    for row in styles:
        if pose.is_empty() or pose in row.compatible:rows.append(row.duplicate(true))
    return rows
