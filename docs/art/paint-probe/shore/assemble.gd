extends SceneTree
# Координаты в пикселях относительно центра росписи. В пересечениях
# всех листов записываем одну и ту же вставку.
const GRID = {"plaza":Vector2i(-1920,-1280),"squad/land_north":Vector2i(-1920,-2048),
	"squad/land_south":Vector2i(-1920,1024),"squad/land_east":Vector2i(1536,-2048),
	"horst/land_horst":Vector2i(-4224,-2816),"edge/link":Vector2i(-768,-2816),
	"edge/ridge":Vector2i(384,-2816),"edge/woodland":Vector2i(-3072,-3584),
	"edge/grove":Vector2i(384,-3584),"convoy/ford":Vector2i(-1920,1792),
	"convoy/road":Vector2i(384,1792),"ford/brush":Vector2i(3840,-2048),
	"ford/meadow":Vector2i(3840,1024)}
const GUIDES = {"sivy":Vector2i(696,90),"olive":Vector2i(674,1730),
	"ruts":Vector2i(2340,1810),"trench":Vector2i(-510,-2660),
	"west":Vector2i(-1830,-3100),"trail":Vector2i(1370,918)}
const SIZE := Vector2i(1536,1024)
const SOURCE := "res://docs/art/paint-probe/shore/source/"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var dir: String = args[0]
	DirAccess.make_dir_recursive_absolute(dir)
	var center := Vector2i(4224,3584)
	var land := Image.create_empty(9600,7936,false,Image.FORMAT_RGB8)
	var layers: Dictionary[String,Image] = {}
	for id: String in GRID:
		var file := ProjectSettings.globalize_path("res://assets/paint_probe/"+id+".jpg")
		var original := dir.path_join("base/assets/paint_probe/"+id+".jpg")
		var tex := Image.load_from_file(original if FileAccess.file_exists(original) else file)
		tex.convert(Image.FORMAT_RGB8)
		layers[id] = tex
		land.blit_rect(tex,Rect2i(Vector2i.ZERO,tex.get_size()),center+GRID[id])
	var changed := {}
	for key: String in GUIDES:
		var at: Vector2i = center+GUIDES[key]
		var patch := land.get_region(Rect2i(at,SIZE))
		patch.save_png(dir.path_join(key+".png"))
		var path := ProjectSettings.globalize_path(SOURCE+key+".png")
		if not FileAccess.file_exists(path):
			continue
		var straw := ProjectSettings.globalize_path(SOURCE+key+"_straw.png")
		var source := straw if FileAccess.file_exists(straw) else path
		if key=="ruts":
			source = ProjectSettings.globalize_path(SOURCE+"wet.png")
		elif key=="sivy":
			source = ProjectSettings.globalize_path(SOURCE+"boot.png")
		var art := Image.load_from_file(source)
		art.convert(Image.FORMAT_RGB8)
		art.resize(SIZE.x,SIZE.y,Image.INTERPOLATE_LANCZOS)
		for y: int in SIZE.y:
			for x: int in SIZE.x:
				var a := smoothstep(0.,126.,float(mini(mini(x,SIZE.x-1-x),mini(y,SIZE.y-1-y))))
				patch.set_pixel(x,y,patch.get_pixel(x,y).lerp(art.get_pixel(x,y),a))
		land.blit_rect(patch,Rect2i(Vector2i.ZERO,SIZE),at)
		for id: String in layers:
			var offset: Vector2i = GUIDES[key]-GRID[id]
			var rect := Rect2i(offset,SIZE).intersection(Rect2i(Vector2i.ZERO,layers[id].get_size()))
			if rect.has_area():
				layers[id].blit_rect(patch,Rect2i(rect.position-offset,rect.size),rect.position)
				changed[id] = true
	if args.has("bake"):
		for id: String in changed:
			print(id)
			layers[id].save_jpg(dir.path_join(id.get_file()+".jpg"),.975)
	quit()
