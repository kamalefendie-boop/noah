extends RefCounted
## Поправка одной подтверждённой атаки после ретаргета и хвата. Мир и клип не меняем.
const Pose = preload("res://scenes/cast_pose.gd")
const Shield = preload("res://impact/shield.gd")
const LIMIT := .108
const LEAD := .15
const RECOVER := .19
const WEAPONS := {"noah":"knife", "knight":"sword", "goblin_chief":"falchion", "spearman":"spear"}

var clip: StringName
var contact: float
var duration: float
var aim: Vector3
var forward: Vector3
var edge: Vector3
var shield: bool
var plate: Node3D
var spear: bool
var arm_take: Animation
var short_block := false
var sweep := false
var long_cut := 0.
var _previous := -INF
var _offset := Vector3.ZERO


static func accepts(role: String, weapon: String, result: String) -> bool:
	return result in ["armor","blood","blunt","wound"] and WEAPONS.get(role) == weapon


func _init(key: StringName, hit: float, seconds: float, target: Vector3, direction: Vector3,
		tip: Vector3, blocked: bool, two_hands: bool) -> void:
	clip = key
	contact = hit
	duration = seconds
	aim = target
	forward = direction
	edge = tip
	shield = blocked
	spear = two_hands


func weight(t: float) -> float:
	return smoothstep(maxf(0.,contact-LEAD), contact, t) * (1.-smoothstep(contact, minf(duration,contact+RECOVER), t))


## В Attack 4 удар наносится гардой над головой Ноя. Для рубящего удара
## берём правую руку Human Melee. Щит, корпус и опоры остаются из Attack 4.
## При таком развороте корпуса кромка проходит цель на 46% записи.
func prepare_arm(sk: Skeleton3D, mixer: AnimationPlayer) -> void:
	if mixer.current_animation != clip or mixer.current_animation_length <= 0.:
		return
	if long_cut > 0.:
		_reach_cut(sk, duration * mixer.current_animation_position / mixer.current_animation_length)
	if sweep:
		_follow_through(sk, mixer)
	if arm_take == null:
		return
	var t := mixer.current_animation_position / mixer.current_animation_length
	var mix := smoothstep(.01,.28,t) * (1.-smoothstep(.72,.98,t))
	var at := _cut_time(t)
	if short_block:
		# Ной встречает щит раньше полного разгибания локтя. Оставляем
		# короткий замах до отбоя, затем переходим на записанный отвод.
		var seconds := t * duration
		mix = smoothstep(.235,.38,seconds) * (1.-smoothstep(.54,.86,seconds))
		at = (.315 + .1*(seconds-contact)) / arm_take.length
	if mix <= 0.:
		return
	for bone: String in ["RightShoulder","RightUpperArm","RightLowerArm","RightHand"]:
		var joint := sk.find_bone(bone)
		var track := arm_take.find_track(NodePath("%GeneralSkeleton:"+bone),Animation.TYPE_ROTATION_3D)
		if joint >= 0 and track >= 0:
			var q := arm_take.rotation_track_interpolate(track,at*arm_take.length).normalized()
			if not short_block and t > .12 and t < .48:
				# Усредняем соседние позы той же руки по времени клипа.
				# До метки касания окно полностью закрывается.
				var radius := .072*smoothstep(.12,.25,t)*(1.-smoothstep(.37,.48,t))
				for f: float in [.5,1.]:
					var a := arm_take.rotation_track_interpolate(track,_cut_time(t-radius*f)*arm_take.length)
					var b := arm_take.rotation_track_interpolate(track,_cut_time(t+radius*f)*arm_take.length)
					q = q.slerp(a.slerp(b,.5),.48 if f == .5 else .34).normalized()
			# Берём часть сгиба локтя из стойки со щитом. Выпрямление руки
			# при замахе слишком широко разводит обе руки латника.
			if not short_block and t < .46 and bone in ["RightUpperArm","RightLowerArm"]:
				var key: StringName = mixer.get_meta(&"guard_key", &"")
				if mixer.has_animation(key):
					var guard := mixer.get_animation(key)
					var src := guard.find_track(NodePath("%GeneralSkeleton:"+bone),Animation.TYPE_ROTATION_3D)
					if src >= 0:
						var tuck := .34*smoothstep(.05,.21,t)*(1.-smoothstep(.26,.46,t))
						q = q.slerp(guard.rotation_track_interpolate(src,0.).normalized(),tuck)
			sk.set_bone_pose_rotation(joint, sk.get_bone_pose_rotation(joint).slerp(q,mix))


## На диагонали поперечный порез проходит перед вынесенной рукой вожака.
## Подаём плечо вместе с корпусом, оставляя таз и обе стопы в записи.
func _reach_cut(sk: Skeleton3D, t: float) -> void:
	var w := long_cut * smoothstep(contact-.36, contact-.035, t) * (1.-smoothstep(contact+.03, contact+.38, t))
	if w <= 0.:
		return
	var inv := sk.global_basis.inverse()
	var side := (inv * Vector3.UP.cross(forward)).normalized()
	var up := (inv * Vector3.UP).normalized()
	Pose.turn(sk, sk.find_bone("Spine"), Quaternion(side, .26*w))
	Pose.turn(sk, sk.find_bone("Chest"), Quaternion(side, .16*w))
	Pose.turn(sk, sk.find_bone("Neck"), Quaternion(side, -.29*w))
	Pose.turn(sk, sk.find_bone("RightShoulder"), Quaternion(up, .34*w))
	Pose.turn(sk, sk.find_bone("RightUpperArm"), Quaternion(up, -.74*w)*Quaternion(side, -.77*w))
	Pose.turn(sk, sk.find_bone("RightHand"), Quaternion(up, -.80*w))


static func _cut_time(t: float) -> float:
	# Вход с ближнего замаха. Начало Human Melee уводило кисть за спину.
	if t < .30:
		return .30 - (.30-t)*.24
	if t < .50:
		var v := (t-.30)/.20
		return .30 + .16*v*(.30+v*(1.40-.70*v))
	var u := (t-.50)*2.
	return .46 + .54*u*(.74+.26*u)


## У вожака после касания клинок обгонял корпус. Читаем ту же запись
## целиком для верхней части тела, сохраняя время контакта и возврата.
func _follow_through(sk: Skeleton3D, mixer: AnimationPlayer) -> void:
	var t := mixer.current_animation_position
	var hit := contact*mixer.current_animation_length/duration
	var u := t-hit
	if u <= -.46 or u >= .68:
		return
	var attack := mixer.get_animation(clip)
	var guard_key: StringName = mixer.get_meta(&"guard_key", &"")
	var guard := mixer.get_animation(guard_key) if mixer.has_animation(guard_key) else null
	var delay := .38*u*(1.-smoothstep(.08,.46,absf(u)))
	var rest := .40*smoothstep(-.36,-.12,u)*(1.-smoothstep(.22,.68,u))
	for bone: String in ["Spine","Chest","UpperChest","Neck","Head","RightShoulder","RightUpperArm","RightLowerArm","RightHand","LeftShoulder","LeftUpperArm","LeftLowerArm","LeftHand"]:
		var joint := sk.find_bone(bone)
		if joint < 0:
			continue
		var path := NodePath("%GeneralSkeleton:"+bone)
		var track := attack.find_track(path,Animation.TYPE_ROTATION_3D)
		if track < 0:
			continue
		var q := attack.rotation_track_interpolate(track,t-delay).normalized()
		if guard != null and bone.begins_with("Left"):
			var src := guard.find_track(path,Animation.TYPE_ROTATION_3D)
			if src >= 0:
				q = q.slerp(guard.rotation_track_interpolate(src,0.).normalized(),rest)
		sk.set_bone_pose_rotation(joint,q)


## Ближайшая точка на выпуклой стороне щита. Ширина меняется по высоте.
static func on_plate(p: Vector3) -> Vector3:
	var y := clampf(p.y, -.465, .345)
	var width := 0.
	for i: int in range(1,Shield.PROFILE.size()):
		var top: Vector2 = Shield.PROFILE[i]
		if top.x >= y:
			var bottom: Vector2 = Shield.PROFILE[i-1]
			width = lerpf(bottom.y,top.y,inverse_lerp(bottom.x,top.x,y))
			break
	var x := clampf(p.x, -.96*width, .96*width)
	return Vector3(x,y,.148-.051*pow(x/.339,2.))


## Для клинка работаем режущей частью, а не центром рукояти. На близкой
## дистанции древко направляем через цель, не тянем остриё за спину бойца.
func correction(grip: Vector3, tip: Vector3) -> Vector3:
	var start := grip.lerp(tip, .26)
	var mark := aim
	if not shield:
		var nearest := Geometry3D.get_closest_point_to_segment(aim, start, tip)
		mark.y += clampf(nearest.y - aim.y, -.16, .09)
		mark -= forward * (.10 if spear else .135)
	var point := Geometry3D.get_closest_point_to_segment(mark, start, tip)
	var diff := mark - point
	if spear:
		var shaft := grip.direction_to(tip)
		diff = diff.slide(shaft) + shaft * clampf((mark-tip).dot(shaft), -.065, .085)
	elif edge.length() < .30:
		# При прямом уколе ограничиваем глубину остриём. У поперечного
		# пореза или обратного хвата контактом остаётся ближайшая кромка.
		var along := grip.direction_to(tip).dot(forward)
		diff = diff.lerp(mark-tip, smoothstep(.58,.89,along))
	return diff.limit_length(LIMIT)


func apply(sk: Skeleton3D, mixer: AnimationPlayer, item: Node3D) -> void:
	if mixer.current_animation != clip or not item.visible or mixer.current_animation_length <= 0.:
		return
	var t := duration * mixer.current_animation_position / mixer.current_animation_length
	var mix := weight(t)
	if mix <= 0.:
		return
	# Время клипа останавливается при акценте удара. Не догоняем отшатнувшегося
	# противника и не накапливаем поправку при повторной обработке того же кадра.
	if _previous < contact and t > _previous:
		if shield and is_instance_valid(plate):
			var a := plate.to_local(item.to_global(edge * .26))
			var b := plate.to_local(item.to_global(edge))
			var near := on_plate(a)
			for i: int in 3:
				near = on_plate(Geometry3D.get_closest_point_to_segment(near,a,b))
			aim = plate.to_global(near)
		var goal := correction(item.global_position, item.to_global(edge))
		var dt := t - _previous
		_offset = _offset.move_toward(goal, minf(LIMIT, 1.65 * dt))
		_previous = t
	if _offset.length_squared() < .000001:
		return
	var shift := sk.global_basis.inverse() * (_offset * mix)
	# Одно смещение для всей рукояти, у копья — для обеих ладоней.
	shift = _available(sk, "Right", shift, mix)
	if edge.length() < .30:
		# При обратном хвате не заставляем кисть компенсировать сгиб локтя.
		var shoulder := Pose.point(sk,"RightUpperArm")
		var upper := Pose.point(sk,"RightLowerArm")-shoulder
		var arm := Pose.point(sk,"RightHand")-shoulder
		var palm := Pose.axes(sk,"Right").y
		var limit := maxf(deg_to_rad(48.),palm.angle_to(arm-upper))
		# Ищем границу без скачка на 35% при прохождении предела.
		var reach := arm+shift
		if palm.angle_to(reach-_elbow(arm,upper,reach)) > limit:
			var low := 0.
			var high := 1.
			for i: int in 8:
				var at := (low+high)*.5
				reach = arm+shift*at
				if palm.angle_to(reach-_elbow(arm,upper,reach)) <= limit:
					low = at
				else:
					high = at
			shift *= low
	if spear:
		# Общая область досягаемости. Если один локоть уже у предела,
		# не даём второй кисти уехать по древку.
		for i: int in 3:
			shift = _available(sk, "Left", shift, mix)
			var checked := _available(sk, "Right", shift, mix)
			if shift.distance_squared_to(checked) < .00000001:
				break
			if i == 2:
				return
			shift = checked
	if shift.length_squared() < .0000001:
		return
	_move_hand(sk, "Right", shift)
	if spear:
		_move_hand(sk, "Left", shift)
	item.position += shift


## Оставляем боковую составляющую даже при почти выпрямленном локте.
## Ограничение угла особенно важно на возврате из длинного выпада.
static func _available(sk: Skeleton3D, side: String, shift: Vector3, mix: float) -> Vector3:
	var shoulder := Pose.point(sk, side+"UpperArm")
	var upper := Pose.point(sk, side+"LowerArm") - shoulder
	var arm := Pose.point(sk, side+"Hand") - shoulder
	var lower := arm-upper
	if upper.slide(arm.normalized()).length_squared() < .000004 or (arm+shift).length_squared() < .001:
		return Vector3.ZERO
	var angle := upper.angle_to(lower)
	var change := .32 * mix
	var a := upper.length_squared()+lower.length_squared()
	var b := 2.*upper.length()*lower.length()
	var low := sqrt(maxf(0., a+b*cos(minf(PI,angle+change))))
	var high := sqrt(maxf(0., a+b*cos(maxf(minf(angle,.14),angle-change))))
	var reach := arm+shift
	return reach.normalized()*clampf(reach.length(),low,high)-arm


## Двухзвенная IK. Плоскость сгиба берём из записи, мировой поворот
## кисти сохраняем, чтобы лезвие и пальцы двигались вместе.
static func _move_hand(sk: Skeleton3D, side: String, shift: Vector3) -> void:
	var wrist := sk.find_bone(side+"Hand")
	var previous := sk.get_bone_global_pose(wrist)
	var shoulder := Pose.point(sk, side+"UpperArm")
	var upper := Pose.point(sk, side+"LowerArm") - shoulder
	var arm := previous.origin - shoulder
	var reach := arm + shift
	var elbow := _elbow(arm,upper,reach)
	Pose.turn(sk, sk.find_bone(side+"UpperArm"), Quaternion(upper.normalized(), elbow.normalized()))
	var lower := Pose.point(sk, side+"Hand") - Pose.point(sk, side+"LowerArm")
	Pose.turn(sk, sk.find_bone(side+"LowerArm"), Quaternion(lower.normalized(), (reach-elbow).normalized()))
	var current := sk.get_bone_global_pose(wrist)
	Pose.turn(sk, wrist, previous.basis.get_rotation_quaternion() * current.basis.get_rotation_quaternion().inverse())


static func _elbow(arm: Vector3, upper: Vector3, reach: Vector3) -> Vector3:
	var axis := reach.normalized()
	var pole := Quaternion(arm.normalized(), axis) * upper.slide(arm.normalized()).normalized()
	var along := (upper.length_squared() - (arm-upper).length_squared() + reach.length_squared()) / (2.*reach.length())
	return axis*along + pole*sqrt(maxf(0., upper.length_squared()-along*along))
