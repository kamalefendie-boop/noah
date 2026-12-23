class_name JournalFeather
extends Button
## Новое в журнале — перо над портретом (#576), вместо строк «Запомнил: …» и «В журнал: …». Что именно —
## в подсказке, щелчок открывает «Память». Само гаснет.
const SECONDS: float = 7.0
const LINES: int = 5

var lines: Array[String] = []
var _count: Label
var _left: float = 0.0


func _init() -> void:
	focus_mode = FOCUS_NONE
	mouse_filter = MOUSE_FILTER_STOP
	UiSigns.square(self, UiSigns.tex("note"), 42.0)
	size = Vector2.ONE * 42.0
	pivot_offset = size * 0.5
	_count = FightPanel.count_label(0)
	_count.position = Vector2(4, -3)
	add_child(_count)
	hide()


func add(line: String) -> void:
	if not visible:
		lines.clear()
	lines.append(line)
	_count.text = str(lines.size())
	_count.visible = lines.size() > 1
	tooltip_text = "\n".join(lines.slice(-LINES)) + ("\n…" if lines.size() > LINES else "")
	_left = SECONDS
	modulate.a = 1.0
	show()
	if is_inside_tree():
		scale = Vector2.ONE * 1.35
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)


func drop() -> void:
	_left = 0.0
	hide()


func _process(delta: float) -> void:
	if not visible or is_hovered():
		return  # пока читают подсказку — не гаснет
	_left -= delta
	modulate.a = clampf(_left / 0.6, 0.0, 1.0)
	if _left <= 0.0:
		hide()
