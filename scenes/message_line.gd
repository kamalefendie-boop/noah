class_name MessageLine
extends Label
## Всплывающая строка лагеря (вынесено из camp.gd, #198): строки и подслушанное читаются независимо,
## в порядке поступления; каждая держится по длине текста.

var _waiting: Array[Dictionary] = []
var speaker: String = ""
var source: Vector2i
var _left: float = 0.0


func push(line: String, who: String = "", cell: Vector2i = Vector2i.ZERO) -> void:
	_waiting.append({"text": line, "who": who, "cell": cell})
	if text.is_empty():
		_next()


func _next() -> void:
	var item: Dictionary = {} if _waiting.is_empty() else _waiting.pop_front()
	text = str(item.get("text", ""))
	speaker = str(item.get("who", ""))
	source = item.get("cell", Vector2i.ZERO)
	visible = not text.is_empty()
	_left = maxf(2.5, text.length() / 15.0)


func tick(delta: float) -> void:
	if text.is_empty():
		return
	_left -= delta
	if _left <= 0.0:
		_next()


func clear() -> void:
	_waiting.clear()
	_next()


## Убрать строку: если она на экране — сразу следующая из очереди.
func drop(line: String) -> void:
	for i: int in range(_waiting.size() - 1, -1, -1):
		if _waiting[i]["text"] == line:
			_waiting.remove_at(i)
	if text == line:
		_next()
