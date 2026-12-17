class_name BreakdownShow
extends ColorRect
## Срыв на экране (вынесено из hud.gd, #198): затемнение, пока срыв считается, потом моменты «Ной
## сидит» по одному (время словами и что было). Только интерфейс: моменты даёт
## Development.breakdown_ready.

## Сколько секунд держится один момент.
const MOMENT_SECONDS: float = 4.0

var label: Label
## Показ срыва: [{at, text}], текущий номер, время.
var _moments: Array = []
var _moment_i: int = -1
var _moment_left: float = 0.0


func _init() -> void:
	color = Color(0, 0, 0, 0.92)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	label = Label.new()
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	add_child(label)
	visible = false


## Срыв ещё считается (Development.breakdown_tick): затемнение без текста, моменты — потом.
func show_wait() -> void:
	if visible and _moment_i < 0 and label.text == "…":
		return
	_moments = []
	_moment_i = -1
	label.text = "…"
	visible = true


func play(moments: Array) -> void:
	_moments = moments
	_moment_i = -1
	visible = true
	next_moment()


func next_moment() -> void:
	_moment_i += 1
	if _moment_i >= _moments.size():
		_moment_i = -1
		visible = false
		return
	var m: Dictionary = _moments[_moment_i]
	label.text = "%s\n\n%s" % [DayTasks.moment_words(int(m["at"])), m["text"]]
	_moment_left = MOMENT_SECONDS


## Ход показа (вызывает Hud._process, чтобы порядок кадра не менялся).
func tick(delta: float) -> void:
	if _moment_i >= 0:
		_moment_left -= delta
		if _moment_left <= 0.0:
			next_moment()
