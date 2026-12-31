class_name WorldView
extends Node3D
## Вид мира из серых примитивов (Ной — модель с анимациями). Только производное от WorldState
## и данных карты: пересоздаётся целиком после каждого отката и ничего не хранит.
## Клетка (x, y) — квадрат 1×1 м с центром в (x + 0,5; 0; y + 0,5).

const CampSight = preload("res://scenes/exploration/camp_sight.gd")
const COLOR_GROUND: Color = Color(0.36, 0.36, 0.34)
const Plate = preload("res://mezzotint/proof.gd")
const Wear = preload("res://field/wear.gd")
const PrintPool = preload("res://field/pool.gd")
var _plate_light: DirectionalLight3D
const Wash = preload("res://wash/effects.gd")
var wash: Wash
const Hold = preload("res://impact/hold.gd")
var _impact_hold := Hold.new()
const ForeseenStrike = preload("res://scenes/foresight.gd")
var _foresight: ForeseenStrike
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
const POOL_FRONT: float = 0.15  # на столько лужа под Ноем сдвинута к камере (м)

## Клетки боя под курсором: «увидел — знаю», сектора удара, ход Ноя (CombatCells, NO-274).
var cells: CombatCells
var _ground_grid: MeshInstance3D
var _battle_hover: bool = false
var history_open: bool = false
const WalkGhost = preload("res://scenes/walk_ghost.gd")
var _ghost: WalkGhost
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
## Клеточный обзор в игре.
const WatchFeedback = preload("res://scenes/watch_feedback.gd")
const WatchPose = preload("res://scenes/watch_pose.gd")
var feedback: WatchFeedback = WatchFeedback.new()
var _stealth: StealthOverlay
## Бойцы, вещи на земле, ножи в бою, предметы окружения.
var _units: Dictionary = {}
var _bush_echoes: Dictionary = {}
## Силуэты бойцов, пропавших из виду (#513).
var ghosts: UnseenGhosts = null
var _loose: Node3D
var _pieces: Dictionary = {}
var _objects: Dictionary = {}
var _object_bodies: Dictionary = {}
var _field: Dictionary = {}
const STATE_WORDS: Dictionary = {
	"shown": "показана мерка", "ready": "готово",
	"full": "доверху", "empty": "пусто", "drugged": "с примесью", "ok": "в порядке",
	"sawn": "виден подпил", "lit": "горит", "out": "потушен",
	"stacked": "сложены", "knocked": "раскиданы", "open": "поднят", "closed": "опущен",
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
const COLOR_EMBERS: Color = Color(0.95, 0.34, 0.08, 0.85)
const COLOR_FIELD: Color = Color(0.85, 0.7, 0.25, 0.5)  # предмет на поле, с которым можно что-то сделать
const Motion = preload("res://scenes/combat_motion.gd")
const Order = preload("res://scenes/combat_order.gd")
## Главная дорожка показа: то, что касается Ноя, по одному (#647).
var motion: Motion = Motion.new()
## Драка в стороне: что ещё ждёт своей очереди и что играет рядом с главной дорожкой.
var _aside: Array[Dictionary] = []
var _lanes: Array[Motion] = []
## Номера событий, показ которых кончился; последний показанный шаг каждого бойца.
var _shown_events: Dictionary = {}
var _last_step: Dictionary = {}
var _step_speed: Dictionary[Node3D, float] = {}
var show_pace: float = 1.0
var _stab_target: String = ""
var _stab_result: Dictionary = {}
var _falling: Dictionary = {}
signal contact_shown(who: String, target: String, kind: String, at: Vector3)
var _play_serial: int = -1
var _play: Array[Dictionary] = []
var _play_i: int = 0
var _entry_battle := ""
var _drawing: Array[PersonFigure] = []
var _knife_event: Dictionary
var _knife_waiting: bool = false
var _knife_pending: bool = false
const GroundKnife = preload("res://scenes/ground_knife.gd")
const EmbeddedKnife = preload("res://scenes/embedded_knife.gd")
const FallenView = preload("res://scenes/fallen_view.gd")
var fallen: FallenView = FallenView.new()
var _embedded: Array[EmbeddedKnife] = []
var _drop_cell: Vector2i = Vector2i(-1, -1)
var _drop_pose: Transform3D
var _ricochet: bool = false
var _throw_from: float = 0.0
var _throw_toward: float = 0.0
var _rehearsal_yaw: float = 0.0
var _release_pending: bool = false
var _evade_pending: bool = false
var _knife_lines: Array[Dictionary] = []
var reporting_knife: bool = false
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
const COLOR_BLOOD: Color = Color("5c211bd6")
const COLOR_TRACE: Color = Color(0.12, 0.09, 0.07)
const TRACE_HEIGHT: float = 0.012


static func cell_center(cell: Vector2i) -> Vector3:
	return Vector3(float(cell.x) + 0.5, 0.0, float(cell.y) + 0.5)


func dress_actor(fig: PersonFigure, key: String, _identity: String) -> void:
	if not InkFx.can_show() or not Plate.Belt.measures.has(key):
		return
	if PrintPool.prepare(fig, key, true):
		# Оригинальный комплект без случайного изменения пропорций и цвета.
		Wear.dress(fig.model, key, 0)
		Plate.enable(fig.model, key, _plate_light)


func _ready() -> void:
	for child: Node in get_parent().get_children():
		if child is DirectionalLight3D:
			_plate_light = child
			break
	# Новая сцена (после отката) старую пачку показа не проигрывает.
	_play_serial = Combat.show_serial
	_entry_battle = str(WorldState.combat.get("id", ""))
	_knife_event = Combat.knife_event
	_build_ground()
	_build_props()
	_build_death_marks()
	_build_noah()
	if InkFx.can_show():
		wash = Wash.new()
		add_child(wash)
	_build_people()
	_build_objects()
	memory = LifeMemory.new()
	add_child(memory)
	memory.build(death_trace.marks, _object_bodies)
	_build_highlights()
	Perception.search_started.connect(feedback.searching)
	Perception.spotted.connect(feedback.spotted)
	Perception.caught.connect(feedback.caught)
	_stealth = StealthOverlay.new()
	add_child(_stealth)
	_loose = Node3D.new()
	add_child(_loose)
	cells = CombatCells.new()
	add_child(cells)
	add_child(PotSmoke.new())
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


## Неподвижный курсор при входе в бой не выбирает клетку.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Combat.is_noah_turn() and not is_playing():
		_battle_hover = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_battle_hover = false


func _process(delta: float) -> void:
	if not visible:
		if _foresight != null:
			_foresight.clear()
		return  # сон под чёрным экраном
	cells.visible = not held
	if held and _ghost != null:
		_ghost.hide()
	if held:
		# Показ смерти: мир уже восстановлен, а здесь — последний миг старого. Ничего не читаем из мира,
		# анимация смерти идёт в своём AnimationPlayer.
		return
	if _knife_pending and _release_pending and figure.released_knife():
		_release_pending = false
		Sfx.play("blade_swing")
		Sfx.play("knife_air")
	if _knife_pending and _evade_pending:
		var knife: NoahFigure.HandGear = figure._held_knife
		if knife.player.current_animation_position >= knife.impact_time - Motion.EVADE_LEAD:
			_evade_pending = false
			Motion.react(self, _knife_event.target, noah, "miss")
	if _knife_pending and not figure.before_impact():
		_finish_throw()
		refresh()
	_step_speed.clear()
	_advance_play(delta)
	_update_noah(delta)
	figure.animate(delta, walking_in_combat())
	_pointed = _body_under_cursor()
	feedback.advance(delta)
	_update_people(delta)
	_place_fighters()
	_place_lanes()
	for uid: String in _units:
		var unit: Dictionary = _units[uid]
		var fighter: PersonFigure = unit["figure"]
		if fighter != null:
			var fighting := not WorldState.combat.is_empty() or is_playing()
			fighter.show_gear(fighting)
			# Падение может закончиться раньше возврата руки нападающего.
			# До переноса модели в Fallen сохраняем последний кадр падения.
			var down: bool = _falls_now(unit["node"]) or (_falling.has(uid) and fighter.current_anim() == fighter.fall.clip_name)
			var at_rest: bool = down and fighter._anim != null and not fighter._anim.is_playing()
			fighter.animate(delta, at_rest, fighting, _step_speed.get(unit.node, 0.))
	_animate_people(delta)
	if _foresight == null and InkFx.can_show() and (CombatDodge.is_asking() or motion.event.get("k") == "hit"):
		_foresight = ForeseenStrike.new()
		add_child(_foresight)
	if _foresight != null:
		_foresight.advance(self, delta)
	_update_unit_labels()
	_figure_labels.wordy = _wordy()
	_figure_labels.layout(get_viewport().get_camera_3d(), noah, _people, _units, _pointed)
	_update_objects()
	_update_highlights()
	_update_trace_labels()
	if not walking_in_combat():
		_stealth.update_sight(_watchers())
	_set_ground_grid(WorldState.combat.is_empty())
	var playing: bool = is_playing()
	if not Combat.is_noah_turn() or playing or Clock.menu_open or history_open or get_viewport().gui_get_hovered_control() != null:
		_battle_hover = false
	var overview: bool = inspect_all and not Clock.menu_open and not history_open
	var taking: bool = _battle_hover and Combat.can_recover(fallen.at(_pointed))
	sector_uid = cells.update(hover_cell if _battle_hover and not taking else Vector2i(-1, -1), playing, overview)
	if _ghost == null and not cells.forecast.is_empty():
		_ghost = WalkGhost.new()
		add_child(_ghost)
		_ghost.build(figure)
	if _ghost != null:
		_ghost.preview(cells.forecast)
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
	var wordy: bool = _wordy()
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
		if not wordy:
			text = ""
	elif not wordy:
		text = text.get_slice(" ", 0)  # своего рисунка нет — знак без слов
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
					and (_people[code]["body"] as MeshInstance3D).is_visible_in_tree() and Knowledge.routine_known(str(code)):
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
		if not _people[code].has("sight_fade"):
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
		var kind: String = ""
		var hears: bool = false
		if bool(e[2]):
			if not edge:
				continue
			mark = "!"
		elif WorldState.npcs.has(code):
			if str(WorldState.npcs[code]["out"]) == "dead":
				continue
			alert = int(WorldState.npc_state(code, "alert")) > 0
			if WorldState.combat.is_empty() and Perception.present(code):
				kind = feedback.state(code)
				hears = feedback.listeners.has(code)
				mark = {"glance":"?", "watch":"watch", "chase":"!", "seen":"seen", "lost":"lost",
						"search":"search", "noise":"search", "scan":"search"}.get(kind, "")
				if mark in ["?", "watch"]:
					fill = clampf(float(WorldState.npcs[code]["notice"]) / Senses.notice_full(), 0.0, 1.0)
				if mark == "" and hears:
					mark = "hear"
		if not edge:
			if mark == "":
				continue
			p = camera.unproject_position(node.global_position + Vector3(0, 2.6, 0)) - Vector2(0, 24)
		var at: Vector2 = Vector2(clampf(p.x, rect.position.x, rect.end.x), clampf(p.y, rect.position.y, rect.end.y))
		var indicator: Dictionary = {"pos": at, "dir": (p - center).normalized(), "edge": edge,
				"mark": mark, "fill": fill, "alert": alert, "enemy": bool(e[2]), "hears": hears}
		if not edge and mark in ["lost", "search"]:
			var target: Vector2i = feedback.searches[code].cell
			if Perception.can_see_cell(WorldState.noah_cell(), WorldState.noah_dir, target) \
					and Rules.dist(WorldState.noah_cell(), target) <= Perception.noah_view_range(target):
				indicator["search_at"] = camera.unproject_position(cell_center(target))
				indicator["feet"] = camera.unproject_position(node.global_position)
			if feedback.searches[code].time < 1.15:
				indicator["label"] = WatchFeedback.words(kind)
		elif not edge and kind in ["chase", "seen"] and feedback.discoveries.has(code):
			indicator["label"] = WatchFeedback.words(kind)
		out.append(indicator)
	_figure_labels.attention = out
	return out


## Пересобрать то, что меняется по шагам: вещи на земле, ножи, бойцы, предметы.
func refresh() -> void:
	if held:
		return  # показ смерти: мир уже другой, вид держит последний миг старого
	_stab_target = ""
	if not _stab_result.is_empty():
		var hit: Dictionary = _stab_result
		_stab_result = {}
		var result: String = hit.word
		_play_serial = Combat.show_serial
		_play = [{"k":"hit", "who":Combat.NOAH, "target":hit.who, "slow":true,
				"fx":"armor" if result == "не берёт" else "blood", "killed":result == "убит"}, hit]
		_play_i = 0
		_clear_aside()
		if result == "убит":
			_falling[hit.who] = true
		_show_pos.clear()
		_show_dir.clear()
		return
	if not _pending_route.is_empty():
		play_walk(_pending_route)
		_pending_route.clear()
	if walking_in_combat() and _walk.back() == CombatGrid.noah():
		return  # до прихода не показываем, кто откроется из-за поворота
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
		if not _knife_pending and not _knife_waiting and (not _knife_lines.is_empty() or _knife_event.has("mark")):
			_finish_throw()
	if _play_serial == Combat.show_serial and _showing_events():
		return  # не раскрывать итог до конца показа
	if _knife_pending or _knife_waiting:
		return  # до прилёта ещё видны противник и прежнее число ножей на земле
	if Combat.show_serial != _play_serial:
		_start_play()
		if is_playing():
			_update_units()
			return  # старые следы и вещи остаются до конца показа
	var counts: Dictionary = {}
	for g: Variant in WorldState.ground:
		var e: Array = g
		_show_piece(counts, Vector2i(int(e[0]), int(e[1])), COLOR_ITEM, str(e[2]))
	if not WorldState.combat.is_empty():
		for k: Variant in WorldState.combat["knives"]:
			_show_piece(counts, Vector2i(int((k as Array)[0]), int((k as Array)[1])), Color(0.8, 0.8, 0.85), Combat.KNIFE_ITEM, 0.0, true)
		if wash == null:
			for k: Variant in WorldState.combat["oil"]:
				_show_piece(counts, Vector2i(int((k as Array)[0]), int((k as Array)[1])), COLOR_OIL, "", 0.02, true)
			for k: Variant in WorldState.combat.get("embers", []):
				_show_piece(counts, Vector2i(int((k as Array)[0]), int((k as Array)[1])), COLOR_EMBERS, "", 0.025, true)
			for k: Variant in WorldState.combat["smoke"]:
				_show_piece(counts, Vector2i(int((k as Array)[0]), int((k as Array)[1])), COLOR_SMOKE, "", 0.9, true)
	if wash != null:
		wash.sync(WorldState.combat)
	_update_traces(counts)
	_update_units()
	_sync_embedded()
	# Предметы на поле, с которыми Ной может что-то сделать (не больше трёх): пятно и подпись.
	_field.clear()
	if Combat.is_noah_turn() and not is_playing():
		for fa: Dictionary in Combat.field_actions():
			_field[fa["object"]] = fa
			_show_piece(counts, fa["cell"], COLOR_FIELD, "", 0.03)
	_remove_unused(counts)
	_drop_cell = Vector2i(-1, -1)
	_update_objects()


## Следы из журнала изменений: тёмное пятно на клетке, подпись — когда Ной рядом (или отладка).
func _update_traces(counts: Dictionary) -> void:
	var keep: Dictionary = {}
	for t: Dictionary in WorldTraces.current():
		var cell: Vector2i = t["cell"]
		_show_piece(counts, cell, COLOR_BLOOD if t["type"] == "wounded" else COLOR_TRACE, "", TRACE_HEIGHT)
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
	_update_trace_labels()


func _update_trace_labels() -> void:
	for e: Dictionary in _trace_labels.values():
		var nearby: bool = Rules.dist(WorldState.noah_cell(), e["cell"]) <= Actions.NEAR
		var reading: bool = WorldState.combat.is_empty() or (inspect_all and not history_open and not is_playing())
		(e["label"] as Label3D).visible = Hud.debug or (nearby and reading)


## Есть ли предмет на месте: ещё не положен или уже взят — не рисуем и не подписываем (#651).
static func object_here(id: String) -> bool:
	return str(WorldState.objects.get(id, "")) not in ["none", "taken", "gone"]


func _update_objects() -> void:
	for id: Variant in _objects:
		if not Actions.object_cells.has(id):
			continue  # набор предметов уже сменился, вид ещё прежний (пробные бои, #609)
		var lbl: Label3D = _objects[id]
		(_object_bodies[id] as MeshInstance3D).visible = object_here(id)
		if not object_here(id):
			lbl.visible = false
			continue
		var cell: Vector2i = Actions.object_cells[id]
		var near: bool = Rules.dist(WorldState.noah_cell(), cell) <= Actions.NEAR
		var hovered: bool = _focus_id == id or _pointed == _object_bodies[id] or (_pointed == null and CombatGrid.world(hover_cell) == cell)
		var inspect: bool = inspect_all and _glow.has((_object_bodies[id] as MeshInstance3D).material_override)
		lbl.visible = Hud.debug or near or hovered or inspect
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
	if _people.get(who, {}).has("sight_fade"):
		return null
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
		if body.is_visible_in_tree() and (body == _pointed or (_pointed == null and Actions.object_cells.get(id, Vector2i(-1, -1)) == CombatGrid.world(hover_cell))):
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
	if _observer_cell != WorldState.noah_cell() or _observer_dir != CampSight.key():
		_update_people()
	var hit: FigurePick = FigurePick.new(camera, screen, _pickable)
	_pointer_hit = hit
	_pointed = hit.body
	if hit.body == null:
		return hit
	hit.fallen = fallen.at(hit.body)
	if hit.fallen >= 0:
		hit.cell = CombatGrid.pick(fallen.entries[hit.fallen].node.position)
		return hit
	for code: String in _people:
		if hit.body != _people[code]["body"]:
			continue
		if CampSight.person(code):
			hit.cell = CombatGrid.from_world(WorldState.person_cell(code))
			for unit: Dictionary in WorldState.combat.get("units", {}).values():
				if unit.npc == code:
					hit.cell = Vector2i(unit.x, unit.y)
					break
			if str(WorldState.npcs[code]["out"]) == "":
				hit.person = code
		else:
			hit.body = null
			_pointed = null
		return hit
	for uid: String in _units:
		if hit.body == _units[uid]["body"]:
			var pos: Vector3 = (_units[uid]["node"] as Node3D).position
			hit.cell = CombatGrid.pick(pos)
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
	for person: Dictionary in _people.values():
		var fig: PersonFigure = person.get("figure") as PersonFigure
		if fig != null and fig.glow != null and _glow.has(fig.glow):
			fig.show_inspection(on)


## Один ключ описывает вид, а не срок действия эффекта. На клетке бывает
## несколько одинаковых вещей, поэтому у каждого ключа свой список узлов.
## Предметы и следы мира сохраняют метровые координаты и во время боя.
func _show_piece(counts: Dictionary, cell: Vector2i, color: Color, item: String, height: float = 0.0, battle_cell: bool = false) -> void:
	var side: float = CombatGrid.size() if battle_cell else 1.0
	var key: Array = [cell, color, item, height, side]
	var index: int = counts.get(key, 0)
	counts[key] = index + 1
	if not _pieces.has(key):
		_pieces[key] = []
	var group: Array = _pieces[key]
	if index == group.size():
		group.append(_add_patch(cell, color, height, side) if height > 0.0 else _add_loose(cell, color, item, index))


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


func _add_patch(cell: Vector2i, color: Color, height: float, side: float) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	if color == COLOR_SMOKE:
		var cloud: SphereMesh = SphereMesh.new()
		cloud.height = height
		cloud.radius = 0.58
		mi.mesh = cloud
		mi.material_override = _mat(color, true)
	else:
		var plane: PlaneMesh = PlaneMesh.new()
		plane.size = Vector2.ONE * side
		var stain: ShaderMaterial = ShaderMaterial.new()
		stain.shader = preload("res://scenes/blood_trace.gdshader") if color == COLOR_BLOOD else preload("res://shaders/ground_stain.gdshader")
		stain.set_shader_parameter("tint", color)
		stain.set_shader_parameter("seed", cell.x * 0.71 + cell.y * 1.37)
		if color != COLOR_BLOOD:
			stain.set_shader_parameter("ring", color == COLOR_FIELD)
		mi.mesh = plane
		mi.material_override = stain
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = cell_center(cell) * side + Vector3(0, height / 2.0, 0)
	_loose.add_child(mi)
	return mi


# --- перемещение Ноя в бою -------------------------------------------------

## Команда уже рассчитана. Показываем только пройденную часть, включая остановку на масле.
var _walk: Array[Vector2i] = []
var _walk_start: Vector3
var _walk_travel := 0.
var _walk_first := true
var _pending_route: Array[Vector2i] = []


func prepare_walk(target: Vector2i) -> void:
	_pending_route = CombatNoah.path_for_noah(target)


func play_walk(route: Array[Vector2i]) -> void:
	var last: int = route.find(CombatGrid.noah())
	if last < 0 or held or is_playing() or not WorldState.path.is_empty():
		return
	_walk = route.slice(0, last + 1)
	_walk_start = noah.position
	_walk_travel = 0.
	_walk_first = true
	_battle_hover = false


func walking_in_combat() -> bool:
	return not _walk.is_empty()


func _walk_frame(delta: float) -> Vector3:
	var pos: Vector3 = noah.position
	var speed: float = 1.55 if WorldState.sneak else 2.85
	var distance: float = maxf(delta, 0.0) * speed
	while distance > 0.0 and not _walk.is_empty():
		var dest: Vector3 = CombatGrid.center(_walk[0])
		var length := _walk_start.distance_to(dest)
		var left := maxf(0., length - _walk_travel)
		if length > 0.0001:
			var dir := _walk_start.direction_to(dest)
			var angle: float = atan2(dir.z, dir.x)
			if not facing_locked:
				face_angle(rotate_toward(body_angle(), angle, 16.0 * minf(distance, left) / speed))
		if distance < left:
			_walk_travel += distance
			var t := Motion.step_fraction(_walk_travel / length, length / speed, _walk_first, _walk.size() == 1)
			return _walk_start.lerp(dest, t)
		_walk.pop_front()
		distance -= left
		pos = dest
		_walk_start = dest
		_walk_travel = 0.
		if length > .0001:
			_walk_first = false
	return pos


func is_playing() -> bool:
	return not _drawing.is_empty() or walking_in_combat() or throwing() or _showing_events()


func _showing_events() -> bool:
	return _play_i < _play.size() or not motion.event.is_empty() or _aside_busy()


func _aside_busy() -> bool:
	return not _lanes.is_empty() or not _aside.is_empty()


## Кто сейчас действует на экране: сперва тот, чьё дело касается Ноя. "" — никого.
func acting() -> String:
	for lane: Motion in ([motion] as Array[Motion]) + _lanes:
		var who: String = str(lane.event.get("who", ""))
		var node: Node3D = Motion.entry(self, who).get("node") if who != "" and who != Combat.NOAH else null
		if node != null and node.is_visible_in_tree():
			return who
	return ""


func throwing() -> bool:
	return _knife_pending or (figure != null and figure.rehearsing())


## Проба без команды cthrow, очереди попадания, снаряда и затрат.
func rehearse_throw(uid: String, part: String) -> void:
	if not NoahFigure.rehearse_throws or held or is_playing() or not Combat.is_noah_turn():
		return
	if not WorldState.combat["units"].has(uid) or not Combat.can_target_throw(uid):
		return
	var direction: Vector3 = CombatGrid.center(Combat.pos(WorldState.combat, uid)) - noah.position
	figure.rehearse(direction.length(), part)
	if figure.rehearsing():
		_rehearsal_yaw = atan2(direction.z, direction.x)


func _begin_throw() -> void:
	# Последнее попадание может завершить бой раньше показа броска.
	var direction: Vector3 = _knife_event.get("offset", CombatGrid.center(_knife_event["cell"]) - CombatGrid.center(CombatGrid.noah()))
	if direction.length_squared() > 0.0:
		_knife_pending = figure.throw_knife(direction.length(), _knife_event["part"], _knife_event["hit"])
		if _knife_pending:
			_release_pending = true
			_evade_pending = not _knife_event.hit and _knife_event.part == "precise"
			_throw_from = body_angle()
			_throw_toward = atan2(direction.z, direction.x)
			# При отскоке нож тоже сначала касается брони. Для промаха
			# оставляем точку на земле в стороне от уклоняющегося противника.
			if not _evade_pending:
				var point: Vector3 = Motion.anchor(self, _knife_event.target, _knife_event.part == "leg", _knife_event.part == "arm")
				var offset: Vector3 = to_local(point) - noah.position
				var forward: Vector3 = direction.normalized()
				if not point.is_zero_approx() and offset.distance_to(direction) < 2.0:
					figure._held_knife.destination = Vector3(Vector3.UP.cross(forward).dot(offset), offset.y, forward.dot(offset))


func awaits_knife_wound(who: String, word: String) -> bool:
	var e: Dictionary = Combat.knife_event
	return not held and not is_same(_knife_event, e) and e.get("target") == who \
			and e.has("mark") and not e.has("killed") and word in ["ранен", "убит"]


func _knife_audible(who: String) -> bool:
	var entry: Dictionary = Motion.entry(self, who)
	var node: Node3D = entry.get("node")
	return Sfx.knife_audible(self) and is_instance_valid(node) and node.is_visible_in_tree() and not entry.has("sight_fade")


func _finish_throw() -> void:
	_evade_pending = false
	var wound: String = ""
	if _knife_event.has("mark"):
		wound = "убит" if _knife_event.get("killed", false) else "ранен"
	var audible: bool = _knife_event.get("hit", false) and _knife_audible(_knife_event.target)
	if audible:
		Sfx.knife_result(_knife_event.target, wound, Motion.anchor(self, _knife_event.target))
	if _knife_pending and figure.released_knife():
		var knife: NoahFigure.HandGear = figure._held_knife
		if _knife_event.hit and _knife_event.has("mark"):
			var uid: String = _knife_event.target
			var data: Dictionary = Motion.entry(self, uid)
			if not data.is_empty():
				var pose: Transform3D = knife.contact_pose() if knife._launched else Transform3D.IDENTITY
				_embed(data, _knife_event.mark, pose)
				if _knife_event.get("killed", false):
					_falling[uid] = true
					motion.begin(self, {"k":"knife_fall", "who":uid, "target":uid, "fall_sound":audible})
		elif knife._launched:
			_drop_cell = _knife_event.cell
			_drop_pose = _loose.global_transform.affine_inverse() * knife.contact_pose()
			_ricochet = _knife_event.hit  # сбил с ног не раной: отскочил и упал
	elif audible and wound == "убит":
		# Показ оборвался: вместо падения сразу появится лежащее тело.
		Sfx.play_at("body_fall", Motion.anchor(self, _knife_event.target))
	# В засаде слово остаётся на своём месте в очереди, даже если крик уже закончился.
	if wound != "" and _knife_event.has("serial") and _play_i < _play.size():
		var next: Dictionary = _play[_play_i]
		if next.k == "say" and next.get("who") == _knife_event.target and next.get("word") == wound:
			next["knife_result"] = true
	for line: Dictionary in _knife_lines:
		_tell(line)
	_knife_lines.clear()
	_knife_pending = false


func _embed(data: Dictionary, mark: Dictionary, pose: Transform3D) -> void:
	var index: int = 0
	for existing: EmbeddedKnife in _embedded:
		if not is_instance_valid(existing.socket) or not (data.node as Node3D).is_ancestor_of(existing.socket):
			continue
		if is_same(mark, existing.mark):
			return
		if EmbeddedKnife.joint(existing.mark.part) == EmbeddedKnife.joint(mark.part):
			index += 1
	var pin: EmbeddedKnife = EmbeddedKnife.new()
	pin.attach(data, mark, figure._held_knife, index, pose)
	_embedded.append(pin)


## Восстанавливаем ножи после загрузки без повтора удара. Пока идёт показ,
## refresh откладывает это до конца движения, как и обновление вещей на земле.
func _sync_embedded() -> void:
	var c: Dictionary = WorldState.combat if not WorldState.combat.is_empty() else WorldState.quiet_combat
	var units: Dictionary = c.get("units", {})
	var previous: Array[EmbeddedKnife] = _embedded
	_embedded = []
	for uid: String in units:
		var u: Dictionary = units[uid]
		if not u.has("embedded_knives") or figure._held_knife == null:
			continue
		var data: Dictionary = Motion.entry(self, uid)
		if data.is_empty():
			continue
		_sync_marks(data, u["embedded_knives"], previous)
	for body: Dictionary in fallen.entries:
		_sync_marks(body, body.record.knives, previous)
	for pin: EmbeddedKnife in previous:
		if not _embedded.has(pin):
			pin.clear()


func _sync_marks(data: Dictionary, marks: Array, previous: Array[EmbeddedKnife]) -> void:
	if figure._held_knife == null:
		return
	for mark: Dictionary in marks:
		for pin: EmbeddedKnife in previous:
			if is_same(mark, pin.mark) and is_instance_valid(pin.socket) and (data.node as Node3D).is_ancestor_of(pin.socket):
				_embedded.append(pin)
				break
		_embed(data, mark, Transform3D.IDENTITY)


## Строка приходит во время расчёта команды, до обновления вида по World.ticked.
func prepare_stab(uid: String) -> void:
	_stab_target = uid if CombatStrikes.can_stab(uid) else ""


func defer_knife_line(text: String, who: String, word: String) -> bool:
	if _stab_target != "" and who == _stab_target and word in ["не берёт", "ранен", "убит", "в спину"] and not held:
		_stab_result = {"k":"say", "text":text, "who":who, "word":word}
		return true
	if is_same(_knife_event, Combat.knife_event) or held:
		return false
	_knife_lines.append({"text": text, "who": who, "word": word, "knife_result": awaits_knife_wound(who, word)})
	return true


## Панель и мысли не должны сообщать о ране, пока стрела ещё на тетиве.
func awaiting_wound() -> bool:
	if not motion.landed and _wounds_noah(motion.event):
		return true
	for i: int in range(_play_i, _play.size()):
		if _wounds_noah(_play[i]):
			return true
	return false


static func _wounds_noah(e: Dictionary) -> bool:
	return e.get("target", "") == Combat.NOAH and e.get("fx", "") in ["blood", "blunt"]


func _start_play() -> void:
	# Новый показ начался раньше, чем доиграл старый: его строки боя не теряются — отдать сразу.
	for i: int in range(_play_i, _play.size()):
		if str(_play[i]["k"]) == "say":
			_tell(_play[i])
	for lane: Motion in _lanes:
		_say(lane)
	for e: Dictionary in _aside:
		for line: Dictionary in e["says"]:
			_tell(line)
	_clear_aside()
	_play_serial = Combat.show_serial
	var order: Order = Order.arrange(Combat.show_events, Combat.show_from, Order.guards())
	_play = order.main
	_aside = order.aside
	show_pace = order.pace
	_play_i = 0
	_impact_hold.clear()
	motion.stop()
	_falling.clear()
	for e: Dictionary in Combat.show_events:
		if e.get("killed", false):
			_falling[e.target] = true
	_show_pos = {}
	_show_dir = {}
	for uid: Variant in Combat.show_from:
		var a: Array = Combat.show_from[uid]
		_show_pos[uid] = Vector2i(int(a[0]), int(a[1]))
		_show_dir[uid] = int(a[2])


## После расчёта боя у людей лагеря уже конечные координаты. На время показа
## используем те же исходные клетки и повороты, что у остальных бойцов.
func _place_fighters() -> void:
	if not is_playing():
		return
	for uid: String in _show_pos:
		var data: Dictionary = Motion.entry(self, uid)
		if data.is_empty() or _units.has(uid) or uid == Combat.NOAH:
			continue
		var node: Node3D = data.node
		node.position = CombatGrid.center(_show_pos[uid], Combat.show_grid)
		var d: Vector2i = WorldState.DIRS[_show_dir[uid]]
		node.rotation.y = atan2(float(d.x), float(d.y))


## Драка в стороне снята с показа (новый показ, свой удар Ноя).
func _clear_aside() -> void:
	for lane: Motion in _lanes:
		lane.stop()
	_lanes.clear()
	_aside.clear()
	_shown_events.clear()
	_last_step.clear()


func _place_lanes() -> void:
	_place(motion)
	for lane: Motion in _lanes:
		_place(lane)


## Событие вне взгляда Ноя длится ноль: доли у него нет, 0 / 0 портило поворот фигуры (#720).
func _place(lane: Motion) -> void:
	if lane.duration > 0.0:
		lane.place()


func _falls_now(node: Node3D) -> bool:
	for lane: Motion in ([motion] as Array[Motion]) + _lanes:
		if lane.landed and lane.victim == node and bool(lane.event.get("killed", false)):
			return true
	return false


func _advance_play(delta: float) -> void:
	# Заминка в миг удара держит только главную дорожку: драка рядом не замирает.
	var held_blow: bool = _impact_hold.tick(delta)
	if not _drawing.is_empty():
		for fig: PersonFigure in _drawing:
			if fig.drawing():
				return
		_drawing.clear()
		if not _showing_events():
			refresh()
	if _knife_pending or walking_in_combat() or not _showing_events():
		return
	var left: float = delta
	while true:
		# Кончилось событие, которого ждали на другой дорожке, — следующее начинается в том же кадре.
		var before: int = _shown_events.size()
		var serial: int = _play_serial
		_advance_aside(left)
		if held_blow or not _advance_main(left):
			return
		if _shown_events.size() == before or serial != _play_serial or not _showing_events():
			return
		left = 0.0


## Главная дорожка. false — показ прервался или кончился, в этом кадре больше ничего.
func _advance_main(delta: float) -> bool:
	var left: float = delta
	while true:
		left = _play_on(motion, left)
		if left < 0.0:
			return true
		if _play_i >= _play.size():
			if _aside_busy():
				return true
			refresh()
			return false
		var e: Dictionary = _play[_play_i]
		if not Order.ready(e, _shown_events):
			return true  # сперва то, без чего это выглядело бы неверно
		_play_i += 1
		match str(e["k"]):
			"say":
				_tell(e)
			"knife":
				_shown_events[e.get("n", -1)] = true
				if _knife_waiting:
					_knife_waiting = false
					_begin_throw()
					if _knife_pending:
						return false
					_finish_throw()
					refresh()
			_:
				_begin_event(motion, e)
	return true


## Драка в стороне: доигрывается начатое, начинается всё, чему уже можно.
func _advance_aside(delta: float) -> void:
	for lane: Motion in _lanes.duplicate():
		if _play_on(lane, delta) >= 0.0:
			_lanes.erase(lane)
	var i: int = 0
	while i < _aside.size() and _lanes.size() < int(Order.num("lanes")):
		var e: Dictionary = _aside[i]
		if not Order.ready(e, _shown_events):
			i += 1
			continue
		_aside.remove_at(i)
		var lane: Motion = Motion.new()
		_lanes.append(lane)
		_begin_event(lane, e)
		if _play_on(lane, 0.0) >= 0.0:
			_lanes.erase(lane)
			i = 0  # невидимое кончается сразу и может открыть дорогу тем, кто раньше


func _begin_event(lane: Motion, e: Dictionary) -> void:
	lane.numbers = [int(e.get("n", -1))]
	lane.says.assign(e.get("says", []))
	if e.k == "step":
		var prev: Dictionary = _last_step.get(e.who, {})
		var following := _next_event(e.who)
		lane.step_in = prev.is_empty() or prev.get("continues", -1) != e.get("n", -2)
		lane.step_out = not _continuous_step(e, following)
		if not lane.step_out:
			e.continues = following.n
		_last_step[e.who] = e
	lane.start_event(self, e)
	if e.k in ["step", "turn"]:
		_update_units()
		_place_lanes()


## Удар, поворот или ожидание чужого события заканчивают цепочку.
func _continuous_step(e: Dictionary, following: Dictionary) -> bool:
	if following.get("k") != "step" or not following.has("n"):
		return false
	for dep: int in following.get("after", []):
		if dep != e.get("n", -1) and not _shown_events.has(dep):
			return false
	return true


## То, что случилось в миг этого удара, а не после него (at_hit): замах, от которого ушёл Ной, достал других (#641).
func _start_at_hit() -> void:
	for list: Array[Dictionary] in [_play, _aside]:
		var i: int = _play_i if is_same(list, _play) else 0
		while i < list.size():
			if not list[i].get("at_hit", false):
				i += 1
				continue
			var e: Dictionary = list[i]
			list.remove_at(i)
			var other: Motion = Motion.new()
			_lanes.append(other)
			_begin_event(other, e)


## Строки боя этого события: на главной дорожке они стоят в очереди сразу за ним.
func _say(lane: Motion) -> void:
	if lane == motion:
		while _play_i < _play.size() and _play[_play_i].k == "say":
			_tell(_play[_play_i])
			_play_i += 1
	for line: Dictionary in lane.says:
		_tell(line)
	lane.says.clear()


## Поворот, которым боец продолжает этот удар. Пусто — следующее его дело не поворот.
func _take_turn(lane: Motion, uid: String) -> Dictionary:
	if lane == motion:
		if _play_i < _play.size() and _play[_play_i].k == "turn" and _play[_play_i].who == uid:
			_play_i += 1
			return _play[_play_i - 1].duplicate()
		return {}
	for i: int in range(_aside.size()):
		var e: Dictionary = _aside[i]
		if e.who == uid or e.get("target", "") == uid:
			if e.k == "turn":
				_aside.remove_at(i)
				lane.says.append_array(e["says"])
				return e.duplicate()
			return {}
	return {}


## Одни и те же метки звука и касания в бою и при последнем ударе на арене.
func advance_contact(lane: Motion, delta: float) -> void:
	lane.elapsed += delta * lane.rush
	_place(lane)
	if lane.event.get("fall_sound", false) and _body_on_ground(lane):
		lane.event.erase("fall_sound")
		if is_instance_valid(lane.attacker) and _knife_audible(lane.event.who):
			Sfx.play_at("body_fall", lane.attacker.global_position)
	if lane.cue >= 0.0 and lane.elapsed >= lane.cue:
		lane.cue = -1.0
		if is_instance_valid(lane.attacker) and lane.attacker.is_visible_in_tree():
			Sfx.play_at("arrow_release" if lane.clip == Motion.SHOT else "blade_swing", lane.attacker.global_position)
	if lane.event.has("from") and not lane.landed and lane.elapsed >= lane.contact - Motion.EVADE_LEAD:
		Motion.react(self, Combat.NOAH, lane.attacker, "miss", lane.rush)
	if lane.contact >= 0.0 and not lane.landed and lane.elapsed >= lane.contact:
		lane.landed = true
		_ink_hit(lane)


## Первый контакт таза или груди. Без физики и при пропуске кадров остаётся конец падения.
func _body_on_ground(lane: Motion) -> bool:
	if lane.elapsed >= lane.duration - 0.00001:
		return true
	var fighter: PersonFigure = Motion.entry(self, lane.event.who).get("figure") as PersonFigure
	if fighter == null or fighter.fall == null:
		return false
	var rag := fighter.fall.space.ragdoll
	if not rag.active or rag.frame == 0:
		return false
	for i: int in [0, 1]:
		if is_equal_approx(rag._point[i].y, rag._floor + rag._radius[i]):
			return true
	return false


## Играет начатое на дорожке. Возвращает остаток времени, когда оно кончилось, и −1, пока идёт.
func _play_on(lane: Motion, delta: float) -> float:
	var left: float = delta
	while not lane.event.is_empty():
		var dt: float = minf(left, (lane.duration - lane.elapsed) / lane.rush)
		if dt > 0. and lane.event.k == "step" and is_instance_valid(lane.attacker):
			_step_speed[lane.attacker] = lane.start.distance_to(lane.finish) / lane.duration
		left -= dt
		var was_landed: bool = lane.landed
		advance_contact(lane, dt)
		if not was_landed and lane.landed:
			_start_at_hit()
			_say(lane)
		# Контрудар может быть направлен вбок без смены тактического
		# направления. Если цель падает, разворачиваемся одновременно
		# с падением, пока жертва остаётся в кадре.
		var uid: String = lane.event.who
		# В show_from нет Ноя. После бокового ответа ему тоже нужно
		# переставить стопы до возврата к тактическому направлению тела.
		var return_dir: int = int(_show_dir.get(uid, -1))
		if uid == Combat.NOAH and WorldState.combat.get("noah", false) and not facing_locked:
			return_dir = WorldState.noah_heading
		if lane.event.k in ["hit", "grab"] and lane.elapsed >= lane.attack_time-.00001 \
				and return_dir >= 0 and is_instance_valid(lane.attacker):
			var turn: Dictionary = _take_turn(lane, uid)
			var next_turn: bool = not turn.is_empty()
			if next_turn:
				lane.numbers.append(int(turn.get("n", -1)))
			else:
				turn = {"k":"turn", "who":uid, "dir":return_dir, "near":lane.event.get("near", false), "slow":lane.event.get("slow", false)}
			var d: Vector2i = WorldState.DIRS[turn.dir]
			if next_turn or absf(angle_difference(lane.goal, atan2(d.x,d.y))) > .10:
				var target: String = lane.event.target
				var remaining := lane.duration - lane.attack_time
				left += maxf(0., lane.elapsed - lane.attack_time) / lane.rush
				lane.stop()
				turn.target = target
				lane.begin(self, turn)
				lane.duration = maxf(lane.duration, remaining)
				continue
		if lane.elapsed < lane.duration - 0.00001:
			return -1.0
		if lane.finish_turn(self):
			continue
		lane.stop()
		_finish_event(lane)
		_update_units()
		_place_lanes()
	_finish_event(lane)
	return left


func _finish_event(lane: Motion) -> void:
	for n: int in lane.numbers:
		_shown_events[n] = true
	lane.numbers.clear()
	for line: Dictionary in lane.says:
		_tell(line)
	lane.says.clear()


const EdgeTrace = preload("res://trace/trail.gd")
const Strike = preload("res://impact/strike.gd")
const Patina = preload("res://impact/patina.gd")
var _edge_trace: EdgeTrace


func trace_attack() -> void:
	if not InkFx.can_show():
		return
	if _edge_trace == null:
		_edge_trace = EdgeTrace.new()
		add_child(_edge_trace)
	_edge_trace.begin(motion)


## Точки берём у показанных моделей. Ноя нет в Combat.show_from.
func _ink_hit(lane: Motion) -> void:
	var e: Dictionary = lane.event
	var fx: String = str(e.get("fx", ""))
	var who: String = str(e["who"])
	var target: String = str(e.get("target", ""))
	var victim: Node3D = Motion.entry(self, target).get("node")
	var source: Node3D = Motion.entry(self, who).get("node")
	if fx == "" or victim == null or not victim.is_visible_in_tree():
		return
	if fx == "push":  # не рана: отшатнулся, и глухой удар, если было обо что
		Motion.react(self, target, source, fx, lane.rush)
		if str(e.get("kind", "")) != CombatPush.MOVED:
			Sfx.play_at("body_fall", victim.global_position)
		return
	var b: Vector3 = Motion.anchor(self, target)
	var seen: bool = source != null and source.is_visible_in_tree()
	var a: Vector3 = Motion.anchor(self, who) if seen else b
	var dir: Vector3 = b - a
	var killed: bool = bool(e.get("killed", false))
	if fx == "armor":
		Sfx.play_at("blade_contact", b)
	elif target == Combat.NOAH and fx in ["blood", "blunt"]:
		Sfx.play("hurt_pulse")
	if lane.guarded and is_instance_valid(lane.hand) and lane.hand.aiming:
		b = lane.hand.aim_world
	contact_shown.emit(who, target, fx, b)
	var seconds_to_land := 0.0
	if killed:
		var seconds: float = Motion.fall(Motion.entry(self, target), target)
		seconds_to_land = seconds
		lane.duration = maxf(lane.duration, lane.elapsed + seconds * lane.rush)
	else:
		Motion.react(self, target, source if seen else null, fx, lane.rush)
	if not InkFx.can_show():
		return
	var key: String = "%s>%s:%d:%d" % [who, target, WorldState.step, _play_i if lane == motion else 1000 + int(e.get("n", 0))]
	if seen and lane.clip == Motion.SHOT:
		InkFx.fly(self, "arrow_streak", b - dir.normalized() * 0.36, dir, key + ":arrow")
	var material := Strike.material_for(fx, lane.hit_weapon)
	if lane == motion and seen and lane.landed and not held:
		var rest := Hold.duration(lane.hit_weapon, material)
		if rest > 0. and lane.duration - lane.elapsed > rest:
			_impact_hold.arm(rest, Motion.player(Motion.entry(self,who)), Motion.player(Motion.entry(self,target)))
			seconds_to_land += rest
	if material in ["armor", "blood", "wound"]:
		var hit: Dictionary
		if seen and is_instance_valid(_edge_trace) and is_same(_edge_trace.current, lane.event) and is_instance_valid(_edge_trace.weapon):
			hit = Strike.locate(victim, material, a, b, _edge_trace.points, _edge_trace.weapon.global_position)
		else:
			hit = Strike.locate(victim, material, a, b)
		if lane.guarded and is_instance_valid(lane.hand) and lane.hand.aiming:
			var point := lane.hand.aim_world
			var board := Strike.Shield.line(victim, a, point + a.direction_to(point) * .075)
			if not board.is_empty():
				hit.point = board.point
				hit.surface = board.surface
		if seen:
			Patina.strike(lane.hand, victim, lane.hit_weapon, hit, key)
		Strike.show(self, hit, key, lane.hit_weapon)
		if seen and lane == motion and _foresight != null and not held:
			_foresight.impact(lane, hit.point, hit.surface in ["steel", "rim"])
		if fx != "armor":
			b = hit.point + dir.normalized() * .14
	elif material == "blunt":
		Strike.Notch.play(self, "blunt", b, dir)
		InkFx.fly(self, "blunt_hit", b, dir, key)
		if seen and lane == motion and _foresight != null and not held:
			_foresight.impact(lane, b, false)
	if fx in ["blood", "blunt"]:
		wound_at(target, b, dir, lane.hit_weapon if not lane.hit_weapon.is_empty() else fx)
	if killed:
		if material in ["blood", "wound"] and wash != null:
			var downed_figure := Motion.entry(self, target).get("figure") as PersonFigure
			if downed_figure != null:
				wash.after_fall(victim, downed_figure.skeleton, key, seconds_to_land)
		_dust_at_landing(victim, target, dir, key, seconds_to_land)


func _dust_at_landing(actor: Node3D, target: String, dir: Vector3, key: String, seconds: float) -> void:
	if seconds > 0.:
		await get_tree().create_timer(seconds * .84, false).timeout
	if not is_inside_tree() or held or not is_instance_valid(actor) or not actor.is_visible_in_tree(): return
	if Motion.entry(self, target).get("node") != actor: return
	var chest := Motion.anchor(self,target)
	var leg := Motion.anchor(self,target,true)
	var spread := chest - leg
	spread.y = 0.
	var at := Vector3(chest.x,.16,chest.z)
	InkFx.fly(self, "dust_fall", at, dir, key + ":fall")
	if spread.length_squared() > .15:
		InkFx.fly(self, "dust_fall", at-spread*.79, dir, key + ":leg", true)


## Удары и стрелы оставляют отдельные раны. У метательного ножа источник
## уже стоит точно в месте входа стали, повторно создавать его не нужно.
func wound_at(uid: String, at: Vector3, direction: Vector3, weapon: String = "knife") -> void:
	var data: Dictionary = Motion.entry(self, uid)
	var actor: Node3D = data.get("node")
	if actor == null:
		return
	var model: Node3D = actor.get_node_or_null("Model")
	if model != null and model.has_meta(&"field_material"):
		preload("res://sable/needle.gd").stitch(weakref(model), at, weapon, uid + str(at))
	var sk: Skeleton3D = null
	var fighter: Variant = data.get("figure")
	if fighter is NoahFigure:
		sk = fighter._noah_skeleton
	elif fighter is PersonFigure:
		sk = fighter.skeleton
	var socket: Node3D = actor
	if sk != null and sk.find_bone("Chest") >= 0:
		var anchor: BoneAttachment3D = BoneAttachment3D.new()
		sk.add_child(anchor)
		anchor.bone_idx = sk.find_bone("Chest")
		anchor.transform = sk.get_bone_global_pose(anchor.bone_idx)
		socket = anchor
	var trail: EmbeddedKnife.Trail = EmbeddedKnife.Trail.new()
	trail.bind(actor, socket, at - direction.normalized() * 0.14, weapon)


func _tell(e: Dictionary) -> void:
	reporting_knife = e.get("knife_result", false)
	said.emit(str(e["text"]), str(e.get("who", "")), str(e.get("word", "")))
	reporting_knife = false


## 1–2 слова над бойцом (или над Ноем) в момент события боя: всплывают и гаснут (только показ).
func float_word(who: String, word: String) -> void:
	var node: Node3D = noah if who == Combat.NOAH else (_units[who]["node"] as Node3D if _units.has(who) else null)
	if node == null:
		node = _people.get(who, {}).get("node")
	if node == null or not node.visible or word == "" or not is_inside_tree():
		return
	if UiSigns.EVENTS.has(word):
		_float_sign(node, word)
		return
	var l: Label3D = Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 34
	l.pixel_size = 0.009
	l.outline_size = 10
	l.outline_modulate = Color(0.05, 0.04, 0.03)
	l.modulate = Color(0.95, 0.45, 0.4) if who == Combat.NOAH else Color(0.95, 0.92, 0.85)
	if who == Combat.NOAH and word.begins_with("+"):
		l.modulate = Color("ffe1a1")
	l.text = word
	add_child(l)
	_figure_labels.track(l)
	l.global_position = node.global_position + Vector3(0, WORD_HEIGHT, 0)
	var tw: Tween = create_tween()
	tw.tween_property(l, "global_position:y", l.global_position.y + 0.6, WORD_SECONDS)
	tw.parallel().tween_property(l, "modulate:a", 0.0, WORD_SECONDS).set_delay(WORD_SECONDS * 0.5)
	tw.tween_callback(l.queue_free)


## Рана, смерть, броня — знаком над бойцом (#548): всплыл и погас, как слово.
func _float_sign(node: Node3D, word: String) -> void:
	var event: Array = UiSigns.EVENTS[word]
	var s: Sprite3D = Sprite3D.new()
	s.texture = UiSigns.tex(event[0])
	s.modulate = event[1]
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.no_depth_test = true
	s.shaded = false
	s.pixel_size = 0.52 / UiSigns.SIDE
	add_child(s)
	s.global_position = node.global_position + Vector3(0, WORD_HEIGHT, 0)
	var tw: Tween = create_tween()
	tw.tween_property(s, "global_position:y", s.global_position.y + 0.6, WORD_SECONDS)
	tw.parallel().tween_property(s, "modulate:a", 0.0, WORD_SECONDS).set_delay(WORD_SECONDS * 0.5)
	tw.tween_callback(s.queue_free)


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


func _add_loose(cell: Vector2i, color: Color, item: String, index: int = 0) -> MeshInstance3D:
	if item == Combat.KNIFE_ITEM and figure._held_knife != null:
		var knife: GroundKnife = GroundKnife.new()
		knife.place(figure._held_knife.main, figure._held_knife.item_scale, (cell_center(cell) if color == COLOR_ITEM else CombatGrid.center(cell)), index)
		knife.set_meta("item", item)
		_light_item(knife)
		_loose.add_child(knife)
		if cell == _drop_cell:
			knife.fall(_drop_pose, _ricochet)
			_drop_cell = Vector2i(-1, -1)
		return knife
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.25, 0.12, 0.25)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = _item_material if color == COLOR_ITEM else _mat(color)
	mi.position = (cell_center(cell) if color == COLOR_ITEM else CombatGrid.center(cell)) + Vector3(0, 0.06, 0)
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


## Сразу снимаем наведение и подписи. На экране на короткое время остаётся только модель.
func _show_fighter(data: Dictionary, shown: bool, fade_out: bool) -> void:
	var node: Node3D = data.node
	var fade: Tween = data.get("sight_fade")
	if fade != null:
		if not shown and fade_out:
			return
		fade.kill()
		_finish_sight_fade(data)
	if shown or not node.visible or not fade_out:
		node.visible = shown
		return
	var parts: Dictionary = {}
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.has_meta("forest_reveal"):
			var reveal: Tween = mesh.get_meta("forest_reveal")
			reveal.kill()
			mesh.remove_meta("forest_reveal")
			mesh.transparency = 0.0
		if mesh.is_visible_in_tree() and mesh.layers != 0:
			parts[mesh] = mesh.transparency
	if parts.is_empty():
		node.hide()
		return
	_pickable.erase(data.body)
	if _pointed == data.body:
		_pointed = null
		_pointer_hit = null
	fade = node.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	data.sight_fade = fade
	data.fade_parts = parts
	for mesh: MeshInstance3D in parts:
		fade.tween_property(mesh, "transparency", 1.0, 0.3).set_ease(Tween.EASE_IN_OUT)
	fade.chain().tween_callback(_finish_sight_fade.bind(data))


func _finish_sight_fade(data: Dictionary) -> void:
	data.node.hide()
	for mesh: Variant in data.fade_parts:
		if is_instance_valid(mesh):
			mesh.transparency = data.fade_parts[mesh]
	data.erase("fade_parts")
	data.erase("sight_fade")
	_pickable.append(data.body)


## Слепок прошлой жизни. Не входит в _units, _pickable и forest_figures.
func _update_bush_echoes() -> void:
	var battle := WorldState.quiet_combat if WorldState.combat.is_empty() else WorldState.combat
	var echoes := {} if is_playing() else CombatMemory.remembered_bushes(battle)
	for key: String in _bush_echoes.keys():
		var old: Node3D = _bush_echoes[key]
		if not echoes.has(key) or old.get_meta("memory") != echoes[key]:
			old.hide()
			old.queue_free()
			_bush_echoes.erase(key)
	for key: String in echoes:
		if _bush_echoes.has(key):
			continue
		var m: Dictionary = echoes[key]
		var echo := Node3D.new()
		add_child(echo)
		_bush_echoes[key] = echo
		echo.set_meta("memory",m.duplicate())
		echo.position = CombatGrid.center(Vector2i(m.x,m.y), battle)
		var dir: Vector2i = WorldState.DIRS[m.dir]
		echo.rotation.y = atan2(float(dir.x),float(dir.y))
		var ghost := PersonFigure.new()
		var model_key := PersonFigure.unit_model(m,PersonFigure.unit_definition(m.battle,m.uid))
		if ghost.build_model(echo,model_key):
			ghost._anim.advance(0.)
			ghost._anim.pause()
			var ink := ShaderMaterial.new()
			ink.shader = preload("res://shaders/bush_memory.gdshader")
			ink.render_priority = 6
			for mesh: MeshInstance3D in echo.find_children("*","MeshInstance3D",true,false):
				mesh.material_override = ink
				mesh.material_overlay = null
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ghost.model.process_mode = Node.PROCESS_MODE_DISABLED
		var tag := Label3D.new()
		tag.text = "Память"
		tag.font_size = 30
		tag.pixel_size = .004
		tag.modulate = Color("efce91")
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y = 1.94
		echo.add_child(tag)


## Что боец делает дальше в этом показе.
func _next_event(uid: String) -> Dictionary:
	var best: Dictionary = {}
	for queue: Array in [_play.slice(_play_i), _aside]:
		for e: Dictionary in queue:
			if e.k != "say" and str(e.who) == uid:
				if best.is_empty() or int(e.get("n", -1)) < int(best.get("n", -1)):
					best = e
				break
	return best


## Уже замеченный боец на один шаг огибает край конуса и сразу входит в ближний бой.
## Проверяем очередь и во время шага, и при его завершении, до запуска следующего.
func _keeps_melee_contact(uid: String, at: Vector2i, battle: Dictionary) -> bool:
	if battle.is_empty() or not _last_step.has(uid):
		return false
	var current: Dictionary = _last_step[uid]
	var following: Dictionary = _next_event(uid)
	if following.is_empty() or current.k != "step" or current.who != uid or current.cell != at \
			or following.k != "step" or following.who != uid:
		return false
	var origin := CombatGrid.noah(battle)
	var offset := at-origin
	var facing: Vector2i = WorldState.DIRS[WorldState.noah_dir]
	if Rules.dist(origin,at) != 2 or offset.x*facing.x + offset.y*facing.y <= 0:
		return false
	return Rules.dist(origin,following.cell) == 1 and Combat.noah_sees_cell(battle,following.cell) \
			and CombatGrid.cells(Perception.noah_view_range(CombatGrid.world(at, battle)), battle) >= 2 and CombatGrid.clear(battle, origin, at) \
			and not Combat.smoke_between(battle,origin,at)


func _update_units() -> void:
	_update_bush_echoes()
	if not is_playing():
		# Пока идёт следующая атака, упавшие остаются видимыми в _units.
		# Снимаем отметки только при передаче фигур в FallenView.
		_falling.clear()
		fallen.sync(self)
	# Затихший бой рисуется в мире, как люди: враги на своих клетках (раздел 15, «Бой затихает»).
	var quiet: bool = WorldState.combat.is_empty() and not WorldState.quiet_combat.is_empty()
	var units: Dictionary = WorldState.combat["units"] if not WorldState.combat.is_empty() \
			else (WorldState.quiet_combat["units"] if quiet else {})
	if units.is_empty() and is_playing() and not _show_pos.is_empty():
		return  # бой уже закрыт, но последний удар ещё виден
	if ghosts == null:
		ghosts = UnseenGhosts.new()
		add_child(ghosts)
	ghosts.begin("" if quiet or units.is_empty() else str(WorldState.combat.get("id", "")))
	for uid: Variant in _units.keys():
		if not units.has(uid):
			_pickable.erase(_units[uid]["body"])
			(_units[uid]["node"] as Node3D).queue_free()
			_units.erase(uid)
	for uid: Variant in units:
		var u: Dictionary = units[uid]
		# Люди лагеря в бою рисуются своими фигурами: их клетку бой пишет и в мир.
		if str(u.get("npc", "")) != "" and not quiet:
			var person: Dictionary = _people.get(str(u["npc"]), {})
			if not person.is_empty():
				var look: PersonFigure = person.get("figure")
				_show_ghost(str(uid), u, look, (person["node"] as Node3D).visible,
						_show_pos.get(uid, Vector2i(int(u["x"]), int(u["y"]))) if is_playing() else Vector2i(int(u["x"]), int(u["y"])), int(u["dir"]))
		if str(u.get("npc", "")) != "" or (u.out == "dead" and not _units.has(uid) and not _falling.has(uid) and not _knife_waiting):
			continue
		if not _units.has(uid):
			var root: Node3D = Node3D.new()
			root.hide()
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
			if fig.build_model(root, key, _units.size(), InkFx.can_show()):
				dress_actor(fig, key, str(uid))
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
		if is_playing() and _show_pos.has(uid):
			at = _show_pos[uid]
			dir = int(_show_dir[uid])
		var battle: Dictionary = WorldState.quiet_combat if quiet else WorldState.combat
		node.position = CombatGrid.center(at, battle)
		var f: Vector2i = WorldState.DIRS[dir]
		node.look_at(node.position + Vector3(float(f.x), 0.0, float(f.y)), Vector3.UP, true)
		var shown: bool
		if is_playing() or quiet:
			var before_hit: bool = _knife_waiting and uid == _knife_event["target"]
			var in_view := Combat.noah_sees_cell(battle, at)
			if not in_view and not quiet and node.visible and not _units[uid].has("sight_fade"):
				in_view = _keeps_melee_contact(str(uid),at,battle)
			shown = (before_hit or _falling.has(uid) or str(u["out"]) == "") and in_view \
					and not Perception.bush_hides(WorldState.noah_cell(), CombatGrid.world(at, battle), false)
		elif DeathMark.pending():
			# До hold() сохраняем видимость последнего удара. Для логики Ной уже выбыл,
			# поэтому Combat.noah_sees здесь скрыл бы даже видимых нападавших.
			shown = node.visible and str(u["out"]) == ""
		else:
			shown = str(u["out"]) == "" and Combat.noah_sees(str(uid))
		var fade_out := not shown and node.visible and str(u["out"]) == "" and not CombatGrid.visible(battle, at) \
				and CombatGrid.clear(battle, CombatGrid.noah(battle), at)
		_show_fighter(_units[uid], shown, fade_out)
		if not quiet:
			_show_ghost(str(uid), u, _units[uid]["figure"], shown, at, dir)
		# Усталость — наклоном фигуры; сбитый с ног — почти лёжа. Чисел нет; слово — при наведении.
		var t: int = maxi(0, Combat.tier(str(uid)))
		var tilt: float = DOWN_TILT if int(u["down"]) > 0 and not quiet else TIRED_TILT[t]
		var body: MeshInstance3D = _units[uid]["body"]
		body.rotation = Vector3(-tilt, 0.0, 0.0)
		body.position = Vector3(0, 0.65 - 0.3 * tilt / DOWN_TILT, 0)
		var fig: PersonFigure = _units[uid]["figure"]
		if fig != null:
			Wear.sync(fig.model, int(u.get("wounds", 0)), int(u.get("down", 0)) > 0)
			fig.model.rotation = Vector3(-tilt, 0.0, 0.0)
	_draw_at_entry()
	_update_unit_labels()


## Выбывший силуэта не оставляет: убитый лежит телом, сбежавшего уже нет.
func _show_ghost(uid: String, u: Dictionary, look: PersonFigure, shown: bool, at: Vector2i, dir: int) -> void:
	if str(u["out"]) != "" or DeathMark.pending():
		ghosts.forget(uid)
		return
	ghosts.track(uid, "" if look == null else look._key, shown, CombatGrid.center(at, WorldState.combat), dir)


## Вступление общее для видимых участников, перед первой командой.
## Не задерживаем засады, скрытых противников и воспроизведение старых ходов.
func _draw_at_entry() -> void:
	var battle := str(WorldState.combat.get("id", ""))
	if battle == _entry_battle:
		return
	_entry_battle = battle
	_drawing.clear()
	if battle.is_empty() or _knife_pending or _knife_waiting or Replay.skipping_path() or RunState.simulating or RunState.building:
		return
	for uid: String in WorldState.combat.units:
		var unit: Dictionary = WorldState.combat.units[uid]
		if unit.get("out", "") != "" or int(unit.get("down", 0)) > 0:
			continue
		var data := Motion.entry(self, uid)
		var fig: PersonFigure = data.get("figure") as PersonFigure
		if fig != null and data.node.is_visible_in_tree() and fig.draw_weapon():
			_drawing.append(fig)


## Имена и слова над фигурами. В бою — только по Alt: кто это, видно по фигуре и портрету (#548).
func _wordy() -> bool:
	return WorldState.combat.is_empty() or inspect_all or Hud.debug


## Наведение меняется и между ходами, когда геометрия бойцов остаётся прежней.
func _update_unit_labels() -> void:
	var combat: Dictionary = WorldState.combat if not WorldState.combat.is_empty() else WorldState.quiet_combat
	var units: Dictionary = combat.get("units", {})
	for uid: String in _units:
		var p: Dictionary = _units[uid]
		var label: Label3D = p["label"]
		if not units.has(uid) or p.has("sight_fade") or not (p["node"] as Node3D).visible:
			label.text = ""
			(p["intent"] as Label3D).text = ""
			continue
		var u: Dictionary = units[uid]
		var hovered: bool = _pointed == p["body"]
		var wounds: String = "%d/%d" % [int(u["wounds"]), int(u["wounds_max"])]
		if hovered and not _wordy():
			label.text = ""  # раны и чем ударить — знаками над целью (ActionPreview, #548)
		elif hovered or Hud.debug:
			var title: String = str(u["name"])
			label.text = (title + "\n" if not title.is_empty() else "") + "раны " + wounds
			var tier: String = Combat.tier_word(uid)
			if tier != "":
				label.text += "\n" + tier
		else:
			label.text = wounds if int(u["wounds"]) > 0 else ""
		_style_intent(p, uid, hovered)


var noise_color := Color(0.95, 0.95, 1.0, 0.6)
var noise_inner_radius := 0.92


## Волна звука: кольцо расходится до радиуса и гаснет. Только интерфейс.
func show_noise(cell: Vector2i, radius: int) -> void:
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = noise_inner_radius
	torus.outer_radius = 1.0
	ring.mesh = torus
	var m: StandardMaterial3D = _mat(noise_color, true)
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
	_ground_grid = MeshInstance3D.new()
	_ground_grid.mesh = lines
	_ground_grid.material_override = _mat(COLOR_GRID, true)
	_ground_grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_grid.visible = WorldState.combat.is_empty()
	add_child(_ground_grid)


const Stone = preload("res://scenes/ravine_stone.gd")
var _rocks: Dictionary[MeshInstance3D, Array] = {}


func _set_ground_grid(show_grid: bool) -> void:
	if _ground_grid.visible == show_grid:
		return
	_ground_grid.visible = show_grid
	for body: MeshInstance3D in _rocks:
		body.mesh = _rocks[body][0 if show_grid else 1]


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
				trunk.bottom_radius = NoahFigure.FallSpace.TREE_RADIUS
				trunk.height = 3.0
				_add_mesh(trunk, COLOR_TREE, center + Vector3(0, 1.5, 0))
			"cauldron":
				var pot: CylinderMesh = CylinderMesh.new()
				pot.top_radius = NoahFigure.FallSpace.POT_RADIUS
				pot.bottom_radius = 0.35
				pot.height = 0.7
				_add_mesh(pot, COLOR_CAULDRON, center + Vector3(0, 0.35, 0))
			_:
				var other: BoxMesh = BoxMesh.new()
				other.size = Vector3(w - 0.1, 1.0, h - 0.1)
				var body: MeshInstance3D = _add_mesh(other, COLOR_TENT, center + Vector3(0, 0.5, 0))
				if str(prop["kind"]) == "rock":
					var stone: ArrayMesh = Stone.build(Vector2i(int(x), int(y)), w, h)
					_rocks[body] = [other, stone]
					if not _ground_grid.visible:
						body.mesh = stone


func hovered_death() -> String:
	return str(_death_lines.get(CombatGrid.world(hover_cell), ""))


## След смерти (#386): на клетке прошлой смерти — тень Ноя в позе падения (DeathTrace), вблизи бледнеет;
## встал на клетку — «миг смерти». Видно только игроку; при наведении — строка из журнала.
const LifeMemory = preload("res://scenes/life_memory.gd")
var memory: LifeMemory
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
	var model: Node3D = noah.get_node_or_null("Model")
	if InkFx.can_show() and model != null and PrintPool.Print.hero(model):
		Wear.dress(model, "noah", 0)
		Plate.enable(model, "noah", _plate_light)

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
	var pos: Vector3
	if walking_in_combat() and _walk.back() != CombatGrid.noah():
		_walk.clear()
	if walking_in_combat():
		_target.visible = false
		pos = _walk_frame(delta)
		if not walking_in_combat():
			refresh()
	elif not WorldState.path.is_empty():
		var walk: Dictionary = _lerp_cell(WorldState.noah_cell(), WorldState.path,
				WorldState.move_started_step, WorldState.next_cell_step)
		pos = walk.pos
		var dir: Vector3 = walk.dir
		if dir.length_squared() > 0.0001 and not facing_locked:
			if delta < 0.:
				_facing = dir.normalized()
			else:
				face_angle(rotate_toward(body_angle(), atan2(dir.z, dir.x), 12. * delta))
		_target.visible = true
		_target.position = Footing.at(WorldState.path.back()) + Vector3(0, 0.02, 0)
	else:
		pos = Footing.at(WorldState.noah_cell()) if Grid.painted_camp and WorldState.combat.is_empty() else CombatGrid.center(CombatGrid.noah())
		_target.visible = false
		_turn_body(delta)
	noah.position = _dodge_place(pos)
	noah.look_at(noah.position + _facing, Vector3.UP, true)
	Wear.sync(noah.get_node_or_null("Model"), WorldState.noah_wounds,
			int(WorldState.combat.get("noah_down", 0)) > 0, not WorldState.noah_heals.is_empty())
	_run_dust()


## Уворот (#641): бой уже поставил Ноя на новую клетку, а на экране он стоит на прежней, пока замах не
## дойдёт почти до него. Удар, от которого он уходит, помнит эту клетку: from. Пусто — не уворачивается.
func _dodge_event() -> Dictionary:
	if not is_playing():
		return {}
	var now: Dictionary = motion.event.get("next", motion.event)
	if now.has("from"):
		return now
	for i: int in range(_play_i, _play.size()):
		if _play[i].has("from"):
			return _play[i]
	return {}


## Куда Ной уходит (мировой вектор); ноль — не уворачивается.
func dodging() -> Vector3:
	var e: Dictionary = _dodge_event()
	return Vector3.ZERO if e.is_empty() else CombatGrid.center(CombatGrid.noah()) - CombatGrid.center(e["from"], Combat.show_grid)


func _dodge_place(to: Vector3) -> Vector3:
	var e: Dictionary = _dodge_event()
	if e.is_empty():
		return to
	var from: Vector3 = CombatGrid.center(e["from"], Combat.show_grid)
	if not motion.event.has("from") or motion.contact < 0.0:
		return from
	var start: float = motion.contact - Motion.EVADE_LEAD
	return from.lerp(to, smoothstep(start, start + Motion.EVADE_LEAD * 1.6, motion.elapsed))


## Следы шага Ноя тушью (#179, шаги 3–4; только показ): на каждую клетку, с которой он сошёл, — пыль на бегу
## (вне боя), всплеск по воде (на любом шаге), капли крови, если ранен (через клетку). Вариант — от шага и
## клетки, без случайности.
var _dust_cell: Vector2i = Vector2i(-1, -1)


func _run_dust() -> void:
	var cell: Vector2i = Vector2i(floori(noah.position.x), floori(noah.position.z)) if walking_in_combat() else WorldState.noah_cell()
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
				if wash != null: continue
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


## Вне боя тело следует за взглядом (#367). В бою Ной поворачивается по noah_heading.
## Пока он не участвует, сохраняем позу. У прицела и броска свой поворот.
func _turn_body(delta: float) -> void:
	if figure != null and figure.rehearsing():
		face_angle(rotate_toward(body_angle(), _rehearsal_yaw, BODY_TURN * maxf(0.0, delta)))
		return
	if _knife_pending:
		# Плавный поворот в замахе. К выпуску кисть и траектория уже направлены на цель.
		var knife: NoahFigure.HandGear = figure._held_knife
		var progress: float = smoothstep(0.0, knife.release_time * 0.85, knife.player.current_animation_position)
		face_angle(lerp_angle(_throw_from, _throw_toward, progress))
		return
	if facing_locked or Body.asleep() or WorldState.noah_frozen():
		return
	if not WorldState.combat.is_empty() and not WorldState.combat.get("noah", false):
		return
	var d: Vector2i = WorldState.DIRS[WorldState.noah_dir if WorldState.combat.is_empty() else WorldState.noah_heading]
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
## его не читает, пока его не пересоберут.
var held: bool = false
var waking: bool = false
## За сколько секунд тает тьма вне конуса: умирает Ной — конуса нет (решение автора 24.12.2026).
const CONE_OUT: float = 0.3
## Последний взгляд — на лицо убийцы.
var gaze: DeathGaze = DeathGaze.new()
var last_sight: LastSight = LastSight.new()


## Застыть на последнем миге: дальше вид не читает мир (его пересоберут после показа).
func hold(first_person: bool = true) -> void:
	if held:
		return
	_stealth.let_go(CONE_OUT)
	if _foresight != null:
		_foresight.clear()
	held = true
	_target.visible = false
	var eye: Node3D = figure.noah_eye_anchor() if figure != null else null
	if eye != null and eye.is_inside_tree():
		gaze.pick(Head.last_death(), _people, _units, eye.global_position, -eye.global_basis.z)
		if first_person:
			_stage_last_sight()
	if not first_person:
		figure_labels().hide_for_fall()
		for group: Dictionary in [_units, _people]:
			for actor: Dictionary in group.values():
				for key: String in ["intent", "label"]:
					if is_instance_valid(actor.get(key)):
						actor[key].hide()


## Куда удар отбросил Ноя: от того, кто ударил, или от клетки удара. Издалека и без удара — ноль.
func blow_way() -> Vector3:
	var death: Dictionary = Head.last_death()
	var hit: Array = death.get("hit", []) if held else []
	if hit.size() < 2 or not LastSight.BLOOD.has(str(death.get("way", ""))):
		return Vector3.ZERO
	var way: Vector3 = Vector3(float(death.get("x", hit[0])) - float(hit[0]), 0.0, float(death.get("y", hit[1])) - float(hit[1]))
	return way.normalized()


## Последний взгляд Ноя: туман, тени вместо людей, удар убийцы (LastSight).
func _stage_last_sight() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var killer: Dictionary = {}
	var others: Array = []
	for all: Dictionary in [_units, _people]:
		for code: Variant in all:
			others.append(all[code]["node"])
			if gaze.is_on(all[code]["node"] as Node3D):
				killer = all[code]
	last_sight.begin(self, noah.global_position, killer, others, str(Head.last_death().get("way", "")))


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
	var eye: Node3D = figure.noah_eye_anchor()
	if held and eye != null and eye.is_inside_tree() and figure._noah_dying:
		var t: float = figure.fall_time()
		if gaze.active():
			gaze.aim(eye, t, Settings.calm_flashback)
		figure.look_at_own_body(eye, gaze.killer_face(), Settings.calm_flashback, last_sight.blood(t, gaze.hit))
		if not Settings.calm_flashback:
			LastSight.jolt(eye, figure.ground_time(), noah.global_position.y)
		last_sight.update(t, Settings.calm_flashback, eye.global_position, gaze.hit, figure.ground_time())
	return eye


## Тело легло: под раной растекается кровь — только от клинка и стрелы (решение автора 25.12.2026, #626).
## Возвращает лужу; её нет — null.
func pool_under_noah() -> Wash.Mark:
	var at: Vector3 = figure.wound()
	if wash == null or not held or not at.is_finite() or not LastSight.POOLS.has(str(Head.last_death().get("way", ""))):
		return null
	return wash.bleed(at + pool_shift(get_viewport().get_camera_3d()), Head.deaths.size())


## Лужа сдвинута к зрителю: её дальний край, видный между рукой и бедром, читался отдельным пятном на теле.
static func pool_shift(cam: Camera3D) -> Vector3:
	return Vector3.ZERO if cam == null else (cam.global_basis.z * Vector3(1.0, 0.0, 1.0)).normalized() * POOL_FRONT


## Смерть Ноя назад или вперёд — только показ (NoahFigure.play_noah_death).
func play_noah_death(back: bool, speed: float = 1.0, from: float = 0.0) -> float:
	gaze.hit = DeathGaze.HIT * speed
	return figure.play_noah_death(back, speed, from, true, blow_way())


## Длина анимации смерти (с) — для показа смерти; 0 — модели нет.
func noah_death_length(back: bool) -> float:
	return figure.noah_death_length(back)


# --- люди -----------------------------------------------------------------

## Мир проверяет клетку при завершении шага. При показе проверяем раньше,
## чтобы фигура не входила в стоящего человека и не отскакивала при отказе.
static func _walk_fraction(to: Vector2i, started: int, next_step: int) -> float:
	if next_step <= started or started > WorldState.step or Occupancy.holder(to) != "":
		return 0.
	# WorldState.step — номер шага, который ещё не сделан: переход, начатый в шаге s, видно, когда он
	# уже s + 1. Поэтому показ — на шаг позади. Без этого фигура доходила до клетки раньше мира,
	# стояла в ней один шаг и прыжком догоняла следующий переход.
	var now := float(WorldState.step - 1) + Clock.fraction
	return clampf((now - float(started)) / float(next_step - started), 0., 1.)


## Позиция фигурки между клетками: from -> path[0] по доле пройденного перехода.
static func _lerp_cell(from: Vector2i, path: Array, started: int, next_step: int) -> Dictionary:
	if path.is_empty():
		return {"pos": Footing.at(from), "dir": Vector3.ZERO}
	# У Ноя путь из Vector2i, у жителей — пары координат в сохранении.
	var cell := Vector2i(int(path[0][0]), int(path[0][1]))
	return Footing.between(from, cell, _walk_fraction(cell, started, next_step))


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
		var outfit: String = str(PersonFigure.table().get(code, ""))
		if fig.build_model(root, outfit, i, InkFx.can_show(), str(code)):
			dress_actor(fig, outfit, str(code))
			fig.show_gear(false)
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
		if fig != null:
			var pose: WatchPose = WatchPose.new()
			pose.active = false
			fig.skeleton.add_child(pose)
			_people[code]["watch_pose"] = pose


## Модели людей: стойка, шаг или бег по движению фигурки; убитый лежит (#286).
func _animate_people(delta: float) -> void:
	var peaceful := WorldState.combat.is_empty() and not is_playing()
	for code: String in _people:
		var fig: PersonFigure = _people[code]["figure"]
		if fig != null and WorldState.npcs.has(code):
			var dead: bool = str(WorldState.npcs[code]["out"]) == "dead"
			fig.rest_out_of_sight(peaceful and not dead)
			if dead and is_playing() and not _people[code].node.has_meta("fallen"):
				continue  # смертельный удар ещё показывается
			fig.animate(delta, dead, _people[code].get("fighting", false), _step_speed.get(_people[code].node, 0.))


## Имя относится к фигуре под мышью. Клетка под курсором может принадлежать соседу.
func _update_people(delta: float = 0.0) -> void:
	_observer_cell = WorldState.noah_cell()
	_observer_dir = CampSight.key()
	var participants := {}
	for unit: Dictionary in WorldState.combat.get("units", {}).values():
		participants[unit.get("npc", "")] = unit
	for code: Variant in _people:
		var p: Dictionary = _people[code]
		if not WorldState.npcs.has(code):
			_show_fighter(p, false, false)
			(p["label"] as Label3D).text = ""
			continue
		var npc: Dictionary = WorldState.npcs[code]
		var r: Dictionary = _lerp_cell(Vector2i(int(npc["x"]), int(npc["y"])), npc["path"],
				int(npc["move_started_step"]), int(npc["next_cell_step"]))
		var node: Node3D = p["node"]
		var shown := CampSight.person(str(code))
		# При уходе за радиус оставляем на 0,3 с только последнюю видимую
		# позу. Новые координаты, имя и действия скрытого человека не выдаём.
		var fade: bool = not shown and node.visible and p.get("camp_seen", false) and npc.out == "" \
				and CampSight.fading(WorldState.person_cell(code))
		_show_fighter(p, shown, fade)
		if p.has("sight_fade"):
			p.camp_fading = true
			p.body.hide()
			p.label.hide()
			p.intent.hide()
			continue
		p.camp_seen = shown and CampSight.active()
		if p.erase("camp_fading"):
			p.body.show()
		node.position = r["pos"]
		if participants.has(code):
			var unit: Dictionary = participants[code]
			node.position = CombatGrid.center(Vector2i(unit.x, unit.y))
		var peaceful: bool = WorldState.combat.is_empty()
		var alert: String = feedback.state(str(code)) if node.visible and peaceful and Perception.present(str(code)) else ""
		var dir: Vector3 = r["dir"]
		if peaceful and str(npc["out"]) == "":
			var f: Vector2i = WorldState.DIRS[int(npc["dir"])]
			dir = Vector3(f.x, 0.0, f.y)
		var turn: float = 0.0
		if dir.length_squared() > 0.0001:
			var goal: float = atan2(dir.x, dir.z)
			if not peaceful or not p.has("oriented") or not node.visible:
				node.rotation.y = goal
			else:
				node.rotation.y = rotate_toward(node.rotation.y, goal, delta * 8.5)
			turn = angle_difference(node.rotation.y, goal)
			p["oriented"] = true
			p["facing"] = node.basis.z
		var pose: WatchPose = p.get("watch_pose")
		if pose != null:
			if peaceful and node.visible and str(npc["out"]) == "":
				pose.follow(turn, alert != "", alert == "scan" and (npc.path as Array).is_empty(), delta)
			else:
				pose.active = false
		var hovered: bool = node.visible and _pointed == p["body"] and _wordy()
		# Убитый лежит телом на своей клетке (раздел 9: прятать тела нельзя). У модели — поза
		# смерти (PersonFigure), лежит только невидимая капсула наведения.
		var body: MeshInstance3D = p["body"]
		if p["figure"] != null:
			# Пока доигрывается последний удар, оружие остаётся в руке участника.
			if not WorldState.combat.is_empty() or not is_playing():
				p.fighting = participants.has(code)
				p.figure.show_gear(participants.has(code))
			Wear.sync(p.figure.model, int(npc.get("wounds", 0)), str(npc["out"]) == "dead")
			if str(npc["out"]) == "dead":
				FallenView.align_body(body, p.figure)
			else:
				body.rotation = Vector3.ZERO
				body.position = Vector3(0, 0.875, 0)
				if (body.mesh as CapsuleMesh).height != 1.75:
					(body.mesh as CapsuleMesh).height = 1.75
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
		var notice: String = Perception.notice_mark(str(code)) if node.visible and WorldState.combat.is_empty() and Perception.present(str(code)) else ""
		# Слышим только переход к вниманию, без повтора каждый кадр и при повороте камеры.
		if node.visible and WorldState.sneak and notice != "" and p.get("last_notice", notice) == "":
			Sfx.play_at("notice_pulse", node.global_position)
		p["last_notice"] = notice if node.visible else "unseen"
		var marks: Array[String] = []
		# Состояния — значками тушью над головой (#109; ui_icons.json → states), словом — при наведении.
		var glyphs: Array[Dictionary] = []
		var state_words: Array[String] = []
		var woman: bool = bool((ArcData.npcs().get(str(code), {}) as Dictionary).get("woman", false))
		for st: Array in [["drunk", int(states["drunk"]) > 0,
				DialogueView.mood_word("drunk2" if int(states["drunk"]) >= 2 else "drunk", woman)],
				# Обиженный жестоким словом (hurt) — тот же значок «зол» (один знак — один смысл).
				["angry", str(states["mood"]) == "angry" or int(states["hurt"]) == 1, DialogueView.mood_word("angry", woman)],
				# «Насторожен» — состояние. Внимание и погоню отдельно рисует EdgeMarks.
				["alert", int(states["alert"]) > 0 or int(npc["sign_until"]) > WorldState.step, DialogueView.mood_word("wary", woman)],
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
		p["attention_visible"] = alert != ""
		if hovered or Hud.debug:
			if alert != "":
				state_words.erase("насторожен")
				state_words.push_front(WatchFeedback.words(alert).to_lower())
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
		_style_intent(p, str(code), node.visible and _pointed == p["body"])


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
