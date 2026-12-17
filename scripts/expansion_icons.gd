extends RefCounted

const SKILLS = preload("res://assets/expansion_skill_icons.png")
const TALENTS = preload("res://assets/expansion_talent_icons.png")
const CELL := Vector2(48,48)

static func texture(key: String) -> AtlasTexture:
	if key == "exp17_0":
		var crown := AtlasTexture.new()
		crown.atlas = preload("res://assets/expansion_bursts.png")
		crown.region = Rect2(320,800,160,160)
		return crown
	var pieces := key.trim_prefix("exp").split("_")
	var out := AtlasTexture.new()
	var index := int(pieces[1])
	if pieces[0] == "22":
		var art = preload("res://scripts/seraph_art.gd")
		out.atlas = art.FX
		out.region = art.region(art.FX,[1,5,14,4,0,7,12,2,3,15,6,13,10,0,0,0,0,0,0,13,12][index])
		out.filter_clip = true
		return out
	var is_talent := index >= 5 and index <= 12
	var column := index-5 if is_talent else (index-15 if index >= 19 else mini(index,3))
	if int(pieces[0])>=19:
		out.atlas=preload("res://assets/trio_icons.png")
		var tile=[7,6,9,0,10,1,11,2][column] if is_talent else column
		var cell=Vector2(209,209)
		out.region=Rect2(Vector2(tile%6,(int(pieces[0])-19)*2+tile/6)*cell,cell)
		out.filter_clip=true
		return out
	out.atlas = TALENTS if is_talent else SKILLS
	out.region = Rect2(Vector2(column,int(pieces[0])-12)*CELL,CELL)
	out.filter_clip = true
	return out
