class_name FieldProp
extends Node3D
## Предметы, с которыми Ной что-то делает в бою (#609): жаровня, растяжка палатки, верёвка через брод,
## котёл, колышек пленницы (#719). Модели — из набора field_kit (#619). Состояние — из мира, вид меняется сам;
## только показ.
const VISUALS: Array[String] = ["brazier", "guy_rope", "ford_rope", "stew", "tether"]
const Kit = preload("res://scenes/levels/prop_kit.gd")
const Painted = preload("res://scenes/levels/camp_objects.gd")
## Размер полотнища в модели и высота, на которой к столбу привязана верёвка.
const CANVAS: Vector2 = Vector2(4.0, 5.0)
## Столб от брода у пленницы — колышек по пояс.
const TETHER_POST: float = 0.7

var _id: String = ""
var _visual: String = ""
var _shown: String = "?"
## Где сработает, относительно предмета, метры.
var _rect: Rect2 = Rect2()
var _glow: OmniLight3D = null


func setup(item: Dictionary) -> void:
	_id = str(item["id"])
	_visual = str(item["visual"])
	var raw: Array = (item["combat_actions"][0] as Dictionary).get("rect", [])
	if raw.size() == 4:
		_rect = Rect2(float(raw[0]) - float(item["cell"][0]) - 0.5, float(raw[1]) - float(item["cell"][1]) - 0.5, float(raw[2]), float(raw[3]))
	_sync()


func _process(_delta: float) -> void:
	_sync()
	if _glow != null:
		_glow.light_energy = 1.4 + 0.2 * sin(Time.get_ticks_msec() * 0.004)


func _sync() -> void:
	var state: String = str(WorldState.objects.get(_id, ""))
	if state == _shown:
		return
	_shown = state
	_glow = null
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	match _visual:
		"brazier": _brazier(state == "lit")
		"guy_rope": _guy(state == "tight")
		"ford_rope": _ford(state == "tight")
		"stew": _stew(state == "full")
		"tether": _tether(state == "tied")


func _put(id: String, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part: MeshInstance3D = Kit.make(id)
	add_child(part)
	part.position = at
	return part


func _brazier(whole: bool) -> void:
	if not whole:
		_put("brazier_tipped").rotation.y = _spill_side()
		return
	_put("brazier")
	_glow = OmniLight3D.new()
	_glow.light_color = Color("ff8a3c")
	_glow.omni_range = 3.2
	_glow.position = Vector3.UP * 1.1
	add_child(_glow)


## Жаровня лежит горлом туда, куда высыпались угли (у модели — к −X).
func _spill_side() -> float:
	var hot: Array = WorldState.combat.get("embers", [])
	if hot.is_empty() or not is_inside_tree():
		return 0.0
	var sum: Vector3 = Vector3.ZERO
	for cell: Array in hot:
		sum += CombatGrid.center(Vector2i(int(cell[0]), int(cell[1])))
	var side: Vector3 = sum / hot.size() - global_position
	return atan2(side.z, -side.x)


## Колышек, растяжка и мачта со свёрнутым полотнищем; перерезана — полотнище лежит там, где упало.
func _guy(tight: bool) -> void:
	_put("guy_tight" if tight else "guy_cut")
	if tight:
		return
	var middle: Vector2 = _rect.get_center()
	var fallen: MeshInstance3D = _put("fallen_canvas", Vector3(middle.x, 0.01, middle.y))
	fallen.scale = Vector3(_rect.size.x / CANVAS.x, 1.0, _rect.size.y / CANVAS.y)


## Верёвка поперёк брода; перерезана — конец на берегу.
func _ford(tight: bool) -> void:
	_put("ford_post")
	if not tight:
		_put("ford_cut")
		return
	var far: Vector3 = Vector3(_rect.end.x + 0.4, 0.0, _rect.get_center().y)
	_put("ford_post", far)
	var rope: MeshInstance3D = _put("ford_rope")
	rope.rotation.y = -atan2(far.z, far.x)
	rope.scale.x = far.length()


## Колышек и верёвка к той, кто лежит в соседней клетке; срезана — конец на земле.
func _tether(tied: bool) -> void:
	_put("ford_post").scale = Vector3.ONE * TETHER_POST
	_put("ford_rope" if tied else "ford_cut").scale = Vector3.ONE * TETHER_POST


func _stew(whole: bool) -> void:
	var pot: Painted = Painted.new()
	add_child(pot)
	pot.setup("stew_cauldron")
	if whole:
		return
	pot.tip()
	var pool: MeshInstance3D = _put("stew_spill", Vector3(-1.02, 0, 0))
	# Опрокинул Ной — льётся от него; после загрузки стороны никто не помнит, лежит к −X.
	if is_inside_tree() and Combat.is_active() and not RunState.building:
		var away: Vector3 = global_position - CombatGrid.center(CombatGrid.noah(WorldState.combat))
		if Vector2(away.x, away.z).length() < 2.5:
			var yaw: Basis = Basis(Vector3.UP, atan2(away.z, -away.x))
			pot.basis = yaw
			pool.transform = Transform3D(yaw, yaw * pool.position)
