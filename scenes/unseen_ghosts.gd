class_name UnseenGhosts
extends Node3D
## Боец, которого Ной видел в этом бою, а сейчас не видит, — призрачным силуэтом там, где он стоит на
## самом деле (решение автора 23.12.2026, #513): игрок не теряет противника. Ни разу не виденного
## силуэт не выдаёт — засада остаётся засадой. Только показ: бить невидимого по-прежнему нельзя,
## мир и голова силуэт не читают.
const GHOST: Shader = preload("res://scenes/unseen_ghosts.gdshader")
## Метров в секунду: силуэт переходит на новую клетку, а не прыгает.
const SPEED: float = 6.0

## uid → {at (место в мире сцены), dir, node}. Есть в словаре — Ной его видел.
var spots: Dictionary = {}
var _battle: String = ""


## Новый бой — прошлые силуэты ни при чём. Пустая строка — боя нет.
func begin(battle: String) -> void:
	if battle == _battle:
		return
	_battle = battle
	clear()


func clear() -> void:
	for uid: String in spots.keys():
		forget(uid)


func forget(uid: String) -> void:
	if not spots.has(uid):
		return
	var node: Node3D = spots[uid]["node"]
	if is_instance_valid(node):
		node.queue_free()
	spots.erase(uid)


func ghost_shown(uid: String) -> bool:
	return spots.has(uid) and is_instance_valid(spots[uid]["node"]) and (spots[uid]["node"] as Node3D).visible


## Раз в обновление вида. shown — боец сейчас на виду; at и dir — где он стоит на экране; key — модель.
func track(uid: String, key: String, shown: bool, at: Vector3, dir: int) -> void:
	if not spots.has(uid):
		if not shown:
			return
		spots[uid] = {"node": null}
	var spot: Dictionary = spots[uid]
	spot["at"] = at
	spot["dir"] = dir
	if shown:
		if is_instance_valid(spot["node"]):
			(spot["node"] as Node3D).hide()
		return
	if not is_instance_valid(spot["node"]):
		spot["node"] = _build(key, spots.size())
	var node: Node3D = spot["node"]
	if not node.visible or not node.has_meta("placed"):
		node.position = at
		node.set_meta("placed", true)
	var f: Vector2i = WorldState.DIRS[dir]
	if node.is_inside_tree():
		node.look_at(node.global_position + Vector3(float(f.x), 0.0, float(f.y)), Vector3.UP, true)
	node.show()


func _process(delta: float) -> void:
	for uid: String in spots:
		if ghost_shown(uid):
			var node: Node3D = spots[uid]["node"]
			node.position = node.position.move_toward(spots[uid]["at"], SPEED * delta)


func _build(key: String, order: int) -> Node3D:
	var root: Node3D = Node3D.new()
	add_child(root)
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = GHOST
	paint.render_priority = 6
	var figure: PersonFigure = PersonFigure.new()
	if key == "" or DisplayServer.get_name() == "headless" or not figure.build_model(root, key, order):
		_capsule(root, paint)
		return root
	figure._anim.advance(0.0)
	figure._anim.pause()
	figure.model.process_mode = Node.PROCESS_MODE_DISABLED
	for part: Node in figure.model.find_children("*", "MeshInstance3D", true, false):
		_paint(part as MeshInstance3D, paint)
	return root


## Модели нет — силуэт простым телом.
func _capsule(root: Node3D, paint: ShaderMaterial) -> void:
	var shape: CapsuleMesh = CapsuleMesh.new()
	shape.radius = 0.3
	shape.height = 1.5
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = shape
	body.position.y = 0.75
	root.add_child(body)
	_paint(body, paint)


func _paint(mesh: MeshInstance3D, paint: ShaderMaterial) -> void:
	mesh.material_override = paint
	mesh.material_overlay = null
	mesh.layers = 1 << (WorldView.DARK_LAYER - 1)  # подсказка игроку: глаза Ноя силуэт не видят
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
