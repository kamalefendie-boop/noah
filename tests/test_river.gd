extends GutTest

const Ground = preload("res://scenes/levels/ground_test.gd")
const Camp = preload("res://scenes/levels/camp_test.gd")
const Wheel = preload("res://scenes/levels/mill/wheel.gd")


func test_wave_stays_between_dry_and_wet_centres_on_both_banks() -> void:
	var floor_view: Ground = add_child_autofree(preload("res://scenes/levels/ground_test.tscn").instantiate())
	var mat: ShaderMaterial = floor_view.get_node("Water").material_override
	var banks: Vector2 = mat.get_shader_parameter("banks")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
			preload("res://scenes/levels/camp_grid.gd").GROUND))
	var river := PackedVector2Array()
	for point: Array in data.water[0].polygon:
		river.append(Vector2(point[0],point[1]))
	var crossed: Array[Vector2] = []
	for x: int in int(Ground.WORLD.x):
		for z: int in [102,103,110,111]:
			var centre := Vector2(x+.5,z+.5)
			var inset := minf(centre.y-banks.x,banks.y-centre.y)
			# Включая амплитуду прибоя и четверть метра под стопу.
			if absf(inset)<.5 or (inset>0.)!=Geometry2D.is_point_in_polygon(centre,river):
				crossed.append(centre)
	assert_eq(banks,Vector2(103,111))
	assert_eq(crossed.size(),0,str(crossed))


func test_wakes_follow_ford_layout_downstream() -> void:
	var floor_view: Node3D = add_child_autofree(preload("res://scenes/levels/ground_test.tscn").instantiate())
	var wakes: MultiMeshInstance3D = floor_view.get_node("Wakes")
	var water: MeshInstance3D = floor_view.get_node("Water")
	var bed: MeshInstance3D = floor_view.get_node("FordBed")
	assert_gt(bed.position.y,.004)
	assert_lt(bed.position.y,water.position.y)
	assert_true(bed.material_override.get_shader_parameter("ford_bed"))
	assert_ne(bed.material_override,floor_view.get_node("Land").material_override)
	var mat: ShaderMaterial = wakes.material_override
	for key: String in ["extent","margin","water"]:
		assert_eq(mat.get_shader_parameter(key),water.material_override.get_shader_parameter(key))
	var patches: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ground/patches.json"))
	var atlas: Array = JSON.parse_string(FileAccess.get_file_as_string(Ground.ART+"patches_atlas.json"))
	var count: int = 0
	var foamy: int = 0
	for row: Array in patches:
		if row.size()<=5 or row[5]!="ford":
			continue
		# Заглушка RenderingServer в headless не хранит матрицы MultiMesh.
		var wake: Transform3D = Ground.wake_transform(row,atlas[int(row[3])].metres[1])
		var local := bed.to_local(Vector3(row[0],0.,row[1]))
		var uv := Vector2(local.x,local.z)/(bed.mesh as PlaneMesh).size
		assert_lt(uv.length(),.30,"Камни лежат в сплошной части дна")
		var main_row: bool = row[6]=="step"
		var dims: Array = atlas[int(row[3])].metres
		var profile := Ground.stone_profile(row,dims)
		assert_eq(profile.r,float(main_row))
		assert_almost_eq(profile.g,float(dims[0]),.0001)
		assert_almost_eq(profile.b,float(dims[1]),.0001)
		assert_almost_eq(profile.a,float(row[2]),.0001)
		assert_eq(Ground.has_crest(row),main_row)
		foamy+=int(Ground.has_crest(row))
		if DisplayServer.get_name()!="headless":
			assert_eq(wakes.multimesh.get_instance_custom_data(count).r,float(main_row))
			assert_true(wake.is_equal_approx(wakes.multimesh.get_instance_transform(count)))
		assert_almost_eq(wake.origin.z,float(row[1]),.001)
		assert_gt(wake.origin.x,float(row[0]))
		assert_lt(wake.origin.x-wake.basis.x.x,float(row[0]))
		assert_gt(wake.origin.y,water.position.y)
		count+=1
	assert_eq(count,33)
	assert_eq(foamy,17)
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
	var foam: MeshInstance3D = wheel.get_node("Foam")
	var reach: float = foam.position.x+(foam.mesh as PlaneMesh).size.x*.5+tip.x
	assert_gte(reach,5.)
	assert_same(wheel.get_node("SprayAhead").material_override,mat)
	assert_same(wheel.get_node("SprayNear").material_override,mat)
	assert_same(wheel.get_node("SprayExit").material_override,mat)
	if InkFx.can_show():
		var second: float = wheel.get_node("SprayAhead").get_instance_shader_parameter("delay")
		var third: float = wheel.get_node("SprayNear").get_instance_shader_parameter("delay")
		assert_gt(second,0.)
		assert_gt(third,second)
	camp.set_phase(entry+TAU)
	assert_almost_eq(float(mat.get_shader_parameter("angle")),entry+TAU,.001)


func test_ford_mask_and_single_splash() -> void:
	var camp: Camp = add_child_autofree(preload("res://scenes/levels/camp_test.tscn").instantiate()) as Camp
	camp.set_process(false)
	var ground: Ground = camp.get_node("Floor")
	if not InkFx.can_show():
		assert_null(InkFx.fly(camp,"water_splash",Vector3.ZERO,Vector3.RIGHT,"ford"))
		return
	assert_true(ground.on_ford(Vector2(84.,105.5)))
	assert_false(ground.on_ford(Vector2(58.,104.)))
	assert_false(ground.on_ford(Vector2(84.,84.)))
	camp.inspect(Vector2(84.,105.),7.)
	camp._step(Vector2(-1,1),.47)
	var effects: Array[InkFx] = []
	for child: Node in camp.get_children():
		if child is InkFx:
			effects.append(child)
	assert_eq(effects.size(),1)
	if effects.size()!=1:
		return
	var splash: InkFx = effects[0]
	var ring: MeshInstance3D = splash.get_node("StepRing")
	var wakes: MultiMeshInstance3D = ground.get_node("Wakes")
	var water: MeshInstance3D = ground.get_node("Water")
	var stones: MultiMeshInstance3D = ground.get_node("Details")
	assert_lt(water.material_override.render_priority,wakes.material_override.render_priority)
	assert_lt(wakes.material_override.render_priority,ring.material_override.render_priority)
	assert_lt(ring.material_override.render_priority,stones.material_override.render_priority)
	assert_almost_eq(ring.global_position.y,.018,.001)
	splash._process(.25)
	assert_almost_eq(float(ring.material_override.get_shader_parameter("age")),.25,.001)
	splash._process(.26)
	assert_false(splash.is_queued_for_deletion())
	assert_false(splash.get_child(0).visible)
	assert_true(ring.visible)
	assert_almost_eq(float(ring.material_override.get_shader_parameter("age")),.51,.001)
	splash._process(.5)
	assert_true(splash.is_queued_for_deletion())
