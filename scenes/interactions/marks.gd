extends Node2D
const Targets = preload("targets.gd")
const Signs = preload("glyphs.gd")
const Edges = preload("silhouettes.gd")
const TONES := [Color("82ac9a98"), Color("9ae6cba8"), Color("92f0d7ec"), Color("cdfce9")]
var targets := Targets.new()
var view: WorldView
var hud: Hud
var edges := Edges.new()
var badges: Array[Dictionary] = []
var borders: Array[Dictionary] = []
var _camp: Dictionary = {}
var _old_alt := false
var _parts: Dictionary = {}
var _floors: Dictionary[String, Rect2i] = {}
var _floor_source: Dictionary = {}
var _next_commands := 0
var _reserved: Array[Rect2] = []
const NIGHT_OBJECT := 4

## Весь ряд движется вместе. Не записываем свои области в раскладку мира.
static func badge_box(screen: Rect2, goal: Rect2, busy: Array[Rect2]) -> Rect2:
	var area := screen.grow(-6.0)
	var box := WorldView.FigureLabels.place(area, goal.get_center(), goal.size, busy, Rect2())
	# Чуть сдвигаем ряд, если над краем имени стоит другой человек.
	for offset: float in [-.25, .25, -.5, .5]:
		if goal.position.distance_squared_to(box.position) <= pow(goal.size.x * absf(offset), 2):
			break
		var anchor := goal.get_center() + Vector2(goal.size.x * offset, 0)
		var candidate := WorldView.FigureLabels.place(area, anchor, goal.size, busy, Rect2())
		if goal.position.distance_squared_to(candidate.position) >= goal.position.distance_squared_to(box.position):
			continue
		var clear := true
		for obstacle: Rect2 in busy:
			if candidate.intersects(obstacle.grow(3.0)):
				clear = false
				break
		if clear:
			box = candidate
	for other: Rect2 in busy:
		if box.intersects(other.grow(3.0)):
			return Rect2()
	return box



func bind(world: WorldView, ui: Hud) -> void:
	view = world
	hud = ui
	var stage := view.get_node_or_null("CampBackdrop")
	if stage:
		_camp = stage.get("objects")
	process_priority = 3
	edges.show_behind_parent = true
	add_child(edges)


func pointed() -> String:
	var key := view.pointed_target()
	if key != "":
		return key
	var cell := view.hover_cell
	if cell.x < 0:
		return ""
	var best := ""
	var area := 2147483647
	for candidate: String in targets.ids:
		if candidate.begins_with("zone:"):
			var rect: Rect2i = Rules.ctx().zone_rects[candidate.get_slice(":", 1)]
			if rect.has_point(cell) and rect.get_area() < area:
				best = candidate
				area = rect.get_area()
	return best


var card: Dictionary = {}
var card_key := ""


## Где на экране знак цели; пусто — его сейчас не видно.
func badge(key: String) -> Rect2:
	for row: Dictionary in badges:
		if row.key == key:
			return row.box
	return Rect2()


## Знак цели под мышью: щелчок по нему — само действие.
func badge_at(point: Vector2) -> String:
	for row: Dictionary in badges:
		if (row.box as Rect2).grow(4).has_point(point):
			return row.key
	return ""


## Действия, которые можно начать прямо сейчас у этой цели.
func ready_actions(key: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in targets.ids.get(key, []):
		if Actions.can_start(id):
			out.append(id)
	return out


func hint() -> String:
	card = {}
	var key := pointed()
	card_key = key
	# Пока Ной занят, список чужих дел только мешает: что он делает — над ним самим (#503).
	if key == "" or not targets.has_target(key) or not WorldState.combat.is_empty() or WorldState.busy_action != "":
		return ""
	card = without_row(targets.describe(key, true), row_titles())
	return card.tip


## Что уже написано на кнопках нижнего ряда.
func row_titles() -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in hud._buttons:
		var action: Dictionary = Actions.actions.get(entry.id, {})
		out.append(str(action.get("label", entry.label)))
	return out


## Карточка не повторяет нижний ряд (#514): действие с кнопкой есть на кнопке, там же и пояснение.
## Название и состояние предмета остаются; у места без них карточки нет.
static func without_row(info: Dictionary, titles: Array[String]) -> Dictionary:
	var rows: Array[Dictionary] = []
	for row: Dictionary in info.rows:
		if not (row.ready and titles.has(str(row.title))):
			rows.append(row)
	if rows.size() == info.rows.size():
		return info
	var out := info.duplicate()
	out.rows = rows
	var lines := PackedStringArray()
	if info.title != "": lines.append(info.title)
	for row: Dictionary in rows:
		lines.append(row.title)
		if row.detail != "": lines.append(row.detail)
	out.tip = "\n".join(lines)
	return out


func _process(_delta: float) -> void:
	if not is_instance_valid(view) or not is_instance_valid(hud):
		return
	var camera := get_viewport().get_camera_3d()
	var peace := WorldState.combat.is_empty() and not view.held and not view.is_playing()
	if peace and not Hud.debug:
		for label: Label3D in view._objects.values():
			label.hide()
	# Оставляем inspect_all для лута и боевых подписей, заменяем старую заливку мирных целей.
	if view.inspect_all and not _old_alt and peace:
		for mat: StandardMaterial3D in view._glow:
			mat.emission_enabled = false
		for data: Dictionary in view._people.values():
			var fig: PersonFigure = data.get("figure")
			if fig and fig.glow and view._glow.has(fig.glow):
				fig.show_inspection(false)
		for tile: MeshInstance3D in view._zones.get_children():
			tile.layers = 0
	_old_alt = view.inspect_all and peace
	var active := peace and camera != null and view.is_visible_in_tree() and not hud.is_modal() \
			and not Clock.menu_open and not Dialogues.is_open() and not Hud.debug
	var control := get_viewport().gui_get_hovered_control()
	var focus := ""
	if active:
		var now := Time.get_ticks_msec()
		if now >= _next_commands:
			targets.refresh_commands()
			_next_commands = now + 150
		focus = pointed() if control == null else hud.hovered_button_target(control)
	update_marks(camera, active, focus, view.inspect_all)


## Рамка места: у палатки — по её полу, а не по двору вокруг (#506).
func floor_box(id: String) -> Rect2i:
	# Пол неизменен до загрузки арки. При загрузке Perception заменяет весь словарь.
	if not is_same(_floor_source, Perception.zone_access_data):
		_floor_source = Perception.zone_access_data
		_floors.clear()
	if _floors.has(id):
		return _floors[id]
	var inside: Dictionary = (Perception.zone_access_data.get(id, {}) as Dictionary).get("inside", {})
	if inside.is_empty():
		return Rules.ctx().zone_rects[id]
	var box := Rect2i(inside.keys()[0], Vector2i.ONE)
	for cell: Vector2i in inside:
		box = box.merge(Rect2i(cell, Vector2i.ONE))
	_floors[id] = box
	return box


func _distance_zone(rect: Rect2i) -> int:
	var cell := WorldState.noah_cell()
	return Rules.dist(cell, cell.clamp(rect.position, rect.end - Vector2i.ONE))


# У очага подсвечиваем камни. Контур внутренних поленьев пробивался поверх огня.
static func hearth_edges(meshes: Array) -> Array:
	var ring := meshes.filter(func(part: MeshInstance3D) -> bool: return part.name.begins_with("rubble"))
	return ring if not ring.is_empty() else meshes


func _mesh_list(root: Node3D, key: String) -> Array:
	var signature := [root.get_instance_id(), root.get_node_or_null("State"), root.get_child_count()]
	if _parts.has(key) and _parts[key].signature == signature:
		return _parts[key].meshes
	var meshes: Array = []
	if root is MeshInstance3D:
		meshes.append(root)
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if part.layers == 0 or part.mesh is TorusMesh:
			continue
		# QuadMesh наследует PlaneMesh. Отдельно сохраняем вырезанные
		# по альфе знамя и щит, не включая плоские тени на земле.
		if part.mesh is PlaneMesh and not Edges.painted_flag(part):
			continue
		if part.get_parent().name in [&"Smoke", &"Flame"]:
			continue
		meshes.append(part)
	var hearth: bool = _camp.get(key.get_slice(":", 1)) == root and not root.find_children("*", "OmniLight3D", false, false).is_empty()
	if hearth:
		meshes = hearth_edges(meshes)
	_parts[key] = {"signature": signature, "meshes": meshes, "hearth": hearth}
	return meshes


func update_marks(cam: Camera3D, active: bool, focus: String, inspect: bool) -> void:
	edges.begin(cam)
	badges.clear()
	_reserved.clear()
	if active and view and view.figure_labels().laid_for(cam):
		_reserved.assign(view.figure_labels().occupied_rects())
	borders.clear()
	if active:
		for key: String in targets.ids:
			_one(key, cam, focus == key, inspect)
		if not borders.is_empty() and not _reserved.is_empty():
			borders = clip_borders(borders, _reserved)
	edges.finish()
	queue_redraw()


## Штрих лежит на земле. Убираем только перекрытые части, сохраняя
## свободные отрезки даже если длинная сторона пересекает несколько фигур.
static func clip_borders(rows: Array[Dictionary], busy: Array[Rect2]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Dictionary in rows:
		var line: PackedVector2Array = row.line
		var area := Rect2(line[0], Vector2.ZERO)
		for p: Vector2 in line:
			area = area.expand(p)
		var pieces: Array[PackedVector2Array] = [line]
		for rect: Rect2 in busy:
			var box := rect.grow(3.)
			if not box.intersects(area, true):
				continue
			var polygon := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y),
					box.end, Vector2(box.position.x, box.end.y)])
			var kept: Array[PackedVector2Array] = []
			for piece: PackedVector2Array in pieces:
				kept.append_array(Geometry2D.clip_polyline_with_polygon(piece, polygon))
			pieces = kept
			if pieces.is_empty():
				break
		for piece: PackedVector2Array in pieces:
			if piece.size() > 2 or (piece.size() == 2 and piece[0].distance_squared_to(piece[1]) > 9.):
				result.append({"line": piece, "color": row.color})
	return result


func _one(key: String, cam: Camera3D, focused: bool, inspect: bool) -> void:
	if not targets.has_target(key):
		return
	var kind := key.get_slice(":", 0)
	var id := key.get_slice(":", 1)
	var root: Node3D
	var anchor: Vector3
	var zone: Rect2i
	var distance: int
	match kind:
		"object":
			var body: Node3D = view._object_bodies.get(id)
			if not body or not body.is_visible_in_tree():
				return
			root = body
			if not body.has_node("State") and not body.has_node("Appearance"):
				root = _camp.get(id, body)
			distance = Rules.dist(WorldState.noah_cell(), Actions.object_cells.get(id, Vector2i(-99, -99)))
			anchor = body.global_position + Vector3.UP * .68
		"npc":
			root = view._people.get(id, {}).get("node")
			if not root or not root.is_visible_in_tree() or not WorldState.npcs.has(id) or WorldState.npcs[id].out != "":
				return
			distance = Rules.dist(WorldState.noah_cell(), WorldState.person_cell(id))
			anchor = root.global_position + Vector3.UP * 2.1
		"zone":
			zone = floor_box(id)
			distance = _distance_zone(zone)
			anchor = Wayfinding.ground_center(zone)
		_: return
	if not inspect and not focused and distance > Targets.RANGE_CELLS:
		return
	var screen := cam.unproject_position(anchor)
	var bounds := get_viewport_rect()
	var meshes: Array
	var hearth := false
	if not zone.has_area():
		if not bounds.grow(bounds.size.y * 3.0 / cam.size).has_point(screen):
			return
		meshes = _mesh_list(root, key)
		hearth = _parts[key].hearth
		if hearth:
			screen = cam.unproject_position(anchor + Vector3.UP * .4)
	# Контур большого места может попасть в кадр, даже если его знак остался за краем.
	var group := Rect2()
	if focused or inspect:
		var side := 32.0 if focused else 24.0
		group = Rect2(screen - Vector2(side * .5, side), Vector2.ONE * side)
	var show_icon := group.has_area() and bounds.intersects(group)
	var info: Dictionary = targets.describe(key, false) if show_icon else {}
	var style := 3 if focused else (2 if inspect else 1)
	var enabled: bool = info.enabled if show_icon else targets.is_enabled(key)
	if not enabled:
		style = NIGHT_OBJECT if kind == "object" and not Clock.is_daylight(WorldState.step) else 0
	if zone.has_area():
		var line := Wayfinding.zone_outline(zone, cam)
		if focused:
			borders.append({"line": line, "color": TONES[style]})
		else:
			for i: int in 4:
				var start := line[i]
				var a := start.move_toward(line[(i+3)%4], 20)
				var b := start.move_toward(line[i+1], 20)
				borders.append({"line": PackedVector2Array([a,start,b]), "color": TONES[style]})
	else:
		for part: Variant in meshes:
			if is_instance_valid(part):
				edges.trace(part, style, hearth)
	if show_icon:
		var role := primary(info)
		if role.is_empty(): return
		group = badge_box(bounds, group, _reserved)
		if not group.has_area(): return
		_reserved.append(group)
		badges.append({"key": key, "icon": Signs.icon(role), "box": group,
				"alpha": 1.0 if info.active.has(role) else .52})


static func primary(info: Dictionary) -> String:
	if "say" in info.active: return "say"
	for role: String in info.icons:
		if role in info.active: return role
	return "" if info.icons.is_empty() else str(info.icons[0])


func _draw() -> void:
	for row: Dictionary in borders:
		draw_polyline(row.line, Color("172122a0"), 3.0, true)
		draw_polyline(row.line, row.color, 1.5, true)
	for row: Dictionary in badges:
		draw_texture_rect(row.icon, row.box, false, Color(1,1,1,row.alpha))
