extends PanelContainer
## Меню живёт только в интерфейсе. Номер строки никогда не служит кодом цели.
const CampSight = preload("res://scenes/exploration/camp_sight.gd")
const Ink = preload("ink.gd")

signal chosen(id: String, who: String, run: bool)
signal unavailable(who: String)

var target: String = ""
var entries: Array[Dictionary] = []
var hold: ActionKeys = ActionKeys.new()
var _list: VBoxContainer
var _title: Label
var _run: bool = false
## Предсказание Ноя справа от пункта (#337).
var hover_line: HoverLine = HoverLine.new(HoverLine.RIGHT)


func _draw() -> void:
	Ink.Print.jewel(self, Vector2(size.x * 0.5, 4), 5)


func _init() -> void:
	hide()
	theme = Theme.new()
	theme.default_font = Ink.font()
	add_theme_stylebox_override("panel", Ink.Print.plate("cover", 11))
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	_list.custom_minimum_size.x = 176
	add_child(_list)
	_title = Ink.line(_list, "   Действия", Lettering.SMALL, Ink.GOLD)
	_title.add_theme_font_override("font", Lettering.BOLD)
	add_child(hover_line)


## Шапка меню: чьё оно (ревью UX 17.12, N14). Безымянному бойцу — прежнее «Действия».
static func title_for(who: String) -> String:
	var shown: String = ArcData.npc_name(who) if WorldState.npcs.has(who) else ""
	return "   " + (shown if shown != "" and shown != who else "Действия")


static func owner_of(id: String) -> String:
	if id.begins_with("b:"):
		if id.get_slice(":", 1) in ["attack", "follow", "stab", "wounds", "bribe", "pay"]:
			return id.get_slice(":", 2)
		return ""
	var data: Dictionary = Actions.actions.get(id, {})
	return str(data["target"]) if data.get("kind") == "npc" else ""


static func in_sight(who: String) -> bool:
	if who.is_empty() or not WorldState.combat.is_empty() or WorldState.noah_frozen() \
			or Dialogues.is_open() or Catches.offer_open() or WorldState.arc_outcome != "":
		return false
	if WorldState.npcs.has(who):
		return CampSight.person(who)
	# Видимость участника затихшего боя та же, что в WorldView._update_units.
	# Возможность действовать проверяет Actions.available_all() при сборке меню.
	var units: Dictionary = WorldState.quiet_combat.get("units", {})
	if not units.has(who):
		return false
	var unit: Dictionary = units[who]
	var cell: Vector2i = Vector2i(int(unit["x"]), int(unit["y"]))
	return unit["out"] == "" and Combat.noah_sees_cell(WorldState.quiet_combat, cell) \
			and not Perception.bush_hides(WorldState.noah_cell(), CombatGrid.world(cell, WorldState.quiet_combat), false)


static func options(who: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not in_sight(who):
		return out
	var opened: Array[Dictionary] = open_leads()
	var talks: Array[Dictionary] = Dialogues.talks_with(who, false)
	for talk: Dictionary in talks:
		var title: String = "Поговорить" if talks.size() == 1 else str(talk["label"]).trim_suffix(": " + ArcData.npc_name(who))
		out.append({"id": talk["id"], "label": title})
	for action: Dictionary in Actions.available_all():
		var id: String = str(action["id"])
		if owner_of(id) != who:
			continue
		var label: String = str(action["label"])
		if id.begins_with("b:attack:"):
			label = "Напасть"
		else:
			label = label.trim_suffix(": " + ArcData.npc_name(who))
		out.append(decorate({"id": id, "label": label}, opened))
	ActionKeys.assign(out)
	return out


## Открытые зацепки — как у нижнего ряда (Hud._refresh_buttons).
static func open_leads() -> Array[Dictionary]:
	var opened: Array[Dictionary] = []
	for lead: Dictionary in Knowledge.leads:
		if Head.lead_order.has(lead["id"]) and not Rules.check(lead["closes"]):
			opened.append(lead)
	return opened


## Мысль Ноя о цене и знак зацепки — то же, что было на кнопке нижнего ряда (ревью UX 17.12, N2).
static func decorate(entry: Dictionary, opened: Array[Dictionary]) -> Dictionary:
	var id: String = str(entry["id"])
	if Wayfinding.has_lead(Actions.actions.get(id, {}), opened):
		entry["label"] = Hud.LEAD_MARK + " " + str(entry["label"])
	entry["thought"] = Actions.thought(id)
	return entry


func close() -> void:
	hold.cancel()
	hover_line.visible = false
	_pinned = Vector2.INF
	target = ""
	entries.clear()
	hide()


func open_for(who: String, run: bool) -> void:
	close()
	entries = options(who)
	if entries.is_empty():
		return
	target = who
	_run = run
	_title.text = title_for(who)
	while _list.get_child_count() > 1:
		var old: Node = _list.get_child(-1)
		_list.remove_child(old)
		old.free()
	for entry: Dictionary in entries:
		var b: Button = Button.new()
		var digit: int = entry["key"]
		var id: String = entry["id"]
		b.text = str(entry["label"])
		var thought: String = str(entry.get("thought", ""))
		if thought != "":
			b.text += "\n«%s»" % thought  # цена — до выбора, не после
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size.y = 38
		b.custom_minimum_size.x = 205
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Ink.style(b, entry["hold"])
		preload("res://scenes/interactions/glyphs.gd").decorate(b, id)
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var skin: StyleBox = b.get_theme_stylebox(state)
			skin.content_margin_left = 38
			skin.content_margin_right = 6
			skin.content_margin_top = 6
			skin.content_margin_bottom = 6
		# Предсказание Ноя — строкой справа сразу по наведению (#337); цена — уже на кнопке.
		if not id.begins_with("b:") and not id.begins_with("talk:"):
			hover_line.bind(b, Actions.hint(id))
		_list.add_child(b)
		if digit > 0:
			var badge: Label = Ink.line(b, str(digit), 14, Ink.GOLD)
			badge.add_theme_stylebox_override("normal", Ink.panel(Ink.INK, Color("896d3f"), 2))
			badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			badge.custom_minimum_size.x = 21
			badge.position = Vector2(7, 8)
		if entry["hold"]:
			b.text += "\nУдерживать 0,6 с"
			var bar: ColorRect = ColorRect.new()
			bar.color = Ink.RISK
			bar.mouse_filter = MOUSE_FILTER_IGNORE
			bar.anchor_top = 1
			bar.anchor_bottom = 1
			bar.offset_top = -4
			b.add_child(bar)
			entry["bar"] = bar
			b.button_down.connect(func() -> void: hold.begin(id, 0, bar))
			var cancel: Callable = func() -> void:
				if hold.key == 0 and hold.id == id:
					hold.cancel()
			b.button_up.connect(cancel)
			b.mouse_exited.connect(cancel)
		else:
			b.pressed.connect(_choose.bind(id))
	show()
	reset_size()


## Место панели выбирается один раз, когда её открыли: дальше она стоит у человека и не прыгает
## (решение автора 23.12.2026, #503). Раньше сторона пересчитывалась каждый кадр, и подписи под курсором
## гоняли панель по экрану. Сдвиг — вместе с человеком на экране; заново место ищем, только когда
## сменились приближение, окно или сама панель, либо прежнее ушло за край.
var _pinned: Vector2 = Vector2.INF
var _pinned_for: Array = []


func pin(at: Vector2, bounds: Vector2, gap: float, occupied: Array[Rect2] = []) -> void:
	var frame: Rect2 = Rect2(Vector2(8, 8), bounds - Vector2(16, 16))
	var kept: Array = [size, bounds, gap]
	if _pinned != Vector2.INF and _pinned_for == kept and frame.grow(1).encloses(Rect2(at + _pinned, size)):
		position = (at + _pinned).round()
		return
	place(at, bounds, gap, occupied)
	_pinned = position - at
	_pinned_for = kept


## Сохраняем привычную сторону, пока она свободна. У края проверяем
## противоположную сторону и положения выше и ниже всей фигуры.
func place(at: Vector2, bounds: Vector2, gap: float, occupied: Array[Rect2] = []) -> void:
	var frame: Rect2 = Rect2(Vector2(8, 8), bounds - Vector2(16, 16))
	var best: Vector2 = (at - size * 0.5).clamp(frame.position, frame.end - size)
	var least: float = INF
	var reach: Vector2 = size * 0.5 + Vector2(gap, gap * 1.65)
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN,
			Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var corner: Vector2 = at + reach * side - size * 0.5
		var rect: Rect2 = Rect2(corner.clamp(frame.position, frame.end - size), size)
		if rect.grow(gap - 1).has_point(at):
			continue
		var overlap: float = 0.0
		for obstacle: Rect2 in occupied:
			overlap += rect.intersection(obstacle.grow(5)).get_area()
		if overlap < least:
			best = rect.position
			least = overlap
		if least == 0.0:
			break
	# У самого края экрана все восемь вариантов иногда попадают на подпись.
	# Сдвигаем панель вдоль ближайшей границы занятого прямоугольника.
	if least > 0:
		var anchor: Vector2 = best
		var distance: float = INF
		for obstacle: Rect2 in occupied:
			var area: Rect2 = obstacle.grow(6)
			if not area.intersects(Rect2(anchor, size)):
				continue
			for corner: Vector2 in [Vector2(area.position.x-size.x,anchor.y), Vector2(area.end.x,anchor.y),
					Vector2(anchor.x,area.position.y-size.y), Vector2(anchor.x,area.end.y)]:
				var candidate: Rect2 = Rect2(corner.round(),size)
				if not frame.encloses(candidate) or candidate.grow(gap-1).has_point(at):
					continue
				var cost: float = 0
				for other: Rect2 in occupied:
					cost += candidate.intersection(other.grow(5)).get_area()
				var delta: float = corner.distance_squared_to(anchor)
				if cost < least or (cost == least and delta < distance):
					best = corner
					least = cost
					distance = delta
	position = best.round()


func digit_pressed(digit: int) -> void:
	hold.cancel()
	for entry: Dictionary in entries:
		if entry["key"] != digit:
			continue
		if entry["hold"]:
			hold.begin(entry["id"], digit, entry["bar"])
		else:
			_choose(entry["id"])
		return


func _choose(id: String) -> void:
	var who: String = target
	close()
	for current: Dictionary in options(who):
		if current["id"] == id:
			chosen.emit(id, who, _run)
			return
	# Цифра, щелчок или конец удержания могут опередить обновление списка.
	unavailable.emit(who)


func advance(now: int) -> void:
	var id: String = hold.advance(now)
	if id != "":
		_choose(id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		close()
