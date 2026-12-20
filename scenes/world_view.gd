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

## Клетки боя под курсором: «увидел — знаю», сектора удара, ход Ноя (CombatCells, NO-274).
var cells: CombatCells
## Боец под курсором в ход Ноя, вокруг которого нарисованы сектора удара ("" — нет). Читает CombatHud.
var sector_uid: String = ""

## Строка боя дошла в показе до своего места (Combat.tell во время хода остальных): лента и слово над бойцом.
signal said(text: String, who: String, word: String)

var noah: Node3D
var _target: MeshInstance3D
var _facing: Vector3 = Vector3(0, 0, 1)
## Прицел камня (#362): тело повёрнуто прицелом, шаг его не разворачивает.
var facing_locked: bool = false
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
var _knife_event: Dictionary
var _knife_waiting: bool = false
var _knife_pending: bool = false
var _knife_lines: Array[Dictionary] = []
var _show_pos: Dictionary = {}
## Высота эффектов тушью над клеткой (метры): на уровне груди.
const INK_HEIGHT: float = 1.0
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
	_knife_event = Combat.knife_event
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
	cells = CombatCells.new()
	add_child(cells)
	_update_noah()
	figure.settle()
	figure.animate(0.0)
	_update_people()
	_animate_people(0.0)
	refresh()
	# Отметка Ноя при перекрытии (#37): собирает препятствия после декораций и предметов.
	var locator: NoahLocator = NoahLocator.new()
	locator.name = &"NoahLocator"
	add_child(locator)


func _process(delta: float) -> void:
	if not visible:
		return  # сон под чёрным экраном
	if held:
		# Показ смерти: мир уже восстановлен, а здесь — последний миг старого. Ничего не читаем из мира,
		# только конус зрения сужается (анимация смерти идёт в своём AnimationPlayer).
		_draw_dark(_held_dark["c"], float(_held_dark["facing"]), float(_held_dark["near"]) * cone,
				float(_held_dark["half"]) * cone)
		return
	if _knife_pending and not figure.before_impact():
		_finish_throw()
		refresh()
	_advance_play(delta)
	_update_noah(delta)
	figure.animate(delta)
	_pointed = _body_under_cursor()
	_update_people()
	_animate_people(delta)
	_update_unit_labels()
	_figure_labels.layout(get_viewport().get_camera_3d(), noah, _people, _units, _pointed)
	_update_objects()
	_update_highlights()
	_stealth.update_sight(_watchers())
	sector_uid = cells.update(hover_cell, is_playing())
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
func _style_intent(p: Dictionary, uid: String, hovered: bool) -> void:
	var l: Label3D = p["intent"]
	p["intent_glyph"] = {}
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
	# Значок тушью вместо знака (#109; ui_icons.json → intents): слова остаются рядом.
	var shown: Dictionary = Combat.shown_icons().get(uid, {})
	var way: String = str(shown.get("value", "")).get_slice(":", 0)
	var glyph: String = UiArt.glyph_for("intents", way)
	if glyph != "" and UiArt.glyph_texture(glyph) != null and text.contains(" "):
		text = text.split(" ", true, 1)[1]
		p["intent_glyph"] = {"code": glyph, "alpha": base.a, "threat": threat}
	l.modulate = base
	# «Сколько раз видел» — точки под значком: • / •• / ••• (правило трёх раз).
	l.text = "%s\n%s" % [text, "•".repeat(clampi(n, 1, 3))]
	l.outline_size = [0, 0, 4, 16][clampi(n, 0, 3)]
	l.outline_modulate = Color(0.05, 0.04, 0.03, base.a)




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
	if not is_same(_knife_event, Combat.knife_event):
		_knife_event = Combat.knife_event
		_knife_waiting = false
		if not Replay.skipping_path() and not RunState.simulating and not RunState.building:
			if _knife_event.get("serial", -1) == Combat.show_serial and Combat.show_serial != _play_serial:
				# Засада. Сначала противник должен шагнуть на линию броска.
				_start_play()
				_knife_waiting = true
			else:
				_begin_throw()
		if not _knife_pending and not _knife_lines.is_empty():
			_finish_throw()
	if _knife_pending or _knife_waiting:
		return  # до прилёта ещё видны противник и прежнее число ножей на земле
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
		_glow.append(_people[id]["glow"])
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
	return _knife_pending or _play_i < _play.size()


func throwing() -> bool:
	return _knife_pending


func _begin_throw() -> void:
	var direction: Vector3 = cell_center(_knife_event["cell"]) - cell_center(WorldState.noah_cell())
	if direction.length_squared() > 0.0:
		_knife_pending = figure.throw_knife(direction.length(), _knife_event["part"], _knife_event["hit"])
		if _knife_pending:
			_facing = direction.normalized()


func _finish_throw() -> void:
	if _knife_pending and _knife_event["hit"]:
		_flash(_knife_event["target"])
	_knife_pending = false
	for line: Dictionary in _knife_lines:
		_tell(line)
	_knife_lines.clear()


## Строка приходит во время расчёта команды, до обновления вида по World.ticked.
func defer_knife_line(text: String, who: String, word: String) -> bool:
	if is_same(_knife_event, Combat.knife_event) or held:
		return false
	_knife_lines.append({"text": text, "who": who, "word": word})
	return true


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
	if _knife_pending or not is_playing():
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
			"knife":
				if _knife_waiting:
					_knife_waiting = false
					_begin_throw()
					if _knife_pending:
						return
					refresh()
			_:
				_flash(who)
				_ink_hit(e)
				_play_left += PLAY_HIT[slow]
	_update_units()


## Эффекты тушью удара (#179; только показ): след взмаха или полёт стрелы от бьющего к цели; на цели —
## «броня держит», тупой удар или брызги крови по направлению удара (fx события боя); убит — лужа крови.
func _ink_hit(e: Dictionary) -> void:
	var fx: String = str(e.get("fx", ""))
	var who: String = str(e["who"])
	var target: String = str(e.get("target", ""))
	if fx == "" or not InkFx.can_show() or not _show_pos.has(who) or not _show_pos.has(target):
		return
	var a: Vector3 = cell_center(_show_pos[who])
	var b: Vector3 = cell_center(_show_pos[target])
	var dir: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
	var key: String = "%s>%s:%d:%d" % [who, target, WorldState.step, _play_i]
	var up: Vector3 = Vector3(0.0, INK_HEIGHT, 0.0)
	if dir.length() <= 1.6:
		InkFx.fly(self, "swing_trail", a.lerp(b, 0.5) + up, dir, key + ":swing")
	else:
		InkFx.fly(self, "arrow_streak", a.lerp(b, 0.6) + up, dir, key + ":arrow")
	match fx:
		"armor":
			InkFx.fly(self, "armor_hold", b + up, -dir, key)
		"blunt":
			InkFx.fly(self, "blunt_hit", b + up, dir, key)
			InkFx.fly(self, "blood_splash", b + up, dir, key + ":blood")
		"blood":
			InkFx.fly(self, "blood_splash", b + up, dir, key)
	if bool(e.get("killed", false)):
		InkFx.ground(self, "blood_pool", b, key + ":pool")
		InkFx.fly(self, "dust_fall", b + Vector3(0.0, INK_HEIGHT * 0.4, 0.0), dir, key + ":fall")  # пыль от падения (#179, шаг 3)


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
			# Модель вместо капсулы (#292): какая — по полям бойца (data/figures.json → units);
			# капсула остаётся невидимой целью наведения и рамкой подписей.
			var fig: PersonFigure = PersonFigure.new()
			var combat_id: String = str((WorldState.combat if not WorldState.combat.is_empty()
					else WorldState.quiet_combat).get("id", ""))
			var key: String = PersonFigure.unit_model(u, PersonFigure.unit_definition(combat_id, str(uid)))
			if fig.build_model(root, key, _units.size()):
				body.layers = 0
				body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				fig = null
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
			_units[uid] = {"node": root, "label": label, "intent": _make_intent_label(root, 2.55), "body": body,
					"figure": fig}
		var node: Node3D = _units[uid]["node"]
		var at: Vector2i = Vector2i(int(u["x"]), int(u["y"]))
		var dir: int = int(u["dir"])
		if _play_i < _play.size() and _show_pos.has(uid):
			at = _show_pos[uid]
			dir = int(_show_dir[uid])
		node.position = cell_center(at)
		var f: Vector2i = WorldState.DIRS[dir]
		node.look_at(node.position + Vector3(float(f.x), 0.0, float(f.y)), Vector3.UP, true)
		if is_playing() or quiet:
			var before_hit: bool = _knife_waiting and uid == _knife_event["target"]
			node.visible = (before_hit or str(u["out"]) == "") and Perception.can_see_cell(WorldState.noah_cell(), WorldState.noah_dir, at)
		else:
			node.visible = str(u["out"]) == "" and Combat.noah_sees(str(uid))
		# Усталость — наклоном фигуры; сбитый с ног — почти лёжа. Чисел нет; слово — при наведении.
		var t: int = maxi(0, Combat.tier(str(uid)))
		var tilt: float = DOWN_TILT if int(u["down"]) > 0 and not quiet else TIRED_TILT[t]
		var body: MeshInstance3D = _units[uid]["body"]
		body.rotation = Vector3(-tilt, 0.0, 0.0)
		body.position = Vector3(0, 0.65 - 0.3 * tilt / DOWN_TILT, 0)
		var fig: PersonFigure = _units[uid]["figure"]
		if fig != null:
			# Наклон модели от стоп. Бойцы переставляются по клеткам рывком — скорость не считаем,
			# стоят в стойке (delta 0).
			fig.model.rotation = Vector3(-tilt, 0.0, 0.0)
			fig.animate(0.0, false)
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
		_style_intent(p, uid, hovered)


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


## След смерти (#386): на клетке прошлой смерти — тень Ноя в позе падения (DeathTrace), вблизи бледнеет;
## встал на клетку — «миг смерти». Видно только игроку; при наведении — строка из журнала.
var death_trace: DeathTrace


func _build_death_marks() -> void:
	for i: int in range(Head.deaths.size()):
		var d: Dictionary = Head.deaths[i]
		if int(d["x"]) < 0:
			continue  # запись срыва — без места (#219)
		_death_lines[Vector2i(int(d["x"]), int(d["y"]))] = LifeWords.death_line(d)
	death_trace = DeathTrace.new()
	death_trace.name = "DeathTrace"
	add_child(death_trace)
	death_trace.build([CardArt.blot_texture("small", 0), CardArt.blot_texture("small", 1)] as Array[Texture2D])


func _build_noah() -> void:
	noah = Node3D.new()
	noah.name = "Noah"
	add_child(noah)
	figure = NoahFigure.new()
	figure.build(noah, _mat(COLOR_NOAH), _mat(COLOR_CAULDRON))

	_target = MeshInstance3D.new()
	var ring: CylinderMesh = CylinderMesh.new()
	ring.top_radius = 0.35
	ring.bottom_radius = 0.35
	ring.height = 0.02
	_target.mesh = ring
	_target.material_override = _mat(COLOR_TARGET, true)
	_target.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_target)


## Как быстро стоящий Ной поворачивается телом туда, куда смотрит (доля пути за секунду, #367).
const BODY_TURN: float = 8.0


## Фигурка плавно движется между клетками. На логику не влияет. delta < 0 — сразу, без поворота.
func _update_noah(delta: float = -1.0) -> void:
	var from: Vector3 = cell_center(WorldState.noah_cell())
	var pos: Vector3 = from
	if not WorldState.path.is_empty():
		var to: Vector3 = cell_center(WorldState.path[0])
		var span: float = float(maxi(1, WorldState.next_cell_step - WorldState.move_started_step))
		var now: float = float(WorldState.step) + Clock.fraction
		var t: float = clampf((now - float(WorldState.move_started_step)) / span, 0.0, 1.0)
		pos = from.lerp(to, t)
		var dir: Vector3 = to - from
		if dir.length_squared() > 0.0001 and not facing_locked:
			_facing = dir.normalized()
		_target.visible = true
		_target.position = cell_center(WorldState.path[WorldState.path.size() - 1]) + Vector3(0, 0.02, 0)
	else:
		_target.visible = false
		_turn_body(delta)
	noah.position = pos
	noah.look_at(noah.position + _facing, Vector3.UP, true)
	_run_dust()


## Следы шага Ноя тушью (#179, шаги 3–4; только показ): на каждую клетку, с которой он сошёл, — пыль на бегу
## (вне боя), всплеск по воде (на любом шаге), капли крови, если ранен (через клетку). Вариант — от шага и
## клетки, без случайности.
var _dust_cell: Vector2i = Vector2i(-1, -1)


func _run_dust() -> void:
	var cell: Vector2i = WorldState.noah_cell()
	if cell == _dust_cell:
		return
	var left: Vector2i = _dust_cell
	_dust_cell = cell
	if not InkFx.can_show():
		return
	var fx: Array[String] = step_fx(left, cell, Grid.noah_steps_per_cell(), not WorldState.combat.is_empty(),
			Senses.floor_at(cell), WorldState.noah_wounds)
	var dir: Vector3 = cell_center(cell) - cell_center(left)
	var key: String = "step:%d:%d:%d" % [WorldState.step, left.x, left.y]
	for id: String in fx:
		match id:
			"dust_run":
				InkFx.fly(self, id, cell_center(left) + Vector3(0.0, 0.25, 0.0), dir, key)
			"water_splash":
				InkFx.fly(self, id, cell_center(cell) + Vector3(0.0, 0.2, 0.0), dir, key + ":water")
			"blood_drip":
				InkFx.ground(self, id, cell_center(left), key + ":blood")


## Что оставляет шаг с клетки left на cell: пыль — на бегу (не крадётся, без тяжёлой ноши), не в бою и не по
## воде; всплеск — по воде; капли крови — если ранен, через клетку. Только соседняя клетка: откат — не шаг.
static func step_fx(left: Vector2i, cell: Vector2i, steps_per_cell: int, in_combat: bool, ground: String,
		wounds: int) -> Array[String]:
	var out: Array[String] = []
	if left == Vector2i(-1, -1) or Rules.dist(left, cell) != 1:
		return out
	if ground == "water":
		out.append("water_splash")
	elif not in_combat and steps_per_cell == int(Grid.STEPS_PER_CELL["run"]):
		out.append("dust_run")
	if wounds > 0 and posmod(left.x + left.y, 2) == 0:
		out.append("blood_drip")
	return out


## Пыль на бегу (шаг 3) — частный случай step_fx.
static func run_dust_due(left: Vector2i, cell: Vector2i, steps_per_cell: int, in_combat: bool) -> bool:
	return step_fx(left, cell, steps_per_cell, in_combat, "", 0).has("dust_run")


## Стоящий Ной поворачивается телом туда, куда смотрит (noah_dir — взгляд за курсором; #367): тело и то, что
## он видит, не расходятся. Только вне боя (там тело и голова — свои правила боя), не во сне, не застывший
## и не в прицеле (там тело ведёт прицел).
func _turn_body(delta: float) -> void:
	if _knife_pending or facing_locked or not WorldState.combat.is_empty() or Body.asleep() or WorldState.noah_frozen():
		return
	var d: Vector2i = WorldState.DIRS[WorldState.noah_dir]
	var want: Vector3 = Vector3(float(d.x), 0.0, float(d.y)).normalized()
	if delta < 0.0:
		_facing = want
		return
	var turn: float = angle_difference(atan2(_facing.z, _facing.x), atan2(want.z, want.x))
	var angle: float = atan2(_facing.z, _facing.x) + turn * minf(1.0, delta * BODY_TURN)
	_facing = Vector3(cos(angle), 0.0, sin(angle))


## Куда смотрит тело Ноя (угол от оси x сетки к оси y, рад) — опора прицела камня (#362).
func body_angle() -> float:
	return atan2(_facing.z, _facing.x)


## Повернуть тело на угол (прицел: за мышью в пределах поворота; после броска — куда бросил). Только показ.
func face_angle(angle: float) -> void:
	_facing = Vector3(cos(angle), 0.0, sin(angle))


# --- Ной: модель и анимации — NoahFigure (scenes/noah_figure.gd, #274) ------------

## Модель и анимации Ноя.
var figure: NoahFigure

## Показ смерти (DeathShow): вид держит последний миг старого мира — мир уже восстановлен, но вид
## его не читает, пока его не пересоберут. cone — во сколько раз сужен конус зрения (1 — как был, 0 — в точку).
var held: bool = false
var waking: bool = false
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



## Поза сна: колени согнуты (crouch 0..1), пока Ной стоит.
func sleep_pose(crouch: float) -> void:
	figure.sleep_pose(crouch)


## После флешбека: Ной застыл — поза осевшего (NoahFigure).
func slump_after_return() -> void:
	figure.slump_after_return()


## Точка для камеры глаз (пачка «смерть глазами Ноя»): едет за головой; −Z — взгляд.
func noah_eye_anchor() -> Node3D:
	return figure.noah_eye_anchor()


## Смерть Ноя назад или вперёд — только показ (NoahFigure.play_noah_death).
func play_noah_death(back: bool, speed: float = 1.0, from: float = 0.0) -> float:
	return figure.play_noah_death(back, speed, from)


## Длина анимации смерти (с) — для показа смерти; 0 — модели нет.
func noah_death_length(back: bool) -> float:
	return figure.noah_death_length(back)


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
		var glow: StandardMaterial3D = body.material_override as StandardMaterial3D
		# Модель вместо капсулы (#286): капсула остаётся невидимой целью наведения (FigurePick).
		var fig: PersonFigure = PersonFigure.new()
		if fig.build(root, code, i):
			body.layers = 0
			body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			glow = fig.glow
		else:
			fig = null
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
				"figure": fig, "glow": glow,
				"name": ArcData.npc_name(code), "caption": shared.get(code, ArcData.npc_name(code)),
				"intent": _make_intent_label(root, 3.2)}


## Модели людей: стойка, шаг или бег по движению фигурки; убитый лежит (#286).
func _animate_people(delta: float) -> void:
	for code: String in _people:
		var fig: PersonFigure = _people[code]["figure"]
		if fig != null and WorldState.npcs.has(code):
			fig.animate(delta, str(WorldState.npcs[code]["out"]) == "dead")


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
		# Убитый лежит телом на своей клетке (раздел 9: прятать тела нельзя). У модели — поза
		# смерти (PersonFigure), лежит только невидимая капсула наведения.
		var body: MeshInstance3D = p["body"]
		if p["figure"] != null:
			var down: bool = str(npc["out"]) == "dead"
			body.rotation = Vector3(PI / 2.0, 0, 0) if down else Vector3.ZERO
			body.position = Vector3(0, 0.3, -0.875) if down else Vector3(0, 0.875, 0)
		if str(npc["out"]) == "dead":
			if p["figure"] == null:
				node.rotate_object_local(Vector3.RIGHT, PI / 2.0)
				node.position.y = 0.3
			var title: String = str(p["name"]) if Hud.debug else str(p["caption"])
			(p["label"] as Label3D).text = "%s\nтело" % title if Hud.debug or hovered else "тело"
			(p["intent"] as Label3D).text = ""
			p["glyphs"] = [] as Array[Dictionary]
			p["intent_glyph"] = {}
			continue
		var states: Dictionary = npc["states"]
		var marks: Array[String] = []
		# Состояния — значками тушью над головой (#109; ui_icons.json → states), словом — при наведении.
		var glyphs: Array[Dictionary] = []
		var state_words: Array[String] = []
		for st: Array in [["drunk", int(states["drunk"]) > 0, "пьян %d" % int(states["drunk"])],
				# Обиженный жестоким словом (hurt) — тот же значок «зол» (один знак — один смысл).
				["angry", str(states["mood"]) == "angry" or int(states["hurt"]) == 1, "зол"],
				# «Насторожен» — состояние. Внимание и погоню отдельно рисует EdgeMarks.
				["alert", int(states["alert"]) > 0 or int(npc["sign_until"]) > WorldState.step, "насторожен"],
				["asleep", str(npc["activity"]) == "sleep", "спит"]]:
			if not bool(st[1]):
				continue
			var gcode: String = UiArt.glyph_for("states", str(st[0]))
			if gcode != "" and UiArt.glyph_texture(gcode) != null:
				glyphs.append({"code": gcode, "count": int(states["drunk"]) if st[0] == "drunk" else 0})
				state_words.append(str(st[2]))
			else:
				marks.append(str(st[2]))
		p["glyphs"] = glyphs
		if hovered or Hud.debug:
			marks = state_words + marks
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
		_style_intent(p, str(code), hovered)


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
