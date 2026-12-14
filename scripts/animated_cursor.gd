extends Node

const FRAME_TIME := .085
const FRAMES := 12
var shapes: Dictionary = {}
var elapsed := 0.0
var frame := 0

func add_shape(shape: Input.CursorShape, texture: Texture2D, hot: Vector2i) -> void:
	var source := texture.get_image()
	source.convert(Image.FORMAT_RGBA8)
	var center := Vector2i(16,16)
	var best := -1.0
	for y in range(7,source.get_height()-3):
		for x in range(3,source.get_width()-3):
			var color := source.get_pixel(x,y)
			var score := (color.r-color.g)*color.a*(1.0-color.b)
			if score > best:
				best = score
				center = Vector2i(x,y)
	var images: Array[ImageTexture] = []
	for i in range(FRAMES):
		var image := source.duplicate() as Image
		var cycle := float(i)/FRAMES
		var glow := pow(.5+.5*cos(cycle*TAU),2)
		for y in range(source.get_height()):
			for x in range(source.get_width()):
				var color := source.get_pixel(x,y)
				if color.a < .4:
					continue
				var distance := absf(x*.72+y-fmod(cycle*(source.get_width()+source.get_height()+16),source.get_width()+source.get_height()+16)+8)
				var glint := maxf(0,1.0-distance*.28)*.58
				var ember := maxf(0,1.0-Vector2(x,y).distance_to(Vector2(center))/6.0)*glow*.42
				var bright := color.lerp(Color("#ffdf92",color.a),glint+ember*(1-glint))
				image.set_pixel(x,y,bright)
		images.append(ImageTexture.create_from_image(image))
	shapes[shape] = {"frames":images,"hot":hot}
	Input.set_custom_mouse_cursor(images[0],shape,hot)

func _process(delta: float) -> void:
	if not get_window().has_focus() or get_window().mode == Window.MODE_MINIMIZED:
		return
	elapsed += delta
	if elapsed < FRAME_TIME:
		return
	elapsed = fmod(elapsed,FRAME_TIME)
	frame = (frame+1)%FRAMES
	for shape: Input.CursorShape in shapes:
		var data: Dictionary = shapes[shape]
		Input.set_custom_mouse_cursor(data.frames[frame],shape,data.hot)

func _exit_tree() -> void:
	for shape in [Input.CURSOR_ARROW,Input.CURSOR_POINTING_HAND,Input.CURSOR_DRAG,Input.CURSOR_CAN_DROP,Input.CURSOR_MOVE,Input.CURSOR_FORBIDDEN]:
		Input.set_custom_mouse_cursor(null,shape)
