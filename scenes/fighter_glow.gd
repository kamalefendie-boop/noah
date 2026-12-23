class_name FighterGlow
extends RefCounted
## Навёл на портрет в очереди хода — светится сам боец (#569). Кого Ной потерял из виду — его призрачный
## силуэт (UnseenGhosts); ни разу не виденного не выдаём. Только показ.
const EDGE: Shader = preload("res://shaders/fighter_glow.gdshader")
const FILL: Shader = preload("res://shaders/fighter_glow_fill.gdshader")

var lit: Node3D
var _paint: ShaderMaterial
var _fill: ShaderMaterial
## Сетка → что было на ней поверх до подсветки.
var _before: Dictionary[MeshInstance3D, Material] = {}


func _init() -> void:
	_paint = ShaderMaterial.new()
	_paint.shader = EDGE
	_fill = ShaderMaterial.new()
	_fill.shader = FILL
	_fill.render_priority = 20
	_paint.next_pass = _fill


## Где на экране боец, которого можно показать: он сам, пока на виду, иначе его силуэт. null — нигде.
static func body_of(view: WorldView, uid: String) -> Node3D:
	if uid == "" or view == null:
		return null
	var node: Node3D = WorldView.Motion.entry(view, uid).get("node")
	if node != null and node.is_visible_in_tree():
		return node
	if view.ghosts != null and view.ghosts.ghost_shown(uid):
		return view.ghosts.spots[uid]["node"]
	return null


func light(node: Node3D) -> void:
	if node == lit and is_instance_valid(lit):
		return
	clear()
	lit = node
	if node == null:
		return
	var meshes: Array[MeshInstance3D] = []
	for part: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = part as MeshInstance3D
		if mesh.mesh != null and not mesh.mesh is PlaneMesh and mesh.is_visible_in_tree():
			meshes.append(mesh)  # плоскость — тени под ногами
	# Рядом с моделью капсула — невидимая мишень для мыши, а без модели она и есть тело.
	var modelled: bool = meshes.any(func(m: MeshInstance3D) -> bool: return not m.mesh is CapsuleMesh)
	for mesh: MeshInstance3D in meshes:
		if modelled and mesh.mesh is CapsuleMesh:
			continue
		_before[mesh] = mesh.material_overlay
		mesh.material_overlay = _paint


func clear() -> void:
	for mesh: Variant in _before:
		# Пока светился, вид мог поставить своё (раны, сталь) — чужого не трогаем.
		if is_instance_valid(mesh) and (mesh as MeshInstance3D).material_overlay == _paint:
			(mesh as MeshInstance3D).material_overlay = _before[mesh]
	_before.clear()
	lit = null


func count() -> int:
	return _before.size()
