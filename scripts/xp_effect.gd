extends Control

var target: ProgressBar
var displayed := -1.0
var phase := 0.0
const BLUE := Color("#6da8ca")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	if target == null or not target.is_visible_in_tree() or get_window().mode == Window.MODE_MINIMIZED:
		return
	var current := float(target.value)
	if displayed < 0:
		displayed = current
	displayed = lerpf(displayed,current,1.0-exp(-delta*9.0))
	phase = fposmod(phase+delta*.22,1.0)
	queue_redraw()

func _draw() -> void:
	var length := maxf(0,(size.x-6)*displayed)
	if length < 1:
		return
	# All passes stay inside the XP track, leaving the glyphs legible.
	draw_rect(Rect2(3,3,length,size.y-6),Color("#213b53"))
	draw_rect(Rect2(3,3,length,size.y*.42),Color("#3d7298"))
	draw_rect(Rect2(3,3,length,1),Color("#8ab6ca"))
	draw_rect(Rect2(3,4,length,2),Color(0.58,0.82,1,0.18))
	var center := (size.x+130)*phase-65
	for i in range(-60,61,3):
		var left := clampf(center+i,3,3+length)
		var right := clampf(center+i+3,3,3+length)
		if right > left:
			var glow := BLUE.lightened(.55)
			glow.a = .23*(1-absf(i)/60.0)
			draw_rect(Rect2(left,4,right-left,size.y-8),glow)
	draw_rect(Rect2(3+length-1,4,1,size.y-8),Color(0.56,0.77,0.94,0.52))
