extends GutTest
## Цепочка арок (тест 15): переход в следующую арку, голова между арками, наследие, загрузка.
## Вторая арка для теста — копия данных первой в user:// с событием, которое читает наследие.

const TWO_DIR: String = "user://test_arc_two/"


func before_each() -> void:
	TestKit.reset()
	_copy_dir("res://data/arc1/", TWO_DIR)
	var flags: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TWO_DIR + "flags.json"))
	(flags["flags"] as Dictionary)["remembered_ambush"] = "наследие первой арки прочитано (тест)"
	_write(TWO_DIR + "flags.json", flags)
	var events: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TWO_DIR + "events.json"))
	(events["events"] as Array).append({"id": "legacy_check", "at": "d1 19:05",
			"if": ["legacy:arc1:outcome=ambush", "legacy:arc1:out:sivy=dead"], "then": ["set:remembered_ambush"]})
	_write(TWO_DIR + "events.json", events)
	ArcData.arcs_override = [{"id": "arc1", "dir": "res://data/arc1/"}, {"id": "arc_two", "dir": TWO_DIR, "title": "Вторая (тест)"}]
	ArcData.use_arc("arc1")
	World.load_arc()


func after_each() -> void:
	TestKit.reset()


func _e(list: Array) -> Array[Dictionary]:
	var errors: Array[String] = []
	var out: Array[Dictionary] = Rules.compile_effects(list, "тест", errors)
	assert_eq(errors, [] as Array[String])
	return out


func test_next_arc_keeps_the_self_and_archives_the_knowledge() -> void:
	Head.facts.append("woodpile_hideout")
	Head.skills = {"stealth": 1}
	Head.stress = 10
	Head.relieved.append("fact:woodpile_hideout")
	Head.life = 5
	World.apply(_e(["out:sivy=dead", "arc_end:ambush"]))
	assert_true(LoopManager.has_next_arc())
	assert_true(LoopManager.next_arc())
	assert_eq(ArcData.arc_id(), "arc_two")
	assert_eq(Head.arc, "arc_two")
	assert_eq(Head.facts, [] as Array[String], "знания арки ушли в летопись")
	assert_eq(Head.skills, {"stealth": 1}, "навыки остались")
	assert_eq(Head.stress, 10 - int(ArcData.stress_data()["arc_relief"]))
	assert_eq(Head.relieved, [] as Array[String], "снять стресс снова можно в новой арке")
	assert_eq(Head.life, 1, "номер жизни — заново")
	assert_eq(Head.total_lives, 1 + 0, "жизни за всю игру не сбрасываются")
	assert_eq(Head.chronicle.size(), 1)
	assert_eq(WorldState.arc_outcome, "")
	assert_false(LoopManager.has_next_arc(), "дальше арок нет")
	# Событие второй арки читает наследие первой.
	TestKit.steps(8 * 10)
	assert_true(bool(WorldState.flags.get("remembered_ambush", false)))


func test_load_continues_in_the_right_arc() -> void:
	World.apply(_e(["out:sivy=dead", "arc_end:ambush"]))
	LoopManager.next_arc()
	TestKit.steps(8 * 10)
	LoopManager.save()
	var fp: String = WorldState.fingerprint()
	ArcData.use_arc("arc1")
	World.load_arc()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(ArcData.arc_id(), "arc_two")
	assert_eq(WorldState.fingerprint(), fp)


func test_legacy_is_only_from_earlier_arcs() -> void:
	var errors: Array[String] = []
	Rules.compile_conditions(["legacy:arc_two:outcome=averted"], "тест", errors)
	assert_false(errors.is_empty(), "в первой арке нет наследия второй")


static func _copy_dir(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to))
	var dir: DirAccess = DirAccess.open(from)
	for f: String in dir.get_files():
		if f.ends_with(".import") or f.ends_with(".uid"):
			continue
		var src: String = FileAccess.get_file_as_string(from + f)
		var out: FileAccess = FileAccess.open(to + f, FileAccess.WRITE)
		out.store_string(src)
		out.close()
	for d: String in dir.get_directories():
		_copy_dir(from + d + "/", to + d + "/")


static func _write(path: String, data: Dictionary) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
