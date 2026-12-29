class_name PeoplePage
extends ScrollContainer
## Страница «Люди» журнала (#124, шаг 2; каркас, раздел 8): портрет и грани каждого, кого Ной
## встречал. Узнанная черта — строкой, слух — бледнее и с пометкой, неузнанная грань — пустая клетка.
## Читает голову (Faces.cards); показав страницу, отмечает узнанное увиденным (Faces.mark_shown, #249).

const INK: Color = Color(0.88, 0.82, 0.7)
const DIM: Color = Color(0.66, 0.6, 0.5)
const GOLD: Color = Color(0.92, 0.78, 0.5)
const HEARD_MARK: String = " — слух"
## Узнанное с прошлого показа страницы (#249) — как «Новое» у фактов в журнале.
const NEW_MARK: String = "Новое · "
const NEW_COLOR: Color = Color(0.83, 0.42, 0.25)
const EMPTY: String = "· · ·"
## Записи распорядка из «Памяти» на карточке (#337) — не путать с гранью «Распорядок».
const ROUTINE_NOTES: String = "Записи о распорядке"
## Тот, кто убил Ноя в последний раз (#121): имя выделено, с пометкой.
const KILLER_MARK: String = " — убил меня"
const KILLER_COLOR: Color = Color(0.78, 0.3, 0.24)

var _box: VBoxContainer
var _font: Font
## Чью карточку открыли щелчком по имени в «Памяти» (#337) — до следующего refresh.
var revealed: String = ""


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
		_box.remove_child(c)
		c.queue_free()
	scroll_vertical = 0
	var cards: Array[Dictionary] = Faces.cards()
	if cards.is_empty():
		_box.add_child(Lettering.empty_page("Пока никого не знаю. Присмотрюсь к людям и запомню, кто чем занят.", INK))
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
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN  # длинная карточка портрет не тянет
	row.add_child(frame)
	const Book = preload("res://scenes/afterlife/book.gd")
	var portrait: String = str(card["portrait"])
	# Общая карточка вида показывает того же встреченного бойца, что и «Наброски».
	if ArcData.nameless().has(card["subject"]):
		portrait = Book._witness(str(card["subject"]), portrait)
	var tex: Texture2D = Portraits.texture(portrait, "calm") if not portrait.is_empty() else null
	if tex != null:
		var face: TextureRect = TextureRect.new()
		face.set_anchors_preset(Control.PRESET_FULL_RECT)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		face.texture = tex
		frame.add_child(face)
	else:
		var stub: Label = _label(str(card["name"]).substr(0, 1), 44, GOLD)
		stub.name = "stub"
		stub.custom_minimum_size = Vector2.ZERO  # иначе буква вылезает из рамки на текст (#514)
		stub.autowrap_mode = TextServer.AUTOWRAP_OFF
		var edge: StyleBoxFlat = StyleBoxFlat.new()
		edge.bg_color = Color(0, 0, 0, 0.18)
		edge.border_color = DIM
		edge.set_border_width_all(1)
		stub.add_theme_stylebox_override("normal", edge)
		stub.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
			var words: String = str(item["text"])
			var use: String = str(item.get("use", "")).strip_edges()
			var line: Label = _label(words + ("" if seen else HEARD_MARK), 16, INK if seen else DIM)
			if bool(item.get("new", false)):
				line.text = NEW_MARK + line.text
				line.add_theme_color_override("font_color", NEW_COLOR)
				line.name = "new"
			cell.add_child(line)
			if seen and not use.is_empty():
				cell.add_child(_label(use, 15, DIM))
		i += 1
	var known: Array = card.get("knows", [])
	if not known.is_empty():
		var witness: Label = _label("Видел, как я… " + ", ".join(known), 16, INK)
		witness.name = "witness"
		right.add_child(witness)
	# Связь с «Памятью» (#337; ревью UX 17.12, N12): его распорядок и открытые зацепки о нём.
	for part: Array in [[ROUTINE_NOTES, routine_lines(str(card["subject"]))],
			[Hud.LEAD_MARK + " Зацепки", lead_lines(str(card["subject"]))]]:
		var lines: Array[String] = []
		lines.assign(part[1])
		if lines.is_empty():
			continue
		var head: Label = _label(str(part[0]), 16, DIM)
		head.name = "notes_" + ("routine" if part[0] == ROUTINE_NOTES else "leads")
		right.add_child(head)
		for line: String in lines:
			right.add_child(_label("• " + line, 16, INK))
	return row


## Записи распорядка этого человека, которые Ной уже знает (не испорченные). Только читает голову.
static func routine_lines(subject: String) -> Array[String]:
	var out: Array[String] = []
	for fact: Dictionary in ArcData.facts():
		var id: String = str(fact["id"])
		if str(fact.get("routine_of", "")) == subject and Head.facts.has(id) and not Head.corrupted.has(id):
			out.append(ArcData.fact_text(id))
	return out


## Открытые зацепки, связанные с этим человеком (leads.json → who).
static func lead_lines(subject: String) -> Array[String]:
	var out: Array[String] = []
	for l: Dictionary in Knowledge.open_leads(0):
		if str(l.get("who", "")) == subject:
			out.append(str(l["text"]))
	return out


## Показать карточку человека (щелчок по имени в «Памяти»): прокрутить к ней.
func reveal(subject: String) -> void:
	revealed = subject
	var card: Control = _box.get_node_or_null("card_" + subject) as Control
	if card != null:
		ensure_control_visible.call_deferred(card)


## Этот человек или вид убил Ноя в последний раз в этой арке (#121). Только читает голову.
static func is_killer(subject: String) -> bool:
	var last: Dictionary = Head.last_death()
	return not last.is_empty() and str(last.get("arc", "")) == Head.arc and Head.death_by_of(last) == subject


func _label(text: String, font_size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(240, 0)
	l.add_theme_font_override("font", Lettering.BOLD if font_size >= 20 else _font)
	l.add_theme_font_size_override("font_size", Settings.reading_size(font_size))
	l.add_theme_color_override("font_color", color)
	return l
