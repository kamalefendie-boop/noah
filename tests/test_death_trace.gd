extends GutTest
## След смерти (#386): тень в позе падения вместо кляксы, вблизи бледнеет; «миг смерти» под ногами —
## удар сердца и кадр, раз за заход, не в бою; «Спокойный флешбек» — только звук.


func before_each() -> void:
	TestKit.reset()
	Settings.calm_flashback = false


func after_each() -> void:
	Settings.calm_flashback = false
	TestKit.reset()


func _death(x: int, y: int, dir: int, hit: Array) -> Dictionary:
	return {"cause": "fall", "step": 10, "x": x, "y": y, "from": "", "to": "", "new": true, "dir": dir, "hit": hit}


func test_death_record_keeps_pose_through_save() -> void:
	Head.deaths.append(_death(3, 4, 2, [3, 5]))
	Head.from_dict(JSON.parse_string(JSON.stringify(Head.to_dict())))
	var d: Dictionary = Head.deaths[-1]
	assert_eq(d["dir"], 2)
	assert_eq(d["hit"], [3, 5])


func test_pose_and_turn_follow_the_record() -> void:
	var f: Vector2i = WorldState.DIRS[2]
	var ahead: Array = [3 + f.x, 4 + f.y]
	assert_true(DeathTrace.falls_back(_death(3, 4, 2, ahead)), "удар спереди — назад")
	assert_false(DeathTrace.falls_back(_death(3, 4, 2, [3 - f.x, 4 - f.y])), "удар в спину — вперёд")
	assert_false(DeathTrace.falls_back({"x": 3, "y": 4}), "у старой записи позы нет — вперёд")
	assert_almost_eq(DeathTrace.yaw_of({"dir": 2}), atan2(float(f.x), float(f.y)), 0.001)


func test_shadow_fades_near_noah() -> void:
	var far: float = DeathTrace.num("far", 4.0)
	assert_almost_eq(DeathTrace.fade_at(0.0), DeathTrace.num("min_alpha", 0.15), 0.001)
	assert_almost_eq(DeathTrace.fade_at(far + 3.0), 1.0, 0.001)
	assert_true(DeathTrace.fade_at(2.0) > DeathTrace.fade_at(1.0))


func _trace() -> DeathTrace:
	var t: DeathTrace = DeathTrace.new()
	add_child_autofree(t)
	t.build([] as Array[Texture2D])
	return t


func test_one_mark_per_cell_and_fallback_blot_without_model() -> void:
	Head.deaths.append(_death(2, 2, 2, []))
	Head.deaths.append(_death(2, 2, 4, []))
	Head.deaths.append(_death(5, 1, 0, []))
	Head.deaths.append({"cause": "breakdown", "step": 1, "x": -1, "y": -1, "from": "", "to": "", "new": true})
	var t: DeathTrace = _trace()
	assert_eq(t.marks.size(), 2, "на клетке — одна метка, последней смерти; срыв без места")
	assert_eq(int(t.marks[0]["death"]), 1)
	assert_false(bool(t.marks[0]["shadow"]), "без графики — запасная клякса")


func test_stepping_on_a_death_cell_echoes_once() -> void:
	var at: Vector2i = WorldState.noah_cell() + Vector2i(1, 0)
	Head.deaths.append(_death(at.x, at.y, 2, []))
	var t: DeathTrace = _trace()
	t._process(0.0)
	assert_eq(t.last_echo, "", "Ной не на клетке")
	WorldState.noah_x = at.x
	t._process(0.0)
	assert_eq(t.last_echo, "sound", "кадров нет — только удар сердца")
	t.last_echo = ""
	t._process(0.0)
	assert_eq(t.last_echo, "", "стоит на месте — раз за заход")
	t._echo_at_ms = -100000
	WorldState.noah_x = at.x - 1
	t._process(0.0)
	WorldState.noah_x = at.x
	t._process(0.0)
	assert_eq(t.last_echo, "sound", "сошёл и вернулся — снова")


func test_echo_waits_out_combat_and_calm_has_no_flash() -> void:
	var path: String = "user://test_death_trace_frame.png"
	var img: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	img.save_png(path)
	var d: Dictionary = _death(1, 1, 2, [])
	d["frames"] = [path]
	var t: DeathTrace = _trace()
	WorldState.combat = {"busy": true}
	t.echo(d)
	assert_eq(t.last_echo, "", "в бою — нет")
	WorldState.combat = {}
	t.echo(d)
	assert_eq(t.last_echo, "flash", "кадр той смерти на миг")
	t._echo_at_ms = -100000
	Settings.calm_flashback = true
	t.echo(d)
	assert_eq(t.last_echo, "sound", "Спокойный флешбек — только звук")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_echo_sound_is_licensed() -> void:
	assert_true(Sfx.licensed_files().has("death_echo_01.ogg"))
	assert_true(Sfx.scan(Sfx.ROOT).has("death_echo"))
