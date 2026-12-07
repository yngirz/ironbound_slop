extends Control

var current := false
var selected := false
var cleared := false
var locked := false
var hardcore := false

@onready var button := get_parent() as Button

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.mouse_entered.connect(queue_redraw)
	button.mouse_exited.connect(queue_redraw)
	button.focus_entered.connect(queue_redraw)
	button.focus_exited.connect(queue_redraw)

func _draw() -> void:
	var hovered := button.is_hovered() or button.has_focus()
	if current or selected or hovered:
		draw_frame(hovered)
	if locked:
		draw_lock(Vector2(size.x-7,10))
	elif cleared:
		draw_completion(Vector2(5,8))

func draw_frame(hovered: bool) -> void:
	var gold := Color("#ffdaae") if hardcore else Color("#ffecb5")
	var outline := PackedVector2Array()
	for point in [Vector2(.01,.30),Vector2(.20,.12),Vector2(.37,.10),Vector2(.50,.01),
			Vector2(.63,.10),Vector2(.80,.12),Vector2(.99,.30)]:
		outline.append(point*size)
	var fill := 1.0 if current or hovered else .6
	draw_polyline(outline,Color("#28180ee6"),5.0 if hovered else 3.8,true)
	draw_polyline(outline,Color(gold,fill),2.6 if hovered else 1.7,true)
	if hovered:
		for x in [.015,.985]:
			var start := Vector2(x,.34)*size
			var end := Vector2(x,.68)*size
			draw_line(start,end,Color("#28180ee6"),4.0,true)
			draw_line(start,end,gold,2.0,true)

func draw_completion(center: Vector2) -> void:
	var plaque := PackedVector2Array([center+Vector2(-9,-7),center+Vector2(13,-7),center+Vector2(-9,15)])
	draw_colored_polygon(plaque,Color("#253a2d"))
	plaque.append(plaque[0])
	draw_polyline(plaque,Color("#252017"),3.0,true)
	draw_polyline(plaque,Color("#aeb28a"),1.1,true)
	var check := PackedVector2Array([center+Vector2(-5,1),center+Vector2(-2,4),center+Vector2(5,-3)])
	draw_polyline(check,Color("#e9e4b7"),2.6,true)

func draw_lock(center: Vector2) -> void:
	draw_arc(center+Vector2(0,-3),4.8,PI,TAU,12,Color("#20160f"),4.0,true)
	draw_arc(center+Vector2(0,-3),4.8,PI,TAU,12,Color("#d0bd9e"),2.1,true)
	draw_rect(Rect2(center+Vector2(-8,-3),Vector2(16,13)),Color("#251b16"))
	draw_rect(Rect2(center+Vector2(-7,-2),Vector2(14,11)),Color("#a18b70"))
	draw_rect(Rect2(center+Vector2(-6,0),Vector2(12,8)),Color("#766655"))
	draw_circle(center+Vector2(0,2),1.7,Color("#241a14"))
	draw_rect(Rect2(center+Vector2(-.8,2),Vector2(1.6,4)),Color("#241a14"))
