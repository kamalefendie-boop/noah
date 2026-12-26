class_name StealthOverlay
extends Node3D
## Только показ. Маска хранит точные клетки. В бою смягчаем границу освещения при выводе.

const SkyCycle = preload("res://scenes/levels/sky_cycle.gd")
const CampSight = preload("res://scenes/exploration/camp_sight.gd")
const NIGHT: Array[Color] = [Color("0b152b91"), Color("685e682e"), Color("ffcf7d4d")]
const WATCH_FIELD: Shader = preload("res://shaders/watch_field.gdshader")
const BORDERS: Dictionary = {"allowed": Color("afb2b4"), "suspicious": Color("e7b456"), "forbidden": Color("e87062")}

var _size: Vector2i
var _night: MeshInstance3D
var _dark: MeshInstance3D
var _watch: MeshInstance3D
var _watch_texture: ImageTexture
var _previous_texture: ImageTexture
var _last_mask: Image
var _change: Tween
var _lines: MeshInstance3D
var _light_key: String = ""
var _noah_key: Array = []
var _watch_key: Array = []
var sight: Dictionary[Vector2i, int] = {}
var exposed: bool = false
var _warning: MeshInstance3D
var _access_key: Array = []
var soften_exploration := false
var _soft_light: bool = false
var _fade: Tween
var _shown: bool = false


func _ready() -> void:
	_size = ArcData.map_size()
	_night = _plane(0.014, 1)
	_dark = _plane(0.03, 2)
	var field: ShaderMaterial = ShaderMaterial.new()
	field.shader = WATCH_FIELD
	_watch = _plane(0.04, 3, field)
	_lines = _layer(0.05, 4)
	_lines.mesh = ImmediateMesh.new()
	(_lines.material_override as StandardMaterial3D).vertex_color_use_as_albedo = true
	_warning = _layer(.062, 5)
	var tile := PlaneMesh.new()
	tile.size = Vector2(.92, .92)
	_warning.mesh = tile
	(_warning.material_override as StandardMaterial3D).albedo_color = Color(BORDERS.forbidden, .47)


func show_exposure(active: bool) -> void:
	exposed = active
	_warning.visible = active
	if active:
		_warning.position = WorldView.cell_center(WorldState.noah_cell()) + Vector3.UP * .062


## Смерть: конуса зрения больше нет (#617). Ночь на земле остаётся, тьма вне взгляда тает.
func let_go(seconds: float) -> void:
	for layer: MeshInstance3D in [_watch, _lines, _warning]:
		layer.hide()
	var mat: StandardMaterial3D = _dark.material_override
	var fade: Tween = create_tween()
	fade.tween_property(mat, "albedo_color", Color(1.0, 1.0, 1.0, 0.0), seconds)
	fade.tween_callback(_dark.hide)


func _layer(height: float, priority: int, material: Material = null) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	if material == null:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material = mat
	material.render_priority = priority
	node.material_override = material
	node.layers = 1 << (WorldView.DARK_LAYER - 1)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position.y = height
	node.visible = false
	add_child(node)
	return node


func _plane(height: float, priority: int, material: Material = null) -> MeshInstance3D:
	var node: MeshInstance3D = _layer(height, priority, material)
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(_size)
	node.mesh = plane
	node.position += Vector3(_size.x, 0, _size.y) * 0.5
	return node


func _paint(node: MeshInstance3D, image: Image) -> void:
	var mat: StandardMaterial3D = node.material_override
	if mat.albedo_texture == null:
		mat.albedo_texture = ImageTexture.create_from_image(image)
	else:
		(mat.albedo_texture as ImageTexture).update(image)
	node.visible = true


## Значение 2 — прямо, 1 — краем глаза. Центр любого взгляда сильнее края другого.
static func visible_cells(watchers: Array[String]) -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {}
	var radius: int = Senses.max_view()
	var light_key: String = Senses.static_light_key()
	var penalty: int = Body.view_minus() if watchers.has("noah") else 0
	for who: String in watchers:
		var origin: Vector2i = WorldState.person_cell(who)
		var dir: int = WorldState.person_dir(who)
		var circle := who == "noah" and CampSight.active()
		var area: Rect2i = Grid.astar.region.intersection(Rect2i(origin, Vector2i.ONE).grow(radius))
		for y: int in range(area.position.y, area.end.y):
			for x: int in range(area.position.x, area.end.x):
				var cell: Vector2i = Vector2i(x, y)
				if circle:
					if Rules.dist(origin, cell) <= Perception.noah_view_range(cell, penalty, light_key) and CampSight.clear_path(origin, cell):
						out[cell] = 2
					continue
				var visible_cell := Perception.noah_sees_cell(cell, light_key, penalty) if who == "noah" \
						else Perception.can_see_cell(origin, dir, cell, true, light_key)
				if not visible_cell:
					continue
				if who == "noah" and Rules.dist(origin, cell) > Perception.noah_view_range(cell, penalty, light_key):
					continue
				if who != "noah" and cell == WorldState.noah_cell() and not Perception.can_see(who, "noah"):
					continue
				if Perception.in_center(origin, dir, cell):
					out[cell] = 2
				elif not out.has(cell):
					out[cell] = 1
	return out


static func dark_mask(size: Vector2i, soften: bool = false) -> Image:
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(WorldView.COLOR_DARK)
	# У прозрачного пикселя тот же оттенок, иначе при смешивании возникнет белая кайма.
	var clear: Color = Color(WorldView.COLOR_DARK, 0.0)
	var lit: Dictionary[Vector2i, int] = visible_cells(["noah"])
	for cell: Vector2i in lit:
		image.set_pixelv(cell, clear)
	if soften:
		# Размываем только границу. Источником сведений о бойцах остаётся Perception.
		var border: Dictionary[Vector2i, bool] = {}
		for cell: Vector2i in lit:
			for d: Vector2i in WorldState.DIRS:
				if not lit.has(cell + d):
					border[cell] = true
					if Grid.astar.is_in_boundsv(cell + d):
						border[cell + d] = true
		for cell: Vector2i in border:
			var weight: float = 0.32 if lit.has(cell) else 0.0
			for d: Vector2i in WorldState.DIRS:
				if lit.has(cell + d):
					weight += 0.11 if d.length_squared() == 1 else 0.06
			image.set_pixelv(cell, WorldView.COLOR_DARK.lerp(clear, weight))
	return image


func _fade_watch(active: bool) -> void:
	if _shown == active:
		return
	_shown = active
	if _fade != null:
		_fade.kill()
	var mat: ShaderMaterial = _watch.material_override
	if not active:
		_watch.hide()
		return
	_watch.show()
	mat.set_shader_parameter("opacity", 0.0)
	_fade = create_tween()
	_fade.tween_property(mat, "shader_parameter/opacity", 1.0, 0.16)


## В рисованном лагере свет дают сами очаги. Цвет клеток используется
## только в схематических сценах. Видимость и обнаружение считает Senses.
static func night_tint(size: Vector2i, painted: bool) -> Image:
	var tint := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	if painted:
		tint.fill(NIGHT[Senses.DARK])
	else:
		var key: String = Senses.static_light_key()
		for y: int in range(size.y):
			for x: int in range(size.x):
				tint.set_pixel(x, y, NIGHT[Senses.light_at(Vector2i(x, y), key)])
	return tint


func update_sight(watchers: Array[String]) -> void:
	var soften: bool = soften_exploration or not WorldState.combat.is_empty()
	if _soft_light != soften:
		_soft_light = soften
		for layer: MeshInstance3D in [_night, _dark]:
			var mat: StandardMaterial3D = layer.material_override
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR if soften else BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var light: String = Senses.view_light_key() + ("#paint" if soften_exploration else "")
	# В лагере ночь постепенно окрашивает землю. Маски обнаружения не трогаем.
	var strength := SkyCycle.dusk(WorldState.step) if soften_exploration else (0. if Clock.is_daylight(WorldState.step) else 1.)
	if soften_exploration:
		var night_mat := _night.material_override as StandardMaterial3D
		night_mat.albedo_color = Color(1.,1.,1.,strength)
	if light != _light_key or _night.visible != (strength > 0.):
		_light_key = light
		_night.visible = strength > 0.
		if _night.visible:
			_paint(_night, night_tint(_size, soften_exploration))
	var noah_sight: Array = [light, WorldState.noah_cell(), CampSight.key(), Body.view_minus(), soften]
	if noah_sight != _noah_key:
		_noah_key = noah_sight
		_paint(_dark, dark_mask(_size, soften))

	var sneaking: bool = WorldState.sneak and WorldState.combat.is_empty()
	_lines.visible = sneaking
	if not sneaking:
		_fade_watch(false)
		_watch_key.clear()
		sight.clear()
		return
	_update_borders()
	_fade_watch(not watchers.is_empty())
	if watchers.is_empty():
		_watch_key.clear()
		sight.clear()
		return
	var key: Array = [light, WorldState.step, WorldState.noah_cell(), WorldState.hidden,
			Perception.frozen(), Head.skill_rank("stealth"), WorldState.path.is_empty(),
			WorldState.busy_action, WorldState.items.get("hands", ""), exposed]
	for who: String in watchers:
		key.append([who, WorldState.person_cell(who), WorldState.person_dir(who)])
	if key == _watch_key:
		return
	var changing: bool = not _watch_key.is_empty()
	_watch_key = key
	sight = danger_cells(watchers)
	var image: Image = watch_mask(_size, sight)
	if exposed:
		image.set_pixelv(WorldState.noah_cell(), Color.RED)
	var field: ShaderMaterial = _watch.material_override
	if _watch_texture == null:
		_watch_texture = ImageTexture.create_from_image(image)
		_previous_texture = ImageTexture.create_from_image(image)
		field.set_shader_parameter("sight", _watch_texture)
		field.set_shader_parameter("previous_sight", _previous_texture)
	else:
		_watch_texture.update(image)
		if _change != null:
			_change.kill()
		if changing:
			_previous_texture.update(_last_mask)
			field.set_shader_parameter("reveal", 0.35)
			_change = create_tween()
			_change.tween_property(field, "shader_parameter/reveal", 1.0, 0.14)
		else:
			field.set_shader_parameter("reveal", 1.0)
	_last_mask = image


## При наложении взглядов остаётся худшее последствие. Видимая безопасная клетка
## (0) отличается от клетки вне конуса (ключа нет).
static func danger_cells(watchers: Array[String]) -> Dictionary[Vector2i, int]:
	var result: Dictionary[Vector2i, int] = {}
	for who: String in watchers:
		var danger: Dictionary = Perception.danger_map(who)
		for cell: Vector2i in danger:
			result[cell] = maxi(result.get(cell, -1), danger[cell])
	return result


static func watch_mask(size: Vector2i, cells: Dictionary[Vector2i, int]) -> Image:
	var pixels: PackedByteArray = PackedByteArray()
	pixels.resize(size.x * size.y)
	for cell: Vector2i in cells:
		pixels[cell.y * size.x + cell.x] = [64, 128, 255][cells[cell]]
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, pixels)


func _update_borders() -> void:
	var zones: Array[Dictionary] = Perception.zones_now()
	if zones == _access_key:
		return
	_access_key = zones
	var mesh: ImmediateMesh = _lines.mesh
	mesh.clear_surfaces()
	if zones.is_empty():
		return
	# Рисуем только периметр места, без сетки внутри. Отступ разводит смежные границы.
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for zone: Dictionary in zones:
		if not (zone.get("cells", []) as Array).is_empty():
			mesh.surface_set_color(BORDERS[zone.access])
			for point: Vector2 in floor_edges(zone.cells):
				mesh.surface_add_vertex(Vector3(point.x, 0, point.y))
			continue
		var r: Array = zone.rect
		var rect := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])).grow(-.045)
		mesh.surface_set_color(BORDERS[zone.access])
		var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y),
				rect.end, Vector2(rect.position.x, rect.end.y)]
		for i: int in 4:
			for point: Vector2 in [corners[i], corners[(i + 1) % 4]]:
				mesh.surface_add_vertex(Vector3(point.x, 0, point.y))
	mesh.surface_end()


## Край пола постройки: пары точек по сторонам клеток, за которыми пола нет (#506).
static func floor_edges(cells: Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var inside: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in cells:
		inside[cell] = true
	for cell: Vector2i in cells:
		var a: Vector2 = Vector2(cell)
		var sides: Array = [[Vector2i.UP, a, a + Vector2.RIGHT], [Vector2i.DOWN, a + Vector2.DOWN, a + Vector2.ONE],
				[Vector2i.LEFT, a, a + Vector2.DOWN], [Vector2i.RIGHT, a + Vector2.RIGHT, a + Vector2.ONE]]
		for side: Array in sides:
			if not inside.has(cell + side[0]):
				out.append_array([side[1], side[2]])
	return out
