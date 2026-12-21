extends GutTest

const Camp = preload("res://scenes/levels/camp_test.gd")
const Tent = preload("res://scenes/levels/tent/shell.gd")
const Scene: PackedScene = preload("res://scenes/levels/camp_test.tscn")


func _build() -> Camp:
	var camp: Camp = add_child_autofree(Scene.instantiate()) as Camp
	camp.set_process(false)
	return camp


func test_all_entries_and_ridge_orientation() -> void:
	var camp: Camp = _build()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Camp.LAYOUT))
	assert_eq(data.items.size(),36)
	assert_eq(camp.objects.size(),data.items.size())
	assert_eq(camp.tents.size(),13)
	assert_eq(camp.get_node("Blocks").get_child_count(),23)
	for row: Dictionary in data.items:
		var obj: Node3D = camp.objects[row.id]
		assert_eq(obj.position,Vector3(row.world[0],0,row.world[1]))
		assert_almost_eq(obj.rotation_degrees.y,-float(row.rot_deg),.001)
		assert_eq(obj is Tent,row.kind=="tent")
		if obj is Tent:
			var size: Vector3 = Vector3(obj.half_length*2.,obj.peak,obj.half_width*2.)
			assert_eq(size,Vector3(row["size"][0],row.height,row["size"][1]))
	var ridge: Vector3 = camp.objects["squad_tent_1"].global_basis.x
	assert_almost_eq(rad_to_deg(atan2(ridge.z,ridge.x)),20.,.001)


func test_doors_beds_cut_and_light() -> void:
	var camp: Camp = _build()
	var layers: Array[int] = []
	var beds: int = 0
	for tent: Tent in camp.tents:
		var entry: Vector3 = Vector3.RIGHT*tent.door*tent.half_length
		assert_lt(tent.to_global(entry).distance_to(camp.fire),tent.to_global(-entry).distance_to(camp.fire))
		var count: int = 0
		for part: Node in tent.interior.get_children():
			if String(part.name).begins_with("bed"):
				count += 1
		beds += count
		var expected: int = 5
		match tent.tent_id:
			"healer_tent","drivers_tent": expected = 3
			"sivy_tent": expected = 1
			"convoy_tent_1","convoy_tent_2": expected = 4
		assert_eq(count,expected,tent.tent_id)
		assert_false(tent.light_layer in layers)
		layers.append(tent.light_layer)
		var lamp: OmniLight3D = tent.get_node("CanvasLight")
		assert_eq(lamp.light_cull_mask,tent.light_layer)
		assert_false(lamp.shadow_enabled)
		var p: Vector3 = tent.to_global(entry)
		camp.inspect(Vector2(p.x,p.z),7.)
		assert_eq(tent.post_cut,1.)
		camp.inspect(Vector2(tent.position.x,tent.position.z),7.)
		assert_eq(tent.cut,1.)
		assert_true(camp.fill.visible)
		assert_eq(camp.fill.global_position,lamp.global_position)
		for other: Tent in camp.tents:
			if other!=tent:
				assert_eq(other.cut,0.)
	assert_eq(beds,55)
	camp.inspect(Vector2(camp.fire.x,camp.fire.z),13.)
	assert_false(camp.fill.visible)


func _signature(tent: Tent) -> Array:
	var result: Array = []
	for child: Node in tent.get_children():
		var mesh: MeshInstance3D = child as MeshInstance3D
		if mesh==null or not mesh.mesh is ArrayMesh:
			continue
		var mat: ShaderMaterial = mesh.material_override as ShaderMaterial
		if mat!=null and mat.get_shader_parameter("repairs"):
			for i: int in range(1,4):
				result.append(mat.get_shader_parameter("sew%d" % i))
	for part: Node3D in tent.interior.get_children():
		result.append([String(part.name),part.transform])
	return result


func test_same_id_same_contents_and_variants_differ() -> void:
	var first: Camp = _build()
	var second: Camp = _build()
	var variants: Array = []
	for tent: Tent in first.tents:
		var signature: Array = _signature(tent)
		assert_eq(signature.size(),6+tent.interior.get_child_count())
		assert_eq(signature,_signature(second.objects[tent.tent_id]),tent.tent_id)
		if tent.tent_id.begins_with("squad_tent_"):
			assert_false(signature in variants)
			variants.append(signature)
	assert_eq(variants.size(),8)


func test_labels_tree_and_follow() -> void:
	var camp: Camp = _build()
	var tree: Node3D = camp.objects["hanging_tree"]
	assert_true(tree.visible)
	assert_true(camp.captions.visible)
	var key: InputEventKey = InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_L
	camp._unhandled_input(key)
	assert_false(camp.captions.visible)
	key.physical_keycode = KEY_H
	camp._unhandled_input(key)
	assert_true(tree.visible)
	assert_same(tree,camp.ford_tree)
	camp._step(Vector2.LEFT,.1)
	assert_eq(camp.floor_view.focus,Vector2(camp.actor.position.x,camp.actor.position.z))



func test_ford_tree_replaces_last_blockout() -> void:
	var camp: Camp = _build()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Camp.LAYOUT))
	for row: Dictionary in data.items:
		assert_ne(row.id,"cauldron")
		assert_ne(row.kind,"blockout")
		assert_false(camp.objects[row.id] is Camp.Block)
		if row.id=="hanging_tree":
			assert_true(row.enabled)
	assert_eq(camp.props.size(),19)
	assert_true(camp.objects["hanging_tree"].visible)
	assert_eq(camp.ford_tree.position,Vector3(82.35,0.,115.25))
	var oak := Vector2(camp.ford_tree.position.x,camp.ford_tree.position.z)
	var road := Geometry2D.get_closest_point_to_segment(oak,Vector2(83.8,112.),Vector2(98.,123.))
	assert_between(oak.distance_to(road),3.,4.)
	for row: Dictionary in data.items:
		if row.kind=="tent" or row.id.begins_with("cart_") or row.id=="captain_pavilion":
			var center := Vector2(row.world[0],row.world[1])
			var extent := Vector2(row.size[0],row.size[1])*.5
			assert_gt(oak.distance_to(center)-extent.length(),8.,row.id)
	for prop: Camp.Prop in camp.props:
		assert_gt(prop.get_child_count(),0)
	var convoy: Tent = camp.objects["convoy_tent_2"] as Tent
	assert_gt(convoy.tint.y,convoy.tint.x)


func test_round_pavilion_and_light() -> void:
	var camp: Camp = _build()
	var tent: Camp.Prop = camp.pavilion
	var center: Vector2 = Vector2(tent.position.x,tent.position.z)
	camp.inspect(center+Vector2(2.7,2.7),7.)
	assert_false(camp.fill.visible)
	assert_eq(tent.inside_cut,0.)
	camp.inspect(center+Vector2(1.,0.),7.)
	assert_eq(tent.inside_cut,1.)
	assert_true(camp.fill.visible)
	assert_eq(camp.fill.global_position,tent.lamp.global_position)
	var near: int = 0
	for mat: ShaderMaterial in tent.surfaces:
		if mat.get_shader_parameter("near_wall"):
			near += 1
		assert_eq(mat.get_shader_parameter("inside"),1.)
	assert_gt(near,0)
	assert_lt(near,tent.surfaces.size())
	assert_eq(tent.find_children("FullShadow","MeshInstance3D",true,false).size(),tent.surfaces.size())


func test_wagon_loads_and_screen() -> void:
	var camp: Camp = _build()
	var again: Camp = _build()
	var axis: Vector3 = camp.floor_view.camera.basis.z
	for i: int in 5:
		var id: String = "cart_%d" % (i+1)
		var wagon: Camp.Prop = camp.objects[id] as Camp.Prop
		var other: Camp.Prop = again.objects[id] as Camp.Prop
		assert_eq(wagon.cargo,["dark","empty","barrels","light","repair"][i])
		assert_eq(other.cargo,wagon.cargo)
		assert_eq(wagon.get_node("Wagon").transform,other.get_node("Wagon").transform)
		wagon.track(wagon.position-axis*.5,axis,1.)
		assert_eq(wagon.screen_cut,1.,id)
		for mat: ShaderMaterial in wagon.surfaces:
			assert_eq(mat.get_shader_parameter("outside"),1.)
		wagon.track(wagon.position+axis*5.,axis,1.)
		assert_eq(wagon.screen_cut,0.)
