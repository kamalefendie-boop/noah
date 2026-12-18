class_name GradeLayer
extends CanvasLayer
## Общий слой (решение автора 13.12, #371): палитра (таблица цвета) и бумажное зерно поверх всего
## экрана — игры, меню, паузы и интерфейса. Сводит арт из разных генераций в одну руку.
## Автозагрузка, поэтому переживает переход «меню ↔ игра». Один проход на экран, мышь не ловит.
## Только показ: мир и детерминизм не трогает. Числа — data/grade.json; выключатель — Settings.paper_grade
## («Бумага и цвет» в настройках), F4 — в отладочной сборке.

const SHADER: String = "res://assets/grade/noah_grade.gdshader"
const LUT: String = "res://assets/grade/noah_grade_lut_32.png"
const PAPER: String = "res://assets/grade/paper_grain_512.png"
const DATA: String = "res://data/grade.json"
## Выше всех слоёв игры и монитора производительности (Display — 120).
const LAYER: int = 127
const NUMBERS: Array[String] = ["lut_strength", "grain_strength", "paper_px"]

var rect: ColorRect
var material: ShaderMaterial


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	material = ShaderMaterial.new()
	material.shader = load(SHADER) as Shader
	material.set_shader_parameter("lut", load(LUT) as Texture2D)
	material.set_shader_parameter("paper", load(PAPER) as Texture2D)
	var numbers: Dictionary = read_numbers()
	for key: String in NUMBERS:
		material.set_shader_parameter(key, float(numbers[key]))
	rect = ColorRect.new()
	rect.name = "Grade"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.material = material
	add_child(rect)
	Settings.load_once()
	apply_setting()


## Числа слоя из данных; нет файла или поля — ошибка в лог и слой выключен (без запасных чисел в коде).
static func read_numbers() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
	var out: Dictionary = {}
	if not parsed is Dictionary:
		push_error("GradeLayer: нет %s" % DATA)
		return {"lut_strength": 0.0, "grain_strength": 0.0, "paper_px": 512.0}
	for key: String in NUMBERS:
		var v: Variant = (parsed as Dictionary).get(key)
		if not (v is float or v is int):
			push_error("GradeLayer: в %s нет числа «%s»" % [DATA, key])
			return {"lut_strength": 0.0, "grain_strength": 0.0, "paper_px": 512.0}
		out[key] = float(v)
	return out


## Включить или выключить по настройке «Бумага и цвет».
func apply_setting() -> void:
	visible = Settings.paper_grade


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F4 and OS.is_debug_build():
		Settings.paper_grade = not Settings.paper_grade
		Settings.save()
		apply_setting()
		get_viewport().set_input_as_handled()
