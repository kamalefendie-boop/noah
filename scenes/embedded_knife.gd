extends RefCounted
## Клинок следует за костью даже во время реакции на удар и падения.
## Мир хранит только место и сторону попадания, без координат модели.
const Drop = preload("res://scenes/fall_equipment.gd")


class Pinned extends MeshInstance3D:
	var original: Transform3D
	var entry: Vector3
	var rag: Drop.Ragdoll

	func follow() -> void:
		if not is_instance_valid(rag) or not rag.active or not visible:
			return
		var socket_world: Transform3D = (get_parent() as Node3D).global_transform
		var origin: Vector3 = rag.get_skeleton().global_position
		var relative: Transform3D = socket_world
		relative.origin -= origin
		var pose: Transform3D = relative * original
		var box: AABB = mesh.get_aabb()
		var room: Rect2 = rag.bounds.grow(-0.006)
		var pin: Vector3 = relative * entry
		# Сначала прижимаем к опоре рукоять, поворачивая клинок вокруг раны.
		var handle: Vector3 = pose * Vector3(0, box.position.y, 0)
		var safe: Vector3 = Vector3(clampf(handle.x, room.position.x + 0.02, room.end.x - 0.02),
				maxf(handle.y, rag._floor + 0.02), clampf(handle.z, room.position.y + 0.02, room.end.y - 0.02))
		if not safe.is_equal_approx(handle) and pin.distance_to(safe) > 0.001:
			var turn: Basis = Basis(Quaternion((handle - pin).normalized(), (safe - pin).normalized()))
			pose = Transform3D(turn * pose.basis, pin + turn * (pose.origin - pin))
		transform = relative.affine_inverse() * Drop.fit(pose, box, room, rag._floor + 0.004)


var mark: Dictionary
var socket: Node3D
var blade: MeshInstance3D
const Trail = preload("res://scenes/wound_trail.gd")
var wound: Trail


static func joint(part: String) -> String:
	match part:
		"leg": return "LeftLowerLeg"
		"arm": return "LeftUpperArm"
	return "Chest"


func attach(data: Dictionary, wound_data: Dictionary, gear: NoahFigure.HandGear, index: int, contact: Transform3D) -> void:
	mark = wound_data
	var root: Node3D = data.node
	var person: PersonFigure = data.get("figure") as PersonFigure
	var sk: Skeleton3D = person.skeleton if person != null else null
	var bone: int = sk.find_bone(joint(mark.part)) if sk != null else -1
	if bone >= 0:
		var anchor: BoneAttachment3D = BoneAttachment3D.new()
		sk.add_child(anchor)
		anchor.bone_idx = bone
		anchor.transform = sk.get_bone_global_pose(bone)
		socket = anchor
	else:
		socket = Node3D.new()
		root.add_child(socket)
		socket.position.y = 0.36 if mark.part == "leg" else WorldView.INK_HEIGHT
	var source: MeshInstance3D = gear.main.find_children("*", "MeshInstance3D", true, false)[0]
	blade = Pinned.new()
	blade.set_meta("pinned_handle", true)
	blade.mesh = source.mesh
	var sheen: ShaderMaterial = source.material_overlay.duplicate() as ShaderMaterial
	sheen.set_shader_parameter("airborne", false)
	sheen.set_shader_parameter("strike", 1.0)
	blade.material_overlay = sheen
	socket.add_child(blade)
	var axes: Basis = contact.basis.orthonormalized()
	if contact == Transform3D.IDENTITY:
		# Восстановление сцены без нового броска.
		var forward: Vector3 = root.global_basis.z.rotated(Vector3.UP, -float(mark.side) * PI / 4.0)
		axes = Basis(Quaternion(Vector3.UP, -forward.normalized()))
	var depth: float = 0.025 if mark.part in ["arm", "leg"] else 0.075
	var at: Vector3 = socket.global_position - axes.y * (gear._tip + depth)
	if index > 0:
		# У повторных попаданий в ту же часть тела разводим рукояти.
		var spread: float = (1.0 if index % 2 else -1.0) * ceilf(index * 0.5)
		at += axes.x * 0.05 * spread
	blade.global_transform = Transform3D(axes.scaled(Vector3.ONE * gear.item_scale), at)
	if InkFx.can_show(): preload("res://impact/patina.gd").stain(blade,"thrower")
	wound = Trail.new()
	wound.bind(root, socket, at + axes.y * (gear._tip - 0.045), "thrower")
	if bone >= 0:
		var pinned: Pinned = blade as Pinned
		pinned.original = blade.transform
		pinned.entry = wound.position
		pinned.rag = person.fall.space.ragdoll
		sk.skeleton_updated.connect(pinned.follow)


func clear() -> void:
	if is_instance_valid(socket):
		if is_instance_valid(wound) and wound._actor.get_meta("fallen", false):
			# Извлечение клинка не стирает рану и уже упавшие капли.
			blade.hide()
			blade.queue_free()
			return
		socket.hide()
		socket.queue_free()
