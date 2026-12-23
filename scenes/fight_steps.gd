class_name FightSteps
extends RefCounted
## Шаги в бою (#551): в бою мир ставит бойца на клетку сразу, а фигура идёт по экрану — шаг звучит, когда
## она прошла STRIDE метров. Кого Ной не видит, того нет на экране, и он молчит: шаг не выдаёт засаду.
## Только показ.

const STRIDE: float = 0.75
## Дальше за один кадр фигура не ходит: её переставили (новый бой, откат).
const JUMP: float = 1.5

var _last: Dictionary = {}
var _walked: Dictionary = {}


func advance(view: WorldView, fighting: bool) -> void:
	if not fighting or not is_instance_valid(view) or view.held:
		_last.clear()
		_walked.clear()
		return
	var codes: Array = (WorldState.combat.get("units", {}) as Dictionary).keys()
	codes.sort()
	codes.push_front(Combat.NOAH)
	for uid: Variant in codes:
		var node: Node3D = WorldView.Motion.entry(view, str(uid)).get("node") as Node3D
		if node == null or not node.is_visible_in_tree():
			_last.erase(uid)
			continue
		moved(str(uid), node.global_position)


## Фигура uid сейчас в at. Возвращает, прозвучал ли шаг.
func moved(uid: String, at: Vector3) -> bool:
	at.y = 0.0
	var way: float = at.distance_to(_last.get(uid, at) as Vector3)
	_last[uid] = at
	if way > JUMP:
		_walked[uid] = 0.0
		return false
	var walked: float = float(_walked.get(uid, 0.0)) + way
	if walked < STRIDE:
		_walked[uid] = walked
		return false
	_walked[uid] = fmod(walked, STRIDE)
	var cell: Vector2i = Vector2i(floori(at.x), floori(at.z))
	if uid == Combat.NOAH:
		return Sfx.play_step(Sfx.gait_event(), cell)
	var unit: Dictionary = (WorldState.combat.get("units", {}) as Dictionary).get(uid, {})
	var gear: String = str((Sfx.life.data.get("gear", {}) as Dictionary).get(str(unit.get("armor", "")), ""))
	if gear != "":
		Sfx.play_at(gear, at)
	return Sfx.play_step("step_npc", cell, true)
