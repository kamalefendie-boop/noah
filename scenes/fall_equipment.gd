extends RefCounted
## Жёсткие предметы сохраняют размер. Работаем в осях карты относительно скелета.
const Ragdoll = preload("res://scenes/fall_ragdoll.gd")
var _boxes: Dictionary[Node3D, AABB] = {}
var _release: Dictionary[Node3D, Transform3D] = {}


static func fit(pose: Transform3D, box: AABB, room: Rect2, ground: float) -> Transform3D:
	var extent: AABB = pose * box
	var center: Vector3 = extent.get_center()
	if extent.size.x > room.size.x or extent.size.z > room.size.y:
		# В узком проходе разворачиваем длинное оружие вдоль стены.
		var best: float = INF
		var candidate: Transform3D = pose
		for i: int in 18:
			var trial: Basis = Basis(Vector3.UP, PI * i / 18.0) * pose.basis
			var size: Vector3 = (Transform3D(trial, Vector3.ZERO) * box).size
			if size.x > room.size.x or size.z > room.size.y:
				continue
			var angle: float = minf(i, 18 - i)
			if angle < best:
				best = angle
				if i > 9:
					trial = Basis(Vector3.UP, PI) * trial
				candidate = Transform3D(trial, center - trial * box.get_center())
		if best == INF:
			# В закрытой нише древко остаётся под углом к полу.
			var axis: Vector3 = pose.basis.y.normalized()
			var up: Vector3 = Vector3.UP if axis.y >= 0.0 else Vector3.DOWN
			var turn: Quaternion = Quaternion(axis, up)
			for i: int in range(1, 19):
				var trial: Basis = Basis(Quaternion.IDENTITY.slerp(turn, i / 18.0)) * pose.basis
				candidate = Transform3D(trial, center - trial * box.get_center())
				var size: Vector3 = (candidate * box).size
				if size.x <= room.size.x and size.z <= room.size.y:
					break
		pose = candidate
		extent = pose * box
	pose.origin.x += clampf(0.0, room.position.x - extent.position.x, room.end.x - extent.end.x)
	pose.origin.z += clampf(0.0, room.position.y - extent.position.z, room.end.y - extent.end.z)
	pose.origin.y += maxf(0.0, ground - extent.position.y)
	return pose


func place(item: Node3D, rag: Ragdoll, side: int, cord: Array[MeshInstance3D] = []) -> void:
	if not _boxes.has(item):
		var mesh: MeshInstance3D = item.find_children("*", "MeshInstance3D", true, false)[0]
		var local: Transform3D = item.global_transform.affine_inverse() * mesh.global_transform
		var shape: AABB = local * mesh.get_aabb()
		for line: MeshInstance3D in cord:
			var offset: Transform3D = item.global_transform.affine_inverse() * line.global_transform
			shape = shape.merge(offset * line.get_aabb())
		_boxes[item] = shape
	var box: AABB = _boxes[item]
	var current: Transform3D = item.transform
	var pose: Transform3D = Transform3D(rag.axes, Vector3.ZERO) * current
	if rag.frame <= 6:
		_release.erase(item)
	elif side != 0:
		if not _release.has(item):
			_release[item] = pose
		var start: Transform3D = _release[item]
		var t: float = clampf((rag.frame - 6.0) / 26.0, 0.0, 1.0)
		var long_item: bool = box.size.y > 0.8
		var yaw: float = -0.16 if long_item else -0.51
		var heading: Vector3 = rag.axes * Vector3.BACK.rotated(Vector3.UP, side * yaw)
		var flat: Basis = Basis(Vector3.UP, heading, Vector3.UP.cross(heading))
		if box.size.z < box.size.x:
			flat = Basis(heading.cross(Vector3.UP), heading, Vector3.UP)
		var scale: Vector3 = pose.basis.get_scale()
		var target: Vector3 = rag.axes * Vector3(side * 0.51, 0, 0.24)
		if long_item and not rag._point.is_empty():
			# В тесной позе тело смещается относительно клетки. Оставляем
			# место между бёдрами и ближайшим краем щита, лука или древка.
			var lateral: Vector3 = rag.axes.x * side
			var across: Basis = rag.axes.inverse() * flat.scaled_local(scale)
			var width: float = (Transform3D(across, Vector3.ZERO) * box).size.x
			var edge: float = rag._point[0].dot(lateral) + 0.29
			for i: int in range(Ragdoll.JOINTS.find("LeftUpperLeg"), Ragdoll.JOINTS.size()):
				edge = maxf(edge, rag._point[i].dot(lateral) + Ragdoll.RADII[i] + 0.042)
			var gap: float = edge + width * 0.5 - target.dot(lateral)
			target += lateral * maxf(0.0, gap)
		target.y = rag._floor + (Transform3D(flat.scaled_local(scale), Vector3.ZERO) * box).size.y * 0.5
		var center: Vector3 = (start * box.get_center()).lerp(target, t)
		center.y = lerpf((start * box.get_center()).y, target.y, t * t)
		pose.basis = start.basis.orthonormalized().slerp(flat, smoothstep(0.0, 1.0, t)).scaled_local(scale)
		pose.origin = center - pose.basis * box.get_center()
	if side == 0:
		pose = _quiver(pose, box, rag)
	pose = fit(pose, box, rag.bounds.grow(-0.009), rag._floor + 0.005)
	item.transform = Transform3D(rag.axes.inverse(), Vector3.ZERO) * pose
	for line: MeshInstance3D in cord:
		line.transform = item.transform * current.affine_inverse() * line.transform


## Если спина прижата к земле, колчан съезжает набок на ремне.
func _quiver(pose: Transform3D, box: AABB, rag: Ragdoll) -> Transform3D:
	var pressure: float = rag._floor - (pose * box).position.y
	var amount: float = smoothstep(0.0, 0.13, pressure)
	if amount <= 0.0:
		return pose
	var along: Vector3 = (rag._point[1] - rag._point[0]).slide(Vector3.UP).normalized()
	if along.is_zero_approx():
		return pose
	var side: Vector3 = along.cross(Vector3.UP)
	var room: Vector2 = rag.bounds.get_center()
	if side.dot(Vector3(room.x, 0, room.y)) < -0.01:
		side = -side
	var center: Vector3 = rag._point[0].lerp(rag._point[1], 0.78) + side * 0.32
	center.y = rag._floor + 0.006 + box.size.z * 0.5
	var flat: Basis = Basis(along.cross(Vector3.UP), along, Vector3.UP)
	var target: Transform3D = Transform3D(flat, center - flat * box.get_center())
	return pose.interpolate_with(target, amount)
