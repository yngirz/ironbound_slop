extends SceneTree
func _initialize():
	for part in ["actions","wings","fx"]:
		var path: String = "res://assets/seraph_"+part+".png"
		var img := Image.load_from_file("res://art_tools/seraph_"+part+".png")
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x,y)
				if part == "fx":
					var v := maxf(c.r,maxf(c.g,c.b))
					c.a = smoothstep(.024,.23,v)
					if y > 297 and y < 313 and x > 940: c.a = 0
				else:
					var v := c.g-maxf(c.r,c.b)
					c.a = 1.0-smoothstep(.04,.44,v)
					c.g = minf(c.g,maxf(c.r,c.b))
				img.set_pixel(x,y,c)
		img.save_png(path)
	quit()