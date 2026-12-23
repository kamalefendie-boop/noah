extends SkeletonModifier3D
## Действия поверх дыхания и стойки. Оси скелета: +Z вперёд, +X влево.
const Pose = preload("res://scenes/cast_pose.gd")
const Places = preload("res://scenes/levels/camp_places.gd")
const Utensils = preload("res://scenes/levels/camp_utensils.gd")
## Дальше этого от клетки, где началось занятие, метры, живой переход не бывает.
const FAR := 3.
var props := Utensils.new()
var clips := preload("res://scenes/levels/camp_clips.gd").new()
var phase := 0.
var mode := ""
var weight := 0.
var anchor := Transform3D.IDENTITY
## Клетка, где человек занял место: лавка у костра бывает в трёх метрах от неё.
var home := Vector2.ZERO
var size := 1.
var seated := false
var initialized := false
var pose_weight := 1.
var _bed_poles: Dictionary[String, Vector3] = {}
var _bed_time := -1.


func attach(sk: Skeleton3D, order: int) -> void:
	clips.bind(sk, order)
	phase = fmod(order * 2.37, TAU)
	size = sk.get_bone_global_rest(sk.find_bone("Hips")).origin.y / .94
	sk.add_child(self)
	# Сначала поза, затем подол и симуляция по фактическим положениям ног.
	for child: Node in sk.get_children():
		if child is ClothBones or child is PersonFigure.Fabric:
			sk.move_child(child,-1)
	add_child(props)
	active = false


static func job(activity: String, zone: String = "", progress: float = 0.) -> String:
	match activity:
		"dine", "feast": return "eat"
		"cook": return "knead" if zone == "kitchen_tent" else "cook"
		"help": return "scrub" if progress >= .75 else "prepare"
		"work", "count": return "desk"
		"heal": return "grind" if progress < .4 else "remedy"
		"report": return "explain"
		"entertain", "mock": return "talk"
		"rest", "sit": return "sit"
		"drink", "sleep", "serve", "wash": return activity
	return ""


func update(person: Dictionary, npc: Dictionary, row: Dictionary, beds: Dictionary, fire: Vector2, delta: float) -> void:
	var root: Node3D = person.node
	var free: bool = npc.out == "" and WorldState.combat.is_empty()
	var wanted := ""
	if free and npc.path.is_empty() and npc.goto.is_empty():
		var part := 0.
		if row.has_all(["from", "to"]) and row.to > row.from:
			part = clampf(float(WorldState.step - row.from) / float(row.to - row.from), 0., 1.)
		wanted = job(npc.activity, row.get("zone",""), part)
	var cell := Vector2i(npc.x,npc.y)
	if wanted == "sleep" and not beds.has(cell):
		wanted = ""
	var seconds := delta * float(Clock.speed) if not Clock.stopped() else 0.
	# После сна или ожидания мир ушёл вперёд без показа: человек уже далеко и сразу занят новым, без
	# проезда от прежнего места (#545).
	if weight > 0. and Vector2(root.position.x, root.position.z).distance_to(home) > FAR:
		weight = 0.
		mode = ""
		initialized = false
	if not free:
		weight = 0.
	elif mode != wanted and weight > 0.:
		weight = move_toward(weight, 0., seconds / (.58 if mode == "sleep" else .32))
	if weight == 0. and mode != wanted:
		mode = wanted
		if mode != "":
			home = Vector2(cell) + Vector2(.5, .5)
			anchor = Transform3D(Basis(Vector3.UP, root.rotation.y), Vector3(cell.x+.5,0,cell.y+.5))
			if row.has("face"):
				var dest: Vector2i = row.face
				anchor.basis = Basis(Vector3.UP, atan2(float(dest.x-cell.x),float(dest.y-cell.y)))
			seated = mode == "sit"
			if mode == "sleep":
				anchor = beds[cell]
				clips.bed_slot = posmod(cell.x + 2 * cell.y, clips.SLEEP.size())
			elif mode in ["eat","drink"] and row.get("zone","") == "campfire" and Places.SEATS.has(row.spot):
				anchor = Places.seat(fire,row.spot)
				seated = true
			props.prepare(mode,size)
	if wanted != "" and wanted == mode:
		weight = move_toward(weight, 1., seconds / (.98 if mode == "sleep" else .72)) if initialized else 1.
	initialized = true
	var blend := smoothstep(0.,1.,weight)
	active = blend > 0.
	pose_weight = blend
	props.visible = blend > .62
	if not active:
		return
	clips.time += seconds
	phase = fmod(phase + seconds * (1.34+.42*(size-.85)), TAU)
	var target := anchor.origin
	if seated:
		target.y = 0.
		# Опереться на передний край колоды, оставляя место подолу.
		target += anchor.basis.z*.10
	root.position = root.position.lerp(target, blend)
	root.rotation.y = lerp_angle(root.rotation.y, anchor.basis.get_euler().y, blend)
	if seated or mode == "sleep":
		var body: MeshInstance3D = person.body
		var lying := mode == "sleep"
		body.position.y = lerpf(.875,.20 if lying else .66,blend)
		body.rotation.x = -PI*.5*blend if lying else 0.
		(body.mesh as CapsuleMesh).height = lerpf(1.75,1.67 if lying else 1.25,blend)


func _process_modification() -> void:
	var sk := get_skeleton()
	if not active or sk == null or not sk.is_visible_in_tree():
		return
	if pose_weight >= 1.:
		_apply_routine(sk)
		return
	# У части костей нет дорожки в исходной стойке. Смешиваем итоговые
	# локальные углы после подгонки рук и ног, включая эти кости.
	var initial: Array[Quaternion] = []
	var pelvis := sk.find_bone("Hips")
	var origin := sk.get_bone_pose_position(pelvis)
	for i: int in sk.get_bone_count():
		initial.append(sk.get_bone_pose_rotation(i))
	_apply_routine(sk)
	sk.set_bone_pose_position(pelvis, origin.lerp(sk.get_bone_pose_position(pelvis), pose_weight))
	for i: int in initial.size():
		var start := initial[i]
		sk.set_bone_pose_rotation(i, start.slerp(sk.get_bone_pose_rotation(i), pose_weight))


func _apply_routine(sk: Skeleton3D) -> void:
	clips.apply(mode,seated,size,phase / TAU)
	var sway := sin(phase)
	if mode == "sleep":
		var dt := clips.time - _bed_time
		if dt < 0. or dt > .12:
			_bed_poles.clear()
		_bed_time = clips.time
		# Сохраняем исходную позу при перевороте. Коррекция только за краями матраса.
		for side: String in ["Left","Right"]:
			var wrist := Pose.point(sk, side + "Hand")
			var goal := wrist.clamp(Vector3(-.34,.052,-.88),Vector3(.34,.85,.85))
			var constrained := not goal.is_equal_approx(wrist)
			# После возврата руки на матрас локоть тоже должен успеть
			# вернуться к записанному углу, прежде чем отключим коррекцию.
			if constrained or _bed_poles.has(side):
				# Переносим плоскость сгиба вместе с направлением к ладони.
				# Проекция локтя прямо на новую ось могла менять знак при перевороте.
				var shoulder := Pose.point(sk,side+"UpperArm")
				var pole := Pose.point(sk,side+"LowerArm") - shoulder
				pole = Quaternion(shoulder.direction_to(wrist), shoulder.direction_to(goal)) * pole
				var axis := shoulder.direction_to(goal)
				var bend := pole.slide(axis).normalized()
				var catching_up := false
				if _bed_poles.has(side):
					var previous := _bed_poles[side].slide(axis).normalized()
					var limit := TAU * dt
					if not previous.is_zero_approx():
						var angle := previous.signed_angle_to(bend, axis)
						catching_up = absf(angle) > limit
						bend = previous.rotated(axis, clampf(angle, -limit, limit))
				if not constrained and not catching_up:
					_bed_poles.erase(side)
					continue
				_bed_poles[side] = bend
				_limb(sk,side,"Arm",goal,bend)
		return
	if mode in ["talk", "explain"]:
		return
	if seated:
		# Высота колод постоянна, длина ног у всех разная.
		for side: String in ["Left","Right"]:
			var ankle := Pose.point(sk,side+"Foot")
			ankle.y = .10*size
			_limb(sk,side,"Leg",ankle, Vector3(.10 if side=="Left" else -.10,1,1))
		if mode=="eat":
			_bend(sk,"Spine",.105)
			_bend(sk,"Chest",.055)
	var base := Pose.point(sk,"Hips")
	var right := Pose.point(sk,"RightHand")
	var left := Pose.point(sk,"LeftHand")
	match mode:
		"knead":
			# Оставляем продольное движение и перенос веса из записи.
			var middle := (left + right) * .5
			var dough := Vector3(0, props.height+.047, clampf(middle.z+.025,.35,.55))
			var press := 1. - smoothstep(.10,.19,middle.y-props.height)
			props.bowl.position = dough
			props.bowl.scale = Vector3(1.+press*.14,1.-press*.28,1.+press*.19)
			for side: String in ["Left","Right"]:
				var hand := left if side == "Left" else right
				var dx := 1. if side == "Left" else -1.
				hand.x = clampf(hand.x*dx,.048,.118)*dx
				hand.y = clampf(hand.y,props.height+.112,props.height+.235)
				hand.z = clampf(hand.z,.30,.54)
				_hand(sk,side,hand,dough+Vector3(.064*dx,.026,.045))
		"grind":
			var center := props.bowl.position
			var wrist := right.clamp(center+Vector3(-.12,.13,-.09),center+Vector3(.02,.24,.055))
			_hand(sk,"Left",center+Vector3(.138,.025,-.03),center)
			_hand(sk,"Right",wrist,center)
			_close(sk,"Right")
			var grip := _grip(sk,"Right")
			var tip := center + (grip-center).slide(Vector3.UP).limit_length(.04) + Vector3.UP*.036
			props.aim(grip,tip)
			props.hand_tool.scale.y = grip.distance_to(tip)/.12
		"scrub":
			var cloth := Vector3(clampf(right.x+.015,-.33,.30),props.height+.014,clampf(right.z+.036,.31,.59))
			props.hand_tool.position = cloth
			_hand(sk,"Right",cloth+Vector3(-.015,.067,-.042),cloth)
			var brace := Vector3(.302,props.height+.013,.334)
			_hand(sk,"Left",brace+Vector3(.03,.065,-.061),brace)
		"eat":
			# Высота запястья в клипе управляет ложкой, включая паузы и повторный наклон.
			var reach := smoothstep(.19,.62,(right.y-base.y)/size)
			_bend(sk,"Neck",.18*(1.-reach))
			Pose.steady_head(sk)
			var mouth := Pose.point(sk,"Head") + Vector3(-.02,.035,.134)*size
			var focus := base + Vector3(.052,.253+.037*reach+.013*sway,.39)*size
			left = focus + Vector3(.125,-.025,-.03)
			var target := (focus+Vector3(-.18,.118,-.025)).lerp(mouth+Vector3(-.154,-.085,.085),reach)
			# Ограничиваем поправку по глубине и оставляем дугу исходного взмаха.
			right = target + (right-target).limit_length(.08)*(.12+.46*sin(PI*reach))
			props.bowl.position = focus
			_hand(sk,"Left",left,focus)
			_hand(sk,"Right",right,focus.lerp(mouth,reach))
			props.aim(_grip(sk,"Right"),(focus+Vector3.UP*.058).lerp(mouth,reach))
		"serve":
			props.bowl.position = _grip(sk,"Left")+Vector3(0,.065,.018)
		"sit":
			props.bowl.position = left + Vector3(-.132,.012,.09)
			props.bowl.rotation.x = .33
		"drink":
			var raised := smoothstep(.41,.66,(right.y-base.y)/size)
			props.bowl.position = _grip(sk,"Right")+Vector3(.048,0,.033)
			props.bowl.rotation.x = -.87*raised
			_close(sk,"Right")
			if seated:
				_hand(sk,"Left",base+Vector3(.20,.115,.33)*size,base)
		"cook":
			var top := _grip(sk,"Right")
			var shaft := (_grip(sk,"Left")-top).normalized()
			var center := props.bowl.position
			var tip := top+shaft*.65
			var offset := Vector2(tip.x-center.x,tip.z-center.z).limit_length(.165)
			tip = center+Vector3(offset.x,.035,offset.y)
			var guide := top.lerp(tip,.5)
			_limb(sk,"Left","Arm",guide+Vector3(.042,0,-.045),Vector3(1,-.8,-.4))
			_aim(sk,"LeftHand","LeftMiddleProximal",guide-Pose.point(sk,"LeftHand"))
			Pose.support(sk,"Left","grip")
			_close(sk,"Left")
			_close(sk,"Right")
			props.aim(top,tip)
		"desk":
			var grip := _grip(sk,"Right")
			var tip := Vector3(grip.x+.048,props.height+.016,grip.z+.044)
			_close(sk,"Right")
			props.aim(grip,tip)
		"remedy":
			var grip := _grip(sk,"Right")
			props.bowl.position = grip+Vector3(.035,-.026,.018)
			_close(sk,"Right")
		"prepare":
			props.hand_tool.position = _grip(sk,"Right")
			props.hand_tool.rotation.x = clampf((right.y-props.height-.14)*-2.,-.8,.1)
			_close(sk,"Right")
		"wash":
			_bend(sk,"Spine",.48+.08*sway)
			_bend(sk,"Chest",.4+.08*sway)
			var focus := base + Vector3(0,-.21+.14*sway,.46)
			props.bowl.position = focus + Vector3(0,0,.07)
			_hand(sk,"Left",focus+Vector3(.074,0,.048*cos(phase*3.)),focus)
			_hand(sk,"Right",focus+Vector3(-.074,0,-.048*cos(phase*3.)),focus)


static func _grip(sk: Skeleton3D, side: String) -> Vector3:
	return Pose.point(sk,side+"Hand").lerp(Pose.point(sk,side+"MiddleProximal"),.76)


static func _close(sk: Skeleton3D, side: String) -> void:
	Pose.fingers(sk,side,Pose.axes(sk,side),"closed",.78,.012)


func _hand(sk: Skeleton3D, side: String, wrist: Vector3, focus: Vector3) -> void:
	var x := 1. if side=="Left" else -1.
	var pole := Vector3(x*.66,-1,-.28)
	if mode == "eat" and side == "Right":
		var elbow := Pose.point(sk,"RightLowerArm") - Pose.point(sk,"RightUpperArm")
		pole = pole.lerp(elbow.normalized(),.68)
	_limb(sk,side,"Arm",wrist,pole)
	var dir := focus - Pose.point(sk,side+"Hand")
	if mode == "drink" and x>0:
		dir = Vector3(-x*.33,-.28,1.)
	_aim(sk,side+"Hand",side+"MiddleProximal",dir)
	Pose.support(sk,side,"free")
	if side=="Right" and mode=="eat":
		Pose.fingers(sk,side,Pose.axes(sk,side),"closed",.78,.012)


static func _bend(sk: Skeleton3D, bone: String, angle: float) -> void:
	Pose.turn(sk,sk.find_bone(bone),Quaternion(Vector3.RIGHT,angle))


static func _aim(sk: Skeleton3D, bone: String, child: String, dir: Vector3) -> void:
	var axis := Pose.point(sk,child)-Pose.point(sk,bone)
	if dir.length_squared()>.00001:
		Pose.turn(sk,sk.find_bone(bone),Quaternion(axis.normalized(),dir.normalized()))


## Двухзвенная цепь с неизменными длинами костей и направлением сгиба.
static func _limb(sk: Skeleton3D, side: String, kind: String, goal: Vector3, pole: Vector3) -> void:
	var upper := side+"Upper"+kind
	var lower := side+"Lower"+kind
	var end := side+("Hand" if kind=="Arm" else "Foot")
	var start := Pose.point(sk,upper)
	var a := start.distance_to(Pose.point(sk,lower))
	var b := Pose.point(sk,lower).distance_to(Pose.point(sk,end))
	var axis := (goal-start).normalized()
	var d := clampf(start.distance_to(goal),absf(a-b)+.004,a+b-.002)
	var along := (a*a+d*d-b*b)/(2.*d)
	var hinge := axis*along + pole.slide(axis).normalized()*sqrt(maxf(0.,a*a-along*along))
	_aim(sk,upper,lower,hinge)
	_aim(sk,lower,end,axis*d-hinge)
