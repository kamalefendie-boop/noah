extends RefCounted
## Маска на метровой сетке. Основной луг и отдельная редкая кайма у опушки и обочин.
const SOURCE := "res://docs/art/ground/ground_layout.json"
const SEED := 410
const TILE := 10
const GAP := 2. + .707107
var polygons: Array[PackedVector2Array] = []
var bounds: Array[Rect2] = []
var ids: Array[String] = []
var river: PackedVector2Array
var edges: Array[bool] = []
var trails: Array[PackedVector2Array] = []
var widths: Array[float] = []
var shrubs: Dictionary[Vector2i,Array] = {}
var stones: Dictionary[Vector2i,Array] = {}
var size: Vector2i
var state := SEED
var patches_noise := FastNoiseLite.new()


func _init() -> void:
	patches_noise.seed = SEED
	patches_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	patches_noise.frequency = .16
	patches_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	var land: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	size = Vector2i(land.world_size[0],land.world_size[1])
	for region: Dictionary in land.regions+land.water:
		if region.get("material","")=="grass":
			continue
		var poly := _points(region.polygon)
		poly.append(poly[0])
		var box := Rect2(poly[0],Vector2.ZERO)
		for point: Vector2 in poly:
			box = box.expand(point)
		polygons.append(poly)
		ids.append(region.id)
		if region.id=="river":
			river = poly
		bounds.append(box.grow(10.))
		edges.append(region.id.begins_with("forest") or region.get("material","")=="rock")
	for path: Dictionary in land.paths:
		trails.append(_points(path.points))
		widths.append(path.width*.5)
	var atlas: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ground/patches_atlas.json"))
	var patches: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ground/patches.json"))
	for row: Array in patches:
		if row[4]=="grass" and atlas[int(row[3])].kind=="stone":
			var rock := Vector2(row[0],row[1])
			index_cover(stones,rock)


static func index_cover(index: Dictionary[Vector2i,Array],point: Vector2) -> void:
	for y: int in range(floori(point.y)-2,floori(point.y)+3):
		for x: int in range(floori(point.x)-2,floori(point.x)+3):
			var key := Vector2i(x,y)
			if not index.has(key):
				index[key] = []
			index[key].append(point)


static func _points(raw: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for xy: Array in raw:
		result.append(Vector2(xy[0],xy[1]))
	return result


static func _distance(p: Vector2,line: PackedVector2Array) -> float:
	var best := 100.
	for j: int in range(1,line.size()):
		best = minf(best,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,line[j-1],line[j])))
	return sqrt(best)


func habitat(p: Vector2) -> Vector2:
	var gap := 10.
	var edge := 10.
	for i: int in polygons.size():
		if not bounds[i].has_point(p):
			continue
		if Geometry2D.is_point_in_polygon(p,polygons[i]):
			return Vector2.ZERO
		var d := _distance(p,polygons[i])
		gap = minf(gap,d)
		if edges[i]:
			edge = minf(edge,d)
	for i: int in trails.size():
		gap = minf(gap,_distance(p,trails[i])-widths[i])
	if gap<=GAP:
		return Vector2.ZERO
	return Vector2(smoothstep(GAP,5.6,gap),1.-smoothstep(4.,10.,edge))


func _sample() -> float:
	state = (state*48271)%2147483647
	return float(state)/2147483647.


# На пучок шесть чисел — X, Z, высота, угол, рисунок и тон.
func scatter(cell: Vector2i, zone: Vector2) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if zone.x<=0.:
		return out
	state = SEED+(cell.y*size.x+cell.x)*739
	var near_camp := 1.-smoothstep(31.,50.,Vector2(cell).distance_to(Vector2(71.5,87.)))
	var damp := _distance(Vector2(cell)+Vector2.ONE*.5,river)<8.
	var rocks: Array = stones.get(cell,[])
	var bushes: Array = shrubs.get(cell,[])
	for i: int in 25:
		var p := Vector2(cell)+(Vector2(i%5,i/5)+Vector2(_sample(),_sample())*.94+Vector2.ONE*.03)*.2
		var cover := zone.y
		var dist := 2.
		for rock: Vector2 in rocks:
			dist = minf(dist,p.distance_to(rock))
		if dist<.18:
			continue
		cover = maxf(cover,1.-smoothstep(.42,1.3,dist))
		for bush: Vector2 in bushes:
			cover = maxf(cover,1.-smoothstep(.85,2.,p.distance_to(bush)))
		# Поляны пересекают границы клеток. В просветах остаётся только сухостой.
		var noise := patches_noise.get_noise_2dv(p)
		if noise < -.17:
			if _sample()<.018*zone.x:
				out.append_array(PackedFloat32Array([p.x,p.y,.09+.07*_sample(),PI*.25+_sample()-.5,9,.82]))
			continue
		var chance := (.44+.38*cover-.14*near_camp)*(.50+1.13*smoothstep(-.17,.23,noise))
		if _sample()>chance*zone.x:
			continue
		var roll := _sample()
		var index: int = [0,1,2,3,4,5,7][floori(_sample()*7.)]
		var height := .05+(.20+.07*cover)*(.28+.72*_sample())*sqrt(zone.x)
		# Сухие пятна и кочки меняются на масштабе нескольких метров.
		var patch := .5*sin(p.x*1.17+p.y*.41)+.5*sin(p.y*1.62-p.x*.27)
		if roll>=.90:
			index = 15 if damp else [6,8,14,16,17][floori(_sample()*5.)]
		elif roll>=.80:
			index = 12 if _sample()<.5 else 13
			height = .30+.10*_sample()
		elif roll>=.72+.05*patch:
			index = 11
			height = (.235+.05*cover)*lerpf(.6,1.4,_sample())
		elif roll>=.40:
			index = 9 if _sample()<.54 else 10
			if index==10:
				height *= .57
		height = maxf(.05,height*lerpf(.54,1.,smoothstep(.05,.74,zone.x)))
		var angle := PI*.25+(_sample()-.5)*(1. if index==11 else 1.5)
		var tone := .63+.44*_sample()
		out.append_array(PackedFloat32Array([p.x,p.y,height,angle,index,tone]))
	return out


# Низкая трава между куртинами. Своя последовательность сохраняет места высоких пучков.
func undergrowth(cell: Vector2i, zone: Vector2) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if zone.x<=0.:
		return out
	state = SEED*7919+(cell.y*size.x+cell.x)*104729
	var rocks: Array = stones.get(cell,[])
	for i: int in 25:
		var p := Vector2(cell)+(Vector2(i%5,i/5)+Vector2(_sample(),_sample())*.94+Vector2.ONE*.03)*.2
		var fullness := smoothstep(-.55,.14,patches_noise.get_noise_2dv(p))
		if _sample()>sqrt(zone.x)*(.52+.40*fullness):
			continue
		var clear := true
		for rock: Vector2 in rocks:
			if p.distance_squared_to(rock)<.18*.18:
				clear = false
				break
		if not clear:
			continue
		var height := (.10+.055*fullness+.058*_sample())*lerpf(.7,1.,zone.x)
		var angle := PI*.25+(_sample()-.5)*1.48
		var kind: int = [0,1,2,3,4,5,7][floori(_sample()*7.)]
		out.append_array(PackedFloat32Array([p.x,p.y,height,angle,kind,.61+.29*_sample()]))
	return out


# За пределами основного луга проверяем каждое основание отдельно.
# Лесная подстилка допускает заход до двух метров, колеи и тропы остаются чистыми.
func fringe(p: Vector2) -> float:
	var margin := 10.
	for i: int in polygons.size():
		if not bounds[i].has_point(p):
			continue
		var inside := Geometry2D.is_point_in_polygon(p,polygons[i])
		var forest := ids[i].begins_with("forest")
		if inside and not forest:
			return 0.
		var d := _distance(p,polygons[i])
		if inside and d>=2.:
			return 0.
		if forest or ids[i]=="camp_ground":
			margin = minf(margin,-d if inside else d)
		elif d<2.:
			return 0.
	for i: int in trails.size():
		var d := _distance(p,trails[i])-widths[i]
		if d<.12:
			return 0.
		margin = minf(margin,d)
	if margin>5.6:
		return 0.
	return (.15+.85*smoothstep(-2.,2.8,margin))*(1.-smoothstep(3.,5.6,margin))


func border(cell: Vector2i) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	state = 9410+(cell.y*size.x+cell.x)*739
	# Перья одной куртины близки по тону и растут рядом. Промежутки
	# следуют тому же шуму, что и основной луг, а не метровой сетке.
	for i: int in 4:
		var p := Vector2(cell)+(Vector2(i%2,i/2)+Vector2(_sample(),_sample()))*.5
		var density := fringe(p)
		var growth := smoothstep(-.58,.24,patches_noise.get_noise_2dv(p))
		if _sample()>=density*(.27+.65*growth):
			continue
		var tone := .52+.24*growth+.08*_sample()
		# На истоптанном краю тон и длина стеблей затухают вместе.
		var edge := smoothstep(.22,.81,density)
		tone *= lerpf(.77,1.,edge)
		var height := .055+.131*sqrt(density)*(.52*growth+.48*_sample())
		var angle := TAU*_sample()
		for j: int in (3 if growth>.48 else 2):
			var root := p
			if j>0:
				root += Vector2.from_angle(angle+2.4*j)*(.08+.09*_sample())
				if root.floor()!=Vector2(cell) or fringe(root)<=0.:
					continue
			var index: int = [1,2,5,9,10,17][floori(_sample()*6.)] if j==0 else [1,2,5][floori(_sample()*3.)]
			var h := height+(.05 if index==17 else .0) if j==0 else height*(.53+.35*_sample())
			out.append_array(PackedFloat32Array([root.x,root.y,h,.16+_sample()*1.25,index,tone]))
	return out
