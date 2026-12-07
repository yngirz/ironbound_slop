extends RefCounted

const FPS := 30.0
const SWING_DURATION := .48
const HURT_DURATION := .18
enum {SWORD, BASH, LUNGE}
const ANCHORS := [
	Vector2(164,263),Vector2(475,272),Vector2(794,270),Vector2(1109,270),
	Vector2(157,578),Vector2(477,578),Vector2(789,578),Vector2(1111,579),
	Vector2(158,882),Vector2(476,882),Vector2(789,882),Vector2(1107,882),
	Vector2(158,1189),Vector2(477,1189),Vector2(794,1191),Vector2(1105,1191)
]
const MOTION_ANCHORS := [
	Vector2(224,382),Vector2(669,383),Vector2(1100,382),Vector2(1546,380),
	Vector2(222,820),Vector2(669,820),Vector2(1086,820),Vector2(1552,820)
]
const RUN := [0,0,0,1,1,2,2,2,3,3,3,3]
const SWING := [17,17,4,4,5,18,6,6,19,19,7,7,23,23,8]
const SHIELD_BASH := [20,20,10,11,11,21,21,10,10,20,20,23,23,8,8]
const LUNGING_SWING := [16,1,2,17,4,18,6,6,6,19,19,7,23,23,8]
const HURT := [12,22,22,13,13,23]
const FALL := [12,12,13,13,14,14,14,15,15,15]
const RISE := [15,14,14,14,13,13,8,8,8]
const GUARD := [20,20,10,11,11,11,10,10,10,10,10,10]
const IDLE := [8,8,8,8,8,8,8,8,8,8,8,8,9,9,9,9,9,9,9,9,9,9,9,9]

static func pose_at(frames: Array, elapsed: float) -> int:
	return frames[clampi(floori(elapsed*FPS+.0001),0,frames.size()-1)]

static func loop_at(frames: Array, elapsed: float) -> int:
	return frames[posmod(floori(elapsed*FPS+.0001),frames.size())]

static func atlas_region(pose: int, atlas_size: Vector2) -> Rect2:
	var cell := atlas_size*.25
	var source := Rect2(Vector2(pose%4,floori(pose/4.0))*cell,cell).grow(-2)
	if pose == 6:
		source.size.x += 17
	return source

static func motion_region(pose: int, atlas_size: Vector2) -> Rect2:
	var cell := atlas_size/Vector2(4,2)
	return Rect2(Vector2(pose%4,floori(pose/4.0))*cell,cell).grow(-2)

static func frame(clock: float, walking: bool, swing: float, hurt: float, ward: float,
		ward_age: float, down_age: float, rise_age: float, attack := SWORD) -> int:
	if down_age >= 0:
		return pose_at(FALL,down_age)
	if swing > 0:
		return pose_at([SWING,SHIELD_BASH,LUNGING_SWING][attack],SWING_DURATION-swing)
	if hurt > 0:
		return pose_at(HURT,HURT_DURATION-hurt)
	if rise_age >= 0 and rise_age < .30:
		return pose_at(RISE,rise_age)
	if ward > 0 and not walking:
		return loop_at(GUARD,ward_age)
	return loop_at(RUN if walking else IDLE,clock)
