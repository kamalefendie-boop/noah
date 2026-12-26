class_name FightPanel
extends Control
## Нижняя полоса Ноя в бою знаками (#548): капли жизни, шаги и действие точками, вещи картинками.
## Кнопки — те же, что у Hud (бросок, точный, конец хода): здесь их вид и место. Слова — подсказкой.

const SLOT: float = 54.0
const SMOKE_ICON_PATH := "res://art/ui/cards/action_smoke_pot.png"
const STEP: float = 62.0
const LEFT: float = 306.0
const PIP: float = 7.5
## Силы — столбиками рядом с каплями жизни (#640).
const FORCE: Color = Color("8fc7ff")
const FORCE_BAR: Vector2 = Vector2(8, 20)
const FORCE_STEP: float = 13.0
## Стрелка назад — отмена шага (#648).
const UNDO: String = '<path d="M7 12h13a7 7 0 0 1 0 14h-8" fill="none" stroke-width="3.4" stroke-linecap="round"/><path d="M13 4v16L3 12z"/>'

var view: WorldView
var _hud: Hud
var _count: Label
var _things: HBoxContainer
var _things_key: String = ""
var _states: HBoxContainer
var _states_key: String = ""
var _drawn: String = ""
## Удар по Ною ещё на экране: капли — прежние, пока не попадёт.
var waiting: bool = false
## Знаки на поле, которые нужны и тогда, когда мышь на кнопке (#646).
var warnings: FightWarnings


func setup(hud: Hud) -> void:
	_hud = hud
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hud.dress_combat_buttons(SLOT)
	_count = count_label(0)
	_count.name = "KnifeCount"
	_count.position = Vector2(5, -1)
	hud.precise_btn().add_child(_count)
	warnings = FightWarnings.new(self, hud)
	add_child(warnings)
	_things = _row(8)
	_states = _row(6)
	resized.connect(_layout)
	visibility_changed.connect(_layout)


static func undo_sign() -> Texture2D:
	var image: Image = Image.new()
	var svg: String = '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32"><g fill="#fff" stroke="#fff" stroke-width="0">%s</g></svg>' % UNDO
	if image.load_svg_from_string(svg, float(UiSigns.SIDE) / 32.0) != OK:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Сколько таких вещей — в углу ячейки.
static func count_label(count: int) -> Label:
	var label: Label = Label.new()
	label.text = str(count)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.size_flags_vertical = SIZE_FILL
	label.add_theme_font_override("font", Lettering.BOLD)
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", UiSigns.GOLD)
	label.add_theme_color_override("font_outline_color", Color("120c08"))
	label.add_theme_constant_override("outline_size", 5)
	return label


func _row(gap: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", gap)
	add_child(row)
	return row


## Ной — слева, чем бить и вещи — по центру, конец хода — справа: полоса держит всю ширину экрана.
func _layout() -> void:
	if not visible:
		return
	var y: float = size.y - SLOT - 14.0
	var row: float = STEP * (2 + maxi(2, _things.get_child_count())) + 16.0 - (STEP - SLOT)
	var x: float = maxf(LEFT, roundf((size.x - row) * 0.5))
	_hud.place_combat_button(_hud.throw_btn, Vector2(x, y), size)
	_hud.place_combat_button(_hud.precise_btn(), Vector2(x + STEP, y), size)
	_things.position = Vector2(x + STEP * 2 + 16, y)
	_things.size.y = SLOT
	_states.position = Vector2(131, size.y - 34)
	_hud.place_combat_button(_hud.end_turn_btn, Vector2(size.x - SLOT - 26.0, y), size)
	_hud.place_combat_button(_hud.undo_btn, Vector2(size.x - SLOT - 26.0 - STEP, y), size)
	queue_redraw()


func refresh() -> void:
	if not visible:
		return
	_count.text = str(WorldState.items["knives"])
	var key: String = str([WorldState.items["hands"], WorldState.items["pockets"]])
	if key != _things_key:
		_things_key = key
		_fill_things()
	for slot: Node in _things.get_children():
		if slot is Button:
			var button := slot as Button
			button.disabled = not _hud.can_select_attack() or not Combat.action_ready(WorldState.combat) or Combat.holder() != ""
			button.set_pressed_no_signal(button.get_meta("item") == _hud.throw_item)
	_fill_states()


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or waiting or not is_instance_valid(view):
		_hud.push.refresh("")
		return
	_hud.push.view = view
	_hud.push.refresh(_hud.pushed(view))
	var now: String = str([lives(), steps(), action_left(), action_cost(), second_state(), force()])
	if now != _drawn:
		_drawn = now
		queue_redraw()


## [полных половинок жизни, всего].
static func lives() -> Array[int]:
	return [maxi(0, Combat.NOAH_WOUNDS_MAX - WorldState.noah_wounds), Combat.NOAH_WOUNDS_MAX]


## [осталось шагов, всего в ходу, потратит шаг под курсором].
func steps() -> Array[int]:
	var c: Dictionary = WorldState.combat
	if c.is_empty():
		return [0, 0, 0]
	var most: int = maxi(1, floori(float(CombatFatigue.noah_moves(c)) / CombatNoah.noah_step_cost()))
	var left: int = CombatNoah.noah_cells_left() if Combat.is_noah_turn() else 0
	most = maxi(most, left)  # после рывка шагов больше обычного
	return [left, most, mini(left, _step_cost())]


func _step_cost() -> int:
	if not is_instance_valid(view) or not Combat.is_noah_turn() or view.is_playing() \
			or get_viewport().gui_get_hovered_control() != null:
		return 0
	if not view.cells.field_hover.is_empty():
		return (view.cells.routes.get(view.cells.field_stand, []) as Array).size()
	var knives: Vector2i = _knife_stand()
	if knives.x >= 0:
		return (view.cells.routes.get(knives, []) as Array).size() + _pick_cost()
	if view.sector_uid == "" and Combat.can_recover(view.fallen.at(view._pointed)):
		return _pick_cost()
	if view.sector_uid != "":
		return (view.cells.approach.get("path", []) as Array).size() if _hud.allows_approach() and _plan_action() == "" else 0
	return (view.cells.forecast.get("steps", []) as Array).size()


## Поднять нож — шагами (#585).
static func _pick_cost() -> int:
	return ceili(float(Combat.pick_steps(WorldState.combat)) / CombatNoah.noah_step_cost())


func action_left() -> bool:
	return Combat.is_noah_turn() and (Combat.action_ready(WorldState.combat) or bool(WorldState.combat["second_knife"]))


## Второе действие за силы: 0 — нет, 1 — будет, когда уйдёт первое, 2 — можно прямо сейчас.
static func second_state() -> int:
	var c: Dictionary = WorldState.combat
	if c.is_empty() or not Combat.is_noah_turn():
		return 0
	if bool(c["acted"]):
		return 2 if CombatForce.can_second(c) else 0
	return 1 if CombatForce.left(c) >= CombatForce.N["second"] else 0


## [сил осталось, всего, потратит щелчок]; отрицательная трата — столько вернётся.
func force() -> Array[int]:
	var c: Dictionary = WorldState.combat
	if c.is_empty():
		return [0, 0, 0]
	return [CombatForce.left(c), CombatForce.FULL, _force_cost(c)]


## Щелчок заберёт последние силы: Ной останется открыт.
func spends_last() -> bool:
	var now: Array[int] = force()
	return is_visible_in_tree() and now[2] > 0 and now[2] >= now[0]


func _force_cost(c: Dictionary) -> int:
	if not is_instance_valid(view) or view.is_playing():
		return 0
	match _hud.hovered_action():
		"crest":
			return 0 if CombatForce.coughs() else -CombatForce.rest_gain(c)
		"cfree", "cgrab:free":
			return CombatForce.free_cost()
		"chide":
			return CombatForce.N["second"] if bool(c["acted"]) else 0
	if _hud.hovered_action().begins_with("cpush:"):
		return CombatForce.N["second"] if bool(c["acted"]) else 0
	if CombatDodge.is_asking():
		return CombatDodge.cost(c, CombatDodge.striker()) if _hud.dodge.hover.x >= 0 else 0
	if not Combat.is_noah_turn() or get_viewport().gui_get_hovered_control() != null:
		return 0
	if action_cost() and bool(c["acted"]) and not bool(c["second_knife"]):
		return CombatForce.N["second"]
	return int(view.cells.forecast.get("force", 0)) if view.sector_uid == "" and view.cells.field_hover.is_empty() else 0


## Щелчок сейчас потратит действие.
func action_cost() -> bool:
	if not action_left() or not is_instance_valid(view) or view.is_playing():
		return false
	if _hud.hovered_action() in ["crest", "chide"] or _hud.hovered_action().begins_with("cpush:"):
		return true
	if get_viewport().gui_get_hovered_control() != null:
		return false
	if not view.cells.field_hover.is_empty():
		return view.cells.field_stand.x >= 0
	if _knife_stand().x >= 0:
		return false
	return view.sector_uid != "" and (_plan_action() != "" or (_hud.allows_approach() and not view.cells.approach.is_empty()))


func _knife_stand() -> Vector2i:
	if view.sector_uid != "" or view.cells.focus.x < 0:
		return Vector2i(-1, -1)
	return CombatNoah.pick_stand(view.cells.focus, view.cells.routes)


func _plan_action() -> String:
	if not (WorldState.combat["units"] as Dictionary).has(view.sector_uid):
		return ""
	return str(_hud.selected_attack(view.sector_uid)["action"])


func _draw() -> void:
	draw_back(self, maxf(_force_x() - 120.0 + FORCE_STEP * CombatForce.FULL + 4.0, 64.0 + (PIP * 2 + 7) * steps()[1]))
	draw_life(self)
	_draw_force()
	_draw_turn(size.y)


## Тёмная подложка: знаки читаются и на бочке, и на костре.
static func draw_back(canvas: Control, width: float) -> void:
	var back: StyleBoxFlat = StyleBoxFlat.new()
	back.bg_color = Color("120d09b8")
	back.set_corner_radius_all(6)
	back.shadow_color = Color("120d0970")
	back.shadow_size = 6
	canvas.draw_style_box(back, Rect2(120, canvas.size.y - 126, width, 84))


## Жизнь Ноя каплями — одна на лагерь и бой.
static func draw_life(canvas: Control) -> void:
	var life: Array[int] = lives()
	var h: float = canvas.size.y
	for i: int in ceili(life[1] / float(Combat.WOUND_HALVES)):
		var at: Vector2 = Vector2(142 + 25.0 * i, h - 104)
		UiSigns.draw(canvas, "drop", at, 26, Color("f0dfb42e"))
		var halves: int = clampi(life[0] - i * Combat.WOUND_HALVES, 0, Combat.WOUND_HALVES)
		var t: Texture2D = UiSigns.tex("drop")
		if halves > 0 and t != null:
			# Половина жизни — нижняя половина капли.
			var part: float = 1.0 if halves == Combat.WOUND_HALVES else 0.5
			var src: Rect2 = Rect2(0, t.get_height() * (1.0 - part), t.get_width(), t.get_height() * part)
			canvas.draw_texture_rect_region(t, Rect2(at.x - 13, at.y + 13 - 26 * part, 26, 26 * part), src, UiSigns.BLOOD)


static func _force_x() -> float:
	return 142.0 + 25.0 * ceili(Combat.NOAH_WOUNDS_MAX / float(Combat.WOUND_HALVES)) + 4.0


## Силы. То, что уйдёт от щелчка, гаснет заранее; уйдёт последнее — краснеет: Ной останется открыт.
func _draw_force() -> void:
	var now: Array[int] = force()
	var after: int = clampi(now[0] - now[2], 0, now[1])
	var tint: Color = UiSigns.RED if after == 0 else FORCE
	for i: int in now[1]:
		var bar: Rect2 = Rect2(Vector2(_force_x() + FORCE_STEP * i, size.y - 104.0 - FORCE_BAR.y * 0.5), FORCE_BAR)
		if i < mini(now[0], after):
			draw_rect(bar, FORCE)
		elif i < maxi(now[0], after):
			draw_rect(bar, Color(tint, 0.35))  # уйдёт или вернётся
		draw_rect(bar, Color(tint, 0.9 if i < maxi(now[0], after) or after == 0 else 0.4), false, 1.6)


func force_rect() -> Rect2:
	return Rect2(get_global_rect().position + Vector2(_force_x() - 3.0, size.y - 118.0), Vector2(FORCE_STEP * CombatForce.FULL + 3.0, 28.0))


## Где на экране знаки хода: 0 — шаги и ромб, 1 — ромб, 2 — второй ромб (подсказки, #599).
func turn_rect(part: int) -> Rect2:
	var act: Vector2 = Vector2(148.0 + (PIP * 2 + 7) * steps()[1], size.y - 66)
	var out: Rect2 = Rect2(act - Vector2.ONE * 12.0, Vector2.ONE * 24.0)
	if part == 0:
		out = out.merge(Rect2(140.0 - PIP, act.y - PIP, PIP * 2, PIP * 2))
	elif part == 2:
		out.position.x += 24.0
	return Rect2(get_global_rect().position + out.position, out.size)


func _draw_turn(h: float) -> void:
	var move: Array[int] = steps()
	var x: float = 140.0
	for i: int in move[1]:
		var at: Vector2 = Vector2(x, h - 66)
		var kept: bool = i < move[0] - move[2]
		if kept:
			draw_circle(at, PIP, UiSigns.GOLD, true, -1, true)
		elif i < move[0]:
			draw_circle(at, PIP, Color(UiSigns.GOLD, 0.22), true, -1, true)
			draw_line(at + Vector2(-4, 4), at + Vector2(4, -4), UiSigns.GOLD, 2.0, true)
		draw_arc(at, PIP, 0, TAU, 24, UiSigns.GOLD if i < move[0] else Color("8c7a5a"), 1.8, true)
		x += PIP * 2 + 7
	var act: Vector2 = Vector2(x + 8, h - 66)
	var state: int = second_state()
	_draw_action(act, action_left() and state != 2, action_cost() and state != 2)
	# Второй ромб — за силы (#640): бледный — будет, яркий — можно брать.
	if state > 0:
		var second: Vector2 = act + Vector2(24, 0)
		if state == 2:
			_draw_action(second, true, action_cost())
		else:
			UiSigns.draw(self, "action_spent", second, 17, Color(UiSigns.JADE, 0.6))


func _draw_action(at: Vector2, whole: bool, spending: bool) -> void:
	if not whole:
		UiSigns.draw(self, "action_spent", at, 24, Color("6d8f88"))
		return
	UiSigns.draw(self, "action", at, 24, Color(UiSigns.JADE, 0.3) if spending else UiSigns.JADE)
	if spending:
		UiSigns.draw(self, "action_spent", at, 24, UiSigns.JADE)


func _fill_things() -> void:
	for c: Node in _things.get_children():
		_things.remove_child(c)
		c.queue_free()
	var items: Array = [WorldState.items["hands"]] + (WorldState.items["pockets"] as Array)
	for index: int in items.size():
		var item := str(items[index])
		if item == "" or item == Combat.KNIFE_ITEM or CombatStrikes.item_effect(item) == "":
			_things.add_child(thing(item, "hand" if index == 0 else "pocket", "Руки свободны"))
			continue
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.set_meta("item", item)
		var art: Texture2D = load(SMOKE_ICON_PATH) if item == "smoke_pot" else UiArt.item_texture(item)
		UiSigns.square(button, art, SLOT)
		if art == null:
			button.text = ArcData.item_name(item).left(4)
			button.clip_text = true
		if item == "smoke_pot":
			button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			for state: String in ["pressed", "hover_pressed"]:
				button.add_theme_color_override("icon_%s_color" % state, UiSigns.JADE)
		else:
			for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
				button.add_theme_color_override("icon_%s_color" % state, UiSigns.THING)
		var selected := UiSigns.slot_box(UiSigns.JADE, Color("17312bf0"))
		button.add_theme_stylebox_override("pressed", selected)
		button.add_theme_stylebox_override("hover_pressed", selected)
		button.tooltip_text = ArcData.item_name(item) + "\nВыбери предмет и щёлкни по врагу. Повторно — отмена."
		button.pressed.connect(_hud.select_throwable.bind(item))
		_things.add_child(button)
	if items.size() == 1:
		_things.add_child(thing("", "pocket", "Карманы пусты"))
	_layout()


## Руки и карманы картинками: пустая ячейка сама говорит «пусто».
static func fill_things(row: HBoxContainer) -> void:
	row.add_child(thing(str(WorldState.items["hands"]), "hand", "Руки свободны"))
	var pockets: Array = WorldState.items["pockets"]
	for item: Variant in pockets:
		row.add_child(thing(str(item), "pocket", ""))
	if pockets.is_empty():
		row.add_child(thing("", "pocket", "Карманы пусты"))


static func thing(item: String, empty: String, words: String) -> PanelContainer:
	var slot: PanelContainer = PanelContainer.new()
	slot.custom_minimum_size = Vector2.ONE * SLOT
	slot.add_theme_stylebox_override("panel", UiSigns.slot_box(Color("5a4630") if item == "" else Color("8c6b3c")))
	slot.tooltip_text = ArcData.item_name(item) if item != "" else words
	var art: Texture2D = UiArt.item_texture(item)
	if item != "" and art == null:
		var title: Label = Label.new()
		title.text = ArcData.item_name(item).left(5)
		title.mouse_filter = MOUSE_FILTER_IGNORE
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 13)
		slot.add_child(title)
	else:
		var face: TextureRect = TextureRect.new()
		face.texture = art if item != "" else UiSigns.tex(empty)
		face.modulate = UiSigns.THING if item != "" else Color("f0dfb43c")
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.mouse_filter = MOUSE_FILTER_IGNORE
		slot.add_child(face)
	return slot


func _fill_states() -> void:
	_states_key = fill_states(_states, states(), _states_key)


## Тело Ноя — знаком, слова прежние: в подсказке. [знак, цвет, слова].
static func states() -> Array[Array]:
	var list: Array[Array] = []
	if WorldState.noah_poison > 0:
		list.append(["poison", Color("a9d86a"), "Рана отравлена"])
	if Body.hunger_icon() != "":
		list.append(["food", UiSigns.GOLD, Body.hunger_icon()])
	if Body.sleep_icon() != "":
		list.append(["sleepy", UiSigns.RED if Body.tiredness() == Body.COLLAPSING else UiSigns.GOLD, Body.sleep_icon()])
	if WorldState.hidden:
		list.append(["hide", UiSigns.JADE, "В укрытии"])
	return list


## Перерисовать ряд, если он изменился. Возвращает ключ ряда.
static func fill_states(row: HBoxContainer, list: Array[Array], key: String) -> String:
	if str(list) == key:
		return key
	for c: Node in row.get_children():
		row.remove_child(c)
		c.queue_free()
	for state: Array in list:
		var icon: TextureRect = TextureRect.new()
		icon.texture = UiSigns.tex(state[0])
		icon.modulate = state[1]
		icon.tooltip_text = state[2]
		icon.custom_minimum_size = Vector2.ONE * 24
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = MOUSE_FILTER_STOP
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		row.add_child(icon)
	return str(list)
