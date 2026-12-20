extends SceneTree
# Экраны и точки входа в пикселях относительно центра площади.
const ENTRIES = [Vector2i(1283,-1085),Vector2i(425,-907),Vector2i(1467,-256),Vector2i(2622,-457),
	Vector2i(2099,304),Vector2i(731,1068),Vector2i(-526,621),Vector2i(-665,-1245)]
const CLOTH = [Vector2i(512,321),Vector2i(624,309),Vector2i(485,510),Vector2i(575,264),
	Vector2i(425,362),Vector2i(630,382),Vector2i(572,371)]
var dir: String
var canvas := Image.create_empty(6144,4096,false,Image.FORMAT_RGB8)
var center := Vector2i(1920,2048)

func _load(file: String) -> Image:
	var tex := Image.load_from_file(dir.path_join(file))
	tex.convert(Image.FORMAT_RGB8)
	return tex

func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
	var src := dir.path_join("../squad/")
	for k: String in ["plaza","land_east.out","land_north.out","land_south.out"]:
		var size := Vector2i(3840,2560)
		var pos := Vector2i(0,768)
		if k=="land_east.out":
			size = Vector2i(2688,4096)
			pos = Vector2i(3456,0)
		elif k!="plaza":
			size.y = 1024
			pos.y = 0 if k=="land_north.out" else 3072
		var pic := Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGB8,FileAccess.get_file_as_bytes(src.path_join(k+(".rgb" if k=="plaza" else ""))))
		canvas.blit_rect(pic,Rect2i(Vector2i.ZERO,size),pos)
	canvas.get_region(Rect2i(center+Vector2i(-1150,80),Vector2i(1536,1024))).save_png(dir.path_join("south.png"))
	canvas.get_region(Rect2i(center+Vector2i(160,-1420),Vector2i(1536,1024))).save_png(dir.path_join("north.png"))
	canvas.get_region(Rect2i(center+Vector2i(290,-700),Vector2i(1536,1024))).save_png(dir.path_join("east.png"))
	canvas.get_region(Rect2i(center+Vector2i(-80,120),Vector2i(1536,1024))).save_png(dir.path_join("spur.png"))
	canvas.get_region(Rect2i(center+Vector2i(-810,705),Vector2i(1536,1024))).save_png(dir.path_join("approach.png"))
	var atlas := Image.create_empty(1536,1024,false,Image.FORMAT_RGB8)
	for i: int in 8:
		atlas.blit_rect(canvas,Rect2i(center+ENTRIES[i]-Vector2i(192,256),Vector2i(384,512)),Vector2i(i%4*384,i/4*512))
	atlas.save_png(dir.path_join("thresholds.png"))
	var swatch := Image.create_empty(1536,1536,false,Image.FORMAT_RGB8)
	for i: int in 9:
		var j: int = mini(i,6)
		var number: int = [1,2,3,4,5,7,8][j]
		var piece := _load("../squad/shell%d.out.jpg"%number)
		swatch.blit_rect(piece,Rect2i(CLOTH[j]-Vector2i(256,256),Vector2i(512,512)),Vector2i(i%3*512,i/3*512))
	swatch.save_png(dir.path_join("cloth.png"))
	quit()
