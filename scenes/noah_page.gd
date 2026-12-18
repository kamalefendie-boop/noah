class_name NoahPage
extends ScrollContainer
## Страница «Ной» журнала (вынесено из hud.gd, #198). Без чисел: портрет по стадии (после срыва —
## с трещиной), навыки карточками с насечками, шрамы строками, смерти словами Ноя. Только читает
## Head; «повторить» отдаёт сигналом (Hud закрывает журнал и шлёт replay_life / replay_fight).

## Игрок выбрал жизнь в списке смертей: rec — номер записи с текущей точки, fight — сразу к бою.
signal replay(rec: int, fight: bool)

## Выбор старой жизни для «Повторить путь» в списке смертей. В демо выключен (ревью избыточности
## B10: старые записи расходятся с миром рано); включить, если лог покажет спрос.
const LIFE_PICKER: bool = false

var box: VBoxContainer
var _font: Font


func _init(font: Font) -> void:
	_font = font
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	visible = false
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	add_child(box)


func refresh() -> void:
	for c: Node in box.get_children():
		c.queue_free()
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	box.add_child(top)
	var frame: Control = Control.new()
	frame.custom_minimum_size = Vector2(180, 225)  # 4:5
	top.add_child(frame)
	var face: TextureRect = TextureRect.new()
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.texture = Portraits.texture("noah", str(Growth.stage()["id"]))
	frame.add_child(face)
	if Head.cracked:
		var crack: CrackOverlay = CrackOverlay.new()
		crack.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame.add_child(crack)
	if Growth.on_edge():
		frame.add_child(Portraits.edge_mark(Head.deaths.size()))
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(right)
	var title: Control = Control.new()
	title.custom_minimum_size = Vector2(520, 44)
	right.add_child(title)
	title.add_child(_serif("Ной", 26, Color(0.92, 0.78, 0.5), 520.0))
	if Settings.test_build_on() and Head.beyond_limit():
		right.add_child(_serif("за пределом — тестовая сборка", 16, Color(0.92, 0.78, 0.5), 520.0))
	# Глубокая точка известна заранее (#118): куда уведёт срыв.
	if not Head.cracked and Head.current_point != "":
		var depths: Dictionary = Development.breakdown_depths()
		right.add_child(_serif("Если сорвусь — проснусь %s." % DayTasks.moment_words(maxi(0, Snapshots.point_step(str(depths["far"])))),
				16, Color(0.6, 0.55, 0.45), 520.0))
	# Прозвище по Молве (#125): зеркало того, что обо мне говорят в этой жизни.
	var nick: String = Relations.nickname_line()
	if nick != "":
		var nick_label: Label = _serif(nick, 18, Color(0.88, 0.82, 0.7), 520.0)
		nick_label.name = "nickname"
		right.add_child(nick_label)
	var scars: Array[Dictionary] = Growth.scar_list()
	if not scars.is_empty():
		right.add_child(_serif("Шрамы", 16, Color(0.6, 0.55, 0.45), 520.0))
	for sc: Dictionary in scars:
		right.add_child(_serif("%s.  + %s  − %s" % [sc["name"], sc["plus"], sc["minus"]], 16, Color(0.82, 0.77, 0.68), 520.0))
	if not Head.deaths.is_empty():
		box.add_child(_serif("Смерти", 16, Color(0.6, 0.55, 0.45), 300.0))
	var replayable: Array[int] = Replay.lives_here()
	for i: int in range(Head.deaths.size() - 1, maxi(-1, Head.deaths.size() - 31), -1):
		box.add_child(_death_row(Head.deaths[i], replayable))
	# Что Ной сделал (раздел 16): первый раз каждого вида поступка, словами Ноя (deeds.json).
	if not Head.deeds.is_empty():
		box.add_child(_serif("Что Ной сделал", 16, Color(0.6, 0.55, 0.45), 300.0))
		for k: String in Head.deeds:
			box.add_child(_serif(str(ArcData.deeds().get(k, k)), 16, Color(0.78, 0.74, 0.66), 680.0))
	box.add_child(_serif("Копилка", 16, Color(0.6, 0.55, 0.45), 300.0))
	var bank: Label = _serif(bank_words(), 16, Color(0.82, 0.77, 0.68), 680.0)
	bank.name = "bank"
	box.add_child(bank)
	box.add_child(_serif("Навыки", 16, Color(0.6, 0.55, 0.45), 300.0))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	# Взятые навыки — первыми. Рубашкой остаются только незнакомые.
	var ids: Array = Development.skills.keys()
	ids.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ra: bool = Head.skill_rank(str(a)) > 0
		var rb: bool = Head.skill_rank(str(b)) > 0
		return str(a) < str(b) if ra == rb else ra)
	for id: Variant in ids:
		var back: bool = Head.skill_rank(str(id)) == 0 and not Head.seen_skills.has(str(id))
		grid.add_child(_skill_card(str(id), back, 126.0))


func _death_row(d: Dictionary, replayable: Array[int]) -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	# Цена смерти задним числом (раздел 16; один знак — один смысл, ревью избыточности B8):
	# тяжёлая — жирной строкой, повторная без нового — бледной. Кляксы и зачёркивания здесь нет.
	var stale: bool = bool(d.get("stale", false))
	var dl: Label = _serif(LifeWords.death_line(d), 16, Color(0.78, 0.74, 0.66, 0.65 if stale else 1.0), 680.0)
	if bool(d.get("heavy", false)):
		dl.add_theme_font_override("font", Serif.bold(_font))
	line.add_child(dl)
	# «В этот раз — дальше» (раздел 16): рукой Ноя — в той жизни дожил в бою до нового хода или
	# увидел новую цепочку.
	if bool(d.get("further", false)):
		var fl: Label = _serif("«%s»" % LifeWords.further_mark(), 15, Color(0.85, 0.66, 0.42), 220.0)
		fl.add_theme_font_override("font", Serif.italic(_font))
		line.add_child(fl)
	# «Повторить путь»: жизни с той точки, где Ной сейчас, — пока он ещё ничего не сделал.
	# В демо выбор скрыт (ревью избыточности B10): только последняя жизнь — клавиша R.
	var rec: int = int(d.get("rec", -1))
	if LIFE_PICKER and str(d.get("arc", Head.arc)) == Head.arc and str(d["from"]) == Head.current_point and replayable.has(rec):
		var b: Button = Button.new()
		b.text = "повторить"
		b.disabled = not Replay.can_start()
		b.tooltip_text = "Проиграть эту жизнь до последнего решения" if not b.disabled \
				else "Только сразу после возврата: в первую минуту, пока Ной ничего не сделал"
		b.pressed.connect(func() -> void: replay.emit(rec, false))
		line.add_child(b)
		if Replay.has_fight(rec):
			var fb: Button = Button.new()
			fb.text = "повтор боя"
			fb.disabled = b.disabled
			fb.tooltip_text = "Сразу к бою той жизни и дальше ход за ходом; клик или клавиша — дальше сам" \
					if not fb.disabled else b.tooltip_text
			fb.pressed.connect(func() -> void: replay.emit(rec, true))
			line.add_child(fb)
	return line


## На странице «Ной» видны только уже изученные ступени знакомой карты.
func _skill_card(sid: String, face_down: bool, w: float) -> VBoxContainer:
	var card: VBoxContainer = VBoxContainer.new()
	card.add_theme_constant_override("separation", 4)
	card.add_child(CardArt.make(sid, face_down, false, w))
	if face_down:
		return card
	var sd: Dictionary = Development.skills.get(sid, {})
	var rank: int = Head.skill_rank(sid)
	var ranks: Array = sd.get("ranks", [])
	card.add_child(_serif(str(sd.get("name", sid)), 17 if w >= 180.0 else 15, Color(0.9, 0.8, 0.6), w))
	if str(sd.get("each_rank", "")) != "":
		card.add_child(_serif("С каждой ступенью: " + str(sd["each_rank"]), 13, Color(0.62, 0.7, 0.55), w))
	for r: int in range(mini(rank, ranks.size())):
		card.add_child(_serif("· " + str(ranks[r]), 13, Color(0.72, 0.67, 0.58), w))
	return card


## Копилка словами Ноя (#337; ревью UX 17.12, N17): откуда кружки, что они дают и сколько ещё можно
## набрать за арку — одно объяснение вместо подсказок (модель #284: бой с новым противником и пережитое).
static func bank_words() -> String:
	var have: int = Head.skill_points
	var left: int = maxi(0, Growth.points_cap() - Head.arc_points)
	var now: String = "Сейчас в копилке %s — столько карт навыков возьму, когда умру." % LifeWords.bank_marks(have) \
			if have > 0 else "Сейчас копилка пуста."
	var rule: String = "Кружок дают бой с тем, с кем ещё не дрался, и то, что пережил там, где раньше умирал. " \
			+ "Из карт две — от того, как умер и что пережил, третья — любая."
	var cap: String = "За эту арку соберу ещё %d." % left if left > 0 else "За эту арку больше не соберу."
	return "%s %s %s" % [now, rule, cap]


func _serif(text: String, font_size: int, color: Color, width: float) -> Label:
	return Serif.label(_font, text, font_size, color, width)
