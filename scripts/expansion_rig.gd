extends RefCounted

const N = preload("res://scripts/expansion_catalog.gd")
const CELL := Vector2(184,120)
const IDLE := 0
const STRIDE := [1,2,3,0]
const HIT := 4
const DOWN := 5
const RELEASE := 9
const CONTACT_TIMES := [.34,.55,.76,.32,.32,.52,.40,.48,.50,.34,.47,.64,.27,.27,.24,.40,.40,.35,.32,.32,.67, 0.42, 0.48, 0.5, 0.42, 0.48, 0.5, 0.42, 0.48, 0.5]
const SHOT_HEROES := [N.WITCH,N.GUIDE,N.ARCHIVIST,N.MOTH, 20, 21]
const SHOT_SPEED := [440.0,410.0,460.0,0.0,610.0,0.0,380.0, 0, 510, 470]
# Atlas points on the release cel. Positions correspond to the hand, staff, book or card.
const MUZZLES := [Vector2(149,48),Vector2(161,40),Vector2(145,43),Vector2.ZERO,Vector2(139,50),Vector2.ZERO,Vector2(133,42), Vector2.ZERO,Vector2(155,35),Vector2(110,11)]

static func scale_for(hero: int) -> float:
	if hero>=19:return [63.0,60.0,61.0][hero-19]/[109.0,105.0,104.0][hero-19]
	return (74.0 if hero in [N.EXECUTIONER,N.QUEEN,N.MOTH] else 68.0)/CELL.y

static func muzzle(hero: int, x: float) -> Vector2:
	return Vector2(x,101.0)+(MUZZLES[hero-N.FIRST]-Vector2(CELL.x*.5,CELL.y))*scale_for(hero)

static func flight(hero: int, from: Vector2, to: Vector2) -> float:
	if absf(to.x-from.x) < 9.0:
		return .035
	return clampf(from.distance_to(to)/SHOT_SPEED[hero-N.FIRST],.035,.33)

static func action_pose(elapsed: float, duration: float, kind: int) -> float:
	var contact: float = .20*duration/.72 if kind < 0 else CONTACT_TIMES[kind-N.FIRST*3]
	if elapsed < contact:
		return 6.0+3.0*elapsed/contact
	var hold := .11*duration/.72 if kind < 0 else (.11 if kind != 49 else .28)
	return 9.0+2.99*smoothstep(contact+hold,duration+.04,elapsed)
