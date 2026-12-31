extends Node3D
## Изолированная проба. Дополнительный пояс не участвует в логике игры.

const ART: String = "res://assets/ground/"
const WORLD: Vector2 = Vector2(150, 140)
const PAD: Vector2 = Vector2(20, 20)
const EXTENT: Vector2 = WORLD + PAD * 2
const TILES: Array[String] = ["earth_dry", "mud", "grass", "forest_floor", "bank", "rock"]
const VIEW: Vector3 = Vector3(-50, 45, 0)
const WAKE_OFFSET := .62

var camera: Camera3D
var focus: Vector2 = Vector2(71, 87)
var grid: bool = false
var _river_mask: Image


func _ready() -> void:
	var land: ShaderMaterial = _plane($Land, preload("res://shaders/ground.gdshader"), 0.0)
	for key: String in TILES:
		land.set_shader_parameter(key, load(ART + key + ".png"))
	land.set_shader_parameter("weights0", preload("res://assets/ground/weights0_pad.png"))
	land.set_shader_parameter("weights1", preload("res://assets/ground/weights1_pad.png"))
	var river: ShaderMaterial = _plane($Water, preload("res://shaders/ground_water.gdshader"), .008)
	river.set_shader_parameter("water", preload("res://assets/ground/water_pad.png"))
	# Поперечный профиль прямого русла. Как в CampGrid, клетку определяет
	# её центр. Волна гуляет между последней сухой и первой мокрой клетками.
	var land_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
			preload("res://scenes/levels/camp_grid.gd").GROUND))
	var banks := Vector2(INF,-INF)
	for point: Array in land_data.water[0].polygon:
		banks.x = minf(banks.x,point[1])
		banks.y = maxf(banks.y,point[1])
	river.set_shader_parameter("banks",banks.round())
	# Вода, пена, круги от ног, камни. Порядок не зависит от центра большой плоскости.
	river.render_priority = -2
	_details($Details)
	if camera != null:
		# В игровом мире положением и масштабом управляет CameraFollow.
		set_process(false)
		set_process_unhandled_input(false)
		return
	camera = $Camera3D
	camera.rotation_degrees = VIEW
	get_viewport().size_changed.connect(_resize)
	_resize()
	inspect_at(focus, 7.0)


func _plane(node: MeshInstance3D, shader: Shader, height: float) -> ShaderMaterial:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = EXTENT
	node.mesh = plane
	node.position = Vector3(WORLD.x * .5, height, WORLD.y * .5)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("extent", EXTENT)
	mat.set_shader_parameter("margin", PAD)
	node.material_override = mat
	return mat


func _details(node: MultiMeshInstance3D) -> void:
	var entries: Array = JSON.parse_string(FileAccess.get_file_as_string(ART + "patches_atlas.json"))
	var patches: Array = JSON.parse_string(FileAccess.get_file_as_string(ART + "patches.json"))
	var atlas: Texture2D = preload("res://assets/ground/patches_atlas.png")
	var mat: ShaderMaterial = node.material_override.duplicate() as ShaderMaterial
	mat.set_shader_parameter("atlas", atlas)
	mat.set_shader_parameter("distance_map", preload("res://assets/ground/ford_edges.png"))
	mat.set_shader_parameter("extent", EXTENT)
	mat.set_shader_parameter("margin", PAD)
	node.material_override = mat
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2.ONE
	var batch: MultiMesh = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.use_colors = true
	batch.mesh = quad
	batch.instance_count = patches.size()
	var tex: Vector2 = atlas.get_size()
	var stones: Array[Transform3D] = []
	var crests := PackedColorArray()
	for i: int in patches.size():
		var row: Array = patches[i]
		var entry: Dictionary = entries[int(row[3])]
		var rect: Array = entry.rect
		var metres: Array = entry.metres
		var kind: String = row[4]
		if kind == "path":
			kind = "earth_dry"
		elif kind == "ruts":
			kind = "mud"
		var ratio: float = float(entry.gain[kind])
		var axes: Basis = Basis(Vector3.UP, row[2]).scaled_local(Vector3(metres[0], 1, metres[1]))
		batch.set_instance_transform(i, Transform3D(axes, Vector3(row[0], .015, row[1])))
		var ford: bool = row.size() > 5 and row[5] == "ford"
		var opacity: float = 1.0
		if entry.kind in ["ash", "burn", "puddle"]:
			opacity = .14 if entry.kind == "puddle" else .09
		if ford:
			ratio = 1.19
			stones.append(wake_transform(row,metres[1]))
			crests.append(stone_profile(row,metres))
		batch.set_instance_color(i, Color(ratio * .25, float(ford), opacity))
		batch.set_instance_custom_data(i, Color(rect[0]/tex.x, rect[1]/tex.y, rect[2]/tex.x, rect[3]/tex.y))
	node.multimesh = batch
	_wakes(stones,crests)
	if not stones.is_empty():
		_ford_bed(stones)


# Роспись лагеря лежит на .004. Открываем исходное дно только вокруг переправы.
func _ford_bed(stones: Array[Transform3D]) -> void:
	var bounds := Rect2(stones[0].origin.x,stones[0].origin.z,0.,0.)
	for wake: Transform3D in stones:
		bounds = bounds.expand(Vector2(wake.origin.x,wake.origin.z))
	var bed := MeshInstance3D.new()
	bed.name = "FordBed"
	var plane := PlaneMesh.new()
	# На южном берегу оставляем место для полосы травы за галькой.
	plane.size = bounds.size + Vector2(15.,13.)
	bed.mesh = plane
	var center := bounds.get_center()
	bed.position = Vector3(center.x-WAKE_OFFSET,.006,center.y+2.)
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = $Land.material_override.duplicate() as ShaderMaterial
	mat.set_shader_parameter("ford_bed",true)
	bed.material_override = mat
	add_child(bed)


# Основной ряд на переправе разбивает воду. У боковых камней остаётся тёмная рябь.
static func has_crest(row: Array) -> bool:
	return row.size()>6 and row[6]=="step"


# Рябь ориентируем по той же опоре и овалу, что и рисунок камня.
static func stone_profile(row: Array, metres: Array) -> Color:
	return Color(float(has_crest(row)),metres[0],metres[1],row[2])


# Один вызов отрисовки на весь брод. Центры и поперечник взяты из раскладки камней.
static func wake_transform(row: Array, width: float) -> Transform3D:
	var axes: Basis = Basis.IDENTITY.scaled(Vector3(2.0,1.,width*2.9))
	return Transform3D(axes,Vector3(row[0]+WAKE_OFFSET,.011,row[1]))


func _wakes(stones: Array[Transform3D], crests: PackedColorArray) -> void:
	var wakes: MultiMeshInstance3D = MultiMeshInstance3D.new()
	wakes.name = "Wakes"
	wakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://shaders/ford_wake.gdshader")
	mat.set_shader_parameter("water",preload("res://assets/ground/water_pad.png"))
	mat.set_shader_parameter("extent",EXTENT)
	mat.set_shader_parameter("margin",PAD)
	mat.render_priority = -1
	wakes.material_override = mat
	var batch: MultiMesh = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = PlaneMesh.new()
	batch.instance_count = stones.size()
	for i: int in stones.size():
		batch.set_instance_transform(i,stones[i])
		batch.set_instance_custom_data(i,crests[i])
	wakes.multimesh = batch
	add_child(wakes)


# В пробе нет Senses и клеток мира. Синяя компонента маски — пересечение брода и реки.
func on_ford(point: Vector2) -> bool:
	if _river_mask == null:
		_river_mask = preload("res://assets/ground/water_pad.png").get_image()
	if _river_mask == null or _river_mask.is_empty():
		return false
	var uv: Vector2 = (point+PAD)/EXTENT
	var texel: Vector2i = Vector2i(uv*Vector2(_river_mask.get_size()))
	return _river_mask.get_pixelv(texel).b>.5


func _resize() -> void:
	# При сверхшироком окне ограничиваем ширину проекции, чтобы не открыть край плоскости.
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	camera.keep_aspect = Camera3D.KEEP_WIDTH if viewport_size.aspect() > 2.75 else Camera3D.KEEP_HEIGHT


func inspect_at(point: Vector2, zoom: float) -> void:
	focus = point.clamp(Vector2.ZERO, WORLD)
	camera.size = clampf(zoom, 7.0, 13.0)
	camera.position = Vector3(focus.x, 0, focus.y) + camera.basis.z * 55.0


func _process(delta: float) -> void:
	var move: Vector2 = Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
	if move != Vector2.ZERO:
		inspect_at(focus + move.normalized().rotated(-PI/4) * delta * camera.size, camera.size)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			inspect_at(focus, camera.size - 1.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			inspect_at(focus, camera.size + 1.0)
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_O:
		$Print.visible = not $Print.visible
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_G:
		grid = not grid
		for node: MeshInstance3D in [$Land, $Water]:
			(node.material_override as ShaderMaterial).set_shader_parameter("grid", grid)
		if has_node("FordBed"):
			$FordBed.material_override.set_shader_parameter("grid", grid)
