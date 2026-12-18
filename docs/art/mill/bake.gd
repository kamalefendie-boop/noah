extends SceneTree
## Запекание утверждённых образцов в периодические игровые материалы.
const SWATCHES: Dictionary = {
	"rubble": Rect2i(86,534,360,360),
	"oak": Rect2i(476,540,355,350),
	"shingle": Rect2i(859,543,361,361),
	"pine": Rect2i(477,121,354,350),
	"boards": Rect2i(1244,111,346,312)
}


func _initialize() -> void:
	var atlas: Image = Image.load_from_file("res://docs/art/mill/02-materials.png")
	for key: String in SWATCHES:
		var tile: Image = atlas.get_region(SWATCHES[key])
		var soften: bool = key in ["rubble","shingle"]
		var blur: Image = tile.duplicate()
		blur.resize(7,7,Image.INTERPOLATE_LANCZOS)
		blur.resize(tile.get_width(),tile.get_height(),Image.INTERPOLATE_CUBIC)
		var w: int = tile.get_width() - 24
		var h: int = tile.get_height() - 24
		for y: int in tile.get_height():
			for x: int in tile.get_width():
				var c: Color = tile.get_pixel(x,y)
				if soften:
					var avg: Color = blur.get_pixel(x,y)
					c = Color(.43,.354,.267) + (avg-Color(.43,.354,.267))*.36 + (c-avg)*.72
				c.a = 1.
				tile.set_pixel(x,y,c)
		# Сводим границы внахлёст до увеличения, включая четыре угла.
		for y: int in tile.get_height():
			for x: int in 24:
				tile.set_pixel(x,y,tile.get_pixel(x+w,y).lerp(tile.get_pixel(x,y),smoothstep(0,23,x)))
		for y: int in 24:
			for x: int in w:
				tile.set_pixel(x,y,tile.get_pixel(x,y+h).lerp(tile.get_pixel(x,y),smoothstep(0,23,y)))
		var result: Image = tile.get_region(Rect2i(0,0,w,h))
		result.resize(1024,1024,Image.INTERPOLATE_LANCZOS)
		if result.save_png("res://assets/mill/"+key+".png") != OK:
			quit(1)
			return
	quit()
