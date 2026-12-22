extends GutTest
## Бой в овраге серой арки проходим с подготовкой (#193, шаг 3 #129): днём, крадучись, первым —
## тот, кто смотрит на вход. Ночью овраг убивает. Содержание арки в сообщениях не пересказывается.

const ORDER: Array[String] = ["g_archer", "g_cutter"]


func after_each() -> void:
	TestKit.reset()


## Пройти бой: напасть на затихший бой, в свой ход — удар рядом или бросок по первому из ORDER.
func _clear_ravine(head_seed: int) -> void:
	TestKit.reset(head_seed, true)
	TestKit.start_at("rp3")
	World.submit("sneak:on")
	var mouth: Array = ArcData.zones()["ravine_mouth"].spots[0]
	var entry := Vector2i(mouth[0], mouth[1])
	World.submit("move:%d,%d" % [entry.x, entry.y])
	var g: int = 0
	while WorldState.noah_cell() != entry and g < 8 * 120:
		World.step()
		g += 1
	assert_eq(WorldState.noah_cell(), entry)
	var site: Array = ArcData.zones()["ravine"].spots[0]
	World.submit("move:%d,%d" % [int(site[0]) + 5, int(site[1])])
	for tick: int in 120:
		World.step()
		if WorldState.path.is_empty():
			break
	World.submit("move:%d,%d" % [int(site[0]) + 1, int(site[1])])  # клетка уже в овраге (rect x 0..6)
	g = 0
	while g < 8 * 240 and Head.deaths.is_empty() and not WorldState.flags.has("scouts_dead"):
		if Combat.is_active():
			if Combat.is_noah_turn():
				# Ножи остаются в павших, забрать их — действие хода (решение автора 22.12): только
				# когда своих нет.
				if int(WorldState.items["knives"]) == 0:
					for i: int in FallenState.of().bodies.size():
						if Combat.can_recover(i):
							World.submit("crecover:%d" % i)
							World.step()
							break
				for uid: String in ORDER:
					if CombatStrikes.can_stab(uid):
						World.submit("cstab:" + uid)
						break
					if CombatStrikes.can_throw(uid):
						World.submit("cthrow:%s,body,hit" % uid)
						break
				World.step()
				if Combat.is_noah_turn():
					World.submit("cend")
		else:
			var targets: Array[String] = Combat.attack_targets()
			if not targets.is_empty():
				World.submit("action:b:attack:" + (ORDER[0] if targets.has(ORDER[0]) else targets[0]))
		World.step()
		g += 1


func test_prepared_noah_clears_the_ravine_by_day() -> void:
	for head_seed: int in [12345, 7, 99]:
		_clear_ravine(head_seed)
		assert_eq(Head.deaths.size(), 0, "зерно %d: Ной жив" % head_seed)
		assert_true(WorldState.flags.has("scouts_dead"), "зерно %d: разведка перебита" % head_seed)


func test_the_ravine_kills_at_night() -> void:
	TestKit.reset(12345, true)
	TestKit.start_at("rp5")
	var night: int = Clock.parse_time("d3 22:05")
	while WorldState.step < night:
		World.step()
	var deaths: int = Head.deaths.size()
	var site: Array = ArcData.zones()["ravine"].spots[0]
	for i: int in 8 * 10:
		WorldState.noah_x = int(site[0])
		WorldState.noah_y = int(site[1])
		World.step()
		if Head.deaths.size() != deaths:
			break
	assert_eq(Head.deaths.size(), deaths + 1)
