extends Control
## Карта по зрительной памяти. Движение людей — только между двумя соседними наблюдениями.
const Sign := preload("res://scenes/afterlife/sign.gd")
const Chart := preload("res://scenes/afterlife/chart.gd")
const INK := Sign.INK
const RED := Sign.RUST
const MODES := ["","danger","shelter","return","erase"]
const HELP := "Круг — я. Крест — где погиб. Тёмный путь мой, бурый из прошлой жизни. Выбери знак под листом."
const SYMBOLS := {"mill":["mill","Мельница"],"big_fire":["fire","Большой костёр"],"small_fire":["fire","Малый костёр"],
	"hanging_tree":["oak","Дуб с петлёй"],"palisade":["fence","Частокол"],"captain_pavilion":["tent","Большой шатёр"],
	"woodpile":["wood","Поленница"],"kitchen":["house","Кухня"],"weapon_rack":["shield","Оружейная стойка"]}
signal explain(words: String)
var known := {}
var soil := PackedVector2Array()
var mode := ""
var origin := Vector2.ZERO
var zoom := 1.
var points: Array[Dictionary] = []
var limits: Rect2
var river: Array[Vector2] = []
var brush: Array[Vector2] = []
var routes: Array[PackedVector2Array] = []
var crossings: Array[Vector2] = []
var people := {}
var follow := ""
var hover := ""
var here := WorldState.noah_cell()
var cursor := here
var overlay := Control.new()


func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(300,323)
	mouse_filter = MOUSE_FILTER_PASS
	focus_mode = FOCUS_ALL
	focus_entered.connect(_keyboard_hint)
	focus_exited.connect(func() -> void:
		hover = ""
		queue_redraw())
	known = InkRecord.sketches().get("ground",{}).duplicate()
	known[InkRecord.mark(here)] = true
	for page: Dictionary in [Head.previous_ink,Head.ink]:
		var path := PackedVector2Array()
		for key: String in page.get("places",[]):
			path.append(Vector2(InkRecord.cell(key)))
			known[key] = true
		routes.append(path)
		_trace(page.get("seen",{}))
	routes[1].append(Vector2(here))
	limits = Rect2(Vector2(here)-Vector2(6,4),Vector2(12,8))
	for key: String in known:
		var cell := InkRecord.cell(key)
		limits = limits.expand(Vector2(cell))
		soil.append(Vector2(cell))
		if Grid.in_bush(cell):
			brush.append(Vector2(cell))
	for d: Dictionary in Head.deaths:
		if not Head.is_breakdown(d) and d.get("arc","")==Head.arc and int(d.get("x",-1))>=0:
			var site := Vector2(d.x,d.y)
			if not crossings.has(site):
				crossings.append(site)
				limits = limits.expand(site)
				known[InkRecord.mark(Vector2i(site))] = true
	if Grid.painted_camp:
		_camp()
	else:
		var names := {}
		for key: String in known:
			var cell := InkRecord.cell(key)
			var label := LifeWords.place_of(cell.x,cell.y)
			if not label.is_empty() and not names.has(label):
				_stamp(cell,Chart.symbol(label),label)
				names[label] = true
	overlay.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_pins)
	resized.connect(_fit)
	mouse_exited.connect(func() -> void:
		hover = ""
		queue_redraw())


func _trace(seen: Dictionary) -> void:
	for stamp: String in seen:
		var before: Dictionary = seen.get(str(int(stamp)-Clock.STEPS_PER_MINUTE),{})
		for who: String in seen[stamp]:
			if not before.has(who) or not WorldState.npcs.has(who):
				continue
			var a := InkRecord.cell(before[who])
			var b := InkRecord.cell(seen[stamp][who])
			if a==b or Grid.metres(a,b)>3 or not Head.faces.has(Faces.subject_of(who)):
				continue
			if not people.has(who):
				people[who] = []
			people[who].append([Vector2(a),Vector2(b)])


func _stamp(cell: Vector2i, kind: String, title: String) -> void:
	var icon := Sign.new(kind,title,Vector2(42,42))
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.focus_mode = FOCUS_NONE
	add_child(icon)
	points.append({"cell":Vector2(cell), "icon":icon})


func _camp() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://scenes/levels/camp/camp_layout.json"))
	for row: Dictionary in layout.items:
		if not row.get("enabled",true):
			continue
		var stamp: Array = SYMBOLS.get(row.id,[])
		if row.kind == "tent":
			stamp = ["tent","Палатка"]
		elif str(row.id).begins_with("cart_"):
			stamp = ["wagon","Телега"]
		if stamp.is_empty():
			continue
		var center := Vector2(row.world[0],row.world[1])
		var half := Vector2(row.size[0],row.size[1])*.5
		var angle := deg_to_rad(float(row.get("rot_deg",0)))
		var reach := ceili(half.length()+.5)
		var nearest := Vector2i(-1,-1)
		var best := INF
		for y: int in range(int(center.y)-reach,int(center.y)+reach+1):
			for x: int in range(int(center.x)-reach,int(center.x)+reach+1):
				var p := Vector2i(x,y)
				if not known.has(InkRecord.mark(p)):
					continue
				var delta := (Vector2(p)+Vector2(.5,.5)-center).rotated(-angle).abs()
				var inside := (delta-half).max(Vector2.ZERO).length()<=.21
				if row.id=="big_fire":
					inside = delta.length()<=1.21
				if inside and delta.length_squared()<best:
					nearest = p
					best = delta.length_squared()
		if nearest.x>=0:
			_stamp(nearest,stamp[0],stamp[1])
	for prop: Dictionary in ArcData.map().get("props",[]):
		if prop.get("kind","")!="bank":
			continue
		for i: int in int(prop.get("w",1)):
			var water := Vector2i(int(prop.x)+i,prop.y)
			if known.has(InkRecord.mark(water)):
				river.append(Vector2(water))
	var land: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/art/ground/ground_layout.json"))
	var ford := PackedVector2Array()
	for pair: Array in land.ford.polygon:
		ford.append(Vector2(pair[0],pair[1]))
	# Обход по координатам, чтобы сортировка ключей JSON не сдвигала знак при загрузке.
	var ford_bounds := Rect2(ford[0],Vector2.ZERO)
	for p: Vector2 in ford:
		ford_bounds = ford_bounds.expand(p)
	var winner := Vector2i(-1,-1)
	var distance := INF
	for y: int in range(floori(ford_bounds.position.y),ceili(ford_bounds.end.y)):
		for x: int in range(floori(ford_bounds.position.x),ceili(ford_bounds.end.x)):
			var spot := Vector2i(x,y)
			var at := Vector2(spot)+Vector2(.5,.5)
			var d := at.distance_squared_to(ford_bounds.get_center())
			if d<distance and known.has(InkRecord.mark(spot)) and Geometry2D.is_point_in_polygon(at,ford):
				winner = spot
				distance = d
	if winner.x>=0:
		_stamp(winner,"river","Брод")


func _fit() -> void:
	var bounds := limits
	for segment: Array in people.get(follow,[]):
		bounds = bounds.expand(segment[0]).expand(segment[1])
	zoom = maxf(.1,minf((size.x-96)/bounds.size.x,(size.y-85)/bounds.size.y))
	origin = size*.5-bounds.get_center()*zoom
	var taken: Array[Rect2] = [Rect2(_point(Vector2(here))-Vector2(11,11),Vector2(22,22))]
	for p: Vector2 in crossings:
		taken.append(Rect2(_point(p)-Vector2(8,8),Vector2(16,16)))
	for info: Dictionary in points:
		var icon: Sign = info.icon
		var spot := _point(info.cell)
		var width := clampf(zoom*2.65,23.,48.)
		icon.custom_minimum_size = Vector2.ONE*width
		icon.size = icon.custom_minimum_size
		var target := spot-icon.size*.5
		for k: int in 42:
			var slide := Vector2.UP.rotated(2.4*k)*(0. if k==0 else width*(.5+.052*k))
			var rect := Rect2((target+slide).clamp(Vector2(3,3),size-icon.size-Vector2(3,3)),icon.size)
			icon.position = rect.position
			if not taken.any(func(r: Rect2) -> bool: return r.intersects(rect)):
				break
		taken.append(icon.get_rect().grow(1))
	queue_redraw()


func _point(cell: Vector2) -> Vector2:
	return origin+cell*zoom


func _draw() -> void:
	# На знакомой земле уголь чуть растёрт пальцем. Остальной лист остаётся чистым.
	for v: Vector2 in soil:
		var seed_angle := v.x*11.3 + v.y*4.4
		var p := _point(v)
		var delta := Vector2(sin(seed_angle),cos(seed_angle*1.6))
		draw_line(p+Vector2(-.51,.17)*zoom,p+Vector2(.52,-.18)*zoom,Color(INK,.087),zoom*.94,true)
		var scratch := p+delta*zoom*.32
		draw_line(scratch,scratch+Vector2(.33,-.14)*zoom,Color(INK,.26),.9,true)
	for v: Vector2 in river:
		var t := v.x*3.7+v.y*13.5
		if sin(t)<-.67:
			continue
		var p := _point(v)+Vector2(sin(t*3.7)*.31,cos(t*7.4)*.35)*zoom
		var wave := PackedVector2Array()
		for i: int in 12:
			var x := (i-5.5)*(.115+.04*sin(t))
			wave.append(p+Vector2(x,sin(v.x*2.+x*5.+v.y)*.14-x*.15)*zoom)
		draw_polyline(wave,Color("364746a6"),clampf(zoom*.12,1.1,2.2),true)
	for v: Vector2 in brush:
		var p := _point(v)
		for j: int in 5:
			draw_line(p, p+Vector2(j*2-4,-4.-sin(j+v.x)*3),Color("4936209b"),1.2,true)
	for i: int in routes.size():
		var route := routes[i]
		var ink := INK if i==1 else Color("8a542eaa")
		for j: int in range(1,route.size()):
			if route[j-1].distance_to(route[j])>7.:
				continue
			var a := _point(route[j-1])
			var b := _point(route[j])
			var mid := a.lerp(b,.55)+Vector2(sin(j*5.),cos(j))*3.
			draw_dashed_line(a,mid,ink,1.9,4,true,true)
			draw_dashed_line(mid,b,ink,1.9,4,true,true)
	for seg: Array in people.get(follow,[]):
		var a := _point(seg[0])
		var b := _point(seg[1])
		draw_line(a,b,RED,1.8,true)
		draw_circle(b,2.6,RED)
	for info: Dictionary in points:
		var a := _point(info.cell)
		var b: Vector2 = info.icon.get_rect().get_center()
		if a.distance_to(b)>info.icon.size.x*.5:
			draw_line(a,b.move_toward(a,info.icon.size.x*.46),Color(INK,.65),1.15,true)
			draw_circle(a,1.7,INK)
	draw_arc(_point(Vector2(here)),8,0,TAU,24,RED,2,true)
	for v: Vector2 in crossings:
		var p := _point(v)
		for side: int in [-1,1]:
			draw_line(p-Vector2(side*6,6),p+Vector2(side*6,6),RED,2,true)
	overlay.queue_redraw()


func _draw_pins() -> void:
	var pins: Dictionary = InkRecord.sketches().get("pins",{})
	for key: String in pins:
		var p := _point(Vector2(InkRecord.cell(key)))
		overlay.draw_circle(p,9,Color("e4be85dc"))
		var ink := RED if pins[key]=="danger" else INK
		if pins[key]=="return":
			overlay.draw_arc(p,6,0,TAU,19,ink,2.,true)
			overlay.draw_circle(p,2.,ink)
		else:
			overlay.draw_polyline(PackedVector2Array([p+Vector2(-7,5),p+Vector2(0,-6),p+Vector2(7,5)]),ink,2.,true)
			if pins[key]=="danger":
				overlay.draw_line(p+Vector2(-7,5),p+Vector2(7,5),ink,2.,true)
	if hover!="":
		overlay.draw_arc(_point(Vector2(InkRecord.cell(hover))),11,0.,TAU,28,RED,1.1,true)


func _nearest(at: Vector2) -> String:
	var pins: Dictionary = InkRecord.sketches().get("pins",{})
	# Если значки касаются, щелчок получает верхний, как при отрисовке.
	for i: int in range(points.size()-1,-1,-1):
		var info := points[i]
		if info.icon.get_rect().has_point(at):
			var spot := InkRecord.mark(Vector2i(info.cell))
			if mode!="erase" or pins.has(spot):
				return spot
	var closest := maxf(10.,zoom*.86)
	var result := ""
	var spots := pins if mode=="erase" else known
	var center := Vector2i(((at-origin)/zoom).round())
	var radius := ceili(closest/zoom)
	for y: int in range(center.y-radius,center.y+radius+1):
		for x: int in range(center.x-radius,center.x+radius+1):
			var key := InkRecord.mark(Vector2i(x,y))
			if not spots.has(key):
				continue
			var d := at.distance_to(_point(Vector2(x,y)))
			if d < closest:
				result = key
				closest = d
	return result


func _keyboard_hint() -> void:
	hover = InkRecord.mark(cursor)
	var text := "Стрелки двигают круг по карте. Enter ставит или стирает выбранный знак."
	for info: Dictionary in points:
		if Vector2i(info.cell)==cursor:
			text = info.icon.thought
			break
	if not known.has(hover):
		text = "Здесь я ещё не был."
	explain.emit(text)
	queue_redraw()


func _pin(key: String) -> void:
	if key=="" or not InkRecord.annotate("pins",key,"" if mode=="erase" else mode):
		explain.emit("Здесь нечего стирать." if mode=="erase" else "Нужно знакомое место и свободное поле на листе.")
		return
	explain.emit("Стёр." if mode=="erase" or not InkRecord.sketches().pins.has(key) else "Запомню это место.")
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		var moves := {KEY_LEFT:Vector2i.LEFT,KEY_RIGHT:Vector2i.RIGHT,KEY_UP:Vector2i.UP,KEY_DOWN:Vector2i.DOWN}
		if moves.has(event.keycode):
			cursor = (cursor+Vector2i(moves[event.keycode])).clamp(Vector2i(limits.position),Vector2i(limits.end))
			_keyboard_hint()
			accept_event()
		elif mode!="" and event.is_action_pressed("ui_accept"):
			_pin(InkRecord.mark(cursor))
			accept_event()
	if event is InputEventMouseMotion:
		if mode=="":
			for i: int in range(points.size()-1,-1,-1):
				var info := points[i]
				if info.icon.get_rect().has_point(event.position):
					explain.emit(info.icon.thought)
					return
			var tip := HELP if InkRecord.editable() else "Круг — я. Крест — где погиб. Пометки временно недоступны."
			explain.emit(tip if follow=="" else "Красным — где я видел этого человека. Пропуски я не заполнял.")
		else:
			hover = _nearest(event.position)
			queue_redraw()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and mode!="":
		accept_event()
		var key := _nearest(event.position)
		if not key.is_empty():
			cursor = InkRecord.cell(key)
		_pin(key)
