extends VBoxContainer
## Слышанные разговоры и отдельный слой личных догадок.
const Sign := preload("res://scenes/afterlife/sign.gd")
const LOCKED := "Сейчас можно только рассматривать рисунки. Пометки доступны вне боя и повтора."
const HELP := "Перетащи портрет или сдвинь его с Shift и стрелкой. Выбери два рисунка для связи. Нажми на нить, чтобы узнать её источник."
const HINTS := [HELP,"Выбери рисунок или нить. Портрет откроет судьбы, метка — карту.","Выбери охряную нить или два её конца. Повтор вернёт догадку."]
signal inspect(key: String)
var mode := 0
var _held := ""
var _press := Vector2.ZERO
var _dragging := false
var _slot := -1
var _threads: Array[Dictionary] = []
signal explain(words: String)
var nodes := {}
var voices: Array[Dictionary] = []
var chosen := ""
var faces := HFlowContainer.new()
var traces := HFlowContainer.new()


func _init() -> void:
	add_theme_constant_override("separation",26)
	for strip: HFlowContainer in [faces,traces]:
		strip.alignment = FlowContainer.ALIGNMENT_CENTER
		strip.add_theme_constant_override("h_separation",57 if strip==faces else 32)
		strip.add_theme_constant_override("v_separation",23)
		strip.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(strip)
		strip.sort_children.connect(queue_redraw)
	sort_children.connect(queue_redraw)


func _bounds(key: String) -> Rect2:
	var icon: Sign = nodes[key]
	return Rect2(icon.position+icon.get_parent_control().position,icon.size)


func put(key: String, icon: Sign) -> void:
	nodes[key] = icon
	icon.set_meta("key",key)
	if icon.get_parent()==faces:
		icon.mouse_default_cursor_shape = CURSOR_DRAG if InkRecord.editable() else CURSOR_POINTING_HAND
	icon.circled = InkRecord.sketches().get("rings",{}).has(key)
	icon.gui_input.connect(_hit.bind(key))


func _order() -> Array[String]:
	var result: Array[String] = []
	for icon: Control in faces.get_children():
		result.append(str(icon.get_meta("key")))
	return result


func move_face(key: String, target: int) -> bool:
	if not nodes.has(key) or nodes[key].get_parent()!=faces or target<0 or target>=faces.get_child_count():
		return false
	var order := _order()
	if order[target]==key:
		return false
	order.erase(key)
	order.insert(target,key)
	if not InkRecord.arrange(order):
		return false
	faces.move_child(nodes[key],target)
	choose_mode(mode)
	explain.emit("Так мне легче их вспомнить.")
	return true


func observations() -> void:
	var i := 0
	for key: String in InkRecord.sketches().get("order",[]):
		if nodes.has(key) and nodes[key].get_parent()==faces:
			faces.move_child(nodes[key],i)
			i += 1
	var talks: Dictionary = InkRecord.sketches().get("talks",{})
	for key: String in talks:
		var pair: Variant = JSON.parse_string(key)
		if not pair is Array or pair.size()!=2:
			continue
		var a := "who/"+str(pair[0])
		var b := "who/"+str(pair[1])
		if not nodes.has(a) or not nodes.has(b):
			continue
		var dates := InkRecord.dates("talk/"+key,int(talks[key]))
		var heard := "%s и %s. Слышал оба голоса. " % [Faces.name_of(pair[0]),Faces.name_of(pair[1])]
		for life: String in dates:
			heard += Sign.origin("talk/"+key,int(life))+" "
		voices.append({"a":a,"b":b,"count":dates.size(),"heard":heard})
		var words := " Слышал вместе (" + ", ".join(dates) + "). "
		nodes[a].thought += words+Faces.name_of(pair[1])+"."
		nodes[b].thought += words+Faces.name_of(pair[0])+"."
	queue_redraw()


func choose_mode(next: int) -> void:
	mode = next
	chosen = ""
	_cancel_drag()
	explain.emit(HINTS[mode])


func _cancel_drag() -> void:
	_held = ""
	_dragging = false
	_slot = -1
	queue_redraw()


func _notification(what: int) -> void:
	if what==NOTIFICATION_VISIBILITY_CHANGED or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_cancel_drag()


func _hit(event: InputEvent, key: String) -> void:
	var icon: Sign = nodes[key]
	if event is InputEventKey and event.pressed and event.shift_pressed and icon.get_parent()==faces and event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		var offset := -1 if event.keycode in [KEY_LEFT,KEY_UP] else 1
		if not InkRecord.editable():
			explain.emit(LOCKED)
		else:
			move_face(key,icon.get_index()+offset)
		accept_event()
		return
	if event is InputEventMouseMotion and key==_held and (event.button_mask & MOUSE_BUTTON_MASK_LEFT)!=0:
		var at: Vector2 = icon.position+event.position
		if _dragging or at.distance_to(_press)>6.:
			_dragging = true
			var best := INF
			for target: Control in faces.get_children():
				var dist := target.get_rect().get_center().distance_squared_to(at)
				if dist<best:
					best = dist
					_slot = target.get_index()
			queue_redraw()
		return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
			choose_mode(mode)
			inspect.emit(key)
			accept_event()
			return
		if event.button_index!=MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			_cancel_drag()
			if icon.get_parent()==faces and InkRecord.editable():
				_held = key
				_press = icon.position+event.position
			else:
				choose(key)
		elif _held==key:
			if _dragging:
				if faces.get_rect().grow(14.).has_point(faces.position+icon.position+event.position):
					move_face(key,_slot)
			elif icon.get_rect().has_point(icon.position+event.position):
				choose(key)
			_cancel_drag()
		accept_event()
	elif event.is_action_pressed("ui_accept"):
		choose(key)
		accept_event()


func _strike(id: String) -> void:
	if not InkRecord.editable():
		explain.emit(LOCKED)
	elif InkRecord.annotate("struck",id,"yes"):
		explain.emit("Зачеркнул догадку." if InkRecord.sketches().struck.has(id) else "Вернул догадку.")
	else:
		explain.emit("Зачеркнуть можно только свою охряную нить.")
	chosen = ""
	queue_redraw()


func choose(key: String) -> void:
	if not nodes.has(key):
		return
	if mode==1:
		inspect.emit(key)
		return
	if not InkRecord.editable():
		explain.emit(LOCKED)
		return
	if chosen.is_empty():
		chosen = key
		explain.emit("С чем это связано? Выбери второй рисунок или этот же.")
	elif chosen == key and mode==2:
		chosen = ""
		explain.emit(HINTS[2])
	elif chosen == key:
		if InkRecord.annotate("rings",key,"yes"):
			nodes[key].circled = not nodes[key].circled
			nodes[key].queue_redraw()
			explain.emit("Обвёл." if nodes[key].circled else "Стёр круг.")
		else:
			explain.emit("Для нового круга придётся стереть старый.")
		chosen = ""
	else:
		var pair := [chosen,key]
		pair.sort()
		var id := JSON.stringify(pair)
		if mode==2:
			_strike(id)
			return
		if InkRecord.annotate("ties",id,"yes"):
			explain.emit("Моя догадка. Надо проверить." if InkRecord.sketches().ties.has(id) else "Стёр линию.")
		else:
			explain.emit("Сначала надо стереть одну из линий.")
		chosen = ""
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT:
		return
	var closest := 8.
	var hit := {}
	for info: Dictionary in _threads:
		var line: PackedVector2Array = info.line
		for j: int in range(1,line.size()):
			var dist: float = event.position.distance_to(Geometry2D.get_closest_point_to_segment(event.position,line[j-1],line[j]))
			if dist<closest:
				closest = dist
				hit = info
	if hit.is_empty():
		choose_mode(mode)
		return
	accept_event()
	chosen = ""
	queue_redraw()
	if hit.has("heard"):
		explain.emit(hit.heard if mode!=2 else "Разговор я слышал. Зачеркнуть можно только свою догадку.")
	elif mode==2:
		_strike(hit.id)
	else:
		var note := "Зачёркнутая догадка. " if InkRecord.sketches().get("struck",{}).has(hit.id) else "Моя догадка. "
		for key: String in hit.pair:
			if nodes[key].vignette:
				inspect.emit(key)
				return
		explain.emit(note+nodes[hit.pair[0]].thought+" · "+nodes[hit.pair[1]].thought)


# Прямая между дальними карточками прошла бы через чужое лицо.
func _route(a: Rect2, b: Rect2, a_face: bool, b_face: bool) -> PackedVector2Array:
	if b_face and not a_face:
		return _route(b,a,true,false)
	var ac := a.get_center()
	var bc := b.get_center()
	var p := ac.move_toward(bc,minf(a.size.x*.47,a.size.y*.57))
	var q := bc.move_toward(ac,minf(b.size.x*.47,b.size.y*.57))
	if a_face and not b_face:
		var side := signf(bc.x-ac.x)
		p = Vector2(ac.x+side*a.size.x*.26,a.end.y-10)
		q = Vector2(bc.x,b.position.y+6)
		var gap := faces.get_rect().end.y+21
		if b.position.y>traces.position.y+60:
			# Дальние ряды огибаем со стороны ближайшего поля.
			var margin := 4. if bc.x<size.x*.5 else size.x-4.
			var turn := b.position.y-9
			return PackedVector2Array([p,Vector2(p.x+side*17,gap),Vector2(margin,gap),Vector2(margin,turn),Vector2(q.x,turn),q])
		return PackedVector2Array([p,Vector2(p.x+side*17,gap),Vector2(q.x-side*17,gap+2),q])
	if absf(ac.y-bc.y)<16 and absf(ac.x-bc.x)>a.size.x*2:
		var dir := signf(bc.x-ac.x)
		var y := a.end.y+8
		p = Vector2(ac.x+dir*a.size.x*.31,a.end.y-13)
		q = Vector2(bc.x-dir*b.size.x*.31,b.end.y-13)
		return PackedVector2Array([p,Vector2(p.x+dir*21,y-4),Vector2((ac.x+bc.x)*.5,y),Vector2(q.x-dir*21,y-4),q])
	var middle := p.lerp(q,.51)+(p-q).normalized().orthogonal()*minf(29.,p.distance_to(q)*.13)
	return PackedVector2Array([p,middle,q])


func _draw() -> void:
	_threads.clear()
	if _dragging and _slot>=0 and nodes.has(_held):
		var dest: Rect2 = faces.get_child(_slot).get_rect()
		var center := faces.position+dest.get_center()
		draw_arc(center,49.,.18,6.,36,Sign.RUST,2.,true)
		draw_dashed_line(_bounds(_held).get_center(),center,Sign.RUST,2.,5.,true,true)
	for voice: Dictionary in voices:
		var a: Rect2 = _bounds(voice.a)
		var b: Rect2 = _bounds(voice.b)
		var p := Vector2(a.get_center().x,a.end.y-5)
		var q := Vector2(b.get_center().x,b.end.y-5)
		var ink := Color(Sign.INK,.7)
		var path := PackedVector2Array()
		for j: int in 37:
			var t := float(j)/36.
			path.append(p.lerp(q,t)+Vector2(0,sin(t*PI)*16+sin(j*4.6)*.75))
		_threads.append({"line":path,"heard":voice.heard})
		draw_polyline(path,ink,1.55,true)
		var count := mini(5,int(voice.count))
		for n: int in count:
			var pos := path[18]+Vector2((n-(count-1)*.5)*4.,0)
			draw_line(pos+Vector2(-2,4),pos+Vector2(2,-5),ink,1.5,true)
		if int(voice.count)>count:
			for dot: int in 3:
				draw_circle(path[18]+Vector2(15+dot*3,0),.9,ink)
		draw_circle(p,2.,ink)
		draw_circle(q,2.,ink)
	for id: String in InkRecord.sketches().get("ties",{}):
		var pair: Variant = JSON.parse_string(id)
		if not pair is Array or pair.size()!=2 or not nodes.has(pair[0]) or not nodes.has(pair[1]):
			continue
		var a: Rect2 = _bounds(pair[0])
		var b: Rect2 = _bounds(pair[1])
		var line := _route(a,b,nodes[pair[0]].get_parent()==faces,nodes[pair[1]].get_parent()==faces)
		var mid := line[1]
		if line.size()==5:
			mid = line[2]
		elif line.size()>3:
			mid = line[1].lerp(line[2],.5)
		_threads.append({"line":line,"pair":pair,"id":id})
		var struck: bool = InkRecord.sketches().get("struck",{}).has(id)
		var red := Color(Sign.RUST,.48 if struck else .9)
		if struck:
			draw_line(mid-Vector2(8,7),mid+Vector2(8,7),Sign.RUST,2.2,true)
			draw_line(mid-Vector2(7,-9),mid+Vector2(7,-9),Sign.RUST,2.3,true)
		for j: int in range(1,line.size()):
			draw_dashed_line(line[j-1],line[j],red,1.8,5,true,true)
		for point: Vector2 in [line[0],line[-1]]:
			draw_circle(point,2.8,Sign.RUST)
	if nodes.has(chosen):
		var r: Rect2 = _bounds(chosen)
		draw_arc(r.get_center(),minf(r.size.x,r.size.y)*.55,-.35,5.8,40,Sign.RUST,2.5,true)
