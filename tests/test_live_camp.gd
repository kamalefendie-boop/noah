extends GutTest

const ForestLayer = preload("res://scenes/levels/forest/forest.gd")
const Camp = preload("res://scenes/levels/live_camp.gd")
const Clips = preload("res://scenes/levels/camp_clips.gd")
const LEVEL: PackedScene = preload("res://scenes/levels/live_camp.tscn")


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false
	TestKit.reset()
	Thoughts.clear()


func test_paths_respect_the_painted_map_and_ford() -> void:
	TestKit.reset()
	var layout := Camp.Layout.new()
	ArcData.overlay["map.json"] = layout.terrain
	Grid.build()
	assert_eq(ArcData.map_size(), Vector2i(150, 140))
	assert_true(Grid.in_bush(Vector2i(28,62)))
	assert_true(Grid.is_walkable(Vector2i(28,62)))
	assert_true(Grid.is_walkable(Vector2i(66, 88)))
	assert_false(Grid.is_walkable(Vector2i(55, 82)))
	assert_false(Grid.is_walkable(Vector2i(70, 107)))
	assert_true(Grid.is_walkable(Vector2i(83, 107)))
	assert_false(Grid.is_walkable(Vector2i(69, 88)))
	assert_true(Perception.line_clear(Vector2i(68, 88), Vector2i(72, 88)))
	assert_false(Perception.line_clear(Vector2i(59, 83), Vector2i(50, 83)))
	assert_false(Grid.astar.get_id_path(Vector2i(66, 88), Vector2i(83, 112)).is_empty())
	for id: String in layout.config.stations:
		var at := Vector2i(layout.anchors[id])
		assert_eq(layout.footprint.get(at), id)
		assert_false(Grid.is_walkable(at))
		var goal := layout.approach(id, Vector2i(66, 88))
		assert_true(Grid.is_walkable(goal))
		assert_eq(Rules.dist(goal, at), 1)


func _click(game: Camp, id: String) -> void:
	var point: Vector2 = game.layout.anchors[id]
	var screen := game.camera().unproject_position(Vector3(point.x, .45, point.y))
	game._click(screen, false, "body")
	for tick: int in 60:
		World.step()
		if WorldState.path.is_empty() and World.queue.is_empty():
			break


func test_seen_cutter_stays_visible_during_a_flank_from_the_bush() -> void:
	TestKit.reset()
	var game: Camp = LEVEL.instantiate()
	game.profile = TestKit.run_path("camp_flank/")
	game.layout.config.spawn = [26,63]
	game.layout.config.raid.units.erase("g_archer")
	add_child_autofree(game)
	Clock.running = false
	var view := game.view()
	game.session.config.raid.units.g_cutter = [28,62]
	game.session.config.raid.heading = 0
	game.session._on_station_used("weapon_rack","")
	view.refresh()
	var cutter: Dictionary = view._units.g_cutter
	assert_true(cutter.node.visible)
	var battle := WorldState.combat
	var side := CombatGrid.noah(battle) + Vector2i(1,-2)
	assert_false(Combat.noah_sees_cell(battle,side))
	view._play = [
		{"k":"step","who":"g_cutter","cell":side,"dir":5,"slow":true},
		{"k":"step","who":"g_cutter","cell":CombatGrid.noah(battle) + Vector2i(0,-1),"dir":3,"slow":true},
		{"k":"turn","who":"g_cutter","dir":2,"slow":true}]
	view._play_i = 0
	view._show_pos.g_cutter = side + Vector2i.ONE
	view._show_dir.g_cutter = 4
	view._advance_play(.01)
	assert_true(cutter.node.visible)
	assert_false(cutter.has("sight_fade"))
	assert_false(Combat.noah_sees_cell(battle,side))
	battle.smoke.append([side.x,side.y,2])
	assert_false(view._keeps_melee_contact("g_cutter",side,battle))
	battle.smoke.clear()
	view._play[1].who = "g_archer"
	assert_false(view._keeps_melee_contact("g_cutter",side,battle))
	view._play[1].who = "g_cutter"
	cutter.node.hide()
	view._update_units()
	assert_false(cutter.node.visible)
	cutter.node.show()
	view._advance_play(view.motion.duration)
	assert_true(cutter.node.visible)
	assert_false(cutter.has("sight_fade"))


func test_fatal_hit_preserves_visible_fighters_until_fade_without_revealing_hidden_ones() -> void:
	TestKit.reset()
	var game: Camp = LEVEL.instantiate()
	game.profile = TestKit.run_path("camp_fatal_hit/")
	game.layout.config.spawn = [28,62]
	add_child_autofree(game)
	Clock.running = false
	var view := game.view()
	game.session.config.raid.units.g_cutter = [27,61]
	game.session.config.raid.units.g_archer = [26,64]
	game.session.config.raid.heading = 7
	game.session._on_station_used("weapon_rack","")
	view.refresh()
	var cutter: Node3D = view._units.g_cutter.node
	var archer: Node3D = view._units.g_archer.node
	assert_true(cutter.visible)
	assert_false(archer.visible)
	WorldState.noah_wounds = Combat.NOAH_WOUNDS_MAX
	DeathMark.mark("debug",Vector2i(27,61))
	assert_false(Combat.noah_sees("g_cutter"))
	view.refresh()
	assert_true(cutter.visible)
	assert_false(archer.visible)
	game._show.force_show = true
	LoopManager.resolve_death()
	assert_true(view.held)
	game._show.advance(game._show._fade_end * .95)
	assert_true(cutter.visible)
	assert_false(archer.visible)


func test_falling_body_presses_bushes_until_the_scene_ends() -> void:
	TestKit.reset()
	var game: Camp = LEVEL.instantiate()
	game.profile = TestKit.run_path("camp_bush_fall/")
	game.layout.config.spawn = [28,62]
	add_child_autofree(game)
	Clock.running = false
	var view := game.view()
	var forest := view.get_node("CampBackdrop/Forest") as ForestLayer
	forest._press_foliage(view, .3)
	assert_eq(forest._fall_pressure, 0.)
	view.hold()
	for back: bool in [true, false]:
		view.play_noah_death(back, 1.)
		var player := view.figure._noah_anim
		player.advance(.4)
		player.seek(player.current_animation_length * .96, true)
		forest._press_foliage(view, .05)
		assert_between(forest._fall_pressure, .01, .26)
		forest._press_foliage(view, .3)
		assert_gt(forest._fall_pressure, .9)
		assert_gt(forest.fern_ink.get_shader_parameter("fall_pressure"), .9)
		assert_gt(forest._grass.get_shader_parameter("fall_pressure"), .9)
		assert_eq(forest._grass.get_shader_parameter("fall_head"),forest.bush_ink.get_shader_parameter("fall_head"))
		assert_eq(forest.fern_ink.get_shader_parameter("fall_head"),forest.bush_ink.get_shader_parameter("fall_head"))
		assert_eq(forest.bush_ink.get_shader_parameter("fall_base"), Vector2(28.5,62.5))
		assert_gt(forest.bush_ink.get_shader_parameter("fall_head").distance_to(Vector2(28.5,62.5)), .35)
		forest._press_foliage(null, 1.5)
		assert_eq(forest._fall_pressure, 0.)


func test_bush_pressure_follows_fighters_and_residents_across_handoff() -> void:
	TestKit.reset()
	var game: Camp = LEVEL.instantiate()
	game.profile = TestKit.run_path("camp_bush_actors/")
	game.layout.config.spawn = [28,62]
	add_child_autofree(game)
	Clock.running = false
	var view := game.view()
	var forest := view.get_node("CampBackdrop/Forest") as ForestLayer
	game.session.config.raid.units.g_cutter = [27,61]
	game.session.config.raid.heading = 7
	game.session._on_station_used("weapon_rack","")
	view.refresh()
	forest._process(.4)
	assert_eq(forest._bush_view,1.)
	assert_true(forest._loads.is_empty())
	var cutter: Dictionary = view._units.g_cutter
	var npc: Dictionary = view._people.values()[0]
	npc.node.position = view.noah.position
	npc.node.show()
	for data: Dictionary in [cutter,npc]:
		data.figure.freeze_fall({})
	forest._press_actors(view,.05)
	assert_eq(forest._loads.size(),2)
	view._units.erase("g_cutter")
	view.fallen.entries.append(cutter)
	view.fallen.entries.append(npc)
	forest._press_actors(view,.3)
	assert_eq(forest._loads.size(),2)
	assert_gt(forest._loads[cutter.node.get_instance_id()],.85)
	assert_eq(forest.fern_ink.get_shader_parameter("body_count"),2)
	assert_eq(forest._grass.get_shader_parameter("body_count"),2)
	assert_eq(forest._grass.get_shader_parameter("body_axes"),forest.fern_ink.get_shader_parameter("body_axes"))
	cutter.node.hide()
	forest._press_actors(view,.3)
	assert_eq(forest._loads.size(),1)
	view.fallen.entries.clear()
	view._units.g_cutter = cutter
	forest._press_actors(null,.3)
	assert_eq(forest.bush_ink.get_shader_parameter("body_count"),0)
	assert_eq(forest.fern_ink.get_shader_parameter("body_count"),0)
	assert_eq(forest._grass.get_shader_parameter("body_count"),0)


func test_contact_bends_plants_at_the_visible_target_and_releases() -> void:
	TestKit.reset()
	var game: Camp = LEVEL.instantiate()
	game.profile = TestKit.run_path("camp_plant_hit/")
	add_child_autofree(game)
	Clock.running = false
	var view := game.view()
	var forest := view.get_node("CampBackdrop/Forest") as ForestLayer
	forest._process(.02)
	var at := view.noah.global_position+Vector3.UP
	forest._on_contact("",Combat.NOAH,"miss",at)
	assert_true(forest._impacts.is_empty())
	var actor: Node3D = view._people.values()[0].node
	actor.show()
	actor.global_position = at-Vector3.RIGHT
	var who := str(view._people.keys()[0])
	view.contact_shown.emit(who,Combat.NOAH,"blunt",at)
	forest._advance_impacts(.1)
	assert_eq(forest._impacts.size(),1)
	for mat: ShaderMaterial in [forest._grass,forest.bush_ink,forest.fern_ink,forest.inks[0]]:
		assert_eq(mat.get_shader_parameter("impact_count"),1)
		var points: PackedVector4Array = mat.get_shader_parameter("impact_points")
		assert_eq(Vector2(points[0].x,points[0].y),Vector2(at.x,at.z))
		assert_gt(points[0].w,.4)
		assert_eq(mat.get_shader_parameter("impact_dirs")[0],Vector2.RIGHT)
	forest._advance_impacts(.32)
	assert_lt(forest.bush_ink.get_shader_parameter("impact_points")[0].w,0.)
	forest._advance_impacts(.5)
	assert_eq(forest._grass.get_shader_parameter("impact_count"),0)
	actor.hide()
	forest._on_contact(Combat.NOAH,who,"blood",at)
	assert_true(forest._impacts.is_empty())


func test_single_camera_walk_loot_and_fight() -> void:
	TestKit.reset()
	var game: Camp = LEVEL.instantiate()
	game.profile = TestKit.run_path("live/")
	add_child_autofree(game)
	Clock.running = false
	var view := game.view()
	var stage := view.get_node("CampBackdrop")
	assert_same(stage.get_node("Grass").hero, view.noah)
	assert_same(stage.get_node("Forest").hero, view.noah)
	assert_same(stage.get_node("Floor").camera, game.camera())
	assert_eq(game.find_children("*", "Camera3D", true, false).size(), 1)
	assert_eq(game.camera().size, 7.0)
	assert_true(game.camera().rotation_degrees.is_equal_approx(Vector3(-50, 45, 0)))
	assert_true(view._target.mesh is TorusMesh)
	assert_true(view._stealth.soften_exploration)
	for part: MeshInstance3D in view.get_node("NoahLocator")._dressed:
		assert_false(part.mesh is PlaneMesh)
	assert_eq(WorldState.noah_cell(), Vector2i(66, 88))
	World.advance(4)
	assert_true(WorldState.combat.is_empty())
	var armed := 0
	for person: Dictionary in view._people.values():
		var resident: PersonFigure = person.figure
		if resident != null and resident.equipment != null:
			armed += 1
			assert_false(resident.equipment.visible)
	assert_gt(armed, 0)
	view.inspect_all = false
	view.hover_cell = Vector2i(68, 87)
	game._rest = 2.
	game._update_edge_people()
	assert_true(view.feedback.listeners.is_empty(), "Обычное наведение не выводит прогноз шума")
	_click(game, "big_fire")
	assert_true(WorldState.has_item("supper_bowl"))
	assert_true(WorldState.combat.is_empty())
	_click(game, "weapon_rack")
	assert_same(game.view(), view)
	assert_true(Combat.is_noah_turn())
	view.refresh()
	view._update_people()
	assert_true(view._units.has("g_cutter"))
	assert_true(view._units["g_cutter"].figure.equipment.visible)
	for code: String in view._people:
		var resident: PersonFigure = view._people[code].figure
		if resident != null and resident.equipment != null:
			assert_eq(resident.equipment.visible, WorldState.combat.units.has(code), code)
	game._update_look()
	assert_eq(WorldState.noah_heading, 6)
	assert_true(Combat.can_throw("g_cutter"))
	assert_false(WorldState.combat.get("units", {}).has("g_spear"))
	assert_true(Rules.in_zone(WorldState.noah_cell(), "plaza"))
	game._submit("cthrow:g_cutter,body,hit")
	assert_eq(WorldState.items.knives, 3)
	assert_true(view.is_playing())


func _assert_sample(sk: Skeleton3D, clip: Animation, at: float, bone: String) -> void:
	var track := clip.find_track(NodePath("%GeneralSkeleton:" + bone), Animation.TYPE_ROTATION_3D)
	assert_gte(track, 0, bone)
	if track >= 0:
		var expected := clip.rotation_track_interpolate(track, at).normalized()
		assert_lt(sk.get_bone_pose_rotation(sk.find_bone(bone)).angle_to(expected), .002, bone)


func test_camp_tracks_and_conversation_mask() -> void:
	var sk := Skeleton3D.new()
	add_child_autofree(sk)
	for bone: String in ["Hips", "Spine", "Head", "RightUpperArm", "LeftUpperLeg"]:
		sk.add_bone(bone)
	var player := Clips.new()
	player.bind(sk, 0)
	assert_eq(Clips.DAILY.get_animation_list().size(), 12)
	for mode: String in Clips.CLIP:
		var clip := Clips.DAILY.get_animation(player.action(mode, mode in ["sit", "eat", "drink"]))
		assert_gt(clip.length, 0.)
		var track := clip.get_track_count() - 1
		assert_eq(clip.track_get_type(track), Animation.TYPE_POSITION_3D)
		assert_eq(clip.track_get_path(track), ^"%GeneralSkeleton:Hips")
		for fraction: float in [.15, .61]:
			sk.reset_bone_poses()
			player.time = clip.length * (1. + fraction)
			player.apply(mode, mode in ["sit", "eat", "drink"], 1.)
			_assert_sample(sk, clip, clip.length * fraction, "RightUpperArm")
			assert_true(sk.get_bone_pose_position(0).is_finite())
	for i: int in Clips.SLEEP.size():
		player.bed_slot = i
		var sleep_id := player.action("sleep", false)
		assert_eq(sleep_id, Clips.SLEEP[i])
		var sleep_clip := Clips.DAILY.get_animation(sleep_id)
		player.time = sleep_clip.length * .42
		player.apply("sleep", false, 1.)
		_assert_sample(sk, sleep_clip, player.time, "Head")
		assert_lt(sk.get_bone_pose_position(0).y, .25)
	assert_eq(player.action("drink", false), &"drink")
	assert_eq(player.action("drink", true), &"sip")
	assert_ne(player.action("eat", true), player.action("sit", true))
	for i: int in Clips.GESTURES.size():
		var clip := Clips.MIXAMO.get_animation(Clips.GESTURES[i])
		var leg := sk.find_bone("LeftUpperLeg")
		var stance := Quaternion(Vector3.RIGHT, .4)
		sk.set_bone_pose_rotation(leg, stance)
		player.time = 7. * i + .8
		player.apply("talk", false, 1.)
		_assert_sample(sk, clip, .8, "Head")
		assert_lt(sk.get_bone_pose_rotation(leg).angle_to(stance), .002)


func test_professions_match_workplace_and_phase() -> void:
	const Routine = Camp.CampWorld.Routine
	assert_eq(Routine.job("cook","campfire"), "cook")
	assert_eq(Routine.job("cook","kitchen_tent"), "knead")
	assert_eq(Routine.job("help","kitchen_tent",.5), "prepare")
	assert_eq(Routine.job("help","kitchen_tent",.9), "scrub")
	assert_eq(Routine.job("heal","",.2), "grind")
	assert_eq(Routine.job("heal","",.6), "remedy")
	assert_eq(Routine.job("report"), "explain")
	var sk := Skeleton3D.new()
	add_child_autofree(sk)
	for bone: String in ["Hips", "LeftUpperLeg", "RightUpperArm", "LeftHand"]:
		sk.add_bone(bone)
	var player := Clips.new()
	player.bind(sk, 0)
	for mode: String in ["knead","scrub","grind","explain"]:
		var clip := Clips.JOBS.get_animation(player.action(mode,false))
		assert_true(clip.get_meta("source").begins_with("A_"))
		var leg := sk.find_bone("LeftUpperLeg")
		var stance := Quaternion(Vector3.RIGHT, .35)
		sk.set_bone_pose_rotation(leg,stance)
		player.time = clip.length * 1.37
		player.apply(mode,false,1.)
		_assert_sample(sk,clip,clip.length*.37,"RightUpperArm")
		if mode == "explain":
			assert_lt(sk.get_bone_pose_rotation(leg).angle_to(stance), .002)
		for i: int in clip.get_track_count()-1:
			assert_lt(clip.track_get_key_value(i,0).angle_to(clip.track_get_key_value(i,clip.track_get_key_count(i)-1)),.002)


func test_work_tools_follow_hands_and_clear_for_combat() -> void:
	TestKit.reset()
	var actor := Node3D.new()
	add_child_autofree(actor)
	var figure := PersonFigure.new()
	assert_true(figure.build_model(actor,"agnes_2"))
	var sk := figure.skeleton
	var routine := Camp.CampWorld.Routine.new()
	routine.attach(sk,0)
	var npc := {"x":0,"y":0,"out":"","activity":"cook","path":[],"goto":[]}
	var row := {"zone":"kitchen_tent","from":WorldState.step-9,"to":WorldState.step+1}
	Clock.paused = false
	for activity: String in ["cook","help","heal","report"]:
		npc.activity = activity
		if activity == "heal":
			row.from = WorldState.step
		for i: int in 2:
			routine.update({"node":actor},npc,row,{},Vector2.ZERO,1.)
		assert_true(routine.active)
		assert_true(routine.props.visible)
		var clip := Clips.JOBS.get_animation(routine.mode)
		for i: int in 15:
			sk.reset_bone_poses()
			routine.clips.time = clip.length*i/15.
			routine._process_modification()
			var tool := routine.props.hand_tool
			assert_true(tool.transform.is_finite())
			if activity == "heal":
				assert_lt(tool.position.distance_to(routine._grip(sk,"Right")),.025)
			if activity == "help":
				assert_almost_eq(tool.position.y,routine.props.height+.014,.002)
	WorldState.combat = {"units":{}}
	routine.update({"node":actor},npc,row,{},Vector2.ZERO,0.)
	assert_false(routine.active)
	assert_false(routine.props.visible)
	WorldState.combat = {}


func test_meals_work_and_beds_follow_the_clock() -> void:
	TestKit.reset()
	var game: Camp = LEVEL.instantiate()
	game.profile = TestKit.run_path("household/")
	add_child_autofree(game)
	Clock.running = false
	Clock.paused = false
	var view := game.view() as Camp.CampWorld
	assert_eq(view.routines.size(), Schedules.codes.size())
	var occupied := {}
	var observed := {}
	for time: String in ["d2 10:30","d2 12:28","d2 19:30","d2 23:40"]:
		game.layout.config.start = time
		game.session._place_party()
		occupied.clear()
		view._update_people(1.)
		view._update_people(1.)
		for code: String in view.routines:
			var motion := view.routines[code]
			var person: Dictionary = view._people[code]
			var cell := WorldState.person_cell(code)
			if not motion.active:
				continue
			observed[motion.mode] = true
			assert_true(motion.props.visible)
			if motion.mode == "sleep" or motion.seated:
				assert_false(occupied.has(person.node.position))
				occupied[person.node.position] = true
				if motion.mode == "sleep":
					assert_true(view.beds.has(cell))
					assert_true(person.node.position.is_equal_approx(view.beds[cell].origin))
				else:
					assert_true(motion.seated)
			if motion.mode == "sit":
				var reader: Skeleton3D = person.figure.skeleton
				var head := reader.find_bone("Head")
				var reading := Clips.DAILY.get_animation("read")
				var start_time: float = motion.clips.time
				var downward := 0.
				for i: int in 12:
					reader.reset_bone_poses()
					motion.clips.time = reading.length * i / 12.
					motion.clips.apply("sit", true, motion.size)
					var facing := reader.get_bone_global_pose(head).basis * reader.get_bone_global_rest(head).basis.inverse()
					downward -= facing.z.y
				# Глаза могут отрываться от книги, но средний наклон головы направлен вниз.
				assert_gt(downward / 12., .20)
				motion.clips.time = start_time
				reader.reset_bone_poses()
			if motion.mode == "cook":
				person.node.show()
				motion._process_modification()
				var stir := Clips.DAILY.get_animation("stir")
				_assert_sample(person.figure.skeleton, stir, fmod(motion.clips.time, stir.length), "RightUpperArm")
				person.figure.skeleton.reset_bone_poses()
			if motion.mode == "eat":
				assert_true(motion.seated)
				var sk: Skeleton3D = person.figure.skeleton
				person.node.show()
				motion._process_modification()
				var hips := motion.Pose.point(sk,"Hips")
				assert_almost_eq(hips.y,.52+.105*motion.size,.01)
				var tip := motion.props.hand_tool.position
				motion.phase += 1.8
				sk.reset_bone_poses()
				motion._process_modification()
				assert_gt(tip.distance_to(motion.props.hand_tool.position),.005)
				sk.reset_bone_poses()
	for activity: String in ["eat","cook","desk","sit","sleep"]:
		assert_true(observed.has(activity),activity)


func test_residents_can_reach_all_places_and_change_shifts() -> void:
	TestKit.reset()
	var session := Camp.Session.new()
	session.prepare(TestKit.run_path("routines/"))
	session.start()
	assert_eq(World.data_errors, [])
	var source: Dictionary = ArcData.load_json(session.roster.source + "schedules.json")
	assert_eq(Schedules.codes.size(), 13)
	var initial := {}
	for code: String in Schedules.codes:
		initial[code] = WorldState.person_cell(code)
	# Расстановка не должна зависеть от занятых клеток предыдущего дня.
	for i: int in Schedules.codes.size():
		var other: Vector2i = initial[Schedules.codes[(i + 1) % Schedules.codes.size()]]
		WorldState.npcs[Schedules.codes[i]].x = other.x
		WorldState.npcs[Schedules.codes[i]].y = other.y
	session.roster.settle()
	for code: String in Schedules.codes:
		assert_eq(WorldState.person_cell(code), initial[code])
		assert_eq(Schedules.entries[code].size(), source[code].size())
		assert_eq(WorldState.npcs[code].out, "")
	for zone: String in Schedules.spots:
		for cell: Vector2i in Schedules.spots[zone]:
			assert_true(Rules.in_zone(cell, zone), zone)
			assert_false(Grid.astar.get_id_path(WorldState.noah_cell(), cell).is_empty(), zone)
	var moved := {}
	var slept := {}
	var changed := {}
	var blocked := 0
	var doubled := 0
	var missing := 0
	var late := 0
	var since := {}
	for step: int in range(WorldState.step, WorldState.step + Clock.STEPS_PER_DAY):
		WorldState.step = step
		Schedules.on_step(step)
		Occupancy.separate()
		var occupied := {WorldState.noah_cell(): true}
		for code: String in Schedules.codes:
			var npc: Dictionary = WorldState.npcs[code]
			var cell := WorldState.person_cell(code)
			if not Grid.is_walkable(cell):
				blocked += 1
			if occupied.has(cell):
				doubled += 1
			occupied[cell] = true
			if npc.activity == "sleep" and npc.states.awake == 0:
				slept[code] = true
			if npc.entry < 0:
				continue
			var row: Dictionary = Schedules.entries[code][npc.entry]
			if changed.get(code, -1) != npc.entry:
				changed[code] = npc.entry
				since[code] = step
			if not npc.path.is_empty():
				moved[code] = true
				# Последний шаг не в счёт: спящую у прохода потеснили, и она возвращается на свою лежанку (#506).
				if npc.path.size() > 1 and step - since[code] > 45 * Clock.STEPS_PER_MINUTE:
					late += 1
			elif row.zone != Schedules.AT_NOAH and not Rules.in_zone(cell, row.zone):
				missing += 1
	assert_eq(blocked, 0)
	assert_eq(doubled, 0)
	assert_eq(missing, 0)
	assert_eq(late, 0)
	assert_eq(moved.size(), Schedules.codes.size())
	assert_gt(slept.size(), 0)


func test_fighters_share_fill_without_revealing_hidden_meshes() -> void:
	var model := Node3D.new()
	add_child_autofree(model)
	for layer: int in [1,0,8]:
		var part := MeshInstance3D.new()
		model.add_child(part)
		part.layers = layer
	var camp_world := preload("res://scenes/levels/camp_world.gd")
	camp_world.light_fighter(model, 1 << 19)
	assert_eq((model.get_child(0) as MeshInstance3D).layers, 1 | (1 << 19))
	assert_eq((model.get_child(1) as MeshInstance3D).layers, 0)
	assert_eq((model.get_child(2) as MeshInstance3D).layers, 8)


func test_evening_fill_warms_the_figure_without_touching_other_layers() -> void:
	TestKit.reset()
	var camp_world := preload("res://scenes/levels/camp_world.gd")
	var fill := DirectionalLight3D.new()
	add_child_autofree(fill)
	fill.light_cull_mask = 1 << 19
	fill.rotation_degrees = Vector3(-28,56,0)
	camp_world.set_fill(fill, Clock.time_to_step(2,13,0))
	var day := fill.light_energy
	assert_eq(fill.light_color, Color.WHITE)
	camp_world.set_fill(fill, Clock.time_to_step(2,23,0))
	assert_gt(fill.light_energy, day)
	assert_gt(fill.light_color.r, fill.light_color.b)
	assert_gt(fill.rotation_degrees.x, -28.)
	assert_eq(fill.light_cull_mask, 1 << 19)
	camp_world.set_fill(fill, Clock.time_to_step(2,13,0))
	assert_almost_eq(fill.light_energy, day, .001)
	assert_eq(fill.light_color, Color.WHITE)


func test_strap_is_only_for_lia_in_pias_outfit() -> void:
	var camp_world := preload("res://scenes/levels/camp_world.gd")
	var model := Node3D.new()
	add_child_autofree(model)
	var cloth := ShaderMaterial.new()
	cloth.shader = preload("res://company/print.gdshader")
	cloth.set_shader_parameter("baldric", 0.)
	model.set_meta(&"field_material", cloth)
	camp_world.camp_strap(model, "pia", "pia")
	camp_world.camp_strap(model, "lia", "agnes_2")
	assert_eq(cloth.get_shader_parameter("baldric"), 0.)
	camp_world.camp_strap(model, "lia", "pia")
	assert_eq(cloth.get_shader_parameter("baldric"), 1.)
