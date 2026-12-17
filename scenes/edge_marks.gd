class_name EdgeMarks
extends Control
## Внимание над людьми и у края экрана (вынесено из main.gd, #198). Треугольник указывает на
## человека за кадром.

var marks: Array[Dictionary] = []


func _draw() -> void:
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
