extends Node3D
## Отдельная примерка движений падальщика. Вид камня и траектория нужны только для оценки поз.
const Pose = preload("res://scenes/cast_pose.gd")
const LIB: String = "res://assets/anim/scavenger.res"
const CLIPS: Array[String] = ["skill/crawl", "skill/throw", "skill/rush"]
var stone: MeshInstance3D
var player: AnimationPlayer
var skeleton: Skeleton3D
var release: Vector3
var release_time: float


func setup(sk: Skeleton3D, mixer: AnimationPlayer) -> void:
	skeleton = sk
	player = mixer
	player.add_animation_library(&"skill", load(LIB) as AnimationLibrary)
	release_time = Pose.config["stone"]["release_s"]
	stone = MeshInstance3D.new()
	var shape: SphereMesh = SphereMesh.new()
	shape.radius = 0.035
	shape.height = 0.055
	shape.radial_segments = 8
	shape.rings = 4
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color("948470")
	mat.roughness = 1.0
	shape.material = mat
	stone.mesh = shape
	add_child(stone)
	stone.visible = false
	player.play(CLIPS[1])
	player.seek(release_time, true)
	release = _stone_center()
	player.play(CLIPS[0])
	player.seek(0.0, true)


func _stone_center() -> Vector3:
	var frame: Basis = Pose.axes(skeleton, "Right")
	return Pose.point(skeleton, "RightMiddleProximal") + frame.z * 0.032


func sample(seconds: float) -> void:
	player.seek(seconds, true)
	if player.current_animation == CLIPS[0]:
		_share_twist("Left")
		_share_twist("Right")
	stone.visible = player.current_animation == CLIPS[1]
	if not stone.visible:
		return
	var flight: float = seconds - release_time
	if flight < 0.0:
		stone.position = _stone_center()
	else:
		var stone_data: Dictionary = Pose.config["stone"]
		var velocity: Vector3 = Vector3(stone_data["lateral"], stone_data["up"], stone_data["forward"])
		stone.position = release + velocity * flight + Vector3.DOWN * 4.905 * flight * flight
		stone.visible = stone.position.y > 0.035
	stone.rotation.x = maxf(0.0, flight) * 12.0


## При опоре на ладони распределяем скручивание между предплечьем и кистью.
## Обратный поворот кисти сохраняет положение пальцев и когтей в мире.
func _share_twist(side: String) -> void:
	var hand: int = skeleton.find_bone(side + "Hand")
	var lower: int = skeleton.get_bone_parent(hand)
	var axis: Vector3 = skeleton.get_bone_pose_position(hand).normalized()
	var local: Quaternion = skeleton.get_bone_pose_rotation(hand)
	var delta: Quaternion = local * skeleton.get_bone_rest(hand).basis.get_rotation_quaternion().inverse()
	var spin: Vector3 = Vector3(delta.x, delta.y, delta.z).project(axis)
	var twist: Quaternion = Quaternion(spin.x, spin.y, spin.z, delta.w).normalized()
	var share: Quaternion = Quaternion.IDENTITY.slerp(twist, 0.5)
	skeleton.set_bone_pose_rotation(lower, skeleton.get_bone_pose_rotation(lower) * share)
	skeleton.set_bone_pose_rotation(hand, share.inverse() * local)

