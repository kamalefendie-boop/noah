class_name PrologueView
extends RefCounted
## Временная поправка к центру обычной камеры. Положение Ноя и направление взгляда
## от неё не зависят. При возвращении целимся в новое положение, даже если Ной ушёл.
## Сама камера к новой задаче не уезжает (решение автора 23.12.2026, #503): цель и кнопка подсвечены
## сразу, а показать место игрок просит сам (go — Tab или щелчок по плашке «Новая задача»).

const ESTABLISH: float = 0.7
const TRAVEL: float = 0.55
const GOLD: Color = Color("ffd36a")

var _elapsed: float = 0.0
var _hold: float = 0.0
var _home_time: float = 0.0
var _button_cell: Vector2i
var _button_visible: bool = false
var _checked_step: int = -1
var pending: Array[String] = []
var cell: Vector2i
var light: String = ""
var button: String = ""
## Задача, место которой можно посмотреть: {cell, seconds, …} или пусто.
var offer: Dictionary = {}
## Ближе стольких клеток показывать нечего: цель и так на экране.
const ARRIVED: int = 4


func showing() -> bool:
	return _hold > 0.0


## Есть что показать, и игрок ещё не там.
func offered() -> bool:
	return not offer.is_empty() and not showing()


## Игрок попросил показать место задачи.
func go() -> void:
	if not offered():
		return
	_hold = float(offer["seconds"])
	_elapsed = 0.0


## Новая задача: подсветка и кнопка сразу, камера остаётся на Ное.
func propose(focus: Dictionary, here: Vector2i) -> void:
	begin(focus, here)
	_hold = 0.0
	offer = focus


func begin(focus: Dictionary, here: Vector2i) -> void:
	cell = focus["cell"]
	light = str(focus["light"])
	if focus["button"] != "":
		button = str(focus["button"])
		_button_visible = false
		_checked_step = -1
		_track_button(here)
	_hold = float(focus["seconds"])
	_elapsed = 0.0


func pressed(id: String) -> void:
	if id == button:
		button = ""
		light = ""


## У далёкой цели кнопки ещё нет. Уход с клетки гасит её только после появления.
func _track_button(here: Vector2i) -> void:
	if button == "":
		return
	if _button_visible:
		if here != _button_cell:
			button = ""
		return
	if _checked_step == WorldState.step and here == _button_cell:
		return
	_checked_step = WorldState.step
	_button_cell = here
	var actions: Array[Dictionary] = Actions.available_all()
	for i: int in range(mini(actions.size(), Actions.MAX_BUTTONS)):
		if actions[i]["id"] == button:
			_button_visible = true
			break


func camera_center(home: Vector3, delta: float, available: bool) -> Vector3:
	if not Prologue.active():
		pending.clear()
		_hold = 0.0
		_home_time = 0.0
		light = ""
		button = ""
		offer = {}
		return home
	var here: Vector2i = WorldState.noah_cell()
	_track_button(here)
	if not showing() and available:
		# Показываем Ноя до первого перевода взгляда и между двумя подсказками.
		if _home_time < ESTABLISH:
			_home_time += delta
			return home
		var focus: Dictionary = Prologue.take_focus(pending)
		if not focus.is_empty():
			propose(focus, here)
	if offered() and Rules.dist(here, cell) <= ARRIVED:
		offer = {}
	return frame(home, delta if available else 0.0)


func frame(home: Vector3, delta: float) -> Vector3:
	if not showing():
		return home
	_elapsed += delta
	var left: float = 2.0 * TRAVEL + _hold - _elapsed
	if left <= 0.0:
		_hold = 0.0
		_home_time = 0.0
		if offer.is_empty():
			light = ""
		return home
	var weight: float = smoothstep(0.0, TRAVEL, minf(_elapsed, left))
	return home.lerp(WorldView.cell_center(cell), weight)
