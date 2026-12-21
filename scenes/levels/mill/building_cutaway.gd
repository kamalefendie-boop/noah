extends Node3D
## Общая отсечка крупных построек. Геометрия остаётся в карте теней.
enum State { WHOLE, SCREEN, INSIDE }
const TIME: float = .30
const RIM: float = .50
const RADIUS: float = 2.
var state: State = State.WHOLE
var inside_cut: float
var screen_cut: float
var extent: Vector2
const EDGE_EPSILON: float = .025
var peak: float
var cut_radius := RADIUS
var surfaces: Array[ShaderMaterial] = []


func configure(row: Dictionary) -> void:
	extent = Vector2(row["size"][0], row["size"][1]) * .5
	peak = row.height


func contains(point: Vector3) -> bool:
	var p: Vector3 = to_local(point)
	return absf(p.x) <= extent.x and absf(p.z) <= extent.y


func _blocks_view(eyes: Vector3, ray: Vector3) -> bool:
	var bounds := AABB(Vector3(-extent.x,0,-extent.y),Vector3(extent.x*2.,peak,extent.y*2.))
	return bounds.grow(cut_radius/ray.y).intersects_segment(eyes,eyes+ray*(peak/ray.y)) != null


func follow(point: Vector3, camera_axis: Vector3, delta: float, enterable: bool = true) -> void:
	var local: Vector3 = to_local(point)
	var ray: Vector3 = global_basis.inverse() * camera_axis
	var eyes: Vector3 = local + Vector3.UP * .85
	var state_before: State = state
	state = State.WHOLE
	# Небольшой гистерезис сохраняет состояние у самой границы.
	var edge: float = maxf(absf(local.x)-extent.x,absf(local.z)-extent.y)
	if enterable and edge <= (EDGE_EPSILON if state_before == State.INSIDE else 0.):
		state = State.INSIDE
	elif ray.y > .01 and ray.y < .999:
		# Луч от героя до верхней границы, с запасом на круг вокруг него.
		var front: bool = (absf(local.x) > extent.x and local.x*ray.x >= 0.) \
			or (absf(local.z) > extent.y and local.z*ray.z >= 0.)
		if not front and _blocks_view(eyes,ray):
			state = State.SCREEN
	var a: float = move_toward(inside_cut,float(state==State.INSIDE),delta/TIME)
	var b: float = move_toward(screen_cut,float(state==State.SCREEN),delta/TIME)
	if a == inside_cut and b == 0. and screen_cut == 0.:
		return
	inside_cut = a
	screen_cut = b
	for mat: ShaderMaterial in surfaces:
		mat.set_shader_parameter("radius",cut_radius)
		mat.set_shader_parameter("actor",point+Vector3.UP*.85)
		mat.set_shader_parameter("inside",a)
		mat.set_shader_parameter("outside",b)
