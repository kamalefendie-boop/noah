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


func test_outline_matches_card_even_when_actions_change_without_moving() -> void:
	var targets := Targets.new()
	for busy: String in ["", "take_wine", ""]:
		WorldState.busy_action = busy
		targets.refresh_commands()
		var before := WorldState.fingerprint()
		for key: String in targets.ids:
			if targets.has_target(key):
				assert_eq(targets.is_enabled(key), targets.describe(key, true).enabled, key)
		assert_eq(WorldState.fingerprint(), before)
	targets.builtins["npc:yon"] = "Следить"
	WorldState.set_npc_state("yon", "awake", 0)
	assert_true(targets.is_enabled("npc:yon"))


func test_talk_outline_rechecks_sleep_distance_and_open_conversation() -> void:
	var who := "yon"
	var cell := WorldState.person_cell(who)
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	WorldState.set_npc_state(who, "awake", 1)
	assert_true(Dialogues.has_talk_with(who))
	WorldState.noah_x += 30
	assert_false(Dialogues.has_talk_with(who))
	assert_true(Dialogues.has_talk_with(who, false))
	WorldState.set_npc_state(who, "awake", 0)
	assert_false(Dialogues.has_talk_with(who, false))
	WorldState.set_npc_state(who, "awake", 1)
	WorldState.dialogue = {"id": who}
	assert_false(Dialogues.has_talk_with(who, false))
	WorldState.dialogue = {}
	for code: String in WorldState.npcs:
		for near: bool in [true, false]:
			assert_eq(Dialogues.has_talk_with(code, near), not Dialogues.talks_with(code, near).is_empty(), code)


func test_floor_bounds_follow_loaded_map_even_with_same_zone_name() -> void:
	var marks := Marks.new()
	add_child_autofree(marks)
	marks.add_child(marks.edges)
	var original := Perception.zone_access_data
	var id: String = Rules.ctx().zone_rects.keys()[0]
	Perception.zone_access_data = {id: {"inside": {Vector2i(5,4): true, Vector2i(2,6): true}}}
	assert_eq(marks.floor_box(id), Rect2i(2,4,4,3))
	assert_eq(marks.floor_box(id), Rect2i(2,4,4,3))
	Perception.zone_access_data = {id: {"inside": {Vector2i(9,1): true, Vector2i(8,1): true}}}
	assert_eq(marks.floor_box(id), Rect2i(8,1,2,1))
	Perception.zone_access_data = {id: {"inside": {}}}
	assert_eq(marks.floor_box(id), Rules.ctx().zone_rects[id])
	Perception.zone_access_data = original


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


func test_zone_strokes_pass_behind_bodies_at_each_zoom() -> void:
	var line := PackedVector2Array([Vector2(10,50), Vector2(170,50)])
	var rows: Array[Dictionary] = [{"line":line, "color":Color.WHITE}]
	for zoom: float in [7.,11.,13.]:
		var busy: Array[Rect2] = [Rect2(33,36,160./zoom,33), Rect2(111,24,24,50)]
		var pieces := Marks.clip_borders(rows,busy)
		assert_eq(pieces.size(),3)
		for piece: Dictionary in pieces:
			assert_eq(piece.color,Color.WHITE)
			for box: Rect2 in busy:
				for p: Vector2 in piece.line:
					assert_false(box.grow(2.).has_point(p))
	assert_eq(Marks.clip_borders(rows, [Rect2(0,0,200,100)]).size(),0)
	assert_eq(rows[0].line,line)


func test_rack_mask_uses_the_painted_cutout_only() -> void:
	var marks := Marks.new()
	add_child_autofree(marks)
	marks.add_child(marks.edges)
	var rack := Node3D.new()
	add_child_autofree(rack)
	var part := MeshInstance3D.new()
	rack.add_child(part)
	part.mesh = QuadMesh.new()
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/paint_probe/plaza.gdshader")
	part.material_override = ink
	assert_false(Marks.Edges.painted_flag(part))
	ink.set_shader_parameter("cutout",true)
	assert_false(Marks.Edges.painted_flag(part))
	ink.set_shader_parameter("rack",true)
	assert_true(Marks.Edges.painted_flag(part))
	assert_has(marks._mesh_list(rack, "object:weapon_rack"),part)
	part.mesh = BoxMesh.new()
	assert_false(Marks.Edges.painted_flag(part))


func test_fire_outline_has_a_single_filled_footprint() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = .85
	ring.outer_radius = 1.1
	var ray := Basis.from_euler(Vector3(deg_to_rad(-50.),deg_to_rad(45.),0.)).z
	var surface := Marks.Edges.hearth_surface(ring,ray)
	assert_not_null(surface)
	if surface == null: return
	var points: PackedVector3Array = surface.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var center_covered := false
	for i: int in range(0,points.size(),3):
		var a := Vector2(points[i].x,points[i].z)
		var b := Vector2(points[i+1].x,points[i+1].z)
		var c := Vector2(points[i+2].x,points[i+2].z)
		if Geometry2D.point_is_inside_triangle(Vector2(.03,.08),a,b,c):
			center_covered = true
	assert_true(center_covered)
