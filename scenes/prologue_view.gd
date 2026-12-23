class_name PrologueView
extends RefCounted
## Что показывает обучение: урок и одна точка внимания (Prologue.current, Prologue.point) и поправка к
## центру обычной камеры. Положение Ноя и направление взгляда от неё не зависят. При возвращении целимся
## в новое положение, даже если Ной ушёл.
## Сама камера к задаче не уезжает (решение автора 23.12.2026, #503): показать место игрок просит сам
## (go — Tab или щелчок по плашке). Рисует точку и слова TutorialFocus.

const TRAVEL: float = 0.55
const GOLD: Color = Color("ffd36a")
## Пересчитывать точку не реже: в разговоре и меню шаги мира стоят.
const REFRESH: float = 0.1

## Показ текущей сцены; прежний заменяется, когда мир вернулся.
static var shown: PrologueView = null

var lesson: Dictionary = {}
var point: Dictionary = {}
var _elapsed: float = 0.0
var _hold: float = 0.0
var _checked_step: int = -1
var _since: float = 0.0
## Действие только что нажато: кнопку гасим сразу, не дожидаясь шага мира.
var _pressed: String = ""
var pending: Array[String] = []
var cell: Vector2i
var _place: Vector3
var light: String = ""
var button: String = ""


func _init() -> void:
	shown = self


func showing() -> bool:
	return _hold > 0.0


## Прежняя плашка «Новая задача» в exploration.gd: её заменила плашка TutorialFocus. Убрать вместе с ней
## и этой функцией, когда exploration.gd освободится (NO-511).
func offered() -> bool:
	return false


## Есть место, которое можно показать камерой.
func can_go() -> bool:
	return point.has("cell") and not showing()


## Игрок попросил показать место задачи.
func go() -> void:
	if not can_go():
		return
	cell = point["cell"]
	_place = CombatGrid.center(cell) if point["kind"] == "field" else WorldView.cell_center(cell)
	_hold = float(lesson.get("seconds", 5.0))
	_elapsed = 0.0


## Игрок уже идёт или дело сменилось — держать кадр незачем, камера едет назад.
func release() -> void:
	if showing():
		_elapsed = maxf(_elapsed, TRAVEL + _hold)


func pressed(id: String) -> void:
	if id == button:
		_pressed = id
		button = ""


func refresh() -> void:
	_checked_step = WorldState.step
	_since = 0.0
	lesson = Prologue.current()
	point = Prologue.point(lesson)
	light = str(lesson.get("light", ""))
	button = str(point["id"]) if point.get("kind", "") == "button" else ""
	if button != _pressed:
		_pressed = ""
	elif button != "":
		button = ""
	if showing() and (not WorldState.path.is_empty() or point.get("cell") != cell):
		release()
	if not showing() and point.has("cell") and point["kind"] != "field":
		cell = point["cell"]


func camera_center(home: Vector3, delta: float, available: bool) -> Vector3:
	if not Prologue.active():
		_hold = 0.0
		lesson = {}
		point = {}
		light = ""
		button = ""
		return home
	_since += delta
	if _checked_step != WorldState.step or _since >= REFRESH:
		refresh()
	return frame(home, delta if available else 0.0)


func frame(home: Vector3, delta: float) -> Vector3:
	if not showing():
		return home
	_elapsed += delta
	var left: float = 2.0 * TRAVEL + _hold - _elapsed
	if left <= 0.0:
		_hold = 0.0
		return home
	var weight: float = smoothstep(0.0, TRAVEL, minf(_elapsed, left))
	return home.lerp(_place, weight)
