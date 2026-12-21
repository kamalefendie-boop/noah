extends GutTest

const Targets = preload("res://scenes/interactions/targets.gd")
const Signs = preload("res://scenes/interactions/glyphs.gd")
const Marks = preload("res://scenes/interactions/marks.gd")


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 12, 0)


func test_five_unique_drawings_and_matching_buttons() -> void:
	var seen: Array = []
	for role: String in Actions.LEVERS:
		var texture := Signs.icon(role)
		assert_not_null(texture)
		assert_false(seen.has(texture))
		seen.append(texture)
	assert_eq(seen.size(), 5)
	assert_null(Signs.icon(""))
	for id: String in Actions.actions:
		var lever := Actions.lever_of(id)
		if lever == "":
			continue
		var b := Button.new()
		Signs.decorate(b,id)
		assert_eq(b.icon, Signs.icon(lever),id)
		b.free()


func test_roles_and_hints_are_read_only() -> void:
	var targets := Targets.new()
	var before := WorldState.fingerprint()
	targets.refresh_commands()
	for key: String in targets.ids:
		if not targets.has_target(key):
			continue
		var info := targets.describe(key, false)
		assert_eq(info.tip, "")
		for lever: String in Actions.levers_on(key):
			assert_has(info.icons,lever)
	assert_eq(WorldState.fingerprint(),before)


func test_no_state_leak_even_when_hovered() -> void:
	var id := "wine_barrel"
	var cell: Vector2i = Actions.object_cells[id]
	WorldState.objects[id] = "full"
	var visible_line := Targets.state_line(id)
	WorldState.objects[id] = "drugged"
	assert_eq(Targets.state_line(id),visible_line)
	assert_true(Targets._visible_condition({"k":"object","name":id,"op":"==","value":"full"}))
	assert_false(Targets._visible_condition({"k":"object","name":id,"op":"==","value":"drugged"}))
	WorldState.objects[id] = "sawn"
	WorldState.noah_x = cell.x + 4
	WorldState.noah_y = cell.y
	assert_eq(Targets.state_line(id),WorldView.STATE_WORDS.ok)
	WorldState.noah_x = cell.x
	assert_eq(Targets.state_line(id),WorldView.STATE_WORDS.sawn)


func test_nearby_geometry_and_alt_without_words() -> void:
	var window := SubViewport.new()
	window.size = Vector2i(1280,720)
	window.own_world_3d = true
	add_child_autofree(window)
	var cam := Camera3D.new()
	cam.set_orthogonal(7, .05, 100)
	window.add_child(cam)
	var world := WorldView.new()
	window.add_child(world)
	var marks := Marks.new()
	world.add_child(marks)
	marks.bind(world,null)
	var cell: Vector2i = Actions.object_cells.pots
	var root: MeshInstance3D = world._object_bodies.pots
	var state := MeshInstance3D.new()
	state.mesh = BoxMesh.new()
	state.name = "State"
	root.add_child(state)
	assert_has(marks._mesh_list(root,"object:pots"),state)
	state.free()
	assert_eq(marks._mesh_list(root,"object:pots").size(),1)
	cam.position = root.global_position + Vector3.BACK*14
	WorldState.noah_x = cell.x + 5
	WorldState.noah_y = cell.y
	marks.update_marks(cam, true, "", false)
	assert_true(marks.badges.is_empty())
	marks.update_marks(cam, true, "object:pots", false)
	assert_true(marks.badges.any(func(b: Dictionary) -> bool: return b.icon == Signs.icon("distract")))
	marks.update_marks(cam, true, "", true)
	assert_false(marks.badges.is_empty())
	marks.update_marks(cam, false, "", true)
	assert_true(marks.badges.is_empty())
	assert_true(marks.borders.is_empty())


func test_cause_and_fallback_for_older_commands() -> void:
	var a: Dictionary = Actions.actions.take_wine
	a.lever = ""
	assert_eq(Signs.role_of("take_wine"),"move")
	var need: Array[Dictionary] = [{"k":"item","name":"wine_jug","neg":false}]
	a.requires = need
	assert_true(Targets.reason(a).contains(ArcData.item_name("wine_jug")))
	var wait: Array[Dictionary] = [{"k":"time","from":WorldState.step+10,"to":WorldState.step+20}]
	a.requires = wait
	assert_true(Targets.reason(a).contains("время"))
	assert_eq(Signs.role_of("talk:example"),"say")
