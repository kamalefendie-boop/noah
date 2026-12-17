class_name WorldView
extends Node3D
## Вид мира из серых примитивов (Ной — модель с анимациями). Только производное от WorldState
## и данных карты: пересоздаётся целиком после каждого отката и ничего не хранит.
## Клетка (x, y) — квадрат 1×1 м с центром в (x + 0,5; 0; y + 0,5).

const COLOR_GROUND: Color = Color(0.36, 0.36, 0.34)
const COLOR_GRID: Color = Color(0.28, 0.28, 0.27)
const COLOR_TENT: Color = Color(0.55, 0.55, 0.53)
const COLOR_TREE: Color = Color(0.42, 0.44, 0.40)
const COLOR_CAULDRON: Color = Color(0.2, 0.2, 0.2)
const COLOR_NOAH: Color = Color(0.85, 0.85, 0.82)
const COLOR_TARGET: Color = Color(0.9, 0.9, 0.9, 0.5)
const COLOR_INK: Color = Color(0.05, 0.05, 0.07)
## Слово над бойцом (лента боя, U13): высота над клеткой и сколько держится.
const WORD_HEIGHT: float = 2.3
const WORD_SECONDS: float = 1.4
## Ход Ноя (U15): куда дойдёт, укрытие, край поля, путь и клетки под ударом на пути.
const COLOR_REACH: Color = Color(0.9, 0.88, 0.8, 0.16)
const COLOR_REACH_COVER: Color = Color(0.45, 0.7, 0.45, 0.32)
const COLOR_FIELD_EDGE: Color = Color(0.9, 0.65, 0.3, 0.28)
const COLOR_PATH: Color = Color(0.95, 0.92, 0.82, 0.85)
const COLOR_PATH_THREAT: Color = Color(0.9, 0.2, 0.15, 0.9)
## Край поля боя рисуется в этом радиусе вокруг Ноя.
const EDGE_RADIUS: int = 12
## Сектора удара: 0 — нож не возьмёт, 1 — рана, 2 — две, 3 — три.
const SECTOR_COLORS: Array[Color] = [Color(0.35, 0.35, 0.38, 0.55), Color(0.85, 0.68, 0.25, 0.5),
		Color(0.85, 0.3, 0.2, 0.55), Color(0.6, 0.08, 0.08, 0.65)]

## Строка боя дошла в показе до своего места (Combat.tell во время хода остальных): лента и слово над бойцом.
signal said(text: String, who: String, word: String)

var noah: Node3D
var _target: MeshInstance3D
var _facing: Vector3 = Vector3(0, 0, 1)
## Люди: код -> {node, label, facing}
var _people: Dictionary = {}
var _activity_labels: Dictionary = {}
## Клеточный обзор в игре. Отдельный сужающийся конус — только для показа смерти.
var _stealth: StealthOverlay
var _dark: MeshInstance3D
var _dark_mesh: ImmediateMesh
## Бойцы, вещи на земле, ножи в бою, предметы окружения.
var _units: Dictionary = {}
var _loose: Node3D
var _pieces: Dictionary = {}
var _objects: Dictionary = {}
var _object_bodies: Dictionary = {}
var _field: Dictionary = {}
const STATE_WORDS: Dictionary = {
	"shown": "показана мерка", "ready": "готово",
	"full": "доверху", "empty": "пусто", "drugged": "с примесью", "ok": "в порядке",
	"sawn": "виден подпил", "lit": "горит", "out": "потушен",
}
## Alt: мягкая подсветка мирных целей без имён. В бою подсветкой поля ведает Combat.
var inspect_all: bool = false
var _zones: Node3D
var _glow: Array[StandardMaterial3D] = []
var _item_material: StandardMaterial3D
var _focus_id: String = ""
var _focus_cell: Vector2i
var _focus_glow: StandardMaterial3D
var _pickable: Array[MeshInstance3D] = []
var _pointed: MeshInstance3D
var _pointer_hit: FigurePick
var _observer_cell: Vector2i
var _observer_dir: int
const FigureLabels = preload("res://scenes/figure_labels.gd")
var _figure_labels: FigureLabels = FigureLabels.new()
const COLOR_ENEMY: Color = Color(0.55, 0.22, 0.2)
const COLOR_ITEM: Color = Color(0.85, 0.75, 0.3)
const COLOR_DARK: Color = Color(0.02, 0.02, 0.04, 0.55)
const COLOR_SMOKE: Color = Color(0.75, 0.75, 0.78, 0.55)
const COLOR_OIL: Color = Color(0.12, 0.1, 0.05, 0.8)
const COLOR_FIELD: Color = Color(0.85, 0.7, 0.25, 0.5)  # предмет на поле, с которым можно что-то сделать
## Показ хода остальных: на ускорении x5, а когда целятся в Ноя — как есть (x1).
## Секунды на событие: [обычно, когда целятся в Ноя].
const PLAY_STEP: Array[float] = [0.075, 0.375]
const PLAY_TURN: Array[float] = [0.03, 0.15]
const PLAY_HIT: Array[float] = [0.15, 0.6]
var _play_serial: int = -1
var _play: Array[Dictionary] = []
var _play_i: int = 0
var _play_left: float = 0.0
var _show_pos: Dictionary = {}
var _show_dir: Dictionary = {}
## Клетка под курсором (ставит лагерь): планы союзников видны при наведении.
var hover_cell: Vector2i = Vector2i(-99, -99)
## Пятна на одной клетке перекрываются. Наверху последняя запись журнала.
var _death_lines: Dictionary = {}
## Следы в мире (Отклик, #123): «клетка:подпись» -> подпись над пятном.
var _trace_labels: Dictionary = {}
const COLOR_TRACE: Color = Color(0.12, 0.09, 0.07)
const TRACE_HEIGHT: float = 0.012


static func cell_center(cell: Vector2i) -> Vector3:
	return Vector3(float(cell.x) + 0.5, 0.0, float(cell.y) + 0.5)


func _ready() -> void:
	# Новая сцена (после отката) старую пачку показа не проигрывает.
	_play_serial = Combat.show_serial
	_build_ground()
	_build_props()
	_build_death_marks()
	_build_noah()
	_build_people()
	_build_objects()
	_build_highlights()
	_stealth = StealthOverlay.new()
	add_child(_stealth)
	_build_dark()
	_loose = Node3D.new()
	add_child(_loose)
	_update_noah()
	_noah_last_pos = noah.position
	_animate_noah(0.0)
	_update_people()
	refresh()


func _process(delta: float) -> void:
	if not visible:
		return  # сон под чёрным экраном
	if held:
		# Показ смерти: мир уже восстановлен, а здесь — последний миг старого. Ничего не читаем из мира,
		# только конус зрения сужается (анимация смерти идёт в своём AnimationPlayer).
		_draw_dark(_held_dark["c"], float(_held_dark["facing"]), float(_held_dark["near"]) * cone,
				float(_held_dark["half"]) * cone)
		return
	_advance_play(delta)
	_update_noah()
	_animate_noah(delta)
	_pointed = _body_under_cursor()
	_update_people()
	_update_unit_labels()
	_figure_labels.layout(get_viewport().get_camera_3d(), noah, _people, _units, _pointed)
	_update_objects()
	_update_highlights()
	_stealth.update_sight(_watchers())
	_update_threats()
	_update_sectors()
	_update_noah_turn()
	_update_routine()


## Только видимые и бодрствующие. Наведение на фигурку важнее клетки под ней.
func _watchers() -> Array[String]:
	var watchers: Array[String] = []
	if not WorldState.sneak or not WorldState.combat.is_empty():
		return watchers
	for code: String in _people:
		var p: Dictionary = _people[code]
		if not (p["node"] as Node3D).visible or not Perception.present(code):
			continue
		if _hovering(code):
			return [code]
		watchers.append(code)
	return watchers


## Чужие шаги, которые слышит Ной: волна тише и меньше, чем от шума (только показ).
func show_footstep(cell: Vector2i, radius: int) -> void:
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.95
	torus.outer_radius = 1.0
	ring.mesh = torus
	var m: StandardMaterial3D = _mat(Color(0.8, 0.8, 0.9, 0.35), true)
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = cell_center(cell) + Vector3(0, 0.05, 0)
	ring.scale = Vector3(0.2, 0.05, 0.2)
	add_child(ring)
	var tw: Tween = create_tween()
	tw.tween_property(ring, "scale", Vector3(float(radius), 0.05, float(radius)), 0.5)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.5)
	tw.tween_callback(ring.queue_free)


# --- значки намерений и «увидел — знаю» ------------------------------------

## Надпись значка над бойцом: отдельная от имени, чтобы твёрдость значка была видна.
func _make_intent_label(parent: Node3D, y: float) -> Label3D:
	var l: Label3D = Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 38
	l.pixel_size = 0.009
	l.position = Vector3(0, y, 0)
	parent.add_child(l)
	return l


## Значок по памяти боя: бледный — Ной видел этот план раз, плотнее — два, твёрдый с контуром —
## три и больше (правило трёх раз, без цифр). Угроза Ною — красным.
func _style_intent(l: Label3D, uid: String, hovered: bool) -> void:
	var text: String = Combat.icon(uid, hovered)
	# Значок описывает намерение, но не называет другую фигуру (в том числе незнакомую).
	if not text.is_empty() and not Hud.debug:
		var plan: String = str(Combat.shown_icons()[uid]["value"])
		var target: String = plan.get_slice(":", 1) if plan.contains(":") else ""
		if not target.is_empty() and target != Combat.NOAH:
			var unit: Dictionary = WorldState.combat["units"].get(target, {})
			text = text.trim_suffix(str(unit.get("name", target))).strip_edges().trim_suffix(" от").trim_suffix(" в")
	l.text = text
	if text == "":
		return
	var n: int = Combat.icon_strength(uid)
	var threat: bool = text.contains("Ноя") and not text.contains("прикроет")
	var base: Color = Color(1.0, 0.45, 0.35) if threat else Color(0.9, 0.86, 0.75)
	base.a = [0.75, 0.75, 0.88, 1.0][clampi(n, 0, 3)]  # U17: бледный, но читается
	l.modulate = base
	# «Сколько раз видел» — точки под значком: • / •• / ••• (правило трёх раз).
	l.text = "%s\n%s" % [text, "•".repeat(clampi(n, 1, 3))]
	l.outline_size = [0, 0, 4, 16][clampi(n, 0, 3)]
	l.outline_modulate = Color(0.05, 0.04, 0.03, base.a)


var _threat_root: Node3D
var _threat_key: String = ""


## «Увидел — знаю»: в ход Ноя при наведении на клетку подсвечены клетки, которые видимые
## противники держат под ударом, — только у оружия, реакцию которого Ной уже видел.
func _update_threats() -> void:
	if _threat_root == null:
		_threat_root = Node3D.new()
		add_child(_threat_root)
	var on: bool = Combat.is_noah_turn() and not is_playing() and Grid.is_walkable(hover_cell)
	var key: String = "" if not on else "%s:%d:%d:%d" % [hover_cell, int(WorldState.combat["turn"]),
			int(WorldState.combat["moves"]), Combat.show_serial]
	if key == _threat_key:
		return
	_threat_key = key
	for ch: Node in _threat_root.get_children():
		ch.queue_free()
	if not on:
		return
	for cell: Vector2i in Combat.known_threat_cells():
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.92, 0.02, 0.92)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = box
		mi.material_override = _mat(Color(0.75, 0.18, 0.12, 0.45), true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = cell_center(cell) + Vector3(0, 0.03, 0)
		_threat_root.add_child(mi)


var _sector_root: Node3D
var _sector_key: String = ""
## Боец под курсором в ход Ноя, вокруг которого нарисованы сектора удара ("" — нет). Читает CombatHud.
var sector_uid: String = ""


## Сектора удара (#4): в ход Ноя при наведении на видимого врага — восемь клеток вокруг него
## цветом исхода удара ножом Ноя с той стороны (Combat.blow_preview): не возьмёт / рана / две / три.
func _update_sectors() -> void:
	if _sector_root == null:
		_sector_root = Node3D.new()
		add_child(_sector_root)
	var uid: String = Combat.target_at(hover_cell) if Combat.is_noah_turn() and not is_playing() else ""
	sector_uid = uid
	var key: String = "" if uid == "" else "%s:%s:%d:%d:%d" % [uid, hover_cell, int(WorldState.combat["turn"]),
			int(WorldState.combat["moves"]), Combat.show_serial]
	if key == _sector_key:
		return
	_sector_key = key
	for ch: Node in _sector_root.get_children():
		ch.queue_free()
	if uid == "":
		return
	var pv: Dictionary = Combat.blow_preview(uid)
	var u: Dictionary = WorldState.combat["units"][uid]
	var tc: Vector2i = Vector2i(int(u["x"]), int(u["y"]))
	for k: int in range(8):
		var cell: Vector2i = tc + WorldState.DIRS[k]
		if not Grid.is_walkable(cell):
			continue
		var n: int = int(pv.get(Combat.side_of(tc, int(u["dir"]), cell), 0))
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.86, 0.02, 0.86)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = box
		mi.material_override = _mat(SECTOR_COLORS[clampi(n, 0, SECTOR_COLORS.size() - 1)], true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = cell_center(cell) + Vector3(0, 0.035, 0)
		_sector_root.add_child(mi)


var _turn_root: Node3D
var _turn_key: String = ""


## Ход Ноя (U15): куда дойдёт (светлые клетки), укрытия среди них, край поля боя, путь под курсором
## (точки; клетки под ударом, которые Ной знает, — красные). Только показ.
func _update_noah_turn() -> void:
	if _turn_root == null:
		_turn_root = Node3D.new()
		add_child(_turn_root)
	var on: bool = Combat.is_noah_turn() and not is_playing()
	var key: String = "" if not on else "%s:%d:%d:%s:%d" % [hover_cell, int(WorldState.combat["turn"]),
			int(WorldState.combat["moves"]), WorldState.combat["acted"], Combat.show_serial]
	if key == _turn_key:
		return
	_turn_key = key
	for ch: Node in _turn_root.get_children():
		ch.queue_free()
	if not on:
		return
	var reach: Dictionary = CombatNoah.noah_reach()
	for cell: Variant in reach:
		_turn_patch(cell, COLOR_REACH_COVER if CombatNoah.hide_spot(cell) else COLOR_REACH, 0.92, 0.012)
	if CombatNoah.hide_spot(WorldState.noah_cell()):
		_turn_patch(WorldState.noah_cell(), COLOR_REACH_COVER, 0.92, 0.012)
	var zone: String = str(WorldState.combat.get("zone", ""))
	if zone != "":
		var me: Vector2i = WorldState.noah_cell()
		for dy: int in range(-EDGE_RADIUS, EDGE_RADIUS + 1):
			for dx: int in range(-EDGE_RADIUS, EDGE_RADIUS + 1):
				var cell: Vector2i = me + Vector2i(dx, dy)
				if not Rules.in_zone(cell, zone) or not Grid.is_walkable(cell):
					continue
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if Grid.is_walkable(cell + d) and not Rules.in_zone(cell + d, zone):
						_turn_patch(cell, COLOR_FIELD_EDGE, 0.92, 0.016)
						break
	if reach.has(hover_cell):
		var threats: Array[Vector2i] = Combat.known_threat_cells()
		for cell: Vector2i in CombatNoah.path_for_noah(hover_cell):
			_turn_patch(cell, COLOR_PATH_THREAT if threats.has(cell) else COLOR_PATH, 0.28, 0.05)


func _turn_patch(cell: Vector2i, color: Color, size: float, y: float) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(size, 0.02, size)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = _mat(color, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = cell_center(cell) + Vector3(0, y, 0)
	_turn_root.add_child(mi)


var _routine_root: Node3D
var _routine_key: String = ""


## Знание в мире (раздел 8): при наведении на видимого человека, чей распорядок Ной выследил
## (факт с routine_of), — пунктир от него к его следующей точке распорядка. Только показ.
func _update_routine() -> void:
	if _routine_root == null:
		_routine_root = Node3D.new()
		add_child(_routine_root)
	var who: String = ""
	if WorldState.combat.is_empty():
		for code: Variant in _people:
			var npc: Dictionary = WorldState.npcs.get(code, {})
			if not npc.is_empty() and _hovering(str(code)) \
					and (_people[code]["node"] as Node3D).visible and Knowledge.routine_known(str(code)):
				who = str(code)
	var key: String = "" if who == "" else "%s:%d" % [who, WorldState.step / Clock.STEPS_PER_MINUTE]
	if key == _routine_key:
		return
	_routine_key = key
	for ch: Node in _routine_root.get_children():
		ch.queue_free()
	if who == "":
		return
	var from: Vector2i = WorldState.person_cell(who)
	var to: Vector2i = Schedules.next_cell(who, WorldState.step)
	if to.x < 0 or to == from:
		return
	var n: int = maxi(absi(to.x - from.x), absi(to.y - from.y))
	for i: int in range(1, n + 1, 2):
		var t: float = float(i) / float(n)
		var p: Vector3 = cell_center(from).lerp(cell_center(to), t)
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.35, 0.02, 0.35)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = box
		mi.material_override = _mat(Color(0.9, 0.82, 0.55, 0.7), true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = p + Vector3(0, 0.04, 0)
		_routine_root.add_child(mi)


## Одинаковая шкала над человеком и у края кадра. В кадре рисуем только внимание и погоню.
func attention_marks(camera: Camera3D, rect: Rect2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var center: Vector2 = rect.get_center()
	var all: Array[Array] = []
	for code: Variant in _people:
		all.append([str(code), _people[code]["node"], false])
	for uid: Variant in _units:
		all.append([str(uid), _units[uid]["node"], true])
	for e: Array in all:
		var node: Node3D = e[1]
		if not is_instance_valid(node) or not node.visible:
			continue
		var p: Vector2 = camera.unproject_position(node.global_position + Vector3(0, 1.6, 0))
		var edge: bool = not rect.has_point(p)
		var code: String = e[0]
		var mark: String = ""
		var fill: float = 0.0
		var alert: bool = false
		if bool(e[2]):
			if not edge:
				continue
			mark = "!"
		elif WorldState.npcs.has(code):
			if str(WorldState.npcs[code]["out"]) == "dead":
				continue
			alert = int(WorldState.npc_state(code, "alert")) > 0
			if WorldState.combat.is_empty():
				mark = Perception.notice_mark(code)
				if mark == "?":
					fill = clampf(float(WorldState.npcs[code]["notice"]) / Senses.notice_full(), 0.0, 1.0)
		if not edge:
			if mark == "":
				continue
			p = camera.unproject_position(node.global_position + Vector3(0, 2.6, 0)) - Vector2(0, 24)
		var at: Vector2 = Vector2(clampf(p.x, rect.position.x, rect.end.x), clampf(p.y, rect.position.y, rect.end.y))
		out.append({"pos": at, "dir": (p - center).normalized(), "edge": edge,
				"mark": mark, "fill": fill, "alert": alert, "enemy": bool(e[2])})
	_figure_labels.attention = out
	return out


## Пересобрать то, что меняется по шагам: вещи на земле, ножи, бойцы, предметы.
func refresh() -> void:
	if held:
		return  # показ смерти: мир уже другой, вид держит последний миг старого
	var counts: Dictionary = {}
	for g: Variant in WorldState.ground:
		var e: Array = g
		_show_piece(counts, Vector2i(int(e[0]), int(e[1])), COLOR_ITEM, str(e[2]))
	if not WorldState.combat.is_empty():
		for k: Variant in WorldState.combat["knives"]:
			_show_piece(counts, Vector2i(int((k as Array)[0]), int((k as Array)[1])), Color(0.8, 0.8, 0.85), Combat.KNIFE_ITEM)
		for k: Variant in WorldState.combat["oil"]:
			_show_piece(counts, Vector2i(int((k as Array)[0]), int((k as Array)[1])), COLOR_OIL, "", 0.02)
		for k: Variant in WorldState.combat["smoke"]:
			_show_piece(counts, Vector2i(int((k as Array)[0]), int((k as Array)[1])), COLOR_SMOKE, "", 0.9)
	_update_traces(counts)
	if Combat.show_serial != _play_serial:
		_start_play()
	_update_units()
	# Предметы на поле, с которыми Ной может что-то сделать (не больше трёх): пятно и подпись.
	_field.clear()
	if Combat.is_noah_turn() and not is_playing():
		for fa: Dictionary in Combat.field_actions():
			_field[fa["object"]] = fa
			_show_piece(counts, fa["cell"], COLOR_FIELD, "", 0.03)
	_remove_unused(counts)
	_update_objects()


## Следы из журнала изменений: тёмное пятно на клетке, подпись — когда Ной рядом (или отладка).
func _update_traces(counts: Dictionary) -> void:
	var keep: Dictionary = {}
	for t: Dictionary in WorldTraces.current():
		var cell: Vector2i = t["cell"]
		_show_piece(counts, cell, COLOR_TRACE, "", TRACE_HEIGHT)
		var key: String = "%d,%d:%s" % [cell.x, cell.y, t["label"]]
		keep[key] = true
		if not _trace_labels.has(key):
			var lbl: Label3D = Label3D.new()
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.no_depth_test = true
			lbl.font_size = 26
			lbl.outline_size = 8
			lbl.pixel_size = 0.008
			lbl.modulate = Color(0.85, 0.8, 0.7)
			lbl.text = str(t["label"])
			lbl.position = cell_center(cell) + Vector3(0, 0.5, 0)
			add_child(lbl)
			_trace_labels[key] = {"label": lbl, "cell": cell}
	for key: String in _trace_labels.keys():
		var e: Dictionary = _trace_labels[key]
		if not keep.has(key):
			(e["label"] as Label3D).queue_free()
			_trace_labels.erase(key)
			continue
		(e["label"] as Label3D).visible = Hud.debug or Rules.dist(WorldState.noah_cell(), e["cell"]) <= Actions.NEAR


func _update_objects() -> void:
	for id: Variant in _objects:
		var lbl: Label3D = _objects[id]
		var cell: Vector2i = Actions.object_cells[id]
		var near: bool = Rules.dist(WorldState.noah_cell(), cell) <= Actions.NEAR
		var hovered: bool = _focus_id == id or _pointed == _object_bodies[id] or (_pointed == null and hover_cell == cell)
		var inspect: bool = inspect_all and _glow.has((_object_bodies[id] as MeshInstance3D).material_override)
		lbl.visible = Hud.debug or near or hovered or inspect or _field.has(id)
		if not lbl.visible:
			continue
		var lines: Array[String] = []
		if _field.has(id):
			var fa: Dictionary = _field[id]
			lines.append(str(fa["label"]) if bool(fa["near"]) else "%s (подойти)" % fa["label"])
		if Hud.debug or near or hovered or inspect:
			var state: String = str(WorldState.objects.get(id, ""))
			lines.append(str(Actions.object_labels[id]))
			var words: String = state if Hud.debug else str(STATE_WORDS.get(state, ""))
			if words != "":
				lines.append("(%s)" % words)
		lbl.text = "\n".join(lines)


## Для подписей не выдаём положение скрытого говорящего.
func visible_speaker(who: String) -> Node3D:
	var node: Node3D = noah if who == "noah" else _people.get(who, {}).get("node")
	return node if node != null and node.is_visible_in_tree() else null


## Тот же видимый объект, по которому показывается подпись.
func pointed_target() -> String:
	if _pointed != null and _pointed.is_visible_in_tree():
		for code: String in _people:
			if _people[code]["body"] == _pointed:
				return "npc:" + code
	for id: String in _object_bodies:
		var body: MeshInstance3D = _object_bodies[id]
		if body.is_visible_in_tree() and (body == _pointed or (_pointed == null and Actions.object_cells[id] == hover_cell)):
			return "object:" + id
	return ""


var _button_body: MeshInstance3D
var _button_light: StandardMaterial3D


## Независимо от Alt и подсветки пролога. Чужой слой не затираем.
func light_button_target(key: String) -> void:
	var body: MeshInstance3D
	if key.begins_with("npc:"):
		body = _people.get(key.trim_prefix("npc:"), {}).get("body")
	elif key.begins_with("object:"):
		body = _object_bodies.get(key.trim_prefix("object:"))
	if body != null and not body.is_visible_in_tree():
		body = null
	if _button_body == body and (body == null or body.material_overlay != null):
		return
	if _button_body != null and _button_body.material_overlay == _button_light:
		_button_body.material_overlay = null
	_button_body = body
	if body != null and body.material_overlay == null:
		if _button_light == null:
			_button_light = _mat(Color(1.0, 0.78, 0.3, 0.55), true)
		body.material_overlay = _button_light


## У идущего человека фигура уже между клетками. Выбираем её по экрану,
## а для команд возвращаем текущую клетку мира и код именно этого человека.
func pick_at(camera: Camera3D, screen: Vector2) -> FigurePick:
	# После перемещения или поворота ввод может прийти раньше следующего кадра.
	if _observer_cell != WorldState.noah_cell() or _observer_dir != WorldState.noah_dir:
		_update_people()
	var hit: FigurePick = FigurePick.new(camera, screen, _pickable)
	_pointer_hit = hit
	_pointed = hit.body
	if hit.body == null:
		return hit
	for code: String in _people:
		if hit.body != _people[code]["body"]:
			continue
		if Perception.can_see("noah", code):
			hit.cell = WorldState.person_cell(code)
			if str(WorldState.npcs[code]["out"]) == "":
				hit.person = code
		else:
			hit.body = null
			_pointed = null
		return hit
	for uid: String in _units:
		if hit.body == _units[uid]["body"]:
			var pos: Vector3 = (_units[uid]["node"] as Node3D).position
			hit.cell = Vector2i(floori(pos.x), floori(pos.z))
			break
	return hit


## Лагерь уже пересёк луч с моделями при расчёте взгляда в этом кадре.
## Сцена исследования может переопределить наведение при открытом меню.
func _body_under_cursor() -> MeshInstance3D:
	if hover_cell.x < 0 or get_viewport().gui_get_hovered_control() != null:
		_pointer_hit = null
	return _pointer_hit.body if _pointer_hit != null else null


## Наведение по клетке без указателя сохраняется. При вводе мышью промах
## мимо фигуры означает землю, даже если человек числится на этой клетке.
func _hovering(code: String) -> bool:
	if _pointed != null or _pointer_hit != null:
		return _pointed == _people[code]["body"]
	return hover_cell == WorldState.person_cell(code)


## Берём цели из развёрнутых действий, включая действия на класс. Условия и доступность
## кнопки не проверяем: подсветка показывает только место, а не способ или время действия.
func _build_highlights() -> void:
	_zones = Node3D.new()
	_zones.visible = false
	add_child(_zones)
	_item_material = _mat(COLOR_ITEM)
	_glow.append(_item_material)
	var targets: Dictionary = {"object": {}, "npc": {}, "zone": {}}
	for a: Dictionary in Actions.actions.values():
		var kind: String = "npc" if a["kind"] == "serve" else str(a["kind"])
		if targets.has(kind):
			targets[kind][a["target"]] = true
	for d: Dictionary in Dialogues.dialogues.values():
		targets["npc"][d["who"]] = true
	for o: Dictionary in ArcData.objects():
		if not (o.get("combat_actions", []) as Array).is_empty():
			targets["object"][o["id"]] = true
	for id: Variant in targets["object"]:
		_glow.append((_object_bodies[id] as MeshInstance3D).material_override)
	for id: Variant in targets["npc"]:
		_glow.append((_people[id]["body"] as MeshInstance3D).material_override)
	for id: Variant in targets["zone"]:
		var rect: Rect2i = Rules.ctx()["zone_rects"][id]
		var plane: PlaneMesh = PlaneMesh.new()
		plane.size = Vector2(rect.size)
		var spot: MeshInstance3D = MeshInstance3D.new()
		spot.mesh = plane
		spot.material_override = _mat(Color(0.95, 0.8, 0.45, 0.12), true)
		spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var center: Vector2 = Rect2(rect).get_center()
		spot.position = Vector3(center.x, 0.02, center.y)
		_zones.add_child(spot)


func _update_highlights() -> void:
	var on: bool = inspect_all and WorldState.combat.is_empty()
	if _zones.visible == on:
		return
	_zones.visible = on
	for mat: StandardMaterial3D in _glow:
		mat.emission = Color(0.34, 0.22, 0.08)
		mat.emission_enabled = on


## Один ключ описывает вид, а не срок действия эффекта. На клетке бывает
## несколько одинаковых вещей, поэтому у каждого ключа свой список узлов.
func _show_piece(counts: Dictionary, cell: Vector2i, color: Color, item: String, height: float = 0.0) -> void:
	var key: Array = [cell, color, item, height]
	var index: int = counts.get(key, 0)
	counts[key] = index + 1
	if not _pieces.has(key):
		_pieces[key] = []
	var group: Array = _pieces[key]
	if index == group.size():
		group.append(_add_patch(cell, color, height) if height > 0.0 else _add_loose(cell, color, item))


func _remove_unused(counts: Dictionary) -> void:
	for key: Array in _pieces.keys():
		var group: Array = _pieces[key]
		var keep: int = counts.get(key, 0)
		while group.size() > keep:
			var piece: MeshInstance3D = group.pop_back()
			_loose.remove_child(piece)
			piece.queue_free()
		if group.is_empty():
			_pieces.erase(key)


func _add_patch(cell: Vector2i, color: Color, height: float) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(1.0, maxf(0.01, height), 1.0)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = _mat(color, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = cell_center(cell) + Vector3(0, height / 2.0, 0)
	_loose.add_child(mi)
	return mi


# --- показ хода остальных -------------------------------------------------

func is_playing() -> bool:
	return _play_i < _play.size()


func _start_play() -> void:
	# Новый показ начался раньше, чем доиграл старый: его строки боя не теряются — отдать сразу.
	for i: int in range(_play_i, _play.size()):
		if str(_play[i]["k"]) == "say":
			_tell(_play[i])
	_play_serial = Combat.show_serial
	_play = Combat.show_events.duplicate(true)
	_play_i = 0
	_play_left = 0.0
	_show_pos = {}
	_show_dir = {}
	for uid: Variant in Combat.show_from:
		var a: Array = Combat.show_from[uid]
		_show_pos[uid] = Vector2i(int(a[0]), int(a[1]))
		_show_dir[uid] = int(a[2])


func _advance_play(delta: float) -> void:
	if not is_playing():
		return
	_play_left -= delta
	while _play_left <= 0.0 and is_playing():
		var e: Dictionary = _play[_play_i]
		_play_i += 1
		var who: String = str(e["who"])
		var slow: int = 1 if bool(e.get("slow", false)) else 0
		match str(e["k"]):
			"step":
				_show_pos[who] = e["cell"]
				_show_dir[who] = int(e["dir"])
				_play_left += PLAY_STEP[slow]
			"turn":
				_show_dir[who] = int(e["dir"])
				_play_left += PLAY_TURN[slow]
			"say":
				_tell(e)
			_:
				_flash(who)
				_play_left += PLAY_HIT[slow]
	_update_units()


func _tell(e: Dictionary) -> void:
	said.emit(str(e["text"]), str(e.get("who", "")), str(e.get("word", "")))


## 1–2 слова над бойцом (или над Ноем) в момент события боя: всплывают и гаснут (только показ).
func float_word(who: String, word: String) -> void:
	var node: Node3D = noah if who == Combat.NOAH else (_units[who]["node"] as Node3D if _units.has(who) else null)
	if node == null or word == "" or not is_inside_tree():
		return
	var l: Label3D = Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 34
	l.pixel_size = 0.009
	l.outline_size = 10
	l.outline_modulate = Color(0.05, 0.04, 0.03)
	l.modulate = Color(0.95, 0.45, 0.4) if who == Combat.NOAH else Color(0.95, 0.92, 0.85)
	l.text = word
	add_child(l)
	_figure_labels.track(l)
	l.global_position = node.global_position + Vector3(0, WORD_HEIGHT, 0)
	var tw: Tween = create_tween()
	tw.tween_property(l, "global_position:y", l.global_position.y + 0.6, WORD_SECONDS)
	tw.parallel().tween_property(l, "modulate:a", 0.0, WORD_SECONDS).set_delay(WORD_SECONDS * 0.5)
	tw.tween_callback(l.queue_free)


## Удар: фигура бьющего коротко вспыхивает.
func _flash(uid: String) -> void:
	if not _units.has(uid):
		return
	var root: Node3D = _units[uid]["node"]
	var tw: Tween = create_tween()
	tw.tween_property(root, "scale", Vector3(1.25, 1.25, 1.25), 0.06)
	tw.tween_property(root, "scale", Vector3.ONE, 0.12)


## Отдельный слой не меняет общий материал всех вещей и не гасит подсветку по Alt.
func focus_light(id: String, cell: Vector2i) -> void:
	if _focus_id == id and (_focus_cell == cell or id == ""):
		return
	if _object_bodies.has(_focus_id):
		(_object_bodies[_focus_id] as MeshInstance3D).material_overlay = null
	_focus_id = id
	_focus_cell = cell
	if id != "" and _focus_glow == null:
		_focus_glow = _mat(PrologueView.GOLD, true)
	if _object_bodies.has(id):
		(_object_bodies[id] as MeshInstance3D).material_overlay = _focus_glow
	for piece: MeshInstance3D in _loose.get_children():
		if piece.has_meta("item"):
			_light_item(piece)


func _light_item(piece: MeshInstance3D) -> void:
	var lit: bool = _focus_id != "" and piece.get_meta("item") == _focus_id \
			and Vector2i(floori(piece.position.x), floori(piece.position.z)) == _focus_cell
	piece.material_overlay = _focus_glow if lit else null


func _add_loose(cell: Vector2i, color: Color, item: String) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.25, 0.12, 0.25)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = _item_material if color == COLOR_ITEM else _mat(color)
	mi.position = cell_center(cell) + Vector3(0, 0.06, 0)
	mi.set_meta("item", item)
	_light_item(mi)
	_loose.add_child(mi)
	return mi


func _build_objects() -> void:
	for id: Variant in Actions.object_cells:
		var cell: Vector2i = Actions.object_cells[id]
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.3
		cyl.bottom_radius = 0.3
		cyl.height = 0.9
		var body: MeshInstance3D = _add_mesh(cyl, Color(0.4, 0.33, 0.25), cell_center(cell) + Vector3(0, 0.45, 0))
		_object_bodies[id] = body
		_pickable.append(body)
		var lbl: Label3D = Label3D.new()
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.font_size = 32
		lbl.outline_size = 8
		lbl.pixel_size = 0.008
		lbl.modulate = Color(0.9, 0.85, 0.7)
		lbl.position = cell_center(cell) + Vector3(0, 1.4, 0)
		add_child(lbl)
		_objects[id] = lbl


## Наклон по ступени усталости: свежий, запыхался, выдохся (Ной — доля позы «осел», враги — наклон фигуры, рад).
const TIRED_LEAN: Array[float] = [0.0, 0.5, 1.0]
const TIRED_TILT: Array[float] = [0.0, 0.22, 0.45]
## Сбитый с ног (лежит до своего хода) — фигура почти лёжа, пока нет анимации падения.
const DOWN_TILT: float = 1.3


func _update_units() -> void:
	# Затихший бой рисуется в мире, как люди: враги на своих клетках (раздел 15, «Бой затихает»).
	var quiet: bool = WorldState.combat.is_empty() and not WorldState.quiet_combat.is_empty()
	var units: Dictionary = WorldState.combat["units"] if not WorldState.combat.is_empty() \
			else (WorldState.quiet_combat["units"] if quiet else {})
	for uid: Variant in _units.keys():
		if not units.has(uid):
			_pickable.erase(_units[uid]["body"])
			(_units[uid]["node"] as Node3D).queue_free()
			_units.erase(uid)
	for uid: Variant in units:
		var u: Dictionary = units[uid]
		# Люди лагеря в бою рисуются своими фигурами: их клетку бой пишет и в мир.
		if str(u.get("npc", "")) != "":
			continue
		if not _units.has(uid):
			var root: Node3D = Node3D.new()
			add_child(root)
			var body: MeshInstance3D = MeshInstance3D.new()
			var capsule: CapsuleMesh = CapsuleMesh.new()
			capsule.radius = 0.3
			capsule.height = 1.3
			body.mesh = capsule
			body.material_override = _mat(COLOR_ENEMY)
			body.position = Vector3(0, 0.65, 0)
			root.add_child(body)
			var label: Label3D = Label3D.new()
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.no_depth_test = true
			label.font_size = 36
			label.outline_size = 10
			label.pixel_size = 0.009
			label.modulate = Color(1.0, 0.75, 0.7)
			label.position = Vector3(0, 2.0, 0)
			root.add_child(label)
			_pickable.append(body)
			_units[uid] = {"node": root, "label": label, "intent": _make_intent_label(root, 2.55), "body": body}
		var node: Node3D = _units[uid]["node"]
		var at: Vector2i = Vector2i(int(u["x"]), int(u["y"]))
		var dir: int = int(u["dir"])
		if is_playing() and _show_pos.has(uid):
			at = _show_pos[uid]
			dir = int(_show_dir[uid])
		node.position = cell_center(at)
		var f: Vector2i = WorldState.DIRS[dir]
		node.look_at(node.position + Vector3(float(f.x), 0.0, float(f.y)), Vector3.UP, true)
		if is_playing() or quiet:
			node.visible = str(u["out"]) == "" and Perception.can_see_cell(WorldState.noah_cell(), WorldState.noah_dir, at)
		else:
			node.visible = str(u["out"]) == "" and Combat.noah_sees(str(uid))
		# Усталость — наклоном фигуры; сбитый с ног — почти лёжа. Чисел нет; слово — при наведении.
		var t: int = maxi(0, Combat.tier(str(uid)))
		var tilt: float = DOWN_TILT if int(u["down"]) > 0 and not quiet else TIRED_TILT[t]
		var body: MeshInstance3D = _units[uid]["body"]
		body.rotation = Vector3(-tilt, 0.0, 0.0)
		body.position = Vector3(0, 0.65 - 0.3 * tilt / DOWN_TILT, 0)
	_update_unit_labels()


## Наведение меняется и между ходами, когда геометрия бойцов остаётся прежней.
func _update_unit_labels() -> void:
	var combat: Dictionary = WorldState.combat if not WorldState.combat.is_empty() else WorldState.quiet_combat
	var units: Dictionary = combat.get("units", {})
	for uid: String in _units:
		var p: Dictionary = _units[uid]
		var label: Label3D = p["label"]
		if not units.has(uid) or not (p["node"] as Node3D).visible:
			label.text = ""
			(p["intent"] as Label3D).text = ""
			continue
		var u: Dictionary = units[uid]
		var hovered: bool = _pointed == p["body"]
		var wounds: String = "%d/%d" % [int(u["wounds"]), int(u["wounds_max"])]
		if hovered or Hud.debug:
			var title: String = str(u["name"])
			label.text = (title + "\n" if not title.is_empty() else "") + "раны " + wounds
			var tier: String = Combat.tier_word(uid)
			if tier != "":
				label.text += "\n" + tier
		else:
			label.text = wounds if int(u["wounds"]) > 0 else ""
		_style_intent(p["intent"], uid, hovered)


func _build_dark() -> void:
	_dark_mesh = ImmediateMesh.new()
	_dark = MeshInstance3D.new()
	_dark.visible = false
	_dark.mesh = _dark_mesh
	_dark.material_override = _mat(COLOR_DARK, true)
	_dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dark.layers = 1 << (DARK_LAYER - 1)  # камера глаз её не видит (DeathShow)
	add_child(_dark)


## Конус зрения Ноя сейчас: центр, направление (рад), дальность (м), половина угла (рад).
func _dark_now() -> Dictionary:
	var f: Vector2i = WorldState.DIRS[WorldState.noah_dir]
	return {"c": noah.position + Vector3(0, 0.03, 0), "facing": atan2(float(f.y), float(f.x)),
			"near": float(Perception.noah_view_range(WorldState.noah_cell())) + 0.5, "half": acos(Perception.VIEW_COS)}


func _draw_dark(c: Vector3, facing: float, near: float, half: float) -> void:
	_dark_mesh.clear_surfaces()
	var far: float = 70.0
	var steps: int = 72
	_dark_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(steps):
		var a0: float = TAU * float(i) / float(steps)
		var a1: float = TAU * float(i + 1) / float(steps)
		var mid: float = wrapf((a0 + a1) / 2.0 - facing, -PI, PI)
		var inner: float = near if absf(mid) <= half else 0.0
		var p0: Vector3 = c + Vector3(cos(a0), 0, sin(a0)) * inner
		var p1: Vector3 = c + Vector3(cos(a1), 0, sin(a1)) * inner
		var q0: Vector3 = c + Vector3(cos(a0), 0, sin(a0)) * far
		var q1: Vector3 = c + Vector3(cos(a1), 0, sin(a1)) * far
		_dark_mesh.surface_add_vertex(p0)
		_dark_mesh.surface_add_vertex(q0)
		_dark_mesh.surface_add_vertex(q1)
		if inner > 0.0:
			_dark_mesh.surface_add_vertex(p0)
			_dark_mesh.surface_add_vertex(q1)
			_dark_mesh.surface_add_vertex(p1)
	_dark_mesh.surface_end()


## Волна звука: кольцо расходится до радиуса и гаснет. Только интерфейс.
func show_noise(cell: Vector2i, radius: int) -> void:
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.0
	ring.mesh = torus
	var m: StandardMaterial3D = _mat(Color(0.95, 0.95, 1.0, 0.6), true)
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = cell_center(cell) + Vector3(0, 0.05, 0)
	ring.scale = Vector3(0.2, 0.05, 0.2)
	add_child(ring)
	var tw: Tween = create_tween()
	tw.tween_property(ring, "scale", Vector3(float(radius), 0.05, float(radius)), 0.7)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.7)
	tw.tween_callback(ring.queue_free)


func _mat(color: Color, unshaded: bool = false) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _add_mesh(mesh: Mesh, color: Color, pos: Vector3) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color)
	mi.position = pos
	add_child(mi)
	return mi


func _build_ground() -> void:
	var size: Vector2i = ArcData.map_size()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(float(size.x), float(size.y))
	_add_mesh(plane, COLOR_GROUND, Vector3(float(size.x) / 2.0, 0.0, float(size.y) / 2.0))

	var lines: ImmediateMesh = ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	for x: int in range(size.x + 1):
		lines.surface_add_vertex(Vector3(float(x), 0.01, 0.0))
		lines.surface_add_vertex(Vector3(float(x), 0.01, float(size.y)))
	for y: int in range(size.y + 1):
		lines.surface_add_vertex(Vector3(0.0, 0.01, float(y)))
		lines.surface_add_vertex(Vector3(float(size.x), 0.01, float(y)))
	lines.surface_end()
	var grid: MeshInstance3D = MeshInstance3D.new()
	grid.mesh = lines
	grid.material_override = _mat(COLOR_GRID, true)
	grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grid)


func _build_props() -> void:
	for p: Variant in ArcData.map().get("props", []):
		var prop: Dictionary = p
		var x: float = float(prop["x"])
		var y: float = float(prop["y"])
		var w: float = float(prop.get("w", 1))
		var h: float = float(prop.get("h", 1))
		var center: Vector3 = Vector3(x + w / 2.0, 0.0, y + h / 2.0)
		match str(prop["kind"]):
			"tent":
				var box: BoxMesh = BoxMesh.new()
				box.size = Vector3(w - 0.1, 2.0, h - 0.1)
				_add_mesh(box, COLOR_TENT, center + Vector3(0, 1.0, 0))
			"tree":
				var trunk: CylinderMesh = CylinderMesh.new()
				trunk.top_radius = 0.3
				trunk.bottom_radius = 0.35
				trunk.height = 3.0
				_add_mesh(trunk, COLOR_TREE, center + Vector3(0, 1.5, 0))
			"cauldron":
				var pot: CylinderMesh = CylinderMesh.new()
				pot.top_radius = 0.45
				pot.bottom_radius = 0.35
				pot.height = 0.7
				_add_mesh(pot, COLOR_CAULDRON, center + Vector3(0, 0.35, 0))
			_:
				var other: BoxMesh = BoxMesh.new()
				other.size = Vector3(w - 0.1, 1.0, h - 0.1)
				_add_mesh(other, COLOR_TENT, center + Vector3(0, 0.5, 0))


func hovered_death() -> String:
	return str(_death_lines.get(hover_cell, ""))


## Чернильные пятна на клетках прошлых смертей — видны только игроку.
## Клякса «small» (варианты a/b), поворот — от номера смерти, чтобы пятна не были одинаковыми.
func _build_death_marks() -> void:
	var textures: Array[Texture2D] = [CardArt.blot_texture("small", 0), CardArt.blot_texture("small", 1)]
	for i: int in range(Head.deaths.size()):
		var d: Dictionary = Head.deaths[i]
		if int(d["x"]) < 0:
			continue  # запись срыва — без места (#219)
		var cell: Vector2i = Vector2i(int(d["x"]), int(d["y"]))
		_death_lines[cell] = LifeWords.death_line(d)
		var pos: Vector3 = cell_center(cell) + Vector3(0, 0.02 + 0.001 * (i % 7), 0)
		var tex: Texture2D = textures[i % 2]
		if tex == null:
			var disc: CylinderMesh = CylinderMesh.new()
			disc.top_radius = 0.45
			disc.bottom_radius = 0.45
			disc.height = 0.02
			var dm: MeshInstance3D = _add_mesh(disc, COLOR_INK, pos)
			dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		var plane: PlaneMesh = PlaneMesh.new()
		plane.size = Vector2(1.3, 1.3)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.albedo_color = COLOR_INK
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = plane
		mi.material_override = mat
		mi.position = pos
		mi.rotation.y = float((i * 137) % 360) * PI / 180.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _build_noah() -> void:
	noah = Node3D.new()
	noah.name = "Noah"
	add_child(noah)
	if not _build_noah_model():
		_build_noah_capsule()

	_target = MeshInstance3D.new()
	var ring: CylinderMesh = CylinderMesh.new()
	ring.top_radius = 0.35
	ring.bottom_radius = 0.35
	ring.height = 0.02
	_target.mesh = ring
	_target.material_override = _mat(COLOR_TARGET, true)
	_target.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_target)


## Фигурка плавно движется между клетками. На логику не влияет.
func _update_noah() -> void:
	var from: Vector3 = cell_center(WorldState.noah_cell())
	var pos: Vector3 = from
	if not WorldState.path.is_empty():
		var to: Vector3 = cell_center(WorldState.path[0])
		var span: float = float(maxi(1, WorldState.next_cell_step - WorldState.move_started_step))
		var now: float = float(WorldState.step) + Clock.fraction
		var t: float = clampf((now - float(WorldState.move_started_step)) / span, 0.0, 1.0)
		pos = from.lerp(to, t)
		var dir: Vector3 = to - from
		if dir.length_squared() > 0.0001:
			_facing = dir.normalized()
		_target.visible = true
		_target.position = cell_center(WorldState.path[WorldState.path.size() - 1]) + Vector3(0, 0.02, 0)
	else:
		_target.visible = false
	noah.position = pos
	noah.look_at(noah.position + _facing, Vector3.UP, true)


# --- Ной: модель и анимации (только вид: читает WorldState, в мир не пишет) --------

## Модель Ноя: glTF, 1 единица = 1 м, рост 1,5 м, стопы на нуле, лицом к +Z.
const NOAH_MODEL: String = "res://assets/characters/noah/noah_rigged.glb"
## Общая библиотека анимаций гуманоидов (Mixamo X Bot, ретаргет BoneMap → SkeletonProfileHumanoid).
const HUMANOID_ANIMS: String = "res://assets/anim/humanoid/humanoid.tres"
## Модель внутри узла noah не поворачивается: glTF смотрит в +Z, а look_at(…, true) ставит +Z узла
## по взгляду — туда же, куда смотрел «нос» капсулы.
const NOAH_MODEL_YAW: float = 0.0
const NOAH_HEAD_BONE: StringName = &"Head"
## Точка для камеры глаз (в осях модели, в покое): на уровне глаз, около 0,1 м перед лицом
## (лицо модели — z ≈ 0,1 на уровне глаз). Её −Z — направление взгляда (как у Camera3D); едет за
## костью головы.
const NOAH_EYE_REST: Vector3 = Vector3(0.0, 1.39, 0.2)
## У модели Ноя (авторигер Tripo) пальцы срослись в кулак: дорожки пальцев ему не играются — кисть
## остаётся такой, как вылеплена (иначе сросшийся меш тянется). Общая библиотека не меняется.
const NOAH_FINGERS_FUSED: bool = true
const FINGER_PARTS: Array[String] = ["Thumb", "Index", "Middle", "Ring", "Little"]
const ANIM_IDLE: StringName = &"idle"
const ANIM_DEATH_BACK: StringName = &"death_back"
const ANIM_DEATH_FORWARD: StringName = &"death_forward"
## Все анимации Ноя: петли (ключи походок — как у Grid.STEPS_PER_CELL) и две смерти.
const NOAH_ANIMS: Array[StringName] = [&"idle", &"walk", &"run", &"sneak", &"carry", &"death_back", &"death_forward"]
const ANIM_BLEND: float = 0.2
const DEATH_BLEND: float = 0.15
## Скорость фигурки сглаживается (м/с); скачок дальше TELEPORT_M за кадр — перенос, не шаг.
const SPEED_SMOOTH: float = 12.0
const TELEPORT_M: float = 1.5
const ANIM_MAX_SPEED: float = 20.0
## Порог опоры стопы над её нижней точкой (м) — для замера шага анимации.
const STANCE_M: float = 0.02

var _noah_anim: AnimationPlayer
var _noah_skeleton: Skeleton3D
var _eye_anchor: Node3D
var _noah_last_pos: Vector3 = Vector3.ZERO
var _noah_speed: float = 0.0
var _noah_dying: bool = false

## Показ смерти (DeathShow): вид держит последний миг старого мира — мир уже восстановлен, но вид
## его не читает, пока его не пересоберут. cone — во сколько раз сужен конус зрения (1 — как был, 0 — в точку).
var held: bool = false
var cone: float = 1.0
var _held_dark: Dictionary = {}


## Застыть на последнем миге: дальше вид не читает мир (его пересоберут после показа).
func hold() -> void:
	if held:
		return
	_held_dark = _dark_now()
	_stealth.visible = false
	_dark.visible = true
	held = true
	cone = 1.0
	_target.visible = false


## Слой тьмы вне конуса: камера глаз её не снимает (кадры — то, что видел Ной, а не чем закрыт экран).
const DARK_LAYER: int = 2


## Откуда пришёл удар: назад падают от удара спереди, вперёд — от удара сзади. Не знаем, откуда
## (пусто или та же клетка) — назад. Удар сбоку считается спереди. Чистая функция, только показ.
static func death_falls_back(noah_cell: Vector2i, noah_dir: int, hit_from: Array) -> bool:
	if hit_from.size() < 2:
		return true
	var v: Vector2i = Vector2i(int(hit_from[0]), int(hit_from[1])) - noah_cell
	if v == Vector2i.ZERO:
		return true
	var f: Vector2i = WorldState.DIRS[posmod(noah_dir, WorldState.DIRS.size())]
	return v.x * f.x + v.y * f.y >= 0


## Поза «застыл» после флешбека (раздел 5): плечи и голова опущены, пока Ной стоит застывший.
## Отдельной анимации нет — наклон костей Spine, Chest и Head поверх стойки (SkeletonModifier3D
## после AnimationPlayer). Включает сцена после флешбека (slump_after_return), держится, пока
## WorldState.noah_frozen(), и не короче SLUMP_MIN_SECONDS.
var _slump: NoahSlump
var _slump_left: float = 0.0
const SLUMP_MIN_SECONDS: float = 1.0


class NoahSlump extends SkeletonModifier3D:
	## Кость — наклон вперёд (рад, вокруг оси X кости: у профиля гуманоида +Z — вперёд, +Y — вдоль кости).
	const BONES: Dictionary = {&"Spine": 0.35, &"Chest": 0.2, &"Neck": 0.15, &"Head": 0.35}
	const RISE: float = 3.0
	const FALL: float = 1.2
	var target: float = 0.0
	var weight: float = 0.0
	var crouch: float = 0.0
	var _ids: Dictionary = {}

	func _process_modification_with_delta(delta: float) -> void:
		weight = move_toward(weight, target, delta * (RISE if target > weight else FALL))
		var sk: Skeleton3D = get_skeleton()
		if sk == null or maxf(weight, crouch) <= 0.0:
			return
		if crouch > 0.0:
			_bend_legs(sk)
		for b: StringName in BONES:
			if not _ids.has(b):
				_ids[b] = sk.find_bone(b)
			var i: int = int(_ids[b])
			if i < 0:
				continue
			var q: Quaternion = sk.get_bone_pose_rotation(i) * Quaternion(Vector3.RIGHT, float(BONES[b]) * maxf(weight, crouch))
			sk.set_bone_pose_rotation(i, q)

	## Колени вперёд, стопы остаются на земле. Высоту таза берём по длине ног скелета.
	func _bend_legs(sk: Skeleton3D) -> void:
		var hips: int = sk.find_bone("Hips")
		if hips < 0:
			return
		var angle: float = 1.05 * crouch
		var height: float = 0.0
		for side: String in ["Left", "Right"]:
			var thigh: int = sk.find_bone(side + "UpperLeg")
			var shin: int = sk.find_bone(side + "LowerLeg")
			var foot: int = sk.find_bone(side + "Foot")
			if mini(thigh, mini(shin, foot)) < 0:
				continue
			height = sk.get_bone_global_rest(thigh).origin.y - sk.get_bone_global_rest(foot).origin.y
			for i: int in [thigh, shin, foot]:
				var turn: float = angle * 2.0 if i == shin else -angle
				sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i) * Quaternion(Vector3.RIGHT, turn))
		sk.set_bone_pose_position(hips, sk.get_bone_pose_position(hips) - Vector3.UP * height * (1.0 - cos(angle)))


func sleep_pose(crouch: float) -> void:
	if _slump != null:
		_slump.crouch = crouch if WorldState.path.is_empty() and not _noah_dying else 0.0


## После флешбека: Ной застыл — поза осевшего, пока идёт застывание (и не короче SLUMP_MIN_SECONDS).
func slump_after_return() -> void:
	_slump_left = SLUMP_MIN_SECONDS


## Скорость шага анимаций на скелете Ноя (м/с при скорости 1), считается раз за запуск.
static var _stride_cache: Dictionary = {}


## Какая анимация у Ноя по состоянию мира. Чистая функция; порядок — как у скорости в
## World.noah_steps_per_cell: крадётся сильнее ноши, тяжёлая ноша сильнее бега.
static func noah_anim_for(moving: bool, gait: String, sneak: bool, heavy: bool) -> StringName:
	if not moving:
		return ANIM_IDLE
	if sneak:
		return &"sneak"
	if heavy:
		return &"carry"
	return &"run" if gait == "run" else &"walk"


## Несёт ли Ной тяжёлое (items.json → heavy в руках) — только чтение мира.
static func noah_carries_heavy() -> bool:
	var hands: String = str(WorldState.items["hands"])
	return hands != "" and bool((ArcData.items().get(hands, {}) as Dictionary).get("heavy", false))


## Точка для камеры глаз (пачка «смерть глазами Ноя»): едет за головой; −Z — взгляд.
func noah_eye_anchor() -> Node3D:
	return _eye_anchor


## Смерть Ноя назад или вперёд — только показ. Пока она играет, походка её не перебивает.
## speed — замедление показа смерти (DeathShow), from — с какой секунды анимации (повторная смерть
## короче). Возвращает, сколько секунд она ещё будет идти (0 — модели нет, капсула).
func play_noah_death(back: bool, speed: float = 1.0, from: float = 0.0) -> float:
	if _noah_anim == null:
		return 0.0
	var anim: StringName = ANIM_DEATH_BACK if back else ANIM_DEATH_FORWARD
	var length: float = _noah_anim.get_animation(anim).length
	_noah_dying = true
	_noah_anim.speed_scale = maxf(0.05, speed)
	_noah_anim.play(anim, DEATH_BLEND)
	var at: float = clampf(from, 0.0, length)
	if at > 0.0:
		_noah_anim.seek(at, true)
	return (length - at) / maxf(0.05, speed)


## Длина анимации смерти (с) — для показа смерти; 0 — модели нет.
func noah_death_length(back: bool) -> float:
	if _noah_anim == null:
		return 0.0
	return _noah_anim.get_animation(ANIM_DEATH_BACK if back else ANIM_DEATH_FORWARD).length


## Модель с анимациями; false — не загрузилась (тогда капсула).
func _build_noah_model() -> bool:
	if not ResourceLoader.exists(NOAH_MODEL) or not ResourceLoader.exists(HUMANOID_ANIMS):
		push_warning("WorldView: нет модели Ноя или анимаций — капсула")
		return false
	var scene: PackedScene = load(NOAH_MODEL) as PackedScene
	var lib: AnimationLibrary = load(HUMANOID_ANIMS) as AnimationLibrary
	if scene == null or lib == null:
		push_warning("WorldView: модель Ноя не загрузилась — капсула")
		return false
	var model: Node3D = scene.instantiate() as Node3D
	var sk: Skeleton3D = null if model == null else model.find_child("GeneralSkeleton", true, false) as Skeleton3D
	if sk == null or sk.find_bone(NOAH_HEAD_BONE) < 0:
		push_warning("WorldView: у модели Ноя нет скелета профиля (GeneralSkeleton, Head) — капсула")
		if model != null:
			model.free()
		return false
	model.name = "Model"
	model.rotation.y = NOAH_MODEL_YAW
	noah.add_child(model)
	_noah_skeleton = sk
	_noah_anim = AnimationPlayer.new()
	_noah_anim.name = "NoahAnim"
	model.add_child(_noah_anim)  # корень дорожек — модель: «%GeneralSkeleton:…»
	_noah_anim.add_animation_library(&"", _noah_library(lib) if NOAH_FINGERS_FUSED else lib)
	var head: BoneAttachment3D = BoneAttachment3D.new()
	head.name = "HeadAttachment"
	head.bone_name = NOAH_HEAD_BONE
	sk.add_child(head)
	_eye_anchor = Node3D.new()
	_eye_anchor.name = "EyeAnchor"
	var head_rest: Transform3D = sk.get_bone_global_rest(sk.find_bone(NOAH_HEAD_BONE))
	_eye_anchor.transform = head_rest.affine_inverse() * _eye_rest()
	head.add_child(_eye_anchor)
	_slump = NoahSlump.new()
	_slump.name = "Slump"
	sk.add_child(_slump)
	_noah_anim.play(ANIM_IDLE)
	return true


## Библиотека Ноя: общая без дорожек пальцев (NOAH_FINGERS_FUSED), собирается раз за запуск.
static var _noah_lib: AnimationLibrary
static var _noah_lib_src: AnimationLibrary


static func _noah_library(lib: AnimationLibrary) -> AnimationLibrary:
	if _noah_lib == null or _noah_lib_src != lib:
		_noah_lib = without_fingers(lib)
		_noah_lib_src = lib
	return _noah_lib


## Копия библиотеки без дорожек костей пальцев (Thumb, Index, Middle, Ring, Little).
static func without_fingers(lib: AnimationLibrary) -> AnimationLibrary:
	var out: AnimationLibrary = AnimationLibrary.new()
	for n: StringName in lib.get_animation_list():
		var anim: Animation = lib.get_animation(n).duplicate() as Animation
		for t: int in range(anim.get_track_count() - 1, -1, -1):
			var path: NodePath = anim.track_get_path(t)
			if path.get_subname_count() > 0 and is_finger_bone(str(path.get_subname(0))):
				anim.remove_track(t)
		out.add_animation(n, anim)
	return out


static func is_finger_bone(bone: String) -> bool:
	for part: String in FINGER_PARTS:
		if bone.contains(part):
			return true
	return false


## Запасной вариант: капсула и «нос», если модель не загрузилась.
func _build_noah_capsule() -> void:
	var body: MeshInstance3D = MeshInstance3D.new()
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = 0.28
	capsule.height = 1.5
	body.mesh = capsule
	body.material_override = _mat(COLOR_NOAH)
	body.position = Vector3(0, 0.75, 0)
	noah.add_child(body)
	# «Нос» — показывает, куда Ной смотрит.
	var nose: MeshInstance3D = MeshInstance3D.new()
	var nose_mesh: BoxMesh = BoxMesh.new()
	nose_mesh.size = Vector3(0.14, 0.14, 0.3)
	nose.mesh = nose_mesh
	nose.material_override = _mat(COLOR_CAULDRON)
	nose.position = Vector3(0, 1.25, 0.3)
	noah.add_child(nose)
	_eye_anchor = Node3D.new()
	_eye_anchor.name = "EyeAnchor"
	_eye_anchor.transform = _eye_rest()
	noah.add_child(_eye_anchor)


## Точка глаз в осях модели: −Z смотрит туда же, куда лицо (+Z модели).
static func _eye_rest() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), NOAH_EYE_REST)


## Поза по состоянию мира, плавный переход; шаг анимации — под скорость фигурки, чтобы ноги не скользили.
func _animate_noah(delta: float) -> void:
	if _noah_anim == null:
		return
	var moved: float = noah.position.distance_to(_noah_last_pos)
	_noah_last_pos = noah.position
	if _noah_dying:
		return
	if _slump != null:
		_slump_left = maxf(0.0, _slump_left - delta)
		var awake: bool = WorldState.noah_sleep == ""
		_slump.target = 1.0 if awake and (WorldState.noah_frozen() or _slump_left > 0.0) else 0.0
		# Усталость в бою — та же поза наклоном костей: запыхался — вполовину, выдохся — целиком.
		_slump.target = maxf(_slump.target, TIRED_LEAN[maxi(0, Combat.tier(Combat.NOAH))])
	if delta > 0.0:
		var speed: float = 0.0 if moved > TELEPORT_M else moved / delta
		_noah_speed = lerpf(_noah_speed, speed, minf(1.0, delta * SPEED_SMOOTH))
	var want: StringName = noah_anim_for(not WorldState.path.is_empty(), WorldState.gait, WorldState.sneak,
			noah_carries_heavy())
	if _noah_anim.current_animation != String(want):
		_noah_anim.play(want, ANIM_BLEND)
	if want == ANIM_IDLE:
		_noah_anim.speed_scale = 1.0
		return
	var stride: float = _stride(want)
	_noah_anim.speed_scale = 1.0 if stride <= 0.0 else clampf(_noah_speed / stride, 0.0, ANIM_MAX_SPEED)


func _stride(anim: StringName) -> float:
	if not _stride_cache.has(anim):
		_stride_cache[anim] = stride_speed(_noah_anim.get_animation(anim), _noah_skeleton)
	return float(_stride_cache[anim])


## Скорость, с которой опорная стопа уходит назад в анимации «на месте» (м/с при скорости 1):
## с такой скоростью должна ехать фигурка, чтобы ноги не скользили. Прямая кинематика по дорожкам
## и покою скелета, без проигрывания; опора — кадры, где носок не выше нижней точки на STANCE_M.
static func stride_speed(anim: Animation, sk: Skeleton3D, samples: int = 60) -> float:
	if anim == null or sk == null or anim.length <= 0.0:
		return 0.0
	var dt: float = anim.length / float(samples)
	var total: float = 0.0
	var n: int = 0
	for foot_name: StringName in [&"LeftToes", &"RightToes"]:
		var foot: int = sk.find_bone(foot_name)
		if foot < 0:
			continue
		var pts: Array[Vector3] = []
		var low: float = INF
		for i: int in range(samples + 1):
			var p: Vector3 = bone_pose_at(anim, sk, foot, dt * float(i)).origin
			pts.append(p)
			low = minf(low, p.y)
		for i: int in range(samples):
			if pts[i].y <= low + STANCE_M and pts[i + 1].y <= low + STANCE_M:
				total += (pts[i].z - pts[i + 1].z) / dt
				n += 1
	return 0.0 if n == 0 else total / float(n)


## Поза кости в осях скелета в момент t анимации — как её поставит AnimationPlayer (позиция с
## motion_scale скелета; нет дорожки — покой).
static func bone_pose_at(anim: Animation, sk: Skeleton3D, bone: int, t: float) -> Transform3D:
	var chain: Array[int] = []
	var b: int = bone
	while b >= 0:
		chain.push_front(b)
		b = sk.get_bone_parent(b)
	var g: Transform3D = Transform3D.IDENTITY
	for c: int in chain:
		var rest: Transform3D = sk.get_bone_rest(c)
		var path: NodePath = NodePath("%%%s:%s" % [sk.name, sk.get_bone_name(c)])
		var origin: Vector3 = rest.origin
		var bone_basis: Basis = rest.basis
		var pt: int = anim.find_track(path, Animation.TYPE_POSITION_3D)
		if pt >= 0:
			origin = anim.position_track_interpolate(pt, t) * sk.motion_scale
		var rt: int = anim.find_track(path, Animation.TYPE_ROTATION_3D)
		if rt >= 0:
			bone_basis = Basis(anim.rotation_track_interpolate(rt, t))
		g = g * Transform3D(bone_basis, origin)
	return g


# --- люди -----------------------------------------------------------------

## Позиция фигурки между клетками: from -> path[0] по доле пройденного перехода.
static func _lerp_cell(from: Vector2i, path: Array, started: int, next_step: int) -> Dictionary:
	var pos: Vector3 = cell_center(from)
	var dir: Vector3 = Vector3.ZERO
	if not path.is_empty():
		var p0: Array = path[0]
		var to: Vector3 = cell_center(Vector2i(int(p0[0]), int(p0[1])))
		var span: float = float(maxi(1, next_step - started))
		var now: float = float(WorldState.step) + Clock.fraction
		pos = pos.lerp(to, clampf((now - float(started)) / span, 0.0, 1.0))
		dir = to - cell_center(from)
	return {"pos": pos, "dir": dir}


func _build_people() -> void:
	_activity_labels = ArcData.activities()
	var codes: Array[String] = ArcData.npc_codes()
	# Одно лицо у двоих: имя того, чей это портрет, со знаком вопроса у обоих.
	var shared: Dictionary = {}
	for who: String in codes:
		var face: String = str(ArcData.npcs()[who].get("portrait", who))
		if face != who and ArcData.npcs().has(face):
			shared[who] = ArcData.npc_name(face) + "?"
			shared[face] = shared[who]
	for i: int in range(codes.size()):
		var code: String = codes[i]
		var root: Node3D = Node3D.new()
		add_child(root)
		var shade: float = 0.25 + 0.06 * float(i)
		var body: MeshInstance3D = MeshInstance3D.new()
		var capsule: CapsuleMesh = CapsuleMesh.new()
		capsule.radius = 0.3
		capsule.height = 1.75
		body.mesh = capsule
		body.material_override = _mat(Color(shade, shade, shade + 0.03))
		body.position = Vector3(0, 0.875, 0)
		root.add_child(body)
		var nose: MeshInstance3D = MeshInstance3D.new()
		var nose_mesh: BoxMesh = BoxMesh.new()
		nose_mesh.size = Vector3(0.14, 0.14, 0.3)
		nose.mesh = nose_mesh
		nose.material_override = _mat(COLOR_CAULDRON)
		nose.position = Vector3(0, 1.45, 0.3)
		root.add_child(nose)
		var label: Label3D = Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.font_size = 40
		label.outline_size = 10
		label.pixel_size = 0.009
		label.position = Vector3(0, 2.6, 0)
		root.add_child(label)
		_pickable.append(body)
		_people[code] = {"node": root, "body": body, "label": label, "facing": Vector3(0, 0, 1),
				"name": ArcData.npc_name(code), "caption": shared.get(code, ArcData.npc_name(code)),
				"intent": _make_intent_label(root, 3.2)}


## Имя относится к фигуре под мышью. Клетка под курсором может принадлежать соседу.
func _update_people() -> void:
	_observer_cell = WorldState.noah_cell()
	_observer_dir = WorldState.noah_dir
	for code: Variant in _people:
		var p: Dictionary = _people[code]
		if not WorldState.npcs.has(code):
			(p["node"] as Node3D).visible = false
			(p["label"] as Label3D).text = ""
			continue
		var npc: Dictionary = WorldState.npcs[code]
		var r: Dictionary = _lerp_cell(Vector2i(int(npc["x"]), int(npc["y"])), npc["path"],
				int(npc["move_started_step"]), int(npc["next_cell_step"]))
		var node: Node3D = p["node"]
		node.position = r["pos"]
		node.visible = ["", "dead"].has(str(npc["out"])) and Perception.can_see("noah", str(code))
		var dir: Vector3 = r["dir"]
		if dir.length_squared() > 0.0001:
			p["facing"] = dir.normalized()
		node.look_at(node.position + (p["facing"] as Vector3), Vector3.UP, true)
		var hovered: bool = node.visible and _pointed == p["body"]
		# Убитый лежит телом на своей клетке (раздел 9: прятать тела нельзя).
		if str(npc["out"]) == "dead":
			node.rotate_object_local(Vector3.RIGHT, PI / 2.0)
			node.position.y = 0.3
			var title: String = str(p["name"]) if Hud.debug else str(p["caption"])
			(p["label"] as Label3D).text = "%s\nтело" % title if Hud.debug or hovered else "тело"
			(p["intent"] as Label3D).text = ""
			continue
		var states: Dictionary = npc["states"]
		var marks: Array[String] = []
		if int(states["drunk"]) > 0:
			marks.append("пьян %d" % int(states["drunk"]))
		# Обиженный жестоким словом (hurt) — тот же значок «зол» (один знак — один смысл).
		if str(states["mood"]) == "angry" or int(states["hurt"]) == 1:
			marks.append("зол")
		# «Насторожен» — состояние. Внимание и погоню отдельно рисует EdgeMarks.
		if int(states["alert"]) > 0 or int(npc["sign_until"]) > WorldState.step:
			marks.append("насторожен")
		if str(npc["activity"]) == "sleep":
			marks.append("спит")
		# Идёт доносить на Ноя (Г6 аудита 17.12; решение автора — пятый значок, #251).
		if Relations.reporting(str(code)):
			marks.append("доносит")
		# Знание в мире (раздел 8): известное «слово» действует на этого человека — значок.
		if Knowledge.word_known(str(code)):
			marks.append("✦")
		# Долг виден только при наведении (значка над головой нет).
		var debt: String = Catches.debt_mark(str(code))
		if debt != "" and (Hud.debug or hovered):
			marks.append(debt)
		if hovered and Combat.tier_word(str(code)) != "":
			marks.append(Combat.tier_word(str(code)))  # усталость в бою — словом при наведении
		var label: Label3D = p["label"]
		if Hud.debug:
			var activity: String = str(_activity_labels.get(str(npc["activity"]), npc["activity"]))
			var line: String = activity if marks.is_empty() else "%s · %s" % [activity, ", ".join(marks)]
			label.text = "%s\n%s" % [p["name"], line]
		else:
			var status: String = ", ".join(marks)
			if hovered:
				label.text = str(p["caption"]) if status == "" else "%s\n%s" % [p["caption"], status]
			else:
				label.text = status
		# В бою — значок намерения (с Ноем — всегда, остальное — при наведении).
		_style_intent(p["intent"], str(code), hovered)


# --- открытые методы (аудит В11): раскладка поля и сцена -------------------

## Подписи людей и речь над ними.
func figure_labels() -> FigureLabels:
	return _figure_labels


## Подписи вещей: код -> Label3D.
func object_labels() -> Dictionary:
	return _objects


## Вещь под курсором или в фокусе пролога — её подпись раскладывается первой.
func object_lit(id: String) -> bool:
	return _pointed == _object_bodies.get(id) or _focus_id == id
