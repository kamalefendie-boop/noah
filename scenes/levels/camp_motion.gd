extends SkeletonModifier3D
## Действия поверх дыхания и стойки. Оси скелета: +Z вперёд, +X влево.
const Pose = preload("res://scenes/cast_pose.gd")
const Places = preload("res://scenes/levels/camp_places.gd")
const Utensils = preload("res://scenes/levels/camp_utensils.gd")
var props := Utensils.new()
var gear: Node3D
var phase := 0.
var mode := ""
var weight := 0.
var anchor := Transform3D.IDENTITY
var size := 1.
var seated := false
var initialized := false


func attach(sk: Skeleton3D, order: int) -> void:
	phase = fmod(order * 2.37, TAU)
	size = sk.get_bone_global_rest(sk.find_bone("Hips")).origin.y / .94
	gear = sk.get_node_or_null("Equipment")
	sk.add_child(self)
	# Сначала поза, затем подол и симуляция по фактическим положениям ног.
	for child: Node in sk.get_children():
		if child is ClothBones or child is PersonFigure.Fabric:
			sk.move_child(child,-1)
	add_child(props)
	active = false


static func job(activity: String) -> String:
	match activity:
		"dine", "feast": return "eat"
		"cook", "help": return "cook"
		"work", "count", "heal": return "desk"
		"rest", "sit": return "sit"
		"drink", "sleep", "serve", "wash": return activity
	return ""


func update(person: Dictionary, npc: Dictionary, row: Dictionary, beds: Dictionary, fire: Vector2, delta: float) -> void:
	var root: Node3D = person.node
	var free: bool = npc.out == "" and WorldState.combat.is_empty()
	var wanted := job(npc.activity) if free and npc.path.is_empty() and npc.goto.is_empty() else ""
	var cell := Vector2i(npc.x,npc.y)
	if wanted == "sleep" and not beds.has(cell):
		wanted = ""
	var seconds := delta * float(Clock.speed) if not Clock.stopped() else 0.
	if not free:
		weight = 0.
	elif mode != wanted and weight > 0.:
		weight = move_toward(weight, 0., seconds / (.58 if mode == "sleep" else .32))
	if weight == 0. and mode != wanted:
		mode = wanted
		if mode != "":
			anchor = Transform3D(Basis(Vector3.UP, root.rotation.y), Vector3(cell.x+.5,0,cell.y+.5))
			if row.has("face"):
				var dest: Vector2i = row.face
				anchor.basis = Basis(Vector3.UP, atan2(float(dest.x-cell.x),float(dest.y-cell.y)))
			seated = mode == "sit"
			if mode == "sleep":
				anchor = beds[cell]
			elif mode in ["eat","drink"] and row.get("zone","") == "campfire" and Places.SEATS.has(row.spot):
				anchor = Places.seat(fire,row.spot)
				seated = true
			props.prepare(mode,size)
	if wanted != "" and wanted == mode:
		weight = move_toward(weight, 1., seconds / (.98 if mode == "sleep" else .72)) if initialized else 1.
	initialized = true
	var blend := smoothstep(0.,1.,weight)
	active = blend > 0.
	influence = blend
	if gear != null:
		gear.visible = blend < .15
	props.visible = blend > .62
	if not active:
		return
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
	var hips := sk.find_bone("Hips")
	var sway := sin(phase)
	if mode == "sleep":
		_sleep(sk, hips, sway)
		return
	if seated:
		sk.set_bone_pose_position(hips,Vector3(0,.52+.105*size,0))
		for side: String in ["Left","Right"]:
			var sign_x := 1. if side=="Left" else -1.
			_limb(sk,side,"Leg",Vector3(.171*sign_x,.103,.38)*size, Vector3(.13*sign_x,1,1))
			_aim(sk,side+"Foot",side+"Toes",Vector3(.12*sign_x,-.45,1.))
	var lean := .13 if seated else .045
	if mode in ["cook","desk"]:
		lean = .21 + .045*sway
	if mode == "wash":
		lean = .88 + .16*sway
	_bend(sk,"Spine",lean*.55)
	_bend(sk,"Chest",lean*.45+.02*sin(phase+.3))
	_bend(sk,"Neck",.24 if mode in ["cook","desk","eat"] else .08)
	var base := Pose.point(sk,"Hips")
	var reach := smoothstep(.10,.43,phase/TAU) * (1.-smoothstep(.59,.93,phase/TAU))
	_bend(sk,"Head",.14*reach if mode=="eat" else (-.34*reach if mode=="drink" else 0.))
	var mouth := Pose.point(sk,"Head") + Vector3(0,.035,.134)*size
	var left := base + Vector3(.19,.12,.33)*size
	var right := base + Vector3(-.19,.12,.33)*size
	var focus := left.lerp(right,.5)
	match mode:
		"eat","serve":
			focus = base + Vector3(.065,.265+.025*sway,.38)*size
			left = focus + Vector3(.125,-.025,-.03)
			right = focus + Vector3(-.19,.119,-.02)
			if mode == "eat":
				right = right.lerp(mouth + Vector3(-.147,-.092,.089),reach)
				right.z += .065*sin(PI*reach)
			else:
				right.y -= .11
			props.bowl.position = focus
		"drink":
			focus = (base + Vector3(-.10,.27,.39)*size).lerp(mouth+Vector3(0,-.045,.076),reach)
			props.bowl.position = focus
			props.bowl.rotation.x = -.9*reach
			right = focus + Vector3(-.086,-.035,-.026)
		"cook":
			focus = props.bowl.position + Vector3(.11*cos(phase*2.),.043,.11*sin(phase*2.))
			right = focus + Vector3(-.09,.36,-.104)
			left = props.bowl.position + Vector3(.21,.21,-.105)
		"desk":
			focus = Vector3(-.04+.095*sin(phase*2.),.87*size,.4+.048*sin(phase*7.))
			right = focus + Vector3(-.065,.105,-.061)
			left = Vector3(.185,.934*size,.38)
		"wash":
			focus = base + Vector3(0,-.21+.14*sway,.46)
			left = focus + Vector3(.074,0,.048*cos(phase*3.))
			right = focus + Vector3(-.074,0,-.048*cos(phase*3.))
	_hand(sk,"Left",left,focus)
	_hand(sk,"Right",right,mouth if mode=="eat" and reach>.65 else focus)
	var grip := Pose.point(sk,"RightHand") + (Pose.point(sk,"RightMiddleProximal")-Pose.point(sk,"RightHand"))*.76
	if mode=="eat":
		props.aim(grip,(focus+Vector3.UP*.058).lerp(mouth,reach))
	elif mode in ["cook","desk"]:
		props.aim(grip,focus)


func _sleep(sk: Skeleton3D, hips: int, sway: float) -> void:
	sk.set_bone_pose_position(hips, Vector3(0,.154*size,.015))
	var q := Quaternion(Vector3.RIGHT,-PI*.5)
	var rest := sk.get_bone_global_rest(hips).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(hips,q*rest)
	_bend(sk,"Spine",.025+.012*sway)
	_bend(sk,"Neck",.14)
	Pose.turn(sk,sk.find_bone("Head"),Quaternion(Vector3.FORWARD,.42))
	for side: String in ["Left","Right"]:
		var x := 1. if side=="Left" else -1.
		_limb(sk,side,"Leg",Vector3(x*.14,.10,.82)*size, Vector3(x*.28,1,0))
		_aim(sk,side+"Foot",side+"Toes",Vector3(x*.33,1,.48))
		var wrist := Vector3(.08,.326,-.19) if x>0 else Vector3(-.255,.115,-.02)
		_limb(sk,side,"Arm",wrist*size, Vector3(x,-.29,0))
		_aim(sk,side+"Hand",side+"MiddleProximal",Vector3(-1,0,.28) if x>0 else Vector3(0,0,1))


func _hand(sk: Skeleton3D, side: String, wrist: Vector3, focus: Vector3) -> void:
	var x := 1. if side=="Left" else -1.
	_limb(sk,side,"Arm",wrist,Vector3(x*.66,-1,-.28))
	var dir := focus - Pose.point(sk,side+"Hand")
	if mode == "sit" or mode == "drink" and x>0:
		dir = Vector3(-x*.33,-.28,1.)
	_aim(sk,side+"Hand",side+"MiddleProximal",dir)
	Pose.support(sk,side,"free")
	if side=="Right" and mode in ["eat","cook","desk"]:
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
