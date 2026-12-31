extends GutTest

const Layer = preload("res://scenes/levels/forest/forest.gd")
const Atlas = preload("res://scenes/levels/forest/atlas.gd")
const SCENE = preload("res://scenes/levels/forest/forest.tscn")


func test_only_recent_contacts_are_kept_and_expire_together() -> void:
	var layer: Layer = SCENE.instantiate()
	layer.populate = false
	add_child_autofree(layer)
	for i: int in Layer.IMPACT_LIMIT+1:
		layer._impact(Vector3(i,0.,1.),Vector2.RIGHT,1.)
	assert_eq(layer._impacts.size(),Layer.IMPACT_LIMIT)
	assert_eq(layer._impacts[0].x,1.)
	layer._advance_impacts(1.)
	assert_true(layer._impacts.is_empty())
	assert_true(layer._directions.is_empty())
	assert_eq(layer.inks[0].get_shader_parameter("impact_count"),0)


func test_layout_uses_forest_and_keeps_clearing_open() -> void:
	var layout: Array = JSON.parse_string(FileAccess.get_file_as_string(Layer.LAYOUT))
	var ground: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/art/ground/ground_layout.json"))
	var zones: Dictionary[String,PackedVector2Array] = {}
	for region: Dictionary in ground.regions:
		var polygon := PackedVector2Array()
		for xy: Array in region.polygon:
			polygon.append(Vector2(xy[0],xy[1]))
		zones[region.id] = polygon
	var used: Dictionary = {}
	var kinds: Dictionary = {}
	var planted: Dictionary = {}
	var fringe := 0
	for row: Dictionary in layout:
		var p := Vector2(row.cell[0],row.cell[1])
		var kind := Atlas.KINDS.find(row.type)
		var id: int = Atlas.mesh_id(row.type,int(row.variant))
		var valid: Array = [0.,1.,2.,3.] if kind==0 else [0.,1.]
		if p!=p.floor() or used.has(p) or kind<0 or row.variant not in valid:
			fail_test(str(row))
			return
		used[p] = true
		kinds[id] = true
		var point := p+Vector2.ONE*.5
		var inside := false
		for zone: String in zones:
			if Geometry2D.is_point_in_polygon(point,zones[zone]):
				if not zone.begins_with("forest"):
					fail_test(str(row,zone))
					return
				planted[zone] = true
				inside = true
		if not inside:
			fringe += 1
			if row.type not in ["bush","fern"]:
				fail_test(str(row))
				return
		if kind==0:
			var diameter: float = Atlas.RADII[id]*2.*row.scale
			if diameter<.5 or diameter>.7 or typeof(row.mirror)!=TYPE_BOOL:
				fail_test(str(row))
				return
		if kind<4:
			var height: float = Atlas.HEIGHTS[id]*row.scale
			if height<[16.,8.,3.,1.][kind] or height>[22.,12.,6.,2.][kind]:
				fail_test(str(row))
				return
	assert_eq(kinds.size(),18)
	assert_eq(planted.size(),3)
	assert_gt(fringe,0)


func test_shared_geometry_and_wind_masks() -> void:
	var layer: Layer = SCENE.instantiate()
	add_child_autofree(layer)
	var total := 0
	var meshes: Dictionary = {}
	for node: MultiMeshInstance3D in layer.get_children():
		total += node.multimesh.instance_count
		meshes[node.multimesh.mesh] = true
		var is_bush := node.multimesh.mesh in [layer.meshes[6],layer.meshes[7]]
		var is_fern := node.multimesh.mesh in [layer.meshes[8],layer.meshes[9]]
		var ink := node.material_override as ShaderMaterial
		assert_same(ink.shader,Layer.BUSH_INK if is_bush or is_fern else Layer.INK)
		if is_fern:
			assert_same(ink,layer.fern_ink)
			assert_true(ink.get_shader_parameter("fern"))
			assert_same(ink.get_shader_parameter("sheet"),layer.inks[3].get_shader_parameter("sheet"))
	assert_eq(meshes.size(),18)
	assert_gt(total,layer.get_child_count())
	for id: int in [0,1,2,3,4,5,16,17]:
		var arrays := layer.meshes[id].surface_get_arrays(0)
		var weights: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		assert_eq(weights[-1],Vector2.ZERO)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		assert_lte(vertices[-1].y,2.5)
		assert_gt(weights[0].x,.5)
		assert_eq(weights[0].y,1.)


func test_birch_feet_follow_both_painted_trunks_at_ground_level() -> void:
	var layer: Layer = add_child_autofree(SCENE.instantiate())
	for id: int in [2,3]:
		var ink := layer.inks[Atlas.sheet(id)]
		assert_true(ink.get_shader_parameter("birch"))
		assert_same(ink.get_shader_parameter("sheet"),preload("res://assets/trees/birch.png"))
		var arrays := layer.meshes[id].surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var axis := .25 if id==2 else .746
		var ring := Rect2(Vector2(axis,.888),Vector2.ZERO)
		for i: int in vertices.size():
			if is_zero_approx(vertices[i].y):
				ring = ring.expand(uv[i])
		# Нижняя окружность захватывает и кору, и землю ниже обреза листа.
		assert_almost_eq(ring.get_center(),Vector2(axis,.888),Vector2(.001,.001))
		assert_gt(ring.end.y,.896)
		assert_lt(ring.position.y,.884)
		assert_gt(ring.size.x,.022)
	assert_false(layer.inks[0].get_shader_parameter("birch"))


func test_leaning_crown_follows_mirrored_tip() -> void:
	var view := Basis.from_euler(Atlas.VIEW*PI/180.)
	var behind := Vector3(-1.,0.,-1.).normalized()*14.
	for sign_x: float in [-1.,1.]:
		var point := behind+view.x*sign_x*3.
		assert_true(Layer.obscures(point,view,Vector3.ZERO,19.,3.4,1.55,sign_x*3.))
		assert_false(Layer.obscures(point,view,Vector3.ZERO,19.,3.4,1.55,-sign_x*3.))


func test_foliage_tracks_all_camp_figures_and_clears_empty_frame() -> void:
	var layer: Layer = SCENE.instantiate()
	layer.populate = false
	add_child_autofree(layer)
	var party: Array[Vector3] = []
	for i: int in 14:
		party.append(Vector3(i,0.,3.))
	layer.follow(party,Basis.IDENTITY,.3)
	assert_eq(layer.light_centers.size(),14)
	layer.follow([],Basis.IDENTITY,.3)
	assert_true(layer.light_centers.is_empty())
	assert_eq(layer.inks[0].get_shader_parameter("figure_count"),0)


func test_two_figures_fade_and_restore_independent_crowns() -> void:
	var layer: Layer = SCENE.instantiate()
	layer.populate = false
	add_child_autofree(layer)
	layer.plant([{"cell":[6,6],"type":"spruce","variant":0,"rotation":0.,"scale":1.},
			{"cell":[16,6],"type":"spruce","variant":0,"rotation":0.,"scale":1.}])
	var view := Basis.from_euler(Atlas.VIEW*PI/180.)
	var first := Vector3(3.,0.,3.)
	var second := Vector3(13.,0.,3.)
	layer.follow([first,second],view,.15)
	assert_eq(layer.fading.size(),2)
	for branch: Layer.Branch in layer.fading:
		assert_almost_eq(branch.data.b,.5,.001)
	layer.follow([second],view,.3)
	assert_eq(layer.fading.size(),1)
	assert_eq(layer.lift,.5)
	if layer.fading.size()==1:
		assert_eq(layer.fading[0].foot.x,16.5)
		assert_eq(layer.fading[0].data.b,1.)
	layer.follow([Vector3(20.,0.,10.)],view,.3)
	assert_true(layer.fading.is_empty())
	assert_eq(layer.lift,0.)


func test_forest_opens_only_for_visible_cells_and_follows_head_and_smoke() -> void:
	TestKit.reset()
	var game := preload("res://scenes/levels/live_camp.tscn").instantiate()
	game.profile = TestKit.run_path("forest_sight/")
	game.layout.config.spawn = [36,58]
	add_child_autofree(game)
	Clock.running = false
	var forest: Layer = game.view().get_node("CampBackdrop/Forest")
	var front := Vector2i(39,57)
	var back := Vector2i(34,58)
	WorldState.noah_dir = 0
	assert_eq(Layer.sight_cells(),StealthOverlay.visible_cells(["noah"]))
	game.session.config.raid.units.g_cutter = [39,57]
	game.session.config.raid.units.g_archer = [34,58]
	game.session.config.raid.heading = 0
	game.session._on_station_used("weapon_rack","")
	for direction: int in [0,4,0]:
		WorldState.noah_dir = direction
		forest._update_sight(true)
		var lit := Layer.sight_cells()
		assert_eq(lit.has(front),direction==0)
		assert_eq(lit.has(back),direction==4)
		assert_eq(lit.has(front),Combat.noah_sees("g_cutter"))
		assert_eq(lit.has(back),Combat.noah_sees("g_archer"))
	forest._blend_sight(Layer.SIGHT_TIME)
	var corner := Vector2i(forest.inks[0].get_shader_parameter("sight_corner"))
	assert_eq(forest._mask.get_pixelv(front-corner).r,1.)
	var from := CombatGrid.noah()
	var mid := (from + Combat.pos(WorldState.combat,"g_cutter")) / 2
	for y: int in [mid.y, mid.y + 1]:
		WorldState.combat.smoke.append([mid.x,y,3])
	forest._update_sight(true)
	assert_false(Combat.noah_sees("g_cutter"))
	assert_eq(forest._mask.get_pixelv(front-corner).r,0.)
	# Обнаружение меняется сразу, роспись растворяется за долю секунды.
	assert_eq(forest._shown.get_pixelv(front-corner).r,1.)
	forest._blend_sight(Layer.SIGHT_TIME*.5)
	var half := forest._shown.get_pixelv(front-corner).r
	assert_almost_eq(half,.5,.005)
	WorldState.noah_dir = 4
	forest._update_sight(true)
	assert_eq(forest._shown.get_pixelv(front-corner).r,half)
	forest._blend_sight(Layer.SIGHT_TIME)
	assert_eq(forest._shown.get_pixelv(front-corner).r,0.)
	assert_eq(forest._shown.get_pixelv(back-corner).r,1.)
	# В headless у ImageTexture.get_image остаётся первая загрузка.
	if DisplayServer.get_name()!="headless":
		assert_eq(forest._sight.get_image().get_pixelv(front-corner).r,0.)
	forest._update_sight(false)
	assert_false(forest.inks[0].get_shader_parameter("has_sight"))
	LoopManager.booted = false
	TestKit.reset()
	Thoughts.clear()


func test_reveal_does_not_change_visibility_or_permanent_transparency() -> void:
	var actor := Node3D.new()
	add_child_autofree(actor)
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	actor.add_child(part)
	Layer._reveal_actor(actor)
	assert_gt(part.transparency,.9)
	actor.hide()
	await get_tree().create_timer(.45).timeout
	assert_false(actor.visible)
	assert_eq(part.transparency,0.)


func test_fighter_fade_cancels_on_return_and_disables_picking() -> void:
	var view := WorldView.new()
	autofree(view)
	var actor := Node3D.new()
	add_child_autofree(actor)
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	actor.add_child(part)
	var unit := {"node":actor,"body":part}
	view._pickable.append(part)
	view._show_fighter(unit,false,true)
	assert_false(view._pickable.has(part))
	var fade: Tween = unit.sight_fade
	fade.custom_step(.15)
	assert_between(part.transparency,.1,.9)
	view._show_fighter(unit,true,false)
	assert_true(actor.visible)
	assert_eq(part.transparency,0.)
	assert_eq(view._pickable.count(part),1)
	view._show_fighter(unit,false,true)
	unit.sight_fade.custom_step(.35)
	assert_false(actor.visible)
	assert_eq(part.transparency,0.)
	assert_false(unit.has("sight_fade"))


func test_forest_obstacles_distinguish_low_cover_from_standing_trees() -> void:
	TestKit.reset()
	var layout := preload("res://scenes/levels/camp_grid.gd").new()
	ArcData.overlay["map.json"] = layout.terrain
	Grid.build()
	var trees: Array = JSON.parse_string(FileAccess.get_file_as_string(Layer.LAYOUT))
	for tree: Dictionary in trees:
		if tree.type not in ["spruce","sapling","birch","stump","log","boulder"]:
			continue
		var cell := Vector2i(tree.cell[0],tree.cell[1])
		assert_false(Grid.is_walkable(cell),str(tree.type,cell))
		assert_eq(Grid.blocks_sight(cell),tree.type not in ["stump","log"],str(tree.type,cell))
	# На маршруте осмотра: молодая ель (34,61), пень (31,47), бревно (37,61).
	assert_false(Perception.line_clear(Vector2i(33,61),Vector2i(35,61)))
	assert_true(Perception.line_clear(Vector2i(30,47),Vector2i(32,47)))
	assert_true(Perception.line_clear(Vector2i(36,61),Vector2i(38,61)))
	var path := Grid.astar.get_id_path(Vector2i(33,61),Vector2i(35,61))
	assert_false(path.is_empty())
	assert_false(path.has(Vector2i(34,61)))
	TestKit.reset()


func test_ferns_follow_steps_and_recover_without_becoming_bushes() -> void:
	var layer: Layer = SCENE.instantiate()
	layer.populate = false
	add_child_autofree(layer)
	layer.plant([{"cell":[3,4],"type":"fern","variant":0,"rotation":8.,"scale":1.},
			{"cell":[6,4],"type":"fern","variant":1,"rotation":-8.,"scale":1.,"mirror":true}])
	assert_eq(layer.ferns.size(),2)
	assert_true(layer.shrubs.is_empty())
	var hero := Node3D.new()
	add_child_autofree(hero)
	layer.hero = hero
	var other := Node3D.new()
	add_child_autofree(other)
	other.add_to_group("forest_figures")
	hero.position = layer.ferns[0].foot+Vector3(.1,0.,-.1)
	other.position = layer.ferns[1].foot
	layer._process(.1)
	assert_eq(layer.ferns[0].data.b,1.)
	assert_eq(layer.ferns[1].data.b,1.)
	assert_almost_eq(layer.ferns[0].data.g,.1,.001)
	assert_almost_eq(layer.ferns[0].data.a,-.1,.001)
	hero.position = Vector3.ZERO
	layer._process(.6)
	assert_almost_eq(layer.ferns[0].data.b,.5,.001)
	assert_eq(layer.ferns[1].data.b,1.)
	other.hide()
	layer._process(.6)
	assert_eq(layer.ferns[0].data.b,0.)
	layer._process(.6)
	assert_eq(layer.ferns[1].data.b,0.)


func test_bushes_part_near_visible_characters_and_recover_after_he_leaves() -> void:
	var layer: Layer = SCENE.instantiate()
	layer.populate = false
	add_child_autofree(layer)
	var actor := Node3D.new()
	add_child_autofree(actor)
	layer.hero = actor
	layer.plant([{"cell":[3,5],"type":"bush","variant":0,"rotation":0.,"scale":1.},
			{"cell":[6,5],"type":"bush","variant":1,"rotation":8.,"scale":1.,"mirror":true},
			{"cell":[3,4],"type":"fern","variant":0,"rotation":0.,"scale":1.}])
	assert_eq(layer.shrubs.size(),2)
	for id: int in [6,7]:
		# Ветки больше не требуют разрезания запечённого рисунка.
		assert_same(layer.meshes[id],load("res://assets/trees/%02d.res"%id))
	for bush: Layer.Branch in layer.shrubs:
		actor.position = bush.foot
		layer._process(.07)
		assert_almost_eq(bush.data.b,.5,.001)
		layer._process(.2)
		layer._process(2.)
		assert_eq(bush.data.b,1.)
		assert_true(layer.fading.is_empty())
		for other: Layer.Branch in layer.shrubs:
			if other!=bush:
				assert_eq(other.data.b,0.)
		actor.position = Vector3.ZERO
		layer._process(.75)
		assert_almost_eq(bush.data.b,.5,.001)
		actor.position = bush.foot
		layer._process(.14)
		assert_eq(bush.data.b,1.)
		actor.position = bush.foot+bush.lateral*.45
		layer._process(.1)
		assert_gt(bush.data.a,1.)
		actor.position = bush.foot-bush.lateral*.45
		layer._process(.1)
		assert_lt(bush.data.a,1.)
		var contact := bush.data.a
		actor.hide()
		layer._process(.1)
		assert_eq(bush.data.a,contact)
		layer._process(1.5)
		assert_eq(bush.data.a,1.)
		assert_eq(bush.data.b,0.)
		actor.show()
	var resident := Node3D.new()
	add_child_autofree(resident)
	resident.add_to_group("forest_figures")
	resident.position = layer.shrubs[0].foot
	actor.position = layer.shrubs[1].foot
	layer._process(.2)
	assert_eq(layer.shrubs[0].data.b,1.)
	assert_eq(layer.shrubs[1].data.b,1.)
	resident.hide()
	layer._process(1.5)
	assert_eq(layer.shrubs[0].data.b,0.)
	assert_eq(layer.shrubs[1].data.b,1.)
	resident.show()
	var shared := layer.shrubs[1]
	actor.position = shared.foot-shared.lateral*.45
	resident.position = shared.foot+shared.lateral*.15
	layer._process(.2)
	assert_gt(shared.data.a,1.)
	resident.hide()
	layer._process(.2)
	assert_lt(shared.data.a,1.)


func test_bush_holds_contact_during_release_and_resets_at_rest() -> void:
	var layer: Layer = SCENE.instantiate()
	layer.populate = false
	add_child_autofree(layer)
	layer.plant([{"cell":[3,5],"type":"bush","variant":0,"rotation":0.,"scale":1.},
			{"cell":[8,7],"type":"bush","variant":1,"rotation":-8.,"scale":1.,"mirror":true}])
	for bush: Layer.Branch in layer.shrubs:
		var outer := bush.lateral*bush.radius*.78
		layer._bend_bushes(.033,[bush.foot-outer])
		assert_almost_eq(bush.data.a,1.-minf(.76,outer.dot(bush.lateral))*.5,.001)
		layer._bend_bushes(.4,[bush.foot])
		var contact := bush.data.a
		layer._bend_bushes(.1,[bush.foot+outer])
		assert_eq(bush.data.a,contact)
		assert_between(bush.data.b,.9,.99)
		layer._bend_bushes(1.5,[])
		assert_eq(bush.data.a,1.)
		assert_eq(bush.data.b,0.)
		layer._bend_bushes(.033,[bush.foot+outer])
		assert_gt(bush.data.a,1.)
		layer._bend_bushes(1.5,[])


func test_bush_scale_matches_contact_and_keeps_anchor() -> void:
	var layer: Layer = SCENE.instantiate()
	layer.populate = false
	add_child_autofree(layer)
	layer.plant([{"cell":[3,5],"type":"bush","variant":0,"rotation":8.,"scale":1.03},
			{"cell":[8,7],"type":"bush","variant":1,"rotation":-8.,"scale":1.01,"mirror":true},
			{"cell":[3,4],"type":"fern","variant":0,"rotation":0.,"scale":1.}])
	assert_eq(layer.shrubs.size(),2)
	for bush: Layer.Branch in layer.shrubs:
		var low := bush.batch.mesh == layer.meshes[6]
		var expected := .90*(1.03 if low else 1.01)
		assert_eq(bush.foot,Vector3(3.5,0.,5.5) if low else Vector3(8.5,0.,7.5))
		assert_almost_eq(bush.lateral.length(),1./expected,.0001)
		# В headless у MultiMesh нет буфера отрисовки, чтение всегда даёт единичную матрицу.
		if DisplayServer.get_name()!="headless":
			var transform := bush.batch.get_instance_transform(bush.slot)
			assert_eq(transform.origin,bush.foot)
			for axis: Vector3 in [transform.basis.x,transform.basis.y,transform.basis.z]:
				assert_almost_eq(axis.length(),expected,.0001)
		assert_almost_eq(bush.radius,expected*(1.22 if low else 1.4),.0001)
	assert_almost_eq(layer.ferns[0].radius,.92,.0001)
