extends SceneTree
## Подготовка рисунков один раз. В редакторе и игре выбираем готовые PNG.
const ROOT: String = "res://assets/tent/"
const SOURCE: String = "res://docs/art/tent/choices/"


func _initialize() -> void:
	var patches: Image = Image.load_from_file(SOURCE + "B.png")
	_crop(patches, Rect2i(0,0,680,724), "patch1", 224)
	_crop(patches, Rect2i(680,0,1050,724), "patch2", 288)
	_crop(patches, Rect2i(1730,0,442,724), "patch3", 224)
	var beds: Image = Image.load_from_file(SOURCE + "C.png")
	var sides: Array[int] = [0,364,709,1061,1413,1774]
	for i: int in 5:
		_crop(beds, Rect2i(sides[i],0,sides[i+1]-sides[i],887), "bed%d" % (i+1), 448)
	var kit: Image = Image.load_from_file(SOURCE + "D2.png")
	_crop(kit, Rect2i(0,0,872,1024), "cloak", 192)
	_crop(kit, Rect2i(900,0,580,570), "boots", 112)
	_crop(kit, Rect2i(874,580,330,410), "bowl", 96)
	_crop(kit, Rect2i(1204,580,332,410), "cup", 80)
	var gear: Image = Image.load_from_file("res://docs/art/tent/gear.png")
	_crop(gear, Rect2i(0,0,609,724), "sack", 192)
	_crop(gear, Rect2i(609,0,502,724), "bag", 144)
	_crop(gear, Rect2i(1111,0,660,724), "shield", 192)
	_crop(gear, Rect2i(1771,0,401,724), "spear", 384)
	var straw: Image = Image.load_from_file(SOURCE + "F.png")
	for i: int in 6:
		_crop(straw, Rect2i(i%3*724, floori(i/3.0)*362,724,362), "straw%d" % (i+1), 336)
	quit()


func _crop(sheet: Image, region: Rect2i, key: String, longest: int) -> void:
	var item: Image = sheet.get_region(region)
	item = item.get_region(item.get_used_rect())
	item.fix_alpha_edges()
	var ratio: float = float(longest) / item.get_size()[item.get_size().max_axis_index()]
	item.resize(roundi(item.get_width()*ratio), roundi(item.get_height()*ratio), Image.INTERPOLATE_LANCZOS)
	item.fix_alpha_edges()
	if item.save_png(ROOT + key + ".png") != OK:
		push_error(key)
		quit(1)
