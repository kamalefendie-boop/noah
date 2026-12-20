extends SceneTree
## Проекция листа на облегчённую сетку по глубине веток, видимых из камеры.
const Atlas = preload("res://scenes/levels/forest/atlas.gd")
const Frame = preload("res://scenes/levels/forest/frame.gd")
const RIGHT := Vector3(.70710678,0,-.70710678)
const NEAR := Vector3(.70710678,0,.70710678)
const COS := .64278761
const SIN := .76604444
# Точка опоры и верх силуэта после росписи в долях листа.
const ROOT := [.81,.81,.861,.861,.5,.5,.91,.91,.19,.19,.2,.2,.512,.512,.89,.895,.81,.81]
const TIP := [.17,.023,.178,.068,.132,.011,.628,.584,.08,.058,.07,.058,.40,.4,.72,.68,.12,.12]
var cols: int
var rows: int
var bounds: Rect2
var center: Vector2
var pitch: Vector2
var field: PackedFloat32Array


func _initialize() -> void:
	for id: int in Atlas.HEIGHTS.size():
		var mesh: ArrayMesh = _project(id)
		var dest: String = "res://assets/trees/%02d.res"%id
		print(id," ",mesh.get_aabb()," ",ResourceSaver.save(mesh,dest,ResourceSaver.FLAG_COMPRESS))
	quit()


func _project(id: int) -> ArrayMesh:
	var size: Vector2 = Atlas.SIZES[Atlas.sheet(id)]
	bounds = Atlas.box(id)
	if id>=16:
		bounds = Rect2(0.,0.,8.26,17.6) if id==16 else Rect2(8.26,0.,10.94,17.6)
	if id in [4,5,6,7]:
		bounds.position.y = 0. if id<6 else 4.02
		bounds.size.y = 4.02 if id<6 else 3.18
	center = Vector2(bounds.get_center().x,ROOT[id]*size.y)
	if Atlas.tree(id):
		center.x = size.x*{0:.245,1:.737,2:.25,3:.741,4:.264,5:.74,16:.23,17:.664}[id]
	cols = 24 if Atlas.tree(id) else 14
	rows = 48 if Atlas.tree(id) else 12
	pitch = bounds.size/Vector2(cols,rows)
	field = PackedFloat32Array()
	field.resize((cols+1)*(rows+1))
	field.fill(-1.)
	var h: float = Atlas.HEIGHTS[id]
	var base: Vector2 = Atlas.anchor(id)
	var frame: ArrayMesh = Frame.new().build(id)
	var vertices: PackedVector3Array = frame.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for v: Vector3 in vertices:
		var pos: Vector2 = base+Vector2(RIGHT.dot(v),NEAR.dot(v)*SIN-v.y*COS)
		var f := (pos-bounds.position)/pitch
		var cell: int = clampi(roundi(f.y),0,rows)*(cols+1)+clampi(roundi(f.x),0,cols)
		field[cell] = maxf(field[cell],v.y)
	# Распространить глубину на края штриха. Отдельные иголки не превращаются в шипы.
	for j: int in 9:
		_smooth(j<4)
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	var weights := PackedVector2Array()
	var indices := PackedInt32Array()
	for i: int in field.size():
		var xy := Vector2(i%(cols+1),i/(cols+1))
		var pos := bounds.position+xy*pitch
		var u: float = pos.x-center.x
		var y: float = center.y-pos.y
		var z: float = maxf(.014,field[i])
		var wind: float = 0.
		var crown: float = 0.
		if Atlas.tree(id):
			y *= h*COS/(center.y-TIP[id]*size.y)
			u *= .71 if id in [0,1,16,17] else .89
			var vertical: float = y/COS
			var spread: float = smoothstep(Atlas.bare(id)-.14,Atlas.bare(id)+.31,y)
			crown = spread
			var axis: float = clampf(vertical,0.,h)
			z = lerpf(maxf(.012,y/COS),maxf(axis*.92,z),spread)
			z = minf(h,z)
			if y<.38 and absf(u)>Atlas.RADII[id]:
				z = lerpf(.026,z,smoothstep(.04,.38,y))
			wind = spread*clampf(absf(u)*.6+z/h*.8,0.,1.)
		elif id<10:
			wind = clampf(z/h,0.,1.)*.61
		z = clampf(z,.022,h)
		# Восстановление точки в луче съёмки по высоте каркаса.
		verts.append(RIGHT*u+Vector3.UP*z+NEAR*((z*COS-y)/SIN))
		uv.append(pos/size)
		weights.append(Vector2(wind,crown))
		if xy.x<cols and xy.y<rows:
			var b: int = i+cols+1
			indices.append_array(PackedInt32Array([i,i+1,b,b,i+1,b+1]))
	if Atlas.tree(id):
		# Отдельный ствол за ветками остаётся при уходе кроны.
		var start: int = verts.size()
		var stump := minf(2.4,Atlas.bare(id)/COS)
		var rings := 6
		for j: int in rings+1:
			var ratio := float(j)/rings
			for k: int in 13:
				var a: float = TAU*k/12.
				var rad: float = Atlas.RADII[id]*(1.-.18*ratio)
				verts.append(Vector3(cos(a)*rad,ratio*stump,sin(a)*rad))
				var local: Vector3 = verts[-1]
				var width := .71 if id in [0,1,16,17] else .89
				var dy: float = (NEAR.dot(local)*SIN-local.y*COS)*(center.y-TIP[id]*size.y)/(h*COS)
				uv.append((center+Vector2(RIGHT.dot(local)/width,dy))/size)
				weights.append(Vector2.ZERO)
				if j<rings and k<12:
					var v0: int = start+13*j+k
					indices.append_array(PackedInt32Array([v0,v0+13,v0+1,v0+1,v0+13,v0+14]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh


func _smooth(fill_only: bool) -> void:
	var prev: PackedFloat32Array = field.duplicate()
	for i: int in field.size():
		if fill_only and prev[i]>=0.:
			continue
		var total: float = 0.
		var count: int = 0
		for j: int in range(-1,2):
			for k: int in range(-1,2):
				var x: int = i%(cols+1)+k
				var index: int = i+j*(cols+1)+k
				if x>=0 and x<=cols and index>=0 and index<field.size() and prev[index]>=0.:
					total+=prev[index]
					count+=1
		if count>0:
			field[i] = total/count
