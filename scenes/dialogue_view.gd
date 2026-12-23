class_name DialogueView
extends PanelContainer
const Print = preload("res://scenes/engraving.gd")
## Окно разговора как в Disco Elysium (вынесено из hud.gd, #198): колонка справа, портрет, история
## реплик, ответы; в том же окне — предложение поймавшего (Catches). Только читает WorldState и
## Dialogues; выбор отдаёт командой мира через сигнал.

## Команда мира: say:<ответ> или bribe:<ответ>.
signal command(cmd: String)

const DialoguePanel = preload("res://scenes/dialogue_panel.gd")
const LEVER_NAMES: Dictionary = {"fact": "ФАКТ", "lie": "ЛОЖЬ", "favor": "УСЛУГА", "leverage": "СЛАБОСТЬ", "threaten": "СТРАХ"}
## Пометка жестокого ответа (#cruel, #cruel_of) в окне разговора.
const CRUEL_MARK: String = "ЖЕСТОКО"
const COLOR_NPC: String = "#d9b779"
const COLOR_NOAH: String = "#9fb4c7"
const COLOR_HEARD: String = DialoguePanel.HEARD_HEX
const COLOR_TEXT: String = "#e8e2d6"
const COLOR_CURRENT: String = "#fff1d2"
const COLOR_FAMILIAR: String = "#d7d4cc"
const COLOR_PAST: String = "#aba599"

var body: DialoguePanel
var text: RichTextLabel
var options: VBoxContainer
var portrait: TextureRect
var portrait_stub: Label
var speaker_name: Label
var _mood: Label
var _font: Font
## История разговора (только интерфейс): строки BBCode.
var history: Array[String] = []
var _current_lines: Array[Dictionary] = []
## Прошлый разговор кончился: следующий начинается с чистой колонки (#503).
var _ended: bool = false


func _init(font: Font) -> void:
	_font = font
	anchor_left = 0.64
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 1.0
	var sb: StyleBoxTexture = Print.plate("cover")
	sb.content_margin_left = 26
	sb.content_margin_right = 22
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	add_theme_stylebox_override("panel", sb)
	body = DialoguePanel.new()
	add_child(body)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	var frame: PanelContainer = PanelContainer.new()
	frame.custom_minimum_size = Vector2(132, 165)  # 4:5, как портреты для игры (480×600)
	var fsb: StyleBoxTexture = Print.plate("black", 4)
	frame.add_theme_stylebox_override("panel", fsb)
	head.add_child(frame)
	portrait = TextureRect.new()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(portrait)
	portrait_stub = Label.new()
	portrait_stub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portrait_stub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portrait_stub.add_theme_font_override("font", _font)
	portrait_stub.add_theme_font_size_override("font_size", 54)
	portrait_stub.add_theme_color_override("font_color", Color(0.85, 0.72, 0.48))
	frame.add_child(portrait_stub)
	var person: VBoxContainer = VBoxContainer.new()
	person.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	person.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(person)
	speaker_name = Label.new()
	speaker_name.add_theme_font_override("font", Lettering.TITLE)
	speaker_name.add_theme_font_size_override("font_size", Lettering.NAME)
	speaker_name.add_theme_color_override("font_color", DialoguePanel.GOLD)
	speaker_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	person.add_child(speaker_name)
	_mood = Label.new()
	_mood.add_theme_font_override("font", Lettering.ITALIC)
	_mood.add_theme_font_size_override("font_size", 17)
	_mood.add_theme_color_override("font_color", Color("d5c5a7"))
	_mood.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	person.add_child(_mood)
	text = RichTextLabel.new()
	text.bbcode_enabled = true
	text.scroll_following = true
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_override("normal_font", _font)
	text.add_theme_font_override("bold_font", Lettering.BOLD)
	text.add_theme_font_size_override("normal_font_size", 18)
	text.add_theme_font_size_override("bold_font_size", Lettering.SMALL)
	text.add_theme_constant_override("line_separation", 6)
	options = VBoxContainer.new()
	body.setup(head, text, options, _font)
	visible = false
	Dialogues.node_shown.connect(func(_d: String, _n: String) -> void: _append_node())
	Dialogues.closed.connect(func() -> void: _ended = true)
	LoopManager.world_restored.connect(func(info: Dictionary) -> void:
		if str(info["reason"]) in ["death", "next_arc", "new_game"]:
			history.clear()
			_current_lines.clear()
			text.clear())


## Портрет: Portraits.expression по тегу реплики и состоянию человека, файл — Portraits.texture;
## нет файла — буква-заглушка.
func _portrait(who: String, mood: String) -> String:
	var expr: String = Portraits.expression(who, mood)
	var tex: Texture2D = Portraits.texture(who, expr)
	portrait.texture = tex
	portrait_stub.visible = tex == null
	portrait_stub.text = ArcData.npc_name(who).substr(0, 1)
	return expr


func _speaker(who: String) -> String:
	return "НОЙ" if who == "noah" else ArcData.npc_name(who).to_upper()


func _remember_line(who: String, line: String) -> void:
	history.append("[color=%s][b]%s[/b][/color] [color=%s]— %s[/color]" % [
			COLOR_NOAH if who == "noah" else COLOR_NPC, _speaker(who), COLOR_PAST, line])


## Сказанное уходит в историю этого разговора. Говорят и третьи люди, поэтому строки подписаны.
func _archive_node() -> void:
	for line: Dictionary in _current_lines:
		_remember_line(line["who"], line["text"])
	_current_lines.clear()


func _append_node() -> void:
	if _ended:
		_ended = false
		history.clear()
		_current_lines.clear()
	_archive_node()
	_current_lines = Dialogues.current_lines()


func _transcript(who: String) -> String:
	var out: String = ""
	var previous: String = ""
	for line: Dictionary in _current_lines:
		var speaker: String = line["who"]
		if not out.is_empty():
			out += "\n" if previous == speaker else "\n\n"
		# Первый говорящий уже назван в шапке. После смены голоса подписываем и его.
		if speaker != previous and (speaker != who or previous != ""):
			out += "[color=%s][b]%s[/b] — [/color]" % [COLOR_NOAH if speaker == "noah" else COLOR_NPC, _speaker(speaker)]
		var color: String = COLOR_CURRENT if Dialogues.fresh_keys.has(line["key"]) else COLOR_FAMILIAR
		out += "[font_size=%d][color=%s]%s[/color][/font_size]" % [Settings.reading_size(20), color, line["text"]]
		previous = speaker
	# Длинную историю соединяем с репликой один раз, после оформления всех строк.
	var paragraphs: PackedStringArray = PackedStringArray(history)
	if not out.is_empty():
		paragraphs.append(out)
	return "\n\n".join(paragraphs)


func refresh() -> void:
	if text.get_theme_font_size("normal_font_size") != Settings.reading_size(18):
		text.add_theme_font_size_override("normal_font_size", Settings.reading_size(18))
		text.add_theme_font_size_override("bold_font_size", Settings.reading_size(Lettering.SMALL))
	var was_open: bool = visible
	if Catches.offer_open():
		_refresh_catch_offer()
		return
	visible = Dialogues.is_open()
	if not visible:
		return
	var d: Dictionary = WorldState.dialogue
	var who: String = str(Dialogues.dialogues[d["id"]]["who"])
	if not was_open and history.is_empty() and _current_lines.is_empty():
		_append_node()  # открыли после загрузки — показать текущий узел
	var last_mood: String = ""
	for l: Dictionary in Dialogues.current_lines():
		if l["who"] == who and str(l["mood"]) != "":
			last_mood = str(l["mood"])
	var expr: String = _portrait(who, last_mood)
	# Подпись под именем — настроение портрета (без чисел).
	var caption: String = mood_word(expr, bool((ArcData.npcs().get(who, {}) as Dictionary).get("woman", false)))
	speaker_name.text = ArcData.npc_name(who)
	_mood.text = caption
	body.update_text(_transcript(who))
	var opts: Array[Dictionary] = Dialogues.options()
	if not body.replace_options(opts):
		return
	for i: int in range(opts.size()):
		var o: Dictionary = opts[i]
		var tags: Array[String] = []
		if bool(o.get("cruel", false)):
			tags.append(CRUEL_MARK)
		if LEVER_NAMES.has(str(o["type"])):
			tags.append(LEVER_NAMES[o["type"]])
		body.add_reply(i, o, tags, _choose.bind(str(o["id"]), str(o["text"])))


## Слово под именем — по лицу портрета и роду собеседника (#487: «Ласка — спокоен»).
static func mood_word(expr: String, woman: bool) -> String:
	var faces: Dictionary = {"calm": ["спокоен", "спокойна"], "wary": ["насторожен", "насторожена"],
			"angry": ["зол", "зла"], "afraid": ["напуган", "напугана"], "drunk": ["пьян", "пьяна"],
			"drunk2": ["пьян в стельку", "пьяна в стельку"], "drunk_angry": ["пьян и зол", "пьяна и зла"]}
	return str((faces.get(expr, ["", ""]) as Array)[1 if woman else 0])


func _choose(oid: String, said: String) -> void:
	_archive_node()
	if said != "…":
		_remember_line("noah", said)
	command.emit("say:" + oid)


## Поймали, и тот берёт вино (Catches): то же окно справа — кто поймал и три ответа.
func _refresh_catch_offer() -> void:
	var by: String = str(WorldState.catch_offer["by"])
	visible = true
	_portrait(by, "angry")
	speaker_name.text = ArcData.npc_name(by)
	var woman: bool = bool((ArcData.npcs().get(by, {}) as Dictionary).get("woman", false))
	_mood.text = "обыск" if Catches.is_search() else ("поймала" if woman else "поймал")
	body.update_text("[color=%s]%s[/color] [color=#a39987]—[/color] [color=%s]%s[/color]" % [
			COLOR_NPC, _speaker(by), COLOR_TEXT, Catches.offer_line(by)])
	var opts: Array[Dictionary] = Catches.options()
	if not body.replace_options(opts):
		return
	for i: int in range(opts.size()):
		var oid: String = str(opts[i]["id"])
		body.add_reply(i, opts[i], [], func() -> void: command.emit("bribe:" + oid))


## Пробел в «Откуда знаешь?» — тот же ответ, что в прошлый раз.
func say_repeat() -> void:
	var oid: String = Dialogues.repeat_option()
	for o: Dictionary in Dialogues.options():
		if str(o["id"]) == oid:
			_choose(oid, str(o["text"]))
			return


func say_option(index: int) -> void:
	if Catches.offer_open():
		var offer: Array[Dictionary] = Catches.options()
		if index < offer.size():
			command.emit("bribe:" + str(offer[index]["id"]))
		return
	var opts: Array[Dictionary] = Dialogues.options()
	if index < opts.size():
		_choose(str(opts[index]["id"]), str(opts[index]["text"]))
