extends SkeletonModifier3D
## Запись падения не знает земли: локоть и кисть уходят под неё на несколько сантиметров. Приподнимаем
## ровно до касания, длина костей прежняя, выше земли запись не меняется. Только показ.
const Pose = preload("res://scenes/cast_pose.gd")
## Кость, которую поворачиваем, — кость, которую держим над землёй, и её толщина (м).
const HOLD: Array[Array] = [
	["UpperArm", "LowerArm", 0.042], ["LowerArm", "Hand", 0.030], ["Hand", "MiddleIntermediate", 0.014],
	["UpperLeg", "LowerLeg", 0.052], ["LowerLeg", "Foot", 0.050]
]
var _pairs: Array[Dictionary] = []


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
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
