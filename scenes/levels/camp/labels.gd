extends Control
## Привязка подписи к верхушке болванки. Если подписи сближаются,
## выносим следующую в свободное место и соединяем с точкой на объекте.
var camera: Camera3D
var markers: Array[Dictionary] = []
var previous: Transform3D
var previous_zoom: float = -1.
var previous_size: Vector2
var panel: StyleBoxFlat = StyleBoxFlat.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.bg_color = Color("201c18ed")
	panel.border_color = Color("998367")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(5)


func mark(node: Node3D, title: String, height: float, plan_only: bool = false) -> void:
	markers.append({"plan":plan_only,"node":node,"title":title,"top":Vector3.UP*height})


func _process(_delta: float) -> void:
	if camera==null or not visible:
		return
	if previous!=camera.global_transform or previous_zoom!=camera.size or previous_size!=size:
		previous = camera.global_transform
		previous_zoom = camera.size
		previous_size = size
		queue_redraw()


func _draw() -> void:
	if camera==null:
		return
	var font: Font = ThemeDB.fallback_font
	var px: int = clampi(roundi(size.y/68.),13,19)
	var taken: Array[Rect2] = []
	var captions: Array[Dictionary] = []
	for marker: Dictionary in markers:
		var obj: Node3D = marker.node
		if not obj.visible or (marker.plan and camera.size < 30.):
			continue
		var point: Vector3 = obj.global_position + marker.top
		var p: Vector2 = camera.unproject_position(point)
		if camera.is_position_behind(point) or not Rect2(Vector2.ZERO,size).has_point(p):
			continue
		var lines: PackedStringArray = _wrap(marker.title)
		var width: float = 0.
		for line: String in lines:
			width = maxf(width,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)
		var extent: Vector2 = Vector2(width+20.,lines.size()*(px+3)+12.)
		var rect: Rect2
		if marker.plan:
			rect = Rect2((p-extent*.5).round(),extent)
		else:
			rect = _place(p,extent,taken)
		taken.append(rect.grow(3.))
		captions.append({"lines":lines,"rect":rect})
		if marker.plan:
			continue
		var hit: Vector2 = p.clamp(rect.position,rect.end)
		draw_line(p,hit,Color("221a15"),3.,true)
		draw_line(p,hit,Color("e7cc95"),1.,true)
		draw_circle(p,3.,Color("e7cc95"))
	for label: Dictionary in captions:
		var box: Rect2 = label.rect
		draw_style_box(panel,box)
		var pos: Vector2 = box.position+Vector2(0,px+5.)
		for line: String in label.lines:
			draw_string(font,pos,line,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,px,Color("fff0d6"))
			pos.y += px+3


func _wrap(title: String) -> PackedStringArray:
	var lines: PackedStringArray = []
	var line: String = ""
	for word: String in title.split(" "):
		if line.length()+word.length()>23:
			lines.append(line)
			line = ""
		line = (line+" "+word).strip_edges()
	lines.append(line)
	return lines


func _place(p: Vector2, extent: Vector2, taken: Array[Rect2]) -> Rect2:
	var rect: Rect2 = Rect2(p,extent)
	# В плотной цепочке объектов у края плана используем свободное поле сбоку.
	if camera.size >= 30. and p.x>size.x*.74 and extent.x<size.x-p.x-46.:
		var col: Rect2 = Rect2((p+Vector2(35.,-extent.y*.5)).round(),extent)
		var fits: bool = col.position.y>5. and col.end.y<size.y-5.
		for other: Rect2 in taken:
			if other.intersects(col.grow(4.)):
				fits = false
		if fits:
			return col
	var best: Rect2 = rect
	var least: float = INF
	for ring: int in 8:
		for shift: float in [0.,-.64,.64,-1.2,1.2]:
			for side: float in [-1.,1.]:
				var center: Vector2 = p + Vector2(shift*extent.x,side*(extent.y*.5+17.+ring*34.))
				rect.position = (center-extent*.5).clamp(Vector2.ONE*6.,size-extent-Vector2.ONE*6.).round()
				var overlap: float = 0.
				for other: Rect2 in taken:
					overlap += other.intersection(rect.grow(3.)).get_area()
				var cost: float = p.distance_to(rect.get_center()) + overlap*10.
				if rect.has_point(p):
					cost += 300.
				if cost < least:
					best = rect
					least = cost
		if least < 50.+ring*34.:
			break
	return best
