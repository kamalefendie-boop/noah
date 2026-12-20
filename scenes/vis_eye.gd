class_name VisEye
extends Control
## Свет и укрытие у портрета (скрытность; вынесено из main.gd, #198): 2 — светло, 1 — полумрак,
## 0 — темно, -1 — замер или спрятался (видно только вплотную). Ной крадётся — два следа рядом.
## Только показ.

var level: int = 2
var sneaking: bool = false


func set_level(l: int, sneak: bool) -> void:
	if l == level and sneak == sneaking:
		return
	level = l
	sneaking = sneak
	tooltip_text = "Освещение · " + (["темно", "полумрак", "светло"][l] if l >= 0 else "замер — только вплотную")
	if sneaking:
		tooltip_text += "\nНой крадётся"
	queue_redraw()


func tracks_rect() -> Rect2:
	if not sneaking:
		return Rect2()
	# У компактного глаза справа начинается подпись освещения.
	var box: Vector2 = Vector2(14, 16)
	var x: float = -box.x - 4.0 if size.x < box.x * 2.0 else size.x + 4.0
	return Rect2(Vector2(x, floorf((size.y - box.y) * 0.5)), box)


func _draw() -> void:
	var c: Vector2 = size / 2.0
	var w: float = size.x / 2.0 - 2.0
	var h: float = size.y / 2.0 - 2.0
	var ink: Color = Color(0.9, 0.82, 0.6)
	# Два следа у глазка остаются и когда Ной замер.
	var tracks: Rect2 = tracks_rect()
	if tracks.has_area():
		for offset: Vector2 in [Vector2(3, 5), Vector2(10, 1)]:
			var foot: Vector2 = tracks.position + offset
			draw_line(foot, foot + Vector2(0, 5), ink, 4.0, true)
			draw_circle(foot + Vector2(0, 8), 1.7, ink)
	if level < 0:
		draw_line(c - Vector2(w, 0), c + Vector2(w, 0), ink, 2.0)  # закрытый глаз
		for i: int in range(-2, 3):
			draw_line(c + Vector2(w * 0.4 * float(i), 0), c + Vector2(w * 0.45 * float(i), h * 0.6), ink, 1.5)
		return
	var radius: float = minf(w, h)
	if level == 2:
		draw_circle(c, radius * 0.54, ink)
		for i: int in 8:
			var ray: Vector2 = Vector2.RIGHT.rotated(TAU * i / 8.0)
			draw_line(c + ray * radius * 0.75, c + ray * radius * 1.15, ink, 1.5, true)
	else:
		draw_circle(c, radius, ink)
		draw_circle(c + Vector2(radius * (0.8 if level == 1 else 0.46), -2), radius, Color("271f18"))
