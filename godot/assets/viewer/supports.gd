extends Node3D
## Supports for isolated static poses only. The gallery's timber, cushions,
## stone and rail are baked into much larger MultiMesh batches, so a cut-down
## stand uses the same material colours, height and contact locations here.
## Coordinates are metres in the unscaled, forward = -Z, figure's space.

var envelope:=AABB()
var parts:Array[MeshInstance3D]=[]
var palette:Dictionary={}
var title:=""
const U:=Vector3.UP
const WOOD:="925937"
const NUT:="67422e"
const GOLD:="ba8c55"
const BRASS:="c0945e"
const STEEL:="3e5671"

func assemble(tag:String)->void:
    name="PortraitSupport"
    match tag:
        "isla_tea":
            title="茶椅"
            _seat("568778")
        "isla_tea_seated":
            title="茶桌椅"
            _seat("568778")
            _tea_table()
        "isla_writing":
            title="写字桌椅"
            _seat("60776f")
            _desk()
        "isla_pier":
            title="木栏"
            _rail()
        "isla_tide":
            title="低台"
            _plinth()

func _mat(hex:String)->StandardMaterial3D:
    if not palette.has(hex):
        var m:=StandardMaterial3D.new()
        m.albedo_color=Color(hex)
        m.metallic=.43 if hex in [GOLD,BRASS,STEEL] else .0
        m.roughness=.45 if m.metallic>.0 else .83
        palette[hex]=m
    return palette[hex]

func _piece(geometry:PrimitiveMesh,t:Transform3D,hex:String)->void:
    var p:=MeshInstance3D.new()
    geometry.material=_mat(hex)
    p.mesh=geometry
    p.transform=t
    p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(p)
    var box:=t*geometry.get_aabb()
    envelope=box if parts.is_empty() else envelope.merge(box)
    parts.append(p)

func _box(pos:Vector3,size:Vector3,hex:String)->void:
    var mesh:=BoxMesh.new()
    mesh.size=size
    _piece(mesh,Transform3D(Basis.IDENTITY,pos),hex)

func _rod(a:Vector3,b:Vector3,r:float,hex:String,r2:=0.)->void:
    var mesh:=CylinderMesh.new()
    mesh.height=a.distance_to(b)
    mesh.bottom_radius=r
    mesh.top_radius=r2 if r2>0. else r
    mesh.radial_segments=18
    mesh.rings=1
    var basis:=Basis(Quaternion(U,(b-a).normalized()))
    _piece(mesh,Transform3D(basis,(a+b)*.5),hex)

func _seat(cushion:String)->void:
    # Matching 04/05 pads at y=.4573/.4613, without the backrest across the ponytails.
    _box(Vector3(0,.392,0),Vector3(.52,.068,.42),WOOD)
    var pad:=SphereMesh.new()
    pad.radial_segments=36
    pad.rings=15
    # Room-matched sizes. The rim just touches the hem, avoiding a band
    # through the fabric when the camera is low and behind the chair.
    var tea:=cushion=="568778"
    var pad_size:=Vector3(.438,.072,.414) if tea else Vector3(.424,.076,.414)
    var pad_y:=.4213 if tea else .4233
    _piece(pad,Transform3D(Basis.from_scale(pad_size),U*pad_y),cushion)
    for s:float in [-1.,1.]:
        for d:float in [-1.,1.]:
            var foot:=Vector3(.245*s,0.,.20*d)
            var top:=Vector3(.221*s,.40,.172*d)
            _rod(foot+U*.009,top,.0215,NUT)
            _rod(foot+U*.001,foot+U*.029,.024,GOLD)
        _box(Vector3(s*.23,.352,0),Vector3(.021,.029,.343),NUT)
        _box(Vector3(0,.352,s*.175),Vector3(.435,.029,.021),NUT)

func _tea_table()->void:
    # Only the seated asset needs this removable tabletop. Its cup is part
    # of the figure; here we reproduce just the table and the shallow saucer.
    const Y:=.728
    const D:=.497
    const L:=.713
    const EDGE:=-.256
    const SAUCER_Z:=-.286
    var center:=Vector3(0,Y,EDGE-D*.5)
    _box(center-U*.024,Vector3(L,.048,D),"ba8459")
    for side:float in [-1.,1.]:
        var foot:=center+Vector3(side*.321,-Y,0)
        for end:float in [-1.,1.]:
            _rod(foot+Vector3(0,.011,end*.202),foot+Vector3(0,Y-.043,end*.181),.018,NUT)
        _rod(foot+Vector3(0,.225,-.190),foot+Vector3(0,.225,.19),.015,GOLD)
    var porcelain:="eee1c7"
    _rod(Vector3(0,Y,SAUCER_Z),Vector3(0,.7325,SAUCER_Z),.026,porcelain)
    _rod(Vector3(0,.7325,SAUCER_Z),Vector3(0,.742,SAUCER_Z),.036,porcelain,.043)
    _rod(Vector3(0,.742,SAUCER_Z),Vector3(0,.74456,SAUCER_Z),.043,porcelain,.033)

func _desk()->void:
    # The inked sheet is part of the GLB: z -.576 to -.280, y .757 to .760.
    # Only a compact desk is needed. Keep the real y .756 and near edge -.173.
    const Y:=.756
    const D:=.481
    const W:=.714
    var top:=Vector3(0,Y,-.173-D*.5)
    _box(top-U*.025,Vector3(W,.050,D),"b87955")
    for s:float in [-1.,1.]:
        _box(top+Vector3((W*.5-.008)*s,-.036,0),Vector3(.022,.022,D),NUT)
        _box(top+Vector3(0,-.036,(D*.5-.008)*s),Vector3(W,.022,.022),NUT)
        # A slender side trestle keeps the portrait legible through the legs.
        var p:=Vector3(.306*s,0,top.z)
        for d:float in [-1.,1.]:
            var foot:=p+Vector3(.018*s,.0,.195*d)
            _rod(foot+U*.006,p+Vector3(0,Y-.046,.157*d),.018,NUT,.022)
            _rod(foot,foot+U*.035,.021,GOLD)
        _rod(p+Vector3(0,.19,-.186),p+Vector3(0,.19,.186),.012,NUT)

func _rail()->void:
    # The real promenade top lies at .995, z -.455 to -.355.
    var hand:=Vector3(0,.995,-.405)
    _box(hand-U*.031,Vector3(.806,.062,.084),"583d33")
    for edge:float in [-1.,1.]:
        _box(hand+Vector3(0,-.031,edge*.044),Vector3(.806,.062,.004),"f5c379")
        _box(hand+Vector3(0,-.031,edge*.048),Vector3(.806,.062,.004),"805239")
    _box(hand-U*.051,Vector3(.860,.048,.117),"805239")
    for s:float in [-1.,1.]:
        _rod(hand+Vector3(-.408,-.025,s*.046),hand+Vector3(.408,-.025,s*.046),.018,"b78262")
        _rod(hand+Vector3(-.401,-.063,s*.041),hand+Vector3(.401,-.063,s*.041),.007,BRASS)
        var leg:=Vector3(s*.342,0,-.405)
        _rod(leg+U*.002,leg+U*.058,.062,BRASS)
        _rod(leg+U*.041,leg+U*.937,.034,STEEL,.029)
        _rod(leg+U*.923-U*.031,leg+U*.954,.046,BRASS)

func _plinth()->void:
    # Cropped 09 bench. A character rotated 90 degrees maps local +Z to +X.
    var p:=Vector3(0,0,.1525)
    _box(p+U*.187,Vector3(.722,.373,.553),"1c3046")
    _box(p+U*.367,Vector3(.774,.017,.623),"f5c379")
    _box(p+U*.4175,Vector3(.827,.085,.675),"f4efe2")
    _box(p+Vector3(0,.407,-.339),Vector3(.809,.017,.008),"ffd292")

func show_clay(enabled:bool,clay:Material)->void:
    for p in parts:
        p.material_override=clay if enabled else null
