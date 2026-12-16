class_name MemoryPage
extends ScrollContainer
## «Память»: одна прокрутка для обеих страниц. В узком окне записи идут за зацепками.
const PAPER: Color = Color("ecdbb9")
const INK: Color = Color("302319")
const OCHRE: Color = Color("78401e")
const RULE: Color = Color("ae9064")
const SPREAD_WIDTH: float = 720.0

var notes: RichTextLabel
var facts: VBoxContainer
var _spread: BoxContainer
var _records: VBoxContainer
var _count: Label
var _fold: ColorRect


func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var paper: StyleBoxFlat = StyleBoxFlat.new()
	paper.bg_color = PAPER
	paper.set_content_margin_all(15)
	paper.content_margin_left = 24
	paper.content_margin_right = 24
	paper.set_border_width_all(1)
	paper.border_color = RULE
	add_theme_stylebox_override("panel", paper)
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
	_count.add_theme_font_size_override("font_size", 22)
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


static func section(title: String) -> String:
	return "\n[color=#%s][font_size=19][b]%s[/b][/font_size][/color]" % [OCHRE.to_html(false), title]


static func entry() -> RichTextLabel:
	var line: RichTextLabel = RichTextLabel.new()
	line.bbcode_enabled = true
	line.fit_content = true
	line.scroll_active = false
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_theme_color_override("default_color", INK)
	line.add_theme_constant_override("line_separation", 3)
	for variant: String in ["normal", "bold", "italics"]:
		line.add_theme_font_size_override(variant + "_font_size", 17)
	return line


static func heading(text: String) -> Label:
	var title: Label = Label.new()
	title.text = text
	title.add_theme_color_override("font_color", OCHRE)
	title.add_theme_font_size_override("font_size", 19)
	var rule: StyleBoxFlat = StyleBoxFlat.new()
	rule.draw_center = false
	rule.border_color = RULE
	rule.border_width_top = 1
	rule.content_margin_top = 3
	title.add_theme_stylebox_override("normal", rule)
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
		var texture: Texture2D = Hud.portrait_texture(who, "calm")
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
