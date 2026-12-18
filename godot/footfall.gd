extends Node
## Four short procedural footfall families. No samples leave the application.
var bank:Dictionary={}
var voices:Array[AudioStreamPlayer]=[]
var phase:=0.
var prev:=Vector3.ZERO
var on_floor_last:=false
var n:=0
var rng:=RandomNumberGenerator.new()
func _ready() -> void:
    rng.seed=81920
    for i in 3:
        var v:=AudioStreamPlayer.new()
        add_child(v)
        voices.append(v)
    for key in ["wood","stone","pier","tide"]:
        bank[key]=[_synthesize(key,0),_synthesize(key,1)]

func _synthesize(key:String,foot:int) -> AudioStreamWAV:
    var w:=AudioStreamWAV.new()
    w.mix_rate=22050
    w.format=AudioStreamWAV.FORMAT_16_BITS
    var bytes:=PackedByteArray()
    var count:=int(.204*w.mix_rate)
    bytes.resize(count*2)
    var a:=0.
    var b:=0.
    var tones:Dictionary={"wood":179.,"pier":119.,"stone":272.,"tide":225.}
    var f:float=tones[key]+foot*4.
    for i in count:
        var t:=float(i)/w.mix_rate
        var u:=rng.randf_range(-1.,1.)
        a=a*.86+u*.14
        b=b*.5+u*.5
        var gate:=minf(1.,t*550.)
        var strike:float=(a*2.+b*.38)*exp(-t*36.)
        var ring:float=sin(f*TAU*t)*.23*exp(-t*32.)+sin(f*2.08*TAU*t)*.094*exp(-t*41.)
        if key=="stone":ring*=.45
        if key=="tide":strike+=b*.42*exp(-absf(t-.066)*27.)
        if key=="wood" or key=="pier":strike+=sin(f*TAU*t*.52)*.15*exp(-t*25.)
        bytes.encode_s16(i*2,clampi(int((strike+ring)*gate*25000.),-32767,32767))
    w.data=bytes
    return w
func reset(p:Vector3) -> void:
    prev=p
    phase=0.
    on_floor_last=false

func update_surface(p:Vector3,grounded:bool,key:String,speed:float) -> void:
    var advance:=Vector2(p.x-prev.x,p.z-prev.z).length()
    prev=p
    if advance>1.:
        phase=0.
        return
    if grounded:phase+=advance
    if grounded and (phase>(1.12 if speed>4. else .88) or (not on_floor_last and advance>.01)):
        phase=0.
        var v:=voices[n%3]
        v.stream=bank[key][n%2]
        v.volume_db=-18.5 if speed>4. else -21.
        v.pitch_scale=rng.randf_range(.93,1.05)
        v.play()
        n+=1
    on_floor_last=grounded

