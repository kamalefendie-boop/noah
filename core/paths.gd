class_name Paths
extends RefCounted
## Пути к исходам (раздел 5, «Исходы, пути и наследие»; тест 4). Путь — записанный ввод:
## из какой точки возврата, с какой головой, какими командами Ной приходит к исходу.
## Файл <папка арки>/paths/<код>.json:
##   outcome  — исход, к которому путь ведёт;
##   from     — откуда путь начинается: точка ноль (начало арки, по умолчанию) или канонический
##              снимок для тестов систем (return_points.json);
##   keys     — на чём путь держится: action:<действие>, say:<ответ>, fact:<факт>,
##              flag:<флаг>, item:<вещь>, out:<кто>=<причина>; проверяется, что всё это случилось;
##   head     — голова пути: seed, facts, skills; по умолчанию зерно 0 и без навыков;
##   variants — варианты мира (по умолчанию — сочетание по умолчанию);
##   commands — [[шаг, порядковый номер, команда], ...] как в записи жизни;
##   plan     — (необязательно) тот же путь шагами высокого уровня; из него команды
##              записывает tools/record_paths.gd (см. execute_plan).
## Правило наполнения (каркас 14.12; #137): у каждого исхода минимум два пути, ключи которых не
## сводятся один к другому; из начала арки (точка ноль) есть путь к каждому исходу. Возврат после
## смерти — в пробуждение этой жизни, а не в заранее собранную точку, поэтому пути из других точек
## разрешены, но правилом не требуются.

## Сколько шагов мира путь может идти после последней команды, пока не кончится арка.
const TAIL_STEPS: int = 2 * 11520
## Сколько шагов мира план может ждать одного своего шага (дойти, дождаться конца действия).
const PLAN_STEP_LIMIT: int = 3 * 480


static func dir_path() -> String:
	return ArcData.dir() + "paths/"


## Все пути арки: [{id, outcome, from, keys, head, variants, commands}].
static func load_all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dir: DirAccess = DirAccess.open(dir_path())
	if dir == null:
		return out
	var files: Array = Array(dir.get_files())
	files.sort()
	for f: Variant in files:
		if not str(f).ends_with(".json"):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir_path() + str(f)))
		if not parsed is Dictionary:
			out.append({"id": str(f).get_basename(), "broken": true})
			continue
		var d: Dictionary = parsed
		# План обучения ведёт к первой точке, а не от точки к исходу. Его проходит test_prologue_path.
		if f == "prologue.json" and d.get("prologue") == true:
			continue
		var keys: Array[String] = []
		for k: Variant in d.get("keys", []):
			keys.append(str(k))
		out.append({
			"id": str(f).get_basename(),
			"outcome": str(d.get("outcome", "")),
			"from": str(d.get("from", ArcData.first_point_id())),
			"keys": keys,
			"head": d.get("head", {}),
			"variants": d.get("variants", {}),
			"commands": Recorder.normalize({"commands": d.get("commands", [])})["commands"],
			"plan": d.get("plan", []),
		})
	return out


## Ошибки в файлах путей (коды исходов, точек, ключей).
static func check_data(paths: Array[Dictionary], errors: Array[String]) -> void:
	var points: Dictionary = {}
	for p: Dictionary in ArcData.return_points():
		points[p["id"]] = true
	var actions: Dictionary = {}
	for a: Variant in ArcData.actions():
		actions[str((a as Dictionary)["id"])] = true
	for p: Dictionary in paths:
		var at: String = "paths/%s.json" % p["id"]
		if p.has("broken"):
			errors.append("%s — битый JSON" % at)
			continue
		if not Outcomes.catalog.has(p["outcome"]):
			errors.append("%s — нет такого исхода «%s»" % [at, p["outcome"]])
		if not points.has(p["from"]):
			errors.append("%s — нет такой точки возврата «%s»" % [at, p["from"]])
		if (p["keys"] as Array).is_empty():
			errors.append("%s — у пути нет ключей" % at)
		for k: String in p["keys"]:
			var kind: String = k.get_slice(":", 0)
			var arg: String = k.substr(kind.length() + 1)
			var ok: bool = true
			match kind:
				"action":
					# Действие-класс — «действие@цель» (Actions.CLASS_SEP).
					ok = actions.has(arg) or actions.has(arg.get_slice(Actions.CLASS_SEP, 0)) and Actions.actions.has(arg)
				"say":
					ok = Dialogues.option_index.has(arg)
				"fact":
					ok = (Rules.ctx()["facts"] as Dictionary).has(arg)
				"flag":
					ok = ArcData.declared_flags().has(arg)
				"item":
					ok = ArcData.items().has(arg)
				"out":
					ok = ArcData.npcs().has(arg.get_slice("=", 0)) and ArcData.out_reasons().has(arg.get_slice("=", 1))
				_:
					ok = false
			if not ok:
				errors.append("%s — непонятный ключ «%s»" % [at, k])


## Сколько кругов подряд время может стоять, прежде чем путь считается застрявшим.
const STUCK_LIMIT: int = 1000


## Проиграть путь. Возвращает {outcome, died, missing_keys, stalled}.
## Голова и мир заменяются: зовётся из тестов и отладки, не посреди игры.
static func run(path: Dictionary) -> Dictionary:
	var hit: Dictionary = {}
	var on_action: Callable = func(id: String, _label: String) -> void: hit["action:" + id] = true
	var on_say: Callable = func(_d: String, option: String) -> void: hit["say:" + option] = true
	Actions.finished.connect(on_action)
	Dialogues.said.connect(on_say)
	_prepare_head(path)
	Head.current_point = str(path["from"])
	WorldState.restore(Snapshots.for_point(str(path["from"])))
	Recorder.start_life()
	World.clear_queue()
	Knowledge.update_leads()
	var by_step: Dictionary = {}
	var last: int = WorldState.step
	for c: Variant in path["commands"]:
		var entry: Array = c
		var s: int = int(entry[0])
		if not by_step.has(s):
			by_step[s] = []
		(by_step[s] as Array).append(str(entry[2]))
		last = maxi(last, s)
	var life: int = Head.life
	var limit: int = last + TAIL_STEPS
	# Команды шага подаются один раз: пока время стоит (разговор открыт), шаг не растёт, и повторная
	# подача применила бы их заново. Круги без движения считаем, как в SnapshotBuilder.run_passive:
	# план, который оставил разговор открытым, кончается ошибкой, а не зависанием (аудит 14.12, В6).
	var asked: bool = Catches.interactive
	Catches.interactive = false  # путь — записанный ввод: окна откупа в нём нет (аудит В10)
	var fed: int = -1
	var stuck: int = 0
	var stalled: bool = false
	while WorldState.arc_outcome == "" and Head.life == life and WorldState.step <= limit:
		var before: int = WorldState.step
		if before != fed:
			fed = before
			for cmd: Variant in by_step.get(before, []):
				World.submit(str(cmd))
		World.step()
		stuck = stuck + 1 if WorldState.step == before and Head.life == life else 0
		if stuck > STUCK_LIMIT:
			push_error("Paths: время встало на шаге %d — путь «%s» прерван (разговор открыт? нужен шаг say … .next)" \
					% [WorldState.step, str(path.get("id", ""))])
			stalled = true
			break
	Actions.finished.disconnect(on_action)
	Dialogues.said.disconnect(on_say)
	var missing: Array[String] = []
	for k: String in path["keys"]:
		if not _key_happened(k, hit):
			missing.append(k)
	Catches.interactive = asked
	return {"outcome": WorldState.arc_outcome, "died": Head.life != life, "missing_keys": missing, "stalled": stalled}


static func _key_happened(k: String, hit: Dictionary) -> bool:
	if hit.has(k):
		return true
	var kind: String = k.get_slice(":", 0)
	var arg: String = k.substr(kind.length() + 1)
	match kind:
		"fact":
			return Head.facts.has(arg) or WorldState.learned.has(arg)
		"flag":
			return bool(WorldState.flags.get(arg, false))
		"item":
			return WorldState.has_item(arg)
		"out":
			return str(WorldState.npcs[arg.get_slice("=", 0)]["out"]) == arg.get_slice("=", 1)
	return false


static func _prepare_head(path: Dictionary) -> void:
	var h: Dictionary = path["head"]
	var seed_value: int = int(h.get("seed", 0))
	Head.new_game(seed_value, str(path["from"]))
	# Как при LoopManager.new_game: беды зависят от зерна прохождения, а не от потока головы.
	Head.playthrough_seed = seed_value
	Head.variants = Variants.defaults()
	var chosen: Dictionary = path["variants"]
	for v: Variant in chosen:
		Head.variants[str(v)] = str(chosen[v])
	for f: Variant in h.get("facts", []):
		Head.facts.append(str(f))
	Head.facts_at_life_start = Head.facts.size()
	var skills: Dictionary = h.get("skills", {})
	for sk: Variant in skills:
		Head.skills[str(sk)] = int(skills[sk])


## Правило наполнения по всем путям: [строки с нарушениями]. Пусто — всё в порядке.
## Тест 4: (а) у каждого исхода два пути с несводимыми ключами — откуда угодно; (б) из начала арки
## (точка ноль) — путь к каждому исходу (#137; раньше — к спасению и отступлению из каждой точки).
static func audit(paths: Array[Dictionary]) -> Array[String]:
	var problems: Array[String] = []
	var has_retreat: bool = false
	for outcome: Variant in Outcomes.catalog:
		has_retreat = has_retreat or _kind(str(outcome)) == "retreat"
		var mine: Array[Dictionary] = []
		for p: Dictionary in paths:
			if p.get("outcome", "") == outcome:
				mine.append(p)
		if mine.size() < 2:
			problems.append("исход «%s»: путей %d, нужно минимум два" % [outcome, mine.size()])
		elif not _has_irreducible_pair(mine):
			problems.append("исход «%s»: все пути держатся на одних и тех же ключах" % outcome)
	if not has_retreat:
		problems.append("нет исхода-отступления (outcomes.json → kind: retreat)")
	var start: String = ArcData.first_point_id()
	for outcome: Variant in Outcomes.catalog:
		var found: bool = false
		for p: Dictionary in paths:
			found = found or (p["from"] == start and p.get("outcome", "") == outcome)
		if not found:
			problems.append("из начала арки нет пути к исходу «%s»" % outcome)
	return problems


static func _kind(outcome: String) -> String:
	return str((Outcomes.catalog.get(outcome, {}) as Dictionary).get("kind", ""))


## Есть ли два пути, ни один набор ключей которых не содержит другой.
static func _has_irreducible_pair(paths: Array[Dictionary]) -> bool:
	for i: int in range(paths.size()):
		for j: int in range(i + 1, paths.size()):
			var a: Array[String] = paths[i]["keys"]
			var b: Array[String] = paths[j]["keys"]
			if not _subset(a, b) and not _subset(b, a):
				return true
	return false


static func _subset(a: Array[String], b: Array[String]) -> bool:
	for k: String in a:
		if not b.has(k):
			return false
	return true


## Отладка: записать текущую жизнь как путь к исходу record. Ключи — действия и ответы
## из записи (их надо проверить руками: оставить те, на которых путь держится).
static func save_life_as_path(record: Dictionary) -> String:
	if record.is_empty():
		return "Арка ещё не закончилась — нечего записывать."
	var keys: Array = []
	for c: Variant in Recorder.commands:
		var cmd: String = str((c as Array)[2])
		if cmd.begins_with("action:") and not cmd.begins_with("action:b:"):
			if not keys.has(cmd):
				keys.append(cmd)
		elif cmd.begins_with("say:"):
			if not keys.has(cmd):
				keys.append(cmd)
	# Голова пути — какой она была в начале этой жизни: узнанное по ходу жизни путь узнает сам.
	var facts: Array = []
	for i: int in range(Head.facts_at_life_start):
		facts.append(Head.facts[i])
	var data: Dictionary = {
		"_note": "Записано в игре (отладка). Оставьте в keys только то, на чём путь держится.",
		"outcome": record["outcome"],
		"from": Head.current_point,
		"keys": keys,
		"head": {"seed": str(Head.playthrough_seed), "facts": facts, "skills": Head.skills.duplicate()},
		"variants": Head.variants.duplicate(),
		"commands": Recorder.commands.duplicate(true),
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path()))
	var n: int = 1
	while FileAccess.file_exists(dir_path() + "%s_%s_%d.json" % [record["outcome"], Head.current_point, n]):
		n += 1
	var file: String = dir_path() + "%s_%s_%d.json" % [record["outcome"], Head.current_point, n]
	var f: FileAccess = FileAccess.open(file, FileAccess.WRITE)
	if f == null:
		return "Не записать %s" % file
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return "Путь записан: %s" % file.get_file()


# --- план пути ------------------------------------------------------------

## Выполнить план пути и записать команды. Шаги плана:
##   {"near": "object:<код>" | "npc:<кто>" | "zone:<зона>" | [x, y]} — дойти и встать рядом
##        (у человека — догонять, пока не окажешься рядом);
##   {"wait_until": "d2 23:00"}, {"wait": минуты};
##   {"do": "<действие>"[, "dose": 0–100]} — начать действие (оно должно быть среди кнопок на месте)
##        и дождаться конца; у действия с дозой — сколько насыпать;
##   {"talk": "<разговор>"}, {"say": "<ID ответа>"};
##   {"sneak": true|false}, {"run": true|false} — как идти дальше.
## Возвращает {commands, errors}. Голова и мир заменяются.
static func execute_plan(path: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	_prepare_head(path)
	Head.current_point = str(path["from"])
	WorldState.restore(Snapshots.for_point(str(path["from"])))
	Recorder.start_life()
	World.clear_queue()
	Knowledge.update_leads()
	var life: int = Head.life
	var ctx: Dictionary = {"run": false}
	var i: int = 0
	for st: Variant in path["plan"]:
		i += 1
		var step: Dictionary = st
		var at: String = "paths/%s.json, план, шаг %d" % [path["id"], i]
		var res: String = plan_step(step, ctx, at, errors)
		if res == "stop":
			break
		if Head.life != life:
			errors.append("%s — Ной умер (%s)" % [at, Head.deaths[Head.deaths.size() - 1]["cause"]])
			break
		if res == "fail":
			errors.append("%s — не вышло: %s" % [at, step])
			break
		if WorldState.arc_outcome != "":
			break
	return {"commands": Recorder.commands.duplicate(true), "errors": errors}


## Один шаг плана (формат — выше). ctx: {"run": идти бегом, "any_button": действие может быть не
## в первой тройке кнопок — для бота-тестера}. Возвращает "ok"; "fail" — шаг не вышел (сообщение
## пишет вызывающий); "stop" — ошибка уже записана в errors.
static func plan_step(step: Dictionary, ctx: Dictionary, at: String, errors: Array[String]) -> String:
	var ok: bool = true
	if step.has("near"):
		ok = _plan_near(step["near"], bool(ctx.get("run", false)), at, errors)
	elif step.has("wait_until"):
		var t: int = Clock.try_parse_time(str(step["wait_until"]))
		ok = t >= 0 and _step_while(func() -> bool: return WorldState.step < t, t - WorldState.step + 1)
	elif step.has("wait"):
		var t: int = WorldState.step + int(step["wait"]) * Clock.STEPS_PER_MINUTE
		ok = _step_while(func() -> bool: return WorldState.step < t, t - WorldState.step + 1)
	elif step.has("do"):
		var id: String = str(step["do"])
		var shown: bool = false
		var buttons: Array[String] = []
		var list: Array[Dictionary] = Actions.available_all() if bool(ctx.get("any_button", false)) else Actions.available()
		var in_cache: bool = id.begins_with("b:stash:") or id.begins_with("b:unstash:")
		for b: Dictionary in list:
			buttons.append(str(b["id"]))
			if b["id"] == id or (in_cache and b["id"] == Actions.CACHE_BUTTON and Actions.can_start(id)):
				shown = true
		if not shown:
			errors.append("%s — действия «%s» нет среди кнопок на месте (кнопки: %s; Ной в %s, %s)" % [
					at, id, ", ".join(buttons), WorldState.noah_cell(), Clock.format_step(WorldState.step)])
			return "stop"
		var finished: Array[String] = []
		var on_done: Callable = func(done_id: String, _label: String) -> void: finished.append(done_id)
		Actions.finished.connect(on_done)
		# Доза (полоса игрока) — в плане числом: {"do": "…", "dose": 50}.
		var dose: String = (Actions.DOSE_SEP + str(int(step["dose"]))) if step.has("dose") else ""
		World.submit("action:" + id + dose)
		World.step()
		_step_while(func() -> bool: return WorldState.busy_action != "", PLAN_STEP_LIMIT)
		Actions.finished.disconnect(on_done)
		if not finished.has(id):
			errors.append("%s — действие «%s» прервано (поймали? ушёл?) в %s" % [at, id, Clock.format_step(WorldState.step)])
			return "stop"
	elif step.has("talk"):
		World.submit("talk:" + str(step["talk"]))
		World.step()
		ok = Dialogues.is_open()
	elif step.has("say"):
		World.submit("say:" + str(step["say"]))
		World.step()
	elif step.has("sneak"):
		World.submit("sneak:" + ("on" if bool(step["sneak"]) else "off"))
		World.step()
	elif step.has("run"):
		ctx["run"] = bool(step["run"])
	else:
		errors.append("%s — непонятный шаг %s" % [at, step])
		return "stop"
	return "ok" if ok else "fail"


static func _step_while(cond: Callable, limit: int) -> bool:
	var n: int = 0
	var life: int = Head.life
	while cond.call() and n < limit and Head.life == life and WorldState.arc_outcome == "":
		World.step()
		n += 1
	return not cond.call() or Head.life != life or WorldState.arc_outcome != ""


static func _plan_near(target: Variant, run_mode: bool, at: String, errors: Array[String]) -> bool:
	var tries: int = 0
	while tries < 12:
		tries += 1
		var goal: Vector2i = _near_cell(target)
		if goal == Vector2i(-1, -1):
			errors.append("%s — не найти свободную клетку рядом с %s" % [at, target])
			return false
		if WorldState.noah_cell() == goal and WorldState.path.is_empty():
			return true
		World.submit("move:%d,%d%s" % [goal.x, goal.y, ",run" if run_mode else ""])
		World.step()
		var moving_to: Vector2i = goal
		var is_person: bool = str(target).begins_with("npc:")
		# К человеку — короткими отрезками: он тоже ходит.
		var limit: int = 64 if is_person else PLAN_STEP_LIMIT
		_step_while(func() -> bool: return not WorldState.path.is_empty(), limit)
		if not is_person and WorldState.noah_cell() == moving_to:
			return true
		if is_person and Grid.metres(WorldState.noah_cell(), WorldState.person_cell(str(target).trim_prefix("npc:"))) <= Actions.NEAR:
			return true
	return false


## Ближайшая по пути свободная клетка рядом с целью.
static func _near_cell(target: Variant) -> Vector2i:
	var candidates: Array[Vector2i] = []
	if target is Array:
		candidates.append(Vector2i(int((target as Array)[0]), int((target as Array)[1])))
	else:
		var t: String = str(target)
		var kind: String = t.get_slice(":", 0)
		var code: String = t.substr(kind.length() + 1)
		match kind:
			"zone":
				var r: Rect2i = Rules.ctx()["zone_rects"][code]
				for x: int in range(r.position.x, r.end.x):
					for y: int in range(r.position.y, r.end.y):
						candidates.append(Vector2i(x, y))
			"object", "npc":
				var c: Vector2i = Actions.object_cells.get(code, Vector2i(-1, -1)) if kind == "object" else WorldState.person_cell(code)
				for dx: int in range(-Grid.cells(Actions.NEAR), Grid.cells(Actions.NEAR) + 1):
					for dy: int in range(-Grid.cells(Actions.NEAR), Grid.cells(Actions.NEAR) + 1):
						if dx != 0 or dy != 0:
							candidates.append(c + Vector2i(dx, dy))
	var best: Vector2i = Vector2i(-1, -1)
	var best_len: int = 1 << 30
	var from: Vector2i = WorldState.noah_cell()
	for c: Vector2i in candidates:
		if not Grid.is_walkable(c) or Occupancy.holder(c, Occupancy.NOAH) != "":
			continue  # на занятую клетку не встать (#400)
		var length: int = 0 if c == from else Grid.astar.get_id_path(from, c).size()
		if (length > 0 or c == from) and length < best_len:
			best = c
			best_len = length
	return best
