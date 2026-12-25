extends RefCounted
## Кинематика в пространстве исходного скелета. Вправо у модели — минус X.
const Pose = preload("res://scenes/cast_pose.gd")

static func arm(sk: Skeleton3D, side: String, target: Vector3, pole: Vector3, weight: float) -> void:
	var base := Pose.point(sk, side+"UpperArm")
	var elbow := Pose.point(sk, side+"LowerArm") - base
	var wrist := Pose.point(sk, side+"Hand") - base
	var reach := wrist.lerp(target-base, weight)
	var a := elbow.length()
	var b := wrist.distance_to(elbow)
	var length := clampf(reach.length(), absf(a-b)+.002, a+b-.004)
	var axis := reach.normalized()
	var along := (a*a-b*b+length*length)/(2.*length)
	var start := elbow.slide(wrist.normalized()).slide(axis).normalized()
	var end := pole.slide(axis).normalized()
	var normal := start.rotated(axis, start.signed_angle_to(end,axis)*weight)
	if normal.is_zero_approx():
		normal = end
	var bent := axis*along + normal*sqrt(maxf(0.,a*a-along*along))
	Pose.turn(sk, sk.find_bone(side+"UpperArm"), Quaternion(elbow.normalized(),bent.normalized()))
	var current := Pose.point(sk, side+"Hand")-Pose.point(sk, side+"LowerArm")
	Pose.turn(sk, sk.find_bone(side+"LowerArm"), Quaternion(current.normalized(),(axis*length-bent).normalized()))

## Одна из записей укола снята обратным хватом: лезвие выходит из кулака со стороны мизинца.
## На этот удар перехватываем нож так же, как в записи, иначе лезвие смотрит мимо цели. Рука идёт по записи.
static func reverse_grip(player: AnimationPlayer, held: Transform3D) -> Transform3D:
	var take := player.get_animation(player.current_animation)
	if take.resource_name != "rear_reverse":
		return held
	var t := player.current_animation_position
	var turn := smoothstep(.04, .22, t) * (1. - smoothstep(take.length - .26, take.length - .06, t))
	return Transform3D(Basis(held.basis.z.normalized(), PI * turn) * held.basis, held.origin)


## Только при обратном проходе рядом со щекой уводим всю руку вокруг плеча.
## Сохраняются длины костей и взаимное положение пальцев и рукояти.
static func clear_face(sk: Skeleton3D, grip: Transform3D, length: float, back: float = 0.) -> Transform3D:
	var pivot := Pose.point(sk, "RightUpperArm")
	var face := Pose.point(sk,"Head")
	var tip := grip.origin + grip.basis.y * length
	var start := grip.origin - grip.basis.y * back
	var nearest := Geometry3D.get_closest_point_to_segment(face,start,tip)
	var required := .175
	if face.distance_squared_to(nearest) >= required*required: return grip
	var axis := (nearest-pivot).cross(Vector3.LEFT)
	if axis.length_squared() < .00001: return grip
	axis = axis.normalized()
	var lo := 0.
	var hi := .88
	for i: int in 8:
		var mid := (lo+hi)*.5
		var test := Quaternion(axis,mid)
		var a := pivot + test*(start-pivot)
		var b := pivot + test*(tip-pivot)
		if Geometry3D.get_closest_point_to_segment(face,a,b).distance_to(face) < required:
			lo = mid
		else:
			hi = mid
	var turn := Quaternion(axis,hi)
	Pose.turn(sk,sk.find_bone("RightUpperArm"),turn)
	return Transform3D(Basis(turn)*grip.basis,pivot+turn*(grip.origin-pivot))

## Коридор для оружия при доставании. Клинок проходит перед поясом,
## древко — над плечом. Проверяем всю видимую часть вместе с навершием.
static func clear_draw(sk: Skeleton3D, grip: Transform3D, length: float, back: float, overhead: bool, weight: float) -> Transform3D:
	var hip := Pose.point(sk,"Hips")
	var chest := Pose.point(sk,"UpperChest")
	var head := Pose.point(sk,"Head")
	var joint := "RightUpperArm" if overhead else "RightLowerArm"
	var pivot := Pose.point(sk,joint)
	var a := grip.origin - grip.basis.y*back - pivot
	var b := grip.origin + grip.basis.y*length - pivot
	var axis := Vector3(-1,3,0).normalized() if overhead else Vector3(-3,-2,0).normalized()
	var lo := 0.
	var hi := .55
	for i: int in 9:
		var mid := 0. if i == 0 else (lo+hi)*.5
		var test := Quaternion(axis,mid)
		var start := pivot+test*a
		var end := pivot+test*b
		var near := Geometry3D.get_closest_points_between_segments(start,end,hip,chest)
		if near[0].distance_to(near[1]) < .16 or Geometry3D.get_closest_point_to_segment(head,start,end).distance_to(head) < .175:
			lo = mid
		elif i == 0:
			return grip
		else:
			hi = mid
	var turn := Quaternion(axis,hi*weight)
	Pose.turn(sk,sk.find_bone(joint),turn)
	return Transform3D(Basis(turn)*grip.basis,pivot+turn*(grip.origin-pivot))
