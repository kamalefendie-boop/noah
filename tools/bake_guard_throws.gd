extends SceneTree
## Собрать три игровых броска из репетиции и стойки Mixamo.
## godot_console --headless -s res://tools/bake_guard_throws.gd
const Pose = preload("res://scenes/cast_pose.gd")
const SOURCE: AnimationLibrary = preload("res://assets/anim/noah_rehearsal.res")
var sk: Skeleton3D
var player: AnimationPlayer
var gear: SkeletonModifier3D
var stance: Array[Transform3D] = []
var fixed: Dictionary[String, Transform3D] = {}
var poles: Dictionary[String, Vector3] = {}


func _initialize() -> void:
	call_deferred("_build")


func _build() -> void:
	var holder: Node3D = Node3D.new()
	root.add_child(holder)
	var figure: RefCounted = load("res://scenes/noah_figure.gd").new()
	figure.build(holder, null, null)
	player = figure._noah_anim
	sk = figure._noah_skeleton
	gear = figure._held_knife
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.add_animation_library("source", SOURCE)
	var motion: Script = load("res://scenes/combat_motion.gd")
	motion.ready(player)
	player.play("fight/" + motion.GUARD, 0.0)
	player.seek(0.22, true)
	for id: int in sk.get_bone_count():
		stance.append(sk.get_bone_pose(id))
	for side: String in ["Left", "Right"]:
		fixed[side] = sk.get_bone_global_pose(sk.find_bone(side + "Foot"))
		var thigh: Vector3 = Pose.point(sk, side + "UpperLeg")
		var axis: Vector3 = thigh.direction_to(fixed[side].origin)
		poles[side] = (Pose.point(sk, side + "LowerLeg") - thigh).slide(axis).normalized()
	for key: StringName in SOURCE.get_animation_list():
		var clip: Animation = _bake(key)
		var path: String = "res://assets/anim/" + String(key) + ".res"
		var error: Error = ResourceSaver.save(clip, path, ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			push_error(error_string(error))
			quit(1)
			return
		print("Сохранено ", path)
	quit()


func _bake(key: StringName) -> Animation:
	var clip: Animation = SOURCE.get_animation(key).duplicate()
	var release: float = clip.get_marker_time(&"release")
	var fire: int = roundi(release / clip.step)
	var hips: int = sk.find_bone("Hips")
	var position: int = clip.find_track("%GeneralSkeleton:Hips", Animation.TYPE_POSITION_3D)
	var tracks: Dictionary[int, int] = {}
	for i: int in clip.get_track_count():
		if clip.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			tracks[sk.find_bone(clip.track_get_path(i).get_subname(0))] = i
	player.play("source/" + String(key), 0.0)
	for frame: int in clip.track_get_key_count(position):
		var time: float = clip.track_get_key_time(position, frame)
		player.seek(time, true)
		_transfer(hips, time, release, String(key).ends_with("close"))
		if frame <= fire + 2:
			var grip: Transform3D = gear._palm(sk, "Right", 1.0 - smoothstep(-2.0, 1.0, float(frame - fire)))
			if frame == fire:
				clip.set_meta("release_transform", grip)
		clip.track_set_key_value(position, frame, sk.get_bone_pose_position(hips) / sk.motion_scale)
		for id: int in tracks:
			clip.track_set_key_value(tracks[id], frame, sk.get_bone_pose_rotation(id).normalized())
	clip.length = maxf(clip.length, release + 0.70)
	return clip


func _transfer(hips: int, t: float, release: float, close: bool) -> void:
	var chest: int = sk.find_bone("UpperChest")
	var aim: Basis = sk.get_bone_global_pose(chest).basis
	var dt: float = t - release
	var load_up: float = smoothstep(0.0, minf(release * 0.54, 0.30), t) * (1.0 - smoothstep(-0.18, -0.02, dt))
	var follow: float = smoothstep(-0.17, 0.04, dt) * (1.0 - smoothstep(0.08, 0.48, dt))
	var amount: float = 0.68 if close else 1.0
	var mix: float = smoothstep(0.0, minf(0.22, release * 0.55), t) * (1.0 - smoothstep(0.13, 0.51, dt))
	for id: int in sk.get_bone_count():
		var base: Quaternion = stance[id].basis.get_rotation_quaternion()
		var q: Quaternion = sk.get_bone_pose_rotation(id)
		var bone: String = sk.get_bone_name(id)
		if bone.ends_with("Leg") or bone.ends_with("Foot") or bone.ends_with("Toes"):
			q = base
		sk.set_bone_pose_rotation(id, base.slerp(q, mix).normalized())
	var shift: Vector3 = Vector3(-0.032, -0.022, -0.042) * load_up + Vector3(0.034, -0.046, 0.074) * follow
	sk.set_bone_pose_position(hips, stance[hips].origin + shift * amount)
	var pivot: float = (-0.12 * load_up + 0.59 * follow) * amount
	sk.set_bone_pose_rotation(hips, Quaternion(Vector3.UP, pivot) * stance[hips].basis.get_rotation_quaternion())
	# Оставляем направление руки из репетиции. Распределяем разворот между позвонками.
	var correction: Quaternion = (aim * sk.get_bone_global_pose(chest).basis.inverse()).orthonormalized().get_rotation_quaternion()
	for spine: String in ["Spine", "Chest", "UpperChest"]:
		Pose.turn(sk, sk.find_bone(spine), correction, mix / 3.0)
	for side: String in ["Left", "Right"]:
		_plant(side)


## Двухзвенная обратная кинематика. Колено смотрит в сторону носка из стойки.
func _plant(side: String) -> void:
	var thigh: Vector3 = Pose.point(sk, side + "UpperLeg")
	var knee: Vector3 = Pose.point(sk, side + "LowerLeg")
	var shin: Vector3 = Pose.point(sk, side + "Foot") - knee
	var upper: Vector3 = knee - thigh
	var reach: Vector3 = fixed[side].origin - thigh
	var axis: Vector3 = reach.normalized()
	var length: float = minf(reach.length(), upper.length() + shin.length() - 0.0001)
	var along: float = (upper.length_squared() - shin.length_squared() + length * length) / (2.0 * length)
	var pole: Vector3 = poles[side].slide(axis).normalized()
	var bend: Vector3 = axis * along + pole * sqrt(maxf(0.0, upper.length_squared() - along * along))
	Pose.turn(sk, sk.find_bone(side + "UpperLeg"), Quaternion(upper.normalized(), bend.normalized()))
	var current: Vector3 = Pose.point(sk, side + "LowerLeg").direction_to(Pose.point(sk, side + "Foot"))
	Pose.turn(sk, sk.find_bone(side + "LowerLeg"), Quaternion(current, (axis * length - bend).normalized()))
	var ankle: int = sk.find_bone(side + "Foot")
	var delta: Basis = fixed[side].basis * sk.get_bone_global_pose(ankle).basis.inverse()
	Pose.turn(sk, ankle, delta.orthonormalized().get_rotation_quaternion())
