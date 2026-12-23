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
	_freeze(false)
	fight = id
	_turn = 0
	_said.clear()
	_ending = false
	Clock.paused = false
	for e: String in ArenaSession.set_up(id):
		push_error(e)
	_knives = int(WorldState.items["knives"])
	ArenaSession.begin(id)
	_rebuild_view()
	_camera.position = _view.noah.position + _camera.global_basis.z * CAMERA_DISTANCE
	_on_ticked()


func _leave() -> void:
	_freeze(true)
	ArenaSession.leave()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_ticked() -> void:
	super()
	if Combat.is_active():
		_turn = int(WorldState.combat["turn"])


func _on_fight_line(text: String) -> void:
	_said.append(text)


func _on_fight_ended(outcome: String) -> void:
	_finish(outcome, END_SECONDS)


## Смерть показываем падением; кадры флешбека игрока (user://deaths) не трогаем.
func _on_death_presenting(info: Dictionary) -> void:
	if _view == null:
		return
	var at: Array = info.get("cell", [0, 0])
	_view.visible = true
	_view.hold()
	_view.play_noah_death(WorldView.death_falls_back(Vector2i(int(at[0]), int(at[1])), int(info.get("dir", 0)),
			info.get("hit_from", [])), 0.8)
	_finish("death", FALL_SECONDS)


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
