class_name EdgeMarks
extends Control
## Внимание над людьми и у края экрана (вынесено из main.gd, #198). Треугольник указывает на
## человека за кадром.

var marks: Array[Dictionary] = []
const HEAR: Color = Color("a2e0ec")
const SEARCH: Color = Color("ffc570")
const INK: Color = Color("1a1210ee")
var _exposed: bool = false
var _flash: float = 0.0
var _fade: Tween


func exposure(active: bool) -> void:
	if active == _exposed:
		return
	_exposed = active
	if _fade != null:
		_fade.kill()
	_flash = .62 if active else 0.
	if active:
		_fade = create_tween()
		_fade.tween_property(self, "_flash", 0., .48)
	queue_redraw()


func _draw() -> void:
	if _flash > .001:
		for i: int in 6:
			draw_rect(Rect2(Vector2.ZERO, size).grow(-2. - 4. * i),
					Color(StealthOverlay.BORDERS.forbidden, _flash * (1. - i / 6.)), false, 4.)
	var font: Font = ThemeDB.fallback_font
	for m: Dictionary in marks:
		var p: Vector2 = m["pos"]
		var d: Vector2 = m["dir"]
		if bool(m["edge"]):
			var side: Vector2 = Vector2(-d.y, d.x)
			var col: Color = Color("ed6356") if bool(m["enemy"]) else Color("e9e0c8")
			if m["mark"] == "⚑":
				col = Wayfinding.GOLD
			if bool(m["alert"]):
				col = Color("f3b35a")
			draw_colored_polygon(PackedVector2Array([p + d * 9.0, p - d * 5.0 + side * 7.0, p - d * 5.0 - side * 7.0]), col)
			p -= d * 23.0
		var mark: String = str(m["mark"])
		if mark == HuntMark.MARK:
			HuntMark.paint(self, p)
			continue
		if m.has("search_at"):
			_search_site(m.feet, m.search_at)
		if m.get("hears", false):
			var ear: Vector2 = p if mark == "hear" else p + Vector2(-32, 0)
			draw_circle(ear, 14, INK, true, -1, true)
			draw_arc(ear + Vector2(0, -2), 6.4, -PI, .76, 20, HEAR, 2., true)
			draw_polyline(PackedVector2Array([ear + Vector2(4.6, 2.4), ear + Vector2(2, 5),
					ear + Vector2(1, 8), ear + Vector2(-2, 9), ear + Vector2(-5, 6)]), HEAR, 2., true)
			draw_arc(ear + Vector2(0, -2), 3., -PI, 1.7, 14, HEAR, 1.6, true)
			if mark == "hear":
				continue
		if mark in ["search", "lost", "seen", "watch"]:
			draw_circle(p, 14, INK, true, -1, true)
			if mark == "search":
				draw_circle(p - Vector2(2, 2), 5.5, SEARCH, false, 2.2, true)
				draw_line(p + Vector2(2, 2), p + Vector2(8, 8), SEARCH, 3.0, true)
			else:
				var ink: Color = Color("ff8061") if mark == "seen" else SEARCH
				for sign_y: float in [-1.0, 1.0]:
					draw_polyline(PackedVector2Array([p + Vector2(-9,0), p + Vector2(-4,5*sign_y), p + Vector2(3,5*sign_y), p + Vector2(9,0)]), ink, 1.6, true)
				draw_circle(p, 2.6, ink, true, -1, true)
				if mark == "lost":
					draw_line(p + Vector2(-8,8), p + Vector2(8,-8), INK, 5, true)
					draw_line(p + Vector2(-8,8), p + Vector2(8,-8), ink, 2.4, true)
				elif mark == "watch":
					draw_arc(p, 13, -PI/2, TAU * float(m.fill) - PI/2, 36, ink, 2.5, true)
			continue
		if mark != "":
			var mc: Color = Color(1.0, 0.45, 0.35) if mark == "!" else Color(1.0, 0.85, 0.4)
			draw_circle(p, 14.0, Color("16151ce6"), true, -1, true)
			if mark == "⚑":
				draw_line(p + Vector2(-5, -8), p + Vector2(-5, 8), mc, 2.0, true)
				draw_colored_polygon(PackedVector2Array([p + Vector2(-4, -8), p + Vector2(8, -4), p + Vector2(-4, 1)]), mc)
				continue
			if mark == "?":
				draw_arc(p, 13.0, -PI / 2, TAU * float(m["fill"]) - PI / 2, 40, mc, 2.5, true)
			draw_string(font, p + Vector2(-10, 7), mark, HORIZONTAL_ALIGNMENT_CENTER, 20, 20, mc)

func _search_site(feet: Vector2, spot: Vector2) -> void:
	var d: Vector2 = feet.direction_to(spot)
	if feet.distance_to(spot) > 56.0:
		for pen: Array in [[INK, 3.5], [SEARCH, 1.5]]:
			draw_dashed_line(feet + d * 20.0, spot - d * 22.0, pen[0], pen[1], 7.0, true, true)
	for i: int in 4:
		var a: float = float(i) * PI * 0.5
		draw_arc(spot, 16.0, a + 0.18, a + 1.28, 12, INK, 4.0, true)
		draw_arc(spot, 16.0, a + 0.18, a + 1.28, 12, SEARCH, 1.8, true)
