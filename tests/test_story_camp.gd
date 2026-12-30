extends GutTest
## Вход через меню и сверка сетки сюжетной карты с полигоном.
const Layout = preload("res://scenes/levels/camp_grid.gd")
const Camp = preload("res://scenes/levels/camp_world.gd")

class MainCamp extends "res://scenes/exploration/exploration.gd":
	func _ready() -> void:
		_show_start()


func after_each() -> void:
	World.skipping = false
	Clock.running = false
	LoopManager.booted = false
	SessionLog.stop()
	TestKit.reset()


func test_story_geometry_and_access() -> void:
	TestKit.reset(12345, true)
	assert_eq(World.data_errors.size(), 0)
	var layout := Layout.new()
	var map := ArcData.map()
	assert_eq(int(map.width), int(layout.terrain.width))
	assert_eq(int(map.height), int(layout.terrain.height))
	var painted: Variant = JSON.parse_string(JSON.stringify(layout.terrain.props))
	assert_true(map.props == painted, "препятствия совпадают с рисунком")
	assert_eq(map.bush_cells.size(), layout.terrain.bush_cells.size())
	for cell: Vector2i in layout.terrain.bush_cells:
		assert_true(Grid.in_bush(cell))
	for cell: Vector2i in layout.terrain.low_cells:
		assert_false(Grid.blocks_sight(cell))
	var origin := WorldState.noah_cell()
	assert_true(Grid.is_walkable(origin))
	for cell: Vector2i in Actions.object_cells.values():
		assert_false(Grid.astar.get_id_path(origin, Grid.beside(cell, origin)).is_empty())


func test_story_start_from_menu() -> void:
	TestKit.reset(12345, true)
	var screen := SubViewport.new()
	screen.size = Vector2i(1280,720)
	screen.own_world_3d = true
	add_child_autofree(screen)
	var game := MainCamp.new()
	game.add_child(CameraFollow.new())
	screen.add_child(game)
	assert_null(game.view())
	for child: Node in game.get_children():
		if child is StartMenu:
			child.chosen.emit(true)
	Clock.running = false
	assert_true(LoopManager.booted)
	assert_true(Prologue.active())
	assert_true(game.view() is Camp)
	assert_true(game.camera().rotation_degrees.is_equal_approx(Vector3(-50, 45, 0)))
	assert_eq(game.camera().size, 7.0)
	assert_not_null(game.view().get_node_or_null("CampBackdrop"))
	var fill: DirectionalLight3D = game.view().get_node("FigureLight")
	assert_eq(fill.light_cull_mask & 1, 0)
	var lit := false
	for part: MeshInstance3D in game.view().noah.find_children("*", "MeshInstance3D", true, false):
		if part.layers & fill.light_cull_mask:
			lit = true
	assert_true(lit)
	for id: String in Actions.object_cells:
		assert_true(game.view()._object_bodies[id].has_node("Appearance"))
	assert_eq(game.find_children("*","Camera3D",true,false).size(), 1)
	assert_true(LoopManager.has_save_files())


class AtlasCamp extends "res://scenes/levels/camp_world.gd":
	func _ready() -> void:
		set_process(false)


func test_fire_atlas_is_local_to_camp_and_respects_smaller_sizes() -> void:
	TestKit.reset()
	var screen := SubViewport.new()
	add_child_autofree(screen)
	for original: int in [2048, 512, 0]:
		screen.positional_shadow_atlas_size = original
		var stage := AtlasCamp.new()
		screen.add_child(stage)
		assert_eq(screen.positional_shadow_atlas_size,mini(original,Camp.FIRE_ATLAS))
		var next := AtlasCamp.new()
		screen.add_child(next)
		stage.free()
		assert_eq(screen.positional_shadow_atlas_size,mini(original,Camp.FIRE_ATLAS))
		next.free()
		assert_eq(screen.positional_shadow_atlas_size,original)


const SunClock = preload("res://scenes/levels/sky_cycle.gd")
const Lighting = preload("res://scenes/levels/story_camp.gd")


func test_sun_and_moon_follow_world_time_without_a_jump() -> void:
	TestKit.reset()
	var before := WorldState.fingerprint()
	for row: Array in [SunClock.PAPER,SunClock.BEAM,SunClock.SKY,SunClock.POWER,SunClock.FILL,SunClock.SHADE]:
		assert_eq(row.size(),SunClock.HOURS.size())
		assert_eq(row.front(),row.back())
	var previous := SunClock.direction(SunClock.hour_at(-1))
	var previous_dusk := SunClock.dusk(-1)
	var largest := 0.
	var fade := 0.
	var error := 0.
	for i: int in Clock.STEPS_PER_DAY:
		var ray := SunClock.direction(SunClock.hour_at(i))
		var mix := SunClock.dusk(i)
		largest = maxf(largest, previous.distance_to(ray))
		fade = maxf(fade, absf(mix-previous_dusk))
		error = maxf(error, absf(ray.length()-1.))
		previous = ray
		previous_dusk = mix
	assert_lt(largest,.002)
	assert_lt(fade,.002)
	assert_lt(error,.0001)
	assert_lt(SunClock.direction(7.).x,0.)
	assert_gt(SunClock.direction(19.).x,0.)
	assert_gt(SunClock.direction(12.).y,SunClock.direction(7.).y*2.)
	assert_eq(SunClock.dusk(Clock.time_to_step(1,12,0)),0.)
	assert_eq(SunClock.dusk(Clock.time_to_step(1,23,0)),1.)
	assert_eq(WorldState.fingerprint(),before)


func test_rewind_rebuilds_sky_and_same_step_is_stable() -> void:
	TestKit.reset()
	var stage := Node3D.new()
	add_child_autofree(stage)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	stage.add_child(sky)
	var sun := DirectionalLight3D.new()
	stage.add_child(sun)
	var lighting := Lighting.new()
	lighting.bind(stage)
	var saved := WorldState.step
	WorldState.step = Clock.time_to_step(2,7,0)
	lighting.update()
	var sunrise := sun.basis
	var energy := sun.light_energy
	var fill := sky.environment.ambient_light_color
	var tint := lighting.tint.sample(.5)
	WorldState.step += 1
	lighting.update()
	assert_false(sun.basis.is_equal_approx(sunrise))
	WorldState.step = Clock.time_to_step(2,23,0)
	lighting.update()
	assert_lt(sun.light_energy,energy)
	assert_gt(sun.light_color.b,sun.light_color.r)
	assert_ne(sky.environment.ambient_light_color,fill)
	WorldState.step = Clock.time_to_step(2,7,0)
	lighting.update()
	lighting.update()
	assert_true(sun.basis.is_equal_approx(sunrise))
	assert_eq(sun.light_energy,energy)
	assert_eq(sky.environment.ambient_light_color,fill)
	assert_eq(lighting.tint.sample(.5),tint)
	WorldState.step = saved
