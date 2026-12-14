extends HFlowContainer
## Одна ячейка на участника. Порядок и пропуск выбывших определяет Combat.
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
		add_child(marks)
		resized.connect(_place_marks)

	func refresh(entry: Dictionary) -> void:
		var uid: String = str(entry["uid"])
		var who: String
		var expression: String = "calm"
		var halves: int
		if uid == Combat.NOAH:
			who = "noah"
			expression = str(Development.stage()["id"])
			halves = Combat.NOAH_WOUNDS_MAX - WorldState.noah_wounds
		else:
			var unit: Dictionary = WorldState.combat["units"][uid]
			who = str(unit.get("npc", ""))
			halves = (int(unit["wounds_max"]) - int(unit["wounds"])) * Combat.WOUND_HALVES
		halves = maxi(0, halves)
		var key: String = who + "/" + expression
		if key != _portrait:
			_portrait = key
			face.texture = Hud.portrait_texture(who, expression) if who != "" else null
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
			var ink: Color = Color("e8e2d0") if side == Combat.CAMP else Color("efa28c")
			title.add_theme_color_override("font_color", ink)
			frame.border_color = Color("ffdb88") if state == "now" else ink
			frame.set_border_width_all(2 if state == "now" else 1)
			modulate = Color("a69e95") if state == "done" else Color.WHITE
		var hint: String = "%s\nОсталось ран: %s" % [fighter_name, Hud.wounds_text(halves)]
		if tooltip_text != hint:
			tooltip_text = hint
		var count: int = ceili(float(halves) / Combat.WOUND_HALVES)
		var half: bool = halves % Combat.WOUND_HALVES != 0
		if count != marks.count or half != marks.half_last or marks.drops != Settings.wound_drops:
			marks.show_at(Rect2(), count, Settings.wound_drops, half)
			custom_minimum_size.x = maxf(48, WoundMarks.spacing(marks.drops) * count + 8)
			_place_marks()

	func _place_marks() -> void:
		marks.position = Vector2(roundf(size.x * 0.5), size.y - 13)


func _init() -> void:
	alignment = FlowContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("h_separation", 7)


func refresh(entries: Array[Dictionary]) -> void:
	while get_child_count() > entries.size():
		get_child(-1).free()
	var marked_next: bool = false
	for i: int in range(entries.size()):
		if i == get_child_count():
			var group: HBoxContainer = HBoxContainer.new()
			group.mouse_filter = Control.MOUSE_FILTER_IGNORE
			group.add_child(CombatHud._text(15))
			group.add_child(Fighter.new())
			add_child(group)
		var row: HBoxContainer = get_child(i)
		var prefix: Label = row.get_child(0)
		var fighter: Fighter = row.get_child(1)
		var state: String = str(entries[i]["state"])
		prefix.visible = state == "now" or (state == "next" and not marked_next)
		prefix.text = "▸" if state == "now" else "Далее"
		marked_next = marked_next or state == "next"
		fighter.refresh(entries[i])
