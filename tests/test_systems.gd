extends GutTest
## Реестр систем (Systems, #231): World читает данные арки и зовёт системы по спискам реестра.
## Порядок шага сверяют снимки и пути (тест 2, test_paths); здесь — что списки целы и подпись одна.


func before_each() -> void:
	TestKit.reset()


func _labels(list: Array[Callable]) -> Array[String]:
	var out: Array[String] = []
	for c: Callable in list:
		var obj: Object = c.get_object()
		var who: String = str((obj as Node).name) if obj is Node else ""
		if obj is Script:
			who = (obj as Script).resource_path.get_file().get_basename()
		var method: String = str(c.get_method())
		out.append(who + "." + method if who != "" else method)
	return out


func test_every_entry_takes_one_argument() -> void:
	for list: Array[Callable] in [Systems.loaders(), Systems.on_step(), Systems.on_minute()]:
		assert_false(list.is_empty())
		for c: Callable in list:
			assert_true(c.is_valid(), str(c))
			assert_eq(c.get_argument_count(), 1, str(c))


func test_step_order_is_the_world_order() -> void:
	var labels: Array[String] = _labels(Systems.on_step())
	var head: Array[String] = ["Timeline.on_step", "Errands.on_step", "Schedules.on_step",
			"World.follow_step", "systems.<anonymous lambda>", "body.on_step", "Actions.on_step",
			"World.poison_step", "Perception.on_step", "catches.on_step", "searches.on_step", "occupancy.separate",
			"Combat.on_step", "Dialogues.on_step"]  # шаг Ноя — через правило клетки (#400)
	assert_eq(labels.slice(0, head.size()), head)
	assert_eq(labels.size(), head.size() + 2, "за ними Лица (Faces.on_step)")
	assert_eq(labels.back(), "troubles.on_step", "и беды (#680)")


func test_data_loads_through_the_registry() -> void:
	assert_eq(World.read_arc(), [] as Array[String], "заглушки читаются без ошибок")
	assert_eq(Systems.loaders().size(), 31)
