extends GutTest
## Проверяем показ уже рассчитанного боя с настоящими моделями и скелетами.
const ID: String = "goblin_ravine"
var original: Dictionary
var hits: Array[Dictionary] = []
var previous_slow: bool


func before_each() -> void:
	TestKit.reset()
	# События в тестах создаются вручную, без выбора темпа в ходе ИИ.
	previous_slow = Combat._show_slow
	Combat._show_slow = false
	original = Combat.combats[ID]
	hits.clear()
	Combat.no_quiet = true
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 4


func after_each() -> void:
	Combat._show_slow = previous_slow
	Combat.combats[ID] = original
	WorldState.combat = {}
	Combat.showing = false


func _fight(uid: String, x: int) -> WorldView:
	var info: Dictionary = original.duplicate(true)
	info.attacker = Combat.NOAH
	info.units = info.units.filter(func(u: Dictionary) -> bool: return u.id == uid)
	info.units[0].cell = [x, 36]
	info.units[0].dir = 0
	Combat.combats[ID] = info
	Combat.start(ID)
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	view.contact_shown.connect(func(who: String, target: String, kind: String, at: Vector3) -> void:
		hits.append({"who": who, "target": target, "kind": kind, "at": at}))
	return view


func test_cutter_moves_then_hits_chest_once_without_changing_world() -> void:
	var view: WorldView = _fight("g_cutter", 3)
	var c: Dictionary = WorldState.combat
	Combat._show_begin(c)
	Combat.walk(c, "g_cutter", [Vector2i(4, 36), Vector2i(5, 36)] as Array[Vector2i], 2)
	CombatStrikes.strike(c, "g_cutter", Combat.NOAH)
	Combat.showing = false
	var state: String = WorldState.fingerprint()
	view.refresh()
	view._advance_play(0.08)
	var node: Node3D = view._units["g_cutter"].node
	assert_gt(node.position.x, 3.5)
	assert_lt(node.position.x, 4.5)
	view._advance_play(0.32)
	assert_eq(view.motion.clip, WorldView.Motion.SWORD)
	Sfx.played.clear()
	Sfx._last_ms.erase("hurt_pulse")
	view._advance_play(view.motion.contact - view.motion.elapsed - 0.01)
	assert_false(Sfx.played.has("hurt_pulse"))
	assert_true(hits.is_empty())
	view._advance_play(0.02)
	assert_eq(hits.size(), 1)
	assert_eq(hits[0].target, Combat.NOAH)
	assert_eq(Sfx.played.count("hurt_pulse"), 1)
	assert_lt(hits[0].at.distance_to(view.noah.global_position + Vector3.UP * 0.9), 0.4)
	view._advance_play(3.0)
	assert_false(view.is_playing())
	assert_eq(hits.size(), 1)
	assert_eq(state, WorldState.fingerprint())


func test_archer_tip_arrives_at_chest_before_arrow_disappears() -> void:
	var view: WorldView = _fight("g_archer", 2)
	var c: Dictionary = WorldState.combat
	Combat._show_begin(c)
	CombatStrikes.strike(c, "g_archer", Combat.NOAH)
	Combat.showing = false
	view.refresh()
	assert_true(view.awaiting_wound())
	view._advance_play(0.1)
	assert_eq(view.motion.clip, WorldView.Motion.SHOT)
	var gear: WorldView.Motion.Gear = view.motion.bow
	gear.player.seek(gear.RELEASE + 0.01, true)
	gear._process_modification()
	assert_true(gear.arrow.visible)
	gear.player.seek(gear.RELEASE + gear._shot_time - 0.001, true)
	gear._process_modification()
	var tip: Vector3 = gear.arrow.to_global(Vector3.BACK * 0.875)
	assert_lt(tip.distance_to(WorldView.Motion.anchor(view, Combat.NOAH)), 0.03)
	assert_true(hits.is_empty())
	view._advance_play(2.0)
	assert_eq(hits.size(), 1)
	assert_false(gear.arrow.visible)
	assert_false(view.awaiting_wound())


func test_final_stab_holds_victim_and_knife_until_contact() -> void:
	var view: WorldView = _fight("g_cutter", 5)
	view.prepare_stab("g_cutter")
	assert_true(view.defer_knife_line("Убит", "g_cutter", "убит"))
	WorldState.combat = {}
	view.refresh()
	view.refresh()
	view._process(0.2)
	assert_true(view._units.has("g_cutter"))
	assert_true(view.figure._held_knife.main.is_visible_in_tree())
	assert_true(hits.is_empty())
	view._advance_play(0.25)
	assert_eq(hits.size(), 1)
	view._advance_play(2.0)
	assert_false(view.is_playing())
	assert_false(view._units.has("g_cutter"))

func test_reactions_and_fallbacks_do_not_shift_fighters_or_change_stock() -> void:
	var lib: AnimationLibrary = WorldView.Motion.library()
	assert_eq(lib.get_animation_list().size(), 17)
	for key: StringName in lib.get_animation_list():
		var clip: Animation = lib.get_animation(key)
		if key in [WorldView.Motion.STAB, WorldView.Motion.CUT]:
			assert_true(clip.has_marker(&"contact"))
		else:
			assert_false(is_same(clip, WorldView.Motion.STOCK.get_animation(key)))
		var guard: bool = key in [WorldView.Motion.GUARD, WorldView.Motion.BOW_GUARD]
		assert_eq(clip.loop_mode, Animation.LOOP_LINEAR if guard else Animation.LOOP_NONE)
	var dodge: Animation = lib.get_animation(WorldView.Motion.DODGE)
	var hips: int = dodge.find_track("%GeneralSkeleton:Hips", Animation.TYPE_POSITION_3D)
	assert_gte(hips, 0)
	for i: int in dodge.track_get_key_count(hips):
		var pos: Vector3 = dodge.track_get_key_value(hips, i)
		assert_eq(Vector2(pos.x, pos.z), Vector2.ZERO)
	var view: WorldView = _fight("g_cutter", 5)
	var leg: Vector3 = WorldView.Motion.anchor(view, "g_cutter", true)
	var chest: Vector3 = WorldView.Motion.anchor(view, "g_cutter")
	assert_lt(leg.y, chest.y - 0.15)
	assert_gt(leg.y, 0.0)

func test_knife_whoosh_only_at_release() -> void:
	var view: WorldView = _fight("g_archer", 2)
	World.submit("cthrow:g_archer,body,auto")
	World.step()
	view.refresh()
	assert_true(view.throwing())
	Sfx.played.clear()
	var knife: Variant = view.figure._held_knife
	var release: float = knife.release_time
	knife.player.seek(release - 0.03, true)
	view._process(0.01)
	assert_false(Sfx.played.has("blade_swing"))
	knife.player.seek(release + 0.01, true)
	view._process(0.01)
	view._process(0.01)
	assert_eq(Sfx.played.count("blade_swing"), 1)
	assert_eq(Sfx.played.count("knife_air"), 1)
	assert_false(Sfx.played.has("knife_land"))


func test_throw_trail_impact_and_chest_follow_the_same_knife() -> void:
	var view: WorldView = _fight("g_cutter", 3)
	var camera: Camera3D = Camera3D.new()
	view.add_child(camera)
	camera.rotation_degrees = Vector3(-45, 45, 0)
	camera.make_current()
	var gear: NoahFigure.HandGear = view.figure._held_knife
	World.submit("cthrow:g_cutter,body,hit")
	World.step()
	view.refresh()
	Sfx.played.clear()
	var during: float = lerpf(gear.release_time, gear.impact_time, 0.6)
	gear.player.seek(during, true)
	view._process(0.016)
	gear._process_modification()
	assert_true(gear._wake.visible)
	assert_true(view._embedded.is_empty())
	assert_eq(gear._wake.mesh.get_surface_count(), 1)
	assert_false(Sfx.played.has("knife_land"))
	var at: Transform3D = gear.contact_pose()
	gear.player.seek(gear.impact_time + 0.01, true)
	gear._process_modification()
	assert_eq(gear._wake.mesh.get_surface_count(), 2)
	view._process(0.016)
	assert_eq(Sfx.played.count("knife_land"), 1)
	assert_eq(view._embedded.size(), 1)
	if view._embedded.is_empty():
		return
	var pin: WorldView.EmbeddedKnife = view._embedded[0]
	assert_eq((pin.socket as BoneAttachment3D).bone_name, "Chest")
	assert_lt(pin.blade.global_position.distance_to(at.origin), 0.11)
	assert_gt(pin.blade.global_basis.y.normalized().dot(at.basis.y.normalized()), 0.999)
	var local: Transform3D = pin.blade.transform
	view.refresh()
	assert_eq(view._embedded.size(), 1)
	for node: Node in view._loose.get_children():
		assert_false(node is WorldView.GroundKnife)
	var body: Node3D = view._units.g_cutter.node
	var before: Vector3 = pin.blade.global_position
	body.position.x += 1.0
	body.rotate_y(0.7)
	assert_gt(pin.blade.global_position.distance_to(before), 0.6)
	assert_eq(pin.blade.transform, local)
	gear.player.seek(gear.impact_time + 0.20, true)
	gear._process_modification()
	view._process(0.016)
	assert_false(gear._wake.visible)
	assert_eq(Sfx.played.count("knife_land"), 1)


func test_armor_deflects_knife_onto_ground() -> void:
	var view: WorldView = _fight("g_cutter", 3)
	var unit: Dictionary = WorldState.combat.units.g_cutter
	unit.armor = "light"
	unit.armor_front = false
	World.submit("cthrow:g_cutter,body,miss")
	World.step()
	view.refresh()
	var gear: NoahFigure.HandGear = view.figure._held_knife
	gear.player.seek(gear.impact_time - 0.02, true)
	gear._process_modification()
	var at: Transform3D = gear.contact_pose()
	gear.player.seek(gear.impact_time + 0.01, true)
	gear._process_modification()
	view._process(0.016)
	assert_true(view._embedded.is_empty())
	var dropped: WorldView.GroundKnife = null
	for node: Node in view._loose.get_children():
		if node is WorldView.GroundKnife:
			dropped = node
	assert_not_null(dropped)
	if dropped != null:
		assert_true(dropped.global_transform.is_equal_approx(at))
		dropped._process(0.65)
		assert_false(dropped.is_processing())
		assert_lt(dropped.position.y, 0.02)
		assert_eq(dropped.get_meta("item"), Combat.KNIFE_ITEM)


func test_fatal_throw_keeps_knife_attached_during_fall_then_allows_pickup() -> void:
	var view: WorldView = _fight("g_cutter", 3)
	var unit: Dictionary = WorldState.combat.units.g_cutter
	unit.wounds_max = 1
	World.submit("cthrow:g_cutter,body,hit")
	World.step()
	view.refresh()
	var gear: NoahFigure.HandGear = view.figure._held_knife
	gear.player.seek(gear.release_time + 0.02, true)
	gear._process_modification()
	gear.player.seek(gear.impact_time + 0.01, true)
	gear._process_modification()
	view._process(0.10)
	assert_eq(view._embedded.size(), 1)
	assert_eq(view.motion.event.get("k", ""), "knife_fall")
	assert_true(view._units.g_cutter.node.visible)
	var actor: Node3D = view._units.g_cutter.node
	view._advance_play(1.0)
	assert_eq(view.fallen.entries.size(), 1)
	assert_eq(view._embedded.size(), 1)
	if view.fallen.entries.is_empty():
		return
	assert_same(view.fallen.entries[0].node, actor)
	assert_true(actor.visible)
	assert_false(view.fallen.entries[0].figure._anim.is_playing())
	var count: int = 0
	for node: Node in view._loose.get_children():
		if node is WorldView.GroundKnife:
			count += 1
	assert_eq(count, 0)
	assert_false(Combat.can_recover(0))
	WorldState.noah_x = 4
	assert_true(Combat.can_recover(0))
	World.submit("crecover:0")
	World.step()
	view.refresh()
	assert_eq(WorldState.items.knives, 4)
	assert_true(view._embedded.is_empty())
	assert_false(Combat.can_recover(0))
	assert_true(actor.visible)
	WorldState.combat = {}
	view.refresh()
	assert_eq(view.fallen.entries.size(), 1)
	assert_true(actor.visible)


func test_fatal_throw_from_behind_keeps_forward_pose_after_recovery_and_reload() -> void:
	var view: WorldView = _fight("g_cutter", 5)
	var unit: Dictionary = WorldState.combat.units.g_cutter
	unit.dir = 4
	unit.armor = "none"
	unit.wounds_max = 1
	CombatStrikes.throw(WorldState.combat, "g_cutter", "body", "hit", "knife")
	var body: Dictionary = WorldState.fallen[0]
	assert_eq(body.impact_side, 4)
	assert_eq(body.impact, "knife")
	view.motion.begin(view, {"k":"knife_fall", "who":"g_cutter", "target":"g_cutter"})
	var fighter: PersonFigure = view._units.g_cutter.figure
	assert_eq(fighter.current_anim(), NoahFigure.ANIM_DEATH_FORWARD)
	view.motion.stop()
	Combat.recover_knives(0)
	assert_true(body.knives.is_empty())
	WorldState.restore(JSON.parse_string(JSON.stringify(WorldState.snapshot())))
	var restored: WorldView = WorldView.new()
	add_child_autofree(restored)
	var entry: Dictionary = restored.fallen.entries[0]
	assert_eq(entry.figure.current_anim(), NoahFigure.ANIM_DEATH_FORWARD)
	assert_false(entry.figure._anim.is_playing())
	assert_gt(entry.body.position.z, 0.0)


func test_heavy_strike_and_arrow_select_distinct_falls_and_finish_before_freeze() -> void:
	for ranged: bool in [true, false]:
		var info: Dictionary = original.duplicate(true)
		info.attacker = Combat.NOAH
		for unit: Dictionary in info.units:
			if unit.id == "g_archer":
				unit.cell = [4, 36]
				unit.ai = "ranged" if ranged else "melee"
				unit.weapon = "light" if ranged else "heavy"
			else:
				unit.cell = [5, 36]
				unit.dir = 4
				unit.wounds_max = 1
				unit.armor = "none"
		Combat.combats[ID] = info
		Combat.start(ID)
		var view: WorldView = WorldView.new()
		add_child_autofree(view)
		var c: Dictionary = WorldState.combat
		Combat._show_begin(c)
		CombatStrikes.strike(c, "g_archer", "g_cutter")
		Combat.showing = false
		view.refresh()
		view._advance_play(0.01)
		view._advance_play(view.motion.contact)
		var expected: StringName = PersonFigure.FallPose.ARROW if ranged else PersonFigure.FallPose.HEAVY
		assert_eq(view._units.g_cutter.figure.current_anim(), expected)
		assert_true(view.fallen.entries.is_empty())
		view._advance_play(2.0)
		assert_eq(view.fallen.entries[0].figure.current_anim(), expected)
		assert_false(view.fallen.entries[0].figure._anim.is_playing())
		WorldState.combat = {}
		WorldState.fallen.clear()


func test_reloaded_arm_and_leg_knives_follow_the_right_bones_without_new_throw() -> void:
	var view: WorldView = _fight("g_cutter", 3)
	var c: Dictionary = WorldState.combat
	for part: String in ["arm", "leg"]:
		CombatStrikes.throw(c, "g_cutter", part, "hit", "knife")
	WorldState.combat = CombatSchema.combat(JSON.parse_string(JSON.stringify(c)))
	var restored: WorldView = WorldView.new()
	add_child_autofree(restored)
	restored.refresh()
	assert_false(restored.throwing())
	assert_eq(restored._embedded.size(), 2)
	if restored._embedded.size() == 2:
		assert_eq((restored._embedded[0].socket as BoneAttachment3D).bone_name, "LeftUpperArm")
		assert_eq((restored._embedded[1].socket as BoneAttachment3D).bone_name, "LeftLowerLeg")
	assert_true(view._embedded.is_empty())


func test_separate_wounds_grow_from_their_bones_and_keep_detached_drops_in_place() -> void:
	var view: WorldView = _fight("g_cutter", 3)
	var c: Dictionary = WorldState.combat
	for part: String in ["leg", "body"]:
		CombatStrikes.throw(c, "g_cutter", part, "hit", "knife")
	var restored: WorldView = WorldView.new()
	add_child_autofree(restored)
	assert_eq(restored._embedded.size(), 2)
	if restored._embedded.size() != 2:
		return
	var leg: WorldView.EmbeddedKnife = restored._embedded[0]
	var chest: WorldView.EmbeddedKnife = restored._embedded[1]
	assert_lt(leg.wound.global_position.y, chest.wound.global_position.y - 0.2)
	for pin: WorldView.EmbeddedKnife in restored._embedded:
		assert_lt(pin.wound.global_position.distance_to(pin.blade.to_global(Vector3.UP * 0.238)), 0.06)
		pin.wound.advance(0.05)
		assert_true(pin.wound._spots.is_empty())
		pin.wound.advance(0.08)
		assert_eq(pin.wound._drops.size(), 1)
	var source: Vector3 = leg.wound.global_position
	restored._units.g_cutter.node.position.x += 1.0
	for pin: WorldView.EmbeddedKnife in restored._embedded:
		for i: int in 34:
			pin.wound.advance(0.016)
		assert_false(pin.wound._spots.is_empty())
		var radius: float = pin.wound._radii[0]
		assert_gt(radius, 0.0)
		assert_lte(radius, pin.wound._spots[0].w)
	assert_almost_eq(leg.wound._spots[0].x, source.x, 0.001)
	assert_almost_eq(leg.wound.global_position.x, source.x + 1.0, 0.001)
	assert_true(view._embedded.is_empty())


func test_fallen_wound_stops_and_blood_depends_on_weapon() -> void:
	var actor: Node3D = Node3D.new()
	add_child_autofree(actor)
	actor.set_meta("fallen", true)
	var sizes: Dictionary = {}
	for weapon: String in ["hunter", "thrower", "hammer", "blunt", "sword", "axe", "heavy_axe", "bow"]:
		var trail: WorldView.EmbeddedKnife.Trail = WorldView.EmbeddedKnife.Trail.new()
		trail.bind(actor, actor, Vector3.UP, weapon)
		for i: int in 240:
			trail.advance(1.0 / 60.0)
		assert_true(trail._drops.is_empty())
		assert_eq(trail._radii.size(), 1)
		sizes[weapon] = trail._radii[0]
		var count: int = trail._serial
		trail.advance(3.0)
		assert_eq(trail._serial, count)
	assert_gt(sizes.hammer, 0.0)
	assert_eq(sizes.hammer, sizes.blunt)
	assert_lt(sizes.hammer, sizes.hunter)
	assert_eq(sizes.hunter, sizes.thrower)
	assert_lt(sizes.thrower, 0.10)
	assert_lt(sizes.thrower, sizes.bow)
	assert_lt(sizes.bow, sizes.sword)
	assert_eq(sizes.sword, sizes.axe)
	assert_eq(sizes.axe, sizes.heavy_axe)


func test_battle_ready_keeps_stance_after_last_knife_until_combat_ends() -> void:
	var view: WorldView = _fight("g_archer", 2)
	view._process(0.016)
	var actor: AnimationPlayer = view.figure._noah_anim
	assert_eq(actor.current_animation, "fight/" + WorldView.Motion.GUARD)
	assert_eq(actor.speed_scale, 1.0)
	var archer: PersonFigure = view._units.g_archer.figure
	assert_eq(archer._anim.current_animation, "fight/" + WorldView.Motion.BOW_GUARD)
	WorldState.items["knives"] = 0
	view.figure.animate(0.016)
	assert_eq(actor.current_animation, "fight/" + WorldView.Motion.GUARD)
	assert_false(view.figure._held_knife.visible)
	WorldState.items["knives"] = 1
	view.figure.animate(0.016)
	WorldState.combat = {}
	view.figure.animate(0.016)
	assert_eq(actor.current_animation, String(NoahFigure.ANIM_IDLE))


func test_blade_reaches_chest_at_contact_and_fighter_recovers() -> void:
	var view: WorldView = _fight("g_cutter", 5)
	var gear: NoahFigure.HandGear = view.figure._held_knife
	var enemy: PersonFigure = view._units.g_cutter.figure
	var locator: NoahLocator = view.get_node("NoahLocator")
	var state: String = WorldState.fingerprint()
	for result: String in ["blood", "armor"]:
		WorldView.Motion.ready(enemy._anim)
		for frame: int in 24:
			enemy._anim.advance(1.0 / 60.0)
		view.motion.begin(view, {"k":"hit", "who":"noah", "target":"g_cutter", "fx":result})
		assert_eq(view.motion.clip, WorldView.Motion.STAB if result == "blood" else WorldView.Motion.CUT)
		assert_eq(gear.player.speed_scale, 1.0)
		view.motion.elapsed = view.motion.contact
		view.motion.place()
		locator._process(0.016)
		assert_eq(locator.xray.get_shader_parameter("strength"), 0.0)
		if result == "blood":
			gear.player.advance(view.motion.contact)
		else:
			for frame: int in roundi(view.motion.contact * 60.0):
				gear.player.advance(1.0 / 60.0)
		gear._process_modification()
		var tip: Vector3 = gear.main.to_global(Vector3.UP * 0.238)
		var chest: Vector3 = WorldView.Motion.anchor(view, "g_cutter")
		assert_lt(tip.distance_to(chest), 0.15, "%s %s -> %s" % [result, tip, chest])
		assert_eq(gear.grip, 1.0)
		view.motion.stop()
		locator._process(0.016)
		assert_eq(locator.xray.get_shader_parameter("strength"), 1.0)
		gear.player.advance(1.0)
		view.figure.animate(0.016)
		assert_eq(gear.player.current_animation, "fight/" + WorldView.Motion.GUARD)
	assert_eq(state, WorldState.fingerprint())


func test_each_throw_keeps_both_feet_planted_from_guard_through_recovery() -> void:
	var view: WorldView = _fight("g_cutter", 3)
	var fig: NoahFigure = view.figure
	var player: AnimationPlayer = fig._noah_anim
	var sk: Skeleton3D = fig._noah_skeleton
	fig.animate(0.0)
	for key: String in ["noah_throw_close", "noah_throw", "noah_throw_precise"]:
		for i: int in 47:
			player.advance(1.0 / 60.0)
		assert_eq(player.current_animation, "fight/" + WorldView.Motion.GUARD)
		var planted: Dictionary[int, Transform3D] = {}
		for joint: String in ["LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
			var id: int = sk.find_bone(joint)
			planted[id] = sk.get_bone_global_pose(id)
		fig.throw_knife(2.0 if key.ends_with("close") else 4.0, "precise" if key.ends_with("precise") else "body", true)
		assert_eq(player.current_animation, key)
		var drift: float = 0.0
		var twist: float = 0.0
		var frames: int = ceili(player.current_animation_length * 60.0) + 18
		for i: int in frames:
			for id: int in planted:
				var foot: Transform3D = sk.get_bone_global_pose(id)
				drift = maxf(drift, foot.origin.distance_to(planted[id].origin))
				twist = maxf(twist, foot.basis.get_rotation_quaternion().angle_to(planted[id].basis.get_rotation_quaternion()))
			player.advance(1.0 / 60.0)
			fig.animate(1.0 / 60.0)
		assert_eq(player.current_animation, "fight/" + WorldView.Motion.GUARD)
		assert_lt(drift, 0.012, key)
		assert_lt(rad_to_deg(twist), 5.0, key)


func test_throw_turns_during_windup_and_faces_target_at_release() -> void:
	var view: WorldView = _fight("g_cutter", 3)
	view.face_angle(PI * 0.5)
	view._knife_event = {"target":"g_cutter", "cell":Vector2i(3, 36), "part":"body", "hit":true}
	view._begin_throw()
	var knife: NoahFigure.HandGear = view.figure._held_knife
	view._update_noah(0.0)
	assert_almost_eq(view.body_angle(), PI * 0.5, 0.001)
	knife.player.seek(knife.release_time * 0.4, true)
	view._update_noah(0.016)
	assert_between(view.body_angle(), PI * 0.55, PI * 0.95)
	knife.player.seek(knife.release_time, true)
	view._update_noah(0.016)
	assert_almost_eq(absf(view.body_angle()), PI, 0.001)


func test_flying_knife_meets_the_displayed_fighter_including_armor() -> void:
	var view: WorldView = _fight("g_cutter", 3)
	var gear: NoahFigure.HandGear = view.figure._held_knife
	for part: String in ["leg", "body", "precise"]:
		view._knife_event = {"target":"g_cutter", "cell":Vector2i(3, 36), "part":part, "hit":part != "body"}
		view._begin_throw()
		gear.player.seek(gear.impact_time - 0.001, true)
		view._update_noah(0.016)
		gear._process_modification()
		var tip: Vector3 = gear.main.to_global(Vector3.UP * 0.238)
		assert_lt(tip.distance_to(WorldView.Motion.anchor(view, "g_cutter", part == "leg")), 0.02, part)
		view._finish_throw()


func test_precise_miss_moves_before_impact_and_does_not_restart() -> void:
	var view: WorldView = _fight("g_cutter", 3)
	var fig: PersonFigure = view._units.g_cutter.figure
	var mixer: AnimationPlayer = fig._anim
	view._knife_event = {"target":"g_cutter", "cell":Vector2i(3, 36), "part":"precise", "hit":false}
	view._begin_throw()
	var knife: NoahFigure.HandGear = view.figure._held_knife
	knife.player.seek(knife.impact_time - 0.30, true)
	view._process(0.01)
	assert_false(WorldView.Motion.acting(mixer))
	knife.player.seek(knife.impact_time - 0.20, true)
	view._process(0.01)
	assert_true(mixer.current_animation.get_file() in [WorldView.Motion.EVADE_LEFT, WorldView.Motion.EVADE_RIGHT])
	mixer.advance(0.2)
	var t: float = mixer.current_animation_position
	WorldView.Motion.react(view, "g_cutter", view.noah, "miss")
	assert_eq(mixer.current_animation_position, t)
	for key: String in [WorldView.Motion.EVADE_LEFT, WorldView.Motion.EVADE_RIGHT]:
		var anim: Animation = WorldView.Motion.library().get_animation(key)
		var hips: int = anim.find_track("%GeneralSkeleton:Hips", Animation.TYPE_POSITION_3D)
		var peak: float = anim.position_track_interpolate(hips, anim.length * 0.36).x
		assert_gt(absf(peak), 0.25)
		assert_lt(absf(peak), 0.50)
		assert_almost_eq(anim.position_track_interpolate(hips, anim.length).x, 0.0, 0.001)
