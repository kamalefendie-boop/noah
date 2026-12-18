class_name VisEye
extends Control
## Глазок видимости у портрета (скрытность; вынесено из main.gd, #198): 2 — светло, 1 — полумрак,
## 0 — темно, -1 — замер или спрятался (видно только вплотную). Ной крадётся — два следа рядом.
## Только показ.

var level: int = 2
var sneaking: bool = false


func set_level(l: int, sneak: bool) -> void:
	if l == level and sneak == sneaking:
		return
	level = l
	sneaking = sneak
	tooltip_text = "Меня видно: " + (["темно", "полумрак", "светло"][l] if l >= 0 else "замер — только вплотную")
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
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(25):
		var t: float = PI * float(i) / 24.0
		pts.append(c + Vector2(-cos(t) * w, -sin(t) * h))
	for i: int in range(1, 25):
		var t: float = PI * float(i) / 24.0
		pts.append(c + Vector2(cos(t) * w, sin(t) * h))
	draw_polyline(pts, ink, 2.0)
	var fill: Color = Color(0.95, 0.85, 0.5, [0.15, 0.5, 1.0][level])
	draw_circle(c, h * 0.75, fill)
