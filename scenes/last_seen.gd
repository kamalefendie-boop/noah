class_name LastSeen
extends Node3D
## Где Ной видел бойца в последний раз (решение автора 23.12.2026): пропал из виду — на том месте стоит
## призрачный силуэт со знаком «?». Только показ: сегодняшнего места скрытого врага силуэт не знает,
## в цели и преграды не входит, мир и голова его не читают.
const GHOST: Shader = preload("res://scenes/last_seen.gdshader")

## uid → {at, dir, key, node}. key — модель; пустая — только знак.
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


## Раз в обновление вида. shown — боец сейчас на виду; at и dir — где он (в силуэт попадают, только пока
## он на виду); spot_seen — видит ли Ной клетку силуэта (Callable: клетка → bool).
func track(uid: String, key: String, shown: bool, at: Vector2i, dir: int, spot_seen: Callable, battle: Dictionary) -> void:
	if shown:
		if not spots.has(uid):
			spots[uid] = {"node": null}
		var spot: Dictionary = spots[uid]
		spot["at"] = at
		spot["dir"] = dir
		spot["key"] = key
		if is_instance_valid(spot["node"]):
			(spot["node"] as Node3D).hide()
		return
	if not spots.has(uid):
		return
	var last: Dictionary = spots[uid]
	# Место на виду, а бойца там нет — ушёл. Стоит там же, но в кустах или дыму — силуэт остаётся.
	if last["at"] != at and bool(spot_seen.call(last["at"])):
		forget(uid)
		return
	if not is_instance_valid(last["node"]):
		last["node"] = _build(str(last["key"]), spots.size())
	var node: Node3D = last["node"]
	node.position = CombatGrid.center(last["at"], battle)
	var f: Vector2i = WorldState.DIRS[int(last["dir"])]
	if node.is_inside_tree():
		node.look_at(node.global_position + Vector3(float(f.x), 0.0, float(f.y)), Vector3.UP, true)
	node.show()


func _build(key: String, order: int) -> Node3D:
	var root: Node3D = Node3D.new()
	add_child(root)
	var sign_label: Label3D = Label3D.new()
	sign_label.text = "?"
	sign_label.font_size = 44
	sign_label.outline_size = 12
	sign_label.pixel_size = 0.008
	sign_label.modulate = Color("c9dbe6")
	sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_label.no_depth_test = true
	sign_label.position.y = 1.95
	root.add_child(sign_label)
	if key == "" or DisplayServer.get_name() == "headless":
		return root
	var figure: PersonFigure = PersonFigure.new()
	if not figure.build_model(root, key, order):
		return root
	figure._anim.advance(0.0)
	figure._anim.pause()
	figure.model.process_mode = Node.PROCESS_MODE_DISABLED
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = GHOST
	paint.render_priority = 6
	for part: Node in figure.model.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = part
		mesh.material_override = paint
		mesh.material_overlay = null
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root
