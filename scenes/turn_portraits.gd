extends HFlowContainer
## Очередь хода портретами (#143): окно на WINDOW мест от того, кто ходит; стрелки и колесо листают
## очередь текущего круга (дальше круга она не известна — в начале круга считается заново).
## Если Ноя нет в окне — его портрет справа с плашкой «через N» или «след. круг».
## Порядок и пропуск выбывших определяет Combat; здесь только показ.
const Preparation = preload("res://scenes/portrait_parts/prepare.gd")
const Print = preload("res://scenes/engraving.gd")
const WoundMarks = preload("res://scenes/figure_labels.gd").WoundMarks


class Fighter extends PanelContainer:
	const WIDTH: float = 64.0
	var face: TextureRect = TextureRect.new()
	var title: Label = Label.new()
	var marks: WoundMarks = WoundMarks.new()
	var frame: StyleBoxFlat = StyleBoxFlat.new()
	var fighter_id: String = ""
	var linked: bool = false
	var _feedback: Tween
	var _portrait: String = ""
	var _state: String = ""
	var _side: String = ""
	var _unit: Dictionary
	var _model: String = ""
	var _individual: String = ""
	var _given: String = ""
	var _game: int = -1
	var _preparation: Preparation
	var _pending: String = ""
	var _pending_seed: int = 0

	func prepare_with(loader: Preparation) -> void:
		_preparation = loader
		loader.finished.connect(_finished)

	func _finished(key: String, texture: Texture2D) -> void:
		if key != _pending or _pending_seed != Head.playthrough_seed:
			return
		_pending = ""
		face.texture = texture if texture != null else Portraits.texture(key.get_slice("/", 0), "calm")
		face.visible = face.texture != null
		title.visible = not face.visible

	func _init() -> void:
		custom_minimum_size = Vector2(WIDTH, 72)
		frame.bg_color = Color("231b16")
		frame.shadow_color = Color("100906bc")
		frame.shadow_size = 4
		frame.shadow_offset = Vector2(0, 2)
		frame.set_content_margin_all(3)
		add_theme_stylebox_override("panel", frame)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
		if fighter_id != uid and _feedback != null:
			_feedback.kill()
			self_modulate = Color.WHITE
			face.modulate = Color.WHITE
		fighter_id = uid
		var who: String
		var individual: String = ""
		var fighter_name: String = str(entry["name"])
		var expression: String = "calm"
		var halves: int
		if uid == Combat.NOAH:
			who = "noah"
			expression = str(Growth.stage()["id"])
			halves = Combat.NOAH_WOUNDS_MAX - WorldState.noah_wounds
		else:
			var unit: Dictionary = WorldState.combat["units"][uid]
			who = str(unit.get("npc", ""))
			if who == "":
				# Та же пометка figure и те же правила, что у фигурки на поле.
				if not is_same(_unit, unit) or Head.playthrough_seed != _game:
					_unit = unit
					_game = Head.playthrough_seed
					var battle: String = str(WorldState.combat.get("id", ""))
					_model = PersonFigure.unit_model(unit, PersonFigure.unit_definition(battle, uid))
					_individual = ""
					_given = ""
					if _game != 0 and PortraitIdentity.numbered(unit) and PortraitIdentity.catalog().rigs.has(_model):
						var group := Preparation.combat_group(battle)
						_individual = group + uid
						_given = PortraitIdentity.unit_name(_individual, group, WorldState.combat, Combat.combats.get(battle, {}))
				who = _model
				individual = _individual
				if _given != "":
					fighter_name = _given
			elif ArcData.npcs().has(who) and PortraitIdentity.eligible(ArcData.npcs()[who]):
				fighter_name = ArcData.npc_name(who)
			halves = (int(unit["wounds_max"]) - int(unit["wounds"])) * Combat.WOUND_HALVES
		halves = maxi(0, int(entry.get("halves", halves)))
		var key: String = "%s/%s/%s/%d" % [who, expression, individual, Head.playthrough_seed]
		if key != _portrait:
			_portrait = key
			_pending = ""
			var model := who if individual != "" else Portraits.generated_model(who)
			if _preparation != null and model != "":
				var person := individual if individual != "" else PortraitIdentity.key_for(who)
				face.texture = _preparation.request(model, person, true)
				if face.texture == null:
					# Бой начался при загрузке. До готовности рисунка видна подпись этого бойца.
					_pending = model + "/" + person
					_pending_seed = Head.playthrough_seed
			else:
				face.texture = PortraitParts.texture(who, individual) if individual != "" else null
				if face.texture == null and who != "":
					face.texture = Portraits.texture(who, expression)
			face.visible = face.texture != null
			title.visible = not face.visible
		if title.text != fighter_name:
			title.text = fighter_name
			var font: Font = title.get_theme_font("font")
			var width: float = font.get_string_size(fighter_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			title.custom_minimum_size.x = minf(176, ceilf(width) + 16) if _pending.is_empty() else 0.0
		var side: String = str(entry["side"])
		var state: String = str(entry["state"])
		if side != _side or state != _state:
			_side = side
			_state = state
			var ink: Color = Color("e8e2d0") if side == Combat.OURS else Color("efa28c")
			title.add_theme_color_override("font_color", ink)
			var rim: Color = Color("c9b99c") if side == Combat.OURS else Color("cb8660")
			frame.border_color = Color("ffdb88") if state == "now" else rim
			frame.set_border_width_all(2 if state == "now" else 1)
			frame.bg_color = Color("51371f") if state == "now" else Color("231b16")
			modulate = Color("c9bfb4") if state == "done" else Color.WHITE
			queue_redraw()
		var hint: String = "%s\nДо поражения: %s" % [fighter_name, LifeWords.wounds_text(halves)]
		if tooltip_text != hint:
			tooltip_text = hint
		var count: int = ceili(float(halves) / Combat.WOUND_HALVES)
		var half: bool = halves % Combat.WOUND_HALVES != 0
		if count != marks.count or half != marks.half_last or marks.drops != Settings.wound_drops:
			marks.show_at(Rect2(), count, Settings.wound_drops, half)
			custom_minimum_size.x = maxf(WIDTH, WoundMarks.spacing(marks.drops, marks.mark_scale) * count + 8)
			_place_marks()

	func impact(color: Color) -> void:
		if _feedback != null:
			_feedback.kill()
		face.modulate = color
		self_modulate = color
		_feedback = create_tween()
		_feedback.tween_property(face, "modulate", Color.WHITE, 0.52)
		_feedback.parallel().tween_property(self, "self_modulate", Color.WHITE, 0.52)

	func mark_target(on: bool) -> void:
		if linked != on:
			linked = on
			queue_redraw()

	func _draw() -> void:
		var edge: Color = Print.PALE if _state == "now" else frame.border_color
		draw_rect(Rect2(Vector2.ZERO,size).grow(2), Color("201714"), false, 2)
		for at: Vector2 in [Vector2.ZERO, Vector2(size.x,0),size,Vector2(0,size.y)]:
			Print.jewel(self,at,4,edge)
		if linked:
			draw_rect(Rect2(Vector2.ZERO, size).grow(2), Color("9ee5da"), false, 2)
		if _state == "now":
			var x: float = size.x * 0.5
			draw_circle(Vector2(x,0),8,Print.RUBY,true,-1,true)
			draw_circle(Vector2(x,0),8,Print.GOLD,false,1.2,true)
			for r: float in [7.0, 4.5]:
				var diamond: PackedVector2Array = PackedVector2Array([Vector2(x, -r), Vector2(x + r, 0),
						Vector2(x, r), Vector2(x - r, 0)])
				draw_colored_polygon(diamond, Color("382314") if r == 7.0 else Color("ffdb88"))

	func _place_marks() -> void:
		marks.position = Vector2(roundf(size.x * 0.5), size.y - 9)


const WINDOW: int = 5
## Размер засечек ран на портретах очереди хода (над фигурками в мире — 1).
const PORTRAIT_MARKS: float = 0.6

var _left: Button = _arrow("‹")
var _right: Button = _arrow("›")
var _slots: Array[Fighter] = []
var _noah_row: HBoxContainer = HBoxContainer.new()
var _noah_badge: Label = CombatHud._text(15, Color("ffda9a"))
var _noah: Fighter = Fighter.new()
var _entries: Array[Dictionary] = []
var _start: int = 0
var _shift: int = 0
var _now_key: String = ""
var _acting: String = ""
var _fight: String = ""
var _preparation := Preparation.new()


func _init() -> void:
	alignment = FlowContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("h_separation", 10)
	_left.pressed.connect(scroll.bind(-1))
	_right.pressed.connect(scroll.bind(1))
	add_child(_preparation)
	add_child(_left)
	for k: int in range(WINDOW):
		var fighter: Fighter = Fighter.new()
		fighter.prepare_with(_preparation)
		fighter.gui_input.connect(_wheel)
		fighter.visible = false
		add_child(fighter)
		_slots.append(fighter)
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
func impact(uid: String, color: Color) -> void:
	for fighter: Fighter in _slots:
		if fighter.visible and fighter.fighter_id == uid:
			fighter.impact(color)
	if uid == Combat.NOAH and _noah_row.visible:
		_noah.impact(color)


func focus_unit(uid: String) -> void:
	for fighter: Fighter in _slots:
		fighter.mark_target(uid != "" and fighter.fighter_id == uid)
	_noah.mark_target(uid == Combat.NOAH)


func slot(k: int) -> Fighter:
	return _slots[k]


func shown() -> int:
	return _slots.filter(func(g: Fighter) -> bool: return g.visible).size()


func first_shown() -> int:
	return _start


func noah_row() -> HBoxContainer:
	return _noah_row


func noah_badge() -> String:
	return _noah_badge.text if _noah_row.visible else ""


func scroll(by: int) -> void:
	_shift += by
	_lay_out(_entries)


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


## Показ хода остальных: та же очередь, что видел игрок, а рамка — на том, кто сейчас действует. Мир уже
## посчитан до конца раунда, поэтому раны и выбывшие здесь — с прошлого хода Ноя, без забегания вперёд.
func show_acting(entries: Array[Dictionary], uid: String) -> void:
	if _entries.is_empty() or _fight != str(WorldState.combat.get("id", "")):
		refresh(entries)
	if uid == _acting:
		return
	var at: int = _entries.find_custom(func(e: Dictionary) -> bool: return e["uid"] == uid)
	if uid != "" and at < 0:
		return
	_acting = uid
	var shown_entries: Array[Dictionary] = _entries.duplicate(true)
	for i: int in shown_entries.size():
		shown_entries[i]["state"] = "now" if i == at else ("done" if i < at else "next")
	_lay_out(shown_entries)


static func _halves(uid: String) -> int:
	if uid == Combat.NOAH:
		return Combat.NOAH_WOUNDS_MAX - WorldState.noah_wounds
	var unit: Dictionary = WorldState.combat["units"][uid]
	return (int(unit["wounds_max"]) - int(unit["wounds"])) * Combat.WOUND_HALVES


func refresh(entries: Array[Dictionary]) -> void:
	_acting = ""
	_fight = str(WorldState.combat.get("id", ""))
	for e: Dictionary in entries:
		e["halves"] = _halves(str(e["uid"]))
	_lay_out(entries)


func _lay_out(entries: Array[Dictionary]) -> void:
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
	for k: int in range(WINDOW):
		var i: int = _start + k
		_slots[k].visible = i < n
		if i < n:
			_slots[k].refresh(entries[i])
	_left.visible = n > WINDOW
	_right.visible = n > WINDOW
	_left.disabled = _start == 0
	_right.disabled = _start >= last
	var ni: int = entries.find_custom(func(e: Dictionary) -> bool: return e["uid"] == Combat.NOAH)
	_noah_row.visible = ni >= 0 and (ni < _start or ni >= _start + WINDOW)
	if _noah_row.visible:
		var noah_state: String = str(entries[ni]["state"])
		if noah_state == "done":
			_noah_badge.text = "↻"
		elif noah_state == "now":
			_noah_badge.text = "▸"
		else:
			_noah_badge.text = "› %d" % (ni - now)
		_noah.refresh(entries[ni])
