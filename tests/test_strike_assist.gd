extends GutTest

const Assist = preload("res://scenes/strike_assist.gd")
const Pose = preload("res://scenes/cast_pose.gd")
const Motion = preload("res://scenes/combat_motion.gd")
const ID := "goblin_ravine"


func test_window_and_confirmed_melee_only() -> void:
	var guide := Assist.new("test", .4, 1., Vector3.ZERO, Vector3.BACK, Vector3.UP, false, false)
	assert_eq(guide.weight(.24), 0.)
	assert_almost_eq(guide.weight(.325), .5, .001)
	assert_eq(guide.weight(.4), 1.)
	assert_eq(guide.weight(.61), 0.)
	for role: String in Assist.WEAPONS:
		var item: String = Assist.WEAPONS[role]
		for outcome: String in ["armor","blood","blunt"]:
			assert_true(Assist.accepts(role,item,outcome))
		for outcome: String in ["miss","push",""]:
			assert_false(Assist.accepts(role,item,outcome))
	assert_false(Assist.accepts("horst","sword","blood"))
	assert_false(Assist.accepts("noah","bow","blood"))


func test_blade_uses_edge_and_handles_deep_close_contact() -> void:
	var guide := Assist.new("cut", .45, 1., Vector3(0.,1.,1.), Vector3.BACK, Vector3.UP, false, false)
	var across := Vector3(.28,0.,0.)
	var short := Vector3(0.,1.,.78)
	var deep := Vector3(0.,1.,.98)
	assert_gt(guide.correction(short-across,short+across).z, .07)
	assert_lt(guide.correction(deep-across,deep+across).z, -.09)
	guide.shield = true
	assert_almost_eq(guide.correction(deep-across,deep+across).z, .02, .001)
	assert_lte(guide.correction(Vector3.ZERO,Vector3.UP).length(), Assist.LIMIT+.00001)
	guide.edge = Vector3.UP*.238
	var stab := Vector3(0.,1.,1.07)
	assert_lt(guide.correction(stab-Vector3.BACK*.238,stab).z,-.06)
	guide.spear = true
	assert_almost_eq(guide.correction(stab-Vector3.BACK*.65,stab).z,-.065,.001)


func test_guard_guides_to_the_curved_surface_even_at_the_edges() -> void:
	for x: float in [-.5,0.,.5]:
		for y: float in [-.65,-.32,.1,.46]:
			var p := Assist.on_plate(Vector3(x,y,0.))
			assert_false(Assist.Shield.face(p).is_empty())


func _duel(role: String) -> WorldView:
	TestKit.reset()
	Combat.no_quiet = true
	WorldState.step = Clock.time_to_step(2,12,0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 4
	var original: Dictionary = Combat.combats[ID]
	var duel: Dictionary = original.duplicate(true)
	duel.attacker = Combat.NOAH
	duel.units = duel.units.filter(func(u: Dictionary) -> bool: return u.id == "g_cutter")
	duel.units[0].figure = role
	duel.units[0].dir = 0
	duel.units[0].cell = [5,36]
	Combat.combats[ID] = duel
	Combat.start(ID)
	var view := WorldView.new()
	add_child_autofree(view)
	Combat.combats[ID] = original
	return view


func after_each() -> void:
	Combat.no_quiet = false
	WorldState.combat = {}
	Combat.showing = false


func test_noah_blade_meets_guard() -> void:
	_check_rig("noah")


func test_knight_keeps_shield_arm() -> void:
	_check_rig("knight")


func test_chief_keeps_grip() -> void:
	_check_rig("goblin_chief")


func test_spear_keeps_both_hands() -> void:
	_check_rig("spearman")


func test_knight_short_windup_at_30_fps() -> void:
	_check_arc("knight")


func test_chief_follow_through_at_30_fps() -> void:
	_check_arc("goblin_chief")


func _check_arc(role: String) -> void:
	var view := _duel(role)
	var fighter: PersonFigure = view._units.g_cutter.figure
	var node: Node3D = view._units.g_cutter.node
	node.position = view.noah.position + Vector3.LEFT*.75
	node.rotation.y = PI/2.
	view.noah.rotation.y = -PI/2.
	var hand := fighter.equipment
	var sk := fighter.skeleton
	var mixer := Motion.player(Motion.entry(view,"g_cutter"))
	Motion.ready(mixer,false,hand.weapon)
	mixer.advance(.42)
	fighter.show_gear(true)
	mixer.set_meta(&"last_attack","alt_"+Motion.SLASH if role=="goblin_chief" else "")
	var lane := view.motion
	lane.begin(view,{"k":"hit","who":"g_cutter","target":"noah","fx":"blunt"})
	var wrist := sk.find_bone("RightHand")
	var upper := sk.find_bone("RightUpperArm")
	if role=="knight":
		assert_not_null(hand.assist.arm_take)
	else:
		assert_true(hand.assist.sweep)
	var previous: Array[Quaternion] = []
	var worst := [0.,0.,0.]
	for frame: int in range(1,ceili(lane.duration*30.)):
		lane.elapsed = frame/30.
		lane.place()
		mixer.advance(1./30.)
		lane.feet._process_modification()
		hand._process_modification()
		var current: Array[Quaternion] = [sk.get_bone_pose_rotation(wrist),
			sk.get_bone_global_pose(upper).basis.get_rotation_quaternion(),hand.main.basis.get_rotation_quaternion()]
		if not previous.is_empty():
			for i: int in current.size():
				worst[i] = maxf(worst[i],rad_to_deg(previous[i].angle_to(current[i])))
		previous = current
	lane.stop()
	assert_lt(worst[0],42.,role+" запястье")
	assert_lt(worst[1],44.,role+" плечо")
	assert_lt(worst[2],44.,role+" оружие")


func _check_rig(role: String) -> void:
	var view := _duel("knight" if role=="noah" else role)
	var fig: PersonFigure = view._units.g_cutter.figure
	assert_eq(fig._key, "knight" if role=="noah" else role)
	var node: Node3D = view._units.g_cutter.node
	var hero := role=="noah"
	var uid := "noah" if hero else "g_cutter"
	var other := "g_cutter" if hero else "noah"
	view.noah.rotation.y = -PI/2.
	node.rotation.y = PI/2.
	var data := Motion.entry(view, uid)
	var mixer := Motion.player(data)
	var hand: Motion.Gear = view.figure._held_knife if hero else fig.equipment
	var sk := hand.get_skeleton()
	var reach := 1.5 if role=="spearman" else .75
	for direction: Vector3 in [Vector3.LEFT, Vector3(-1.,0.,1.)]:
		node.position = view.noah.position + direction * reach
		node.rotation.y = atan2(-direction.x,-direction.z)
		view.noah.rotation.y = atan2(direction.x,direction.z)
		var origin := node.position
		Motion.ready(mixer,false,hand.weapon)
		mixer.advance(.42)
		fig.show_gear(true)
		fig.equipment._process_modification()
		# Промах в конце предыдущей итерации тоже меняет очередь ударов.
		# На диагонали проверяем именно следующий дубль, если он есть.
		var last := ""
		if direction.z != 0.:
			if hero: last = Motion.STABBING
			if role == "knight": last = Motion.SLASH
			if role == "goblin_chief": last = "alt_" + Motion.SLASH
			if role == "spearman": last = Motion.SPEAR
		mixer.set_meta(&"last_attack", last)
		var action := {"k":"hit","who":uid,"target":other,"fx":"armor" if hero else "blood"}
		var lane := view.motion
		lane.begin(view, action)
		var guide := hand.assist
		assert_not_null(guide,role)
		if guide == null:
			return
		assert_eq(guide.shield,hero)
		var marker := lane.contact
		var span := lane.duration
		var moved := 0.
		# Сравниваем кисти до и после на одной и той же позе исходного клипа.
		hand.assist = null
		for i: int in range(1,ceili((marker+.23)*60.)+1):
			lane.elapsed = i / 60.
			lane.place()
			mixer.advance(1./60.)
			if absf(lane.elapsed-marker) > .214: continue
			lane.feet._process_modification()
			guide.prepare_arm(sk,mixer)
			hand._process_modification()
			var grip := hand.main.transform
			var wrist := Pose.point(sk,"RightHand")
			var lead := Pose.point(sk,"LeftHand")
			var foot := Pose.point(sk,"LeftFoot")
			var upper := wrist.distance_to(Pose.point(sk,"RightLowerArm"))
			guide.apply(sk,mixer,hand.main)
			var delta_hand := hand.main.position - grip.origin
			moved = maxf(moved,delta_hand.length())
			assert_lt((Pose.point(sk,"RightHand")-wrist-delta_hand).length(), .0003,role)
			var second := delta_hand if role=="spearman" else Vector3.ZERO
			assert_lt((Pose.point(sk,"LeftHand")-lead-second).length(),.0003,role)
			assert_almost_eq(Pose.point(sk,"RightHand").distance_to(Pose.point(sk,"RightLowerArm")),upper,.0001)
			assert_eq(Pose.point(sk,"LeftFoot"),foot)
			assert_eq(node.position,origin)
			if role == "knight":
				var sword := hand.offhand.transform.affine_inverse() * hand.main.transform
				var guard := AABB(Vector3(-.36,-.50,-.02),Vector3(.71,.87,.20)).grow(.02)
				assert_null(guard.intersects_segment(sword*(Vector3.DOWN*.14),sword*(Vector3.UP*.826)))
		assert_gt(moved,.0001,role)
		assert_lte(moved,Assist.LIMIT+.001)
		assert_eq(marker,lane.contact)
		assert_eq(span,lane.duration)
		hand.assist = guide
		lane.stop()
		assert_null(hand.assist)
		action.fx = "miss"
		lane.begin(view,action)
		assert_null(hand.assist)
		lane.stop()
