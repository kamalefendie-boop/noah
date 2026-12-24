class_name FieldProp
extends "res://scenes/levels/camp_utensils.gd"
## Предметы, с которыми Ной что-то делает в бою (#609): жаровня, растяжка палатки, верёвка через брод,
## котёл. Состояние — из мира, вид меняется сам; только показ.
const VISUALS: Array[String] = ["brazier", "guy_rope", "ford_rope", "stew"]
const FLAX := "a58a5c"
const Painted = preload("res://scenes/levels/camp_objects.gd")

var _id: String = ""
var _visual: String = ""
var _shown: String = "?"
## Где сработает, относительно предмета, метры.
var _rect: Rect2 = Rect2()
var _coals: Array[MeshInstance3D] = []


func setup(item: Dictionary) -> void:
	_id = str(item["id"])
	_visual = str(item["visual"])
	var raw: Array = (item["combat_actions"][0] as Dictionary).get("rect", [])
	if raw.size() == 4:
		_rect = Rect2(float(raw[0]) - float(item["cell"][0]) - 0.5, float(raw[1]) - float(item["cell"][1]) - 0.5, float(raw[2]), float(raw[3]))
	_sync()


func _process(_delta: float) -> void:
	_sync()
	var beat: float = 2.2 + 0.7 * sin(Time.get_ticks_msec() * 0.004)
	for coal: MeshInstance3D in _coals:
		(coal.material_override as StandardMaterial3D).emission_energy_multiplier = beat


func _sync() -> void:
	var state: String = str(WorldState.objects.get(_id, ""))
	if state == _shown:
		return
	_shown = state
	_coals.clear()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	match _visual:
		"brazier": _brazier(state == "lit")
		"guy_rope": _guy(state == "tight")
		"ford_rope": _ford(state == "tight")
		"stew": _stew(state == "full")


func _coal(at: Vector3) -> void:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 0.06
	ball.height = 0.1
	ball.radial_segments = 8
	ball.rings = 4
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = ball
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color("d8571c")
	mat.emission_enabled = true
	mat.emission = Color("ff6a1a")
	part.material_override = mat
	part.position = at
	add_child(part)
	_coals.append(part)


func _brazier(whole: bool) -> void:
	var stand: Node3D = Node3D.new()
	add_child(stand)
	for i: int in 3:
		var leg: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0)
		_rod(stand, leg * 0.34, leg * 0.2 + Vector3.UP * 0.5, 0.03, IRON)
	_vessel(stand, Vector3.UP * 0.58, 0.2, 0.38, 0.22, IRON)
	_vessel(stand, Vector3.UP * 0.7, 0.33, 0.33, 0.03, "211816")
	if not whole:
		stand.rotation.z = 1.35
		stand.position = Vector3(0.1, 0.3, 0)
		return
	for i: int in 11:
		_coal(Vector3.UP * 0.74 + Vector3.RIGHT.rotated(Vector3.UP, 2.4 * i) * 0.085 * sqrt(i))
	var glow: OmniLight3D = OmniLight3D.new()
	glow.light_color = Color("ff8a3c")
	glow.light_energy = 1.4
	glow.omni_range = 3.2
	glow.position = Vector3.UP * 1.1
	add_child(glow)


## Колышек и растяжка к палатке; перерезана — полотнище лежит там, где упало.
func _guy(tight: bool) -> void:
	_rod(self, Vector3.ZERO, Vector3(0.08, 0.42, 0), 0.055, OAK)
	if tight:
		_rod(self, Vector3(0, 0.34, 0), Vector3(0, 1.95, 1.15), 0.028, FLAX)
		_rod(self, Vector3(0, 0, 1.2), Vector3(0, 2.0, 1.2), 0.05, OAK)
		return
	_vessel(self, Vector3(0.24, 0.03, 0.1), 0.2, 0.2, 0.04, FLAX)
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = _rect.size
	sheet.subdivide_width = 28
	sheet.subdivide_depth = 34
	var cloth: ShaderMaterial = ShaderMaterial.new()
	cloth.shader = preload("res://scenes/fallen_canvas.gdshader")
	cloth.set_shader_parameter("extent", _rect.size)
	var fallen: MeshInstance3D = MeshInstance3D.new()
	fallen.mesh = sheet
	fallen.material_override = cloth
	fallen.position = Vector3(_rect.get_center().x, 0.03, _rect.get_center().y)
	add_child(fallen)


## Верёвка поперёк брода у самой воды; перерезана — конец на берегу.
func _ford(tight: bool) -> void:
	_rod(self, Vector3.ZERO, Vector3(0, 0.8, 0), 0.07, OAK)
	_vessel(self, Vector3.UP * 0.5, 0.1, 0.1, 0.12, FLAX)
	if not tight:
		_vessel(self, Vector3(0.3, 0.04, 0.1), 0.2, 0.2, 0.05, FLAX)
		return
	var far: Vector3 = Vector3(_rect.end.x + 0.4, 0.0, _rect.get_center().y)
	_rod(self, far, far + Vector3.UP * 0.8, 0.07, OAK)
	_rod(self, Vector3(0, 0.5, 0), far + Vector3.UP * 0.5, 0.03, FLAX)


func _stew(whole: bool) -> void:
	var pot: Painted = Painted.new()
	add_child(pot)
	pot.setup("stew_cauldron")
	if not whole:
		pot.rotation.z = 1.2
		pot.position = Vector3(0.1, 0.25, 0)


func _rod(parent: Node3D, from: Vector3, to: Vector3, thick: float, color: String) -> void:
	var shape: CylinderMesh = CylinderMesh.new()
	shape.radial_segments = 8
	shape.rings = 1
	shape.top_radius = thick
	shape.bottom_radius = thick
	shape.height = from.distance_to(to)
	var rod: MeshInstance3D = _piece(parent, shape, (from + to) * 0.5, color)
	var up: Vector3 = from.direction_to(to)
	if absf(up.dot(Vector3.UP)) < 0.999:
		rod.quaternion = Quaternion(Vector3.UP, up)
