class_name CrackOverlay
extends Control
## Трещина поверх портрета Ноя после срыва — как на расколотой гравюрной доске (вынесено из
## hud.gd, #198). Тем же слоем — карта под кляксой.


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var main: PackedVector2Array = [Vector2(w * 0.62, 0), Vector2(w * 0.55, h * 0.18), Vector2(w * 0.6, h * 0.33),
			Vector2(w * 0.47, h * 0.52), Vector2(w * 0.52, h * 0.7), Vector2(w * 0.4, h)]
	draw_polyline(main, Color(0.05, 0.04, 0.03), 3.0)
	draw_polyline(PackedVector2Array([Vector2(w * 0.6, h * 0.33), Vector2(w * 0.78, h * 0.42), Vector2(w, h * 0.4)]),
			Color(0.05, 0.04, 0.03), 2.0)
	draw_polyline(PackedVector2Array([Vector2(w * 0.47, h * 0.52), Vector2(w * 0.28, h * 0.6), Vector2(w * 0.12, h * 0.58)]),
			Color(0.05, 0.04, 0.03), 2.0)
