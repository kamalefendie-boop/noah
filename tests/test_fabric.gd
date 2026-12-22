extends GutTest

const Fabric = preload("res://scenes/fabric.gd")
const Net = Fabric.Net
const SPACE: Rect2 = Rect2(-3, -3, 6, 6)
const STEP: float = Net.STEP


func test_pins_move_with_belt_but_hem_lags_then_settles() -> void:
	var net: Net = Net.new(Net.Pattern.new("noah"))
	var start: PackedVector3Array = net.pattern.rest
	net.reset(start)
	var end: PackedVector3Array = Transform3D(Basis.IDENTITY, Vector3(0.06, 0, 0)) * start
	net.advance(STEP, end, PackedVector3Array(), SPACE)
	for i: int in net.pattern.columns:
		assert_eq(net.points[i], end[i])
	var lag: float = end[-1].x - net.points[-1].x
	assert_gt(lag, 0.008)
	for tick: int in 150:
		net.advance(STEP, end, PackedVector3Array(), SPACE)
	assert_lt(absf(net.points[-1].x - end[-1].x), lag)
	assert_false(net.advance(STEP, end, PackedVector3Array(), SPACE))
	var jump: PackedVector3Array = Transform3D(Basis.IDENTITY, Vector3(5, 0, 0)) * end
	net.advance(STEP, jump, PackedVector3Array(), SPACE)
	assert_eq(net.points, jump)


func test_cape_falls_against_wall_and_floor() -> void:
	var net: Net = Net.new(Net.Pattern.new("goblin_chief"))
	var pose: PackedVector3Array = Transform3D(Basis.IDENTITY, Vector3(0, -0.43, 0)) * net.pattern.rest
	var room: Rect2 = Rect2(-0.4, -0.24, 0.8, 1)
	net.reset(pose)
	for tick: int in 60:
		net.advance(STEP, pose, PackedVector3Array(), room)
	var good: bool = true
	for i: int in range(net.pattern.columns, pose.size()):
		var p: Vector3 = net.points[i]
		good = good and p.is_finite() and p.y >= Net.FLOOR - 0.0001 and room.grow(0.0001).has_point(Vector2(p.x, p.z))
	assert_true(good)
	assert_almost_eq(net.points[-1].y, Net.FLOOR, 0.001)


func test_fixed_step_at_thirty_sixty_and_one_hundred_twenty_fps() -> void:
	var final: Array[Vector3] = []
	for hz: int in [30, 60, 120]:
		var net: Net = Net.new(Net.Pattern.new("agnes_2"))
		net.reset(net.pattern.rest)
		for tick: int in hz:
			var offset: float = 0.32 * float(tick + 1) / hz
			var pose: PackedVector3Array = Transform3D(Basis.IDENTITY, Vector3(0, 0, offset)) * net.pattern.rest
			net.advance(1.0 / hz, pose, PackedVector3Array(), SPACE)
		final.append(net.points[-1])
	assert_lt(final[0].distance_to(final[1]), 0.001)
	assert_lt(final[1].distance_to(final[2]), 0.001)


func test_cloth_is_local_to_instance_and_shares_only_the_map() -> void:
	var a: PersonFigure = PersonFigure.new()
	var b: PersonFigure = PersonFigure.new()
	for actor: PersonFigure in [a, b]:
		var node: Node3D = Node3D.new()
		add_child_autofree(node)
		assert_true(actor.build_model(node, "goblin"))
	var first: Fabric = a.skeleton.get_node("Fabric")
	var second: Fabric = b.skeleton.get_node("Fabric")
	first._process_modification_with_delta(STEP)
	second._process_modification_with_delta(STEP)
	assert_ne(first.net, second.net)
	assert_ne(first._material, second._material)
	assert_same(first._material.get_shader_parameter("fabric_uv"), second._material.get_shader_parameter("fabric_uv"))
	assert_eq(first.net.pattern.rest.size(), 48)
	var other: Vector3 = second.net.points[-1]
	a.skeleton.get_parent().position.z += 0.15
	first._process_modification_with_delta(STEP)
	assert_eq(second.net.points[-1], other)
	assert_gt(first.net.points[-1].distance_to(other), 0.001)


func test_body_capsule_displaces_free_fabric_and_pins_stay_fixed() -> void:
	var net: Net = Net.new(Net.Pattern.new("yon"))
	var pose: PackedVector3Array = net.pattern.rest
	net.reset(pose)
	var at: int = pose.size() - 5
	var pole: Vector3 = pose[at] - Vector3(0, 0.1, 0.023)
	var body: PackedVector3Array = [pole, Vector3.UP * 0.2, Vector3(0.085, 25.0, 0)]
	for tick: int in 10:
		net.advance(STEP, pose, body, SPACE)
	assert_gt(net.points[at].z - pole.z, 0.082)
	assert_eq(net.points[4], pose[4])


func test_cape_tracks_fall_then_sleeps_and_wakes_on_motion() -> void:
	var net: Net = Net.new(Net.Pattern.new("goblin_chief"))
	net.reset(net.pattern.rest)
	var final: PackedVector3Array
	for tick: int in range(1, 39):
		var angle: float = tick / 38.0 * PI / 2.0
		var tilt: Basis = Basis(Vector3.RIGHT, angle)
		var pin: Vector3 = Vector3(0, 0.31, 0)
		final = Transform3D(tilt, pin - tilt * pin) * net.pattern.rest
		net.advance(STEP, final, PackedVector3Array(), SPACE)
	assert_gt(net._delta[-1].length(), 0.04)
	for tick: int in 240:
		net.advance(STEP, final, PackedVector3Array(), SPACE)
	assert_false(net.advance(STEP, final, PackedVector3Array(), SPACE))
	var raised: PackedVector3Array = Transform3D(Basis.IDENTITY, Vector3.UP * 0.1) * final
	assert_true(net.advance(STEP, raised, PackedVector3Array(), SPACE))
	assert_eq(net.points[0], raised[0])


func test_weapon_wakes_stationary_cloth_even_on_capsule_axis() -> void:
	var net: Net = Net.new(Net.Pattern.new("yon"))
	var pose: PackedVector3Array = net.pattern.rest
	net.reset(pose)
	var at: int = pose.size() - 5
	var pole: Vector3 = pose[at] + Vector3.BACK
	var body: PackedVector3Array = [pole, Vector3.UP * 0.2, Vector3(0.026, 25.0, 0)]
	for tick: int in 180:
		net.advance(STEP, pose, body, SPACE)
	assert_false(net.advance(STEP, pose, body, SPACE))
	body[0] = net.points[at] - Vector3.UP * 0.1
	assert_true(net.advance(STEP, pose, body, SPACE))
	var radial: Vector3 = (net.points[at] - body[0]).slide(Vector3.UP)
	assert_gte(radial.length(), 0.0259)
	assert_true(net.advance(STEP, pose, PackedVector3Array(), SPACE))


func test_draw_moves_cloth_only_with_exposed_blade() -> void:
	var actor := PersonFigure.new()
	var root := Node3D.new()
	add_child_autofree(root)
	assert_true(actor.build_model(root,"horst"))
	var driver: Fabric = actor.skeleton.get_node("Fabric")
	var gear: Fabric.Contacts.Gear = actor.equipment
	assert_true(actor.draw_weapon())
	for t: float in [.51,.64,.79,.93]:
		actor._anim.seek(t,true)
		gear._process_modification()
		driver._process_modification_with_delta(STEP)
		var contacts := driver.contacts.capsules
		var point := gear._blade.to_local(contacts[-6]+contacts[-5])
		var length := minf(gear._blade.get_aabb().end.y,lerpf(.135,.86,smoothstep(.5,.8,t)))
		assert_almost_eq(point.y,length,.0001,"Видимый конец клинка")


func test_cape_does_not_pull_heels_and_sword_follows_drop() -> void:
	var actor: PersonFigure = PersonFigure.new()
	var root: Node3D = Node3D.new()
	add_child_autofree(root)
	assert_true(actor.build_model(root, "goblin_chief"))
	var sk: Skeleton3D = actor.skeleton
	var driver: Fabric = sk.get_node("Fabric")
	var node: MeshInstance3D = driver._mesh
	var arrays: Array = node.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var checked: int = 0
	var influence: float = 0.0
	var fringe: int = 0
	var lowest: float = 1.0
	for i: int in vertices.size():
		var p: Vector3 = vertices[i]
		var heel: bool = p.y <= 0.09
		# Край шкуры новой модели (#496) по центру выше прежнего.
		var hem: bool = p.y < 0.27 and p.z < -0.11 and absf(p.x) < 0.04
		if not heel and not hem:
			continue
		var cape: float = 0.0
		for j: int in range(4 * i, 4 * i + 4):
			if node.skin.get_bind_name(bones[j]) == &"Cape":
				cape += weights[j]
		if heel:
			checked += 1
			influence = maxf(influence, cape)
		if hem:
			fringe += 1
			lowest = minf(lowest, cape)
	assert_gt(checked, 100)
	assert_lt(influence, 0.001)
	assert_gt(fringe, 5)
	assert_gt(lowest, 0.85)
	actor.begin_fall({"impact":"knife", "impact_side":0, "x":0, "y":0})
	var gear: Fabric.Contacts.Gear = driver.contacts.gear
	var error: float = 0.0
	for tick: int in 52:
		sk.reset_bone_poses()
		actor._anim.seek(minf(1.0, tick / 48.0) * actor._anim.current_animation_length, true)
		actor.fall._process_modification()
		actor.fall.space._process_modification()
		driver._rag._process_modification_with_delta(STEP)
		actor.cloth._process_modification_with_delta(STEP)
		gear._process_modification()
		driver._process_modification_with_delta(STEP)
		for j: int in sk.get_bone_count():
			var rest: Transform3D = sk.get_bone_rest(j)
			error = maxf(error, sk.get_bone_pose_scale(j).distance_to(rest.basis.get_scale()))
			if sk.get_bone_name(j) != &"Hips":
				error = maxf(error, absf(sk.get_bone_pose_position(j).length() - rest.origin.length()))
		var mesh: MeshInstance3D = gear.main.find_children("*", "MeshInstance3D", true, false)[0]
		var tip: Vector3 = mesh.global_transform * Vector3(0, mesh.get_aabb().end.y, 0)
		var contacts: PackedVector3Array = driver.contacts.capsules
		assert_lt((contacts[-6] + contacts[-5]).distance_to(tip), 0.0001)
	assert_lt(error, 0.0001)
