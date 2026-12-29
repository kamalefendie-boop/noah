extends VBoxContainer
## На пергаменте только рисунки. Панель мыслей и экспорт принадлежат игроку.
const Art := preload("res://scenes/engraving.gd")
const Leaf := preload("res://scenes/afterlife/leaf.gd")
const Chart := preload("res://scenes/afterlife/chart.gd")
const Sign := preload("res://scenes/afterlife/sign.gd")
const Atlas := preload("res://scenes/afterlife/atlas.gd")
const Board := preload("res://scenes/afterlife/thread_board.gd")
const HELP := "Наведи на рисунок. Щелчок или Tab закрепит мысль под листом."
const FACET_SIGNS := {"threat":"knife","anger":"fire","guards":"shield","weakness":"cup",
	"want":"heart","fear":"skull","routine":"sun"}
const STORIES := {
	"lost":["bed","skull","Помню, как увидел тело."],
	"saved":["heart","hand","В тот раз я успел помочь."],
	"killed":["blade","hand","Я отнял жизнь."],
	"betrayed":["turned","moon","Я подставил этого человека."],
	"warm":["hearth","hand","Рядом было спокойно."],
	"killer":["shadow","skull","Из-за этого человека я погиб."]
}
var subject_filter := ""
var enlarged := ""
var _scroll_before_zoom := 0
var _life := 0
var _from_board := ""
var _board_scroll := 0
var _board_mode := 0
var tabs := HBoxContainer.new()
var actions := HBoxContainer.new()
var page_help := HELP
var paper := ScrollContainer.new()
var box := VBoxContainer.new()
var caption := RichTextLabel.new()
var tools := HBoxContainer.new()
var entries: Array[Dictionary] = []
var current := 0
var history: VBoxContainer
var export_button := Button.new()
var older := Button.new()
var newer := Button.new()
var _hover: Control
var _last_path := ""


func _init() -> void:
	name = "Charcoal"
	size_flags_vertical = SIZE_EXPAND_FILL
	add_child(tabs)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	var group := ButtonGroup.new()
	for title: String in ["Лист","Карта","Связи","Моменты","Судьбы"]:
		var tab := Button.new()
		tab.text = title
		tab.toggle_mode = true
		tab.button_group = group
		tab.pressed.connect(open_page.bind(tabs.get_child_count()))
		Art.button(tab,false,16)
		tabs.add_child(tab)
	paper.size_flags_vertical = SIZE_EXPAND_FILL
	paper.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper.follow_focus = true
	paper.add_theme_stylebox_override("panel",MemoryPage.page_style())
	add_child(paper)
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation",12)
	paper.add_child(box)
	box.draw.connect(_stains)
	var bar := HBoxContainer.new()
	add_child(bar)
	caption.custom_minimum_size = Vector2(100,52)
	caption.size_flags_horizontal = SIZE_EXPAND_FILL
	caption.add_theme_font_override("normal_font",Lettering.ITALIC)
	caption.add_theme_font_size_override("normal_font_size",17)
	caption.add_theme_color_override("default_color",Art.IVORY)
	bar.add_child(caption)
	actions.size_flags_vertical = SIZE_SHRINK_CENTER
	bar.add_child(actions)
	tools.size_flags_vertical = SIZE_SHRINK_CENTER
	bar.add_child(tools)
	for arrow: Button in [older,newer]:
		arrow.text = "←" if arrow == older else "→"
		arrow.custom_minimum_size.x = 38.
		arrow.tooltip_text = "Раньше" if arrow == older else "Позже"
		Art.button(arrow,false,17)
		tools.add_child(arrow)
		arrow.pressed.connect(_turn.bind(1 if arrow == older else -1))
	export_button.text = "Сохранить гравюру"
	Art.button(export_button,false,15)
	tools.add_child(export_button)
	export_button.pressed.connect(_save)


func _save() -> void:
	if entries.is_empty() or export_button.disabled:
		return
	export_button.disabled = true
	var printout := Leaf.new()
	printout.hide()
	add_child(printout)
	printout.setup(entries[current])
	var path := await printout.export_png()
	printout.queue_free()
	export_button.disabled = false
	_last_path = path if not path.is_empty() else "Не удалось сохранить гравюру."
	_show(_last_path)


func _show(words: String) -> void:
	if caption.text != words:
		caption.text = words
		caption.scroll_to_line(0)


func _over(mark: Control) -> void:
	_hover = mark
	_show(str(mark.get("thought")))


func _out(mark: Control) -> void:
	if _hover == mark:
		_hover = null
		_restore()


func _restore() -> void:
	if is_instance_valid(_hover):
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and box.is_ancestor_of(focused) and (focused is Sign or focused is Chart):
		_show(str(focused.get("thought")))
	else:
		_show(page_help if _last_path.is_empty() else _last_path)


# Закреплённая мысль остаётся доступна для прокрутки под пергаментом.
func _pick(event: InputEvent, mark: Control) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		mark.grab_focus()
		mark.accept_event()
	elif event is InputEventKey and event.pressed and event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
		var bar := caption.get_v_scroll_bar()
		if bar.visible:
			bar.value += bar.page * (.9 if event.keycode == KEY_PAGEDOWN else -.9)
			mark.accept_event()


func _wire(mark: Control) -> void:
	mark.gui_input.connect(_pick.bind(mark))
	mark.mouse_entered.connect(_over.bind(mark))
	mark.mouse_exited.connect(_out.bind(mark))
	mark.focus_entered.connect(func() -> void:
		_hover = null
		_show(str(mark.get("thought"))))
	mark.focus_exited.connect(_restore,CONNECT_DEFERRED)


func _mark(parent: Control, symbol: String, thought: String, extent := Vector2(45,45)) -> Sign:
	var mark := Sign.new(symbol,thought,extent)
	mark.size_flags_vertical = SIZE_SHRINK_CENTER
	parent.add_child(mark)
	_wire(mark)
	return mark


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",8)
	parent.add_child(row)
	return row


func _tally(parent: Control, value: int, words: String, width := 64.) -> void:
	_mark(parent,"tally",words,Vector2(width,33)).count = value


func _border(row: Control) -> void:
	row.draw.connect(func() -> void:
		var w := row.size.x
		var y := row.size.y-1.
		row.draw_line(Vector2(4,y),Vector2(w-5,y-1),Color(Sign.INK,.37),1.15,true)
		row.draw_line(Vector2(1,y-2),Vector2(w*.44,y),Color(Sign.INK,.24),.82,true))


func refresh() -> void:
	subject_filter = ""
	entries.clear()
	current = 0
	for d: Dictionary in Head.deaths:
		if not Head.is_breakdown(d) and not d.get("leaf",{}).is_empty() and d.get("arc","") == Head.arc:
			entries.push_front(d)
	open_page(0)


func open_page(index: int, focus_key: String = "", life: int = 0, from_board: String = "") -> void:
	_from_board = from_board
	_life = life
	enlarged = focus_key if index==3 else ""
	_hover = null
	_last_path = ""
	page_help = HELP
	for tab: Button in tabs.get_children():
		tab.set_pressed_no_signal(tab.get_index()==index)
	for area: Control in [box,actions]:
		for old: Node in area.get_children():
			area.remove_child(old)
			old.queue_free()
	paper.scroll_vertical = 0
	tools.visible = index==0 and not entries.is_empty()
	actions.visible = index==1
	match index:
		0: _overview()
		1: _map()
		2: _board()
		3: _moments()
		4: _fates()
	if _from_board!="":
		actions.visible = true
		var back := Button.new()
		back.text = "К нитям"
		Art.button(back,false,15)
		actions.add_child(back)
		back.pressed.connect(_back_to_board.bind(_from_board),CONNECT_DEFERRED)
	box.queue_redraw()
	_show(page_help)


func _overview() -> void:
	var spread := _row(box)
	_border(spread)
	var map := Chart.new()
	spread.add_child(map)
	_wire(map)
	for child: Control in map.get_children():
		_wire(child)
	history = VBoxContainer.new()
	history.size_flags_vertical = SIZE_SHRINK_CENTER
	history.size_flags_horizontal = SIZE_EXPAND_FILL
	spread.add_child(history)
	_draw_life()
	var faces := HFlowContainer.new()
	faces.add_theme_constant_override("h_separation",12)
	faces.add_theme_constant_override("v_separation",12)
	faces.alignment = FlowContainer.ALIGNMENT_CENTER
	box.add_child(faces)
	for card: Dictionary in Faces.cards():
		_face(faces,card)
	_guesses()
	_versions()
	_anxiety()


func _draw_life() -> void:
	older.visible = entries.size()>1
	newer.visible = entries.size()>1
	older.disabled = current+1 >= entries.size()
	newer.disabled = current == 0
	for old: Node in history.get_children():
		history.remove_child(old)
		old.queue_free()
	var death: Dictionary = {} if entries.is_empty() else entries[current]
	var leaf: Dictionary = death.get("leaf",{})
	var life := int(leaf.get("life", Head.life))
	var t := Clock.step_to_time(int(death.get("step",WorldState.step)))
	var hour_hint := "День %d, %02d ч %02d мин." % [t.day,t.hour,t.minute]
	var row := _row(history)
	var life_hint := "Сейчас я живу в %d-й раз." % life
	if not death.is_empty():
		var elapsed := Clock.step_to_time(int(leaf.duration))
		life_hint = "Жизнь %d. Прожито %d д. %d ч. %d мин." % [life,elapsed.day-1,elapsed.hour,elapsed.minute]
	_mark(row,"portrait",life_hint,Vector2(92,117)).face("noah",1.)
	var detail := VBoxContainer.new()
	row.add_child(detail)
	_tally(detail,life,life_hint,101)
	_mark(detail,"clock",hour_hint,Vector2(96,76)).count = int(t.hour)
	if death.is_empty():
		return
	var end := _row(history)
	var cause := ArcData.death_words(str(death.cause))
	var who := Head.death_by_of(death)
	if WorldState.npcs.has(who) and Head.faces.has(who) and InkRecord.clear_cause(str(death.cause)):
		cause += " — " + ArcData.npc_name(who)
	_mark(end,"skull",cause).tint = Sign.RUST
	for pair: Array in [["shield","rescues","Спасений"],["knife","betrayals","Подставил людей"],["eye","secrets","Раскрыл тайн"]]:
		var group := VBoxContainer.new()
		end.add_child(group)
		var value := int(leaf[pair[1]])
		var hint := "%s — %d" % [pair[2],value]
		_mark(group,pair[0],hint,Vector2(44,41))
		_tally(group,value,hint,49.)


func _turn(shift: int) -> void:
	if entries.is_empty():
		return
	var follow := older.has_focus() or newer.has_focus()
	current = clampi(current+shift,0,entries.size()-1)
	_last_path = ""
	_hover = null
	_draw_life()
	paper.scroll_vertical = 0
	if follow:
		if older.disabled:
			newer.grab_focus()
		elif newer.disabled:
			older.grab_focus()
	_show("Жизнь %d" % int(entries[current].leaf.life))


# У безымянных нет части граней. Берём ключ по заголовку из открытой карточки.
static func _facet_icon(label: String) -> String:
	var labels: Dictionary = ArcData.traits_catalog().get("facets",{})
	for key: String in FACET_SIGNS:
		if str(labels.get(key,key)) == label:
			return FACET_SIGNS[key]
	return "eye"


static func _witness(subject: String, portrait: String) -> String:
	var observed: String = Head.ink.get("portraits",{}).get(subject,"")
	if observed != "" and ArcData.npcs().has(observed) and Faces.subject_of(observed) == subject:
		return observed
	# В общей карточке вида показан первый боец. Без личного наблюдения он мог и не встречаться.
	if ArcData.nameless().has(subject):
		return ""
	var known: Dictionary = Head.faces.get(subject,{})
	if Head.faces.has(subject) and (known.is_empty() or Head.routine_seen.has(subject)):
		return portrait
	for key: String in known:
		if key not in StateSchema.DESIGN_FACETS and int(known[key]) >= Faces.SEEN:
			return portrait
	return ""


func _face(parent: Control, card: Dictionary) -> void:
	var row := _row(parent)
	var traits: Array[Dictionary] = []
	var detail := 0
	for facet: Dictionary in card.facets:
		for item: Dictionary in facet["items"]:
			if int(item.level)>0 and not str(item.text).is_empty():
				detail += int(item.level)
				traits.append({"kind": _facet_icon(str(facet.label)), "item": item})
	var name_hint := str(card.name)
	var seen_as := _witness(str(card.subject),str(card.portrait))
	if seen_as.is_empty():
		_mark(row,"person",name_hint + ". Лица не помню.",Vector2(74,94))
	else:
		if traits.is_empty():
			name_hint += ". Лицо помню. Надо ещё присмотреться."
		var portrait := _mark(row,"portrait",name_hint,Vector2(106,132))
		portrait.face(seen_as,detail*.18)
		if _has_story(card.subject):
			portrait.thought += " Выбери портрет, чтобы вспомнить разные жизни."
			portrait.gui_input.connect(_open_fate.bind(card.subject))
	if traits.is_empty():
		return
	var signs := GridContainer.new()
	signs.columns = 2 if traits.size()>3 else 1
	signs.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(signs)
	for feature: Dictionary in traits:
		var item: Dictionary = feature.item
		var known := int(item.level) >= Faces.SEEN
		var words := str(card.name) + (" · " if known else " · По слухам · ") + str(item.text)
		var icon := _mark(signs,feature.kind,words,Vector2(34,34))
		if not known:
			icon.tint = Color(Sign.INK,.52)
	_link(row,signs)


func _link(row: HBoxContainer, signs: Control) -> void:
	signs.sort_children.connect(row.queue_redraw)
	signs.item_rect_changed.connect(row.queue_redraw)
	row.draw.connect(func() -> void:
		var from := Vector2(signs.position.x-20,row.size.y*.52)
		for node: Control in signs.get_children():
			if node.position.x>1.:
				continue
			var to := signs.position+node.position+Vector2(2,node.size.y*.5)
			var bend := from.lerp(to,.47)+Vector2(2,-4)
			row.draw_dashed_line(from,bend,Color(Sign.INK,.6),1.35,3.,true,true)
			row.draw_line(bend,to,Color(Sign.INK,.69),1.1,true))


func _guesses() -> void:
	var strip := HFlowContainer.new()
	strip.alignment = FlowContainer.ALIGNMENT_CENTER
	box.add_child(strip)
	for id: String in Head.guess_marks:
		if id not in Head.facts or id in Head.corrupted:
			continue
		var wrong: bool = Head.guess_marks[id] == "refuted"
		var words := ArcData.fact_text(id)
		if words == id or words.is_empty():
			continue
		var mark := _mark(strip,Chart.symbol(words,"eye"),("Я ошибся. " if wrong else "Я был прав. ")+words,Vector2(63,63))
		mark.crossed = wrong


func _versions() -> void:
	var versions := {}
	for life: String in Head.ink.get("versions",{}):
		var answers: Dictionary = Head.ink.versions[life]
		for id: String in answers:
			_version(versions,id,str(answers[id]),int(life))
	for id: String in Head.ink.get("answers",{}):
		_version(versions,id,str(Head.ink.answers[id]),Head.life)
	for id: String in versions:
		var lines: Dictionary = versions[id]
		if lines.size()<2:
			continue
		var group := HFlowContainer.new()
		group.alignment = FlowContainer.ALIGNMENT_CENTER
		box.add_child(group)
		var start := "Всё начиналось одинаково" if id.begins_with("chain/") else "Тот же разговор"
		_mark(group,"fork",start)
		for words: String in lines:
			var life := int(lines[words])
			var hint := "Жизнь %d. «%s»" % [life,words]
			var row := _row(group)
			_tally(row,life,hint)
			_mark(row,"eye" if id.begins_with("chain/") else "ear",hint)


func _version(versions: Dictionary, key: String, line: String, life: int) -> void:
	if not versions.has(key):
		versions[key] = {}
	versions[key][line] = life


func _stains() -> void:
	var worn := not Head.deaths.is_empty() and Head.is_breakdown(Head.deaths.back())
	var center := Vector2(box.size.x-57,58)
	for layer: int in 4:
		var rim := PackedVector2Array()
		for i: int in range(79-layer*6):
			var a := i*.074+layer*.51
			rim.append(center+Vector2(cos(a),sin(a)*.94)*(42.-layer+sin(7*a)*.53+cos(29*a+layer)*.36))
		box.draw_polyline(rim,Color(Sign.INK,.084),1.8,true)
	if worn:
		for i: int in 64:
			var a := Vector2(9.+absf(sin(i*.89))*41,30.+i*.88)
			box.draw_line(a,a+Vector2(89+31*cos(2.7*i),-14+6*sin(i)),Color(Sign.INK,.06),2.1,true)


func _anxiety() -> void:
	if float(Head.stress)/maxi(1,Growth.limit)<float(InkRecord.cfg.sketch.border):
		return
	var eyes := _row(box)
	for w: int in [31,43,62,37,25]:
		_mark(eyes,"eye","Всё кажется, что за мной смотрят.",Vector2(w,w)).tint = Color(Sign.INK,.77)


func _map() -> void:
	page_help = Atlas.HELP
	var map := Atlas.new()
	box.add_child(map)
	map.custom_minimum_size.y = maxf(323.,paper.size.y-47.)
	map.explain.connect(_show)
	var mode := OptionButton.new()
	for text: String in ["Осмотреть","Опасность","Укрытие","Вернуться","Стереть"]:
		mode.add_item(text)
	Art.button(mode,false,16)
	mode.disabled = not InkRecord.editable()
	if mode.disabled:
		page_help = Board.LOCKED
	mode.item_selected.connect(func(i: int) -> void:
		map.mode = Atlas.MODES[i]
		map.hover = ""
		map.cursor = map.here
		map.queue_redraw()
		_show(page_help if i==0 else "Щёлкни по знакомому месту или выбери его стрелками на карте и нажми Enter."))
	actions.add_child(mode)
	if map.people.is_empty():
		return
	var person := OptionButton.new()
	person.add_item("Мой путь")
	person.set_item_metadata(0,"")
	for who: String in map.people:
		person.add_item(Faces.name_of(Faces.subject_of(who)))
		person.set_item_metadata(person.item_count-1,who)
	Art.button(person,false,16)
	person.fit_to_longest_item = false
	person.clip_text = true
	person.custom_minimum_size.x = 127
	person.item_selected.connect(func(i: int) -> void:
		map.follow = person.get_item_metadata(i)
		map._fit()
		_show(page_help if i==0 else "Красным — где я видел этого человека. Пропуски я не заполнял."))
	actions.add_child(person)


# Оба листа опираются на одни и те же эпизоды. Вспомнить лицо можно только после встречи.
func _episodes() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if InkRecord.sketches().has("bread"):
		result.append({"key":"item/bread","kind":"loaf","other":"hand","words":"Помню этот хлеб в руках."})
	if InkRecord.sketches().has("supper_bowl"):
		result.append({"key":"item/supper_bowl","kind":"bowl","other":"hand","words":"Миска похлёбки у меня в руках."})
	for d: Dictionary in Head.deaths:
		if d.get("arc","")!=Head.arc or Head.is_breakdown(d):
			continue
		var words := ArcData.death_words(str(d.cause))
		var other := "cross" if ArcData.is_unclear_death(str(d.cause)) else Chart.symbol(words,"cross")
		result.append({"key":"end/first","kind":"skull","other":other,"words":"В первый раз. "+words,"life":int(d.get("leaf",{}).get("life",0)),"step":int(d.get("step",-1))})
		break
	var remembered: Dictionary = InkRecord.sketches().get("people",{})
	for who: String in remembered:
		var subject := Faces.subject_of(who)
		var identified := Head.faces.has(subject) and not ArcData.nameless().has(subject)
		var name_hint := Faces.name_of(subject) + ". " if identified else ""
		var face := _witness(subject,who) if identified else ""
		for kind: String in STORIES:
			if remembered[who].has(kind):
				var motif: Array = STORIES[kind]
				result.append({"key":kind+"/"+who,"kind":motif[0],"other":motif[1],"words":name_hint+str(motif[2]),"face":face})
	for item: Dictionary in result:
		var key := str(item.key)
		var legacy := int(item.get("life",0))
		if key.begins_with("item/"):
			legacy = int(InkRecord.sketches().get(key.get_slice("/",1),0))
		item.dates = InkRecord.dates(key,legacy)
		item.life = int(item.dates[0]) if not item.dates.is_empty() else 0
	return result


func _source_words(item: Dictionary, life: int) -> String:
	var origin := Sign.when_seen(life,item.step,"") if item.has("step") else Sign.origin(item.key,life)
	return str(item.words)+" "+origin


func _back_to_board(key: String) -> void:
	if _from_board!=key:
		return
	open_page(2)
	var board: Board = box.get_child(0)
	if InkRecord.editable():
		var option: OptionButton = actions.get_child(0)
		option.select(_board_mode)
		page_help = Board.HINTS[_board_mode]
		board.choose_mode(_board_mode)
	if board.nodes.has(key):
		var icon: Sign = board.nodes[key]
		icon.grab_focus()
		_return_to(icon,_board_scroll)


func _investigate(key: String, board: Board) -> void:
	if not is_instance_valid(board) or not board.is_inside_tree() or not board.nodes.has(key):
		return
	_board_scroll = paper.scroll_vertical
	_board_mode = board.mode
	var icon: Sign = board.nodes[key]
	if key.begins_with("pin/"):
		var spot := key.trim_prefix("pin/")
		if not InkRecord.sketches().get("pins",{}).has(spot):
			return
		var note := icon.thought
		open_page(1,"",0,key)
		var map: Atlas = box.get_child(0)
		map.cursor = InkRecord.cell(spot)
		map.grab_focus()
		map.hover = spot
		map.queue_redraw()
		page_help = note
		_show(note)
	elif key.begins_with("who/") and _has_story(key.trim_prefix("who/")):
		subject_filter = key.trim_prefix("who/")
		open_page(4,"",0,key)
	elif icon.vignette:
		open_page(3,key,0,key)
		if enlarged==key:
			box.get_child(0).get_child(0).get_child(-1).grab_focus()
	else:
		_show(icon.thought)


func _board() -> void:
	var board := Board.new()
	board.explain.connect(_show)
	board.inspect.connect(_investigate.bind(board),CONNECT_DEFERRED)
	actions.visible = true
	var mode := OptionButton.new()
	for title: String in ["Связать","Истоки","Зачеркнуть"]:
		mode.add_item(title)
	Art.button(mode,false,16)
	actions.add_child(mode)
	mode.item_selected.connect(func(next: int) -> void:
		page_help = Board.HINTS[next]
		board.choose_mode(next))
	if not InkRecord.editable():
		mode.select(1)
		mode.set_item_disabled(0,true)
		mode.set_item_disabled(2,true)
		board.choose_mode(1)
	box.add_child(board)
	for card: Dictionary in Faces.cards():
		var code := _witness(card.subject,card.portrait)
		var icon := _mark(board.faces,"person" if code=="" else "portrait",card.name,Vector2(97,112))
		if code!="":
			icon.face(code,.74)
		board.put("who/"+str(card.subject),icon)
	board.observations()
	for item: Dictionary in _episodes():
		var icon := _mark(board.traces,item.kind,_source_words(item,item.life),Vector2(111,74))
		icon.drawn_in(item.life)
		icon.scene()
		board.put(item.key,icon)
	var pins: Dictionary = InkRecord.sketches().get("pins",{})
	var marks := {"danger":["skull","Опасность"],"shelter":["tent","Укрытие"],"return":["eye","Вернуться"]}
	for spot: String in pins:
		if not marks.has(pins[spot]) or not InkRecord.known_site(spot):
			continue
		var at := InkRecord.cell(spot)
		var place := LifeWords.place_of(at.x,at.y)
		var tag: Array = marks[pins[spot]]
		var note := str(tag[1])+(" · "+place if place!="" else "")+". Мой знак на карте."
		var pin := _mark(board.traces,tag[0],note,Vector2(45,50))
		pin.tint = Sign.RUST
		board.put("pin/"+spot,pin)
	for id: String in Head.facts:
		if id in Head.corrupted:
			continue
		var line := ArcData.fact_text(id)
		if line==id or line.is_empty():
			continue
		var wrong: bool = Head.guess_marks.get(id,"")=="refuted"
		var prefix := ""
		if wrong:
			prefix = "Я ошибся. "
		elif Head.guess_marks.get(id,"")=="confirmed":
			prefix = "Проверено. "
		elif ArcData.fact_category(id)=="guess":
			prefix = "Только догадка. "
		var evidence := ""
		if ArcData.fact_category(id)=="guess":
			evidence = " Я так решил сам."
		elif Head.fact_life_count(id)>1:
			evidence = " Встречалось в разных жизнях (%d)." % Head.fact_life_count(id)
		var icon := _mark(board.traces,Chart.symbol(line,"eye"),prefix+line+evidence,Vector2(57,57))
		icon.crossed = wrong
		board.put("fact/"+id,icon)
	page_help = Board.HELP if board.nodes.size()>1 else "Пока здесь мало знакомого. Рисунки появятся после встреч и открытий."
	if not InkRecord.editable():
		page_help = Board.LOCKED
	_versions()


# По щелчку или Enter рассмотрим один рисунок. При возврате фокус остаётся на нём.
func _inspect(event: InputEvent, key: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT or event.is_action_pressed("ui_accept"):
		_inspect_later.call_deferred(key,enlarged)


func _inspect_later(key: String, previous: String) -> void:
	if not is_inside_tree() or not tabs.get_child(3).button_pressed or enlarged!=previous:
		return
	if previous!="" and _from_board!="":
		_back_to_board(_from_board)
		return
	if previous=="":
		_scroll_before_zoom = paper.scroll_vertical
	open_page(3,key if previous=="" else "")
	for child: Control in box.get_child(0).get_children():
		if child.get_meta("moment","")==key:
			var main: Control = child.get_child(-1)
			main.grab_focus()
			if previous!="":
				_return_to(main,_scroll_before_zoom)
			return


func _return_to(mark: Control, scroll: int) -> void:
	# После переноса по строкам у нового листа появится настоящая высота.
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(mark) and mark.is_visible_in_tree() and mark.has_focus():
		paper.scroll_vertical = scroll
		paper.ensure_control_visible(mark)


func _moment(parent: Control, item: Dictionary, large: bool) -> void:
	var row := _row(parent)
	row.set_meta("moment",item.key)
	var life := _life if large and str(_life) in item.dates else int(item.life)
	var words := _source_words(item,life)+("  Выбери ещё раз, чтобы вернуться." if large else "  Выбери, чтобы рассмотреть.")
	var face := str(item.get("face",""))
	var width := 240. if not large else clampf(paper.size.x-84.,341.,680.)
	var height := 114. if not large else width*.52
	row.custom_minimum_size.x = width
	row.add_theme_constant_override("separation",3 if not large else 12)
	if face!="":
		var ratio := .29 if item.kind=="shadow" else .23
		var portrait := _mark(row,"portrait",words,Vector2(width*ratio,height))
		portrait.drawn_in(life)
		portrait.focus_mode = Control.FOCUS_CLICK
		portrait.face(face,1. if item.kind in ["heart","hearth"] else .61,item.kind)
		portrait.gui_input.connect(_inspect.bind(item.key))
		width -= portrait.custom_minimum_size.x+row.get_theme_constant("separation")
	elif item.key=="end/first":
		var cause := _mark(row,item.other,words,Vector2.ONE*height*.32)
		cause.drawn_in(life)
		cause.focus_mode = Control.FOCUS_CLICK
		cause.gui_input.connect(_inspect.bind(item.key))
		width -= cause.custom_minimum_size.x+row.get_theme_constant("separation")
	var icon := _mark(row,item.kind,words,Vector2(minf(width,height*1.5),height))
	icon.drawn_in(life)
	icon.scene()
	icon.gui_input.connect(_inspect.bind(item.key))


func _moments() -> void:
	var scenes := HFlowContainer.new()
	scenes.alignment = FlowContainer.ALIGNMENT_CENTER
	scenes.add_theme_constant_override("h_separation",14)
	scenes.add_theme_constant_override("v_separation",9)
	box.add_child(scenes)
	var items := _episodes()
	if enlarged!="":
		for item: Dictionary in items:
			if item.key==enlarged:
				_moment(scenes,item,true)
				if not str(_life) in item.dates:
					_life = item.life
				page_help = _source_words(item,_life)+"  Выбери рисунок, чтобы вернуться."
				if item.dates.size()>1:
					actions.visible = true
					var menu := OptionButton.new()
					Art.button(menu,false,16)
					for year: String in item.dates:
						menu.add_item("Жизнь "+year)
					menu.select(item.dates.find(str(_life)))
					menu.item_selected.connect(func(i: int) -> void:
						open_page.call_deferred(3,item.key,int(item.dates[i]),_from_board))
					actions.add_child(menu)
				return
		enlarged = ""
	for item: Dictionary in items:
		_moment(scenes,item,false)
	page_help = "Выбери рисунок мышью или клавишами Tab и Enter, чтобы рассмотреть его."
	if scenes.get_child_count()==0:
		page_help = "Здесь останутся первые сильные воспоминания."
		_mark(scenes,"hand","Пока только отпечаток ладони.",Vector2(117,128)).tint = Color(Sign.INK,.45)
	_anxiety()


# Судьбы опираются на рисунки из этой арки. У общей карточки дозорных нет общей судьбы.
func _has_story(subject: String) -> bool:
	return Head.faces.has(subject) and not ArcData.nameless().has(subject) \
			and InkRecord.sketches().get("lives",{}).has(subject)


func _open_fate(event: InputEvent, subject: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT or event.is_action_pressed("ui_accept"):
		subject_filter = subject
		open_page.call_deferred(4)


func _fates() -> void:
	var people: Array[String] = []
	for card: Dictionary in Faces.cards():
		if _has_story(card.subject):
			people.append(card.subject)
	if people.is_empty():
		page_help = "Здесь появятся лица людей, с которыми меня что-то связывает."
		_mark(_row(box),"person",page_help,Vector2(101,130)).tint = Color(Sign.INK,.45)
		return
	if not people.has(subject_filter):
		subject_filter = people.front()
	actions.visible = true
	var menu := OptionButton.new()
	Art.button(menu,false,16)
	for who: String in people:
		menu.add_item(Faces.name_of(who))
	menu.select(people.find(subject_filter))
	menu.item_selected.connect(func(i: int) -> void:
		subject_filter = people[i]
		open_page.call_deferred(4,"",0,_from_board))
	actions.add_child(menu)
	var person := Faces.name_of(subject_filter)
	var past: Dictionary = InkRecord.sketches().lives[subject_filter]
	var years: Array = past.keys()
	years.sort_custom(func(a: String,b: String) -> bool: return int(a)<int(b))
	var face := _witness(subject_filter,subject_filter)
	var spread := _row(box)
	spread.custom_minimum_size.y = 303.
	spread.add_theme_constant_override("separation",22)
	var img := _mark(spread,"person" if face=="" else "portrait",person,Vector2(189,242))
	img.size_flags_vertical = SIZE_SHRINK_BEGIN
	if face!="":
		img.face(face,1.)
	var sequence := HFlowContainer.new()
	sequence.name = "Lives"
	sequence.size_flags_horizontal = SIZE_EXPAND_FILL
	sequence.alignment = FlowContainer.ALIGNMENT_CENTER
	sequence.add_theme_constant_override("h_separation",33)
	sequence.add_theme_constant_override("v_separation",16)
	spread.add_child(sequence)
	for life: String in years:
		var events := VBoxContainer.new()
		events.custom_minimum_size.x = 142.
		events.size_flags_vertical = SIZE_SHRINK_BEGIN
		sequence.add_child(events)
		_border(events)
		var title := "%s · Жизнь %d. " % [person,int(life)]
		_tally(_row(events),int(life),title,105.)
		for kind: String in past[life]:
			if not STORIES.has(kind):
				continue
			var motif: Array = STORIES[kind]
			var group := _row(events)
			var key := kind+"/"+subject_filter
			var words := person+". "+str(motif[2])+" "+Sign.origin(key,int(life))
			var moment := _mark(group,motif[0],words,Vector2(111,74))
			moment.drawn_in(int(life))
			moment.scene()
	page_help = person+". Зарубки — мои жизни. Здесь только то, что я помню."
