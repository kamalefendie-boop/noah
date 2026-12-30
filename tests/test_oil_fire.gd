extends GutTest

const Fire = preload("res://wash/oil_fire.gd")
const Fall = preload("res://wash/cask_fall.gd")
const Wash = preload("res://wash/effects.gd")
const Signs = preload("res://scenes/environment_signs.gd")
const ENEMY := "a_duel"
const FIRST := Vector2i(86,112)
const NEXT := Vector2i(85,112)
var c: Dictionary


func before_each() -> void:
	TestKit.reset(12345,true)
	assert_eq(ArenaSession.set_up("duel"),[] as Array[String])
	ArenaSession.begin("duel")
	World.submit("cmove:81,112")
	World.step()
	c = WorldState.combat
	c.units[ENEMY].x = FIRST.x
	c.units[ENEMY].y = FIRST.y
	c.units[ENEMY].dir = 4
	World.submit("cuse:arena_cask,tip")
	World.step()
	assert_true(Combat.slick(c,FIRST))
	assert_true(Combat.slick(c,NEXT))


func after_each() -> void:
	ArenaSession._props({})
	Combat.no_quiet = false
	TestKit.reset()


func test_flame_keeps_the_surface_and_never_turns_smoke_or_loose_coals_into_oil() -> void:
	var cold := Wash.collect(c,[CombatGrid.center(FIRST)],4.)
	var brush := Wash.spill_cells(c)
	var dry := CombatGrid.noah(c)
	var distant := Vector2i(93,112)
	c.oil.append([distant.x,distant.y])
	c.smoke.append([FIRST.x,FIRST.y,int(c.turn)+1])
	CombatFire.burn(c,CombatFire.spread(c,[NEXT] as Array[Vector2i]),NEXT)
	assert_eq(c.oil_fire.x,NEXT.x)
	assert_eq(c.oil_fire.y,NEXT.y)
	assert_eq(c.oil_fire.tiles.size(),brush.size())
	assert_false(Combat.embers_at(c,dry))
	assert_true(Combat.oil_at(c,distant))
	assert_false(Combat.embers_at(c,distant))
	assert_false(Combat.slick(c,NEXT))
	var saved := CombatSchema.combat(JSON.parse_string(JSON.stringify(c)))
	var hot := Wash.collect(saved,[],0.)
	assert_true(hot.has("smoke/86/112/0"))
	for tile: Vector2i in brush:
		var key := "oil/%d/%d/0" % [tile.x,tile.y]
		assert_true(Combat.embers_at(saved,tile))
		assert_true(cold.has(key))
		assert_true(hot.has(key))
		assert_false(hot.has("embers/%d/%d/0" % [tile.x,tile.y]))
	CombatFire.burn(c,[dry])
	assert_eq(c.oil_fire,saved.oil_fire)
	assert_true(Wash.collect(c,[],0.).has("embers/%d/%d/0" % [dry.x,dry.y]))
	c.turn = c.oil_fire.until
	Combat.begin_turn(c)
	assert_false(c.has("oil_fire"))
	assert_false(Combat.embers_at(c,NEXT))
	assert_false(Wash.spill_cells(c).has(NEXT))
	c.oil.append([NEXT.x,NEXT.y])
	assert_false(Combat.slick(c,NEXT),"новый бросок не принадлежит сгоревшей бочке")
	assert_false(Combat.slick(CombatSchema.combat(JSON.parse_string(JSON.stringify(c))),NEXT))


func test_unrelated_flame_does_not_ignite_the_surface() -> void:
	CombatFire.burn(c,[Vector2i(90,112)])
	assert_false(c.has("oil_fire"))
	assert_true(Combat.slick(c,FIRST))
	assert_false(Combat.embers_at(c,FIRST))


func test_death_holds_the_burning_cask_until_the_old_view_is_released() -> void:
	CombatFire.burn(c,CombatFire.spread(c,[NEXT] as Array[Vector2i]),NEXT)
	var view := WorldView.new()
	autofree(view)
	var signs := Signs.new()
	view.add_child(signs)
	var body := MeshInstance3D.new()
	view.add_child(body)
	var model := Node3D.new()
	model.name = "State"
	body.add_child(model)
	signs._bodies[Combat.ARENA_CASK] = body
	signs._shown[Combat.ARENA_CASK] = "empty"
	signs._kinds[Combat.ARENA_CASK] = "cask"
	view.held = true
	WorldState.objects[Combat.ARENA_CASK] = "full"
	signs._process(.016)
	assert_same(body.get_node("State"),model)
	assert_eq(signs._shown[Combat.ARENA_CASK],"empty")
	assert_false(model.is_queued_for_deletion())


func test_no_wicks_on_dry_ground() -> void:
	assert_true(Fire.stream(PackedVector3Array(), Vector3.ZERO, Vector3.RIGHT, .75).is_empty())
	var clipped := PackedVector3Array([Vector3(-.35, 0., -.3)])
	var drops := Fire.stream(clipped, Vector3.ZERO, Vector3.RIGHT, .50)
	assert_eq(drops.size(), 1)
	assert_true(Vector2(drops[0].x, drops[0].y).is_equal_approx(Vector2(-.35, -.3)))


func test_stream_turns_and_keeps_the_same_hot_beds_if_cells_reordered() -> void:
	for direction: int in 8:
		var axis := Vector3.RIGHT.rotated(Vector3.UP, direction*PI*.25)
		var across := Vector3(-axis.z, 0., axis.x)
		var mouth := Fall.jet_at(axis, Fall.POUR, Fall.HIT)
		for side: float in [.5, .75, 1.]:
			var points := PackedVector3Array()
			for i: int in range(-6, 7):
				for j: int in range(-6, 7):
					var p := Vector3(i*side, 0., j*side)
					var v := Vector2((p.dot(axis)-1.78)/.96, p.dot(across)/.77)
					if v.length() <= 1.: points.append(p)
			assert_false(points.is_empty())
			var a := Fire.stream(points, mouth, axis, side)
			points.reverse()
			var b := Fire.stream(points, mouth, axis, side)
			assert_eq(a, b)
			assert_lte(a.size(), Fire.MAX_WICKS)
			assert_gt(a.size(), 1)
			for wick: Vector4 in a:
				var gaps: Array[float] = []
				for cell: Vector3 in points:
					gaps.append(Vector2(cell.x-wick.x, cell.z-wick.y).length()/side)
				gaps.sort()
				assert_lt(gaps[0], .764)
				if gaps[0] > .68:
					assert_gt(gaps.size(), 1)
					assert_lt(gaps[1], .89)


func test_burning_film_and_plume_use_the_same_roots() -> void:
	var sheet := MeshInstance3D.new()
	var film := MeshInstance3D.new()
	var fire := Fire.new()
	for node: Node in [sheet, film, fire]:
		add_child_autofree(node)
	for face: MeshInstance3D in [sheet, film]:
		var skin := ShaderMaterial.new()
		skin.shader = preload("res://wash/spill.gdshader")
		face.material_override = skin
		skin.set_shader_parameter("front", 1.)
		skin.set_shader_parameter("contact", .26)
		skin.set_shader_parameter("oil_reach", 1.78)
	var event := {"x":84, "y":111, "tiles":[[84, 111], [85, 111], [86, 111], [85, 112], [86, 112]]}
	var mouth := CombatGrid.center(Vector2i(84, 111)) + Vector3.RIGHT*.33
	fire.light(sheet, film, mouth, Vector3.RIGHT, event, true)
	assert_false(fire.plume.visible)
	fire.elapsed = 1.
	fire._tick()
	assert_true(fire.plume.visible)
	var a := sheet.material_override as ShaderMaterial
	var b := film.material_override as ShaderMaterial
	assert_eq(a.get_shader_parameter("wicks"), b.get_shader_parameter("wicks"))
	assert_eq(a.get_shader_parameter("burn_line"), fire.paint.get_shader_parameter("burn_line"))
	var count: int = a.get_shader_parameter("wick_count")
	assert_gt(count, 0)
	assert_eq(count, int(b.get_shader_parameter("wick_count")))
	assert_eq(fire.plume.mesh.get_surface_count(), 1)
	var vertices: PackedVector3Array = fire.plume.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var coords: PackedVector4Array = a.get_shader_parameter("wicks")
	assert_eq(vertices.size(), count*(Fire.SEGMENTS+1)*(Fire.SIDES+1))
	for i: int in count:
		var root := fire.plume.global_position+vertices[i*(Fire.SEGMENTS+1)*(Fire.SIDES+1)]
		assert_true(Vector2(root.x, root.z).is_equal_approx(Vector2(coords[i].x, coords[i].y)))


func test_fire_cannot_run_ahead_of_the_pour_and_replay_uses_settled_flame() -> void:
	for live: bool in [true, false]:
		var sheet := MeshInstance3D.new()
		var fire := Fire.new()
		add_child_autofree(sheet)
		add_child_autofree(fire)
		var skin := ShaderMaterial.new()
		skin.shader = preload("res://wash/spill.gdshader")
		sheet.material_override = skin
		skin.set_shader_parameter("front", .1 if live else 1.)
		skin.set_shader_parameter("contact", .3)
		skin.set_shader_parameter("oil_reach", 1.78)
		var event := {"x":12, "y":15, "tiles":[[12, 15]]}
		var p := CombatGrid.center(Vector2i(12, 15))
		fire.light(sheet, null, p - Vector3.FORWARD*.77 + Vector3.RIGHT*.35, Vector3.FORWARD, event, live)
		assert_eq(fire.plume.visible, not live)
		if live:
			fire.elapsed = .48
			fire._tick()
			assert_false(fire.plume.visible)
			assert_eq(fire.lamp.light_energy, 0.)
			# Первые капли уже на земле, но фронт пока не дошёл до точки поджога.
			skin.set_shader_parameter("front", .58)
			fire._process(1.2)
			assert_false(fire.plume.visible)
			assert_eq(fire.lamp.light_energy, 0.)
			assert_eq(skin.get_shader_parameter("burn_line"), Vector4.ZERO)
			skin.set_shader_parameter("front", .65)
			fire._process(.016)
			assert_true(fire.plume.visible)
			var first: Vector4 = skin.get_shader_parameter("burn_line")
			assert_almost_eq(first.z, .016, .0001)
			assert_almost_eq(float(fire.paint.get_shader_parameter("reach")), .89, .002)
		assert_gt(fire.lamp.light_energy, 0.)
		var curve: Vector4 = skin.get_shader_parameter("burn_line")
		assert_true(Vector2(curve.x, curve.y).is_equal_approx(Vector2(p.x, p.z)))
		assert_gt(curve.z, 0.)


func test_fallback_in_a_narrow_gap_ignores_order() -> void:
	var cells := PackedVector3Array([Vector3(-.34, 0., -.22), Vector3(-.34, 0., .22)])
	var roots := Fire.stream(cells, Vector3.ZERO, Vector3.RIGHT, .5)
	cells.reverse()
	assert_eq(roots, Fire.stream(cells, Vector3.ZERO, Vector3.RIGHT, .5))
	assert_eq(roots.size(), 1)


func test_between_two_wet_patches_the_flame_keeps_its_height() -> void:
	var mouth := Vector3.ZERO
	var wick: Vector4 = Fire.STROKES[5]
	var point := Vector3(wick.x, 0., wick.y+.034*sin(8.*wick.x+2.4*wick.y))
	var half_gap := .75*.618
	var a := point + Vector3.RIGHT*half_gap
	var b := point - Vector3.RIGHT*half_gap
	var full := Fire.stream(PackedVector3Array([a, b]), mouth, Vector3.RIGHT, .75)
	var bank := Fire.stream(PackedVector3Array([a]), mouth, Vector3.RIGHT, .75)
	var inner := 0.
	var outer := 0.
	for obj: Vector4 in full:
		if absf(obj.x-wick.x) < .001: inner = obj.w
	for obj: Vector4 in bank:
		if absf(obj.x-wick.x) < .001: outer = obj.w
	assert_gt(inner, .95*wick.w)
	assert_lt(outer, .35*wick.w)
