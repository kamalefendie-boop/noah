class_name ScreenFade
extends CanvasLayer
## Затухание экрана в чёрное и обратно (#333): вход в игру, выход из неё, появление меню. Только показ.
## Без графики (headless, тесты) — мгновенно: колбэк зовётся сразу, ожиданий нет.

const LAYER: int = 100

var _shade: ColorRect
var _label: Label
var _tween: Tween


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
	_shade.modulate.a = 1.0
	_run(0.0, done)


func is_black() -> bool:
	return _shade.modulate.a >= 0.999


func _run(target: float, done: Callable) -> void:
	if _tween != null:
		_tween.kill()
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
