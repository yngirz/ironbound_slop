extends Control

var angle := -.62
var energy := 0.0
var ignition := 0.0
var was_active := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func advance(delta: float, active: bool) -> void:
	if active and not was_active:
		ignition = 1.0
	was_active = active
	energy = lerpf(energy,1.0 if active else 0.0,1.0-exp(-delta*8))
	ignition = move_toward(ignition,0,delta*2.7)
	angle = fposmod(angle+delta*energy*(1.55+ignition*3.1),TAU)
	queue_redraw()

func _draw() -> void:
	var center := size*.5
	var bronze := Color("#a35c2e").lerp(Color("#f2af4d"),energy)
	var gold := Color("#e0aa63").lerp(Color("#fff0b0"),energy)
	draw_circle(center,14,Color("#351221"),true,-1.0,true)
	draw_arc(center,18,0,TAU,32,Color("#966139").lerp(Color("#eac477"),energy),1.2,true)
	draw_arc(center,16.3,0,TAU,32,Color("#f08f43",.12+energy*.37),1.0,true)
	for pair in range(2):
		var start := angle+PI*pair
		var ending := start+2.01
		var outward := Vector2.from_angle(ending)
		var tangent := Vector2(-outward.y,outward.x)
		var neck := center+outward*10.1
		draw_arc(center,10.1,start,ending,18,Color("#f68732",energy*.20),7.0,true)
		draw_arc(center,10.1,start,ending,18,bronze,3.8,true)
		draw_arc(center,9.5,start+.12,ending,18,gold,1.35,true)
		draw_colored_polygon(PackedVector2Array([neck+tangent*4.4,neck-tangent*2.1+outward*3.4,neck-tangent*2.1-outward*3.4]),gold)
		if energy > .03:
			for i in range(3):
				var ray := Vector2.from_angle(start-.26-i*.22)
				draw_circle(center+ray*(11.2+i*.9),1.30-i*.22,Color(gold,energy*(.78-i*.18)),true,-1.0,true)
	if ignition > 0.0:
		draw_arc(center,11+9*(1-ignition),0,TAU,28,Color("#ffd58c",ignition*.72),1.25,true)
	var gem := PackedVector2Array([center+Vector2(0,-3),center+Vector2(2.6,0),center+Vector2(0,3),center-Vector2(2.6,0)])
	draw_colored_polygon(gem,Color("#a13839").lerp(Color("#ffac5c"),energy))
