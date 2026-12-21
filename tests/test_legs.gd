extends GutTest

const Net = preload("res://scenes/fabric_net.gd")
const BOUNDS := Rect2(65.859, 87.089, 3.052, 3.052)
const AT_FIRE := Vector3(68.76762, 0.0, 87.06762)

func before_all() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")

func before_each() -> void:
	TestKit.reset()

func test_cloth_near_log_keeps_the_animated_leg() -> void:
	var net := Net.new(Net.Pattern.new("noah"))
	net.preserve_pose = true
	var pose: PackedVector3Array = Transform3D(Basis(Vector3.UP, PI/4.0), AT_FIRE) * net.pattern.rest
	net.reset(pose)
	for step: int in 24:
		net.advance(Net.STEP, pose, PackedVector3Array(), BOUNDS)
	var outside := 0
	for i: int in range(net.pattern.columns, pose.size()):
		var p := net.points[i]
		var at := pose[i]
		if at.z < BOUNDS.position.y - .08:
			outside += 1
			assert_lt(absf(p.z-at.z), .04)
		assert_gte(p.z, minf(at.z, BOUNDS.position.y) - .0001)
		assert_lte(p.x, maxf(at.x, BOUNDS.end.x) + .0001)
	assert_gt(outside, 0)

func test_fall_still_respects_bounds() -> void:
	var net := Net.new(Net.Pattern.new("noah"))
	var pose: PackedVector3Array = Transform3D(Basis.IDENTITY, AT_FIRE) * net.pattern.rest
	net.reset(pose)
	for step: int in 12:
		net.advance(Net.STEP, pose, PackedVector3Array(), BOUNDS)
	for i: int in range(net.pattern.columns, pose.size()):
		assert_true(BOUNDS.grow(.0001).has_point(Vector2(net.points[i].x, net.points[i].z)))

func test_sivy_trousers_keep_their_shape_below_the_hem() -> void:
	var scene: PackedScene = load("res://assets/characters/sivy/sivy_rigged.glb")
	var body := scene.instantiate()
	var pattern := Net.Pattern.new("sivy")
	var count := 0
	var peak := 0.0
	var cloth := 0.0
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if not mesh.skin: continue
		pattern.fit(mesh)
		var map := pattern.lookup(mesh).get_image()
		var points: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i: int in points.size():
			var p := points[i]
			if p.y < .54 or p.y > .89: continue
			var weight := map.get_pixel(i % 512, i / 512).b
			cloth = maxf(cloth, weight)
			if absf(p.x) > .18 and p.y < .69:
				count += 1
				peak = maxf(peak, weight)
		break
	body.free()
	assert_gt(count, 20)
	assert_lte(peak, .125)
	assert_gt(cloth, .32)
