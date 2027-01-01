extends "res://scenes/exploration/exploration.gd"
## Пробные бои (#528): обычная сцена игры, где вместо прохождения — список боёв и итог.
## Ной не возвращается после смерти: показ падения, потом итог.

const FALL_SECONDS: float = 2.4
const END_SECONDS: float = 1.4

var arena: ArenaMenu
var fight: String = ""
var _turn: int = 0
var _knives: int = 0
var _said: Array[String] = []
var _ending: bool = false
var _preparing_fight := false
var _dying: bool = false
var _hidden_layers: Array[CanvasLayer] = []
var _back: bool
var _finisher: AnimationPlayer
var _fall_started: bool = false


func _ready() -> void:
	ArenaSession.enter()
	_prepare_scene()
	ArenaSession.set_up(str(ArenaSession.fights()[0]["id"]))
	_start_play()
	Combat.combat_ended.connect(_on_fight_ended)
	Combat.combat_log.connect(_on_fight_line)
	_pause.fade = null
	_pause._loss_of = func() -> Dictionary: return {"point": false}
	_pause._to_menu = _open_list
	_pause.visibility_changed.connect(func() -> void: _pause.menu_button.text = "К списку боёв")
	arena = ArenaMenu.new()
	add_child(arena)
	arena.picked.connect(play)
	arena.left.connect(_leave)
	_open_list()


func _freeze(on: bool) -> void:
	Clock.running = not on
	process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


func _open_list() -> void:
	_freeze(true)
	arena.show_list()


func play(id: String) -> void:
	arena.hide()
	_dying = false
	_fall_started = false
	_finisher = null
	set_process_input(true)
	set_process_unhandled_input(true)
	for layer: CanvasLayer in _hidden_layers:
		if is_instance_valid(layer):
			layer.show()
	_hidden_layers.clear()
	_freeze(false)
	# Выход из паузы к списку минует resumed. Панель общая для всех боёв.
	_hud.set_process(true)
	# Прерванный прицел нельзя завершать командой по цели из предыдущего боя.
	_hud.minigame.hide()
	_hud.minigame.target = ""
	_hud.minigame.part = "body"
	_hud.melee_only = false
	_hud.precise = false
	_hud.throw_item = Combat.KNIFE_ITEM
	fight = id
	_turn = 0
	_said.clear()
	_ending = false
	Clock.paused = false
	# В set_up новая игра вызывает world_restored до расстановки бойцов.
	# Сброс интерфейса нужен сразу, вид и первый кадр — только после begin.
	_preparing_fight = true
	for e: String in ArenaSession.set_up(id):
		push_error(e)
	_knives = int(WorldState.items["knives"])
	ArenaSession.begin(id)
	_preparing_fight = false
	_rebuild_view()
	_camera.position = _view.noah.position + _camera.global_basis.z * CAMERA_DISTANCE
	_on_ticked()


func _leave() -> void:
	_freeze(true)
	ArenaSession.leave()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _rebuild_view() -> void:
	if not _preparing_fight:
		super()
		# На арене вместо воспоминания открывается итог боя. Не снимаем
		# второй камерой и не читаем кадры с видеокарты во время тренировки.
		_show.watch(null)


func _on_ticked() -> void:
	if _dying or _preparing_fight:
		return
	super()
	if Combat.is_active():
		_turn = int(WorldState.combat["turn"])


func _on_fight_line(text: String) -> void:
	_said.append(text)


func _on_fight_ended(outcome: String) -> void:
	if not _dying:
		_finish(outcome, END_SECONDS)


## Смерть показываем падением; кадры флешбека игрока (user://deaths) не трогаем.
func _on_death_presenting(info: Dictionary) -> void:
	if _view == null or _dying:
		return
	_dying = true
	Clock.running = false
	set_process_input(false)
	set_process_unhandled_input(false)
	# Восстановленный мир не должен подменять бой меню лагеря.
	for child: Node in get_children():
		if child is CanvasLayer and child != arena and child.visible:
			_hidden_layers.append(child)
			child.hide()
	var at: Array = info.get("cell", [0, 0])
	_view.visible = true
	_view.hold(false)
	_back = WorldView.death_falls_back(Vector2i(int(at[0]), int(at[1])), int(info.get("dir", 0)),
			info.get("hit_from", []))
	if not _begin_finisher(info):
		_fall()


## Последний удар на арене идёт по обычной дорожке. Вызов приходит
## до сброса мира, пока ещё можно взять событие боя и модель нападающего.
func _begin_finisher(info: Dictionary) -> bool:
	if str(info.get("way", "")) not in ["blade", "beating", "arrow"]:
		return false
	var who: String = str(info.get("by", ""))
	var hit: Dictionary = {}
	for i: int in range(Combat.show_events.size() - 1, -1, -1):
		var event: Dictionary = Combat.show_events[i]
		if event.k == "hit" and event.target == Combat.NOAH and event.get("fx", "") in ["blood", "blunt"]:
			var node: Node3D = WorldView.Motion.entry(_view, event.who).get("node")
			var same_kind := who.begins_with("kind:") and Combat.executor(event.who) == who
			if who == event.who or same_kind or (node != null and _view.gaze.is_on(node)):
				hit = event.duplicate()
				who = event.who
				break
	if hit.is_empty():
		return false
	var actor: Dictionary = WorldView.Motion.entry(_view, who)
	var source := actor.get("node") as Node3D
	if source == null or not source.is_visible_in_tree():
		return false
	_finisher = WorldView.Motion.player(actor)
	if _finisher == null:
		return false
	hit["killed"] = true
	_view.motion.stop()
	_view._show_pos.erase(who)
	_view.motion.begin(_view, hit)
	if _view.motion.contact < 0.0:
		_view.motion.stop()
		_finisher = null
		return false
	return true


func _process(delta: float) -> void:
	if not _dying:
		super(delta)
		return
	if _view == null or not is_instance_valid(_finisher):
		return
	var lane := _view.motion
	_view.advance_contact(lane, delta)
	if not _fall_started and lane.landed:
		_fall()
	if lane.elapsed >= lane.attack_time:
		WorldView.Motion.ready(_finisher, lane.clip == WorldView.Motion.SHOT, lane.hit_weapon)
		lane.stop()
		_finisher = null


func _fall() -> void:
	_fall_started = true
	var seconds: float = _view.play_noah_death(_back)
	_finish("death", maxf(FALL_SECONDS, seconds + .35))


## Служебная строка «Новая игра → …» здесь ни к чему.
func _show_service(text: String) -> void:
	if not text.begins_with("Новая игра"):
		super(text)


func _on_world_restored(info: Dictionary) -> void:
	if str(info.get("reason", "")) == "death":
		return  # мир уже новый, но на экране — конец боя
	super(info)


func _finish(outcome: String, wait: float) -> void:
	if _ending or fight == "":
		return
	_ending = true
	var words: String = details(outcome)
	Clock.running = false
	await get_tree().create_timer(wait).timeout
	if not _ending or not is_inside_tree():
		return
	_freeze(true)
	arena.show_result(fight, outcome, words)


func details(outcome: String) -> String:
	var out: PackedStringArray = ["Ходов: %d" % maxi(1, _turn)]
	if outcome != "death":
		out.append("Ран у Ноя: %d из %d" % [WorldState.noah_wounds, Combat.NOAH_WOUNDS_MAX])
		out.append("Ножей при себе: %d из %d" % [int(WorldState.items["knives"]), _knives])
	var last: PackedStringArray = []
	for line: String in _said.slice(-3):
		last.append(line)
	return " · ".join(out) + ("" if last.is_empty() else "\n\n" + "\n".join(last))
