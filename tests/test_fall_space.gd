extends GutTest
## Синтетическая площадка, без зависимости от расположения декораций арки.
const CELL: Vector2i = Vector2i(4, 4)
var _previous: AStarGrid2D
var _previous_map: Dictionary
var _had_overlay: bool
var _root: Node3D
var _fighter: PersonFigure


func before_each() -> void:
	_previous_map = ArcData.map()
	_had_overlay = ArcData.overlay.has("map.json")
	ArcData.overlay["map.json"] = {"width":9, "height":9, "props":[]}
	_previous = Grid.astar
	Grid.astar = AStarGrid2D.new()
	Grid.astar.region = Rect2i(0, 0, 9, 9)
	Grid.astar.update()
	_root = Node3D.new()
	add_child_autofree(_root)
	_root.position = WorldView.cell_center(CELL)
	_fighter = PersonFigure.new()
	assert_true(_fighter.build_model(_root, "goblin"))


func after_each() -> void:
	Grid.astar = _previous
	ArcData.overlay["map.json"] = _previous_map
	ArcData.map()
	if not _had_overlay:
		ArcData.overlay.erase("map.json")


func _sample(t: float) -> void:
	var player: AnimationPlayer = _fighter._anim
	player.seek(t * player.current_animation_length, true)
	_fighter.fall._process_modification()
	_fighter.fall.space._process_modification()


func test_landing_uses_fall_direction_and_repeats_on_reload() -> void:
	var space: PersonFigure.FallPose.Space = _fighter.fall.space
	var poses: Dictionary = {}
	for side: int in [0, 1, 2, 3, 4, 5, 6, 7]:
		var record: Dictionary = {"x":4, "y":4, "impact_side":side, "impact":"knife"}
		space.reset()
		_fighter.freeze_fall(record)
		var rag := space.ragdoll
		for i: int in rag.STEPS:
			rag._step()
		assert_false(rag.rest_pose.is_empty())
		poses[rag.rest_pose] = true
		var pose: String = rag.rest_pose
		var points: Array[Vector3] = rag._point.duplicate()
		space.reset()
		_fighter.freeze_fall(record)
		rag._process_modification_with_delta(1./60.)
		assert_eq(rag.rest_pose, pose)
		assert_eq(rag._point, points)
	assert_gte(poses.size(), 3)


func test_impact_changes_fall_and_rest_without_randomness_on_load() -> void:
	var space := _fighter.fall.space
	var clips := {}
	var poses := {}
	for entry: Array in [["knife",0],["knife",2],["knife",3],["knife",4],["arrow",0],["heavy",0]]:
		var record := {"x":4, "y":4, "kind":"goblin", "impact":entry[0], "impact_side":entry[1]}
		space.reset()
		_fighter.freeze_fall(record)
		space.ragdoll._process_modification_with_delta(1./60.)
		var clip := _fighter.current_anim()
		var pose := space.ragdoll.rest_pose
		assert_false(pose.is_empty())
		clips[clip] = true
		poses[pose] = true
		var points := space.ragdoll._point.duplicate()
		space.reset()
		_fighter.freeze_fall(JSON.parse_string(JSON.stringify(record)))
		space.ragdoll._process_modification_with_delta(1./60.)
		assert_eq(_fighter.current_anim(), clip)
		assert_eq(space.ragdoll._point, points)
	assert_eq(clips.size(), 6)
	assert_gte(poses.size(), 3)


func test_open_ground_preserves_clip_and_wall_beyond_feet_does_not_stop_fall() -> void:
	var record: Dictionary = {"x":4, "y":4, "impact_side":0, "impact":"heavy"}
	_fighter.freeze_fall(record)
	assert_false(_fighter.fall.space.active)
	assert_eq(_fighter.current_anim(), PersonFigure.FallPose.HEAVY)
	Grid.astar.set_point_solid(CELL + Vector2i.DOWN, true)
	_fighter.freeze_fall(record)
	assert_false(_fighter.fall.space.compact)
	assert_eq(_fighter.current_anim(), PersonFigure.FallPose.HEAVY)


func test_wall_corner_and_passage_clear_the_skeleton_during_both_falls() -> void:
	var space: PersonFigure.FallPose.Space = _fighter.fall.space
	var sk: Skeleton3D = _fighter.skeleton
	for wall: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.LEFT]:
		Grid.astar.set_point_solid(CELL + wall, true)
		for side: int in [0, 4]:
			_root.rotation.y = PI if side == 4 else 0.0
			_fighter.freeze_fall({"x":4, "y":4, "impact_side":side})
			assert_true(space.compact)
			var worst: float = 0.0
			var lowest_knee: float = INF
			for frame: int in 31:
				_sample(float(frame) / 30.0)
				for id: int in space._bones:
					var p: Vector3 = sk.global_basis * sk.get_bone_global_pose(id).origin
					var edge: float = 0.5 - space._bones[id]
					worst = maxf(worst, -p.z - edge)
					if wall != Vector2i.UP:
						worst = maxf(worst, p.x - edge)
					if wall == Vector2i.LEFT:
						worst = maxf(worst, -p.x - edge)
				for leg: String in ["RightLowerLeg", "LeftLowerLeg"]:
					lowest_knee = minf(lowest_knee, sk.get_bone_global_pose(sk.find_bone(leg)).origin.y)
			assert_lt(worst, 0.001)
			assert_gt(lowest_knee, 0.0)
			var head: int = sk.find_bone("Head")
			var gaze: Basis = sk.get_bone_global_pose(head).basis * sk.get_bone_global_rest(head).basis.inverse()
			assert_lt(gaze.z.y, -0.75)


func test_wall_pose_is_same_after_reload_and_pick_target_is_at_body() -> void:
	Grid.astar.set_point_solid(CELL + Vector2i.UP, true)
	var record: Dictionary = {"x":4, "y":4, "impact_side":0, "impact":"arrow"}
	var sk: Skeleton3D = _fighter.skeleton
	var head: int = sk.find_bone("Head")
	var duration: float = _fighter.begin_fall(record)
	_fighter._anim.advance(duration + 0.1)
	_sample(1.0)
	var final: Vector3 = sk.get_bone_global_pose(head).origin
	_fighter.freeze_fall(JSON.parse_string(JSON.stringify(record)))
	_sample(1.0)
	assert_lt(final.distance_to(sk.get_bone_global_pose(head).origin), 0.001)
	var body: MeshInstance3D = MeshInstance3D.new()
	_root.add_child(body)
	body.mesh = CapsuleMesh.new()
	WorldView.FallenView.align_body(body, _fighter)
	assert_lt(body.position.distance_to(final), 0.45)
	assert_lt((body.mesh as CapsuleMesh).height, 1.0)


func test_trunk_is_narrower_than_wall_and_does_not_move_actor_cell() -> void:
	ArcData.overlay["map.json"] = {"width":9, "height":9, "props":[{"x":4, "y":3, "kind":"tree"}]}
	Grid.astar.set_point_solid(CELL + Vector2i.UP, true)
	_fighter.freeze_fall({"x":4, "y":4, "impact_side":0})
	_sample(1.0)
	var space: PersonFigure.FallPose.Space = _fighter.fall.space
	assert_true(space.compact)
	assert_almost_eq(space.bounds.position.y, -0.65, 0.001)
	assert_lt(space.support_offset.z, -0.18)
	assert_eq(_root.position, WorldView.cell_center(CELL))


func test_noah_uses_the_same_wall_and_offscreen_silhouette_ignores_map() -> void:
	Grid.astar.set_point_solid(CELL + Vector2i.UP, true)
	var node: Node3D = Node3D.new()
	add_child_autofree(node)
	node.position = WorldView.cell_center(CELL)
	var fig: NoahFigure = NoahFigure.new()
	fig.build(node, StandardMaterial3D.new(), StandardMaterial3D.new())
	fig.play_noah_death(true)
	assert_true(fig._fall_space.compact)
	fig.play_noah_death(true, 1.0, 0.0, false)
	assert_false(fig._fall_space.active)


func test_six_falls_keep_real_time_through_contact_and_finish_outside_turn() -> void:
	var cases: Array[Dictionary] = [
		{"impact":"knife"}, {"impact_side":4}, {"impact":"heavy"}, {"impact":"arrow"},
		{"impact":"knife", "kind":"goblin"}, {"impact_side":3, "kind":"human"},
	]
	var clips := {}
	for record: Dictionary in cases:
		record.merge({"x":4, "y":4})
		var fall := _fighter.fall
		for fps: int in [30, 60]:
			fall.space.reset()
			# Каждый удар начинается из стойки. Прямой seek() не продвигает
			# смешивание и оставляет вклад предыдущего лежащего тела.
			var mixer := _fighter._anim
			mixer.play(NoahFigure.ANIM_IDLE, 0.0)
			mixer.advance(.5)
			var duration: float = _fighter.begin_fall(record)
			var rag := fall.space.ragdoll
			clips[fall.clip_name] = true
			assert_true(rag.active)
			assert_between(duration, 1.5, 2.5)
			assert_lt(fall.blocking_time(), duration - .25)
			var max_steps: int = 0
			var at_release: int = 0
			var touchdown: float = INF
			var chest := _fighter.skeleton.find_bone("UpperChest")
			for tick: int in range(1, ceili(duration * fps) + 1):
				var elapsed := float(tick) / fps
				var previous := rag.frame
				_fighter.skeleton.reset_bone_poses()
				mixer.advance(1.0 / fps)
				fall._process_modification()
				fall.space._process_modification()
				rag._process_modification_with_delta(1.0 / fps)
				if touchdown == INF and _fighter.skeleton.get_bone_global_pose(chest).origin.y < .33:
					touchdown = elapsed
				max_steps = maxi(max_steps, rag.frame - previous)
				if elapsed <= fall.blocking_time():
					at_release = rag.frame
			assert_lte(max_steps, roundi(60.0 / fps), "нет ускорения у земли")
			gut.p("%s при %d кадрах/с, касание %.3f с" % [fall.clip_name, fps, touchdown])
			assert_between(touchdown, .50, fall.blocking_time(), "корпус у земли до передачи хода")
			assert_between(at_release, 36, 52, "руки и ноги ещё оседают")
			assert_eq(rag.frame, rag.STEPS)
	assert_eq(clips.size(), 6)


func test_ragdoll_loses_support_settles_and_rebuilds_after_load() -> void:
	Grid.astar.set_point_solid(CELL + Vector2i.UP, true)
	var record: Dictionary = {"x":4, "y":4, "impact_side":0, "impact":"knife"}
	_fighter.begin_fall(record)
	var rag: PersonFigure.FallPose.Space.Ragdoll = _fighter.fall.space.ragdoll
	var gear: PersonFigure.Gear = _fighter.skeleton.get_node("Equipment")
	var first: Vector3 = rag._point[0]
	var breach: float = 0.0
	for tick: int in range(1, 61):
		_sample(tick / 60.0)
		rag._process_modification_with_delta(1.0 / 60.0)
		gear._process_modification()
		var box: AABB = gear.main.global_transform * gear._drop._boxes[gear.main]
		breach = maxf(breach, maxf(-box.position.y, _root.position.z + rag.bounds.position.y - box.position.z))
		for p: Vector3 in rag._point:
			breach = maxf(breach, maxf(-p.y, rag.bounds.position.y - p.z))
	assert_lt(breach, 0.001)
	assert_lt(rag._point[0].y, first.y - 0.4)
	_fighter.freeze_fall(record)
	for tick: int in 24:
		rag._process_modification_with_delta(1.0 / 60.0)
	assert_eq(rag.frame, rag.STEPS)
	assert_lt(rag._point[1].y, 0.24)
	var final: Array[Vector3] = rag._point.duplicate()
	_fighter.fall.space.reset()
	_fighter.freeze_fall(record)
	rag._process_modification_with_delta(1.0 / 60.0)
	assert_eq(rag._point, final)
	var body: MeshInstance3D = MeshInstance3D.new()
	_root.add_child(body)
	body.mesh = CapsuleMesh.new()
	WorldView.FallenView.align_body(body, _fighter)
	assert_lt(body.position.distance_to(final[0]), 0.4)


func test_contact_is_local_to_fallen_character_and_resets() -> void:
	_fighter.freeze_fall({"x":4, "y":4, "impact_side":0})
	var rag: PersonFigure.FallPose.Space.Ragdoll = _fighter.fall.space.ragdoll
	assert_true(rag.active)
	assert_gt(rag.contact._saved.size(), 0)
	var entry: Dictionary = rag.contact._saved.front()
	assert_true(entry.mesh.get_active_material(entry.slot) is ShaderMaterial)
	_fighter.animate(0.1, false)
	assert_false(rag.active)
	assert_eq(entry.mesh.get_surface_override_material(entry.slot), entry.previous)


func test_rigid_equipment_respects_floor_and_narrow_passage_without_scaling() -> void:
	var room: Rect2 = Rect2(-0.41, -1.5, 0.82, 3.0)
	for size: Vector3 in [Vector3(0.04, 2.232, 0.076), Vector3(0.04, 1.21, 0.25),
			Vector3(0.71, 0.87, 0.20), Vector3(0.03, 0.38, 0.05)]:
		var shape: AABB = AABB(-size * 0.5, size)
		for angle: int in 12:
			var pose: Transform3D = Transform3D(Basis(Vector3.BACK, PI * angle / 12.0), Vector3(0.3, 0.03, -1.42))
			var result: Transform3D = PersonFigure.Gear.Drop.fit(pose, shape, room, 0.005)
			var extent: AABB = result * shape
			assert_true(result.basis.get_scale().is_equal_approx(Vector3.ONE))
			assert_gt(extent.position.y, 0.004)
			assert_true(room.grow(0.001).encloses(Rect2(extent.position.x, extent.position.z, extent.size.x, extent.size.z)))


func test_knight_slides_along_dead_end_and_drops_shield() -> void:
	for wall: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
		Grid.astar.set_point_solid(CELL + wall, true)
	var knight: PersonFigure = PersonFigure.new()
	var root: Node3D = Node3D.new()
	_root.add_child(root)
	assert_true(knight.build_model(root, "knight"))
	knight.freeze_fall({"x":4, "y":4, "impact_side":0})
	var rag: PersonFigure.FallPose.Space.Ragdoll = knight.fall.space.ragdoll
	rag._process_modification_with_delta(1.0 / 60.0)
	assert_lt(rag._point[1].y, 0.26)
	assert_gt(rag._point[0].z - rag._point[1].z, 0.25)
	var gear: PersonFigure.Gear = knight.skeleton.get_node("Equipment")
	gear._process_modification()
	for item: Node3D in [gear.main, gear.offhand]:
		var extent: AABB = item.global_transform * gear._drop._boxes[item]
		assert_almost_eq(extent.position.y, 0.005, 0.001)
		assert_gt(extent.position.x, root.global_position.x + rag.bounds.position.x)
		assert_lt(extent.end.x, root.global_position.x + rag.bounds.end.x)


func test_long_gear_lands_outside_the_hem_when_hips_slide() -> void:
	for key: String in ["knight", "goblin_archer", "spearman", "goblin_chief"]:
		var fighter: PersonFigure = PersonFigure.new()
		var root: Node3D = Node3D.new()
		_root.add_child(root)
		assert_true(fighter.build_model(root, key))
		fighter.freeze_fall({"x":4, "y":4, "impact_side":0})
		var rag: PersonFigure.FallPose.Space.Ragdoll = fighter.fall.space.ragdoll
		rag._process_modification_with_delta(1.0 / 60.0)
		var gear: PersonFigure.Gear = fighter.skeleton.get_node("Equipment")
		gear._process_modification()
		var hip: Vector3 = root.global_position + rag._point[0]
		for item: Node3D in [gear.main, gear.offhand]:
			if item == null:
				continue
			var extent: AABB = item.global_transform * gear._drop._boxes[item]
			var gap: float = maxf(extent.position.x - hip.x, hip.x - extent.end.x)
			assert_gt(gap, 0.28, key)
			for foot: String in ["LeftFoot", "RightFoot"]:
				var ankle: Vector3 = root.global_position + rag._point[rag.JOINTS.find(foot)]
				assert_false(extent.grow(0.08).has_point(ankle), key + " " + foot)


## Проверяем именно итоговую позу после рэгдолла и поправок оружия.
## Одной проверки длины недостаточно — кость может повернуться назад.
func _check_joints(sk: Skeleton3D) -> Vector4:
	var worst: Vector4 = Vector4.ZERO
	for side: String in ["Left", "Right"]:
		for arm: bool in [true, false]:
			var a: int = sk.find_bone(side + ("UpperArm" if arm else "UpperLeg"))
			var b: int = sk.find_bone(side + ("LowerArm" if arm else "LowerLeg"))
			var c: int = sk.find_bone(side + ("Hand" if arm else "Foot"))
			var upper: Transform3D = sk.get_bone_global_pose(a)
			var lower: Vector3 = sk.get_bone_global_pose(b).origin
			var tip: Vector3 = sk.get_bone_global_pose(c).origin
			var frame: Basis = upper.basis * sk.get_bone_global_rest(a).basis.inverse()
			var along: Vector3 = (lower - upper.origin).normalized()
			var flex: Vector3 = (frame.z if arm else -frame.z).slide(along).normalized()
			var shin: Vector3 = (tip - lower).normalized()
			var angle: float = rad_to_deg(atan2(shin.dot(flex), shin.dot(along)))
			worst.x = maxf(worst.x, absf(shin.dot(along.cross(flex))))
			worst.y = maxf(worst.y, maxf(-angle, angle - (143.0 if arm else 136.0)))
			var neutral: Quaternion = sk.get_bone_rest(c).basis.get_rotation_quaternion()
			var twist: float = rad_to_deg(neutral.angle_to(sk.get_bone_pose_rotation(c)))
			worst.z = maxf(worst.z, twist - (38.0 if arm else 43.0))
			var original: float = sk.get_bone_rest(c).origin.length()
			worst.w = maxf(worst.w, absf(lower.distance_to(tip) - original))
	return worst


func _support_height(sk: Skeleton3D) -> float:
	var lowest: float = INF
	for side: String in ["Left", "Right"]:
		for part: String in ["LowerLeg", "Foot", "Toes", "LowerArm", "Hand"]:
			var joint: int = sk.find_bone(side + part)
			lowest = minf(lowest, sk.to_global(sk.get_bone_global_pose(joint).origin).y)
	return lowest


## Лежащая на пятке стопа может быть поднята носком вверх и наоборот.
## Допускаем толщину ладони, обуви и небольшой зазор у поверхности.
func _check_ground_contact(sk: Skeleton3D, label: String = "") -> void:
	for side: String in ["Left", "Right"]:
		var wrist: float = sk.to_global(sk.get_bone_global_pose(sk.find_bone(side + "Hand")).origin).y
		var palm: float = sk.to_global(sk.get_bone_global_pose(sk.find_bone(side + "MiddleProximal")).origin).y
		var heel: float = sk.to_global(sk.get_bone_global_pose(sk.find_bone(side + "Foot")).origin).y
		var toes: float = sk.to_global(sk.get_bone_global_pose(sk.find_bone(side + "Toes")).origin).y
		assert_lt(minf(wrist - 0.043, palm - 0.023), 0.02, label + side + " кисть без опоры")
		assert_lt(minf(heel - 0.065, toes - 0.028), 0.02, label + side + " стопа без опоры")
		assert_gte(minf(palm, toes), 0.0, side + " ниже пола")


func test_joint_axes_through_impact_collapse_and_rest() -> void:
	for key: String in ["goblin", "goblin_archer", "spearman", "knight", "sivy"]:
		var fighter: PersonFigure = PersonFigure.new()
		var root: Node3D = Node3D.new()
		_root.add_child(root)
		assert_true(fighter.build_model(root, key))
		var sk: Skeleton3D = fighter.skeleton
		var gear: PersonFigure.Gear = sk.get_node("Equipment")
		var space: PersonFigure.FallPose.Space = fighter.fall.space
		var worst: Vector4 = Vector4.ZERO
		var lowest: float = INF
		# Прямой удар, потеря опоры и попадание сзади по диагонали.
		for i: int in 8:
			space.reset()
			for wall: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
				Grid.astar.set_point_solid(CELL + wall, i in [1,2,3,4] or (i == 7 and wall == Vector2i.UP))
			root.rotation.y = PI if i == 1 else 0.0
			var record := {"x":4, "y":4, "impact_side":[0,4,1,7,0,0,5,1][i],
					"impact":["knife","knife","heavy","arrow","knife","knife","knife","heavy"][i]}
			if i >= 5:
				record.kind = "goblin" if key.begins_with("goblin") else "human"
			var duration := fighter.begin_fall(record)
			var player: AnimationPlayer = fighter._anim
			for tick: int in (ceili(duration * 60) + 24):
				sk.reset_bone_poses()
				player.seek(minf(1.0, tick / (duration * 60)) * player.current_animation_length, true)
				fighter.fall._process_modification()
				space._process_modification()
				space.ragdoll._process_modification_with_delta(1.0 / 60.0)
				gear._process_modification()
				worst = worst.max(_check_joints(sk))
				lowest = minf(lowest, _support_height(sk))
			assert_eq(space.ragdoll.frame, space.ragdoll.STEPS)
			_check_ground_contact(sk, "%s/%d " % [key, i])
		assert_gte(lowest, -0.0001, key + " опора")
		assert_lt(worst.x, 0.0001, key + " боковой сгиб")
		assert_lt(worst.y, 0.01, key + " обратный и чрезмерный сгиб")
		assert_lt(worst.z, 0.01, key + " стопа и кисть")
		assert_lt(worst.w, 0.0001, key + " длина")


func _noah() -> NoahFigure:
	var model: NoahFigure = NoahFigure.new()
	var root: Node3D = Node3D.new()
	_root.add_child(root)
	model.build(root, StandardMaterial3D.new(), StandardMaterial3D.new())
	return model


## У стены или в проходе записи не поместиться: тело Ноя, как у всех, укладывает физика.
func test_noah_death_respects_hinges_in_both_directions() -> void:
	for wall: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		Grid.astar.set_point_solid(CELL + wall * 2)
	var model: NoahFigure = _noah()
	var sk: Skeleton3D = model._noah_skeleton
	var player: AnimationPlayer = model._noah_anim
	var worst: Vector4 = Vector4.ZERO
	var lowest: float = INF
	for back: bool in [true, false]:
		Grid.astar.set_point_solid(CELL + (Vector2i.UP if back else Vector2i.DOWN))
		model.restart_memory()
		var duration: float = model.play_noah_death(back)
		assert_false(model._recorded, "запись не помещается")
		assert_false(model._fall_floor.active)
		assert_eq(model.landing, NoahFigure.LAID)
		var touchdown := INF
		for tick: int in (ceili(duration * 60) + 24):
			sk.reset_bone_poses()
			player.seek(minf(duration, tick / 60.0), true)
			model._fall_space._process_modification()
			model._fall_space.ragdoll._process_modification_with_delta(1.0 / 60.0)
			if touchdown == INF and sk.get_bone_global_pose(sk.find_bone("UpperChest")).origin.y < .33:
				touchdown = tick / 60.0
			worst = worst.max(_check_joints(sk))
			lowest = minf(lowest, _support_height(sk))
		gut.p("Касание Ноя у стены %.3f с, назад=%s" % [touchdown, back])
		assert_almost_eq(touchdown, model.landing, .10)
		_check_ground_contact(sk)
	assert_gte(lowest, -0.0001)
	assert_lt(worst.x, 0.0001)
	assert_lt(worst.y, 0.01)
	assert_lt(worst.z, 0.01)
	assert_lt(worst.w, 0.0001)


## На свободном месте — чистая запись (решение автора 24.12.2026, #617): тело не подбрасывает и не держит в воздухе,
## руки не уходят под землю, у лежащего ничего не двигается.
func test_noah_recorded_death_never_jumps_hangs_or_moves_when_down() -> void:
	var model: NoahFigure = _noah()
	var sk: Skeleton3D = model._noah_skeleton
	var player: AnimationPlayer = model._noah_anim
	for back: bool in [true, false]:
		model.restart_memory()
		var duration: float = model.play_noah_death(back)
		assert_true(model._recorded, "запись помещается")
		assert_true(model._fall_floor.active)
		assert_false(model._fall_space.ragdoll.active, "физики нет")
		assert_between(model.landing, 0.9, 1.25, "касание земли — по записи")
		var hips: float = sk.get_bone_global_pose(sk.find_bone("Hips")).origin.y
		var still: Dictionary = {}
		for tick: int in ceili(duration * 60):
			sk.reset_bone_poses()
			player.seek(minf(duration, tick / 60.0), true)
			model._fall_floor._process_modification()
			var lowest: float = _support_height(sk)
			assert_lt(lowest, 0.09, "назад %s, кадр %d: не висит" % [back, tick])
			assert_gt(lowest, -0.012, "назад %s, кадр %d: не под землёй" % [back, tick])
			var now: float = sk.get_bone_global_pose(sk.find_bone("Hips")).origin.y
			assert_lt(now, hips + 0.05, "назад %s, кадр %d: не подпрыгивает" % [back, tick])
			hips = minf(hips, now)
			if tick / 60.0 < model.landing + 0.7:
				continue
			for bone: String in ["LeftHand", "RightHand", "LeftFoot", "RightFoot"]:
				var p: Vector3 = sk.get_bone_global_pose(sk.find_bone(bone)).origin
				if still.has(bone):
					assert_lt(p.distance_to(still[bone]), 0.05, "назад %s, кадр %d: %s лежит" % [back, tick, bone])
				else:
					still[bone] = p


## Упавшего не подбрасывает, он не висит на подогнутых ногах и не водит руками, когда уже лежит (#617).
func test_fallen_body_neither_hops_nor_hangs_nor_crawls() -> void:
	for side: int in [0, 4]:
		var fighter: PersonFigure = PersonFigure.new()
		var root: Node3D = Node3D.new()
		_root.add_child(root)
		assert_true(fighter.build_model(root, "spearman"))
		var sk: Skeleton3D = fighter.skeleton
		var space: PersonFigure.FallPose.Space = fighter.fall.space
		var duration: float = fighter.begin_fall({"x":4, "y":4, "impact_side":side, "impact":"knife"})
		var player: AnimationPlayer = fighter._anim
		var was: Dictionary = {}
		var path: Dictionary = {}
		var low: float = INF
		for tick: int in ceili(duration * 60) + 24:
			sk.reset_bone_poses()
			player.seek(minf(1.0, tick / (duration * 60)) * player.current_animation_length, true)
			fighter.fall._process_modification()
			space._process_modification()
			space.ragdoll._process_modification_with_delta(1.0 / 60.0)
			var hips: float = sk.get_bone_global_pose(sk.find_bone("Hips")).origin.y
			low = minf(low, hips)
			assert_lt(hips - low, 0.10, "сторона %d, кадр %d: не подскакивает" % [side, tick])
			assert_lt(_support_height(sk), 0.21, "сторона %d, кадр %d: не висит" % [side, tick])
			if tick < roundi(duration * 60 * 0.80):
				continue
			for bone: String in ["LeftHand", "RightHand"]:
				var p: Vector3 = sk.get_bone_global_pose(sk.find_bone(bone)).origin
				path[bone] = float(path.get(bone, 0.0)) + (p.distance_to(was[bone]) if was.has(bone) else 0.0)
				was[bone] = p
		for bone: String in path:
			gut.p("%d %s: %.3f м" % [side, bone, path[bone]])
			assert_lt(float(path[bone]), 0.06, "сторона %d: %s не ползёт" % [side, bone])
