extends Control

const UI = preload("res://scripts/ui_style.gd")
var crown := false
var highlighted := false
var cleared := false
var locked := false
var hardcore := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var shape := PackedVector2Array()
	var profile: Array = [[.50,.01],[.83,.13],[.98,.36],[.98,.65],[.82,.86],[.50,.99],[.18,.86],[.02,.65],[.02,.36],[.17,.13]]
	if crown:
		profile = [[0,.04],[.27,.28],[.5,0],[.73,.28],[1,.04],[.87,.76],[.71,1],[.29,1],[.13,.76]]
	for point in profile:
		shape.append(Vector2(point[0],point[1])*size)
	var shadow := PackedVector2Array()
	var inside := PackedVector2Array()
	for p in shape:
		shadow.append(p+Vector2(1.5,2))
		inside.append(size*.5+(p-size*.5)*(.76 if crown else .78))
	var gold := Color("#ffe4a0") if highlighted else Color("#bc8849")
	if hardcore:
		gold = Color("#ffb482") if highlighted else Color("#b8544a")
	draw_colored_polygon(shadow,Color("#351a14"))
	draw_colored_polygon(shape,gold)
	var center := Color("#7d203a") if not crown else Color("#9f2437")
	if hardcore:
		center = Color("#681725")
	if cleared:
		center = Color("#405e3c")
	if locked:
		center = Color("#3d2c30")
	draw_colored_polygon(inside,center)
	if not crown:
		draw_arc(size*.5, size.y*.32,0,TAU,32,gold.darkened(.17),1.2,true)
		for offset in [Vector2(0,-.37),Vector2(.37,0),Vector2(0,.37),Vector2(-.37,0)]:
			draw_circle(size*.5+offset*size,2,gold)
	if crown:
		draw_rect(Rect2(size.x*.25,size.y*.67,size.x*.5,3),gold)
		draw_circle(Vector2(size.x*.5,size.y*.49),3.7,Color("#ffcb75"))
