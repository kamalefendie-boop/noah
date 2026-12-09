class_name Hud
extends CanvasLayer
## Интерфейс поверх лагеря: кнопки на месте, вещи, журнал, разговор, бой и мини-игра,
## выбор навыка, срыв, конец игры. Только читает WorldState/Head и шлёт команды в World.

signal command(cmd: String)
## Выбор на экране итога арки: "next" — следующая арка, "new_game" — новое прохождение,
## "save_path" — (отладка) записать эту жизнь как путь к исходу.
signal arc_choice(choice: String)

const FONT: int = 16
## Режим отладки (F3): подписи, журнал событий, счётчики. Игрок видит его выключенным.
static var debug: bool = false

var buttons_box: HBoxContainer
var inventory: Label
var journal: PanelContainer
var journal_text: RichTextLabel
var journal_facts: VBoxContainer
var dialogue: PanelContainer
var dialogue_text: RichTextLabel
var dialogue_options: VBoxContainer
var dialogue_portrait: TextureRect
var dialogue_portrait_stub: Label
var dialogue_name: Label
## История разговора (только интерфейс): строки BBCode.
var _history: Array[String] = []
var _dialogue_font: SystemFont
var combat_bar: Label
var minigame: PanelContainer
var minigame_bar: ColorRect
var minigame_zone: ColorRect
var minigame_precise: ColorRect
var minigame_marker: ColorRect
var skill_panel: PanelContainer
var skill_box: VBoxContainer
var overlay: ColorRect
var overlay_text: Label
## Экран итога арки.
var arc_end_panel: ColorRect
var _arc_end_box: VBoxContainer

var _buttons: Array[Dictionary] = []
var _picked: Array[String] = []
## Мини-игра: цель, часть тела, ширина зоны, положение бегунка.
var _mg_target: String = ""
var _mg_part: String = "body"
var _mg_zone: float = 0.0
var _mg_t: float = 0.0
## Показ срыва: [{text}], текущий номер, время.
var _moments: Array = []
var _moment_i: int = -1
var _moment_left: float = 0.0
var _game_over: bool = false


func _ready() -> void:
	buttons_box = HBoxContainer.new()
	buttons_box.anchor_left = 0.5
	buttons_box.anchor_right = 0.5
	buttons_box.anchor_top = 1.0
	buttons_box.anchor_bottom = 1.0
	buttons_box.offset_left = -360
	buttons_box.offset_right = 360
	buttons_box.offset_top = -96
	buttons_box.offset_bottom = -56
	buttons_box.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons_box.add_theme_constant_override("separation", 10)
	add_child(buttons_box)

	inventory = _label(FONT)
	inventory.anchor_left = 0.5
	inventory.anchor_right = 0.5
	inventory.anchor_top = 1.0
	inventory.anchor_bottom = 1.0
	inventory.offset_left = -360
	inventory.offset_right = 360
	inventory.offset_top = -40
	inventory.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(inventory)

	combat_bar = _label(18)
	combat_bar.anchor_left = 0.5
	combat_bar.anchor_right = 0.5
	combat_bar.offset_left = -360
	combat_bar.offset_right = 360
	combat_bar.offset_top = 8
	combat_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combat_bar.add_theme_color_override("font_color", Color(1.0, 0.7, 0.6))
	add_child(combat_bar)

	journal = _panel(Vector2(0.18, 0.08), Vector2(0.82, 0.88))
	var jv: VBoxContainer = VBoxContainer.new()
	journal.add_child(jv)
	journal_text = RichTextLabel.new()
	journal_text.bbcode_enabled = true
	journal_text.fit_content = true
	journal_text.add_theme_font_size_override("normal_font_size", FONT)
	jv.add_child(journal_text)
	var hint: Label = _label(14)
	hint.text = "Отметь два факта и нажми «Связать». J — закрыть."
	jv.add_child(hint)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	jv.add_child(scroll)
	journal_facts = VBoxContainer.new()
	journal_facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(journal_facts)
	var link: Button = Button.new()
	link.text = "Связать"
	link.pressed.connect(_on_link)
	jv.add_child(link)
	journal.visible = false

	_build_dialogue()
	_build_arc_end()

	minigame = _panel(Vector2(0.3, 0.42), Vector2(0.7, 0.56))
	var mv: VBoxContainer = VBoxContainer.new()
	minigame.add_child(mv)
	var ml: Label = _label(15)
	ml.text = "Бросок: останови бегунок в светлой зоне (пробел или клик). Центр — точный бросок."
	ml.autowrap_mode = TextServer.AUTOWRAP_WORD
	mv.add_child(ml)
	minigame_bar = ColorRect.new()
	minigame_bar.color = Color(0.15, 0.15, 0.17)
	minigame_bar.custom_minimum_size = Vector2(0, 26)
	mv.add_child(minigame_bar)
	minigame_zone = ColorRect.new()
	minigame_zone.color = Color(0.6, 0.6, 0.55)
	minigame_bar.add_child(minigame_zone)
	minigame_precise = ColorRect.new()
	minigame_precise.color = Color(0.95, 0.9, 0.6)
	minigame_bar.add_child(minigame_precise)
	minigame_marker = ColorRect.new()
	minigame_marker.color = Color(1, 0.3, 0.25)
	minigame_bar.add_child(minigame_marker)
	minigame.visible = false

	skill_panel = _panel(Vector2(0.35, 0.3), Vector2(0.65, 0.6))
	skill_box = VBoxContainer.new()
	skill_panel.add_child(skill_box)
	skill_panel.visible = false

	overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.92)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	overlay_text = _label(24)
	overlay_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	overlay_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	overlay.add_child(overlay_text)
	overlay.visible = false


func _label(size: int) -> Label:
	var l: Label = Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	return l


func _panel(from: Vector2, to: Vector2) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.anchor_left = from.x
	p.anchor_top = from.y
	p.anchor_right = to.x
	p.anchor_bottom = to.y
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.09, 0.94)
	sb.set_content_margin_all(14)
	sb.set_corner_radius_all(4)
	p.add_theme_stylebox_override("panel", sb)
	add_child(p)
	return p


## Нужна ли пауза часов (журнал, мини-игра, выбор навыка, показ срыва).
func wants_pause() -> bool:
	return journal.visible or minigame.visible or skill_panel.visible or overlay.visible \
			or arc_end_panel.visible


func is_modal() -> bool:
	return wants_pause() or dialogue.visible


# --- обновление -----------------------------------------------------------

func refresh() -> void:
	_refresh_buttons()
	_refresh_inventory()
	_refresh_dialogue()
	_refresh_combat()
	_refresh_skills()
	if journal.visible:
		_refresh_journal()


func _refresh_buttons() -> void:
	var list: Array[Dictionary] = []
	if not Dialogues.is_open() and WorldState.combat.is_empty():
		list.append_array(Dialogues.available())
		for a: Dictionary in Actions.available():
			list.append(a)
	list = list.slice(0, Actions.MAX_BUTTONS)
	var same: bool = list.size() == _buttons.size()
	if same:
		for i: int in range(list.size()):
			if list[i]["id"] != _buttons[i]["id"] or list[i]["label"] != _buttons[i]["label"]:
				same = false
	if same:
		return
	_buttons = list
	for c: Node in buttons_box.get_children():
		c.queue_free()
	for i: int in range(list.size()):
		var b: Button = Button.new()
		b.text = "%d  %s" % [i + 1, list[i]["label"]]
		b.add_theme_font_size_override("font_size", FONT)
		var id: String = str(list[i]["id"])
		b.pressed.connect(func() -> void: press_button_id(id))
		buttons_box.add_child(b)


func press_button(index: int) -> void:
	if index < _buttons.size():
		press_button_id(str(_buttons[index]["id"]))


func press_button_id(id: String) -> void:
	command.emit(id if id.begins_with("talk:") else "action:" + id)


func _refresh_inventory() -> void:
	var hands: String = str(WorldState.items["hands"])
	var pockets: Array[String] = []
	for it: Variant in WorldState.items["pockets"]:
		pockets.append(ArcData.item_name(str(it)))
	var busy: String = ""
	if WorldState.busy_action != "":
		busy = "  ·  занят: %s" % Actions.label_of(WorldState.busy_action)
	var modes: Array[String] = []
	if WorldState.hidden:
		modes.append("в укрытии")
	if WorldState.eavesdrop:
		modes.append("подслушивает")
	if WorldState.follow != "":
		modes.append("следит: " + ArcData.npc_name(WorldState.follow))
	inventory.text = "Руки: %s  ·  Карманы: %s  ·  Ножи: %d  ·  Раны: %d%s%s" % [
		ArcData.item_name(hands) if hands != "" else "—",
		", ".join(pockets) if not pockets.is_empty() else "—",
		int(WorldState.items["knives"]), WorldState.noah_wounds, busy,
		"  ·  " + ", ".join(modes) if not modes.is_empty() else ""]


# --- журнал ---------------------------------------------------------------

func toggle_journal() -> void:
	journal.visible = not journal.visible
	_picked.clear()
	if journal.visible:
		_refresh_journal()


func _refresh_journal() -> void:
	var t: String = "[b]Журнал «Память»[/b]\n\n[b]Зацепки[/b]\n"
	var leads: Array[Dictionary] = Knowledge.open_leads()
	if leads.is_empty():
		t += "— нет —\n"
	for l: Dictionary in leads:
		t += "• %s\n" % l["text"]
	var e: Dictionary = Errands.current()
	if not e.is_empty():
		t += "\n[b]Поручение[/b]: %s (%s)\n" % [e["text"], _errand_status()]
	t += "\n[b]Факты[/b] (%d):" % Head.facts.size()
	journal_text.text = t
	for c: Node in journal_facts.get_children():
		c.queue_free()
	for f: String in Head.facts:
		var cb: CheckBox = CheckBox.new()
		var corrupted: String = "  (?)" if Head.corrupted.has(f) else ""
		cb.text = "[%s] %s%s" % [_category(ArcData.fact_category(f)), ArcData.fact_text(f), corrupted]
		cb.button_pressed = _picked.has(f)
		cb.toggled.connect(func(on: bool) -> void:
			if on and not _picked.has(f):
				_picked.append(f)
			elif not on:
				_picked.erase(f))
		journal_facts.add_child(cb)


func _category(c: String) -> String:
	return str({"fact": "факт", "secret": "тайна", "routine": "распорядок", "word": "слово", "guess": "догадка"}.get(c, c))


func _errand_status() -> String:
	return str({"active": "идёт", "done": "сделано", "abandoned": "брошено"}.get(str(WorldState.errand.get("status", "")), ""))


func _on_link() -> void:
	if _picked.size() == 2:
		command.emit("deduce:%s,%s" % [_picked[0], _picked[1]])
	_picked.clear()


# --- разговор -------------------------------------------------------------

const LEVER_NAMES: Dictionary = {"fact": "ФАКТ", "lie": "ЛОЖЬ", "favor": "УСЛУГА", "leverage": "РЫЧАГ"}
const COLOR_NPC: String = "#d9b779"
const COLOR_NOAH: String = "#9fb4c7"
const COLOR_HEARD: String = "#7d7a74"
const COLOR_TEXT: String = "#e8e2d6"


## Окно разговора как в Disco Elysium: колонка справа, портрет, история реплик, ответы.
func _build_dialogue() -> void:
	_dialogue_font = SystemFont.new()
	_dialogue_font.font_names = PackedStringArray(["Georgia", "Cambria", "PT Serif", "Times New Roman", "Liberation Serif", "DejaVu Serif"])
	dialogue = PanelContainer.new()
	dialogue.anchor_left = 0.64
	dialogue.anchor_right = 1.0
	dialogue.anchor_top = 0.0
	dialogue.anchor_bottom = 1.0
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.05, 0.045, 1.0)
	sb.border_color = Color(0.45, 0.38, 0.27)
	sb.border_width_left = 2
	sb.content_margin_left = 26
	sb.content_margin_right = 22
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	dialogue.add_theme_stylebox_override("panel", sb)
	add_child(dialogue)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	dialogue.add_child(col)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	col.add_child(head)
	var frame: PanelContainer = PanelContainer.new()
	frame.custom_minimum_size = Vector2(168, 236)
	var fsb: StyleBoxFlat = StyleBoxFlat.new()
	fsb.bg_color = Color(0.12, 0.11, 0.1)
	fsb.border_color = Color(0.45, 0.38, 0.27)
	fsb.set_border_width_all(1)
	frame.add_theme_stylebox_override("panel", fsb)
	head.add_child(frame)
	dialogue_portrait = TextureRect.new()
	dialogue_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dialogue_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(dialogue_portrait)
	dialogue_portrait_stub = Label.new()
	dialogue_portrait_stub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialogue_portrait_stub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dialogue_portrait_stub.add_theme_font_override("font", _dialogue_font)
	dialogue_portrait_stub.add_theme_font_size_override("font_size", 54)
	dialogue_portrait_stub.add_theme_color_override("font_color", Color(0.85, 0.72, 0.48))
	frame.add_child(dialogue_portrait_stub)
	dialogue_name = Label.new()
	dialogue_name.add_theme_font_override("font", _dialogue_font)
	dialogue_name.add_theme_font_size_override("font_size", 22)
	dialogue_name.add_theme_color_override("font_color", Color(0.85, 0.72, 0.48))
	dialogue_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(dialogue_name)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	dialogue_text = RichTextLabel.new()
	dialogue_text.bbcode_enabled = true
	dialogue_text.fit_content = true
	dialogue_text.scroll_following = true
	dialogue_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialogue_text.add_theme_font_override("normal_font", _dialogue_font)
	dialogue_text.add_theme_font_override("bold_font", _dialogue_font)
	dialogue_text.add_theme_font_size_override("normal_font_size", 18)
	dialogue_text.add_theme_font_size_override("bold_font_size", 18)
	dialogue_text.add_theme_constant_override("line_separation", 6)
	scroll.add_child(dialogue_text)
	var sep: HSeparator = HSeparator.new()
	col.add_child(sep)
	dialogue_options = VBoxContainer.new()
	dialogue_options.add_theme_constant_override("separation", 4)
	col.add_child(dialogue_options)
	dialogue.visible = false
	Dialogues.node_shown.connect(func(_d: String, _n: String) -> void: _append_node())
	Dialogues.closed.connect(func() -> void: _history.clear())


## Портрет: res://art/portraits/<код>/<выражение>.png. Выражение — из тега реплики [#mood=…],
## иначе по состоянию: зол или подозревает — angry, насторожен — wary, пьян — drunk, иначе calm.
## Нет такого файла — calm; нет и его — буква-заглушка.
func _portrait(who: String, mood: String) -> String:
	var expr: String = mood
	if expr == "":
		expr = "calm"
		if str(WorldState.npc_state(who, "mood")) == "angry" or int(WorldState.npc_state(who, "suspicion")) >= 2:
			expr = "angry"
		elif int(WorldState.npc_state(who, "suspicion")) == 1 or int(WorldState.npc_state(who, "alert")) == 1:
			expr = "wary"
		elif int(WorldState.npc_state(who, "drunk")) >= 1:
			expr = "drunk"
	var tex: Texture2D = portrait_texture(who, expr)
	dialogue_portrait.texture = tex
	dialogue_portrait_stub.visible = tex == null
	dialogue_portrait_stub.text = ArcData.npc_name(who).substr(0, 1)
	return expr


static func portrait_texture(who: String, expr: String) -> Texture2D:
	for e: String in [expr, "calm"]:
		for ext: String in ["png", "jpg", "webp"]:
			var path: String = "res://art/portraits/%s/%s.%s" % [who, e, ext]
			if ResourceLoader.exists(path):
				return load(path)
	return null


func _speaker(who: String) -> String:
	return "НОЙ" if who == "noah" else ArcData.npc_name(who).to_upper()


func _append_node() -> void:
	for l: Dictionary in Dialogues.current_lines():
		var heard: bool = not Dialogues.fresh_keys.has(l["key"])
		var color: String = COLOR_NOAH if l["who"] == "noah" else COLOR_NPC
		var text_color: String = COLOR_HEARD if heard else COLOR_TEXT
		_history.append("[color=%s]%s[/color] [color=#6e675d]—[/color] [color=%s]%s[/color]" % [
				COLOR_HEARD if heard else color, _speaker(str(l["who"])), text_color, l["text"]])


func _refresh_dialogue() -> void:
	var was_open: bool = dialogue.visible
	dialogue.visible = Dialogues.is_open()
	inventory.visible = not dialogue.visible
	if not dialogue.visible:
		return
	var d: Dictionary = WorldState.dialogue
	var who: String = str(Dialogues.dialogues[d["id"]]["who"])
	if not was_open and _history.is_empty():
		_append_node()  # открыли после загрузки — показать текущий узел
	var last_mood: String = ""
	for l: Dictionary in Dialogues.current_lines():
		if l["who"] == who and str(l["mood"]) != "":
			last_mood = str(l["mood"])
	var expr: String = _portrait(who, last_mood)
	# Подпись под именем не спорит с лицом: подозрение важнее, иначе — настроение портрета.
	var suspicion: Array[String] = ["", "насторожен", "подозревает", "не верит ни слову"]
	var faces: Dictionary = {"calm": "спокоен", "wary": "насторожен", "angry": "зол", "afraid": "напуган", "drunk": "пьян"}
	var caption: String = suspicion[clampi(int(WorldState.npc_state(who, "suspicion")), 0, 3)]
	if caption == "":
		caption = str(faces.get(expr, ""))
	dialogue_name.text = "%s\n%s" % [ArcData.npc_name(who), caption]
	dialogue_text.text = "\n\n".join(_history)
	for c: Node in dialogue_options.get_children():
		c.queue_free()
	var opts: Array[Dictionary] = Dialogues.options()
	for i: int in range(opts.size()):
		var o: Dictionary = opts[i]
		var b: Button = Button.new()
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD
		b.add_theme_font_override("font", _dialogue_font)
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_color_override("font_color", Color(0.78, 0.36, 0.28))
		b.add_theme_color_override("font_hover_color", Color(1.0, 0.62, 0.45))
		var lever: String = ""
		if LEVER_NAMES.has(str(o["type"])):
			lever = "[%s] " % LEVER_NAMES[str(o["type"])]
		var risk: String = "  — рискованно" if bool(o["risky"]) else ""
		b.text = "%d. %s%s%s" % [i + 1, lever, o["text"], risk]
		var oid: String = str(o["id"])
		var said: String = str(o["text"])
		b.pressed.connect(func() -> void: _choose(oid, said))
		dialogue_options.add_child(b)


func _choose(oid: String, text: String) -> void:
	if text != "…":
		_history.append("[color=%s]НОЙ[/color] [color=#6e675d]—[/color] [color=#b8b2a6]%s[/color]" % [COLOR_NOAH, text])
	command.emit("say:" + oid)


func say_option(index: int) -> void:
	var opts: Array[Dictionary] = Dialogues.options()
	if index < opts.size():
		_choose(str(opts[index]["id"]), str(opts[index]["text"]))


# --- бой ------------------------------------------------------------------

func _refresh_combat() -> void:
	if WorldState.combat.is_empty():
		combat_bar.text = ""
		return
	var c: Dictionary = WorldState.combat
	var phase: String = "твой ход: клик по клетке — шаг, по врагу — нож; пробел — конец хода" if Combat.is_noah_turn() else "ход врагов…"
	combat_bar.text = "Бой · ход %d · шагов %d · действие %s · ножей %d · ран %d/%d\n%s" % [
		int(c["turn"]), int(c["moves"]), "потрачено" if bool(c["acted"]) else "есть",
		int(WorldState.items["knives"]), WorldState.noah_wounds, Combat.NOAH_WOUNDS_MAX, phase]


## Бросок: без брони — сразу; по броне — мини-игра; нет зоны — нож не пробьёт.
func throw_at(uid: String, part: String) -> void:
	var zone: float = Combat.throw_zone(uid)
	if zone < 0.0:
		command.emit("cthrow:%s,%s,auto" % [uid, part])
		return
	_mg_target = uid
	_mg_part = part
	_mg_zone = zone
	_mg_t = 0.0
	minigame.visible = true
	var w: float = 400.0
	minigame_bar.custom_minimum_size = Vector2(w, 26)
	minigame_zone.position = Vector2(w * (0.5 - zone / 2.0), 0)
	minigame_zone.size = Vector2(w * zone, 26)
	var pw: float = zone * Combat.PRECISE_SHARE
	minigame_precise.position = Vector2(w * (0.5 - pw / 2.0), 0)
	minigame_precise.size = Vector2(w * pw, 26)
	minigame_marker.size = Vector2(4, 26)


func stop_minigame() -> void:
	if not minigame.visible:
		return
	minigame.visible = false
	var pos: float = 0.5 + 0.5 * sin(_mg_t * 4.0)
	var off: float = absf(pos - 0.5)
	var result: String = "miss"
	if _mg_zone > 0.0 and off <= _mg_zone * Combat.PRECISE_SHARE / 2.0:
		result = "precise"
	elif _mg_zone > 0.0 and off <= _mg_zone / 2.0:
		result = "hit"
	command.emit("cthrow:%s,%s,%s" % [_mg_target, _mg_part, result])


func _process(delta: float) -> void:
	if minigame.visible:
		_mg_t += delta
		var w: float = minigame_bar.size.x
		minigame_marker.position = Vector2((0.5 + 0.5 * sin(_mg_t * 4.0)) * w - 2.0, 0)
	if _moment_i >= 0:
		_moment_left -= delta
		if _moment_left <= 0.0:
			_next_moment()


# --- навыки, срыв, конец игры --------------------------------------------

func _refresh_skills() -> void:
	var show: bool = not Head.skill_offer.is_empty() and Head.skill_points > 0 and not overlay.visible
	if show == skill_panel.visible and (not show or skill_box.get_child_count() > 0):
		return
	skill_panel.visible = show
	for c: Node in skill_box.get_children():
		c.queue_free()
	if not show:
		return
	var title: Label = _label(18)
	title.text = "Новая смерть. Чему научиться? (очков: %d)" % Head.skill_points
	skill_box.add_child(title)
	for s: String in Head.skill_offer:
		var sd: Dictionary = Development.skills.get(s, {})
		var rank: int = Head.skill_rank(s)
		var ranks: Array = sd.get("ranks", [])
		var b: Button = Button.new()
		b.text = "%s → ступень %d: %s" % [sd.get("name", s), rank + 1, ranks[rank] if rank < ranks.size() else ""]
		b.pressed.connect(func() -> void: command.emit("skill:" + s))
		skill_box.add_child(b)
	var later: Button = Button.new()
	later.text = "Потом"
	later.pressed.connect(func() -> void:
		Head.skill_offer.clear()
		skill_panel.visible = false)
	skill_box.add_child(later)


func play_breakdown(moments: Array) -> void:
	_moments = moments
	_moment_i = -1
	overlay.visible = true
	_next_moment()


func _next_moment() -> void:
	_moment_i += 1
	if _moment_i >= _moments.size():
		_moment_i = -1
		overlay.visible = false
		return
	var m: Dictionary = _moments[_moment_i]
	overlay_text.text = "%s\n\n%s" % [Clock.format_step(int(m["at"])), m["text"]]
	_moment_left = 4.0


# --- итог арки ------------------------------------------------------------

func _build_arc_end() -> void:
	arc_end_panel = ColorRect.new()
	arc_end_panel.color = Color(0.04, 0.035, 0.03, 0.97)
	arc_end_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	arc_end_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(arc_end_panel)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	arc_end_panel.add_child(center)
	_arc_end_box = VBoxContainer.new()
	_arc_end_box.custom_minimum_size = Vector2(760, 0)
	_arc_end_box.add_theme_constant_override("separation", 12)
	center.add_child(_arc_end_box)
	arc_end_panel.visible = false


func _serif(text: String, size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(760, 0)
	l.add_theme_font_override("font", _dialogue_font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## Итог: исход, текст, эпилог по условиям, исходы арки (найденные — названием, остальные — силуэтом).
func show_arc_end(record: Dictionary) -> void:
	for c: Node in _arc_end_box.get_children():
		c.queue_free()
	var ink: Color = Color(0.88, 0.82, 0.7)
	_arc_end_box.add_child(_serif(ArcData.arc_title(str(record["arc"])), 17, Color(0.6, 0.55, 0.45)))
	_arc_end_box.add_child(_serif(str(record["title"]), 34, Color(0.92, 0.78, 0.5)))
	if str(record["text"]) != "":
		_arc_end_box.add_child(_serif(str(record["text"]), 20, ink))
	for line: Variant in record["epilogue"]:
		_arc_end_box.add_child(_serif(str(line), 19, Color(0.78, 0.74, 0.66)))
	_arc_end_box.add_child(HSeparator.new())
	_arc_end_box.add_child(_serif("Чем это могло кончиться", 15, Color(0.55, 0.5, 0.42)))
	for o: Dictionary in Outcomes.board(str(record["outcome"])):
		var text: String = str(o["title"]) if bool(o["found"]) else "· · · · · ·"
		var color: Color = Color(0.92, 0.78, 0.5) if bool(o["current"]) else (ink if bool(o["found"]) else Color(0.4, 0.37, 0.32))
		_arc_end_box.add_child(_serif(text, 18, color))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_arc_end_box.add_child(row)
	var go: Button = Button.new()
	go.text = "Дальше" if LoopManager.has_next_arc() else "Новое прохождение"
	go.pressed.connect(func() -> void: arc_choice.emit("next" if LoopManager.has_next_arc() else "new_game"))
	row.add_child(go)
	if debug:
		var rec: Button = Button.new()
		rec.text = "Сохранить путь (отладка)"
		rec.pressed.connect(func() -> void: arc_choice.emit("save_path"))
		row.add_child(rec)
	arc_end_panel.visible = true


func hide_arc_end() -> void:
	arc_end_panel.visible = false


func show_game_over() -> void:
	_game_over = true
	overlay.visible = true
	_moment_i = -1
	overlay_text.text = "Ной больше не может.\n\nСохранение стёрто. Нажми Enter, чтобы начать арку заново."


func is_game_over() -> bool:
	return _game_over


func clear_game_over() -> void:
	_game_over = false
	overlay.visible = false
