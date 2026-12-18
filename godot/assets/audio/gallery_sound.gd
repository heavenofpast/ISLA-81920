extends Node3D
## Offline exhibition score. Three anchors remain in the shared physical scene.
## Usage: add_child(sound); sound.set_room(1); sound.set_studio(true/false).
## Day/night changes never restart the current track. Fades are linear in amplitude.

const DIRECTORY := "res://assets/audio/"
const SCORES := ["", "eternal", "archive", "silk", "tea", "journal", "seasons", "orrery", "carousel", "afterlight"]
const FADE_TIME := 1.85
const SILENT := -80.0

var room_id := 1
var muted := false
var studio := false
var quiet_weight := 0.0
var terminal_quiet := true
var shelter_duck := 0.0
var _players := {}
var _resume := {}
var _level := {}
var _wanted := {}
var _crossfade := {}
var _elapsed := 0.0
var _fade_time := FADE_TIME

func _ready() -> void:
    set_process(false)
    _mix()

func set_room(next_room: int) -> void:
    if next_room < 1 or next_room >= SCORES.size():
        return
    if room_id == next_room and not _wanted.is_empty():
        return
    room_id = next_room
    if is_node_ready():
        _mix()

func set_studio(active: bool) -> void:
    if active == studio:
        return
    studio = active
    if is_node_ready():
        _mix()

func set_muted(quiet: bool) -> void:
    if muted == quiet:
        return
    muted = quiet
    if is_node_ready():
        _mix(0.16 if quiet else 0.58)

# Scores give way to the sea along the low eastern bluff. This only
# adjusts levels: no music track restarts and the listener still has M.
func set_quiet_weight(value:float) -> void:
    var weight:=clampf(value,0.,1.)
    if is_equal_approx(weight,quiet_weight):return
    quiet_weight=weight
    for cue in _players:
        _apply_gain(cue,float(_level.get(cue,0.)))

func set_terminal_quiet(quiet:bool)->void:
    if quiet==terminal_quiet:return
    terminal_quiet=quiet
    # A mix change only in room 09. Never change the physical muffling of
    # room 08 on return, unmute M, or restart the shared tide player.
    if is_node_ready() and room_id==9 and not studio and not muted:
        _mix(.32)

func set_shelter_duck(value:float)->void:
    var weight:=clampf(value,0.,1.)
    if is_equal_approx(weight,shelter_duck):return
    shelter_duck=weight
    for cue in _players:
        _apply_gain(cue,float(_level.get(cue,0.)))

func _apply_gain(cue:String, gain:float) -> void:
    if not studio and cue in ["seasons","orrery"]:gain*=db_to_linear(-11.*shelter_duck)
    var voice:Variant=_players[cue]
    if not studio and cue=="carousel":gain*=lerpf(1.,.055,quiet_weight)
    elif not studio and cue=="tide":gain*=lerpf(1.,.62,quiet_weight)
    voice.volume_db=linear_to_db(maxf(gain,.0001))

func toggle_mute() -> bool:
    set_muted(not muted)
    return muted

func _start(cue: String) -> void:
    var resource_name := "tide" if cue == "curtain" else ("glasshouse" if cue == "rill" else cue)
    var source := DIRECTORY + resource_name + ".ogg"
    if not ResourceLoader.exists(source):
        push_warning("Missing exhibition sound: " + source)
        return
    var music := load(source) as AudioStreamOggVorbis
    if music == null:
        push_warning("Invalid exhibition sound: " + source)
        return
    music.loop = true
    music.loop_offset = 0.0
    var player: Variant
    if cue == "pendulum":
        var clock := AudioStreamPlayer3D.new()
        clock.unit_size = 3.0
        clock.max_distance = 28.0
        clock.max_db = -4.0
        clock.position = Vector3(0, 23.81, 7.15)
        player = clock
    elif cue=="curtain" or cue=="rill":
        var local:=AudioStreamPlayer3D.new()
        local.unit_size=4.5 if cue=="curtain" else 3.8
        local.max_distance=9.3 if cue=="curtain" else 10.6
        local.max_db=-7.5
        # The visual baffles end at x=-13.7. Wave wash is audible
        # several paces before the vista opens; no layer in the studio.
        local.position=Vector3(-18.6,5.78,87.8) if cue=="curtain" else Vector3(-13.7,11.72,26.02)
        player=local
    else:
        player = AudioStreamPlayer.new()
    player.name = "Cue_" + cue
    player.stream = music
    player.volume_db = SILENT
    add_child(player)
    var offset := 3.7 if cue=="curtain" else (6.37 if cue=="rill" else 0.)
    player.play(fposmod(float(_resume.get(cue,offset)),maxf(music.get_length(),0.1)))
    _players[cue] = player
    _level[cue] = 0.0

func _mix(seconds := FADE_TIME) -> void:
    _wanted.clear()
    if not muted:
        if studio:
            _wanted["reprise"] = db_to_linear(-4.0)
        else:
            _wanted[SCORES[room_id]] = db_to_linear(-4.0)
            match room_id:
                1: _wanted["pendulum"] = db_to_linear(-4.0)
                4: _wanted["glasshouse"] = db_to_linear(-6.0)
                8: _wanted["tide"] = db_to_linear(-6.0)
                9:
                    # Continue the existing sea recording, including when
                    # arriving directly through the floor directory or lift.
                    _wanted["tide"] = db_to_linear(-5.4 if terminal_quiet else -10.4)
                    _wanted["afterlight"] = db_to_linear(-13.4 if terminal_quiet else -4.0)
            if room_id in [4,5]: _wanted["rill"] = db_to_linear(-8.2)
            if room_id == 7: _wanted["curtain"] = db_to_linear(-8.0)
    for cue in _wanted:
        if not _players.has(cue):
            _start(cue)
    _crossfade = _level.duplicate()
    _elapsed = 0.
    _fade_time = seconds
    set_process(true)

func _process(delta: float) -> void:
    _elapsed = minf(_elapsed + delta, _fade_time)
    var progress := smoothstep(0., _fade_time, _elapsed)
    for cue in _players.keys():
        var voice: Variant = _players[cue]
        var target := float(_wanted.get(cue, 0.0))
        var gain := lerpf(float(_crossfade.get(cue, 0.0)), target, progress)
        _level[cue] = gain
        _apply_gain(cue,gain)
        if _elapsed >= _fade_time and target == 0.0:
            _resume[cue] = fposmod(voice.get_playback_position(), maxf(voice.stream.get_length(), 0.1))
            voice.stop()
            voice.stream=null
            voice.queue_free()
            _players.erase(cue)
            _level.erase(cue)
    if _elapsed >= _fade_time:
        set_process(false)

func shutdown() -> void:
    set_process(false)
    for cue in _players.keys():
        var voice: Variant = _players[cue]
        if is_instance_valid(voice):
            voice.stop()
            voice.stream = null
    _players.clear()
    _level.clear()
    _wanted.clear()
    _crossfade.clear()

func _exit_tree() -> void:
    # The normal window/menu path already shuts down and drains the mixer.
    # A forced host close may bypass both paths while the last note is live.
    if _players.is_empty():return
    shutdown()
    OS.delay_msec(125)
