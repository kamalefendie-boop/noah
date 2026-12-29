extends Node
## Один оттиск на фигуру. Новый удар обновляет его, даже если предыдущий ещё виден.
const DURATION := .148
const PAINT := {
	"armor": Vector3(.51, .46, .31),
	"blunt": Vector3(.61, .235, .047),
	"blood": Vector3(.57, .065, .028)
}
var crowd := 0.
var clock := 0.
var paint: Vector3
var meshes: Array[MeshInstance3D] = []


static func hit(model: Node3D, kind: String) -> void:
	if kind not in PAINT or not is_instance_valid(model) or not model.is_visible_in_tree():
		return
	var flash: Node = model.get_node_or_null("InkContact")
	if flash == null:
		flash = new()
		flash.name = "InkContact"
		model.add_child(flash)
	flash.begin(model, kind)


func begin(model: Node3D, kind: String) -> void:
	write(0.)
	meshes.clear()
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if (part.skin != null and part.has_meta(&"etched")) or part.has_meta(&"costume"):
			meshes.append(part)
	paint = PAINT[kind]
	crowd = clampf(model.get_meta(&"watch_density", 0.), 0., 1.)
	clock = 0.
	set_process(true)
	_process(0.)


func write(alpha: float) -> void:
	var value := Vector4(paint.x, paint.y, paint.z, alpha) if alpha > 0. else Vector4.ZERO
	for part: MeshInstance3D in meshes:
		if is_instance_valid(part):
			part.set_instance_shader_parameter(&"press", value)


func _process(delta: float) -> void:
	clock += delta
	var rise := .52 + .48 * smoothstep(0., .021, clock)
	var fade := 1. - smoothstep(.046, DURATION * (1. - .23 * crowd), clock)
	write(.63 * rise * fade * (1. - .31 * crowd))
	if clock >= DURATION:
		set_process(false)
		meshes.clear()
