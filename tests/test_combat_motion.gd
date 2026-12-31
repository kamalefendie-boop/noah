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


func test_throw_last_frame_never_passes_through_low_guard() -> void:
	var view := WorldView.new()
	add_child_autofree(view)
	view.set_process(false)
	WorldState.combat = {"noah": true}
	var fig := view.figure
	var rig := fig._noah_skeleton
	var hand := rig.find_bone("RightHand")
	var mixer := fig._noah_anim
	var knife := fig._held_knife
	for key: StringName in NoahFigure.HandGear.THROWS:
		WorldView.Motion.ready(mixer)
		mixer.advance(.6)
		assert_true(fig.throw_knife(1.4 if key == &"noah_throw_close" else 3.,
				"precise" if key == &"noah_throw_precise" else "body", true))
		assert_eq(mixer.current_animation, String(key))
		mixer.advance(knife.release_time + .01)
		knife._process_modification()
		assert_true(fig.released_knife())
		mixer.advance(knife.impact_time - knife.release_time)
		knife._process_modification()
		assert_false(knife.main.visible)
		mixer.advance(mixer.current_animation_length)
		assert_false(mixer.is_playing())
		var end := rig.get_bone_global_pose(hand)
		knife._process_modification()
		assert_lt(end.origin.distance_to(rig.get_bone_global_pose(hand).origin), .005, key)
		fig.animate(1. / 60.)
		assert_eq(mixer.current_animation, "fight/" + WorldView.Motion.GUARD)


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


## Готов, но бросок его ранит: брони нет, рана не последняя.
func _soft(uid: String) -> void:
	WorldState.combat.units[uid].armor = "none"
	WorldState.combat.units[uid].wounds_max = 3


func test_draw_grip_marker_and_guard_by_weapon() -> void:
	var expected := {"knight":"sword","horst":"sword","goblin_chief":"sword","sivy":"over",
			"beggar":"under","archer":"bow","goblin_archer":"bow"}
	for role: String in PersonFigure.ITEMS:
		var actor := Node3D.new()
		add_child(actor)
		var fig := PersonFigure.new()
		assert_true(fig.build_model(actor,role,0,true),role)
		fig.show_gear(false)
		var mixer := fig._anim
		var gear := fig.equipment
		assert_eq(fig.draw_weapon(),expected.has(role),role)
		if expected.has(role):
			var key: String = "draw/" + expected[role]
			assert_eq(mixer.current_animation,key)
			var clip := mixer.get_animation(key)
			var grip := clip.get_marker_time(&"grip")
			assert_between(grip, .1, clip.length - .1, role)
			assert_almost_eq(mixer.get_playing_speed(),1.,.001)
			assert_false(fig.draw_weapon(),role)
			for offset: float in [-.001,.001]:
				fig.show_gear(true)
				mixer.seek(grip+offset,true)
				gear._process_modification()
				assert_eq(gear.main.visible,offset>0.,role)
				for cord: Node3D in gear.strings:
					assert_eq(cord.visible,offset>0.,role)
				fig.animate(.016,false,true)
				assert_eq(mixer.current_animation,key)
			if expected[role] == "sword":
				assert_not_null(gear._blade)
				assert_true(gear._drawing_blade)
				assert_true(gear._blade.get_active_material(0) is ShaderMaterial)
				mixer.seek(grip+.32,true)
				gear._process_modification()
				assert_false(gear._drawing_blade)
				assert_true(gear._blade.get_active_material(0) is StandardMaterial3D)
			mixer.advance(clip.length)
			fig.animate(.016,false,true)
			assert_false(fig.drawing())
			assert_true(mixer.current_animation.get_file() in WorldView.Motion.GUARDS,role)
			assert_true(fig.draw_weapon())
			fig.show_gear(false)
			assert_false(fig.drawing())
			assert_false(gear._drawing_blade)
		assert_false(gear.visible)
		actor.free()


func test_draw_handover_keeps_foot_and_weapon_contacts() -> void:
	for role: String in ["horst","knight","goblin_chief","archer","goblin_archer","beggar","sivy"]:
		var actor := Node3D.new()
		add_child(actor)
		actor.rotation.y = PI*.25
		var fig := PersonFigure.new()
		assert_true(fig.build_model(actor,role),role)
		var mixer := fig._anim
		var sk := fig.skeleton
		var gear := fig.equipment
		var dt := 1./60.
		fig.show_gear(false)
		mixer.advance(.63)
		assert_true(fig.draw_weapon())
		var feet := sk.get_node("Footwork") as WorldView.Motion.Footwork
		var finish := ceili(mixer.current_animation_length/dt)
		var last: Array[Vector3] = []
		var slip := 0.
		var jump := 0.
		var crosses := 0
		var margin := INF
		for i: int in finish + 46:
			fig.animate(dt,false,true)
			mixer.advance(dt)
			if feet.active:
				feet._process_modification()
			gear._process_modification()
			var points: Array[Vector3] = []
			for bone: String in ["LeftFoot","RightFoot","LeftToes","RightToes","LeftHand","RightHand"]:
				points.append(sk.get_bone_global_pose(sk.find_bone(bone)).origin)
			if i > finish-3:
				for j: int in 4:
					slip = maxf(slip,points[j].distance_to(last[j]))
				for j: int in [4,5]:
					jump = maxf(jump,points[j].distance_to(last[j]))
			last = points
			if gear.main.visible and not gear.is_bow():
				var reach: float = {"sword":.86,"falchion":.67,"heavy_axe":.66,"axe":.44}[gear.weapon]
				if gear._drawing_blade:
					reach = gear._blade_extent
				var a := gear.main.transform * (Vector3.DOWN * (.29 if gear.weapon == "heavy_axe" else .15))
				var b := gear.main.transform * (Vector3.UP * reach)
				var head := WorldView.Motion.Gear.Pose.point(sk,"Head")
				var waist := WorldView.Motion.Gear.Pose.point(sk,"Hips")
				var chest := WorldView.Motion.Gear.Pose.point(sk,"UpperChest")
				var near := Geometry3D.get_closest_points_between_segments(a,b,waist,chest)
				margin = minf(margin,near[0].distance_to(near[1])-.14)
				margin = minf(margin,head.distance_to(Geometry3D.get_closest_point_to_segment(head,a,b))-.16)
			if gear.offhand != null and gear.main.visible:
				var sword := gear.offhand.transform.affine_inverse() * gear.main.transform
				var extent := .826
				if gear._drawing_blade:
					extent = lerpf(.135,.86,smoothstep(.5,.8,mixer.current_animation_position))
				var plate := AABB(Vector3(-.36,-.50,-.02),Vector3(.71,.87,.20)).grow(.02)
				if plate.intersects_segment(sword*(Vector3.DOWN*.14),sword*(Vector3.UP*extent)) != null:
					crosses += 1
		if not gear.is_bow():
			assert_gt(margin,0.,role+" — зазор до корпуса и головы")
		assert_lt(slip,.005,role+" — стопы после доставания")
		assert_lt(jump,.12,role+" — скачок кисти при возврате к стойке")
		assert_eq(crosses,0,role+" — выход клинка за щит")
		var guard := mixer.get_animation(mixer.current_animation)
		if role == "sivy":
			assert_eq(guard.get_meta("source"),"great_idle")
		if role == "knight":
			assert_eq(guard.get_meta("source"),WorldView.Motion.SWORD_GUARD)
		if gear.is_bow():
			assert_eq(guard.get_meta("source"),WorldView.Motion.BOW + ("idle_01" if role == "archer" else "idle_02_looking"))
			_check_relaxed_bow(gear,role)
		actor.free()


func _check_relaxed_bow(gear: WorldView.Motion.Gear, role: String) -> void:
	assert_false(gear.arrow.visible,role+" — без стрелы между ходами")
	var top := gear.strings[0].transform.basis.y.normalized()
	var bottom := gear.strings[1].transform.basis.y.normalized()
	assert_lt(top.dot(bottom),-.9999,role+" — прямая тетива")


func test_draw_once_before_first_enemy_action() -> void:
	var view := WorldView.new()
	add_child_autofree(view)
	view.contact_shown.connect(func(who: String, target: String, kind: String, at: Vector3) -> void:
		hits.append({"who": who, "target": target, "kind": kind, "at": at}))
	var info := original.duplicate(true)
	info.attacker = Combat.NOAH
	info.units = info.units.filter(func(u: Dictionary) -> bool: return u.id == "g_archer")
	info.units[0].cell = [3,36]
	info.units[0].dir = 0
	Combat.combats[ID] = info
	Combat.start(ID)
	Combat._show_begin(WorldState.combat)
	CombatStrikes.strike(WorldState.combat,"g_archer",Combat.NOAH)
	Combat.showing = false
	view.refresh()
	var fig: PersonFigure = view._units.g_archer.figure
	assert_true(fig.drawing())
	view._advance_play(.1)
	assert_true(view.motion.event.is_empty())
	assert_true(view.is_playing())
	fig._anim.advance(.35)
	view.refresh()
	assert_gt(fig._anim.current_animation_position,.3)
	fig._anim.advance(1.)
	view._advance_play(.1)
	assert_eq(view.motion.clip,WorldView.Motion.SHOT)
	view._advance_play(3.)
	view.refresh()
	assert_false(fig.drawing())
	assert_eq(hits.size(),1)


func test_cutter_moves_then_hits_chest_once_without_changing_world() -> void:
	var view: WorldView = _fight("g_cutter", 3)
	var c: Dictionary = WorldState.combat
	Combat._show_begin(c)
	Combat.walk(c, "g_cutter", Combat.unit_path(c, "g_cutter", CombatGrid.noah() + Vector2i.LEFT), 5)
	CombatStrikes.land(c, "g_cutter", Combat.NOAH)
	Combat.showing = false
	var state: String = WorldState.fingerprint()
	view.refresh()
	view._advance_play(0.08)
	var node: Node3D = view._units["g_cutter"].node
	assert_gt(node.position.x, 3.25)
	assert_lt(node.position.x, 4.5)
	for i: int in range(120):  # подходит к Ною обычным шагом
		if view.motion.clip == WorldView.Motion.STAB:
			break
		view._advance_play(1.0 / 60.0)
	assert_eq(view.motion.clip, WorldView.Motion.STAB)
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
	WorldState.combat.units.g_cutter.x = CombatGrid.noah().x - 1
	view.refresh()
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

func test_finished_fall_stays_down_while_attacker_recovers() -> void:
	var view: WorldView = _fight("g_cutter", 5)
	var victim: PersonFigure = view._units.g_cutter.figure
	var player: AnimationPlayer = victim._anim
	for side: int in [0, 2, 4]:
		var record := {"x":5, "y":36, "impact_side":side, "impact":"knife"}
		var duration := victim.begin_fall(record)
		var clip := victim.fall.clip_name
		player.advance(duration + .02)
		assert_false(player.is_playing())
		for i: int in 35:
			victim.animate(1./60., false, true)
			player.advance(1./60.)
		assert_eq(player.assigned_animation, String(clip))
		assert_false(player.is_playing())
		victim.freeze_fall(record)
		victim.animate(.1, true)
		assert_eq(player.assigned_animation, String(clip))
		# При сбросе сцены живая фигура снова может двигаться.
		victim.animate(.1, false)
		assert_eq(player.current_animation, String(NoahFigure.ANIM_IDLE))


func test_reactions_and_fallbacks_do_not_shift_fighters_or_change_stock() -> void:
	var lib: AnimationLibrary = WorldView.Motion.library()
	assert_eq(lib.get_animation_list().size(), 26)
	for key: StringName in lib.get_animation_list():
		var clip: Animation = lib.get_animation(key)
		if key in [WorldView.Motion.SPEAR, WorldView.Motion.POLE_GUARD]:
			assert_true(WorldView.Motion.POLEARMS.has_animation(key))
			assert_eq(clip.get_track_count(), 21)
			for hand: String in ["rear", "front"]:
				var points: PackedVector3Array = clip.get_meta(hand)
				assert_eq(points.size(), clip.track_get_key_count(0))
			if key == WorldView.Motion.SPEAR:
				assert_almost_eq(clip.get_marker_time(&"contact"), clip.length * WorldView.Motion.CONTACT[key], .001)
		elif key == WorldView.Motion.CHOP:
			assert_eq(clip.get_meta("source"), WorldView.Motion.DOWNWARD)
			assert_true(clip.has_marker(&"contact"))
			assert_almost_eq(clip.get_marker_time(&"contact"), clip.length * WorldView.Motion.CONTACT[key], .001)
			assert_eq(clip.length, WorldView.Motion.STOCK.get_animation(WorldView.Motion.DOWNWARD).length)
		elif WorldView.Motion.HEAVY.has_animation(key):
			assert_true(clip.get_meta("source").begins_with("Boss_"))
			assert_false(clip.has_marker(&"contact"))
		elif key in [WorldView.Motion.STABBING, WorldView.Motion.STAB, WorldView.Motion.CUT]:
			assert_true(clip.has_marker(&"contact"))
		else:
			assert_false(is_same(clip, WorldView.Motion.STOCK.get_animation(key)))
		var guard: bool = key in [WorldView.Motion.GUARD, WorldView.Motion.BOW_GUARD,
				WorldView.Motion.SWORD_GUARD, WorldView.Motion.POLE_GUARD, WorldView.Motion.HEAVY_GUARD]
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
	_soft("g_archer")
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
	_soft("g_cutter")
	World.submit("cthrow:g_cutter,body,auto")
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
	World.submit("cthrow:g_cutter,precise,hit")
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
	unit.open = "pushed"  # готового бросок не добивает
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
	# Дорожка боя освобождается после приземления. Передача той же
	# модели в FallenView не должна перематывать оставшееся оседание.
	var victim: PersonFigure = view._units.g_cutter.figure
	var remaining: float = view.motion.duration - view.motion.elapsed
	victim._anim.advance(remaining)
	var before: float = victim._anim.current_animation_position
	assert_true(victim._anim.is_playing())
	view._advance_play(remaining + .01)
	assert_false(view.is_playing())
	assert_true(victim._anim.is_playing())
	assert_almost_eq(victim._anim.current_animation_position, before, .001)
	# Проверяем оба края последнего кадра с учётом выбранного клипа.
	var tail: float = PersonFigure.FallPose.SECONDS[victim.fall.clip_name] - remaining
	var frame: float = 1.0 / 60.0
	assert_gt(tail, frame)
	victim._anim.advance(tail - frame)
	assert_true(victim._anim.is_playing())
	victim._anim.advance(2.0 * frame)
	assert_eq(view.fallen.entries.size(), 1)
	assert_eq(view._embedded.size(), 1)
	if view.fallen.entries.is_empty():
		return
	assert_same(view.fallen.entries[0].node, actor)
	assert_false(view._units.has("g_cutter"))
	assert_true(actor.visible)
	assert_false(view.fallen.entries[0].figure._anim.is_playing())
	var count: int = 0
	for node: Node in view._loose.get_children():
		if node is WorldView.GroundKnife:
			count += 1
	assert_eq(count, 0)
	assert_false(Combat.can_recover(0))
	WorldState.noah_x = 4
	WorldState.combat["acted"] = false  # следующий ход: бросок был действием, забрать нож — тоже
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
	var body: Dictionary = FallenState.of().bodies[0]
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
		if view.motion.event.k == "face":
			assert_true(hits.is_empty())
			assert_eq(view.motion.contact, -1.)
			view._advance_play(view.motion.duration - view.motion.elapsed)
		view._advance_play(view.motion.contact)
		var expected: StringName = PersonFigure.FallPose.ARROW if ranged else PersonFigure.FallPose.HEAVY
		assert_eq(view._units.g_cutter.figure.current_anim(), expected)
		assert_true(view.fallen.entries.is_empty())
		view._advance_play(2.0)
		assert_eq(view.fallen.entries[0].figure.current_anim(), expected)
		assert_false(view.fallen.entries[0].figure._anim.is_playing())
		WorldState.combat = {}
		FallenState.of().bodies.clear()


func test_reloaded_arm_and_leg_knives_follow_the_right_bones_without_new_throw() -> void:
	var view: WorldView = _fight("g_cutter", 3)
	var c: Dictionary = WorldState.combat
	c.units.g_cutter.embedded_knives = [{"part": "arm", "side": 0}, {"part": "leg", "side": 0}]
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
	c.units.g_cutter.embedded_knives = [{"part": "leg", "side": 0}, {"part": "body", "side": 0}]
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


func test_blade_reaches_body_at_contact_and_fighter_recovers() -> void:
	var view: WorldView = _fight("g_cutter", 5)
	var gear: NoahFigure.HandGear = view.figure._held_knife
	var enemy: PersonFigure = view._units.g_cutter.figure
	var locator: NoahLocator = view.get_node("NoahLocator")
	var state: String = WorldState.fingerprint()
	# Соседняя клетка боевой сетки.
	view._units.g_cutter.node.position = view.noah.position + Vector3(-.5, 0, 0)
	for result: String in ["blood", "armor"]:
		WorldView.Motion.ready(enemy._anim)
		for frame: int in 24:
			enemy._anim.advance(1.0 / 60.0)
		view.motion.begin(view, {"k":"hit", "who":"noah", "target":"g_cutter", "fx":result})
		assert_eq(view.motion.clip, WorldView.Motion.STABBING if result == "blood" else WorldView.Motion.CUT)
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
		assert_lt(_gap(gear.main, Vector3.UP * 0.238, view._units.g_cutter.node), 0.3, result)
		assert_eq(gear.grip, 1.0)
		view.motion.stop()
		locator._process(0.016)
		assert_eq(locator.xray.get_shader_parameter("strength"), 1.0)
		gear.player.advance(view.motion.duration)
		view.figure.animate(0.016)
		assert_eq(gear.player.current_animation, "fight/" + WorldView.Motion.GUARD)
	assert_eq(state, WorldState.fingerprint())


func test_knife_keeps_its_glint_without_hatching_over_the_hero() -> void:
	var view: WorldView = _fight("g_cutter", 5)
	var blade: NoahFigure.HandGear = view.figure._held_knife
	var loadout := preload("res://russet/loadout.gd")
	loadout.score(blade.main, 2, 0)
	loadout.score(blade.main, 2, 0)
	assert_true(blade._steel.shader.code.contains("stencil_mode write, compare_always, 9;"))
	assert_same(blade._steel.next_pass, loadout.scars[20])
	assert_null(blade._steel.next_pass.next_pass)
	for mesh: MeshInstance3D in blade.main.find_children("*", "MeshInstance3D", true, false):
		assert_same(mesh.material_overlay, blade._steel)


func test_all_six_knife_clips_recover_before_the_crossfade() -> void:
	var view := _fight("g_cutter", 5)
	var mixer := view.figure._noah_anim
	WorldView.Motion.ready(mixer)
	var guard := mixer.get_animation(mixer.current_animation)
	var clips: Array[StringName] = [&"fight/stabbing", &"fight/knife_cut", &"fight/knife_thrust"]
	clips.append_array(NoahFigure.HandGear.THROWS.keys())
	for key: StringName in clips:
		var throwing := NoahFigure.HandGear.THROWS.has(key)
		var original_clip: Animation = NoahFigure.HandGear.THROWS[key] if throwing else WorldView.Motion.library().get_animation(String(key).get_file())
		var clip := mixer.get_animation(key)
		var marker := &"release" if throwing else &"contact"
		assert_true(clip.has_marker(marker), key)
		var hit := clip.get_marker_time(marker)
		assert_eq(hit, original_clip.get_marker_time(marker), key)
		assert_eq(clip.length, original_clip.length, key)
		for bone: String in ["Hips", "Chest", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"]:
			if throwing and bone == "Hips":
				continue  # У бросков уже есть своя опора в _throw_from_guard.
			var path := NodePath("%GeneralSkeleton:" + bone)
			var i := clip.find_track(path, Animation.TYPE_ROTATION_3D)
			var j := guard.find_track(path, Animation.TYPE_ROTATION_3D)
			var k := original_clip.find_track(path, Animation.TYPE_ROTATION_3D)
			assert_true(mini(i, mini(j, k)) >= 0, key + "/" + bone)
			if mini(i, mini(j, k)) < 0:
				continue
			var at_hit := clip.rotation_track_interpolate(i, hit).normalized()
			var action := original_clip.rotation_track_interpolate(k, hit).normalized()
			assert_lt(rad_to_deg(at_hit.angle_to(action)), 1., key + "/" + bone)
			var end := clip.rotation_track_interpolate(i, clip.length - .02).normalized()
			var idle := guard.rotation_track_interpolate(j, 0.).normalized()
			assert_lt(rad_to_deg(end.angle_to(idle)), 1., key + "/" + bone)


func test_noah_recovers_from_damage_into_knife_idle() -> void:
	var view := _fight("g_cutter", 5)
	var mixer := view.figure._noah_anim
	WorldView.Motion.ready(mixer)
	var guard := mixer.get_animation(mixer.current_animation)
	assert_eq(guard.get_meta(&"source", ""), "knife_idle")
	for key: String in [WorldView.Motion.GUT, WorldView.Motion.FRONT, WorldView.Motion.LEFT,
			WorldView.Motion.RIGHT, WorldView.Motion.BLOCK]:
		var clip := mixer.get_animation("fight/" + key)
		var source := WorldView.Motion.library().get_animation(key)
		assert_eq(clip.length, source.length, key)
		assert_false(is_same(clip, source), key)
		for bone: String in ["Hips", "Chest", "LeftUpperArm", "LeftLowerArm", "LeftHand",
				"RightUpperArm", "RightLowerArm", "RightHand"]:
			var path := NodePath("%GeneralSkeleton:" + bone)
			var track := clip.find_track(path, Animation.TYPE_ROTATION_3D)
			var idle := guard.find_track(path, Animation.TYPE_ROTATION_3D)
			assert_true(track >= 0 and idle >= 0, key + "/" + bone)
			if track < 0 or idle < 0:
				continue
			var end := clip.rotation_track_interpolate(track, clip.length)
			var start := guard.rotation_track_interpolate(idle, 0.)
			assert_lt(rad_to_deg(end.normalized().angle_to(start.normalized())), 1., key + "/" + bone)
			if bone == "Chest":
				var t := source.length * .30
				var hit := source.rotation_track_interpolate(track, t).normalized()
				assert_lt(rad_to_deg(clip.rotation_track_interpolate(track, t).normalized().angle_to(hit)), .1, key)


func test_noah_does_not_snap_between_guard_and_hit_reaction() -> void:
	var view: WorldView = _fight("g_cutter", 5)
	var gear: NoahFigure.HandGear = view.figure._held_knife
	var sk: Skeleton3D = view.figure._noah_skeleton
	var wrist: int = sk.find_bone("RightHand")
	gear.hold_knife(true)
	WorldView.Motion.ready(gear.player)
	for i: int in 30:
		gear.player.advance(1.0 / 60.0)
	gear._process_modification()
	var prev: Transform3D = sk.get_bone_global_pose(wrist)
	WorldView.Motion.play({"node":view.noah, "figure":view.figure}, WorldView.Motion.GUT, 0.84)
	var distance: float = 0.0
	var angle: float = 0.0
	for frame: int in 66:
		if not gear.player.is_playing():
			WorldView.Motion.ready(gear.player)
		gear.player.advance(1.0 / 60.0)
		gear._process_modification()
		var current: Transform3D = sk.get_bone_global_pose(wrist)
		if frame < 3 or frame > 42:
			distance = maxf(distance, current.origin.distance_to(prev.origin))
			angle = maxf(angle, current.basis.get_rotation_quaternion().angle_to(prev.basis.get_rotation_quaternion()))
		prev = current
	assert_lt(distance, 0.055)
	assert_lt(rad_to_deg(angle), 24.0)


func test_cast_hands_keep_their_grip_through_attack_and_reaction() -> void:
	for role: String in ["knight", "spearman", "archer", "goblin_archer", "goblin", "yon", "shchuka", "horst", "sivy", "beggar", "goblin_chief", "agnes_2"]:
		var actor := Node3D.new()
		add_child_autofree(actor)
		var fig := PersonFigure.new()
		assert_true(fig.build_model(actor, role))
		var sk: Skeleton3D = fig.skeleton
		var gear: WorldView.Motion.Gear = fig.equipment
		var mixer: AnimationPlayer = fig._anim
		var data := {"node":actor, "figure":fig}
		var level: Variant = null
		if role in ["goblin", "yon"]:
			for part: MeshInstance3D in fig.model.find_children("*", "MeshInstance3D", true, false):
				if part.skin != null:
					preload("res://polish/level.gd").install(fig.model, part.skin, role)
					break
			level = sk.get_node("LevelGaze")
			assert_not_null(level)
		var attack: String = WorldView.Motion.SLASH
		var duration := 0.81
		match role:
			"spearman":
				attack = WorldView.Motion.SPEAR
				duration = 0.96
			"archer", "goblin_archer":
				attack = WorldView.Motion.SHOT
				duration = 1.36
			"sivy":
				attack = WorldView.Motion.CHOP
				duration = 0.96
			"goblin", "yon", "shchuka":
				attack = WorldView.Motion.STAB
				duration = 0.8
			"agnes_2":
				attack = WorldView.Motion.PUNCH
				duration = 1.1
		for frame: int in 30:
			fig.animate(0.0, false, true)
			mixer.advance(1.0 / 60.0)
		if gear != null:
			gear._process_modification()
		var joints: Array[int] = [sk.find_bone("RightHand"), sk.find_bone("LeftHand")]
		var stance := mixer.current_animation
		if gear != null:
			assert_true(stance.get_file() in WorldView.Motion.GUARDS, role)
			assert_eq(mixer.get_animation(stance).loop_mode, Animation.LOOP_LINEAR)
		if role in ["knight","yon","shchuka","goblin","beggar","sivy"]:
			duration = mixer.get_animation("fight/" + attack).length
		var clips: Array[String] = [attack, WorldView.Motion.GUT]
		if role in ["knight","beggar","sivy","archer","goblin_archer"]:
			clips.insert(1, "alt_" + attack)
		elif role in ["yon","shchuka","goblin"]:
			clips.insert(1, WorldView.Motion.CUT)
		if attack == WorldView.Motion.SHOT:
			clips.append(WorldView.Motion.Stance.BOW_BLOCK)
		for clip: String in clips:
			var block: bool = clip == WorldView.Motion.Stance.BOW_BLOCK
			var seconds: float = duration if clip == attack else (0.60 if block else 0.84)
			if clip.begins_with("alt_") or clip == WorldView.Motion.CUT:
				seconds = mixer.get_animation("fight/" + clip).length
			var prev: Array[Transform3D] = []
			for id: int in joints:
				prev.append(sk.get_bone_global_pose(id))
			WorldView.Motion.play(data, clip, seconds)
			assert_eq(mixer.current_animation.get_file(), clip)
			var angle := 0.0
			var entry := 0.0
			var chin := -90.0
			var gaze := -90.0
			var bend := 0.0
			var head := sk.find_bone("Head")
			var support := sk.get_node("Footwork") as WorldView.Motion.Footwork
			for frame: int in ceili(seconds * 60) + 18:
				fig.animate(0.0, false, true)
				mixer.advance(1.0 / 60.0)
				if support.active:
					support._process_modification()
				if gear != null:
					gear._process_modification()
				var look := sk.get_bone_global_pose(head).basis * sk.get_bone_global_rest(head).basis.inverse()
				chin = maxf(chin, rad_to_deg(asin(clampf(look.z.normalized().y, -1.0, 1.0))))
				if level != null:
					level._process_modification_with_delta(1.0 / 60.0)
					var forward: Vector3 = sk.get_bone_global_pose(head).basis * level.bind * Vector3.BACK
					gaze = maxf(gaze, rad_to_deg(asin(clampf(forward.normalized().y, -1.0, 1.0))))
				if role == "spearman":
					for side: String in ["Right", "Left"]:
						var hand := sk.get_bone_global_pose(sk.find_bone(side + "Hand")).origin
						var elbow := sk.get_bone_global_pose(sk.find_bone(side + "LowerArm")).origin
						var finger := sk.get_bone_global_pose(sk.find_bone(side + "MiddleProximal")).origin
						bend = maxf(bend, rad_to_deg((hand - elbow).angle_to(finger - hand)))
				if role == "knight" and clip in [attack, "alt_" + attack]:
					# Коробка щита в его локальных осях, с запасом на толщину лезвия.
					var plate := AABB(Vector3(-.36, -.50, -.02), Vector3(.71, .87, .20)).grow(.02)
					var sword: Transform3D = gear.offhand.transform.affine_inverse() * gear.main.transform
					assert_null(plate.intersects_segment(sword * (Vector3.DOWN * .14), sword * (Vector3.UP * .826)),
							"Меч пересекает щит, %s, кадр %d" % [clip,frame])
				for i: int in 2:
					var pose: Transform3D = sk.get_bone_global_pose(joints[i])
					var turn: float = pose.basis.get_rotation_quaternion().angle_to(prev[i].basis.get_rotation_quaternion())
					angle = maxf(angle, rad_to_deg(turn))
					if frame < 2:
						entry = maxf(entry, pose.origin.distance_to(prev[i].origin))
					prev[i] = pose
			if role in ["goblin", "yon", "shchuka", "goblin_chief"]:
				assert_lt(chin, -6.0, role + " — подбородок " + clip)
			if level != null:
				assert_lt(gaze, 3.1, role + " — взгляд с учётом привязки головы")
			if role == "spearman":
				assert_lt(bend, 45.0, "Кисть на древке")
			assert_eq(mixer.current_animation, stance, role + " — вернулся в стойку")
			if gear != null and gear.is_bow():
				_check_relaxed_bow(gear,role)
			assert_lt(entry, 0.13, role + " — начало " + clip)
			assert_lt(angle, 40.0 if block else 70.0, role + " — разворот кисти " + clip)


func test_spear_left_reaction_keeps_the_rear_elbow_from_flipping() -> void:
	var actor := Node3D.new()
	add_child_autofree(actor)
	var fig := PersonFigure.new()
	assert_true(fig.build_model(actor, "spearman"))
	var sk := fig.skeleton
	var mixer := fig._anim
	var joint := sk.find_bone("RightLowerArm")
	var worst := 0.
	var last := Quaternion.IDENTITY
	for frame: int in 114:
		if frame == 45:
			WorldView.Motion.play({"node":actor, "figure":fig}, WorldView.Motion.LEFT, .60)
		fig.animate(1./60., false, true)
		mixer.advance(1./60.)
		var feet := sk.get_node_or_null("Footwork") as WorldView.Motion.Footwork
		if frame == 45:
			assert_not_null(feet)
			assert_eq(mixer.current_animation, "fight/" + WorldView.Motion.LEFT)
		if feet != null and feet.active:
			feet._process_modification()
		fig.equipment._process_modification()
		var angle := sk.get_bone_pose_rotation(joint).normalized()
		if frame >= 45:
			worst = maxf(worst, rad_to_deg(angle.angle_to(last)))
		last = angle
	assert_lt(worst, 45., "Разворот правого предплечья за 1/60 с")
	assert_eq(mixer.current_animation, "fight/" + WorldView.Motion.POLE_GUARD)


func test_polearm_blends_in_only_on_first_guard() -> void:
	var actor := Node3D.new()
	add_child_autofree(actor)
	var fig := PersonFigure.new()
	assert_true(fig.build_model(actor, "spearman"))
	fig.settle()
	fig.show_gear(true)
	var mixer := fig._anim
	var gear := fig.equipment
	var sk := fig.skeleton
	var last := WorldView.Motion.Gear.Pose.point(sk, "LeftHand")
	WorldView.Motion.ready(mixer, false, "spear")
	for frame: int in 12:
		mixer.advance(1./30.)
		gear._process_modification()
		var wrist := WorldView.Motion.Gear.Pose.point(sk, "LeftHand")
		assert_lt(last.distance_to(wrist), .20, "Вход в хват, кадр " + str(frame))
		last = wrist
		if frame == 0:
			assert_false(gear.main.visible)
		mixer.seek(mixer.current_animation_position, true)
	assert_true(gear.main.visible)
	assert_false(mixer.has_meta(&"pole_enter"))
	mixer.play("fight/polearm_thrust")
	mixer.advance(.4)
	WorldView.Motion.ready(mixer, false, "spear")
	mixer.advance(1./30.)
	gear._process_modification()
	assert_true(gear.main.visible, "На возврате древко остаётся в руках")


## Зазор между оружием и телом цели: удар играет чистой записью, руку на цель не наводим (#540),
## поэтому проверяем не точку, а то, что оружие проходит через силуэт.
func _gap(weapon: Node3D, tip: Vector3, victim: Node3D) -> float:
	var foot := victim.global_position
	var near := Geometry3D.get_closest_points_between_segments(weapon.global_position, weapon.to_global(tip),
			foot + Vector3.UP * .25, foot + Vector3.UP * 1.45)
	return near[0].distance_to(near[1])


func test_human_melee_spear_passes_through_target_at_three_distances() -> void:
	var save: Dictionary = original
	original = original.duplicate(true)
	for unit: Dictionary in original.units:
		if unit.id == "g_cutter":
			unit.figure = "spearman"
	var view := _fight("g_cutter", 4)
	original = save
	var fig: PersonFigure = view._units.g_cutter.figure
	var actor: Node3D = view._units.g_cutter.node
	var gear := fig.equipment
	var mixer := fig._anim
	# Две клетки по прямой, две по диагонали и соседняя.
	for offset: Vector3 in [Vector3(-1, 0, 0), Vector3(-1, 0, 1), Vector3(.5, 0, -.5)]:
		actor.position = view.noah.position + offset
		actor.rotation.y = atan2(-offset.x, -offset.z)
		WorldView.Motion.ready(mixer, false, "spear")
		mixer.advance(.4)
		assert_eq(mixer.current_animation, "fight/polearm_idle")
		var start := actor.position
		view.motion.begin(view, {"k":"hit", "who":"g_cutter", "target":"noah", "fx":"blood"})
		var motion := view.motion
		assert_eq(motion.clip, "polearm_thrust")
		assert_almost_eq(motion.duration, 41.0 / 30.0, .001)
		assert_almost_eq(motion.contact, .5, .001)
		for frame: int in range(1, 31):
			motion.elapsed = float(frame) / 60.0
			motion.place()
			mixer.advance(1.0 / 60.0)
			motion.feet._process_modification()
			gear._process_modification()
		assert_lt(_gap(gear.main, Vector3.UP * 1.382, view.noah), .3, str(offset))
		assert_eq(actor.position, start, "Во время укола боец не шагает")
		motion.stop()
		assert_eq(actor.position, start)


func test_long_thrust_transfers_support_at_30_fps_even_on_last_frame() -> void:
	var view := _fight("g_cutter", 4)
	var actor := Node3D.new()
	view.add_child(actor)
	var fig := PersonFigure.new()
	assert_true(fig.build_model(actor, "spearman"))
	view._units["pole"] = {"node":actor, "figure":fig}
	var sk := fig.skeleton
	var feet := [sk.find_bone("LeftFoot"), sk.find_bone("RightFoot")]
	var dt := 1. / 30.
	for pause: int in [0, 20]:
		actor.position = Vector3(3., 0., 3.)
		actor.rotation.y = PI * .75
		fig.settle()
		var prev: Array[Vector3] = []
		var slip := 0.
		var lunge := 0.
		var last_step := 0.
		var strike := 34 + pause
		for i: int in strike + 48:
			if i >= 12 and i < 34:
				actor.position += actor.basis.z * dt * 2.67
			var motion := view.motion
			if i == strike:
				view.noah.position = actor.position + Vector3(1., 0., -1.)
				motion.begin(view, {"k":"hit", "who":"pole", "target":"noah", "fx":"blood"})
				assert_eq(motion.feet.from_walk, pause == 0)
			if not motion.event.is_empty():
				motion.elapsed += dt
				motion.place()
				if motion.elapsed >= motion.duration:
					motion.stop()
			fig.animate(dt, false, true)
			fig._anim.advance(dt)
			for key: String in ["Footwork", "GroundStep"]:
				var mod := sk.get_node_or_null(key) as SkeletonModifier3D
				if mod != null and mod.active:
					mod._process_modification()
			var drift := INF
			for j: int in 2:
				var p := sk.to_global(sk.get_bone_global_pose(feet[j]).origin)
				if i == 0:
					prev.append(p)
				var d := p - prev[j]
				drift = minf(drift, Vector2(d.x, d.z).length())
				if i >= strike + 40:
					last_step = maxf(last_step, d.length())
				prev[j] = p
			if i >= strike and motion.feet != null:
				lunge = maxf(lunge, drift)
			elif i >= 12:
				slip = maxf(slip, drift)
		assert_lt(slip, .005, "Опора при смене ног, пауза %d" % pause)
		# В выпаде обе стопы на миг в движении — так в записи (#540).
		assert_lt(lunge, .075, "Шаги удара, пауза %d" % pause)
		# После удара с ходу стопы ещё переходят в стойку, скачка в последнем кадре нет.
		assert_lt(last_step, .06, "Выход в стойку, пауза %d" % pause)
	view._units.erase("pole")


func test_cast_profiles_keep_gait_and_fighting_stance_separate() -> void:
	var styles := PersonFigure.Style.data
	var walks: Array[Animation] = []
	var punches: Array[Animation] = []
	for person: String in PersonFigure.table():
		assert_true(styles.people.has(PersonFigure.Style.role(PersonFigure.table()[person], person)), person)
	for id: String in styles.people:
		var actor := Node3D.new()
		add_child(actor)
		var fig := PersonFigure.new()
		assert_true(fig.build_model(actor, "pia" if id == "lia" else id, 0, true, id), id)
		var player := fig._anim
		assert_eq(fig._style, id)
		assert_gt(fig._stride(&"walk"), .35, id)
		assert_gt(fig._stride(&"run"), .5, id)
		var walk := player.get_animation(&"walk")
		assert_false(walks.has(walk), id)
		walks.append(walk)
		fig.show_gear(true)
		fig.animate(0., false, true)
		var guard := player.current_animation
		if fig.civilian:
			assert_eq(guard, "idle", id)
			assert_false(player.has_animation_library(&"fight"), id)
			assert_false(player.has_animation_library(&"arms"), id)
			actor.free()
			continue
		assert_true(guard.begins_with("fight/"), id)
		player.stop()
		player.play(guard, 0.)
		var sk := fig.skeleton
		var left := sk.find_bone("LeftFoot")
		var right := sk.find_bone("RightFoot")
		var home := Vector3.ZERO
		for i: int in 12:
			player.seek(player.current_animation_length * i / 12., true)
			var a := sk.get_bone_global_pose(left).origin
			var b := sk.get_bone_global_pose(right).origin
			var l := sk.get_bone_global_pose(sk.find_bone("LeftLowerLeg")).origin
			var r := sk.get_bone_global_pose(sk.find_bone("RightLowerLeg")).origin
			if i == 0:
				home = a
			assert_lt(l.distance_to(r) - a.distance_to(b), .08, id)
			assert_lt(a.distance_to(home), .035, id)
			if id == "knight":
				fig.equipment._process_modification()
				var hand := WorldView.Motion.Gear.Pose.point(sk, "RightHand")
				var along := hand.direction_to(WorldView.Motion.Gear.Pose.point(sk, "RightMiddleProximal"))
				var arm := WorldView.Motion.Gear.Pose.point(sk, "RightLowerArm").direction_to(hand)
				assert_lt(rad_to_deg(along.angle_to(arm)), 10., "Прямое запястье в стойке")
				assert_gt(fig.equipment.main.basis.y.normalized().y,.70,"Остриё смотрит вверх")
			if id == "sivy":
				assert_between(a.distance_to(b), .47, .58)
				assert_lt(a.distance_to(home), .002)
				assert_gt(l.z, a.z)
				assert_gt(r.z, b.z)
		if fig.equipment == null:
			WorldView.Motion.play({"node":actor, "figure":fig}, WorldView.Motion.PUNCH, 1.)
			var punch := player.get_animation(player.current_animation)
			assert_false(punches.has(punch), id)
			punches.append(punch)
			assert_true(punch.has_marker(&"contact"), id)
			assert_eq(str(punch.get_meta(&"source")), styles.people[id].strike, id)
			player.advance(1.1)
			fig.animate(.01, false, true)
			assert_eq(player.current_animation, guard, id)
		actor.free()


func test_cast_keeps_support_through_walk_stop_attack_and_return() -> void:
	var view := _fight("g_cutter", 5)
	var dt := 1. / 60.
	for id: String in ["noah"] + PersonFigure.Style.data.people.keys():
		var hero := id == "noah"
		var actor := Node3D.new()
		view.add_child(actor)
		var npc := PersonFigure.new()
		var model: String = "knight" if hero else ("pia" if id == "lia" else id)
		assert_true(npc.build_model(actor, model, 0, true, id))
		view._units["probe"] = {"node":actor, "figure":npc}
		var node := view.noah if hero else actor
		var victim := actor if hero else view.noah
		var player: AnimationPlayer = view.figure._noah_anim if hero else npc._anim
		var sk: Skeleton3D = view.figure._noah_skeleton if hero else npc.skeleton
		var joints := [sk.find_bone("LeftFoot"), sk.find_bone("RightFoot")]
		var previous: Array[Vector3] = []
		var drift := 0.
		var lunge := 0.
		var peak := 0.
		node.position = Vector3(3., 0., 3.)
		node.rotation.y = PI / 4.
		victim.rotation.y = -PI * .75
		if hero:
			view.figure.settle()
		else:
			npc.settle()
		npc.show_gear(not npc.civilian)
		for i: int in 270:
			if hero and i == 30:
				WorldState.path.assign([Vector2i(4,4)])
			if i >= 30 and i < 95:
				node.position += node.basis.z * dt * 2.67
			if i == 95:
				WorldState.path.clear()
			if i == 126:
				if npc.civilian:
					assert_eq(player.current_animation, "idle", id)
					break
				var gap: float = {"spearman":1., "archer":3.5, "goblin_archer":3.5, "goblin_scavenger":.5, "sivy":1.}.get(id, sqrt(.5))
				victim.position = node.position + node.basis.z * gap
				view.motion.begin(view, {"k":"hit", "who":"noah" if hero else "probe",
						"target":"probe" if hero else "noah", "fx":"blood"})
			if not view.motion.event.is_empty():
				view.motion.elapsed = minf(view.motion.elapsed + dt, view.motion.duration)
				view.motion.place()
				if view.motion.elapsed >= view.motion.duration:
					view.motion.stop()
			if hero:
				view.figure.animate(dt)
			else:
				npc.animate(dt, false, true)
			player.advance(dt)
			for key: String in ["Footwork", "GroundStep"]:
				var modifier := sk.get_node_or_null(key) as SkeletonModifier3D
				if modifier != null and modifier.active:
					modifier._process_modification()
			var support := INF
			for j: int in 2:
				var p := sk.to_global(sk.get_bone_global_pose(joints[j]).origin)
				if i == 0:
					previous.append(p)
				if i >= 30:
					var d := p - previous[j]
					support = minf(support, Vector2(d.x, d.z).length())
					peak = maxf(peak, d.length())
				previous[j] = p
			if i > 126 and not view.motion.event.is_empty() and view.motion.clip != WorldView.Motion.SHOT:
				lunge = maxf(lunge, support)
			elif i >= 30:
				drift = maxf(drift, support)
		assert_lt(drift, .009, id + " — сдвиг опоры за кадр")
		# В ударе ноги ведёт запись, в выпаде обе стопы на миг в движении (#540).
		assert_lt(lunge, .045, id + " — шаги удара за кадр")
		assert_lt(peak, .21, id + " — скачок свободной стопы за кадр")
		view._units.erase("probe")
		actor.free()


func test_camp_routes_around_woodpile_and_chopping_block() -> void:
	var layout := preload("res://scenes/levels/camp_grid.gd").new()
	ArcData.overlay["map.json"] = layout.terrain
	Grid.build()
	var path := Grid.astar.get_id_path(Vector2i(61,91), Vector2i(64,89))
	assert_false(path.is_empty())
	var block := preload("res://scenes/levels/camp/prop.gd").CHOPPING_BLOCK
	var center: Vector2 = layout.anchors["woodpile"] + Vector2(block.x, block.z)
	assert_true(Grid.is_walkable(Vector2i(64,91)), "проход вдоль поленницы")
	for at: Vector2i in [Vector2i(63,90), Vector2i(63,91), Vector2i(center),
			Vector2i(center + Vector2(.274, .274)), Vector2i(center - Vector2(.274, .274))]:
		assert_eq(layout.footprint.get(at), "woodpile")
		assert_false(Grid.is_walkable(at))
		assert_false(at in path)
	assert_true(Grid.is_walkable(layout.approach("woodpile", Vector2i(66,88))))
	TestKit.reset()


func test_compact_guards_transfer_weight_without_moving_either_foot() -> void:
	var view := _fight("g_cutter", 5)
	var config := PersonFigure.Style.data
	for id: String in ["noah"] + config.people.keys():
		if id in config.civilians:
			continue
		assert_true(config.balance.has(id), id)
		var actor := Node3D.new()
		view.add_child(actor)
		var fig := PersonFigure.new()
		var player := view.figure._noah_anim
		var sk := view.figure._noah_skeleton
		if id == "noah":
			view.figure.animate(.0)
		else:
			assert_true(fig.build_model(actor, id, 0, true, id), id)
			fig.show_gear(true)
			fig.animate(.0, false, true)
			player = fig._anim
			sk = fig.skeleton
		var guard := player.current_animation
		assert_true(guard.begins_with("fight/"), id)
		player.stop()
		player.play(guard, .0)
		var anchors: Array[Vector3] = []
		var low := INF
		var high := -INF
		var slide := 0.
		var spread := 0.
		for i: int in 60:
			player.seek(player.current_animation_length*i/60., true)
			var j := 0
			for bone: String in ["LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
				var pos := sk.get_bone_global_pose(sk.find_bone(bone)).origin
				if i == 0:
					anchors.append(pos)
				slide = maxf(slide, anchors[j].distance_to(pos))
				j += 1
			var axis := anchors[1].direction_to(anchors[0]).slide(Vector3.UP).normalized()
			var hip := sk.get_bone_global_pose(sk.find_bone("Hips")).origin.dot(axis)
			low = minf(low, hip)
			high = maxf(high, hip)
			var knee := sk.get_bone_global_pose(sk.find_bone("LeftLowerLeg")).origin
			spread = maxf(spread, knee.distance_to(sk.get_bone_global_pose(sk.find_bone("RightLowerLeg")).origin))
		var span := anchors[0].distance_to(anchors[1])
		assert_almost_eq(span, float(config.balance[id].span)*.01, .003, id)
		assert_lt(spread, span+.08, id)
		assert_lt(slide, .003, id)
		assert_between(high-low, .034, .065, id)
		if config.step_width_cm.has(id):
			for key: String in ["idle","walk","run"]:
				player.stop()
				player.play(key, .0)
				var width := 0.
				for i: int in 30:
					player.seek(player.current_animation_length*i/30., true)
					var a := sk.get_bone_global_pose(sk.find_bone("LeftFoot")).origin
					var b := sk.get_bone_global_pose(sk.find_bone("RightFoot")).origin
					width = maxf(width, absf(a.x-b.x))
				assert_lt(width, float(config.step_width_cm[id][key])*.01+.055, id + " " + key)
		actor.free()


## Ответ вбок не меняет тактическое направление. У Ноя нет записи в show_from.
func test_noah_returns_from_side_cut_with_feet_and_torso_together() -> void:
	var view := _fight("g_cutter", 5)
	var node: Node3D = view._units.g_cutter.node
	var mixer := view.figure._noah_anim
	var sk := view.figure._noah_skeleton
	var hips := sk.find_bone("Hips")
	var lane := view.motion
	WorldState.noah_heading = 4
	for dir: int in [4, 3, 6, 0]:
		var d := WorldState.DIRS[dir]
		var aim := Vector3(d.x, 0., d.y)
		node.position = view.noah.position + aim*.75
		view.noah.rotation.y = atan2(aim.x, aim.z)
		WorldState.noah_dir = dir
		view._show_dir.erase(Combat.NOAH)
		WorldView.Motion.ready(mixer)
		mixer.advance(.45)
		mixer.set_meta(&"last_attack", WorldView.Motion.STABBING)
		view._begin_event(lane, {"k":"hit","who":"noah","target":"g_cutter","fx":"blood","near":true})
		assert_eq(lane.clip, WorldView.Motion.CUT)
		var dt := 1./30.
		var until := lane.attack_time - dt*.5
		view._play_on(lane, until)
		mixer.advance(until)
		lane.feet._process_modification()
		var before := sk.global_basis * sk.get_bone_global_pose(hips).basis
		view._play_on(lane, dt)
		if dir == 4:
			assert_true(lane.event.is_empty(), "Прямой удар не требует доворота")
		else:
			assert_eq(lane.event.get("k",""), "turn")
			if lane.feet == null:
				return
			assert_true(lane.feet.pivoting)
			mixer.advance(dt)
			lane.feet._process_modification()
			var after := sk.global_basis * sk.get_bone_global_pose(hips).basis
			assert_lt(rad_to_deg(before.get_rotation_quaternion().angle_to(after.get_rotation_quaternion())), 15.)
			view._play_on(lane, lane.duration)
			assert_true(lane.event.is_empty())
		assert_lt(absf(angle_difference(view.noah.rotation.y, -PI*.5)), .001)
		assert_eq(WorldState.noah_heading, 4)
		assert_eq(hits.size(), 1)
		hits.clear()


func test_turn_places_both_feet_before_attack_and_plays_one_contact() -> void:
	var view := _fight("g_cutter", 5)
	var actor: Node3D = view._units.g_cutter.node
	var fig: PersonFigure = view._units.g_cutter.figure
	fig.animate(.0, false, true)
	var mixer := fig._anim
	mixer.advance(.45)
	var sk := fig.skeleton
	var target := actor.position.direction_to(view.noah.position)
	var facing := atan2(target.x, target.z)
	for turn: float in [PI*.25, -PI*.5, PI]:
		actor.rotation.y = facing - turn
		var phase := view.motion
		var previous: Array[Vector3] = []
		view._play.assign([{"k":"hit","who":"g_cutter","target":"noah","fx":"blood"}])
		view._play_i = 0
		view._advance_play(.0)
		assert_eq(phase.event.k, "face")
		assert_eq(phase.cue, -1.)
		assert_true(view.awaiting_wound())
		var steps := ceili(phase.duration*60.)
		var dt := phase.duration/steps
		var slide := 0.
		for i: int in steps-1:
			view._advance_play(dt)
			mixer.advance(dt)
			assert_false(WorldView.Motion.acting(mixer))
			phase.feet._process_modification()
			var drift := INF
			for j: int in 2:
				var foot := phase.feet.legs[j].foot
				var pos := sk.to_global(sk.get_bone_global_pose(foot).origin)
				if i == 0:
					previous.append(pos)
				drift = minf(drift, pos.distance_to(previous[j]))
				previous[j] = pos
			slide = maxf(slide, drift)
		assert_lt(slide, .008, str(turn))
		assert_true(hits.is_empty())
		view._advance_play(dt)
		assert_eq(phase.event.k, "hit")
		assert_true(WorldView.Motion.acting(mixer))
		assert_lt(absf(angle_difference(actor.rotation.y,facing)), .001)
		for j: int in 2:
			assert_lt(previous[j].distance_to(phase.feet.legs[j].base.origin), .006)
		view._advance_play(phase.contact+.001)
		assert_eq(hits.size(), 1)
		view._advance_play(2.)
		hits.clear()
		fig.animate(.0, false, true)
		mixer.advance(1.6)
		fig.animate(.0, false, true)
		mixer.advance(.5)


## Последовательные кадры нужны и после выпуска. Укороченная дорожка
## Shooting Arrow раньше удерживала позу до перехода в стойку.
func test_shot_keeps_moving_after_release() -> void:
	var shot := PersonFigure.Style._aimed_shot()
	for bone: String in ["RightUpperArm","LeftUpperArm"]:
		var track := shot.find_track(NodePath("%GeneralSkeleton:" + bone), Animation.TYPE_ROTATION_3D)
		for frame: int in range(40,48):
			var before := shot.rotation_track_interpolate(track,frame * .1)
			var after := shot.rotation_track_interpolate(track,(frame + 1) * .1)
			assert_gt(before.angle_to(after), .0001, bone + " " + str(frame))


func _joints(sk: Skeleton3D) -> Array[Vector3]:
	var pos: Array[Vector3] = []
	for bone: String in ["LeftHand","RightHand","LeftFoot","RightFoot","LeftToes","RightToes"]:
		pos.append(sk.to_global(sk.get_bone_global_pose(sk.find_bone(bone)).origin))
	return pos


func _check_join(prev: Array[Vector3], sk: Skeleton3D, message: String) -> Array[Vector3]:
	var pts := _joints(sk)
	var fixed := INF
	for i: int in 2:
		var step := pts[i].distance_to(prev[i])
		assert_lt(step,.07,message + " — кисть " + str(i))
		var ankle := pts[2+i].distance_to(prev[2+i])
		var toe := pts[4+i].distance_to(prev[4+i])
		fixed = minf(fixed,maxf(ankle,toe))
	assert_lt(fixed,.006,message + " — опора")
	return pts


func test_reaction_to_guard_includes_the_last_frame_and_weapon_fit() -> void:
	var view := _fight("g_cutter", 5)
	for id: String in ["noah"] + PersonFigure.Style.data.people.keys():
		if id in PersonFigure.Style.data.civilians:
			continue
		var hero := id == "noah"
		var actor := Node3D.new()
		view.add_child(actor)
		var fig := PersonFigure.new()
		assert_true(fig.build_model(actor, "goblin" if hero else id, 0, true, id))
		view._units["probe"] = {"node":actor, "figure":fig}
		var node := view.noah if hero else actor
		var source := actor if hero else view.noah
		var mixer: AnimationPlayer = view.figure._noah_anim if hero else fig._anim
		var sk := view.figure._noah_skeleton if hero else fig.skeleton
		var held: WorldView.Motion.Gear = view.figure._held_knife if hero else fig.equipment
		var weapon := "" if hero or held == null else held.weapon
		var bow := weapon in ["bow", "shortbow"]
		node.position = Vector3(3.,0.,3.)
		node.rotation.y = 0.
		source.position = node.position + Vector3.BACK
		source.rotation.y = PI
		fig.show_gear(true)
		fig.settle()
		view.figure.settle()
		WorldView.Motion.ready(mixer, bow, weapon, true)
		for result: String in ["armor", "blood", "small", "miss"]:
			mixer.advance(.48)
			var guard := mixer.current_animation
			var label := id + " " + result
			WorldView.Motion.react(view, "noah" if hero else "probe", source, result)
			assert_true(WorldView.Motion.acting(mixer), label)
			var feet := sk.get_node("Footwork") as WorldView.Motion.Footwork
			# На последнем такте current_animation уже пуст, а на скелете
			# всё ещё последний кадр действия. Измеряем его вместе с оружием.
			mixer.advance(mixer.current_animation_length / mixer.get_playing_speed() + .001)
			var raw: Array[Transform3D] = []
			for bone: int in sk.get_bone_count():
				raw.append(sk.get_bone_pose(bone))
			feet._process_modification()
			if held != null:
				held._process_modification()
			var before := _joints(sk)
			assert_true(feet.finished_in_guard(guard), label)
			# В конце кадра движок откатывает изменения SkeletonModifier3D.
			# Следующий кадр может быть нарисован до первого advance(dt).
			for bone: int in sk.get_bone_count():
				sk.set_bone_pose(bone, raw[bone])
			WorldView.Motion.ready(mixer, bow, weapon)
			assert_eq(mixer.current_animation, guard, label)
			for tick: int in 5:
				if tick > 0:
					mixer.advance(1. / 60.)
				feet._process_modification()
				if held != null:
					held._process_modification()
				var after := _joints(sk)
				for hand: int in 2:
					assert_lt(before[hand].distance_to(after[hand]), .035, label + " кадр " + str(tick))
				before = after
		view._units.erase("probe")
		actor.free()


func test_every_fighter_varies_attacks_and_returns_to_guard() -> void:
	var view := _fight("g_cutter", 5)
	for id: String in ["noah"] + PersonFigure.Style.data.people.keys():
		if id in PersonFigure.Style.data.civilians:
			continue
		var hero := id == "noah"
		var actor := Node3D.new()
		view.add_child(actor)
		var fig := PersonFigure.new()
		assert_true(fig.build_model(actor, "goblin" if hero else id, 0, true))
		view._units["probe"] = {"node":actor, "figure":fig}
		var node := view.noah if hero else actor
		var victim := actor if hero else view.noah
		var mixer: AnimationPlayer = view.figure._noah_anim if hero else fig._anim
		var gap: float = {"spearman":1., "archer":3.5, "goblin_archer":3.5, "goblin_scavenger":.5, "sivy":1.}.get(id, sqrt(.5))
		node.position = Vector3(3.,0.,3.)
		node.rotation.y = 0.
		victim.position = node.position + Vector3.BACK * gap
		victim.rotation.y = PI
		fig.show_gear(true)
		fig.settle()
		view.figure.settle()
		var weapon := "" if hero or fig.equipment == null else fig.equipment.weapon
		WorldView.Motion.ready(mixer, weapon in ["bow", "shortbow"], weapon)
		for tick: int in 24:
			mixer.advance(1./60.)
		var guard := mixer.current_animation
		var played: Array[Animation] = []
		var count := 3 if hero else 2
		for i: int in count + 1:
			var sk := view.figure._noah_skeleton if hero else fig.skeleton
			# Учитываем видимый хват щита, копья и ножа. Как при отрисовке,
			# до смены клипа восстанавливаем позу без модификаторов.
			var held: WorldView.Motion.Gear = view.figure._held_knife if hero else fig.equipment
			if held != null:
				held._process_modification()
			var prev := _joints(sk)
			mixer.seek(mixer.current_animation_position,true)
			var motion := view.motion
			if i == 1 and weapon in ["bow", "shortbow"]:
				victim.position = node.position + Vector3.BACK * 8.
			var ankle_l := sk.find_bone("LeftFoot")
			var ankle_r := sk.find_bone("RightFoot")
			var widest := 0.
			var stance: Array[Transform3D] = [sk.get_bone_global_pose(ankle_l), sk.get_bone_global_pose(ankle_r)]
			var fore := signf(stance[0].origin.z - stance[1].origin.z)
			var base_index := 1 if fore > 0. else 0
			var slip := 0.
			var roll := 0.
			var advance := 0.
			var reverse := 0.
			var guard_width := absf(sk.get_bone_global_pose(ankle_l).origin.x - sk.get_bone_global_pose(ankle_r).origin.x)
			motion.begin(view, {"k":"hit", "who":"noah" if hero else "probe",
					"target":"probe" if hero else "noah", "fx":"blood"})
			assert_true(WorldView.Motion.acting(mixer), id)
			var clip := mixer.get_animation(mixer.current_animation)
			if id == "goblin":
				assert_eq(fig.equipment._poses.get("Right", {}).get("item"), "hunter", "Хват резчика")
				assert_eq(fig.equipment._targets.get("Right", {}).size(), 15)
				var expected := "rear_reverse" if i == 1 else "lead_forward"
				assert_eq(clip.resource_name, expected, "Резчик чередует два укола Stabbing")
			if id in ["noah", "yon", "shchuka", "goblin", "knight"]:
				var moves: Dictionary = PersonFigure.Style.data.recordings[id]
				var raw: Animation
				if id == "knight":
					var key: String = moves.second if i == 1 else moves.strike
					raw = PersonFigure.Style.SINGLE.get_animation(key) if i == 1 else PersonFigure.Style.STOCK.get_animation(PersonFigure.Style.data.clips[key])
				else:
					var key: String = moves[motion.clip]
					raw = PersonFigure.Style.WEAPONS.get_animation(key)
					if motion.clip != WorldView.Motion.STABBING:
						assert_eq(clip.resource_name, raw.resource_name, id)
				assert_almost_eq(motion.duration, raw.length, .001, id)
				for bone: String in ["Chest","RightUpperArm","RightLowerArm","LeftUpperArm","LeftLowerArm"]:
					var track := raw.find_track(NodePath("%GeneralSkeleton:" + bone), Animation.TYPE_ROTATION_3D)
					assert_gte(track, 0)
					if id == "knight":
						# Перераспределили время в пределах замаха. Сверяем
						# каждую позу с соответствующей точкой исходной записи.
						var samples: PackedFloat32Array = clip.get_meta(&"strike_samples")
						assert_eq(clip.track_get_key_count(track), samples.size())
						var worst := 0.
						var monotone := true
						for j: int in samples.size():
							if j > 0 and samples[j] < samples[j-1]:
								monotone = false
							var turn: Quaternion = clip.track_get_key_value(track, j)
							worst = maxf(worst, turn.angle_to(raw.rotation_track_interpolate(track, samples[j] * raw.length).normalized()))
						assert_true(monotone)
						assert_lt(worst,.003,bone)
						continue
					if hero:
						# До касания — исходная запись, после проводки —
						# плавная смесь с той же стойкой, в которую вернётся игрок.
						var idle_clip := mixer.get_animation(guard)
						var rest_track := idle_clip.find_track(raw.track_get_path(track), Animation.TYPE_ROTATION_3D)
						var rest := idle_clip.rotation_track_interpolate(rest_track, 0.).normalized()
						var hit := raw.get_marker_time(&"contact")
						var worst := 0.
						for frame: int in clip.track_get_key_count(track):
							var t := clip.track_get_key_time(track, frame)
							if motion.clip == WorldView.Motion.STABBING and t < .18:
								continue
							var mix := smoothstep(lerpf(hit, raw.length, .22), lerpf(hit, raw.length, .88), t)
							var expected := raw.rotation_track_interpolate(track, t).normalized().slerp(rest, mix)
							var actual: Quaternion = clip.track_get_key_value(track, frame)
							worst = maxf(worst, expected.angle_to(actual.normalized()))
						assert_lt(worst, .003, bone)
						continue
					assert_eq(clip.track_get_key_count(track), raw.track_get_key_count(track), id)
					for tick: int in 8:
						var at := raw.length * tick / 8.
						if motion.clip == WorldView.Motion.STABBING:
							at = maxf(at, .18)
						assert_eq(clip.rotation_track_interpolate(track,at),raw.rotation_track_interpolate(track,at),id)
			if i < count:
				assert_false(played.has(clip), id)
			else:
				assert_same(played.front(), clip, id)
			played.append(clip)
			assert_between(motion.contact, .01, motion.duration, id)
			if weapon in ["bow", "shortbow"]:
				assert_lt(motion.contact + 1./30., motion.duration, id)
				assert_gt(motion.contact, motion.cue, id)
			if clip.has_marker(&"contact"):
				assert_almost_eq(motion.contact, motion.duration * clip.get_marker_time(&"contact") / clip.length, .001, id)
			var frames := ceili(motion.contact * 60.)
			var elbow_max := 0.
			var wrist_max := 0.
			var knife_axis := Vector3.ZERO
			var sword_or_spear := id in ["horst","goblin_chief","knight","spearman"]
			var hand_path := PackedVector3Array()
			var blade_path := PackedVector3Array()
			var before_cut := Vector3.ZERO
			var sink := 0.
			for frame: int in frames:
				motion.elapsed = motion.contact * (frame + 1) / frames
				motion.place()
				mixer.advance(motion.contact / frames)
				motion.feet._process_modification()
				if motion.hand != null:
					motion.hand._process_modification()
				if sword_or_spear:
					hand_path.append(sk.to_global(WorldView.Motion.Gear.Pose.point(sk, "RightHand")))
					blade_path.append(motion.hand.main.global_basis.y.normalized())
				if id == "knight" and motion.alternate and frame == frames - 2:
					before_cut = fig.equipment.main.to_global(Vector3.UP * .66)
				var width := sk.get_bone_global_pose(ankle_l).origin.x - sk.get_bone_global_pose(ankle_r).origin.x
				widest = maxf(widest, absf(width))
				if motion.feet.recorded:
					var left := sk.get_bone_global_pose(ankle_l)
					var right := sk.get_bone_global_pose(ankle_r)
					var pair: Array[Transform3D] = [left, right]
					slip = maxf(slip, pair[base_index].origin.distance_to(stance[base_index].origin))
					reverse = maxf(reverse, fore * (right.origin.z - left.origin.z))
					for j: int in 2:
						var angle := stance[j].basis.get_rotation_quaternion().angle_to(pair[j].basis.get_rotation_quaternion())
						roll = maxf(roll, angle)
						advance = maxf(advance, pair[j].origin.distance_to(stance[j].origin))
				if frame < 3:
					prev = _check_join(prev,sk,id+" вход " +str(frame))
				var skeleton: Skeleton3D = sk
				var hip := WorldView.Motion.Gear.Pose.point(skeleton, "Hips")
				sink = maxf(sink, motion.feet.rest_height - hip.y)
				for side: String in ["Left", "Right"]:
					var shoulder := WorldView.Motion.Gear.Pose.point(skeleton, side+"UpperArm")
					var elbow := WorldView.Motion.Gear.Pose.point(skeleton, side+"LowerArm")
					var wrist := WorldView.Motion.Gear.Pose.point(skeleton, side+"Hand")
					var middle := WorldView.Motion.Gear.Pose.point(skeleton, side+"MiddleProximal")
					elbow_max = maxf(elbow_max, rad_to_deg((elbow-shoulder).angle_to(wrist-elbow)))
					wrist_max = maxf(wrist_max, rad_to_deg((wrist-elbow).angle_to(middle-wrist)))
			assert_lt(slip, .005, id + " — опорная стопа при замахе и ударе")
			assert_lt(roll, deg_to_rad(12.), id + " — заворот стопы")
			assert_lt(advance, .20, id + " — длина подшага")
			assert_lt(reverse, .005, id + " — смена передней ноги")
			assert_lt(widest, guard_width + .115, id + " — ширина шага при атаке")
			assert_lt(elbow_max, 151., id+" локоть")
			assert_lt(wrist_max, 50., id+" запястье")
			# Выпад записи глубже стойки: таз опускается вместе с шагом (#540).
			assert_lt(sink, .2, id+" таз")
			if id in ["noah","yon","shchuka","goblin"]:
				var knife := motion.hand
				var wrist_frame := sk.get_bone_global_pose(sk.find_bone("RightHand")).basis
				knife_axis = wrist_frame.inverse() * knife.main.basis.y.normalized()
				var tip := Vector3.UP * (.264 if knife.weapon == "hunter" else .238)
				assert_lt(_gap(knife.main, tip, motion.victim), .2, id + " " + clip.resource_name)
			if weapon in ["bow", "shortbow"]:
				var bow := fig.equipment
				assert_eq(motion.alternate, i == 1, id)
				if i == 1:
					assert_eq(clip.get_meta(&"source"), "Standing Draw Arrow / Standing Aim Recoil")
				mixer.seek(bow.RELEASE + bow._shot_time - .001, true)
				bow._process_modification()
				var point := bow.arrow.to_global(Vector3.BACK * .875)
				assert_true(bow.arrow.visible, id)
				assert_lt(point.distance_to(bow._shot_target), .03, id)
			if weapon in ["falchion","axe","heavy_axe","hunter"] or id == "horst":
				var blade := fig.equipment.main.basis.orthonormalized()
				var elbow := WorldView.Motion.Gear.Pose.point(sk,"RightLowerArm")
				var arm := elbow.direction_to(WorldView.Motion.Gear.Pose.point(sk,"RightHand"))
				var edge := -blade.z if weapon in ["falchion","hunter"] else blade.z
				if weapon == "axe" and motion.alternate:
					edge = -edge
				assert_gt(edge.dot(arm.slide(blade.y).normalized()), .8, id + " сторона заточки " + str(i))
			if id == "knight":
				var blade := fig.equipment.main.basis.orthonormalized()
				var elbow := WorldView.Motion.Gear.Pose.point(sk,"RightLowerArm")
				var arm := elbow.direction_to(WorldView.Motion.Gear.Pose.point(sk,"RightHand"))
				if motion.alternate:
					# В Human Melee взмах идёт под углом к предплечью.
					# Проверяем кромку по траектории меча до и после контакта.
					var axes := fig.equipment.main.global_basis.orthonormalized()
					var dt := motion.contact / frames
					motion.elapsed += dt
					motion.place()
					mixer.advance(dt)
					motion.feet._process_modification()
					fig.equipment._process_modification()
					var after_cut := fig.equipment.main.to_global(Vector3.UP * .66)
					var tangent := (after_cut - before_cut).slide(axes.y).normalized()
					assert_gt(absf(axes.z.dot(tangent)), .99, "Кромка вдоль дуги второго удара")
				else:
					assert_lt(absf(arm.dot(blade.x)), .01, "Предплечье в плоскости клинка")
					assert_gt(blade.z.dot(arm.slide(blade.y).normalized()), .99, "Кромка по ходу удара")
			if id == "spearman":
				assert_lt(_gap(fig.equipment.main, Vector3.UP * 1.382, motion.victim), .3, id)
			if weapon in ["axe","heavy_axe"]:
				var local_edge := Vector3(0, .594, .156) if weapon == "heavy_axe" else Vector3(0, .42, .24)
				assert_lt(_gap(fig.equipment.main, local_edge, motion.victim), .3, id + " оружие доходит до тела " + str(i))
			if sword_or_spear:
				# Проверяем и движение после контакта, включая торможение.
				# Вторая атака латника уже продвинута на один кадр проверкой кромки.
				var dt := motion.contact / frames
				if motion.elapsed > motion.contact:
					hand_path.append(sk.to_global(WorldView.Motion.Gear.Pose.point(sk, "RightHand")))
					blade_path.append(motion.hand.main.global_basis.y.normalized())
				while motion.elapsed + dt < motion.duration:
					motion.elapsed += dt
					motion.place()
					mixer.advance(dt)
					motion.feet._process_modification()
					motion.hand._process_modification()
					hand_path.append(sk.to_global(WorldView.Motion.Gear.Pose.point(sk, "RightHand")))
					blade_path.append(motion.hand.main.global_basis.y.normalized())
				var stride := 0.
				var change := 0.
				var spin := 0.
				for j: int in range(2,hand_path.size()):
					var step := hand_path[j] - hand_path[j-1]
					var prior := hand_path[j-1] - hand_path[j-2]
					stride = maxf(stride, step.length())
					change = maxf(change, (step - prior).length())
					spin = maxf(spin, blade_path[j].angle_to(blade_path[j-1]))
				assert_lt(rad_to_deg(spin), 35., id + " поворот оружия за кадр " + str(i))
				assert_lt(stride, .26, id + " скачок кисти за кадр " + str(i))
				assert_lt(change, .18, id + " перепад смещения кисти " + str(i))
			var feet := motion.feet
			var gear := motion.hand
			motion.stop()
			mixer.advance(clip.length + .5)
			feet._process_modification()
			if gear != null:
				gear._process_modification()
			prev = _joints(sk)
			if hero:
				view.figure.animate(.016)
			else:
				fig.animate(.016, false, true)
			assert_eq(mixer.current_animation, guard, id)
			# За один большой advance() проигрыватель показывает только
			# старт смешивания. Доводим возврат до фактической стойки.
			for tick: int in 24:
				mixer.advance(1./60.)
				if tick < 3:
					feet._process_modification()
					if gear != null:
						gear._process_modification()
					if not knife_axis.is_zero_approx():
						var wrist_frame := sk.get_bone_global_pose(sk.find_bone("RightHand")).basis
						var handle := wrist_frame.inverse() * gear.main.basis.y.normalized()
						# Укол обратным хватом: к стойке нож снова в прямом (#540).
						var front := -knife_axis if clip.resource_name == "rear_reverse" else knife_axis
						assert_lt(front.angle_to(handle), .02, id + " нож не меняет хват при возврате")
					prev = _check_join(prev,sk,id+" возврат "+str(tick))
		view._units.erase("probe")
		actor.free()


func test_counterattack_after_two_hits_inherits_visible_arm_pose() -> void:
	var view := _fight("g_cutter", 5)
	for id: String in ["goblin_scavenger", "goblin", "beggar", "knight", "archer"]:
		var actor := Node3D.new()
		view.add_child(actor)
		var fig := PersonFigure.new()
		assert_true(fig.build_model(actor, id, 0, true, id))
		view._units["reply"] = {"node":actor, "figure":fig}
		actor.position = view.noah.position - Vector3.BACK * (3.5 if id == "archer" else .75)
		fig.settle()
		fig.show_gear(true)
		fig.animate(.01, false, true)
		var mixer := fig._anim
		mixer.advance(.5)
		var feet := WorldView.Motion._support(fig.skeleton)
		for count: int in [13, 33]:
			WorldView.Motion.react(view, "reply", view.noah, "blood")
			assert_lt(mixer.current_animation_position, .001, id + " — начало новой реакции")
			for tick: int in count:
				mixer.advance(1. / 60.)
				feet._process_modification()
		var before := _joints(fig.skeleton)
		# Модель на экране обработана модификаторами. Перед следующим
		# действием движок восстанавливает исходные дорожки проигрывателя.
		mixer.seek(mixer.current_animation_position, true)
		view.motion.begin(view, {"k":"hit", "who":"reply", "target":"noah", "fx":"blood", "near":true})
		feet._process_modification()
		var after := _joints(fig.skeleton)
		for hand: int in 2:
			assert_lt(after[hand].distance_to(before[hand]), .035, id + " — переход к ответному удару")
		view.motion.stop()
		view._units.erase("reply")
		actor.free()


func test_knight_keeps_blade_angle_when_a_reaction_is_interrupted() -> void:
	var view := _fight("g_cutter", 5)
	var actor := Node3D.new()
	view.add_child(actor)
	var fig := PersonFigure.new()
	assert_true(fig.build_model(actor, "knight", 0, true, "knight"))
	view._units["reply"] = {"node":actor, "figure":fig}
	actor.position = view.noah.position - Vector3.BACK * .75
	fig.settle()
	fig.show_gear(true)
	var mixer := fig._anim
	WorldView.Motion.ready(mixer, false, "sword", true)
	mixer.advance(.3)
	WorldView.Motion.react(view, "reply", view.noah, "blood")
	var feet := fig.skeleton.get_node("Footwork") as WorldView.Motion.Footwork
	var hand := fig.skeleton.find_bone("RightHand")
	for delay: int in [13, 21]:
		for i: int in delay:
			mixer.advance(1. / 60.)
			feet._process_modification()
			fig.equipment._process_modification()
		var before := fig.skeleton.get_bone_global_pose(hand).basis.get_rotation_quaternion()
		var blade := fig.equipment.main.basis.orthonormalized().get_rotation_quaternion()
		mixer.seek(mixer.current_animation_position, true)
		if delay == 13:
			WorldView.Motion.react(view, "reply", view.noah, "blood")
		else:
			view.motion.begin(view, {"k":"hit", "who":"reply", "target":"noah", "fx":"blood", "near":true})
		feet._process_modification()
		fig.equipment._process_modification()
		var after := fig.skeleton.get_bone_global_pose(hand).basis.get_rotation_quaternion()
		assert_lt(rad_to_deg(before.angle_to(after)), 4., "Поворот кисти на стыке")
		assert_lt(rad_to_deg(blade.angle_to(fig.equipment.main.basis.orthonormalized().get_rotation_quaternion())), 4., "Поворот меча на стыке")
	view.motion.stop()
	view._units.erase("reply")
	actor.free()


func test_counterattack_starts_from_visible_support_during_hit_reaction() -> void:
	var view := _fight("g_cutter", 5)
	for id: String in ["sivy", "archer", "goblin_archer"]:
		var actor := Node3D.new()
		view.add_child(actor)
		var fig := PersonFigure.new()
		assert_true(fig.build_model(actor, id))
		view._units["reply"] = {"node":actor, "figure":fig}
		actor.position = view.noah.position - Vector3.BACK * (1.4 if id == "sivy" else 4.)
		fig.settle()
		fig.show_gear(true)
		fig.animate(.01, false, true)
		fig._anim.advance(.5)
		WorldView.Motion.react(view, "reply", view.noah, "blood")
		var feet := fig.skeleton.get_node("Footwork") as WorldView.Motion.Footwork
		var prev: Array[Vector3] = []
		for i: int in 18:
			fig._anim.advance(1./30.)
			feet._process_modification()
		for leg: WorldView.Motion.Footwork.Leg in feet.legs:
			prev.append(fig.skeleton.to_global(fig.skeleton.get_bone_global_pose(leg.foot).origin))
		view.motion.begin(view, {"k":"hit", "who":"reply", "target":"noah", "fx":"blood"})
		for j: int in 2:
			assert_lt(feet.legs[j].base.origin.distance_to(prev[j]), .001, id)
		view.motion.stop()
		view._units.erase("reply")
		actor.free()


func test_heavy_axe_uses_one_swing_and_directional_reactions() -> void:
	var save: Dictionary = original
	original = original.duplicate(true)
	for unit: Dictionary in original.units:
		if unit.id == "g_cutter":
			unit.figure = "sivy"
	var view := _fight("g_cutter", 5)
	original = save
	var fig: PersonFigure = view._units.g_cutter.figure
	var actor: Node3D = view._units.g_cutter.node
	var mixer := fig._anim
	var gear := fig.equipment
	assert_eq(gear.weapon, "heavy_axe")
	actor.rotation.y = PI / 2.0
	fig.animate(0.0, false, true)
	mixer.advance(.4)
	assert_eq(mixer.current_animation, "fight/boss_idle")
	# Топор достаёт на две клетки боевой сетки.
	view.noah.position = actor.position + Vector3(1, 0, 0)
	var motion := view.motion
	motion.begin(view, {"k":"hit", "who":"g_cutter", "target":"noah", "fx":"blood"})
	assert_eq(motion.clip, "boss_swing")
	assert_gt(motion.contact, motion.cue)
	for frame: int in range(1, roundi(motion.contact * 60) + 1):
		motion.elapsed = float(frame) / 60.0
		motion.place()
		mixer.advance(1.0 / 60.0)
		motion.feet._process_modification()
		gear._process_modification()
	assert_lt(_gap(gear.main, Vector3(0, .594, .156), view.noah), .3, "Топор доходит до цели")
	motion.stop()
	var directions := {"front": Vector3.BACK, "back": Vector3.FORWARD, "left": Vector3.RIGHT, "right": Vector3.LEFT}
	for side: String in directions:
		view.noah.position = actor.position + actor.basis * directions[side]
		WorldView.Motion.react(view, "g_cutter", view.noah, "blood")
		assert_eq(mixer.current_animation, "fight/boss_" + side)
		mixer.advance(mixer.current_animation_length + .1)
		fig.animate(0.0, false, true)
		assert_eq(mixer.current_animation, "fight/boss_idle")


func test_guarded_stab_marks_the_shield_and_clears_the_mark() -> void:
	var save: Dictionary = original
	original = original.duplicate(true)
	for u: Dictionary in original.units:
		if u.id == "g_cutter":
			u.figure = "knight"
			u.dir = 0
	var view: WorldView = _fight("g_cutter", 5)
	original = save
	var knight: PersonFigure = view._units.g_cutter.figure
	var actor: Node3D = view._units.g_cutter.node
	actor.position = view.noah.position + Vector3(-.5, 0, 0)
	actor.rotation.y = PI * 0.5
	view.noah.rotation.y = -PI * 0.5
	knight.animate(0.0, false, true)
	knight._anim.advance(0.4)
	knight.equipment._process_modification()
	var plate: Node3D = knight.equipment.offhand
	assert_not_null(plate)
	if plate == null:
		return
	view.motion.begin(view, {"k":"hit", "who":"noah", "target":"g_cutter", "fx":"armor"})
	assert_true(view.motion.guarded)
	assert_eq(view.motion.clip, WorldView.Motion.STABBING)
	# Руку на щит не наводим (#540), точка нужна метке попадания.
	assert_true(view.motion.hand.aiming)
	var mark: Vector3 = plate.to_local(view.motion.hand.aim_world)
	assert_almost_eq(mark.z, .148, .001)
	assert_lt(absf(mark.x), .23)
	assert_lt(absf(mark.y), .38)
	view.motion.stop()
	view.motion.begin(view, {"k":"hit", "who":"noah", "target":"g_cutter", "fx":"blood"})
	assert_false(view.motion.hand.aiming, "Удар мимо щита не ставит метку на щит")
	view.motion.stop()


func test_diagonal_melee_keeps_root_and_returns_feet_to_guard() -> void:
	var view: WorldView = _fight("g_cutter", 5)
	var enemy: PersonFigure = view._units.g_cutter.figure
	var enemy_node: Node3D = view._units.g_cutter.node
	enemy_node.position = view.noah.position + Vector3(-.5, 0, .5)
	view.noah.rotation.y = -PI * 0.25
	enemy_node.rotation.y = PI * 0.75
	for hero: bool in [true, false]:
		var mixer: AnimationPlayer = view.figure._noah_anim if hero else enemy._anim
		var sk: Skeleton3D = view.figure._noah_skeleton if hero else enemy.skeleton
		WorldView.Motion.ready(mixer)
		mixer.advance(0.45)
		var anchors: Array[Vector3] = []
		var indices: Array[int] = [sk.find_bone("LeftFoot"), sk.find_bone("RightFoot")]
		for id: int in indices:
			anchors.append(sk.to_global(sk.get_bone_global_pose(id).origin))
		var prev: Array[Vector3] = anchors.duplicate()
		var root: Vector3 = view.noah.position if hero else enemy_node.position
		var lifted: float = 0.0
		var away: float = 0.0
		var rush: float = 0.0
		var gap: float = INF
		view.motion.begin(view, {"k":"hit", "who":"noah" if hero else "g_cutter",
				"target":"g_cutter" if hero else "noah", "fx":"blood"})
		var frames: int = roundi(view.motion.duration * 60.0)
		for frame: int in range(1, frames + 1):
			view.motion.elapsed = frame / 60.0
			view.motion.place()
			mixer.advance(1.0 / 60.0)
			view.motion.feet._process_modification()
			for i: int in 2:
				var p: Vector3 = sk.to_global(sk.get_bone_global_pose(indices[i]).origin)
				rush = maxf(rush, p.distance_to(prev[i]))
				lifted = maxf(lifted, p.y - anchors[i].y)
				away = maxf(away, p.distance_to(anchors[i]))
				prev[i] = p
			assert_eq(view.noah.position if hero else enemy_node.position, root, "Корень стоит в своей клетке")
			if frame == roundi(view.motion.contact * 60.0):
				var hand: WorldView.Motion.Gear = view.motion.hand
				hand._process_modification()
				gap = _gap(hand.main, Vector3.UP * (0.238 if hero else 0.264), enemy_node if hero else view.noah)
		assert_lt(gap, 0.3, view.motion.clip)
		# Ноги ведёт запись (#540): стопа переставляется внутри клетки и возвращается в стойку.
		assert_gt(away, 0.05, "Ноги идут по записи, " + view.motion.clip)
		assert_lt(away, 0.75, view.motion.clip)
		assert_lt(lifted, 0.25, view.motion.clip)
		assert_lt(rush, 0.12, "Стопа не перескакивает, " + view.motion.clip)
		for i: int in 2:
			assert_lt(prev[i].distance_to(anchors[i]), 0.012, view.motion.clip)
		view.motion.stop()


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


func test_throw_recovers_directly_to_knife_idle_between_release_and_last_frame() -> void:
	var fig := _fight("g_cutter", 3).figure
	var player := fig._noah_anim
	var rig := fig._noah_skeleton
	var right := rig.find_bone("RightHand")
	var left := rig.find_bone("LeftHand")
	var hips := rig.find_bone("Hips")
	var chest := rig.find_bone("UpperChest")
	for key: StringName in NoahFigure.HandGear.THROWS:
		for fps: int in [30, 60]:
			WorldView.Motion.ready(player)
			player.advance(.5)
			fig.throw_knife(1.5 if key == &"noah_throw_close" else 3.75,
					"precise" if key == &"noah_throw_precise" else "body", true)
			assert_eq(player.current_animation, String(key))
			var step := 1. / fps
			var release := fig._held_knife.release_time
			var lowest := INF
			var peak := 0.
			var twist := 0.
			var frames := ceili(player.current_animation_length * fps)
			for tick: int in frames + 3:
				var old := rig.get_bone_global_pose(right).origin
				var prev := rig.get_bone_global_pose(chest).basis.get_rotation_quaternion()
				player.advance(step)
				fig.animate(step)
				if tick * step < release + .10:
					continue
				var hand := rig.get_bone_global_pose(right).origin
				var free := rig.get_bone_global_pose(left).origin
				var turn := rig.get_bone_global_pose(chest).basis.get_rotation_quaternion()
				lowest = minf(lowest, maxf(hand.y, free.y) - rig.get_bone_global_pose(hips).origin.y)
				peak = maxf(peak, hand.distance_to(old) * fps)
				twist = maxf(twist, rad_to_deg(prev.angle_to(turn)) * fps)
			# Оба запястья не должны проваливаться к поясу. Измеряем весь
			# возврат, включая смену клипа, а не только совпадение поз в конце.
			assert_gt(lowest, .11, key)
			assert_lt(peak, 2.4, key)
			assert_lt(twist, 270., key)
			assert_eq(player.current_animation, "fight/" + WorldView.Motion.GUARD)


func test_throw_turns_during_windup_and_faces_target_at_release() -> void:
	var view: WorldView = _fight("g_cutter", 3)
	view.face_angle(PI * 0.5)
	view._knife_event = {"target":"g_cutter", "cell":Combat.pos(WorldState.combat, "g_cutter"), "part":"body", "hit":true}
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
		view._knife_event = {"target":"g_cutter", "cell":Combat.pos(WorldState.combat, "g_cutter"), "part":part, "hit":part != "body"}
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
	view._knife_event = {"target":"g_cutter", "cell":Combat.pos(WorldState.combat, "g_cutter"), "part":"precise", "hit":false}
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
