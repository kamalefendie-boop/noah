class_name SleepShow
extends CanvasLayer
## Только показ сна. Срок и причину пробуждения всегда определяет обычный шаг мира.

const FADE_OUT: float = 0.65
const FADE_IN: float = 5.0
const ALARM_FADE_IN: float = 1.0
var _shade: ColorRect
var _wash := ShaderMaterial.new()
var _dark: float = 0.0
var _duration: float = FADE_IN
var _rising: bool = false


func _ready() -> void:
	layer = 3  # над строками лагеря, под показом смерти
	_wash.shader = preload("res://shaders/ink_sleep.gdshader")
	_shade = ColorRect.new()
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	clear()


static func can_skip(mode: String, blocked: bool, rewinding: bool, outcome: String) -> bool:
	return mode in ["bed", "collapse"] and not blocked and not rewinding and outcome.is_empty()


static func fade_seconds(reason: String) -> float:
	return ALARM_FADE_IN if reason in ["noise", "caught", "combat"] else FADE_IN


func clear() -> void:
	_dark = 0.0
	_rising = false
	visible = false


func wake(reason: String) -> void:
	_duration = fade_seconds(reason)
	_rising = true


## Подъём из приседа виден во второй половине осветления.
func crouch() -> float:
	return smoothstep(0.0, 0.65, _dark) if _rising else 0.0


## true — экран уже чёрный, можно пропускать отрисовку.
func tick(delta: float, sleeping: bool) -> bool:
	if sleeping and not visible:
		_shade.material = null if Settings.calm_flashback_on() else _wash
	if sleeping:
		_rising = false
		_dark = move_toward(_dark, 1.0, delta / FADE_OUT)
	else:
		_dark = move_toward(_dark, 0.0, delta / _duration)
	visible = _dark > 0.0
	_shade.color = Color(0, 0, 0, smoothstep(0.0, 1.0, _dark))
	return sleeping and _dark >= 1.0
