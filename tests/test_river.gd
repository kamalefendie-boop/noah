extends GutTest

const Ground = preload("res://scenes/levels/ground_test.gd")
const Camp = preload("res://scenes/levels/camp_test.gd")
const Wheel = preload("res://scenes/levels/mill/wheel.gd")


func test_wakes_follow_ford_layout_downstream() -> void:
	var floor_view: Node3D = add_child_autofree(preload("res://scenes/levels/ground_test.tscn").instantiate())
	var wakes: MultiMeshInstance3D = floor_view.get_node("Wakes")
	var water: MeshInstance3D = floor_view.get_node("Water")
	var mat: ShaderMaterial = wakes.material_override
	for key: String in ["extent","margin","water"]:
		assert_eq(mat.get_shader_parameter(key),water.material_override.get_shader_parameter(key))
	var patches: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ground/patches.json"))
	var atlas: Array = JSON.parse_string(FileAccess.get_file_as_string(Ground.ART+"patches_atlas.json"))
	var count: int = 0
	for row: Array in patches:
		if row.size()<=5 or row[5]!="ford":
			continue
		# Заглушка RenderingServer в headless не хранит матрицы MultiMesh.
		var wake: Transform3D = Ground.wake_transform(row,atlas[int(row[3])].metres[1])
		if DisplayServer.get_name()!="headless":
			assert_true(wake.is_equal_approx(wakes.multimesh.get_instance_transform(count)))
		assert_almost_eq(wake.origin.z,float(row[1]),.001)
		assert_gt(wake.origin.x,float(row[0]))
		assert_lt(wake.origin.x-wake.basis.x.x,float(row[0]))
		assert_gt(wake.origin.y,water.position.y)
		count+=1
	assert_eq(count,33)
	assert_eq(wakes.multimesh.instance_count,count)


func test_spray_starts_when_blade_enters_water() -> void:
	var camp: Camp = add_child_autofree(preload("res://scenes/levels/camp_test.tscn").instantiate()) as Camp
	camp.set_process(false)
	var wheel: Wheel = camp.wheel
	var spray: MeshInstance3D = wheel.get_node("Spray")
	var mat: ShaderMaterial = spray.material_override
	assert_same(mat,wheel.foam_material)
	assert_same(mat.get_shader_parameter("splash"),preload("res://assets/fx/fx_water_splash_a.png"))
	var entry: float = mat.get_shader_parameter("entry")
	var tip: Vector2 = Vector2.RIGHT.rotated(entry)*wheel.radius
	assert_almost_eq(tip.y+Wheel.AXLE,0.,.001)
	assert_almost_eq(spray.position.x,tip.x,.001)
	assert_lt(tip.x,0.)
	camp.set_phase(entry+TAU)
	assert_almost_eq(float(mat.get_shader_parameter("angle")),entry+TAU,.001)
