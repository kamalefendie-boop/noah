extends GutTest

const LifeMemory = preload("res://scenes/life_memory.gd")


func before_each() -> void:
	TestKit.reset()
	Settings.calm_flashback = false
	Thoughts.clear()
	WorldState.noah_dir = 0


func after_each() -> void:
	Settings.calm_flashback = false
	Thoughts.clear()
	TestKit.reset()


func _death(cell: Vector2i) -> Dictionary:
	return {"arc": Head.arc, "cause": "debug", "x": cell.x, "y": cell.y,
			"dir": 0, "hit": [cell.x + 1, cell.y], "from": Head.current_point, "rec": -1}


func _memory() -> LifeMemory:
	var trace: DeathTrace = DeathTrace.new()
	add_child_autofree(trace)
	trace.build([] as Array[Texture2D])
	var memory: LifeMemory = LifeMemory.new()
	add_child_autofree(memory)
	memory.build(trace.marks, {})
	return memory


func test_only_previous_visible_deaths_in_this_arc() -> void:
	var cell: Vector2i = WorldState.noah_cell()
	var other: Dictionary = _death(cell + Vector2i.RIGHT)
	other["arc"] = "elsewhere"
	Head.deaths.append(other)
	Head.deaths.append(_death(cell))
	Head.deaths.append(_death(Vector2i(-1, -1)))
	Head.deaths.append(_death(cell + Vector2i.RIGHT * 5))
	Head.deaths.append(_death(cell + Vector2i.LEFT))
	var memory: LifeMemory = _memory()
	memory.advance(0.05, true)
	assert_true(memory.active.is_empty())
	assert_eq(Thoughts.queued(), 0)
	WorldState.noah_dir = 4
	memory.advance(0.05, true)
	assert_eq(memory.active.get("cell"), cell + Vector2i.LEFT)
	assert_eq(memory.active.get("pose"), "back")
	WorldState.noah_dir = 0
	memory.advance(0.05, true)
	assert_true(memory.active.is_empty())


func test_pause_combat_calm_and_one_recollection_per_site() -> void:
	var cell: Vector2i = WorldState.noah_cell() + Vector2i.RIGHT
	Head.deaths.append(_death(cell))
	Head.deaths.append(_death(cell))
	var memory: LifeMemory = _memory()
	memory.advance(0.05, false)
	assert_true(memory.active.is_empty())
	WorldState.combat = {"test": true}
	memory.advance(0.05, true)
	assert_true(memory.active.is_empty())
	WorldState.combat = {}
	Settings.calm_flashback = true
	memory.advance(0.05, true)
	assert_true(memory.active.is_empty())
	Settings.calm_flashback = false
	var fp: String = WorldState.fingerprint()
	memory.advance(0.05, true)
	assert_eq(memory.active.get("death"), 1)
	assert_true(Thoughts.has_kind("death_place"))
	assert_eq(fp, WorldState.fingerprint())
	memory.advance(5.0, true)
	assert_true(memory.active.is_empty())
	memory.advance(10.0, true)
	assert_true(memory.active.is_empty())


func test_step_on_cell_yields_to_existing_echo_and_never_displaces_warning() -> void:
	Head.deaths.append(_death(WorldState.noah_cell() + Vector2i.RIGHT))
	var memory: LifeMemory = _memory()
	Thoughts.push("last_warning", "Стой.")
	Thoughts.tick(0.0)
	memory.advance(0.1, true)
	assert_false(memory.active.is_empty())
	assert_false(Thoughts.has_kind("death_place"))
	WorldState.noah_x += 1
	memory.advance(0.1, true)
	assert_true(memory.active.is_empty())
	assert_eq(Thoughts.text(), "Стой.")


func test_only_witnessed_object_in_retained_record() -> void:
	var id: String = "spike_common_sleep@wine_barrel"
	Recorder.record(WorldState.step, "look:0")
	Recorder.record(WorldState.step, "action:" + id + "#50")
	Head.chains.append(["a:" + id, "e:test"])
	assert_eq(LifeMemory.remembered_objects(), {})
	TestKit.die()
	assert_eq(LifeMemory.remembered_objects(), {"wine_barrel": true})
	Head.chains.clear()
	assert_eq(LifeMemory.remembered_objects(), {})
	Head.chains.append(["a:" + id, "e:test"])
	Head.deaths[-1]["rec"] = -1
	assert_eq(LifeMemory.remembered_objects(), {})


func test_brief_glance_does_not_consume_memory_or_repeat_thought() -> void:
	Head.deaths.append(_death(WorldState.noah_cell() + Vector2i.RIGHT))
	var memory: LifeMemory = _memory()
	memory.advance(0.1, true)
	memory.advance(0.1, false)
	assert_true(memory.active.is_empty())
	Thoughts.clear()
	memory.advance(10.0, false)
	for i: int in 60:
		memory.advance(0.1, true)
	assert_false(memory.active.is_empty())
	assert_false(Thoughts.has_kind("death_place"))


func test_recognition_is_only_an_expression() -> void:
	var face: NoahFace = NoahFace.new()
	add_child_autofree(face)
	var day: DayTasks = DayTasks.new()
	face.show_state(day, 0.0, false)
	var normal: Texture2D = face.texture
	face.recognize()
	face.show_state(day, 0.0, false)
	assert_ne(face.texture, normal)
	face._recognition.custom_step(10.0)
	face.show_state(day, 0.0, false)
	assert_eq(face.texture, normal)
