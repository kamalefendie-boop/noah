extends GutTest
## Предметы лагеря из Blender (#489): модель, контур, содержимое видно и пропадает вместе с состоянием.
const Painted = preload("res://scenes/levels/camp_objects.gd")
const Signs = preload("res://scenes/environment_signs.gd")
const Fall = preload("res://wash/cask_fall.gd")


class MainCamp extends "res://scenes/exploration/exploration.gd":
	func _ready() -> void:
		_show_start()


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false
	SessionLog.stop()
	TestKit.reset()


func test_fall_rotates_towards_wet_ground_and_settles_on_the_bilge() -> void:
	var wet: Array[Vector3] = [Vector3.LEFT * .75, Vector3.RIGHT * .75, Vector3.BACK * .75]
	for dir: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.BACK]:
		assert_eq(Fall.heading(Vector3.ZERO, dir, wet), dir)
		assert_eq(Fall.pose(dir, 0.), Transform3D.IDENTITY)
		var half: Transform3D = Fall.pose(dir, Fall.LAND * .5)
		assert_between(half.basis.y.dot(dir), .1, .95)
		var landing: Transform3D = Fall.pose(dir, Fall.LAND)
		var rest: Transform3D = Fall.pose(dir, Fall.END)
		assert_almost_eq(rest.basis.y.dot(dir), 1., .001)
		assert_almost_eq(rest.origin.y, .395, .001)
		assert_gt(rest.origin.distance_to(landing.origin), .02, "короткий перекат")
		assert_eq(rest, Fall.pose(dir, Fall.END + 2.))
		for i: int in range(ceili(Fall.END * 30.) + 1):
			var p := Fall.pose(dir, i / 30.)
			# Высота задаётся в локальных координатах до переноса модели.
			var low := minf(p.origin.y, (p * (Vector3.UP * .94)).y)
			assert_gte(low - .315 * absf(p.basis.y.dot(dir)), -.001, "обод над землёй")
			# Девять сечений деревянного корпуса из tools/art/props/build.py.
			var slope := Vector2(p.basis.x.y, p.basis.z.y).length()
			var bottom := INF
			for ring: int in 9:
				var center := p * (Vector3.UP * (.94 * ring / 8.))
				var radius := .315 + .08 * sin(PI * ring / 8.)
				bottom = minf(bottom, center.y - radius * slope)
			assert_almost_eq(bottom, 0., .001, "корпус касается земли весь перекат")


func test_lower_rim_holds_until_weight_shifts_and_mouth_lands_first() -> void:
	var dir := Vector3(3., 0., -4.).normalized()
	var edge := dir * Fall.RIM
	for t: float in [.04, .12, .20, .26]:
		var p := Fall.pose(dir, t)
		assert_almost_eq(p * edge, edge, Vector3.ONE * .001, "обод стоит на месте")
	var at := Fall.lip(Fall.pose(dir, Fall.LAND), dir)
	assert_between(at.y, .05, .13)
	assert_almost_eq(at.dot(dir), Fall.REACH, .02)
	assert_gt(Fall.HIT, Fall.POUR)
	assert_gt(Fall.END - Fall.HIT, 1.5)


func test_body_moves_over_the_rim_before_gravity_accelerates_it() -> void:
	var previous := 0.
	for i: int in 65:
		var t := i*Fall.LAND/64.
		var p := Fall.pose(Vector3.RIGHT,t)
		var center := p * (Vector3.UP*.47)
		assert_gte(center.x, previous-.0001)
		previous = center.x
	assert_gt(previous, .75, "центр прошёл через обод, дно не уехало назад")
	var crest := Fall.tilt_at(.45)-Fall.tilt_at(.35)
	assert_gt(Fall.tilt_at(.2)-Fall.tilt_at(.1),crest)
	assert_gt(Fall.tilt_at(Fall.LAND)-Fall.tilt_at(Fall.LAND-.1),1.7*crest)
	assert_lt(Fall.tilt_at(.04), .025, "разгон от толчка")
	assert_gt(Fall.tilt_at(Fall.LAND+.1),PI*.5)


func test_flow_thins_and_front_stops_gradually_after_the_stream_ends() -> void:
	var duration := Fall.END - Fall.HIT
	assert_gt(Fall.EMPTY - Fall.LAND, 2.)
	assert_gt(Fall.END - Fall.EMPTY, 1.)
	assert_eq(Fall.pressure(Fall.LAND), 1.)
	assert_almost_eq(Fall.pressure((Fall.LAND+Fall.EMPTY)*.5), .25, .001)
	assert_eq(Fall.pressure(Fall.EMPTY), 0.)
	assert_eq(Fall.advance(Fall.HIT), 0.)
	var speed := INF
	for i: int in 8:
		var second := Fall.HIT + i * duration/8.
		var step := Fall.advance(second+duration/8.) - Fall.advance(second)
		assert_gt(step, 0.)
		assert_lt(step, speed)
		speed = step
	assert_lt(Fall.advance(Fall.EMPTY), 1.)
	assert_lt(1.-Fall.advance(Fall.END-.1), .001)
	assert_eq(Fall.advance(Fall.END+5.), 1.)


func test_oil_has_no_wine_ladle_and_leaves_the_shared_mesh_intact() -> void:
	var oil := Painted.new()
	var wine := Painted.new()
	for thing: Painted in [oil,wine]:
		add_child_autofree(thing)
		thing.setup("wine_cask")
	var original := wine.fill.mesh
	Fall.prepare_oil(oil)
	assert_eq(wine.fill.mesh, original)
	assert_ne(oil.fill.mesh, original)
	assert_gt(wine.fill.get_aabb().end.y, Fall.HEIGHT)
	assert_almost_eq(oil.fill.get_aabb().end.y, Fall.FILL_LEVEL, .001)
	assert_almost_eq(oil.fill.get_aabb().size.x, Fall.RIM*2., .001)
	assert_eq(oil.fill.material_override.albedo_color, Painted.OIL)


func test_stream_falls_from_the_moving_lip_and_meets_the_surface() -> void:
	var dir := Vector3(3.,0.,-4.).normalized()
	var start := Fall.jet_at(dir,Fall.POUR,Fall.POUR)
	assert_eq(start, Fall.lip(Fall.pose(dir,Fall.POUR),dir))
	var half := Fall.jet_at(dir,Fall.POUR,(Fall.POUR+Fall.HIT)*.5)
	var hit := Fall.jet_at(dir,Fall.POUR,Fall.HIT)
	assert_almost_eq(hit.y,Fall.SURFACE,.0001)
	assert_gt(half.y,(start.y+hit.y)*.5)
	assert_almost_eq(half.dot(dir),(start.dot(dir)+hit.dot(dir))*.5,.001)
	for i: int in 90:
		var t := Fall.HIT+i*(Fall.EMPTY-Fall.HIT)/90.
		var oldest := Fall.first_in_air(dir,t)
		assert_almost_eq(Fall.jet_at(dir,oldest,t).y,Fall.SURFACE,.003)
		for k: int in 8:
			var released := lerpf(oldest,t,k/7.)
			assert_gte(Fall.jet_at(dir,released,t).y,Fall.SURFACE-.001)


func test_channels_follow_the_wet_centres_and_vary_in_width() -> void:
	var cell := Vector2i(83,111)
	var wet: Dictionary[Vector2i, Color] = {}
	for at: Vector2i in [cell+Vector2i.LEFT, cell+Vector2i.RIGHT, cell+Vector2i.DOWN]:
		wet[at] = Painted.OIL
	var arms := Fall.channels(cell,wet)
	assert_eq(arms,Fall.channels(cell,wet))
	assert_eq(arms.size(),9)
	assert_lt(arms[1].z,0.)
	assert_gt(arms[3].z,0.)
	assert_gt(arms[5].z,0.)
	assert_gt(arms[7].z,0.)
	assert_ne(arms[3].z,arms[5].z)
	assert_false(wet.has(cell))


func test_oil_follows_water_around_a_bank_but_not_across_a_dry_strip() -> void:
	var site := Fall.Wash.Basins.new()
	site.wet = .8
	site.size = Vector2(12.,12.)
	site.bed = Image.create_empty(72,72,false,Image.FORMAT_R8)
	site.bed.fill(Color.WHITE)
	# Слева две разные лужи. Справа — выступ суши с обходом снизу.
	site.bed.fill_rect(Rect2i(27,0,1,72), Color.BLACK)
	site.bed.fill_rect(Rect2i(32,0,1,33), Color.BLACK)
	var centre := Vector3(30.5,0.,30.5) / Fall.Wash.Basins.SCALE
	var sources := PackedVector3Array([Vector3(centre.x,centre.z,.1)])
	var route := Fall.water_paths(site, centre, sources)
	var middle := route.get_width() >> 1
	assert_eq(route.get_pixel(middle,middle).r, 0.)
	assert_eq(route.get_pixel(middle-4,middle).r, 1., "изолированная лужа чистая")
	assert_eq(route.get_pixel(middle+2,middle).r, 1., "на суше нет плёнки")
	var around := route.get_pixel(middle+4,middle).r
	assert_between(around, .55, .95, "плёнка обходит выступ")
	site.bed.fill(Color.WHITE)
	var joined := Fall.water_paths(site, centre, sources)
	assert_lt(joined.get_pixel(middle+4,middle).r, around)
	assert_lt(joined.get_pixel(middle-4,middle).r, 1., "после затопления перемычки лужи связаны")
	sources.append(Vector3(centre.x+1.,centre.z,.1))
	var other := Fall.water_paths(site, centre, sources)
	assert_eq(other.get_pixel(middle+6,middle).r,0., "второе место контакта")
	assert_gt(other.get_pixel(middle+6,middle).g,.2, "дальний берег ждёт прихода масла")
	assert_eq(other.get_pixel(middle+7,middle).g,other.get_pixel(middle+6,middle).g)
	# Даже в сплошной воде плёнка не проходит за дно бочки.
	var forward := Fall.water_paths(site, centre, sources, Vector2.RIGHT)
	assert_eq(forward.get_pixel(middle-4,middle).r, 1.)
	assert_lt(forward.get_pixel(middle+4,middle).r, 1.)
	site.wet = 0.
	assert_eq(Fall.water_paths(site, centre, sources).get_pixel(middle,middle).r, 1.)


func test_oil_on_a_rain_pool_uses_its_relief_and_disappears_with_the_oil() -> void:
	TestKit.reset(12345, true)
	var cell := Vector2i(14, 16)
	var at := CombatGrid.from_world(cell)
	WorldState.combat = {"oil": [[at.x+1, at.y]], "oil_tip": [at.x+1, at.y]}
	var wash := Fall.Wash.new()
	add_child_autofree(wash)
	wash.set_process(false)
	wash.basins = Fall.Wash.Basins.new()
	wash.basins.size = Vector2(32., 32.)
	var bed := Image.create_empty(192, 192, false, Image.FORMAT_R8)
	bed.fill(Color.WHITE)
	wash.basins.bed = bed
	wash.basins.relief = ImageTexture.create_from_image(bed)
	wash.basins.wet = .65
	wash.sync(WorldState.combat)
	var barrel := Painted.new()
	add_child_autofree(barrel)
	barrel.setup("wine_cask")
	barrel.position = Vector3(cell.x + .5, 0., cell.y + .5)
	var fall := Fall.new()
	barrel.add_child(fall)
	fall.setup(barrel, wash, cell, true, Combat.ARENA_CASK)
	var film := fall.sheen
	var surface := fall.sheet
	assert_not_null(surface)
	if surface == null:
		return
	assert_true(surface.material_override.get_shader_parameter("whole"))
	assert_true((wash.areas.values()[0] as MeshInstance3D).material_override.get_shader_parameter("covered"))
	assert_gt(surface.scale.x,3.)
	assert_eq(surface.global_position.x,CombatGrid.center(at).x)
	assert_not_null(film)
	if film == null:
		return
	var coat := film.material_override as ShaderMaterial
	var axis := Vector2(fall.direction.x, fall.direction.z)
	assert_eq(coat.get_shader_parameter("pour_axis"),axis)
	assert_eq(surface.material_override.get_shader_parameter("pour_axis"),axis)
	for layer: MeshInstance3D in [film,surface]:
		var material := layer.material_override as ShaderMaterial
		assert_eq(int(material.get_shader_parameter("oil_count")), 1)
		assert_almost_eq(float(material.get_shader_parameter("oil_width")), CombatGrid.size(), .001)
		var centres: PackedVector2Array = material.get_shader_parameter("oil_cells")
		assert_eq(centres.size(),Fall.MAX_OIL_CELLS)
		var tip := CombatGrid.center(at + Vector2i.RIGHT)
		assert_eq(centres[0], Vector2(tip.x,tip.z), "в списке только реальное масло")
	for offset: Vector2 in [Vector2(.35,0.),Vector2(.9,.42),Vector2(1.4,-.37)]:
		var feet := fall.mouth + fall.direction*offset.x + Vector3.UP.cross(fall.direction)*offset.y
		var travelled := Fall.advance(fall.arrival(feet))*Fall.OIL_REACH
		assert_almost_eq(travelled,Vector2(offset.x,offset.y*1.38).length()-.095,.001)
	assert_gt(float(coat.get_shader_parameter("oil_reach")),0.)
	assert_false(fall.contacts.is_empty())
	for source: Vector3 in fall.contacts:
		var offset := Vector2(source.x-fall.mouth.x,source.y-fall.mouth.z)
		assert_gte(offset.dot(axis), -.001, "подача только перед горловиной")
		assert_almost_eq(offset.cross(axis), 0., .001, "соседние лужи не источники")
	assert_true(coat.get_shader_parameter("film"))
	assert_eq(coat.get_shader_parameter("basin"), wash.basins.relief)
	assert_eq(coat.get_shader_parameter("extent"), wash.basins.size)
	var route := fall.routes
	assert_not_null(route)
	assert_eq(coat.get_shader_parameter("routes"), route)
	assert_almost_eq(float(coat.get_shader_parameter("water_span")), film.scale.x * CombatGrid.size(), .001)
	fall._process(Fall.HIT - .03)
	assert_lt(float(coat.get_shader_parameter("front")), float(coat.get_shader_parameter("contact")))
	fall._process(.08)
	assert_gt(float(coat.get_shader_parameter("front")), float(coat.get_shader_parameter("contact")))
	fall._process(Fall.EMPTY - fall.age)
	assert_null(fall.stream)
	assert_lt(float(coat.get_shader_parameter("front")), 1.)
	fall._process(Fall.END)
	assert_eq(float(coat.get_shader_parameter("front")), 1.)
	wash.basins.wet = .0
	fall._process(.1)
	assert_false(film.visible)
	assert_eq(wash.areas.size(), 1)
	wash.basins.wet = .71
	fall._process(.1)
	assert_true(film.visible)
	assert_eq(fall.routes, route, "при смене погоды обновляем ту же текстуру")
	assert_almost_eq(float(coat.get_shader_parameter("damp")), .71, .001)
	WorldState.noah_x = cell.x + 3
	WorldState.noah_y = cell.y
	var loaded := Fall.new()
	barrel.add_child(loaded)
	loaded.setup(barrel, wash, cell, false, Combat.ARENA_CASK)
	assert_eq(loaded.direction, fall.direction, "бочка не поворачивается вслед за Ноем")
	assert_eq(loaded.mouth, fall.mouth)
	assert_null(loaded.stream, "струя не запускается заново")
	assert_eq(loaded.age, Fall.END)
	assert_eq(loaded.sheet.material_override.get_shader_parameter("front"), 1.)
	wash.sync({})
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(film))
	assert_false(is_instance_valid(surface))
	assert_null(fall.routes)
	assert_false(fall.is_processing())


func test_only_the_visible_standing_fighter_slips_as_the_front_arrives() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 9
	WorldState.noah_y = 18
	WorldState.noah_heading = 0
	WorldState.noah_dir = 0
	var foe := {"id": "g", "name": "g", "kind": "goblin", "cell": [12, 18], "dir": 4,
			"armor": "none", "wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}
	Combat.combats["test_slip"] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah",
			"units": [foe], "subdivision": 1, "ours": [] as Array[String], "on_win": [] as Array[Dictionary],
			"on_flee": [] as Array[Dictionary]}
	Combat.start("test_slip")
	var fight := WorldState.combat
	var view := WorldView.new()
	autofree(view)
	var signs := Signs.new()
	autofree(signs)
	var actor := Node3D.new()
	add_child_autofree(actor)
	var fig := PersonFigure.new()
	fig.model = Node3D.new()
	actor.add_child(fig.model)
	view._units.g = {"node": actor, "figure": fig}
	var fall := Fall.new()
	autofree(fall)
	fall.coats.append(ShaderMaterial.new())
	fall.direction = Vector3.RIGHT
	fall.mouth = Vector3(11.75, 0., 18.5)
	var cell := Vector2i(11, 18)
	signs._follow_slips(view, true)
	fight.oil = [[12, 18]]
	fight.units.g.down = 1
	fig.model.rotation.x = -WorldView.DOWN_TILT
	assert_true(Combat.noah_sees("g"))
	fight.smoke = [[11, 18, 4]]
	signs._start_slip(view, fall, cell)
	assert_true(signs._slides.is_empty(), "сквозь дым не показываем")
	fight.smoke = []
	actor.hide()
	signs._follow_slips(view, true)
	signs._start_slip(view, fall, cell)
	assert_true(signs._slides.is_empty())
	assert_false(actor.visible)
	actor.show()
	fight.units.g.down = 0
	fig.model.rotation.x = 0.
	signs._follow_slips(view, true)
	fight.units.g.down = 1
	fig.model.rotation.x = -WorldView.DOWN_TILT
	var before := WorldState.fingerprint()
	signs._start_slip(view, fall, cell)
	signs._follow_slips(view, true)
	assert_almost_eq(fig.model.rotation.x, 0., .001)
	fall.age = fall.arrival(Vector3(12.5,0.,18.5)) + .18
	signs._follow_slips(view, true)
	assert_between(fig.model.rotation.x, -1., -.2)
	fall.age = Fall.END
	signs._follow_slips(view, true)
	assert_almost_eq(fig.model.rotation.x, -WorldView.DOWN_TILT, .001)
	assert_true(signs._slides.is_empty())
	assert_eq(WorldState.fingerprint(), before)
	Combat.combats.erase("test_slip")


func test_spill_starts_at_the_mouth_and_does_not_replay_on_load() -> void:
	TestKit.reset(12345, true)
	var cell: Vector2i = Actions.object_cells["edge_tar"]
	var at := CombatGrid.from_world(cell)
	WorldState.objects["edge_tar"] = "empty"
	WorldState.combat = {"oil": [[at.x+1, at.y]]}
	var before: String = WorldState.fingerprint()
	var wash := Fall.Wash.new()
	add_child_autofree(wash)
	wash.set_process(false)
	wash.sync(WorldState.combat)
	var face: MeshInstance3D = wash.areas.values()[0]
	var coat := face.material_override as ShaderMaterial
	for animate: bool in [true, false]:
		var barrel := Painted.new()
		add_child_autofree(barrel)
		barrel.setup("wine_cask")
		barrel.position = Vector3(cell.x + .5, 0., cell.y + .5)
		var fall := Fall.new()
		barrel.add_child(fall)
		fall.setup(barrel, wash, cell, animate)
		assert_eq(barrel.fill.visible, animate)
		assert_eq(coat.get_shader_parameter("front"), 0. if animate else 1.)
		var mouth: Vector2 = coat.get_shader_parameter("mouth")
		assert_gt(mouth.x, barrel.position.x)
		if animate:
			fall._process(.38)
			assert_between(float(coat.get_shader_parameter("front")), .01, .99)
			assert_false(barrel.fill.visible)
			fall._process(Fall.END)
		assert_eq(coat.get_shader_parameter("front"), 1.)
		assert_false(fall.is_processing())
	assert_eq(WorldState.fingerprint(), before)
	wash.sync({})
	assert_true(face.is_queued_for_deletion())


func test_every_model_stands_on_the_ground_and_has_ink_and_contents() -> void:
	for kind: String in Painted.MODELS:
		var thing := Painted.new()
		add_child_autofree(thing)
		thing.setup(kind)
		assert_not_null(thing.fill, kind)
		var box := AABB()
		var outlined: bool = false
		for part: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
			box = box.merge(part.get_aabb())
			for i: int in part.mesh.get_surface_count():
				outlined = outlined or part.get_surface_override_material(i) is StandardMaterial3D
		assert_true(outlined, "%s — контур тушью" % kind)
		assert_between(box.position.y, -.08, .02, "%s у земли, камни чуть вкопаны" % kind)
		assert_between(box.end.y, .6, 1.4, kind)
		assert_lt(maxf(box.size.x, box.size.z), 1.4, "%s помещается у своей клетки" % kind)
		thing.show_full(false)
		assert_false(thing.fill.visible)


func test_barrel_shows_wine_until_it_is_empty() -> void:
	TestKit.reset(12345, true)
	var screen := SubViewport.new()
	screen.size = Vector2i(640, 360)
	screen.own_world_3d = true
	add_child_autofree(screen)
	var game := MainCamp.new()
	screen.add_child(game)
	for child: Node in game.get_children():
		if child is StartMenu:
			child.chosen.emit(true)
	Clock.running = false
	var view: WorldView = game.view()
	var signs: Signs
	for child: Node in view.get_children():
		if child is Signs:
			signs = child
	assert_not_null(signs, "вид следит за состоянием бочек")
	var barrel: Painted = view._object_bodies["wine_barrel"].get_node("Appearance")
	var body: MeshInstance3D = barrel._parts[&"Body"]
	var upright: Transform3D = body.transform
	var target: Transform3D = view._object_bodies["wine_barrel"].global_transform
	assert_true(barrel.fill.visible)
	WorldState.objects["wine_barrel"] = "drugged"
	signs._sync(false)
	assert_true(barrel.fill.visible, "отравленное глазу не видно")
	assert_eq(body.transform, upright)
	WorldState.objects["wine_barrel"] = "empty"
	signs._sync(false)
	assert_false(barrel.fill.visible)
	assert_true(barrel.visible, "сама бочка на месте")
	assert_almost_eq(body.basis.y.dot(Vector3.UP), 0., .001, "бочка на боку")
	var lying: AABB = body.global_transform * body.get_aabb()
	assert_between(lying.position.y, -.025, .025, "клёпки касаются земли")
	assert_almost_eq(lying.get_center().x, target.origin.x, .02)
	assert_eq(view._object_bodies["wine_barrel"].global_transform, target)
	view.held = true
	WorldState.objects["wine_barrel"] = "full"
	signs._process(.016)
	assert_false(barrel.fill.visible,"старый кадр не читает восстановленный мир")
	assert_almost_eq(body.basis.y.dot(Vector3.UP),0.,.001)
	view.held = false
	signs._sync(true)
	assert_eq(body.transform, upright, "после отката бочка стоит")
	assert_true(barrel.fill.visible)
	assert_true(view._object_bodies["supper_pot"].get_node("Appearance") is Painted)
	await get_tree().process_frame
