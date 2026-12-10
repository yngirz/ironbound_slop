extends Control

var target: ProgressBar
var art: Texture2D
var displayed := -1.0
var phase := 0.0
var fade_end := true

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func _process(delta: float) -> void:
	if target == null or not target.is_visible_in_tree() or get_window().mode == Window.MODE_MINIMIZED:
		return
	var current := float(target.value)
	if displayed < 0:
		displayed = current
	displayed = lerpf(displayed,current,1.0-exp(-delta*12.0))
	phase = fposmod(phase+delta*.34,1.0)
	queue_redraw()

func strip(start: float, length: float, tint: Color) -> void:
	var scale := art.get_width()/(size.x-4)
	var source := Rect2(start*scale,0,length*scale,art.get_height())
	draw_texture_rect_region(art,Rect2(2+start,2,length,size.y-4),source,tint)

func fade_at(x: float, length: float, tail: float) -> float:
	return smoothstep(0.0,tail,length-x) if fade_end else 1.0

func _draw() -> void:
	if art == null:
		return
	var track := size.x-4
	strip(0,track,Color(.42,.42,.49,.30))
	draw_line(Vector2(2,1),Vector2(size.x-2,1),Color("#ffe3a664"),1.0)
	draw_line(Vector2(2,size.y-2),Vector2(size.x-2,size.y-2),Color("#9a652e85"),1.0)
	var length := clampf(track*displayed,0,track)
	if length < 1:
		return
	var glow := Color("#73baff")
	if art.resource_path.ends_with("progress_stage.png"):
		glow = Color("#ff9d40")
	elif art.resource_path.ends_with("progress_abyss.png"):
		glow = Color("#bc77ff")
	var tail := minf(26.0,maxf(3.0,length*.7)) if fade_end else 0.0
	var solid := maxf(0,length-tail)
	if solid > 0:
		draw_rect(Rect2(1,0,solid+1,size.y),Color(glow,.18))
		strip(0,solid,Color.WHITE)
	for offset in range(ceili(length-solid)):
		var x := solid+offset
		var width := minf(1.0,length-x)
		var alpha := fade_at(x+width*.5,length,tail)
		draw_rect(Rect2(2+x,0,width,size.y),Color(glow,.18*alpha))
		strip(x,width,Color(1,1,1,alpha))
	for beam in range(2):
		var sweep := track*fposmod(phase+beam*.48,1.0)
		var spread := 25 if beam == 0 else 17
		for offset in range(-spread,spread,2):
			var x := clampf(sweep+offset,0,length)
			var end := clampf(sweep+offset+2,0,length)
			if end > x:
				var intensity := (.33 if beam == 0 else .19)*(1.0-absf(offset)/spread)*fade_at(x,length,tail)
				draw_rect(Rect2(2+x,3,end-x,size.y-6),Color(glow.lightened(.42),intensity))
	for index in range(5):
		var x := track*fposmod(phase*.65+index*.192,1.0)
		if x > 4 and x+4 < length:
			var sparkle := pow(.5+.5*sin(TAU*(phase*1.6+index*.47)),3)*fade_at(x,length,tail)
			var y := 3+fposmod(index*.37,1.0)*(size.y-6)
			draw_line(Vector2(x,y),Vector2(x+4,y),Color(glow.lightened(.6),sparkle*.52),1.0)
