extends RefCounted

const FPS := 30.0
const ANCHORS := [
	Vector2(170,276),Vector2(475,278),Vector2(788,273),Vector2(1096,272),
	Vector2(177,594),Vector2(470,595),Vector2(774,594),Vector2(1092,594),
	Vector2(160,901),Vector2(473,901),Vector2(774,901),Vector2(1087,901),
	Vector2(158,1220),Vector2(467,1220),Vector2(777,1220),Vector2(1092,1220)
]
const FLIGHT := [0,0,0,0,0,0,1,1,1,1,1,1,2,2,2,2,2,2,3,3,3,3,3,3,2,2,2,2,1,1,1,1]
const IDLE := [8,8,8,8,8,8,8,8,8,8,8,8,9,9,9,9,9,9,9,9,9,9,9,9]
const BOLT := [4,4,5,5,5,6,6,6,6,6,7,7,7,8,8]
const LIGHT := [4,4,4,5,5,5,5,5,6,6,6,6,6,6,7,7,7,7,8,8,8]
const HEAL := [10,10,10,10,10,10,11,11,11,11,11,11,11,11,11,10,10,10,8,8,8]
const HURT := [12,12,12,13,13,13,8]
const FALL := [12,12,13,13,14,14,14,15,15,15]
const RISE := [15,14,14,14,13,13,8,8,8]

static func atlas_region(pose: int, atlas_size: Vector2) -> Rect2:
	var cell := atlas_size*.25
	var index := Vector2(pose%4,floori(pose/4.0))
	var first := (index*cell).floor()+Vector2(2,2)
	var last := ((index+Vector2.ONE)*cell).floor()-Vector2(2,2)
	return Rect2(first,last-first)

static func sample(frames: Array, elapsed: float) -> int:
	return frames[clampi(floori(elapsed*FPS+.0001),0,frames.size()-1)]

static func frame(clock: float, flying: bool, cast: float, cast_kind: int, hurt: float,
		down_age: float, rise_age: float) -> int:
	if down_age >= 0:
		return sample(FALL,down_age)
	if hurt > 0:
		return sample(HURT,.22-hurt)
	if cast > 0:
		if cast_kind == 6:
			return sample(BOLT,.48-cast)
		return sample(LIGHT if cast_kind == 5 else HEAL,.7-cast)
	if rise_age >= 0 and rise_age < .30:
		return sample(RISE,rise_age)
	var sequence := FLIGHT if flying else IDLE
	return sequence[posmod(floori(clock*FPS+.0001),sequence.size())]
