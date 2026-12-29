extends Control
## Лист не открывает незнакомые места. Обе линии строятся из наблюдений Ноя.
const Sign := preload("res://scenes/afterlife/sign.gd")
const INK := Sign.INK
const RED := Sign.RUST
const HELP := "Тёмная тропа — где я шёл сейчас. Бурая — где был в прошлый раз. Круг — я. Кресты — где погиб."
var dots: Array[Vector2] = []
var start := 0
var deaths: Array[Vector2] = []
var landmarks: Dictionary = {}
var pins: Array[Sign] = []
var origin := Vector2.ZERO
var zoom := 1.
var thought := HELP
var thumb: Texture2D = CardArt.blot_texture("thumbprint",1)


func _init() -> void:
	custom_minimum_size = Vector2(194,241)
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_stretch_ratio = 1.45
	focus_mode = FOCUS_ALL
	mouse_filter = MOUSE_FILTER_PASS
	for page: Dictionary in [Head.previous_ink, Head.ink]:
		for key: String in page.get("places", []):
			dots.append(Vector2(InkRecord.cell(key)))
		if is_same(page, Head.previous_ink):
			start = dots.size()
	dots.append(Vector2(WorldState.noah_cell()))
	for d: Dictionary in Head.deaths:
		if not Head.is_breakdown(d) and d.get("arc", "") == Head.arc and int(d.get("x",-1)) >= 0:
			var pos := Vector2(d.x,d.y)
			if pos in deaths:
				continue
			deaths.append(pos)
			var where := LifeWords.place_of(d.x,d.y)
			var pin := Sign.new("cross","Здесь я погиб." if where.is_empty() else "Я погиб " + where + ".", Vector2(25,25))
			pin.tint = RED
			pins.append(pin)
			add_child(pin)
	for spot: Vector2 in dots:
		var title := LifeWords.place_of(int(spot.x),int(spot.y))
		if title.is_empty() or landmarks.has(title):
			continue
		var mark := Sign.new(symbol(title),title,Vector2(44,44))
		landmarks[title] = {"spot": spot, "icon": mark}
		add_child(mark)
	resized.connect(_place)


# Рисуем только предметы, названные в открытой подсказке. Например, кости и костёр — разные вещи.
const SYMBOLS := {"мельниц":"mill","палатк":"tent","палаток":"tent","шатёр":"tent","шатер":"tent",
	"шатра":"tent","шатре":"tent","шатру":"tent","шатро":"tent","костёр":"fire","костер":"fire",
	"костр":"fire","огн":"fire","огонь":"fire","брод":"river","берег":"river","рощ":"trees",
	"деревь":"trees","телег":"wagon","обоз":"wagon","кинжал":"knife","нож":"knife","мечом":"knife",
	"пьёт":"cup","ноч":"moon","страж":"shield","убий":"skull","убил":"skull","погиб":"skull","двор":"fence"}


static func symbol(title: String, fallback := "house") -> String:
	var text := title.to_lower()
	for separator: String in [".",",","!","?","—","«","»","(",")","-"]:
		text = text.replace(separator," ")
	for word: String in text.split(" ",false):
		if word in ["река","реке","реки","реку","рекой"]:
			return "river"
		if word in ["лес","лесу","леса","лесом","лесной","лесная"]:
			return "trees"
		if word in ["вино","вина","вине","вином"]:
			return "cup"
		if word in ["меч","меча","мечи"]:
			return "knife"
		for part: String in SYMBOLS:
			if word.begins_with(part):
				return SYMBOLS[part]
	return fallback


func _place() -> void:
	var bounds := Rect2(dots.back()-Vector2(4,3),Vector2(8,6))
	for p: Vector2 in dots + deaths:
		bounds = bounds.expand(p)
	zoom = minf((size.x-78)/bounds.size.x,(size.y-72)/bounds.size.y)
	origin = size*.5 - bounds.get_center()*zoom
	var taken: Array[Rect2] = [Rect2(size.x-70,0,70,72),Rect2(origin+dots.back()*zoom-Vector2(10,10),Vector2(20,20))]
	for i: int in pins.size():
		pins[i].position = origin+deaths[i]*zoom-pins[i].size*.5
		taken.append(pins[i].get_rect())
	for info: Dictionary in landmarks.values():
		var icon: Sign = info.icon
		var pt: Vector2 = origin+info.spot*zoom
		icon.hide()
		for j: int in 16:
			var offset := Vector2.UP.rotated(j*2.4)*(41.+3.*j)
			var corner := (pt+offset-icon.size*.5).clamp(Vector2(5,5),size-icon.size-Vector2(5,5))
			var rect := Rect2(corner,icon.size).grow(2.)
			if not taken.any(func(r: Rect2) -> bool: return r.intersects(rect)):
				icon.position = corner
				icon.show()
				taken.append(rect)
				break
	queue_redraw()


func _draw() -> void:
	if thumb != null:
		draw_texture_rect(thumb,Rect2(3,size.y-74,67,73),false,Color(INK,.33))
	for i: int in dots.size():
		var point := origin + dots[i]*zoom
		var color := Color("784021ad") if i < start else INK
		if i > 0 and i != start and dots[i].distance_to(dots[i-1]) < 8:
			var prev := origin + dots[i-1]*zoom
			var bend := prev.lerp(point,.48)+Vector2(sin(3.42*i),cos(4.3*i))*2.24
			draw_dashed_line(prev,bend,color,2.,5,true,true)
			draw_dashed_line(bend,point,color,2.,5,true,true)
		draw_circle(point,2.,color)
	for info: Dictionary in landmarks.values():
		var icon: Sign = info.icon
		if icon.visible:
			var pt: Vector2 = origin+info.spot*zoom
			var target := icon.get_rect().get_center()
			draw_line(pt, target.move_toward(pt,22.),Color(INK,.51),1.,true)
	draw_arc(origin+dots.back()*zoom,9,0,TAU,24,RED,2,true)
	var center := Vector2(size.x-35,36)
	draw_arc(center,16,0,TAU,31,Color("734520bb"),1,true)
	for i: int in 8:
		var ray := Vector2.UP.rotated(i*PI*.25)
		var side := ray.orthogonal()*3.2
		var tip := center+ray*(29 if i==0 else (11 if i%2 else 22))
		draw_line(center+side,tip,INK,1.,true)
		draw_line(center-side,tip,INK,1.,true)
		if i%2 == 0:
			draw_colored_polygon(PackedVector2Array([center,center+side,tip]),RED)
	draw_circle(center,2,INK)
