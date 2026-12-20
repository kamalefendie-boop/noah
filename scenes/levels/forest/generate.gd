extends SceneTree
## Запуск из корня проекта с --headless -s res://scenes/levels/forest/generate.gd
const Atlas = preload("res://scenes/levels/forest/atlas.gd")
const MAP := "res://docs/art/ground/ground_layout.json"
const DEST := "res://scenes/levels/forest/forest_layout.json"
const SEED := 409
var state: int = SEED
var zones: Array[PackedVector2Array] = []
var avoid: Array[PackedVector2Array] = []
var lines: Array[PackedVector2Array] = []
var widths: Array[float] = []
var occupied: Dictionary[Vector2i,float] = {}
var rows: Array[Dictionary] = []


func _initialize() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP))
	for region: Dictionary in layout.regions:
		var polygon := _points(region.polygon)
		if region.id.begins_with("forest"):
			zones.append(polygon)
		else:
			avoid.append(polygon)
	for path: Dictionary in layout.paths:
		lines.append(_points(path.points))
		widths.append(path.width*.5)
	var size := Vector2i(layout.world_size[0],layout.world_size[1])
	var forest: Dictionary[Vector2i,bool] = {}
	for y: int in size.y:
		for x: int in size.x:
			var p := Vector2(x+.5,y+.5)
			if _inside(p,zones) and not _inside(p,avoid) and not _path(p):
				forest[Vector2i(x,y)] = true
	var candidates: Array[Vector2i] = []
	var limits: Dictionary[Vector2i,int] = {}
	for y: int in size.y:
		for x: int in size.x:
			var cell := Vector2i(x,y)
			var point := Vector2(cell)+Vector2.ONE*.5
			if _inside(point,avoid) or _path(point):
				continue
			var edge := _distance(cell,forest,size)
			if edge>=-2:
				candidates.append(cell)
				limits[cell] = edge
	for i: int in range(candidates.size()-1,0,-1):
		var j := int(_r()*(i+1))
		var tmp: Vector2i = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp
	for cell: Vector2i in candidates:
		var depth: int = limits[cell]
		if depth<1:
			continue
		var deep: bool = depth>=7
		var chance := .15 if deep else .101+.007*depth
		if _r()<chance:
			var species := 0 if deep or _r()<.24 else (1 if _r()<.56 else 2)
			_place(cell,species,2. if species==0 else 1.53)
	for cell: Vector2i in candidates:
		var depth: int = limits[cell]
		if depth<0:
			if _r()<.23:
				_place(cell,3 if _r()<.38 else 4,.74)
		elif _r()<(.16 if depth>6 else .31):
			var pick := _r()
			var kind := 4
			if pick<.115:
				kind = 6
			elif pick<.18:
				kind = 7
			elif pick<.29:
				kind = 5
			elif pick<.55:
				kind = 3
			elif pick<.68:
				kind = 2
			_place(cell,kind,[0.,0.,1.16,.83,.44,.69,1.25,.88][kind])
	_thin(layout)
	var file := FileAccess.open(DEST,FileAccess.WRITE)
	file.store_line("[")
	for i: int in rows.size():
		file.store_line(" "+JSON.stringify(rows[i],"",false)+("," if i+1<rows.size() else ""))
	file.store_line("]")
	file.close()
	print(rows.size()," растений и камней, зерно ",SEED)
	quit()


func _r() -> float:
	state = (state*48271)%2147483647
	return float(state)/2147483647.


func _place(cell: Vector2i,kind: int,radius: float) -> void:
	for y: int in range(cell.y-4,cell.y+5):
		for x: int in range(cell.x-4,cell.x+5):
			var key := Vector2i(x,y)
			if occupied.has(key) and cell.distance_to(key)<radius+occupied[key]:
				return
	var angle: float = [6.,8.,12.,16.,18.,18.,29.,20.][kind]
	rows.append({"type":Atlas.KINDS[kind],"variant":int(_r()*2.),"cell":[cell.x,cell.y],
			"rotation":roundi((_r()*2.-1.)*angle),"scale":snappedf(.93+.13*_r(),.01)})
	occupied[cell] = radius


func _distance(cell: Vector2i,forest: Dictionary[Vector2i,bool],size: Vector2i) -> int:
	var inside := forest.has(cell)
	for i: int in range(1,8 if inside else 3):
		for dir: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var test := cell+dir*i
			if Rect2i(Vector2i.ZERO,size).has_point(test) and forest.has(test)!=inside:
				return i if inside else -i
	return 8 if inside else -3


func _points(data: Array) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for pair: Array in data:
		polygon.append(Vector2(pair[0],pair[1]))
	return polygon


func _inside(p: Vector2,polygons: Array[PackedVector2Array]) -> bool:
	for polygon: PackedVector2Array in polygons:
		if Geometry2D.is_point_in_polygon(p,polygon):
			return true
	return false


func _path(p: Vector2, margin: float=.79) -> bool:
	for n: int in lines.size():
		var line: PackedVector2Array = lines[n]
		for i: int in range(1,line.size()):
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p,line[i-1],line[i]))<widths[n]+margin:
				return true
	return false


# Второй проход сохраняет позиции дальних деревьев и исходный порядок жеребьёвки.
func _thin(layout: Dictionary) -> void:
	var origin := Vector2(layout.camp_origin[0],layout.camp_origin[1])
	var camp := Rect2(origin,Vector2(64.,46.))
	var near := 0
	var replaced := 0
	for row: Dictionary in rows:
		if row.type!="spruce":
			continue
		var point := Vector2(row.cell[0]+.5,row.cell[1]+.5)
		if point.distance_to(point.clamp(camp.position,camp.end))<25. or _path(point,7.):
			near += 1
			if near%3==0:
				row.type = ["log","stump","sapling","fern"][replaced%4]
				replaced += 1
				continue
		var roll := _r()
		row.variant = 2 if roll<.14 else (3 if roll<.42 else int(_r()*2.))
		var id := Atlas.mesh_id(row.type,row.variant)
		var height: float = Atlas.HEIGHTS[id]
		var diameter: float = 2.*Atlas.RADII[id]
		var low := maxf(.85,maxf(16./height,.50/diameter))
		var high := minf(1.15,minf(22./height,.70/diameter))
		row.scale = roundf(lerpf(ceilf(low*100.),floorf(high*100.),_r()))/100.
		row.mirror = _r()<.5
	print("У лагеря и троп ",near," елей, заменено ",replaced)
