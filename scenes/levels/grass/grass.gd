extends Node3D
## Добавляется рядом с Noah. Остальные фигуры — forest_figures, предметы — grass_clear.
const Layout = preload("res://scenes/levels/grass/layout.gd")
const LIMIT := 16
const STEP := .095
const RECOVERY := 1.5
@export var wind := true
@export var press := true
var material := ShaderMaterial.new()
var hero: Node3D
var clock := 0.
var total := 0
var active_planes := 8
var _lod_meshes := {}
var _green: Dictionary[MultiMesh,int] = {}
var _last_size := -1.
var tracks: Dictionary[int,PackedVector4Array] = {}
var history := PackedVector4Array()
var areas := PackedVector4Array()
var feet := PackedVector2Array()
var markers := PackedVector2Array()
var contact := ShaderMaterial.new()
var footprints: MultiMesh


func _init() -> void:
	material.shader = preload("res://shaders/grass.gdshader")
	material.set_shader_parameter("atlas",preload("res://assets/grass/meadow.png"))
	material.set_shader_parameter("wild",preload("res://assets/grass/wild.png"))
	history.resize(LIMIT*LIMIT)
	areas.resize(LIMIT)
	feet.resize(LIMIT)
	markers.resize(LIMIT)


func _ready() -> void:
	hero = get_parent().get_node_or_null("Noah") as Node3D
	var layout := Layout.new()
	for bush: Node in get_tree().get_nodes_in_group("grass_shrubs"):
		if bush is Node3D:
			var p := to_local(bush.global_position)
			Layout.index_cover(layout.shrubs,Vector2(p.x,p.z))
	var bins: Dictionary[Vector3i,PackedFloat32Array] = {}
	var meadow := Image.create_empty(layout.size.x,layout.size.y,false,Image.FORMAT_R8)
	for y: int in layout.size.y:
		for x: int in layout.size.x:
			var cell := Vector2i(x,y)
			var zone := layout.habitat(Vector2(cell)+Vector2.ONE*.5)
			meadow.set_pixel(x,y,Color(zone.x,0.,0.))
			var values := layout.scatter(cell,zone)
			if zone.x<1.:
				values.append_array(layout.border(cell))
			var tile := cell/Layout.TILE
			var low := layout.undergrowth(cell,zone)
			if not low.is_empty():
				var low_key := Vector3i(tile.x,tile.y,2)
				if not bins.has(low_key):
					bins[low_key] = PackedFloat32Array()
				bins[low_key].append_array(low)
			for i: int in range(0,values.size(),6):
				var kind := int(values[i+4])
				var leafy := kind<6 or kind==7 or kind==11
				var key := Vector3i(tile.x,tile.y,int(leafy))
				if not bins.has(key):
					bins[key] = PackedFloat32Array()
				bins[key].append_array(values.slice(i,i+6))
	for planes: int in [4,8,16]:
		_lod_meshes[planes] = [_grass_mesh(true,false,planes),_grass_mesh(true,true,planes)]
	var meshes := [_grass_mesh(false),_lod_meshes[8][0],_lod_meshes[8][1]]
	for key: Vector3i in bins:
		_batch(meshes[key.z],bins[key],key.z-1)
	# Тень на нижних стеблях существует ровно столько же, сколько изгиб.
	# Один прямоугольник на фигуру, чтобы соседние шаги не складывались в чёрную полосу.
	contact.shader = preload("res://shaders/grass_contact.gdshader")
	contact.set_shader_parameter("meadow",ImageTexture.create_from_image(meadow))
	contact.set_shader_parameter("recovery",RECOVERY)
	var shade := MultiMeshInstance3D.new()
	shade.name = "GrassContact"
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.material_override = contact
	footprints = MultiMesh.new()
	footprints.transform_format = MultiMesh.TRANSFORM_3D
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	footprints.mesh = plane
	footprints.instance_count = LIMIT
	footprints.visible_instance_count = 0
	shade.multimesh = footprints
	add_child(shade)


# Двусторонним плоскостям достаточно половины оборота. Сухостой остаётся одиночным.


static func _grass_mesh(leafy: bool = true, low: bool = false, planes: int = 8) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var start := 0
	for row: int in range(planes if leafy else 1):
		var axis := Vector3.RIGHT.rotated(Vector3.UP,row*PI/planes)
		# Одна пара треугольников, корни закреплены, верхушки гнутся в шейдере.
		for level: int in 2:
			var t := float(level)
			for side: int in [-1,1]:
				surface.set_uv(Vector2(.5+side*.5,1.-t))
				# Сохраняем рисунок и наклон общих плоскостей при смене масштаба.
				var slot := row*16/planes
				surface.set_uv2(Vector2(slot/2+8*(slot%2),float(low)))
				surface.add_vertex(axis*(side*.5)+Vector3.UP*t)
		for i: int in [0,1,2,2,1,3]:
			surface.add_index(start+i)
		start += 4
	return surface.commit()


func _batch(mesh: Mesh, values: PackedFloat32Array, layer: int) -> void:
	if values.is_empty():
		return
	var node := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	if layer>=0:
		_green[batch] = layer
	batch.instance_count = values.size()/6
	total += batch.instance_count
	for i: int in batch.instance_count:
		var j := i*6
		var point := Vector3(values[j],.017,values[j+1])
		var yaw := values[j+3]
		batch.set_instance_transform(i,Transform3D(Basis(Vector3.UP,yaw),point))
		batch.set_instance_custom_data(i,Color(values[j+4],values[j+5],values[j+2],fposmod(point.x*29.,1.)))
	node.multimesh = batch
	node.extra_cull_margin = .45
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func update_lod(camera_size: float) -> void:
	if is_equal_approx(camera_size,_last_size):
		return
	_last_size = camera_size
	var near_weight := 1.-smoothstep(7.,8.35,camera_size)
	var mid_weight := 1.-smoothstep(11.5,12.85,camera_size)
	material.set_shader_parameter("layer_width",Vector2(near_weight,mid_weight))
	var planes := 16 if near_weight>0. else (8 if mid_weight>0. else 4)
	if planes==active_planes:
		return
	active_planes = planes
	for batch: MultiMesh in _green:
		batch.mesh = _lod_meshes[planes][_green[batch]]


func _process(delta: float) -> void:
	var lens := get_viewport().get_camera_3d()
	if lens and lens.projection==Camera3D.PROJECTION_ORTHOGONAL:
		update_lod(lens.size)
	var figures: Array[Node3D] = []
	if is_instance_valid(hero) and hero.is_visible_in_tree():
		figures.append(hero)
	for other: Node in get_tree().get_nodes_in_group("forest_figures"):
		if other is Node3D and other!=hero and other.is_visible_in_tree():
			figures.append(other)
	if figures.size()>LIMIT:
		var camera := get_viewport().get_camera_3d()
		var center := hero.global_position if is_instance_valid(hero) else (camera.global_position if camera else global_position)
		figures.sort_custom(func(a: Node3D,b: Node3D) -> bool:
			return a.global_position.distance_squared_to(center)<b.global_position.distance_squared_to(center))
		figures.resize(LIMIT)
	update_feet(figures,delta)
	var count := 0
	for item: Node in get_tree().get_nodes_in_group("grass_clear"):
		if item is Node3D and item.is_visible_in_tree():
			markers[count] = Vector2(item.global_position.x,item.global_position.z)
			count += 1
			if count==LIMIT:
				break
	material.set_shader_parameter("protected_count",count)
	if count>0:
		material.set_shader_parameter("markers",markers)


func update_feet(figures: Array[Node3D],delta: float) -> void:
	clock += delta
	material.set_shader_parameter("seconds",clock)
	material.set_shader_parameter("wind",wind)
	material.set_shader_parameter("press",press)
	var live: Dictionary[int,Vector2] = {}
	if press:
		for actor: Node3D in figures:
			var p := Vector2(actor.global_position.x,actor.global_position.z)
			var key := actor.get_instance_id()
			live[key] = p
			if not tracks.has(key):
				tracks[key] = PackedVector4Array()
			var trail := tracks[key]
			if trail.is_empty() or clock-trail[0].z>=STEP:
				trail.insert(0,Vector4(p.x,p.y,clock,1.))
			if live.size()==LIMIT:
				break
	else:
		tracks.clear()
	var keys: Array[int] = live.keys()
	for key: int in tracks.keys():
		var trail := tracks[key]
		while not trail.is_empty() and (trail.size()>LIMIT or clock-trail[-1].z>=RECOVERY):
			trail.remove_at(trail.size()-1)
		if trail.is_empty():
			tracks.erase(key)
		elif not live.has(key) and keys.size()<LIMIT:
			keys.append(key)
	for i: int in keys.size():
		var trail := tracks[keys[i]]
		feet[i] = live.get(keys[i],Vector2(-1000.,-1000.))
		var low := Vector2(trail[0].x,trail[0].y)
		var high := low
		for j: int in trail.size():
			var p := Vector2(trail[j].x,trail[j].y)
			low = low.min(p)
			high = high.max(p)
			history[i*LIMIT+j] = trail[j]
		if trail.size()<LIMIT:
			history[i*LIMIT+trail.size()] = Vector4.ZERO
		areas[i] = Vector4(low.x-.52,low.y-.52,high.x+.52,high.y+.52)
		if footprints:
			var middle := (low+high)*.5
			var size := high-low+Vector2.ONE*1.04
			footprints.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(size.x,1.,size.y)),
					Vector3(middle.x,.016,middle.y)))
	if footprints:
		footprints.visible_instance_count = keys.size()
		contact.set_shader_parameter("history",history)
		contact.set_shader_parameter("seconds",clock)
	material.set_shader_parameter("count",keys.size())
	material.set_shader_parameter("feet",feet)
	material.set_shader_parameter("history",history)
	material.set_shader_parameter("areas",areas)
