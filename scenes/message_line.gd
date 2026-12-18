class_name MessageLine
extends Label
## Всплывающая строка лагеря (вынесено из main.gd, #198): строки и подслушанное читаются независимо,
## в порядке поступления; каждая держится по длине текста. Срочные (kind URGENT: поймали, тревога, бой)
## встают на экран сразу, прерванная строка ждёт следующей; несколько «Запомнил» подряд (kind REMEMBER)
## — одной строкой «Запомнил: N записей» (#221, ревью UX 17.12). Только показ.

const URGENT: String = "urgent"
const REMEMBER: String = "remember"
const REMEMBER_PREFIX: String = "Запомнил: "

## Служебная строка (#337): без очереди — новая сразу сменяет прежнюю.
var replace_only: bool = false
var _waiting: Array[Dictionary] = []
var speaker: String = ""
var source: Vector2i
var _left: float = 0.0
## Текущая строка на экране: {text, who, cell, kind, count}.
var _shown: Dictionary = {}


func push(line: String, who: String = "", cell: Vector2i = Vector2i.ZERO, kind: String = "") -> void:
	var item: Dictionary = {"text": line, "who": who, "cell": cell, "kind": kind, "count": 1}
	if replace_only:
		_waiting.clear()
		_show(item)
		return
	if kind == REMEMBER:
		# Склеить с последней ждущей «Запомнил» или с той, что на экране, если ждущих нет.
		var last: Dictionary = _waiting[-1] if not _waiting.is_empty() else _shown
		if str(last.get("kind", "")) == REMEMBER:
			last["count"] = int(last["count"]) + 1
			last["text"] = remember_words(int(last["count"]))
			if last == _shown:
				_show(_shown)
			return
	if kind == URGENT:
		if not _shown.is_empty() and str(_shown.get("kind", "")) != URGENT:
			_waiting.push_front(_shown)  # прерванная строка ждёт, а не теряется
		_show(item)
		return
	_waiting.append(item)
	if text.is_empty():
		_next()


## «Запомнил: N записей» с правильным словом.
static func remember_words(n: int) -> String:
	var tail: int = n % 100
	var word: String = "записей"
	if tail < 11 or tail > 14:
		if n % 10 == 1:
			word = "запись"
		elif n % 10 >= 2 and n % 10 <= 4:
			word = "записи"
	return "%s%d %s" % [REMEMBER_PREFIX, n, word]


func _next() -> void:
	_show({} if _waiting.is_empty() else _waiting.pop_front())


func _show(item: Dictionary) -> void:
	_shown = item
	text = str(item.get("text", ""))
	speaker = str(item.get("who", ""))
	source = item.get("cell", Vector2i.ZERO)
	visible = not text.is_empty()
	_left = maxf(2.5, text.length() / 15.0)


## Текст строки на экране без того, что дописал показ (имя говорящего, #357).
func shown_text() -> String:
	return str(_shown.get("text", ""))


## Строки, которые ждут очереди (для тестов).
func waiting() -> Array[String]:
	var out: Array[String] = []
	for w: Dictionary in _waiting:
		out.append(str(w["text"]))
	return out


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
