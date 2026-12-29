extends Control
## Отдельный от игрового экрана оттиск. Экспорт получает только рисунок этого листа.
const Art = preload("res://scenes/engraving.gd")
const INK := Color("312115")
const RED := Color("772d1e")
const PAPER := Color("ead5a9")
const FORMAT := Vector2(640, 338)
var record: Dictionary
var portrait: Texture2D


static func roman(n: int) -> String:
	if n < 1 or n > 3999:
		return str(n)
	var out := ""
	for pair: Array in [[1000,"M"],[900,"CM"],[500,"D"],[400,"CD"],[100,"C"],[90,"XC"],[50,"L"],[40,"XL"],[10,"X"],[9,"IX"],[5,"V"],[4,"IV"],[1,"I"]]:
		while n >= int(pair[0]):
			n -= int(pair[0])
			out += str(pair[1])
	return out


func setup(d: Dictionary) -> void:
	record = d
	portrait = Portraits.texture("noah", "normal")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func line(at: Vector2, words: String, px: int, color: Color = INK) -> void:
	draw_string(Lettering.BOLD if px >= 24 else Lettering.TEXT, at, words, HORIZONTAL_ALIGNMENT_LEFT, 384, px, color)


func _draw() -> void:
	if record.is_empty():
		return
	var scale_by := minf(size.x / FORMAT.x, size.y / FORMAT.y)
	draw_set_transform((size - FORMAT * scale_by) * 0.5, 0, Vector2.ONE * scale_by)
	draw_rect(Rect2(Vector2.ZERO, FORMAT), PAPER)
	for w: int in [6, 10]:
		draw_rect(Rect2(Vector2.ZERO, FORMAT).grow(-w), INK, false, 1)
	for x: int in range(19,624,5):
		draw_line(Vector2(x,17),Vector2(x+3,13),Color("895e3599"),1,true)
	var d: Dictionary = record.leaf
	if portrait != null:
		draw_texture_rect(portrait, Rect2(29,39,157,196), false, Color("e1ceb2"))
	Art.seal(self, Vector2(108,275), 147, RED)
	line(Vector2(215,65), "Жизнь " + roman(int(d.life)), 34, RED)
	Art.rule(self, Vector2(215,82), 376, RED)
	var time := int(d.duration)
	line(Vector2(215,113), "Прожито  %d д. %d ч. %d мин." % [floori(float(time)/Clock.STEPS_PER_DAY),
			floori(float(time)/Clock.STEPS_PER_HOUR)%24, floori(float(time)/Clock.STEPS_PER_MINUTE)%60], 20)
	line(Vector2(215,144), "Спасений  ·  %d" % int(d.rescues), 19)
	line(Vector2(215,172), "Подставил людей  ·  %d" % int(d.betrayals), 19)
	line(Vector2(215,200), "Раскрыл тайн  ·  %d" % int(d.secrets), 19)
	Art.rule(self, Vector2(215,218), 376, RED)
	var words := ArcData.death_words(str(record.cause))
	var who := Head.death_by_of(record)
	if WorldState.npcs.has(who) and Head.faces.has(who) and InkRecord.clear_cause(str(record.cause)):
		words += " — " + ArcData.npc_name(who)
	draw_multiline_string(Lettering.ITALIC,Vector2(215,249),words,HORIZONTAL_ALIGNMENT_LEFT,391,18,3,RED)


func export_png() -> String:
	var target := SubViewport.new()
	target.size = Vector2i(FORMAT * 2.0)
	target.disable_3d = true
	target.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(target)
	var copy: Control = get_script().new()
	copy.size = FORMAT * 2.0
	copy.setup(record)
	target.add_child(copy)
	await RenderingServer.frame_post_draw
	var img := target.get_texture().get_image()
	target.queue_free()
	var path := "user://life-%d-%d.png" % [int(record.leaf.life), Time.get_ticks_usec()]
	return ProjectSettings.globalize_path(path) if img != null and img.save_png(path) == OK else ""
