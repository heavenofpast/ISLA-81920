extends RefCounted
## One accessible station coach plus an independently turning empty stock wheel.
const SPEED:=4.65
const RAMP:=2.2
const LAP:=360./SPEED+RAMP
const BOARD:=2.48
const EXIT:=2.15
var outer_phase:=0.
var phase:=0.
var lap_start:=0.
var elapsed:=0.
var mode:=0
var cabin:=24
var requested_exit:=false

func begin()->void:
    mode=3
    elapsed=0.
    phase=0.
    lap_start=0.
    requested_exit=false

func reset()->void:
    mode=0
    elapsed=0.
    phase=0.
    requested_exit=false

func aligned()->bool:return mode!=3

func edge_progress()->float:
    if mode==2:return clampf(elapsed/BOARD,0.,1.)
    if mode==5:return clampf(elapsed/EXIT,0.,1.)
    return 0.

func door_amount()->float:
    match mode:
        2:return smoothstep(0.,.51,elapsed)*(1.-smoothstep(1.95,BOARD,elapsed))
        4:return smoothstep(0.,.34,elapsed)*(1.-smoothstep(.74,1.20,elapsed))
        5:return 1.-smoothstep(1.54,EXIT,elapsed)
    return 0.

func _distance(t:float)->float:
    var a:=clampf(t,0.,LAP)
    if a<RAMP:return .5*SPEED*a*a/RAMP
    if a>LAP-RAMP:return 360.-.5*SPEED*(LAP-a)*(LAP-a)/RAMP
    return SPEED*(a-.5*RAMP)

func tick(dt:float)->bool:
    outer_phase+=SPEED*dt
    if mode==0:return false
    elapsed+=dt
    match mode:
        2:
            if elapsed>=BOARD:
                elapsed-=BOARD
                mode=3
        3:
            phase=_distance(elapsed)
            if elapsed>=LAP:
                elapsed-=LAP
                phase=360.
                mode=4
        4:
            if elapsed>=1.2:
                mode=3
                elapsed=0.
                phase=0.
        5:
            if elapsed>=EXIT:return true
    return false

