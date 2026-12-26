class_name PushPreview
extends Control
## Прогноз толчка (#642): силуэт врага там, куда он отлетит, знак над тем, кто откроется, рядом — что свой ход он
## не бьёт (#679), над Ноем — что действие останется (#706). Показан, пока
## курсор на враге рядом или на кнопке «Толкнуть». Считает CombatPush.outcome — та же функция, что сам толчок.

const LIFT: Vector3 = Vector3(0, 1.75, 0)

var view: WorldView
var _uid: String = ""
var _plan: Dictionary = {}
var _ghosts: UnseenGhosts
var _ghost: Node3D
var _ghost_of: String = ""


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## uid — кого показать; пусто — никого.
func refresh(uid: String) -> void:
	_uid = uid if uid != "" and is_instance_valid(view) and CombatPush.can_push(uid) else ""
	visible = _uid != ""
	_plan = CombatPush.outcome(WorldState.combat, _uid) if visible else {}
	_place_ghost()
	if visible:
		queue_redraw()


func _exit_tree() -> void:
	if is_instance_valid(_ghosts):
		_ghosts.queue_free()


func _place_ghost() -> void:
	var on: bool = visible and Vector2i(_plan["to"]) != Combat.pos(WorldState.combat, _uid)
	if is_instance_valid(_ghost):
		_ghost.visible = on and _ghost_of == _uid
	if not on:
		return
	if not is_instance_valid(_ghosts):
		_ghosts = UnseenGhosts.new()
		view.add_child(_ghosts)
		_ghost = null
	if not is_instance_valid(_ghost) or _ghost_of != _uid:
		if is_instance_valid(_ghost):
			_ghost.queue_free()
		var look: PersonFigure = WorldView.Motion.entry(view, _uid).get("figure") as PersonFigure
		_ghost = _ghosts.build("" if look == null else look._key, 0)
		_ghost_of = _uid
	_ghost.position = CombatGrid.center(_plan["to"])
	var f: Vector2i = WorldState.DIRS[Combat.unit_dir(WorldState.combat, _uid)]
	_ghost.look_at(_ghost.global_position + Vector3(f.x, 0.0, f.y), Vector3.UP, true)
	_ghost.visible = true


func _draw() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _uid == "" or camera == null:
		return
	var c: Dictionary = WorldState.combat
	var at: Vector3 = CombatGrid.center(Combat.pos(c, _uid))
	var from: Vector2 = camera.unproject_position(at)
	var to: Vector2 = camera.unproject_position(CombatGrid.center(_plan["behind"]))
	var hard: bool = _plan["kind"] != CombatPush.MOVED
	UiSigns.arrow(self, from, from.lerp(to, 0.55 if hard else 1.0), UiSigns.JADE)
	if hard:
		_block(to, from.direction_to(to))
	if _plan["open"]:
		_open_sign(camera, CombatGrid.center(_plan["to"]))
	if _plan["other"] != "" and Combat.noah_sees(str(_plan["other"])):
		_open_sign(camera, CombatGrid.center(Combat.pos(c, _plan["other"])))
	if _plan["free"]:  # у Ноя действие останется (#706)
		UiSigns.stamp(self, "action", camera.unproject_position(CombatGrid.center(CombatGrid.noah(c)) + LIFT), 24.0, UiSigns.JADE)
	if _plan["burns"]:
		UiSigns.stamp(self, "flame", to + Vector2.UP * 34.0, 24.0, UiSigns.RED)
	elif Combat.oil_at(c, _plan["behind"]) and not hard:
		UiSigns.stamp(self, "oil", to + Vector2.UP * 34.0, 24.0, UiSigns.JADE)


## Черта поперёк: дальше не отлетит.
func _block(at: Vector2, dir: Vector2) -> void:
	var edge: Vector2 = at - dir * 16.0
	var side: Vector2 = dir.orthogonal() * 17.0
	draw_line(edge - side, edge + side, UiSigns.INK, 9.0, true)
	draw_line(edge - side, edge + side, UiSigns.JADE, 4.5, true)


func _open_sign(camera: Camera3D, cell: Vector3) -> void:
	var at: Vector2 = camera.unproject_position(cell + LIFT)
	UiSigns.stamp(self, "open", at, 26.0, UiSigns.JADE)
	if _plan["lost"]:
		UiSigns.stamp(self, "action_spent", at + Vector2.RIGHT * 28.0, 22.0, UiSigns.JADE)
