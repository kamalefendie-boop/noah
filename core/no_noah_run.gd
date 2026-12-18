class_name NoNoahRun
extends RefCounted
## Проверка «мир без Ноя» (решение автора 15.12; #303): арка от начала до условия своего конца, а Ноя
## в мире нет (RunState.no_noah: его не видят и не слышат, его нет на месте, убить нельзя, заметность —
## ноль, команд нет). По каркасу хребет арки идёт сам, что бы ни делал Ной: если без Ноя арка не доходит
## до конца или мир встаёт — сюжет держится на герое. Только тесты и бот: ничего не сохраняется,
## конец арки — без летописи (RunState.building). Отчёт — числами (по серой арке автору без содержания).

## Сколько шагов подряд время может не идти, пока прогон не считается вставшим.
const STUCK_STEPS: int = 1000


## Прогон на зерне мира world_seed (строкой, как в start.json; "" — зерно арки) не дольше max_days дней.
## {outcome, days, stuck, deaths, named, alive, dead, out, roles, roles_empty, drama, unfired, errors}.
static func run(world_seed: String = "", max_days: int = 60) -> Dictionary:
	var report: Dictionary = {"outcome": "", "days": 0, "stuck": false, "deaths": 0, "named": 0, "alive": 0,
			"dead": 0, "out": 0, "roles": 0, "roles_empty": 0, "drama": false, "unfired": [] as Array[String],
			"errors": [] as Array[String]}
	World.load_arc()
	if not World.data_errors.is_empty():
		report["errors"] = World.data_errors.duplicate()
		return report
	RunState.building = true
	RunState.no_noah = true
	RunState.no_noah_deaths.clear()
	LoopManager.booted = false
	World.clear_queue()
	Head.new_game(0, ArcData.first_point_id())
	Head.variants = Variants.defaults()
	var start: Dictionary = SnapshotBuilder.start_snapshot()
	if world_seed != "":
		start["world_seed"] = world_seed
	WorldState.restore(start)
	Recorder.start_life()
	var first: int = WorldState.step
	var last: int = first + max_days * Clock.STEPS_PER_DAY
	var fired: Dictionary = {}
	var stuck: int = 0
	while WorldState.step < last:
		var before: int = WorldState.step
		World.step()
		if WorldState.step == before:
			stuck += 1
			if stuck > STUCK_STEPS:
				report["stuck"] = true
				break
			continue
		stuck = 0
		if WorldState.step % Clock.STEPS_PER_MINUTE == 0:
			for d: Variant in (DramaState.of().drama.get("done", []) as Array):
				fired[str(d)] = true
			var end: String = Outcomes.end_reached()
			if end != "":
				report["outcome"] = end
				break
	report["days"] = (WorldState.step - first) / Clock.STEPS_PER_DAY
	report["deaths"] = RunState.no_noah_deaths.size()
	_people(report)
	report["drama"] = Drama.enabled()
	var unfired: Array[String] = []
	for pid: String in Drama.piece_ids():
		if not fired.has(pid):
			unfired.append(pid)
	report["unfired"] = unfired
	RunState.no_noah = false
	RunState.building = false
	return report


## Именные: живы, убиты, выбыли; носители ролей на месте.
static func _people(report: Dictionary) -> void:
	for code: String in ArcData.npc_codes():
		if str((ArcData.npcs()[code] as Dictionary).get("nameless", "")) != "":
			continue
		report["named"] = int(report["named"]) + 1
		var out: String = str(WorldState.npcs[code]["out"])
		var key: String = "alive" if out == "" else ("dead" if out == "dead" else "out")
		report[key] = int(report[key]) + 1
	for role: String in Roles.ids():
		report["roles"] = int(report["roles"]) + 1
		var who: String = Roles.holder(role)
		if who == "" or not WorldState.npcs.has(who) or str(WorldState.npcs[who]["out"]) != "":
			report["roles_empty"] = int(report["roles_empty"]) + 1


## Строка отчёта без содержания арки — только числа.
static func line(seed_label: String, r: Dictionary) -> String:
	var end: String = "дошла до конца за %d дн." % int(r["days"]) if str(r["outcome"]) != "" \
			else ("ВРЕМЯ ВСТАЛО" if bool(r["stuck"]) else "НЕ ДОШЛА за %d дн." % int(r["days"]))
	var drama: String = "Драматург выключен" if not bool(r["drama"]) \
			else "кусков не сработало: %d" % (r["unfired"] as Array).size()
	return "%s: %s; Ноя убили бы %d раз; именных %d — живы %d, убиты %d, выбыли %d; ролей %d, пустых %d; %s" % [
			seed_label, end, int(r["deaths"]), int(r["named"]), int(r["alive"]), int(r["dead"]), int(r["out"]),
			int(r["roles"]), int(r["roles_empty"]), drama]
