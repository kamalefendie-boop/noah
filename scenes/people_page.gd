class_name PeoplePage
extends ScrollContainer
## Страница «Люди» журнала (#124, шаг 2; каркас, раздел 8): портрет и грани каждого, кого Ной
## встречал. Узнанная черта — строкой, слух — бледнее и с пометкой, неузнанная грань — пустая клетка.
## Читает голову (Faces.cards); показав страницу, отмечает узнанное увиденным (Faces.mark_shown, #249).

const INK: Color = Color(0.88, 0.82, 0.7)
const DIM: Color = Color(0.55, 0.5, 0.42)
const GOLD: Color = Color(0.92, 0.78, 0.5)
const HEARD_MARK: String = " — слух"
## Узнанное с прошлого показа страницы (#249) — как «Новое» у фактов в журнале.
const NEW_MARK: String = "Новое · "
const NEW_COLOR: Color = Color(0.83, 0.42, 0.25)
const EMPTY: String = "· · ·"
## Тот, кто убил Ноя в последний раз (#121): имя выделено, с пометкой.
const KILLER_MARK: String = " — убил меня"
const KILLER_COLOR: Color = Color(0.78, 0.3, 0.24)

var _box: VBoxContainer
var _font: Font


func _init(font: Font) -> void:
	_font = font
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 18)
	add_child(_box)


func refresh() -> void:
	for c: Node in _box.get_children():
		c.queue_free()
	scroll_vertical = 0
	var cards: Array[Dictionary] = Faces.cards()
	if cards.is_empty():
		_box.add_child(_label("Я ещё ни к кому не приглядывался.", 18, DIM))
		return
	for card: Dictionary in cards:
		_box.add_child(_card(card))
	Faces.mark_shown()  # показали — перо у портрета гаснет, «Новое» уйдёт при следующем открытии


## Карточка одного человека или вида. Имена узлов — для тестов: «card_<кто>», клетка — «cell_<номер>».
func _card(card: Dictionary) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "card_" + str(card["subject"])
	row.add_theme_constant_override("separation", 16)
	var frame: Control = Control.new()
	frame.custom_minimum_size = Vector2(96, 120)  # 4:5, как портрет Ноя
	row.add_child(frame)
	var tex: Texture2D = Portraits.texture(str(card["portrait"]), "calm")
	if tex != null:
		var face: TextureRect = TextureRect.new()
		face.set_anchors_preset(Control.PRESET_FULL_RECT)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		face.texture = tex
		frame.add_child(face)
	else:
		var stub: Label = _label(str(card["name"]).substr(0, 1), 44, GOLD)
		stub.set_anchors_preset(Control.PRESET_FULL_RECT)
		stub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		frame.add_child(stub)
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	var killer: bool = is_killer(str(card["subject"]))
	var name_line: Label = _label(str(card["name"]) + (KILLER_MARK if killer else ""), 22, KILLER_COLOR if killer else GOLD)
	if killer:
		name_line.name = "killer"
	right.add_child(name_line)
	if str(card.get("attitude", "")) != "":
		var att: Label = _label(str(card["attitude"]), 16, INK)
		att.name = "attitude"
		right.add_child(att)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 4)
	right.add_child(grid)
	var i: int = 0
	for f: Dictionary in card["facets"]:
		grid.add_child(_label(str(f["label"]), 16, DIM))
		var cell: VBoxContainer = VBoxContainer.new()
		cell.name = "cell_%d" % i
		grid.add_child(cell)
		var items: Array = f["items"]
		if items.is_empty():
			cell.add_child(_label(EMPTY, 16, DIM))
		for it: Variant in items:
			var item: Dictionary = it
			var seen: bool = int(item["level"]) >= Faces.SEEN
			var line: Label = _label(str(item["text"]) + ("" if seen else HEARD_MARK), 16, INK if seen else DIM)
			if bool(item.get("new", false)):
				line.text = NEW_MARK + line.text
				line.add_theme_color_override("font_color", NEW_COLOR)
				line.name = "new"
			cell.add_child(line)
		i += 1
	return row


## Этот человек или вид убил Ноя в последний раз в этой арке (#121). Только читает голову.
static func is_killer(subject: String) -> bool:
	var last: Dictionary = Head.last_death()
	return not last.is_empty() and str(last.get("arc", "")) == Head.arc and Head.death_by_of(last) == subject


func _label(text: String, font_size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(240, 0)
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l
