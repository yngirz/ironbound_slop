extends RefCounted

const FPS := 30.0
const SETTLE_TIME := .10
const RUN := [0,0,0,1,1,1,2,2,2,3,3,3]
const IDLE := [8,8,8,8,8,8,8,8,8,8,9,9,9,9,9,9,9,9,9,9]
const GUNNER_IDLE := [9,9,9,9,9,9,9,9,9,9,10,10,10,10,10,10,10,10,10,10]
const HURT := [12,12,12,13,13,13,13]
const FALL := [12,12,13,13,14,14,14,15,15,15]
const RISE := [15,14,14,14,13,13,13,13,13]
const FIRE := [7,7,7,5,6,6,8,8,8,8,4,4,4,9,9,9,9,9]
const BURST := [7,7,7,5,5,5,6,6,6,7,7,7,5,5,8,8,8,8,8,8,4,4,4,9,9,9,9]
const HEAVY := [11,11,11,11,11,11,6,6,8,8,8,8,4,4,9,9,9,9]
const THRUST := [4,5,5,5,5,5,7,7,7,8,8,8]
const SWEEP := [4,6,6,6,6,6,7,7,7,8,8,8]
const SHADOW := [11,11,5,5,5,5,7,7,7,8,8,8]
const EVADE := [10,10,10,10,10,10,10,10,7,7,7,8]

static func atlas_region(pose: int, atlas_size: Vector2) -> Rect2:
	var cell := atlas_size*.25
	var index := Vector2(pose%4,floori(pose/4.0))
	var first := (index*cell).floor()+Vector2(2,2)
	var last := ((index+Vector2.ONE)*cell).floor()-Vector2(2,2)
	return Rect2(first,last-first)

static func sample(frames: Array, elapsed: float) -> int:
	return frames[clampi(floori(elapsed*FPS+.0001),0,frames.size()-1)]

static func gunner(clock: float, running: bool, shot: float, kind: int,
		hurt: float, down: float, rise: float, settling := false, in_combat := false) -> int:
	if down >= 0:
		return sample(FALL,down)
	if in_combat and running:
		return neutral(clock,true,-1,GUNNER_IDLE,-1)
	if hurt > 0:
		return sample(HURT,.22-hurt)
	if shot > 0:
		var sequence := BURST if kind == 1 else (HEAVY if kind == 2 else FIRE)
		return sample(sequence,(.9 if kind == 1 else .6)-shot)
	return neutral(clock,running,rise,GUNNER_IDLE,4 if settling else -1)

static func assassin(clock: float, running: bool, attack: float, kind: int,
		evade: float, hurt: float, down: float, rise: float, settling := false, in_combat := false) -> int:
	if down >= 0:
		return sample(FALL,down)
	if in_combat and running:
		return neutral(clock,true,-1,IDLE,-1)
	if hurt > 0:
		return sample(HURT,.22-hurt)
	if attack > 0:
		var sequence := SHADOW if kind == 1 else (SWEEP if kind == 2 else THRUST)
		return sample(sequence,.38-attack)
	if evade > 0:
		return sample(EVADE,(.60-evade)*.7)
	return neutral(clock,running,rise,IDLE,7 if settling else -1)

static func neutral(clock: float, running: bool, rise: float, idle: Array, stop_frame: int) -> int:
	if rise >= 0 and rise < .30:
		return sample(RISE,rise)
	if stop_frame >= 0 and not running:
		return stop_frame
	var sequence := RUN if running else idle
	return sequence[posmod(floori(clock*FPS+.0001),sequence.size())]
