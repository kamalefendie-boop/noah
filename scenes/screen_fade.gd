class_name ScreenFade
extends CanvasLayer
## Затухание экрана в чёрное и обратно (#333): вход в игру, выход из неё, появление меню. Только показ.
## Без графики (headless, тесты) — мгновенно: колбэк зовётся сразу, ожиданий нет.

const LAYER: int = 100

var _shade: ColorRect
var _label: Label
var _tween: Tween
## «Продолжить» (#347): следующий показ экрана — не ровное затухание, а глаза Ноя: приоткрыл, моргнул,
## открыл. Обратный ход смерти, где взгляд сужается в точку. Один раз, потом снова обычное.
var eyes: bool = false
var lids: ColorRect
var _lid_ink: ShaderMaterial
## Веки: [насколько открыты, за сколько секунд].
const BLINK: Array = [[0.22, 0.45], [0.06, 0.22], [1.0, 0.75]]


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_shade = ColorRect.new()
	_shade.color = Color.BLACK
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.modulate.a = 0.0
	add_child(_shade)
	_label = Label.new()
	# Во весь экран: надпись меняется после раскладки, и точка в центре уводила длинный текст вправо (#503).
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 24)
	_label.add_theme_color_override("font_color", Color("c9b48a"))
	_shade.add_child(_label)
	lids = ColorRect.new()
	lids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lids.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lid_ink = ShaderMaterial.new()
	_lid_ink.shader = preload("res://scenes/menu/eyelids.gdshader")
	lids.material = _lid_ink
	lids.visible = false
	add_child(lids)


static func instant() -> bool:
	return DisplayServer.get_name() == "headless"


## Сколько длится затухание — menu.json → fade_seconds.
static func seconds() -> float:
	return 0.0 if instant() else maxf(0.0, float(MenuBackdrop.data().get("fade_seconds", 0.6)))


## В чёрное (с надписью, например «Загрузка…»), потом done.
func to_black(text: String, done: Callable) -> void:
	_label.text = text
	_run(1.0, done)


## Из чёрного — показать экран, потом done (необязательно).
func from_black(done: Callable = Callable()) -> void:
	if eyes and not instant() and is_inside_tree():
		_open_eyes(done)
		return
	eyes = false
	_shade.modulate.a = 1.0
	_run(0.0, done)


func _open_eyes(done: Callable) -> void:
	eyes = false
	if _tween != null:
		_tween.kill()
	_lid_ink.set_shader_parameter("open", 0.0)
	lids.visible = true
	_label.text = ""
	_shade.modulate.a = 0.0
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for step: Array in BLINK:
		_tween.tween_property(_lid_ink, "shader_parameter/open", float(step[0]), float(step[1]))
	_tween.tween_callback(func() -> void:
		lids.visible = false
		if done.is_valid():
			done.call())


func is_black() -> bool:
	return _shade.modulate.a >= 0.999


func _run(target: float, done: Callable) -> void:
	if _tween != null:
		_tween.kill()
	lids.visible = false
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP if target > 0.0 else Control.MOUSE_FILTER_IGNORE
	var t: float = seconds()
	if t <= 0.0 or not is_inside_tree():
		_shade.modulate.a = target
		if target == 0.0:
			_label.text = ""
		if done.is_valid():
			done.call()
		return
	_tween = create_tween()
	_tween.tween_property(_shade, "modulate:a", target, t)
	_tween.tween_callback(func() -> void:
		if target == 0.0:
			_label.text = ""
		if done.is_valid():
			done.call())
