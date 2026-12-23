class_name MemoryPage
extends ScrollContainer
const Print = preload("res://scenes/engraving.gd")
## «Память»: одна прокрутка для обеих страниц. В узком окне записи идут за зацепками.
const PAPER: Color = Color("ecdbb9")
const INK: Color = Color("302319")
const OCHRE: Color = Color("6b2f17")
const RULE: Color = Color("ae9064")
const SPREAD_WIDTH: float = 720.0

var notes: RichTextLabel
var facts: VBoxContainer
var _spread: BoxContainer
var _records: VBoxContainer
var _count: Label
var _fold: ColorRect
## Щелчок по имени в записи — карточка человека в «Людях» (#337; ревью UX 17.12, N12).
signal person_opened(meta: String)
const PERSON_LINK: String = "who:"
const LINK_COLOR: String = "#5a2f14"

## Показать давние зацепки целиком (ссылка «и ещё N — давние»).
var show_old_leads: bool = false
## Имя → код тех, у кого есть карточка, — на один refresh.
var _cards: Dictionary = {}


func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_theme_stylebox_override("panel", page_style())
	draw.connect(func() -> void:
		Print.leaf_page(self)
		var w: float = minf(size.x * 0.46, size.y * 1.1)
		Print.seal(self, Vector2(size.x * 0.71, size.y * 0.62), w, Color("4a281431")))
	var bar: VScrollBar = get_v_scroll_bar()
	var track: StyleBoxFlat = StyleBoxFlat.new()
	track.bg_color = Color("d7c29c")
	track.set_content_margin_all(4)
	bar.add_theme_stylebox_override("scroll", track)
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var thumb: StyleBoxFlat = StyleBoxFlat.new()
		thumb.bg_color = Color("92714e") if state == "grabber" else OCHRE
		thumb.set_content_margin_all(4)
		bar.add_theme_stylebox_override(state, thumb)
	_spread = BoxContainer.new()
	_spread.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spread.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_spread.add_theme_constant_override("separation", 20)
	add_child(_spread)
	notes = entry()
	notes.add_theme_constant_override("line_separation", 5)
	_spread.add_child(notes)
	_fold = ColorRect.new()
	_fold.color = RULE
	_fold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fold.custom_minimum_size = Vector2.ONE
	_spread.add_child(_fold)
	_records = VBoxContainer.new()
	_records.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_records.size_flags_stretch_ratio = 1.65
	_spread.add_child(_records)
	_count = Label.new()
	_count.add_theme_font_override("font", Lettering.BOLD)
	_count.add_theme_font_size_override("font_size", Lettering.HEAD)
	_count.add_theme_color_override("font_color", INK)
	_records.add_child(_count)
	facts = VBoxContainer.new()
	facts.add_theme_constant_override("separation", 5)
	_records.add_child(facts)
	resized.connect(_layout)


func set_count(count: int, has_forgotten: bool) -> void:
	_count.text = "Записи  ·  %d" % count
	_count.visible = count > 0
	_records.visible = count > 0 or has_forgotten
	_fold.visible = _records.visible


func _layout() -> void:
	_spread.vertical = size.x < SPREAD_WIDTH
	for row: Node in facts.get_children():
		var portrait: TextureRect = row.get_node_or_null("Portrait") as TextureRect
		if portrait != null:
			portrait.visible = not _spread.vertical


## Записи памяти (вынесено из hud.gd, #198): что нового в этой жизни, зацепки, поручение, цепочки,
## недослышанное, факты по разделам и забытое при срыве. Только читает Head. Вернёт true, если
## записей почти нет — окно журнала тогда узкое.
func refresh() -> bool:
	for variant: String in ["normal", "bold", "italics"]:
		notes.add_theme_font_size_override(variant + "_font_size", Settings.reading_size(17))
	_cards = people_with_cards()
	var leads: Array[Dictionary] = Knowledge.open_leads(0)
	var t: String = "[i]"
	if LifeWords.new_fragment(Head.total_lives):
		t += "В этой жизни я запомнил обрывок"
		t += " и узнал новое.\n" if Head.saw_new_this_life() else ". Для открытия нужна вся фраза.\n"
	elif Head.saw_new_this_life():
		t += "В этой жизни я уже узнал новое\n"
	elif not Head.fragments.is_empty():
		t += "В этой жизни пока без открытий\n"
	elif leads.is_empty():
		t += "Здесь запишу то, что узнаю в этой жизни.\n"
	t += "[/i]"
	var mark: String = LifeWords.return_mark()
	if mark != "":
		t += "[i]%s[/i]\n" % mark
	if not leads.is_empty():
		t += section(Hud.LEAD_MARK + " Зацепки") + "\n"
	for i: int in range(leads.size()):
		if i == Knowledge.MAX_LEADS_SHOWN:
			var more: String = "и ещё %d — давние" % (leads.size() - i)
			t += "[url=old_leads]%s[/url]\n" % ("свернуть давние" if show_old_leads else more)
			if not show_old_leads:
				break
		t += "• %s\n" % lead_line(leads[i], _cards)
	var e: Dictionary = Errands.current()
	if not e.is_empty():
		t += section("Поручение") + " · %s (%s)\n" % [str(e["text"]).replace("[", "[lb]"), _errand_status()]
	# Цепочки (раздел 11): «звено → звено → …» — что Ной видел цепью, без пометки «факт».
	if not Head.chains.is_empty():
		t += section("Цепочки") + "\n"
		for c: Variant in Head.chains:
			t += "• %s\n" % Knowledge.chain_line(c).replace("[", "[lb]")
	var unfinished: Array[String] = Knowledge.unfinished_lines()
	if not unfinished.is_empty():
		t += section("Недослышанное") + "\n"
		for phrase: String in unfinished:
			t += "• %s\n" % phrase.replace("[", "[lb]")
	set_count(Head.facts.size(), not Head.forgotten.is_empty())
	var compact: bool = Head.facts.is_empty() and Head.chains.is_empty() and unfinished.is_empty() \
			and Head.forgotten.is_empty() and not show_old_leads
	notes.text = t.replace("[i][/i]", "").strip_edges(true, false)  # пустая первая строка не оставляет дыру
	for c: Node in facts.get_children():
		facts.remove_child(c)
		c.queue_free()
	# Новое — в начале каждого раздела. Внутри обеих групп сохраняется порядок открытия.
	var groups: Dictionary = {}
	for i: int in range(Head.facts.size()):
		var category: String = ArcData.fact_category(Head.facts[i])
		if not groups.has(category):
			groups[category] = []
		groups[category].append(i)
	for category: String in groups:
		facts.add_child(heading(LifeWords.category(category), category))
		for fresh: bool in [true, false]:
			for i: int in groups[category]:
				if (i >= Head.facts_at_life_start) == fresh:
					_add_fact_row(i, fresh)
	# Забытое при срыве (#118): размытые записи — почти не видно, что там было. Не клякса: клякса —
	# только испорченная запись (один знак — один смысл).
	if not Head.forgotten.is_empty():
		facts.add_child(heading("Забытое"))
		for f: String in Head.forgotten:
			var faded: RichTextLabel = entry()
			faded.text = "[i]%s[/i]" % LifeWords.fact_line(f)
			faded.modulate = Color(1, 1, 1, 0.22)
			facts.add_child(faded)
	return compact


func _add_fact_row(i: int, is_new: bool) -> void:
	var f: String = Head.facts[i]
	var row: HBoxContainer = HBoxContainer.new()
	var line: RichTextLabel = entry()
	var fresh: String = ("[color=#853b20][b]Новое · [/b][/color]" if fresh_mark() == "" else fresh_mark()) \
			if is_new else ""
	line.text = fresh + (LifeWords.fact_line(f) if Head.corrupted.has(f) else link_names(LifeWords.fact_line(f), _cards))
	line.meta_clicked.connect(func(meta: Variant) -> void: person_opened.emit(str(meta)))
	row.add_child(line)
	if Head.corrupted.has(f):
		# Неуверенная запись: размазанная клякса у строки.
		var blot: TextureRect = TextureRect.new()
		blot.texture = CardArt.blot_texture("smear", i)
		blot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		blot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		blot.custom_minimum_size = Vector2(46, 22)
		blot.modulate = INK
		row.add_child(blot)
	elif ArcData.fact_category(f) == "routine":
		illustrate(row, f)
	facts.add_child(row)


## Значок новой записи вместо слова «Новое» (#109; ui_icons.json → fresh), слово — подсказкой.
static func fresh_mark() -> String:
	var tex: Texture2D = UiArt.glyph_texture(str(UiArt.data().get("fresh", "")))
	if tex == null:
		return ""
	var s: int = UiArt.px("memory")
	return "[hint=Новое][color=#853b20][img=%dx%d]%s[/img][/color][/hint] " % [s, s, tex.resource_path]


## Имена тех, у кого есть карточка в «Людях», — ссылками на неё. Испорченную запись не трогаем:
## ссылка выдала бы имя под кляксой.
static func link_names(line: String, cards: Dictionary) -> String:
	var out: String = line
	var names: Array = cards.keys()
	names.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a).length() > str(b).length())
	for n: Variant in names:
		var at: int = out.find(str(n))
		if at < 0 or out.substr(0, at).count("[url=") > out.substr(0, at).count("[/url]"):
			continue
		out = out.substr(0, at) + "[url=%s%s][color=%s][u]%s[/u][/color][/url]" % [PERSON_LINK, cards[n], LINK_COLOR, n] \
				+ out.substr(at + str(n).length())
	return out


## Имя → код для всех, у кого есть карточка (безымянные виды — без ссылки).
static func people_with_cards() -> Dictionary:
	var out: Dictionary = {}
	for card: Dictionary in Faces.cards():
		var subject: String = str(card["subject"])
		var shown: String = str(card.get("name", ""))
		if ArcData.npcs().has(subject) and shown != "" and shown != subject:
			out[shown] = subject
	return out


## Зацепка в журнале; связана с человеком, у которого есть карточка (leads.json → who), — ссылкой на неё.
static func lead_line(lead: Dictionary, cards: Dictionary) -> String:
	var text: String = str(lead["text"]).replace("[", "[lb]")
	var who: String = str(lead.get("who", ""))
	if who != "" and cards.values().has(who):
		return "[url=%s%s][color=%s]%s[/color][/url]" % [PERSON_LINK, who, LINK_COLOR, text]
	return link_names(text, cards)


func _errand_status() -> String:
	return str({"active": "идёт", "done": "сделано", "abandoned": "брошено"}.get(str(WorldState.errand.get("status", "")), ""))


static func section(title: String) -> String:
	return "\n[color=#%s][font_size=%d][b]%s[/b][/font_size][/color]" % [OCHRE.to_html(false), Settings.reading_size(Lettering.HEAD), title]


static func entry() -> RichTextLabel:
	var line: RichTextLabel = RichTextLabel.new()
	line.bbcode_enabled = true
	line.fit_content = true
	line.scroll_active = false
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_theme_color_override("default_color", INK)
	line.add_theme_constant_override("line_separation", 3)
	for variant: String in ["normal", "bold", "italics"]:
		line.add_theme_font_size_override(variant + "_font_size", Settings.reading_size(17))
	return line


## Лист журнала (#109): пергамент art/ui/journal_page.png вместо заливки; нет файла — заливка.
static func page_style() -> StyleBox:
	var tex: Texture2D = UiArt.page_texture()
	var paper: StyleBox
	if tex != null:
		var sheet: StyleBoxTexture = StyleBoxTexture.new()
		sheet.texture = tex
		# Только середина листа, без рваных краёв: на короткой странице края сплющивались в полосу (#85).
		var inner: Vector2 = tex.get_size() * 0.08
		sheet.region_rect = Rect2(inner, tex.get_size() - inner * 2.0)
		sheet.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		sheet.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		paper = sheet
	else:
		var flat: StyleBoxFlat = StyleBoxFlat.new()
		flat.bg_color = PAPER
		flat.set_border_width_all(1)
		flat.border_color = RULE
		paper = flat
	paper.set_content_margin_all(15)
	paper.content_margin_left = 24
	paper.content_margin_right = 24
	return paper


## Заголовок раздела; category — значок раздела «Памяти» рядом с подписью (ui_icons.json → memory).
static func heading(text: String, category: String = "") -> Label:
	var title: Label = Label.new()
	title.text = text
	title.add_theme_color_override("font_color", OCHRE)
	title.add_theme_font_override("font", Lettering.BOLD)
	title.add_theme_font_size_override("font_size", Lettering.HEAD)
	var rule: StyleBoxFlat = StyleBoxFlat.new()
	rule.draw_center = false
	rule.border_color = RULE
	rule.border_width_top = 1
	rule.content_margin_top = 3
	title.add_theme_stylebox_override("normal", rule)
	var code: String = UiArt.glyph_for("memory", category) if category != "" else ""
	var glyph: Texture2D = UiArt.light_glyph(code) if code != "" and UiArt.glyph_texture(code) != null else null
	if glyph != null:
		UiArt.set_label_textures(title, [glyph] as Array[Texture2D], UiArt.px("memory"), false)
		(title.get_child(0) as TextureRect).modulate = OCHRE
	return title


## Только уже знакомое лицо, прямо названное в открытом распорядке.
## Не восстанавливаем имя по скрытым данным, если запись испорчена.
func illustrate(row: HBoxContainer, id: String) -> void:
	for fact: Dictionary in ArcData.facts():
		if fact["id"] != id:
			continue
		var who: String = str(fact.get("routine_of", ""))
		if who.is_empty() or not Head.faces.has(who) or not ArcData.npcs().has(who) \
				or ArcData.npc_name(who).is_empty() or not str(fact.get("text", "")).contains(ArcData.npc_name(who)):
			return
		var texture: Texture2D = Portraits.texture(who, "calm")
		if texture == null:
			return
		var face: TextureRect = TextureRect.new()
		face.name = "Portrait"
		face.texture = texture
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.custom_minimum_size = Vector2(44, 55)
		face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		face.visible = not _spread.vertical
		row.add_child(face)
		return
