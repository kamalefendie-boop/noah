extends SkeletonModifier3D
## Запись падения не знает земли: локоть и кисть уходят под неё на несколько сантиметров. Приподнимаем
## ровно до касания, длина костей прежняя, выше земли запись не меняется. Только показ.
const Pose = preload("res://scenes/cast_pose.gd")
## Кость, которую поворачиваем, — кость, которую держим над землёй, и её толщина (м).
const HOLD: Array[Array] = [
	["UpperArm", "LowerArm", 0.061], ["LowerArm", "Hand", 0.032], ["Hand", "MiddleIntermediate", 0.020],
	["UpperLeg", "LowerLeg", 0.064], ["LowerLeg", "Foot", 0.065], ["Foot", "Toes", 0.046]
]
var _pairs: Array[Dictionary] = []


## Плоскость опоры одна у рубахи, рук и обводки. Учитываем высоту
## узла персонажа, чтобы не привязывать показ к мировому нулю.
func show_contact(enabled: bool) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or not sk.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	for mesh: MeshInstance3D in sk.get_parent().find_children("*", "MeshInstance3D", true, false):
		if mesh.has_meta(&"etched"):
			mesh.set_instance_shader_parameter(&"noah_floor", Vector2(sk.global_position.y, float(enabled)))


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	# Опора лежащего корпуса. У нового рига бедро и рукав толще,
	# чем расстояние от оси сустава до земли в исходной записи.
	var hips: int = sk.find_bone("Hips")
	var floor_gap: float = minf(Pose.point(sk, "LeftUpperLeg").y, Pose.point(sk, "RightUpperLeg").y) - .104
	floor_gap = minf(floor_gap, Pose.point(sk, "Chest").y - .121)
	floor_gap = minf(floor_gap, Pose.point(sk, "Head").y - .137)
	var lift: float = clampf(-floor_gap, 0., .043)
	if lift > 0.:
		sk.set_bone_pose_position(hips, sk.get_bone_pose_position(hips) + Vector3.UP * lift)
	if _pairs.is_empty():
		for side: String in ["Left", "Right"]:
			for row: Array in HOLD:
				var from: int = sk.find_bone(side + str(row[0]))
				var to: int = sk.find_bone(side + str(row[1]))
				if from >= 0 and to >= 0:
					_pairs.append({"from": from, "to": to, "r": float(row[2])})
	for pair: Dictionary in _pairs:
		var root: Vector3 = sk.get_bone_global_pose(int(pair.from)).origin
		var reach: Vector3 = sk.get_bone_global_pose(int(pair.to)).origin - root
		var low: float = float(pair.r) - root.y
		if reach.y >= low:
			continue
		var length: float = reach.length()
		var y: float = minf(low, length * 0.98)
		var flat: Vector3 = reach.slide(Vector3.UP)
		if flat.length() < 0.001:
			continue
		var goal: Vector3 = flat.normalized() * sqrt(length * length - y * y) + Vector3.UP * y
		Pose.turn(sk, int(pair.from), Quaternion(reach.normalized(), goal.normalized()), 1.0)
