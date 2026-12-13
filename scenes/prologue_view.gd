class_name PrologueView
extends RefCounted
## Временная поправка к центру обычной камеры. Положение Ноя и направление взгляда
## от неё не зависят. При возвращении целимся в новое положение, даже если Ной ушёл.

const ESTABLISH: float = 0.7
const TRAVEL: float = 0.55
const GOLD: Color = Color("ffd36a")

var _elapsed: float = 0.0
var _hold: float = 0.0
var _home_time: float = 0.0
var _button_cell: Vector2i
var pending: Array[String] = []
var cell: Vector2i
var light: String = ""
var button: String = ""


func showing() -> bool:
	return _hold > 0.0


func begin(focus: Dictionary, here: Vector2i) -> void:
	cell = focus["cell"]
	light = str(focus["light"])
	if focus["button"] != "":
		button = str(focus["button"])
		_button_cell = here
	_hold = float(focus["seconds"])
	_elapsed = 0.0


func pressed(id: String) -> void:
	if id == button:
		button = ""


func camera_center(home: Vector3, delta: float, available: bool) -> Vector3:
	if not Prologue.active():
		pending.clear()
		_hold = 0.0
		_home_time = 0.0
		light = ""
		button = ""
		return home
	var here: Vector2i = WorldState.noah_cell()
	if here != _button_cell:
		button = ""
	if not showing() and available:
		# Показываем Ноя до первого перевода взгляда и между двумя подсказками.
		if _home_time < ESTABLISH:
			_home_time += delta
			return home
		var focus: Dictionary = Prologue.take_focus(pending)
		if not focus.is_empty():
			begin(focus, here)
	return frame(home, delta if available else 0.0)


func frame(home: Vector3, delta: float) -> Vector3:
	if not showing():
		return home
	_elapsed += delta
	var left: float = 2.0 * TRAVEL + _hold - _elapsed
	if left <= 0.0:
		_hold = 0.0
		_home_time = 0.0
		light = ""
		return home
	var weight: float = smoothstep(0.0, TRAVEL, minf(_elapsed, left))
	return home.lerp(WorldView.cell_center(cell), weight)
