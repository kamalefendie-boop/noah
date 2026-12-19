extends HFlowContainer
## Очередь хода портретами (#143): окно на WINDOW мест от того, кто ходит; стрелки и колесо листают
## очередь текущего круга (дальше круга она не известна — в начале круга считается заново).
## Если Ноя нет в окне — его портрет справа с плашкой «через N» или «след. круг».
## Порядок и пропуск выбывших определяет Combat; здесь только показ.
const WoundMarks = preload("res://scenes/figure_labels.gd").WoundMarks


class Fighter extends PanelContainer:
	var face: TextureRect = TextureRect.new()
	var title: Label = Label.new()
	var marks: WoundMarks = WoundMarks.new()
	var frame: StyleBoxFlat = StyleBoxFlat.new()
	var _portrait: String = ""
	var _state: String = ""
	var _side: String = ""

	func _init() -> void:
		custom_minimum_size = Vector2(48, 56)
		frame.bg_color = Color("201a17")
		frame.set_content_margin_all(2)
		add_theme_stylebox_override("panel", frame)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(face)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var padding: StyleBoxEmpty = StyleBoxEmpty.new()
		padding.content_margin_bottom = 15
		title.add_theme_stylebox_override("normal", padding)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.add_theme_font_size_override("font_size", 15)
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_child(title)
		marks.mark_scale = PORTRAIT_MARKS  # на портрете засечки мельче, чем над фигуркой (#403)
		add_child(marks)
		resized.connect(_place_marks)

	func refresh(entry: Dictionary) -> void:
		var uid: String = str(entry["uid"])
		var who: String
		var expression: String = "calm"
		var halves: int
		if uid == Combat.NOAH:
			who = "noah"
			expression = str(Growth.stage()["id"])
			halves = Combat.NOAH_WOUNDS_MAX - WorldState.noah_wounds
		else:
			var unit: Dictionary = WorldState.combat["units"][uid]
			who = str(unit.get("npc", ""))
			halves = (int(unit["wounds_max"]) - int(unit["wounds"])) * Combat.WOUND_HALVES
		halves = maxi(0, halves)
		var key: String = who + "/" + expression
		if key != _portrait:
			_portrait = key
			face.texture = Portraits.texture(who, expression) if who != "" else null
			face.visible = face.texture != null
			title.visible = not face.visible
		var fighter_name: String = str(entry["name"])
		if title.text != fighter_name:
			title.text = fighter_name
			var font: Font = title.get_theme_font("font")
			var width: float = font.get_string_size(fighter_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			title.custom_minimum_size.x = minf(176, ceilf(width) + 16)
		var side: String = str(entry["side"])
		var state: String = str(entry["state"])
		if side != _side or state != _state:
			_side = side
			_state = state
			var ink: Color = Color("e8e2d0") if side == Combat.OURS else Color("efa28c")
			title.add_theme_color_override("font_color", ink)
			frame.border_color = Color("ffdb88") if state == "now" else ink
			frame.set_border_width_all(2 if state == "now" else 1)
			modulate = Color("a69e95") if state == "done" else Color.WHITE
		var hint: String = "%s\nОсталось ран: %s" % [fighter_name, LifeWords.wounds_text(halves)]
		if tooltip_text != hint:
			tooltip_text = hint
		var count: int = ceili(float(halves) / Combat.WOUND_HALVES)
		var half: bool = halves % Combat.WOUND_HALVES != 0
		if count != marks.count or half != marks.half_last or marks.drops != Settings.wound_drops:
			marks.show_at(Rect2(), count, Settings.wound_drops, half)
			custom_minimum_size.x = maxf(48, WoundMarks.spacing(marks.drops, marks.mark_scale) * count + 8)
			_place_marks()

	func _place_marks() -> void:
		marks.position = Vector2(roundf(size.x * 0.5), size.y - 9)


const WINDOW: int = 5
## Размер засечек ран на портретах очереди хода (над фигурками в мире — 1).
const PORTRAIT_MARKS: float = 0.6

var _left: Button = _arrow("‹")
var _right: Button = _arrow("›")
var _slots: Array[HBoxContainer] = []
var _noah_row: HBoxContainer = HBoxContainer.new()
var _noah_badge: Label = CombatHud._text(15, Color("ffda9a"))
var _noah: Fighter = Fighter.new()
var _entries: Array[Dictionary] = []
var _start: int = 0
var _shift: int = 0
var _now_key: String = ""


func _init() -> void:
	alignment = FlowContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("h_separation", 7)
	_left.pressed.connect(scroll.bind(-1))
	_right.pressed.connect(scroll.bind(1))
	add_child(_left)
	for k: int in range(WINDOW):
		var group: HBoxContainer = HBoxContainer.new()
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		group.add_child(CombatHud._text(15))
		var fighter: Fighter = Fighter.new()
		fighter.gui_input.connect(_wheel)
		group.add_child(fighter)
		group.visible = false
		add_child(group)
		_slots.append(group)
	add_child(_right)
	_noah_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_noah_row.add_theme_constant_override("separation", 5)
	var gap: Control = Control.new()
	gap.custom_minimum_size.x = 14
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_noah_row.add_child(gap)
	_noah_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_noah_row.add_child(_noah_badge)
	_noah.gui_input.connect(_wheel)
	_noah_row.add_child(_noah)
	_noah_row.visible = false
	add_child(_noah_row)


static func _arrow(glyph: String) -> Button:
	var b: Button = Button.new()
	b.text = glyph
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE  # пробел — конец хода, а не кнопка
	b.add_theme_font_size_override("font_size", 24)
	b.visible = false
	return b


## Видимая ячейка окна (0 — первая слева). Для тестов и подсказок.
func slot(k: int) -> HBoxContainer:
	return _slots[k]


func shown() -> int:
	return _slots.filter(func(g: HBoxContainer) -> bool: return g.visible).size()


func first_shown() -> int:
	return _start


func noah_row() -> HBoxContainer:
	return _noah_row


func noah_badge() -> String:
	return _noah_badge.text if _noah_row.visible else ""


func scroll(by: int) -> void:
	_shift += by
	refresh(_entries)


func _wheel(event: InputEvent) -> void:
	var b: InputEventMouseButton = event as InputEventMouseButton
	if b == null or not b.pressed or _entries.size() <= WINDOW:
		return
	if b.button_index == MOUSE_BUTTON_WHEEL_UP:
		scroll(-1)
		accept_event()
	elif b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		scroll(1)
		accept_event()


func refresh(entries: Array[Dictionary]) -> void:
	_entries = entries
	var n: int = entries.size()
	var now: int = entries.find_custom(func(e: Dictionary) -> bool: return e["state"] != "done")
	if now < 0:
		now = n
	# С новым ходом окно возвращается к тому, кто ходит.
	var key: String = "%d:%s" % [int(WorldState.combat.get("turn", 0)), str(entries[now]["uid"]) if now < n else ""]
	if key != _now_key:
		_now_key = key
		_shift = 0
	var last: int = maxi(0, n - WINDOW)
	var auto: int = clampi(now, 0, last)
	_start = clampi(auto + _shift, 0, last)
	_shift = _start - auto
	var first_next: int = entries.find_custom(func(e: Dictionary) -> bool: return e["state"] == "next")
	for k: int in range(WINDOW):
		var i: int = _start + k
		var group: HBoxContainer = _slots[k]
		group.visible = i < n
		if i >= n:
			continue
		var state: String = str(entries[i]["state"])
		var prefix: Label = group.get_child(0)
		prefix.visible = state == "now" or i == first_next
		prefix.text = "▸" if state == "now" else "Далее"
		(group.get_child(1) as Fighter).refresh(entries[i])
	_left.visible = n > WINDOW
	_right.visible = n > WINDOW
	_left.disabled = _start == 0
	_right.disabled = _start >= last
	var ni: int = entries.find_custom(func(e: Dictionary) -> bool: return e["uid"] == Combat.NOAH)
	_noah_row.visible = ni >= 0 and (ni < _start or ni >= _start + WINDOW)
	if _noah_row.visible:
		var noah_state: String = str(entries[ni]["state"])
		if noah_state == "done":
			_noah_badge.text = "след. круг"
		elif noah_state == "now":
			_noah_badge.text = "ходит"
		else:
			_noah_badge.text = "через %d" % (ni - now)
		_noah.refresh(entries[ni])
