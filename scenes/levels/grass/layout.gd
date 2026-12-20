extends RefCounted
## Маска на метровой сетке. Вся клетка должна лежать дальше 2 м от границы.
const SOURCE := "res://docs/art/ground/ground_layout.json"
const SEED := 410
const TILE := 10
const GAP := 2. + .707107
var polygons: Array[PackedVector2Array] = []
var bounds: Array[Rect2] = []
var edges: Array[bool] = []
var trails: Array[PackedVector2Array] = []
var widths: Array[float] = []
var shrubs: Dictionary[Vector2i,Array] = {}
var stones: Dictionary[Vector2i,Array] = {}
var size: Vector2i
var state := SEED


func _init() -> void:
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
		var clump := .5+.25*sin(p.x*2.7+p.y*.85)+.25*sin(p.y*3.1-p.x*.7)
		var chance := (.43+.38*cover-.12*near_camp)*(.54+clump)
		if _sample()>chance*zone.x:
			continue
		var height := .05+(.20+.15*cover)*(.32+.68*_sample())*sqrt(zone.x)
		var angle := PI*.25+(_sample()-.5)*1.5
		var index := floori(_sample()*(9. if _sample()<.23 else 6.))
		var tone := .62+.56*_sample()
		out.append_array(PackedFloat32Array([p.x,p.y,height,angle,index,tone]))
	return out
