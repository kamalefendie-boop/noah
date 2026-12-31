extends GutTest

const East = preload("res://scenes/levels/paint_probe/east.gd")
const Scene: PackedScene = preload("res://scenes/levels/paint_probe/east.tscn")


func _build() -> East:
	var world: East = add_child_autofree(Scene.instantiate()) as East
	world.set_process(false)
	return world


func _material(world: East, key: String) -> ShaderMaterial:
	for part: MeshInstance3D in world.inks:
		if world.owners[part]==world.objects[key]:
			return world.inks[part]
	return null


func test_scene_and_room() -> void:
	var world: East = _build()
	for key: String in East.PARTS:
		assert_not_null(_material(world,key))
	world.inspect(Vector2(88.2,82.7),7.)
	var mat: ShaderMaterial = world.room_floor.material_override as ShaderMaterial
	assert_eq(mat.get_shader_parameter("opening"),1.)
	assert_true(mat.get_shader_parameter("furnishings"))
	assert_not_null(mat.get_shader_parameter("room"))
	world.set_painted(false)
	assert_false(world.room_floor.visible)
	assert_false(world.ground_plate.visible)


func _check(world: East, key: String, at: Vector3) -> void:
	var mat: ShaderMaterial = _material(world,key)
	var center: Vector3 = mat.get_shader_parameter("anchor")
	var lift: float = mat.get_shader_parameter("lift")
	var size: Vector2 = mat.get_shader_parameter("sheet_size")
	var p: Vector3 = at-center
	var pixel: Vector2 = size*.5+160.*Vector2(.707106781*(p.x-p.z),.54167522*(p.x+p.z)-.64278761*p.y+lift)
	var cam: Camera3D = world.floor_view.camera
	var offset: Vector2 = cam.unproject_position(at)-cam.unproject_position(center+cam.basis.y*lift)
	var expected: Vector2 = size*.5+offset*160.*cam.size/cam.get_viewport().get_visible_rect().size.y
	assert_lt(pixel.distance_to(expected),.05)
	assert_true(Rect2(Vector2.ZERO,size).has_point(pixel))


func test_camera_coordinates() -> void:
	var world: East = _build()
	var tent: Node3D = world.objects[East.ROOM]
	_check(world,East.ROOM,tent.to_global(Vector3(-2.25,0.,1.7)))
	_check(world,East.ROOM,tent.to_global(Vector3(2.25,0.,-1.7)))
	_check(world,"cart_3",world.objects["cart_3"].to_global(Vector3(-1.22,.55,.79)))


func test_wagon_screen_cut_keeps_independent_soil() -> void:
	var world: East = _build()
	var soil: ShaderMaterial = world.ground_plate.material_override as ShaderMaterial
	var art: Texture2D = soil.get_shader_parameter("artwork")
	var wagon: ShaderMaterial = _material(world,"cart_3")
	assert_true(soil.get_shader_parameter("terrain"))
	assert_eq(art.resource_path,East.ART_DIR+"east.jpg")
	assert_ne(art,wagon.get_shader_parameter("artwork"))
	world.inspect(Vector2(96.86,96.4),11.)
	assert_eq(wagon.get_shader_parameter("outside"),1.)
	assert_true(world.ground_plate.is_visible_in_tree())
	assert_same(art,soil.get_shader_parameter("artwork"))
	world.inspect(Vector2(89.,88.),13.)
	assert_eq(wagon.get_shader_parameter("outside"),0.)

const Plaza = preload("res://scenes/levels/paint_probe/plaza.gd")
const Square: PackedScene = preload("res://scenes/levels/paint_probe/plaza.tscn")


func test_plaza_contours_and_switch() -> void:
	var camp: Plaza = add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	assert_true(camp.ground_plate.visible)
	assert_same(camp.get_node("Forest").hero,camp.actor)
	assert_same(camp.get_node("Grass").hero,camp.actor)
	assert_lt(camp.floor_view.camera.rotation_degrees.distance_to(Vector3(-50,45,0)),.001)
	assert_eq(Plaza.SOIL.get_size(),Vector2(3840,2560))
	for key: String in Plaza.MARKS:
		var obj: Node3D = camp.objects[key]
		var casts: bool = false
		for mesh: MeshInstance3D in obj.find_children("*","MeshInstance3D",true,false):
			if mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				assert_false(camp.ink.has(mesh))
				casts = true
			else:
				var mat: ShaderMaterial = camp.ink[mesh]
				assert_eq(mat.get_shader_parameter("center_px"),Plaza.MARKS[key])
				var wood_part: String = mesh.get_meta(&"wood_part", "")
				var anchor := obj.global_position
				if key == "woodpile":
					assert_true(mat.get_shader_parameter("cutout"))
					if wood_part.is_empty():
						anchor += Plaza.Prop.LOG_OFFSET
						assert_eq(mat.get_shader_parameter("wood_layer"), 1)
					else:
						assert_has(["block", "axe"], wood_part)
						anchor += Plaza.Prop.CHOPPING_BLOCK
						assert_eq(mat.get_shader_parameter("wood_layer"), 2)
						assert_eq(mat.get_shader_parameter("painted_block"), Plaza.PAINTED_BLOCK)
				assert_eq(mat.get_shader_parameter("anchor"), anchor)
				assert_ne(mat.get_shader_parameter("paint"),Plaza.SOIL)
		assert_true(casts)
	camp.set_painted(false)
	assert_false(camp.ground_plate.visible)
	for mesh: MeshInstance3D in camp.frames:
		assert_same(mesh.material_override,camp.frames[mesh])
	camp.set_painted(true)
	for mesh: MeshInstance3D in camp.frames:
		assert_same(mesh.material_override,camp.ink[mesh])


func test_plaza_horst_light_canvas_and_cut() -> void:
	var camp: Plaza = add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	camp.inspect(Vector2(55.6,82.3),7.)
	assert_eq(camp.pavilion.inside_cut,1.)
	var linen: bool = false
	for mat: ShaderMaterial in camp.pavilion.surfaces:
		var color: Variant = mat.get_shader_parameter("dye")
		assert_ne(color,Plaza.Prop.Kit.DYES.madder)
		if color==Vector3(.91,.78,.61):
			linen = true
	assert_true(linen)


func test_plaza_burn_marks_and_iron() -> void:
	var camp: Plaza = add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	var floor_ink: ShaderMaterial = camp.ground_plate.material_override as ShaderMaterial
	for key: String in ["big_fire","small_fire"]:
		var hearth: Node3D = camp.objects[key]
		var pos: Vector3 = hearth.global_position
		assert_eq(floor_ink.get_shader_parameter(key),Vector2(pos.x,pos.z))
		var ash: MeshInstance3D = hearth.get_child(0) as MeshInstance3D
		assert_true(ash.mesh is QuadMesh)
		assert_lt(ash.global_position.distance_to(pos),.02)
		assert_true(camp.ink[ash].get_shader_parameter("cutout"))
		hearth.hide()
		assert_true(camp.ground_plate.is_visible_in_tree())
	var has_iron: bool = false
	for part: MeshInstance3D in camp.ink:
		if camp.ink[part].get_shader_parameter("metal")==true:
			assert_same(part.get_parent(),camp.objects["weapon_rack"])
			assert_true(camp.ink[part].get_shader_parameter("rack"))
			has_iron = true
	assert_true(has_iron)


func test_plaza_soot_is_local_to_hearths() -> void:
	var camp: Plaza = add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	var floor_ink: ShaderMaterial = camp.ground_plate.material_override as ShaderMaterial
	assert_same(floor_ink.get_shader_parameter("scorch"),Plaza.SCORCH)
	assert_eq(Plaza.SCORCH.get_size(),Vector2(1536,1024))
	var rings: Array[String] = []
	var spits: int = 0
	for part: MeshInstance3D in camp.ink:
		var mat: ShaderMaterial = camp.ink[part]
		var radius: Variant = mat.get_shader_parameter("ring")
		if radius!=null and radius>0.:
			var owner_id: String = part.get_parent().name
			rings.append(owner_id)
			assert_almost_eq(float(radius),.94 if owner_id=="big_fire" else .51,.001)
		if mat.get_shader_parameter("spit")==true:
			assert_same(part.get_parent(),camp.objects["small_fire"])
			assert_true(part.name.begins_with("iron"))
			spits+=1
	assert_eq(spits,1)
	assert_eq(rings.size(),2)
	assert_has(rings,"big_fire")
	assert_has(rings,"small_fire")


func test_plaza_old_straw_under_ink() -> void:
	var camp: Plaza = add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	var details: MultiMeshInstance3D = camp.get_node("Floor/Details")
	var straw: Vector3 = Vector3(66.1001,.015,91.1051)
	var height: float = camp._patch_height(straw)
	assert_gt(height,0.)
	assert_lt(height,camp.ground_plate.position.y)
	# Старая точка на +30 теперь внутри полосы обоза. Сначала пересекаем нижний край.
	assert_almost_eq(camp._patch_height(straw+Vector3.RIGHT*30.),.002,.0001)
	var dy := Plaza.CENTER.x+Plaza.CENTER.z+27.2/.54167522-straw.x-straw.z
	assert_almost_eq(camp._patch_height(straw+Vector3.RIGHT*(dy-.05)),.002,.0001)
	assert_eq(camp._patch_height(straw+Vector3.RIGHT*(dy+.05)),straw.y)
	# В headless нет буфера трансформаций MultiMesh. С видеодрайвером проверяем и саму солому.
	if RenderingServer.get_rendering_device()!=null:
		var patches: MultiMesh = details.multimesh
		var found: bool = false
		for i: int in patches.instance_count:
			var pos: Vector3 = patches.get_instance_transform(i).origin
			if Vector2(pos.x,pos.z).distance_to(Vector2(straw.x,straw.z))<.01:
				assert_almost_eq(pos.y,height,.0001)
				found = true
		assert_true(found)
	camp.set_painted(false)
	assert_true(details.is_visible_in_tree())
	assert_false(camp.ground_plate.visible)


func test_mill_projection_and_drive_follow_axes() -> void:
	var camp: Plaza = add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	var cam: Camera3D = camp.floor_view.camera
	var axes: Array[Node3D] = [camp.wheel.rotor,camp.mill.gear,camp.mill.pinion,camp.mill.runner]
	var marks: Array[Vector2] = [Vector2(400,512),Vector2(1130,230),Vector2(995,805),Vector2(1330,805)]
	var point: Vector3 = Vector3(.42,.27,-.11)
	camp.set_phase(0.)
	for i: int in axes.size():
		var axis: Node3D = axes[i]
		var mesh: MeshInstance3D = axis.get_child(0) as MeshInstance3D
		var material: ShaderMaterial = camp.mill_ink.ink[mesh]
		assert_true(material.get_shader_parameter("moving"))
		var depth: Texture2D = material.get_shader_parameter("depth_map")
		assert_eq(depth.get_size(),Vector2(1536,1024))
		assert_true(material.get_shader_parameter("mill"))
		if axis==camp.wheel.rotor:
			assert_almost_eq(float(material.get_shader_parameter("wheel_radius")),camp.wheel.radius,.001)
		assert_eq(material.get_shader_parameter("center_px"),marks[i])
		assert_eq(material.get_shader_parameter("extent_px"),Vector2(1536,1024))
		var src: Vector3 = mesh.to_global(point)
		var delta: Vector2 = cam.unproject_position(src)-cam.unproject_position(axis.global_position)
		var offset: Vector2 = Vector2(.707106781*(point.x-point.z),.54167522*(point.x+point.z)-.64278761*point.y)
		assert_lt((offset-delta*cam.size/cam.get_viewport().get_visible_rect().size.y).length()*160.,.05)
		camp.set_phase(1.24)
		assert_gt(src.distance_to(mesh.to_global(point)),.2)
		assert_same(mesh.material_override,material)
		assert_eq(material.get_shader_parameter("center_px"),marks[i])
		camp.set_phase(0.)
	var land: ShaderMaterial = camp.ground_plate.material_override as ShaderMaterial
	assert_same(land.get_shader_parameter("bank"),Plaza.BANK)
	assert_eq(Plaza.BANK.get_size(),Vector2(3072,2560))
	assert_eq(land.get_shader_parameter("overlap"),768.)
	assert_almost_eq(camp._patch_height(camp.wheel.global_position),.002,.0001)


func test_mill_kitchen_cut_and_original_materials() -> void:
	var camp: Plaza = add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	var mill_wall: ShaderMaterial
	var canopy: ShaderMaterial
	for part: MeshInstance3D in camp.mill_ink.ink:
		var mat: ShaderMaterial = camp.mill_ink.ink[part]
		assert_ne(part.cast_shadow,GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		if mat.get_shader_parameter("near_wall")!=true:
			continue
		if part.get_parent()==camp.mill:
			mill_wall = mat
		elif part.get_parent()==camp.kitchen:
			canopy = mat
	assert_not_null(mill_wall)
	assert_not_null(canopy)
	assert_true(canopy.get_shader_parameter("canopy"))
	assert_true(mill_wall.get_shader_parameter("mill"))
	assert_eq(mill_wall.get_shader_parameter("center_px"),Vector2(4144,1848))
	assert_eq(canopy.get_shader_parameter("center_px"),Vector2(2608,288))
	assert_ne(canopy.get_shader_parameter("paint"),canopy.get_shader_parameter("room"))
	assert_ne(mill_wall.get_shader_parameter("paint"),mill_wall.get_shader_parameter("room"))
	camp.inspect(Vector2(54.6,97.3),11.)
	assert_eq(mill_wall.get_shader_parameter("inside"),1.)
	assert_eq(canopy.get_shader_parameter("inside"),0.)
	camp.set_painted(false)
	camp.inspect(Vector2(63.34,98.41),7.)
	assert_eq(mill_wall.get_shader_parameter("inside"),0.)
	assert_eq(canopy.get_shader_parameter("inside"),1.)
	for part: MeshInstance3D in camp.mill_ink.frames:
		assert_same(part.material_override,camp.mill_ink.frames[part])
	camp.set_painted(true)
	for part: MeshInstance3D in camp.mill_ink.ink:
		assert_same(part.material_override,camp.mill_ink.ink[part])
	assert_false(camp.mill_ink.ink.has(camp.wheel.get_node("Foam")))



func test_squad_independent_covers_and_cuts() -> void:
	var camp: Plaza = add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	var squad := camp.squad_ink
	var extra := ["healer_tent","sivy_tent","convoy_tent_1","convoy_tent_2","drivers_tent"]
	assert_eq(squad.owners.size(),8+extra.size())
	var images: Array[Texture2D] = []
	for i: int in squad.owners.size():
		var tent := squad.owners[i]
		assert_same(tent,camp.objects["squad_tent_%d"%(i+1) if i<8 else extra[i-8]])
		var mat: ShaderMaterial = squad.layers[i][0]
		var floor_mat := squad.floors[i].material_override as ShaderMaterial
		assert_eq(mat.get_shader_parameter("anchor"),tent.global_position)
		assert_true(floor_mat.get_shader_parameter("furnishings"))
		for key: String in ["artwork","room"]:
			var tex: Texture2D = mat.get_shader_parameter(key)
			assert_not_null(tex)
			assert_eq(tex.get_size(),mat.get_shader_parameter("sheet_size"))
			assert_false(images.has(tex))
			assert_same(tex,floor_mat.get_shader_parameter(key))
			images.append(tex)
		camp.inspect(Vector2(tent.position.x,tent.position.z),7.)
		assert_eq(mat.get_shader_parameter("opening"),1.)
		assert_eq(floor_mat.get_shader_parameter("opening"),1.)
		assert_eq(mat.get_shader_parameter("post_cut"),tent.post_cut)
		camp.inspect(Vector2(68.1,87.55),13.)
		assert_eq(mat.get_shader_parameter("opening"),0.)
		assert_lt(camp._patch_height(tent.position+Vector3.UP*.015),camp.ground_plate.position.y)
		for mesh: MeshInstance3D in tent.find_children("*","MeshInstance3D",true,false):
			if mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				assert_false(squad.ink.has(mesh))
	camp.set_painted(false)
	for ground: MeshInstance3D in squad.floors:
		assert_false(ground.visible)
	for part: MeshInstance3D in squad.frames:
		assert_same(part.material_override,squad.frames[part])
	camp.set_painted(true)
	for ground: MeshInstance3D in squad.floors:
		assert_true(ground.visible)
		assert_same(ground.material_override,squad.ink[ground])


func test_squad_land_extents() -> void:
	var camp: Plaza = add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	var land := camp.ground_plate.material_override as ShaderMaterial
	assert_eq(Plaza.NORTH.get_size(),Vector2(3840,1024))
	assert_eq(Plaza.SOUTH.get_size(),Vector2(3840,1024))
	assert_eq(Plaza.EAST.get_size(),Vector2(2688,4096))
	assert_same(land.get_shader_parameter("north"),Plaza.NORTH)
	assert_same(land.get_shader_parameter("south"),Plaza.SOUTH)
	assert_same(land.get_shader_parameter("east"),Plaza.EAST)
	assert_same(land.get_shader_parameter("ford"),Plaza.FORD)
	assert_same(land.get_shader_parameter("road"),Plaza.ROAD)
	assert_eq(Plaza.FORD.get_size(),Vector2(2688,2560))
	assert_eq(Plaza.ROAD.get_size(),Vector2(3840,2560))
	assert_same(land.get_shader_parameter("brush"),Plaza.BRUSH)
	assert_same(land.get_shader_parameter("meadow"),Plaza.MEADOW)
	assert_eq(Plaza.BRUSH.get_size(),Vector2(1536,3328))
	assert_eq(Plaza.MEADOW.get_size(),Vector2(1536,3328))
	var far := Plaza.CENTER+Vector3(33.55/.707106781,0.,0.)*.5+Vector3(0.,.015,-33.55/.707106781)*.5
	assert_almost_eq(camp._patch_height(far),.002,.0001)
	assert_eq(camp._patch_height(far+Vector3(.1,0.,-.1)),far.y)
	assert_gt((camp.ground_plate.mesh as PlaneMesh).size.x*.5,33.6*.707106781+27.2/(2.*.54167522))
	for id: String in ["cart_1","cart_2","cart_3","cart_4","cart_5","cheval_1","cheval_2"]:
		assert_almost_eq(camp._patch_height(camp.objects[id].position+Vector3.UP*.015),.002,.0001)
	for sign_y: float in [-1.,1.]:
		var limit := 20.5 if sign_y<0. else 25.
		var edge := Plaza.CENTER+Vector3(.0,.015,.0)+Vector3(1.,0.,1.)*sign_y*limit
		assert_almost_eq(camp._patch_height(edge),.002,.0001)
		assert_eq(camp._patch_height(edge+Vector3(1.,0.,1.)*sign_y),edge.y)


func test_horst_painted_cut_and_screen() -> void:
	var camp: Plaza = add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	var tent := camp.pavilion
	var hall := camp.horst_ink
	var mat := hall.ink[hall.floor_disk]
	assert_eq(mat.get_shader_parameter("anchor"),tent.global_position)
	assert_ne(mat.get_shader_parameter("cover"),mat.get_shader_parameter("room"))
	assert_eq(Plaza.HorstInk.ROOM.get_size(),Vector2(1536,1536))
	assert_eq(Plaza.HorstInk.COVER.get_size(),Plaza.HorstInk.ROOM.get_size())
	var ground := camp.ground_plate.material_override as ShaderMaterial
	assert_same(ground.get_shader_parameter("hill"),Plaza.HILL)
	assert_eq(Plaza.HILL.get_size(),Vector2(4096,1792))
	assert_almost_eq(camp._patch_height(tent.position+Vector3.UP*.015),.002,.00001)
	camp.inspect(Vector2(55.2,82.4),7.)
	assert_eq(mat.get_shader_parameter("inside"),1.)
	assert_true(mat.get_shader_parameter("floor_layer"))
	var count := 0
	var cutouts := 0
	for part: MeshInstance3D in hall.ink:
		if part.mesh is QuadMesh and part.rotation.x==0.:
			var source := hall.frames[part] as ShaderMaterial
			assert_true(hall.ink[part].get_shader_parameter("stencil"))
			assert_same(hall.ink[part].get_shader_parameter("sheet"),source.get_shader_parameter("sheet"))
			assert_eq(hall.ink[part].get_shader_parameter("cell"),source.get_shader_parameter("cell"))
			cutouts+=1
		assert_eq(hall.ink[part].get_shader_parameter("inside"),1.)
		assert_ne(part.cast_shadow,GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		if hall.ink[part].get_shader_parameter("near_wall")==true:
			count+=1
	assert_gte(cutouts,2)
	assert_gt(count,0)
	camp.inspect(Vector2(56.,76.43),13.)
	assert_eq(mat.get_shader_parameter("outside"),0.,"У частокола справа от силуэта нет среза")
	camp.inspect(Vector2(52.4,79.7),11.)
	assert_eq(mat.get_shader_parameter("inside"),0.)
	assert_eq(mat.get_shader_parameter("outside"),1.)
	camp.set_painted(false)
	assert_false(hall.floor_disk.visible)
	for part: MeshInstance3D in hall.frames:
		assert_same(part.material_override,hall.frames[part])
	camp.inspect(Vector2(60.8,85.),13.)
	camp.set_painted(true)
	assert_true(hall.floor_disk.visible)
	assert_eq(mat.get_shader_parameter("outside"),0.)
	assert_same(hall.floor_disk.material_override,mat)


func test_northern_edge() -> void:
	var camp: Plaza = add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	var edge := camp.edge_ink
	var cam := camp.floor_view.camera
	for key: String in Plaza.EdgeInk.ART:
		var obj: Node3D = camp.objects[key]
		var count := 0
		for mesh: MeshInstance3D in obj.find_children("*","MeshInstance3D",false,false):
			if mesh in edge.decals:
				assert_false(mesh.visible)
				continue
			var mat := edge.ink[mesh]
			var tex: Texture2D = mat.get_shader_parameter("artwork")
			assert_same(tex,Plaza.EdgeInk.ART[key])
			var anchor: Vector3 = mat.get_shader_parameter("anchor")
			var uv := (cam.unproject_position(obj.global_position)-cam.unproject_position(anchor))*cam.size*160./cam.get_viewport().get_visible_rect().size.y
			var col: float = {"log_pile":1144.,"clearing_stumps":368.}.get(key,tex.get_width()*.5)
			assert_almost_eq(uv.x+tex.get_width()*.5,col,.05)
			count+=1
		assert_gt(count,0)
		assert_almost_eq(camp._patch_height(obj.position+Vector3.UP*.015),.002,.0001)
	assert_eq(Plaza.EdgeInk.ART["palisade"].get_size(),Vector2(2688,1152))
	assert_eq(Plaza.RIDGE.get_size(),Vector2(3840,1024))
	assert_eq(Plaza.LINK.get_size(),Vector2(1536,1024))
	camp.set_painted(false)
	for part: MeshInstance3D in edge.frames:
		assert_same(part.material_override,edge.frames[part])
	for part: MeshInstance3D in edge.decals:
		assert_true(part.visible)


func test_convoy_uses_local_ground_behind_wagons() -> void:
	var camp: Plaza = add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	var line := camp.wagon_ink
	assert_eq(line.wagons.size(),5)
	var soil := camp.ground_plate.material_override as ShaderMaterial
	for obj: Plaza.WagonInk.Prop in line.wagons:
		var mat := line.wagons[obj]
		assert_true(mat.get_shader_parameter("wagon"))
		assert_ne(mat.get_shader_parameter("artwork"),soil.get_shader_parameter("road"))
		assert_ne(mat.get_shader_parameter("artwork"),soil.get_shader_parameter("ford"))
	var cart: ShaderMaterial = line.wagons[camp.objects.cart_3 as Plaza.WagonInk.Prop]
	camp.inspect(Vector2(96.86,96.4),11.)
	assert_eq(cart.get_shader_parameter("outside"),1.)
	assert_true(camp.ground_plate.is_visible_in_tree())
	assert_same(soil.get_shader_parameter("road"),Plaza.ROAD)
	camp.inspect(Vector2(89.,88.),13.)
	assert_eq(cart.get_shader_parameter("outside"),0.)
	camp.set_painted(false)
	for part: MeshInstance3D in line.frames:
		assert_same(part.material_override,line.frames[part])
	camp.set_painted(true)
	for part: MeshInstance3D in line.frames:
		assert_same(part.material_override,line.ink[part])


func test_wagons_stay_whole_beside_the_path() -> void:
	var camp := add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	# Центры клеток из игровой съёмки. У пятой телеги снято колесо,
	# и проверка по габаритам наклонённого кузова давала ложное перекрытие.
	var beside: Array[Vector2] = [Vector2(96.5,85.5), Vector2(96.5,90.5),
			Vector2(96.5,96.5), Vector2(72.5,98.5), Vector2(78.5,99.5)]
	for zoom: float in [7.,13.]:
		for i: int in beside.size():
			var key := "cart_%d" % (i+1)
			camp.inspect(beside[i], zoom)
			var wagon := camp.objects[key] as Plaza.WagonInk.Prop
			assert_eq(wagon.screen_cut, 0., key)
			assert_eq(camp.wagon_ink.wagons[wagon].get_shader_parameter("outside"), 0., key)
		camp.inspect(Vector2(96.86,96.4), zoom)
		assert_eq(camp.objects.cart_3.screen_cut, 1., "Перекрытие у борта по-прежнему работает")


func test_wagon_contact_tracks_axle_and_reverses_with_load() -> void:
	var camp := add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	var line := camp.wagon_ink
	assert_eq(line.contacts.size(), 5)
	var axis := camp.floor_view.camera.global_basis.z
	for wagon: Plaza.WagonInk.Prop in line.wagons:
		var patch := line.contacts[wagon]
		var contact := patch.material_override as ShaderMaterial
		assert_same(patch.get_parent(), wagon)
		assert_eq(patch.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_eq(contact.get_shader_parameter("front_axis"), wagon.front_axis)
		assert_eq(contact.get_shader_parameter("repair"), wagon.cargo == "repair")
		assert_true(patch.visible)
		var blocked := wagon.global_position - axis * .5
		var clear := wagon.global_position + axis * 5.
		wagon.track(clear, axis, 1.)
		for fraction: float in [.5, .25, 0.]:
			var point := blocked if fraction == .5 else clear
			wagon.track(point, axis, wagon.TIME * (.5 if fraction == .5 else .25))
			line.sync(point)
			assert_almost_eq(float(contact.get_shader_parameter("outside")), fraction, .001)
			assert_eq(line.wagons[wagon].get_shader_parameter("outside"), contact.get_shader_parameter("outside"))
		for mesh: MeshInstance3D in wagon.find_children("*","MeshInstance3D",true,false):
			if mesh != patch and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				assert_same(mesh.material_override, line.wagons[wagon])
	camp.set_painted(false)
	for patch: MeshInstance3D in line.contacts.values():
		assert_false(patch.visible)


func test_roof_clearance_keeps_the_room_closed_outside() -> void:
	var camp := add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	var canopy := camp.horst_ink.ink[camp.horst_ink.floor_disk]
	for zoom: float in [7.,13.]:
		camp.inspect(Vector2(55.5,78.5), zoom)
		assert_eq(canopy.get_shader_parameter("outside"), 1.)
		assert_eq(canopy.get_shader_parameter("inside"), 0.)
		assert_between(float(canopy.get_shader_parameter("radius")), .30, .55)
		camp.inspect(Vector2(48.5,92.5), zoom)
		assert_eq(canopy.get_shader_parameter("outside"), 0.)
		assert_eq(camp.mill.screen_cut, 1.)
		assert_eq(camp.mill.inside_cut, 0.)
		camp.inspect(Vector2(54.5,98.5), zoom)
		assert_eq(camp.mill.screen_cut, 0.)
		assert_eq(camp.mill.inside_cut, 1.)


func test_mill_floor_wear_is_confined_to_paving() -> void:
	var camp := add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	camp.inspect(Vector2(54.5,98.5), 7.)
	var paving := 0
	for part: MeshInstance3D in camp.mill_ink.ink:
		var mat := camp.mill_ink.ink[part]
		if not mat.get_shader_parameter("mill") or mat.get_shader_parameter("moving") or not part.mesh is ArrayMesh:
			continue
		var uv: Variant = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
		if uv == null or uv.is_empty() or uv[0].y < .5:
			continue
		paving += 1
		assert_same(part.get_parent(), camp.mill)
		assert_almost_eq(part.get_aabb().end.y, Plaza.Mill.FLOOR_HEIGHT, .001)
		assert_eq(mat.get_shader_parameter("inside"), 1.)
		assert_false(mat.get_shader_parameter("near_wall"))
	assert_eq(paving, 1, "Роспись пола отделена от стен, мешков и привода")


func test_ford_tree_and_wind() -> void:
	var camp: Plaza = add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	var ford := camp.ford_ink
	assert_same(ford.tree,camp.objects.hanging_tree)
	assert_true(ford.tree.is_visible_in_tree())
	assert_almost_eq(ford.tree.pivot.global_position.y,3.76,.001)
	assert_eq(ford.tree.pivot.position,Vector3(-1.85,3.76,.04))
	assert_eq(ford.tree.figure.scene_file_path,"res://assets/characters/beggar/beggar_rigged.glb")
	assert_true(ford.tree.pivot.is_ancestor_of(ford.tree.figure))
	assert_gt(ford.clothes.size(),0)
	var rig := ford.tree.figure.find_child("GeneralSkeleton",true,false) as Skeleton3D
	var neck := rig.get_bone_global_pose(rig.find_bone("Neck")).origin
	var contact := ford.tree.pivot.to_local(rig.to_global(neck))
	assert_lt(contact.distance_to(Vector3(0,-1.78,.075)),.001)
	for side: String in ["Left","Right"]:
		var wrist := rig.get_bone_global_pose(rig.find_bone(side+"Hand")).origin
		assert_lt(wrist.y,neck.y-.35)
		assert_lt(wrist.z,neck.z)
	assert_true(ford.tree.tips.is_visible_in_tree())
	assert_gt(ford.canopy.size(),1)
	# Раскладка воды задаёт северный берег реки на Z=102.6.
	# Проверяем весь кузов, оглобли и снятое колесо, включая наклон оси.
	for id: String in ["cart_4","cart_5"]:
		var nearest := -INF
		for part: MeshInstance3D in camp.objects[id].find_children("*","MeshInstance3D",true,false):
			if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				continue
			var vertices: PackedVector3Array = part.mesh.get_faces()
			var frame := part.global_transform
			for vertex: Vector3 in vertices:
				nearest = maxf(nearest,(frame*vertex).z)
		assert_gt(nearest,99.)
		assert_lt(nearest,102.6,id)
	var angle := ford.tree.pivot.rotation.z
	camp.set_phase(.08)
	assert_ne(ford.tree.pivot.rotation.z,angle)
	assert_lt(absf(ford.tree.pivot.rotation.z),.02)
	var tree_at := Vector2(ford.tree.position.x,ford.tree.position.z)
	camp.inspect(tree_at-Vector2(1.6,1.6),7.)
	for mat: ShaderMaterial in ford.canopy:
		assert_eq(mat.get_shader_parameter("cut"),1.)
		if not mat.get_shader_parameter("figure"):
			assert_same(mat.get_shader_parameter("ink"),Plaza.FordInk.OAK)
	camp.inspect(tree_at+Vector2(2.6,2.6),13.)
	for mat: ShaderMaterial in ford.canopy:
		assert_eq(mat.get_shader_parameter("cut"),0.)
	for key: String in ["hanging_tree","latrine","laundry","hitching_rail"]:
		var obj: Node3D = camp.objects[key]
		assert_almost_eq(camp._patch_height(obj.position+Vector3.UP*.015),.002,.0001)
		for mesh: MeshInstance3D in obj.find_children("*","MeshInstance3D",true,false):
			if mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				assert_false(ford.ink.has(mesh))
			elif mesh in ford.clothes:
				assert_eq(mesh.cast_shadow,GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
				for i: int in mesh.mesh.get_surface_count():
					var source := mesh.mesh.surface_get_material(i) as StandardMaterial3D
					var cloth := mesh.get_active_material(i) as ShaderMaterial
					assert_same(cloth,ford.clothes[mesh][i])
					assert_not_null(source.albedo_texture)
					assert_same(cloth.get_shader_parameter("ink"),source.albedo_texture)
			elif mesh in ford.decals:
				assert_false(mesh.visible)
			else:
				assert_same(mesh.material_override,ford.ink[mesh])
	camp.set_painted(false)
	for part: MeshInstance3D in ford.clothes:
		for i: int in part.mesh.get_surface_count():
			assert_same(part.get_active_material(i),part.mesh.surface_get_material(i))
	for part: MeshInstance3D in ford.frames:
		assert_same(part.material_override,ford.frames[part])



func test_sivy_shell_and_horst_trim() -> void:
	var camp: Plaza = add_child_autofree(Square.instantiate()) as Plaza
	camp.set_process(false)
	var tent: Node3D = camp.objects.sivy_tent
	var ink := camp.squad_ink
	var roof := tent.get_node("Sivy/Roof_flax") as MeshInstance3D
	var wall := tent.get_node("Sivy/Wall_flax") as MeshInstance3D
	var bed := tent.get_node("Sivy/Room_slate") as MeshInstance3D
	assert_true(ink.ink[roof].get_shader_parameter("near_side"))
	assert_false(ink.ink[wall].get_shader_parameter("near_side"))
	assert_true(ink.ink[bed].get_shader_parameter("furnishings"))
	assert_eq(ink.ink[roof].get_shader_parameter("lift"),.61)
	camp.inspect(Vector2(83.56,86.54),7.)
	assert_eq(ink.ink[bed].get_shader_parameter("opening"),1.)
	assert_true(camp.horst_ink.regalia.visible)
	assert_true(camp.horst_ink.standard.visible)
	var banner := camp.horst_ink.standard.get_child(-1) as MeshInstance3D
	assert_eq(banner.cast_shadow,GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED)
	var mat := tent.get_node("Sivy/Mat_mat") as MeshInstance3D
	assert_true(ink.ink[mat].get_shader_parameter("door_mat"))
	assert_almost_eq(mat.get_aabb().size.x,.71,.001)
	assert_almost_eq(mat.get_aabb().size.z,1.,.001)
	assert_almost_eq(mat.get_aabb().position.y,camp.ground_plate.position.y+.001,.0001)
	assert_eq(mat.rotation,Vector3.ZERO)
	assert_gt(camp.horst_ink.awning_shadows.size(),0)
	assert_false(camp.horst_ink.awning_shadows[0].visible)
	camp.inspect(Vector2(55.2,82.4),7.)
	assert_true(camp.horst_ink.awning_shadows[0].visible)
	assert_false(camp.horst_ink.standard.visible)
	assert_eq(ink.ink[roof].get_shader_parameter("opening"),0.)
	camp.set_painted(false)
	assert_false(roof.is_visible_in_tree())
	assert_false(camp.horst_ink.regalia.visible)
	assert_true(ink.sivy.original[0].visible)
	camp.set_painted(true)
	assert_true(roof.is_visible_in_tree())
	assert_false(ink.sivy.original[0].visible)
	var soil := camp.ground_plate.material_override as ShaderMaterial
	assert_same(soil.get_shader_parameter("verge_map"),Plaza.VERGE)
	assert_eq(soil.get_shader_parameter("verge_center"),Plaza.VERGE_CENTER)
