extends "res://scenes/cast_equipment.gd"
## Один нож проходит путь от правой ладони до цели. Нагрудные ножи остаются на костюме.
var settings: Dictionary = Pose.config["draw"]
## Точный и ближний броски — из полной локальной сборки; без них Ной бросает обычным броском.
static var THROWS: Dictionary[StringName, Animation] = _throws()


static func _throws() -> Dictionary[StringName, Animation]:
	var out: Dictionary[StringName, Animation] = {&"noah_throw": preload("res://assets/anim/noah_throw.res")}
	for key: StringName in [&"noah_throw_precise", &"noah_throw_close"]:
		var clip: Animation = OptionalAssets.resource("res://assets/anim/%s.res" % key) as Animation
		if clip != null:
			out[key] = clip
	return out
var impact_time: float = 0.0
var release_time: float = 0.0
var destination: Vector3
var _launch: Transform3D
var _launched: bool = false
var _tip: float
var _velocity: Vector3
var _steel: ShaderMaterial
const Wake = preload("res://scenes/knife_wake.gd")
var _wake: Wake
var _hit: bool
# Исходная стойка уже содержит поправки хвата, которых нет в AnimationPlayer.
var _guard_pose: Dictionary[int, Quaternion] = {}
var _from_guard := false
const THROW_ENTRY := .18


func fit_blade() -> void:
	_tip = item_scale * float(settings["knife_tip_m"])
	_steel = ShaderMaterial.new()
	_steel.shader = preload("res://shaders/knife_steel.gdshader")
	for mesh: MeshInstance3D in main.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = _steel


## Отдельный эффект полёта. Создаём при первом броске, чтобы след
## не участвовал в контуре модели и штриховке Ноя за препятствиями.
func _prepare_sweep() -> void:
	_wake = Wake.new()
	add_child(_wake)


func throwing() -> bool:
	return player != null and THROWS.has(player.current_animation)


func throw_key(distance: float, part: String) -> StringName:
	if part == "precise" and THROWS.has(&"noah_throw_precise"):
		return &"noah_throw_precise"
	if distance <= float(settings["close_throw_m"]) and THROWS.has(&"noah_throw_close"):
		return &"noah_throw_close"
	return &"noah_throw"


## Начинаем у бедра, без движения к груди. Захват и выпуск взяты из одного клипа.
func start_throw(distance: float, part: String, hit: bool) -> void:
	if _wake == null:
		_prepare_sweep()
	var key: StringName = throw_key(distance, part)
	_hit = hit
	var clip: Animation = THROWS[key]
	release_time = clip.get_marker_time(&"release")
	_launch = clip.get_meta("release_transform")
	hold_knife(true)
	_steel.set_shader_parameter("strike", 0.0)
	var height: float = 0.42 if part == "leg" else 0.93
	destination = Vector3(0.0, height, distance) if hit else Vector3(0.46, 0.06, distance + 0.22)
	var travel: float = (distance - _launch.origin.z) / float(settings["knife_flight_m_s"])
	var flight: float = clampf(travel + float(settings["knife_flight_offset_s"]), 0.13, 0.65)
	impact_time = release_time + flight / float(settings["knife_speed_scale"])
	player.speed_scale = 1.0
	_from_guard = not _guard_pose.is_empty() and player.current_animation.begins_with("fight/")
	player.play(key, 0.0)
	player.seek(0.0, true)
	_throw_pose()


func _launch_from_hand(t: float) -> void:
	# Наклон уставшего персонажа и присед меняют положение кисти. Учитываем их
	# один раз, отделяя поправку позы от движения руки за пропущенные кадры.
	var sk: Skeleton3D = get_skeleton()
	var chest: int = sk.find_bone("UpperChest")
	var clip: Animation = THROWS[player.current_animation]
	var base: Transform3D = NoahFigure.bone_pose_at(clip, sk, chest, release_time)
	var adjusted: Transform3D = NoahFigure.bone_pose_at(clip, sk, chest, release_time, t)
	_launch = adjusted * base.affine_inverse() * clip.get_meta("release_transform")
	_launched = true
	_steel.set_shader_parameter("airborne", true)
	_launch.basis = _aim_blade(_launch, 1.0)
	var flight: float = impact_time - release_time
	var end: Vector3 = destination - _launch.basis.y * _tip
	_velocity = (end - _launch.origin) / flight
	_wake.launch(sk.global_transform, _launch.origin, _velocity, destination, flight, _hit, float(settings["knife_wake_s"]))


## Разворачиваем клинок в раскрывающейся ладони вокруг точки хвата.
## После выпуска рукоять и остриё движутся параллельно, без кувырка.
func _aim_blade(palm: Transform3D, amount: float) -> Basis:
	var forward: Vector3 = palm.origin.direction_to(destination)
	var turn: Quaternion = Quaternion(palm.basis.y.normalized(), forward)
	return Basis(Quaternion.IDENTITY.slerp(turn, amount)) * palm.basis


func _flight_pose(seconds: float) -> Transform3D:
	return Transform3D(_launch.basis, _launch.origin + _velocity * seconds)


func contact_pose() -> Transform3D:
	var end: Transform3D = _flight_pose(impact_time - release_time)
	return _wake.global_transform * end.scaled_local(Vector3.ONE * item_scale)


func _throw_pose() -> void:
	var t: float = player.current_animation_position
	if absf(t - release_time) < 0.000001:
		t = release_time
	main.visible = t < impact_time
	if not main.visible:
		if _launched:
			_wake.sample(t - release_time)
		return
	var xf: Transform3D
	if t < release_time:
		if _launched:
			_steel.set_shader_parameter("airborne", false)
			_wake.clear()
		_launched = false
		var sk := get_skeleton()
		var entry := smoothstep(0., minf(THROW_ENTRY, release_time * .6), t)
		if _from_guard and entry < 1.:
			for id: int in _guard_pose:
				sk.set_bone_pose_rotation(id, _guard_pose[id].slerp(sk.get_bone_pose_rotation(id), entry))
		elif not _from_guard and t < 0.10:
			_low_guard(get_skeleton(), 1.0 - smoothstep(0.0, 0.10, t))
		var step: float = THROWS[player.current_animation].step
		var opening: float = smoothstep(release_time - 2.0 * step, release_time, t)
		grip = 1.0 - opening
		# Положение ножа вычисляем из уже смешанной кисти, вплоть до выпуска.
		xf = _palm(sk, "Right", grip, not _from_guard or entry >= 1.)
		if opening > 0.0:
			xf.basis = _aim_blade(xf, opening)
	else:
		if not _launched:
			_launch_from_hand(t)
		grip = 0.0
		xf = _flight_pose(t - release_time)
		_wake.sample(t - release_time)
	main.transform = xf.scaled_local(Vector3.ONE * item_scale)


func hold_knife(drawn: bool) -> void:
	if _launched:
		preload("res://impact/patina.gd").clean(main)
		_wake.clear()
		_steel.set_shader_parameter("airborne", false)
		_launched = false
	visible = drawn
	main.visible = drawn
	grip = 1.0 if drawn else 0.0


func _process_modification() -> void:
	if throwing():
		_throw_pose()
		return
	var sk: Skeleton3D = get_skeleton()
	if not visible or sk == null or main == null:
		return
	var clip: String = player.current_animation.get_file()
	if clip == WorldView.Motion.STABBING:
		_stabbing(sk)
		return
	if not player.assigned_animation.begins_with("fight/") and not player.assigned_animation.begins_with("arms/"):
		_low_guard(sk)
	else:
		Pose.support(sk, "Left", "free")
	_knife_wrist(sk)
	var held := _palm(sk, "Right", grip)
	var weight := 0.
	if clip in [WorldView.Motion.STAB, WorldView.Motion.CUT]:
		var hit := player.get_animation(player.current_animation).get_marker_time(&"contact")
		weight = 1. - smoothstep(.045,.23,absf(player.current_animation_position-hit))
		if aiming:
			held = _aim_edge(sk, held, Vector3.UP * _tip, weight)
		held = Handling.clear_face(sk,held,_tip)
	_steel.set_shader_parameter("strike", weight)
	main.transform = _contact_limit(sk,_fit_grip(sk,held)).scaled_local(Vector3.ONE * item_scale)
	if player.current_animation.begins_with("fight/"):
		if _guard_pose.is_empty():
			for bone: String in ["Spine","Chest","UpperChest","Neck","Head","LeftShoulder","RightShoulder",
					"LeftUpperArm","LeftLowerArm","LeftHand","RightUpperArm","RightLowerArm","RightHand"]:
				var index := sk.find_bone(bone)
				if index >= 0:
					_guard_pose[index] = Quaternion.IDENTITY
		for id: int in _guard_pose:
			_guard_pose[id] = sk.get_bone_pose_rotation(id)


## Отдельный клип Mixamo Stabbing. Сохраняем его сгиб локтя и движение корпуса.
## Доворачиваем плечо по высоте цели, рукоять остаётся внутри кулака.
func _stabbing(sk: Skeleton3D) -> void:
	var t := player.current_animation_position
	var w := smoothstep(.25,.445,t)*(1.-smoothstep(.93,1.14,t))
	var target := sk.to_local(aim_world) if aiming else Vector3(0.,.93,.75)
	# Поворачиваем предплечье вокруг его оси. Относительный поворот запястья остаётся из FBX.
	var wrist := Pose.point(sk,"RightHand")
	var axis := Pose.point(sk,"RightLowerArm").direction_to(wrist)
	Pose.turn(sk,sk.find_bone("RightLowerArm"),Quaternion(axis,1.24*w))
	Pose.support(sk, "Left", "grip")
	var held := _palm(sk,"Right",grip)
	if w > 0.:
		var shoulder := Pose.point(sk,"RightUpperArm")
		var point := held.origin + held.basis.y*_tip
		var correction := Quaternion(shoulder.direction_to(point),shoulder.direction_to(target))
		var turn := Quaternion.IDENTITY.slerp(correction,w)
		Pose.turn(sk,sk.find_bone("RightUpperArm"),turn)
		held = Transform3D(Basis(turn)*held.basis,shoulder+turn*(held.origin-shoulder))
	held = Handling.clear_face(sk,held,_tip)
	main.transform = _contact_limit(sk,_fit_grip(sk,held)).scaled_local(Vector3.ONE*item_scale)
	_steel.set_shader_parameter("strike",smoothstep(.27,.44,t)*(1.-smoothstep(.45,.63,t)))


## Держим клинок сбоку от бедра. При движении отводим локоть от колена.
func _low_guard(sk: Skeleton3D, weight: float = 1.0) -> void:
	var chest: Transform3D = sk.get_bone_global_pose(sk.find_bone("UpperChest"))
	var target: Vector3 = Pose.point(sk, "RightHand").lerp(chest * _vector("low_guard_m"), weight)
	var pole: Vector3 = chest.basis * _vector("guard_elbow")
	_place_arm(sk, target, pole, weight)
	var forearm: Vector3 = Pose.point(sk, "RightLowerArm").direction_to(Pose.point(sk, "RightHand"))
	Pose.turn(sk, sk.find_bone("RightHand"), Quaternion(Pose.axes(sk, "Right").y, forearm), weight)
	var edge: Vector3 = chest.basis.z.slide(forearm).normalized()
	var twist: float = Pose.axes(sk, "Right").x.signed_angle_to(edge, forearm)
	Pose.turn(sk, sk.find_bone("RightLowerArm"), Quaternion(forearm, twist), weight)


func _vector(key: String) -> Vector3:
	var v: Array = settings[key]
	return Vector3(v[0], v[1], v[2])


## Локоть ведёт движение, длины плеча и предплечья не меняются.
func _place_arm(sk: Skeleton3D, target: Vector3, pole: Vector3, contact: float) -> void:
	var shoulder: Vector3 = Pose.point(sk, "RightUpperArm")
	var arm: Vector3 = Pose.point(sk, "RightLowerArm") - shoulder
	var forearm: Vector3 = Pose.point(sk, "RightHand") - shoulder - arm
	var a: float = arm.length()
	var b: float = forearm.length()
	var reach: Vector3 = target - shoulder
	var length: float = clampf(reach.length(), absf(a - b) + 0.0001, a + b - 0.0001)
	var axis: Vector3 = reach.normalized()
	var along: float = (a * a - b * b + length * length) / (2.0 * length)
	var side: Vector3 = arm.normalized().lerp(pole, contact).slide(axis).normalized()
	var elbow: Vector3 = axis * along + side * sqrt(maxf(0.0, a * a - along * along))
	Pose.turn(sk, sk.find_bone("RightUpperArm"), Quaternion(arm.normalized(), elbow.normalized()))
	var current: Vector3 = Pose.point(sk, "RightHand") - Pose.point(sk, "RightLowerArm")
	var direction: Vector3 = (axis * length - elbow).normalized()
	Pose.turn(sk, sk.find_bone("RightLowerArm"), Quaternion(current.normalized(), direction))
