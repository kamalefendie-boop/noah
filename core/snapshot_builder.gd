class_name SnapshotBuilder
extends RefCounted
## Канонические снимки точек возврата (раздел 5): мир таким, каким он был бы,
## если бы Ной ни во что не вмешивался. Получаются прогоном мира от начала арки
## (start.json) со скриптом пассивного Ноя (passive.json) и сохраняются как данные.
##
## Пересобрать после любой правки данных арки:
##   godot_console --headless -s res://tools/rebuild_snapshots.gd

const NOTE: String = "Сгенерировано: godot_console --headless -s res://tools/rebuild_snapshots.gd — руками не править."

## Идёт пассивный прогон: конец арки не пишет летопись и память дара, ничего не сохраняется.
static var building: bool = false


## Мир в начале арки в формате WorldState.snapshot().
static func start_snapshot() -> Dictionary:
	var start: Dictionary = ArcData.start()
	return {
		"step": Clock.parse_time(str(start.get("time", "d1 00:00"))),
		"noah": start.get("noah", [0, 0]),
		"npcs": start.get("npcs", {}),
		"world_seed": str(start.get("world_seed", "0")),
	}


## Команды пассивного Ноя по шагам: шаг -> [команды]. Он выполняет поручения
## (идёт в их зоны) плюс дополнительные команды из passive.json.
static func passive_by_step() -> Dictionary:
	var out: Dictionary = Errands.passive_commands()
	for c: Variant in ArcData.passive_commands():
		var cmd: Dictionary = c
		var s: int = Clock.parse_time(str(cmd["at"]))
		if not out.has(s):
			out[s] = []
		(out[s] as Array).append(str(cmd["cmd"]))
	return out


## Начать пассивную жизнь с начала арки (чистая голова, без сохранения на диск).
## Голова пассивного Ноя знает только варианты мира; памяти дара у него нет.
static func begin_passive(chosen: Dictionary = {}) -> void:
	LoopManager.booted = false
	World.clear_queue()
	Head.new_game(0, ArcData.first_point_id())
	Head.variants = chosen.duplicate(true)
	WorldState.restore(start_snapshot())
	Recorder.start_life()


## Шагать пассивным Ноем до шага until_step (или до смерти, или до конца арки).
static func run_passive(until_step: int, script: Dictionary) -> void:
	var life: int = Head.life
	var stuck: int = 0
	while WorldState.step < until_step and Head.life == life and WorldState.arc_outcome == "":
		var before: int = WorldState.step
		for cmd: Variant in script.get(WorldState.step, []):
			World.submit(str(cmd))
		World.step()
		stuck = stuck + 1 if WorldState.step == before else 0
		if stuck > 1000:
			push_error("SnapshotBuilder: время встало на шаге %d — пассивный прогон прерван" % WorldState.step)
			break


## Пересчитать снимки всех точек для вариантов chosen (пусто — по умолчанию).
## Возвращает {"snapshots": {код: снимок}, "errors": [...]}.
static func build_all(chosen: Dictionary = {}) -> Dictionary:
	var errors: Array[String] = []
	World.load_arc()
	errors.append_array(World.data_errors)
	var snapshots: Dictionary = {}
	if not errors.is_empty():
		return {"snapshots": snapshots, "errors": errors}
	building = true
	begin_passive(chosen if not chosen.is_empty() else Variants.defaults())
	var script: Dictionary = passive_by_step()
	for p: Dictionary in ArcData.return_points():
		var target: int = int(p["step"])
		if target < WorldState.step:
			errors.append("точка %s раньше начала арки" % p["id"])
			break
		run_passive(target, script)
		if Head.life != 1:
			errors.append("пассивный Ной умер до точки %s — так нельзя (правило арки)" % p["id"])
			break
		if WorldState.arc_outcome != "":
			errors.append("арка закончилась до точки %s" % p["id"])
			break
		# Алиби: что пассивный Ной застал сам (источники с passive: true).
		for f: String in Knowledge.passive_facts_until(target):
			if not WorldState.learned.has(f):
				WorldState.learned.append(f)
		var snap: Dictionary = WorldState.snapshot()
		snap["fingerprint"] = WorldState.fingerprint()
		snap["_note"] = NOTE
		snapshots[str(p["id"])] = snap
	building = false
	return {"snapshots": snapshots, "errors": errors}


## То же посреди игры: голова, мир, запись жизни и очередь возвращаются как были.
static func build_preserving(chosen: Dictionary) -> Dictionary:
	var head: Dictionary = Head.to_dict()
	var world: Dictionary = WorldState.snapshot()
	var record: Dictionary = Recorder.to_dict()
	var queue: Array[String] = World.queue.duplicate()
	var booted: bool = LoopManager.booted
	var result: Dictionary = build_all(chosen)
	building = false
	Head.from_dict(head)
	WorldState.restore(world)
	Recorder.from_dict(record)
	World.queue = queue
	LoopManager.booted = booted
	return result


## Пересобрать и записать файлы снимков. true — всё хорошо.
static func rebuild_and_write() -> bool:
	var result: Dictionary = build_all()
	var errors: Array = result["errors"]
	if not errors.is_empty():
		for e: Variant in errors:
			printerr("Снимки не пересобраны: ", e)
		return false
	var snapshots: Dictionary = result["snapshots"]
	for p: Dictionary in ArcData.return_points():
		var path: String = ProjectSettings.globalize_path(ArcData.dir() + "snapshots/" + str(p["snapshot"]))
		var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			printerr("Не записать ", path)
			return false
		f.store_string(JSON.stringify(snapshots[p["id"]], "\t", true) + "\n")
		f.close()
		print("%s  %s  %s" % [p["id"], Clock.format_step(int(p["step"])), str(snapshots[p["id"]]["fingerprint"]).substr(0, 12)])
	ArcData.clear_cache()
	return true
