extends CombatHud
signal wound_shown(who: String)

## Краткий прогноз для обычного клика. Сравнение направлений оставляем в памятке.
const Impact = preload("res://scenes/battle_impact.gd")
const Forecast = preload("res://scenes/battle_forecast.gd")
const Marks = preload("res://scenes/battle_marks.gd")
var _marks: Marks = Marks.new()
var _was_drawing: bool = false
var _cover_note: Label
## Знаки над целью вместо строк (#548): чем › что будет. Строки остались — по Alt.
var _row: UiSigns.Row
var hud: Hud
var _read_help: bool = false
var _summary: String = ""
var _seconds: float = 0.0
var _history: PanelContainer
var _entries: RichTextLabel
var _records: PackedStringArray = []
var _tab: bool = false


func _ready() -> void:
	super()
	_row = UiSigns.Row.new()
	_cursor.get_parent().add_child(_row)
	_cursor.get_parent().move_child(_row, 0)
	_cover_note = CombatHud._text(15, Marks.JADE)
	_hover.get_parent().add_child(_cover_note)
	_cover_note.hide()
	_history = PanelContainer.new()
	add_child(_history)
	var column: VBoxContainer = CombatHud._panel(_history)
	_history.mouse_filter = Control.MOUSE_FILTER_STOP
	var title: Label = CombatHud._text(16, Marks.GOLD)
	title.text = "Ход боя    ·    Tab"
	column.add_child(title)
	_entries = RichTextLabel.new()
	_entries.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_entries.add_theme_font_size_override("normal_font_size", Settings.reading_size(16))
	_entries.add_theme_color_override("default_color", CombatHud.INK)
	_entries.scroll_following = true
	column.add_child(_entries)
	_history.hide()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_TAB:
		if event.pressed and (not is_instance_valid(hud) or hud.is_modal() or Clock.menu_open or WorldState.combat.is_empty()):
			return
		if event.pressed or _tab:
			_tab = event.pressed
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_tab = false


func clear() -> void:
	_records.clear()
	_summary = ""
	_seconds = 0.0
	_tab = false
	super()


func report(text: String, who: String, _word: String) -> void:
	if text.begins_with("Бой: "):
		clear()
	if not text.is_empty() and (_records.is_empty() or _records[-1] != text):
		_records.append(text)
		if _records.size() > 100:
			_records.remove_at(0)
		if _tab:
			_entries.text = "\n\n".join(_records)
	# Удар, рана, смерть и промах видны на самом бойце (#548). Строкой — только то, чего на поле не
	# видно: чем кончился бой, ушёл ли Ной, гонятся ли за ним. Всё остальное — в истории (Tab).
	if who == "" and (text.begins_with("Бой кончен") or text.begins_with("Ной ушёл") or text.begins_with("Ной убегает")):
		_summary = text
		_seconds = 2.8
	push(text)
	_redraw()


func _redraw() -> void:
	_label.text = _summary if _seconds > 0.0 else ""


func _update_log(delta: float) -> void:
	if not is_instance_valid(hud) or hud.is_modal() or Clock.menu_open or WorldState.combat.is_empty():
		_tab = false
	if _tab and not _history.visible:
		_entries.text = "\n\n".join(_records)
	if _tab:
		var bounds: Vector2 = get_viewport_rect().size
		_history.position = Vector2(24, maxf(150, 0.27 * bounds.y))
		_history.size = Vector2(minf(530, bounds.x * 0.39), bounds.y * 0.44)
	if is_instance_valid(view):
		view.history_open = _tab
	_history.visible = _tab
	_label.visible = not _tab
	if _seconds > 0.0:
		_seconds = maxf(0.0, _seconds - delta)
		_label.modulate.a = minf(1.0, _seconds / 0.35)
		if _seconds == 0.0:
			_redraw()


func _process(delta: float) -> void:
	_update_log(delta)
	super(delta)
	var drawing: bool = _can_preview()
	if drawing or _was_drawing:
		queue_redraw()
	_was_drawing = drawing
	if not is_instance_valid(hud) or not hud.turn_strip.visible:
		return
	var turn: CombatHud.TurnStrip = hud.turn_strip
	if is_instance_valid(view) and view.figure != null and view.figure.rehearsing():
		turn.status.text = "Репетиция броска"
	elif is_instance_valid(view) and view.walking_in_combat():
		turn.status.text = "Ной идёт"
	elif is_instance_valid(view) and view.motion.event.get("who") == Combat.NOAH:
		turn.status.text = "Удар ножом"
	if turn.controls.visible:
		if not turn.controls.text.contains("Tab — журнал"):
			turn.controls.text += "\nAlt — поле хода  ·  Tab — журнал"
		_read_help = true
	elif _read_help and turn.status.text.ends_with("Alt — памятка"):
		turn.status.text = turn.status.text.trim_suffix("Alt — памятка") + "[Alt]"


func _can_preview() -> bool:
	return not _tab and is_instance_valid(view) and is_instance_valid(hud) and Combat.is_noah_turn() \
			and not hud.is_modal() and not view.is_playing() and not view.held and not Clock.menu_open


func _draw() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null and _can_preview() and get_viewport().gui_get_hovered_control() == null:
		_marks.paint(self, camera, view.cells)


## Сколько ран снимет обычный щелчок по врагу (при попадании).
func planned_wounds(uid: String) -> int:
	var plan: Dictionary = Hud.attack_plan(uid, "body", hud.throw_item, hud.precise)
	match str(plan["action"]):
		"stab":
			return CombatStrikes.noah_blow(WorldState.combat, uid)
		"throw":
			return int(Forecast.knife(uid, str(plan["part"])).get("wounds", 0)) if hud.throw_item == "knife" else 0
	return int(view.cells.approach.get("wounds", 0))


static func reach_words(count: int) -> String:
	return ["", "один", "двое", "трое", "четверо", "пятеро"][count] if count < 6 else str(count)


static func move_words(move: Dictionary) -> String:
	var cost: String = "Шаги   −%d  ·  останется %d" % [move.steps.size(), move.left]
	if CombatNoah.noah_step_cost() > 1:
		cost += "  ·  тихо"
	var action: String = "действие есть"
	if WorldState.combat["acted"]:
		action = "ещё нож" if WorldState.combat["second_knife"] else "без действия"
	if move.dash:
		action = "рывок за действие, устанешь вдвое"
	return cost + "  ·  " + action


## Слова рядом с целью и клеткой — пока зажат Alt.
func _words() -> bool:
	return is_instance_valid(hud) and hud.turn_strip._asked or is_instance_valid(view) and view.inspect_all


## Чем › что будет: нож › капли (последняя — череп), точный — ещё и пустой ромб: цель теряет действие.
func signs_of(uid: String, plan: Dictionary, walk: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var u: Dictionary = WorldState.combat["units"][uid]
	var life: Dictionary = {"life": [int(u["wounds"]), 0, int(u["wounds_max"])]}
	var hits: int = 0
	var lost: bool = false
	var leg_too: bool = false
	match str(plan["action"]):
		"stab":
			hits = planned_wounds(uid)
			out.append(UiSigns.thing(Combat.KNIFE_ITEM))
			if hits == 0:
				out.append(UiSigns.item("shield", UiSigns.RED))
				return out
		"throw":
			out.append(UiSigns.thing(hud.throw_item))
			if hud.throw_item == Combat.KNIFE_ITEM:
				var info: Dictionary = Forecast.knife(uid, str(plan["part"]))
				hits = int(info.get("wounds", 0))
				lost = bool(info.get("lost", false))
				match str(plan["part"]):
					"precise":
						out.append(UiSigns.item("aim", UiSigns.PALE, 22.0))
						leg_too = bool(info.get("pin", false))
					"leg":
						out.append(UiSigns.item("leg", UiSigns.PALE, 22.0))
			else:
				lost = CombatStrikes.item_effect(hud.throw_item) == "stun"
		_:
			if walk.is_empty() or (walk["path"] as Array).is_empty():
				if not CombatStrikes.enemy_of_noah(uid):
					return [UiSigns.item("friend", UiSigns.JADE)]
				var why: String = UiSigns.why(str(plan["text"]))
				if why != "":
					out.append(UiSigns.item(why, UiSigns.RED))
				out.append(life)
				return out
			hits = int(walk["wounds"])
			out.append(UiSigns.item("walk", UiSigns.JADE, 22.0))
			out.append(UiSigns.thing(Combat.KNIFE_ITEM))
	var left: int = int(u["wounds_max"]) - int(u["wounds"])
	out.append(UiSigns.item("then", UiSigns.DIM, 14.0))
	life["life"][1] = mini(left, hits)
	if hits > 0 or not lost:
		out.append(life)
	if hits >= left:
		out.append(UiSigns.item("death", UiSigns.RED))
	if lost:
		out.append(UiSigns.item("action_spent", UiSigns.JADE, 20.0))
	# В точном режиме правая кнопка — в ногу: без раны, но цель теряет действие.
	if leg_too:
		out.append({"sign": "gap", "side": 8.0})
		for it: Array in [["right_click", UiSigns.PALE, 22.0], ["leg", UiSigns.PALE, 22.0], ["then", UiSigns.DIM, 14.0],
				["action_spent", UiSigns.JADE, 20.0]]:
			out.append(UiSigns.item(it[0], it[1], it[2]))
	return out


func _field_hint() -> void:
	_hover_key = ""
	_bar.hide()
	var corpse: int = view.fallen.at(view._pointed)
	if corpse >= 0 and corpse < FallenState.of().bodies.size() and not FallenState.of().bodies[corpse].knives.is_empty():
		var count: int = FallenState.of().bodies[corpse].knives.size()
		_hover.text = "Забрать нож · ЛКМ" if count == 1 else "Забрать ножи ×%d · ЛКМ" % count
		if not Combat.pick_paid(WorldState.combat):
			_hover.text = "Забрать нож · нужно шагов: %d" % Combat.pick_steps(WorldState.combat)
		elif not Combat.can_recover(corpse):
			_hover.text = "Подойти к телу"
		_hover.modulate = Marks.JADE
		_hover.show()
		return
	var cells: CombatCells = view.cells
	if not cells.field_hover.is_empty():
		_hover.text = str(cells.field_hover["label"]) + (" · далеко" if cells.field_stand.x < 0 else " · действие")
		_hover.modulate = Marks.JADE
		_hover.show()
		return
	var hints: PackedStringArray = []
	var move: Dictionary = cells.forecast
	var warn: bool = not cells.turn_risks.is_empty()
	var leaving: bool = not move.is_empty() and CombatCells.leaves_field(cells.focus)
	if leaving:
		hints.append("За краем боя · не видят — уйдёшь, видят — погоня")
		warn = true
	if not move.is_empty():
		if not move.risks.is_empty():
			hints.append("На пути · ответный удар")
			warn = true
		if move.embers:
			hints.append("Угли · обожжёшься")
			warn = true
		if move.oil:
			hints.append("Масло · движение прервётся")
			warn = true
		elif move.cover:
			_cover_note.text = "Укрытие · от дальних выстрелов" if move.blocked.is_empty() else "Укрытие от дальнего выстрела"
			_cover_note.show()
		elif move.hide:
			hints.append("Тень · можно затаиться" if not WorldState.combat["acted"] and not move.dash else "Тень · нужно действие")
	if not cells.turn_risks.is_empty():
		if not move.is_empty() and not move.risks.is_empty() and not move.oil:
			hints[1 if leaving else 0] = "Шаг или [F] · ответный удар"
		else:
			hints.append("[F]  Поворот под удар")
	if cells.threat_cell != Vector2i(-1, -1):
		var here: String = "Здесь" if not move.is_empty() else "Если остаться —"
		if not cells.threats.is_empty():
			hints.append("%s достанут: %s" % [here, reach_words(cells.threats.size())])
			warn = true
		elif cells.sees_enemies():
			hints.append("%s видимые враги не достанут" % here)
	_hover.text = "\n".join(hints)
	_hover.visible = not hints.is_empty()
	_hover.modulate = Marks.RED if warn else Marks.JADE


func _refresh_hover() -> void:
	var words: bool = _words()
	_describe(words)
	if not words:
		_hover.hide()
		_cover_note.hide()
	var row: Array[Dictionary] = []
	var uid: String = view.sector_uid if _can_preview() and get_viewport().gui_get_hovered_control() == null else ""
	if uid != "" and WorldState.combat["units"].has(uid):
		if Combat.noah_sees(uid):
			var plan: Dictionary = Hud.attack_plan(uid, "body", hud.throw_item, hud.precise)
			row = signs_of(uid, plan, view.cells.approach)
			if _doubles(plan):
				row.append(UiSigns.item("breath", UiSigns.GOLD, 22.0))
		else:
			row = [UiSigns.item("unseen", UiSigns.RED)]
	_row.show_items(row)


## Удар будет вторым действием, за все шаги: Ной устанет вдвое (#585).
static func _doubles(plan: Dictionary) -> bool:
	return str(plan["action"]) != "" and Combat.can_trade(WorldState.combat) and not bool(WorldState.combat["second_knife"])


func _describe(words: bool) -> void:
	if _cover_note.get_theme_font_size("font_size") != Settings.reading_size(15):
		_cover_note.add_theme_font_size_override("font_size", Settings.reading_size(15))
	_cover_note.visible = _can_preview() and get_viewport().gui_get_hovered_control() == null \
			and view.sector_uid == "" and not view.cells.forecast.is_empty() and view.cells.forecast.cover \
			and not view.cells.forecast.oil
	if not _can_preview() or get_viewport().gui_get_hovered_control() != null:
		_hover.hide()
		_bar.hide()
		_hover_key = ""
		return
	var uid: String = view.sector_uid
	if uid == "" or not WorldState.combat["units"].has(uid):
		_field_hint()
		return
	if not Combat.noah_sees(uid):
		_hover_key = ""
		_hover.text = "Цель вне поля зрения"
		_hover.modulate = Color.WHITE
		_hover.show()
		_bar.hide()
		return
	var key: String = str([uid, WorldState.step, Combat.show_serial, hud.throw_item, hud.precise,
			words, view.inspect_all, CombatGrid.noah(), WorldState.noah_dir, WorldState.combat["acted"],
			WorldState.noah_heading, view.cells.turn_risks, WorldState.hidden, WorldState.combat["second_knife"]])
	if _hover_key == key:
		return
	_hover_key = key
	var plan: Dictionary = Hud.attack_plan(uid, "body", hud.throw_item, hud.precise)
	_hover.modulate = Color.WHITE
	_hover.text = str(plan["text"])
	if plan["action"] == "throw" and hud.throw_item == "knife" and not NoahFigure.rehearse_throws:
		_hover.text += "\n" + Forecast.throw_hint(uid, plan)
	if _doubles(plan):
		_hover.text += "\nВторой удар · за все шаги, устанешь вдвое"
	var walk: Dictionary = view.cells.approach
	if not walk.is_empty() and not (walk["path"] as Array).is_empty():
		if str(plan["action"]) == "":
			_hover.text = "ЛКМ · " + BattleReach.approach_words(walk)
		else:
			_hover.text += "\nПКМ · " + BattleReach.approach_words(walk)
	if not view.cells.turn_risks.is_empty():
		_hover.text += "\nПоворот под удар"
		_hover.modulate = Marks.RED
	if view.inspect_all:
		_hover.text += "\n" + blow_words(Combat.blow_preview(uid))
	_hover.show()
	_bar.zone = float(plan.get("zone", -1.0))
	_bar.visible = _bar.zone > 0.0
	_bar.precise = Combat.throw_zone(uid, "precise") if _bar.visible and not hud.precise else 0.0
	_bar.queue_redraw()


func _refresh_cursor() -> void:
	if not _can_preview() or get_viewport().gui_get_hovered_control() != null:
		_tip.hide()
		return
	if not _words():
		_cursor.hide()
		_tip.visible = _row.visible
		if _tip.visible:
			_place_row()
		return
	_cursor.show()
	super()
	_cursor.visible = not Combat.can_recover(view.fallen.at(view._pointed))
	if _tip.visible and not _cursor.visible:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			var body: Vector2 = cam.unproject_position(view._pointed.global_position)
			var limit: Vector2 = (get_viewport_rect().size - _tip.size - Vector2(8, 145)).max(Vector2(8, 120))
			_tip.position = (body - Vector2(_tip.size.x * 0.5, _tip.size.y + 105)).clamp(Vector2(8, 120), limit)
		return
	if _tip.visible and _hover_key == "" and not view.cells.forecast.is_empty():
		_cursor.text = move_words(view.cells.forecast)
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			var dest: Vector2 = cam.unproject_position(CombatGrid.center(view.hover_cell))
			var origin: Vector2 = cam.unproject_position(view.noah.global_position)
			var bounds: Vector2 = get_viewport_rect().size
			var pos: Vector2 = dest + Vector2(65, 45)
			var steer_left: bool = dest.x < origin.x
			var blocked: Array = view.cells.forecast.blocked
			if not blocked.is_empty():
				var shot: Vector2 = cam.unproject_position(CombatGrid.center(blocked[0]))
				steer_left = shot.x > dest.x
			if steer_left:
				pos.x = minf(dest.x, origin.x) - _tip.size.x - 55
			else:
				pos.x = maxf(dest.x, origin.x) + 55
			if pos.y + _tip.size.y > bounds.y - 140:
				pos.y = dest.y - 60 - _tip.size.y
			var margin: Vector2 = Vector2(8, minf(bounds.y * 0.26, 155))
			var limit: Vector2 = (bounds - _tip.size - Vector2(8, 150)).max(margin)
			pos = pos.clamp(margin, limit)
			var panel: Rect2 = Rect2(pos, _tip.size).grow(12)
			if panel.has_point(dest) or panel.has_point(origin) or panel.has_point(get_viewport().get_mouse_position()):
				pos.x = dest.x + 65 if steer_left else dest.x - _tip.size.x - 65
			_tip.position = pos.clamp(margin, limit)
	if _hover.visible and _tip.visible and _hover_key != "" and is_instance_valid(view):
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null and view._units.has(view.sector_uid):
			var target: Node3D = view._units[view.sector_uid]["node"]
			var where: Vector2 = camera.unproject_position(target.global_position + Vector3.UP * 0.6)
			if where.distance_to(get_viewport().get_mouse_position()) > 140:
				var original: Vector2 = _tip.position
				_place_tip(where)
				if _tip.get_global_rect().grow(12).has_point(get_viewport().get_mouse_position()):
					_tip.position = original
			var hero: Vector2 = camera.unproject_position(view.noah.global_position)
			var avoid: Rect2 = Rect2(hero - Vector2(36, 110), Vector2(72, 118))
			if _tip.get_global_rect().intersects(avoid):
				var x: float = minf(_tip.position.x, hero.x - _tip.size.x - 42)
				var proposed: Rect2 = Rect2(Vector2(x, _tip.position.y), _tip.size)
				if x > 8 and not proposed.grow(8).has_point(where) and not proposed.grow(12).has_point(get_viewport().get_mouse_position()):
					_tip.position.x = x
	if _tip.visible and (view.sector_uid != "" or view.cells.hovering_move):
		_clear_tiles()
		# Сохраняем место для сообщения и во время его появления или затухания.
		var note: Rect2 = _label.get_global_rect()
		if note.intersects(_tip.get_global_rect()):
			var below: Rect2 = Rect2(Vector2(_tip.position.x, note.end.y + 8), _tip.size)
			if below.end.y < get_viewport_rect().size.y - 150 and not below.grow(12).has_point(get_viewport().get_mouse_position()):
				_tip.position = below.position


## Знаки — над головой цели: ни сектора удара, ни саму фигуру не закрывают.
func _place_row() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var node: Node3D = view.Motion.entry(view, view.sector_uid).get("node")
	if camera == null or node == null:
		_tip.hide()
		return
	var head: Vector2 = camera.unproject_position(node.global_position + Vector3.UP * 2.0)
	var bounds: Vector2 = get_viewport_rect().size
	_tip.reset_size()
	var pos: Vector2 = head - Vector2(_tip.size.x * 0.5, _tip.size.y + 6)
	var top: float = strip.get_global_rect().end.y + 6 if is_instance_valid(strip) and strip.is_visible_in_tree() else 8.0
	if pos.y < top:
		pos = Vector2(head.x + 44, maxf(top, head.y))
	_tip.position = pos.clamp(Vector2(8, 8), (bounds - _tip.size - Vector2(8, 130)).max(Vector2(8, 8)))


## Если сбоку хватает места, оставляем всю область 3×3 открытой.
func _clear_tiles() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or not CombatGrid.walkable(view.hover_cell):
		return
	var center: Vector3 = CombatGrid.center(view.hover_cell)
	var area: Rect2 = Rect2(cam.unproject_position(center), Vector2.ZERO)
	for x: float in [-1.5, 1.5]:
		for z: float in [-1.5, 1.5]:
			area = area.expand(cam.unproject_position(center + Vector3(x, 0, z) * CombatGrid.size()))
	area = area.grow(14)
	if not area.intersects(_tip.get_global_rect()):
		return
	var hero: Vector2 = cam.unproject_position(view.noah.global_position)
	var avoid: Rect2 = Rect2(hero - Vector2(36, 110), Vector2(72, 118))
	var sides: Array[float] = [area.position.x - _tip.size.x, area.end.x]
	if _tip.get_global_rect().get_center().x > area.get_center().x:
		sides.reverse()
	for x: float in sides:
		var rect: Rect2 = Rect2(Vector2(x, _tip.position.y), _tip.size)
		if x < 8 or rect.end.x > get_viewport_rect().size.x - 8 or rect.intersects(avoid):
			continue
		if not rect.grow(12).has_point(get_viewport().get_mouse_position()):
			_tip.position.x = x
			return


## Вызов из MainScene после ожидания полёта ножа или в свой кадр показа чужого хода.
func impact(who: String, word: String) -> void:
	var result: String = Impact.outcome(word)
	if result == "" or not is_instance_valid(view) or view.held or not is_instance_valid(hud):
		return
	var node: Node3D = WorldView.Motion.entry(view, who).get("node")
	if node == null or not node.is_visible_in_tree():
		return
	var color: Color = Impact.COLORS[result]
	if result in ["wound", "death"]:
		wound_shown.emit(who)
	hud.turn_strip.portraits.impact(who, color)
	var arm: bool = result == "pin" and view._knife_event.get("part", "") == "arm"
	var at: Vector3 = WorldView.Motion.anchor(view, who, result == "pin" and not arm, arm)
	var staged: bool = view.motion.landed and view.motion.event.get("target", "") == who
	if who == Combat.NOAH and result == "wound" and not staged:
		Sfx.play("hurt_pulse")
	if result == "armor" and not staged:
		Sfx.play("blade_contact")
	if not staged and not view.walking_in_combat():
		WorldView.Motion.react(view, who, view.noah if who != Combat.NOAH else null, result)
	# Портрет реагирует на каждое сообщение. Меч, щит и копьё уже оставили
	# отпечаток в WorldView в кадре контакта. Не рисуем второй удар поверх него.
	if result in ["miss", "pin"]:
		var fx := Impact.new()
		add_child(fx)
		fx.play(at, result)
	if result == "miss" or staged or not InkFx.can_show():
		return
	var key: String = "%s:%d:%s" % [who, WorldState.step, result]
	var origin := WorldView.Motion.anchor(view, Combat.NOAH)
	var hit := WorldView.Strike.locate(node, result, origin, at)
	var pinned: bool = view._knife_pending and view._knife_event.get("target", "") == who and view._knife_event.has("mark")
	if pinned:
		# При повторном броске в ту же конечность берём именно свежую рану.
		for pin: WorldView.EmbeddedKnife in view._embedded:
			if is_same(pin.mark, view._knife_event.mark) and is_instance_valid(pin.wound):
				hit.point = pin.wound.global_position
				break
	# Бросок без поставленного замаха не посылает contact_shown.
	WorldView.Strike.accent(view, node, result, at, at - origin)
	WorldView.Strike.show(view, hit, key, "thrower")
	if result != "armor" and result != "pin" and not pinned:
		view.wound_at(who, at, at - origin)
