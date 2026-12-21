extends RefCounted
## Отслеживание опоры по двум ступням. Логика шага мира не меняется.
var last := Vector3.INF
var forward := Vector3.ZERO
var previous := [Vector3.INF,Vector3.INF]
var travel := 0.
var delay := 0.
var foot := -1
var feet: Array[int] = []
var toes: Array[int] = []
var effort := 0.
var next_breath := .34
var last_seen := 0.
var count := 0

static func breath_period(rest: float, exertion: float) -> float:
	return rest * lerpf(1.,.46,clampf(exertion,0.,1.))

static func distance_for(step: float, speed: float, quiet: bool) -> float:
	return step * (.71 if quiet else lerpf(1.,1.62,smoothstep(2.85,5.2,speed)))

func _place(rig: Skeleton3D, index: int, pos: Vector3, dir: Vector3) -> Vector3:
	var side := 1. if index==0 else -1.
	if feet[index] < 0: return pos+Vector3.UP.cross(dir)*(.092*side)
	var p := rig.get_bone_global_pose(feet[index]).origin
	if toes[index]>=0: p = p.lerp(rig.get_bone_global_pose(toes[index]).origin,.62)
	return rig.to_global(p)

func sample(actor: Node3D, rig: Skeleton3D, delta: float, spacing: float, quiet: bool) -> Dictionary:
	if delta <= .00001: return {}
	if feet.is_empty():
		for side: String in ["Left","Right"]:
			feet.append(rig.find_bone(side+"Foot"))
			toes.append(rig.find_bone(side+"Toes"))
	var pos := actor.global_position
	var dir := actor.global_basis.z.normalized()
	var from := last
	last = pos
	var turn := forward.angle_to(dir) if forward.length_squared()>.01 else 0.
	forward = dir
	delay -= delta
	effort = move_toward(effort,0.,delta*.17)
	if not from.is_finite() or pos.distance_to(from)>minf(1.,delta*9.+.09) or delta>.25:
		previous = [Vector3.INF,Vector3.INF]
		travel = 0.
		foot = -1
		return {}
	var length := pos.distance_to(from)
	var speed := length / delta
	var pivot := speed<.85 and turn/delta>3.9 and turn<.8
	if speed<.12 and not pivot:
		travel = minf(travel,.14)
		return {}
	if speed>3.7: effort = minf(1.,effort+delta*1.52)
	travel += length
	var stride := distance_for(spacing,speed,quiet)
	var a := _place(rig,0,pos,dir)
	var b := _place(rig,1,pos,dir)
	var points := [a,b]
	var pick := 0
	var best := INF
	for i: int in 2:
		var old: Vector3 = previous[i]
		var point: Vector3 = points[i]
		var drift := point.distance_to(old)/delta if old.is_finite() else 0.
		var score := point.y + minf(.14,drift*.021) + (.17 if foot == i else 0.)
		previous[i] = point
		if score < best:
			pick = i
			best = score
	if delay>0. or (not pivot and (travel<stride*.72 or (best>.122 and travel<stride*1.13))): return {}
	var contact: Vector3 = points[pick]
	if contact.y>.21 and not pivot: return {}
	foot = pick
	count += 1
	travel = 0.
	delay = .29 if pivot else .112
	var at := Vector3(contact.x,0.,contact.z)
	return {"at":at,"side":pick,"pivot":pivot,"speed":speed,"dir":dir,"index":count}
