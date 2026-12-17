class_name EdgeTone
extends Control
## Тон по краю экрана (вынесено из camp.gd, #198): где Ноя возьмут (раздел 9, «Зоны»; ревью
## избыточности B8 — не штриховка, штриховка только у того, чего Ной не видит). 1 — подозрительно
## (лёгкий), 2 — запрещено (густой).

const BANDS: int = 12
var level: int = 0
var _shown: float = 0.0


func set_level(l: int) -> void:
	level = l


func _process(delta: float) -> void:
	var target: float = [0.0, 0.45, 0.9][clampi(level, 0, 2)]
	if absf(_shown - target) > 0.005:
		_shown = move_toward(_shown, target, delta * 1.5)
		queue_redraw()


func _draw() -> void:
	if _shown <= 0.0:
		return
	var w: float = minf(size.x, size.y) * 0.09
	for i: int in range(BANDS):
		var t: float = float(i) / BANDS
		var inset: float = w * t
		var a: float = _shown * (1.0 - t) * 0.22
		var c: Color = Color(0.08, 0.03, 0.02, a)
		var band: float = w / BANDS + 0.5
		draw_rect(Rect2(inset, inset, size.x - inset * 2.0, band), c)
		draw_rect(Rect2(inset, size.y - inset - band, size.x - inset * 2.0, band), c)
		draw_rect(Rect2(inset, inset + band, band, size.y - (inset + band) * 2.0), c)
		draw_rect(Rect2(size.x - inset - band, inset + band, band, size.y - (inset + band) * 2.0), c)
