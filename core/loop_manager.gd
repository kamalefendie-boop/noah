extends Node
## Смерть, выбор точки возврата, откат мира, сохранение.
## die() только ставит отметку; откат — в конце шага (World.step вызывает resolve_death).

## Мир заменён снимком (смерть или новая игра). Сцена мира пересоздаётся целиком.
signal world_restored(info: Dictionary)
## Сохранение записано (#333): главная сцена снимает стоп-кадр места для главного меню.
signal saved
## Смерть посчитана, мир ещё прежний (до восстановления): сцена запоминает последний миг для показа
## смерти. info: cause, n (номер смерти в Head.deaths, с 1), new, cell [x, y], dir (куда обращено тело —
## noah_heading), hit_from [x, y] (откуда пришёл удар; пусто — неизвестно), crisis (смерть довела до
## срыва или конца игры — своя подача). Только для показа: в мир и голову обработчик не пишет.
signal death_presenting(info: Dictionary)
## Арка закончилась (arc_end:<исход>): record — запись летописи (Outcomes.compose).
signal arc_ended(outcome: String, record: Dictionary)

const SAVE_VERSION: int = 8  # в голове появились показанные фокусы. В версии 7 их список пуст.
const DEFAULT_SAVE_PATH: String = "user://save.json"
## После ошибки диска автоматически повторяем запись раз в игровую минуту.
const SAVE_RETRY_STEPS: int = Clock.STEPS_PER_MINUTE

var save_path: String = DEFAULT_SAVE_PATH
## Игра запущена из сцены (не из тестов): включены автосохранение и сохранение при выходе.
var booted: bool = false
## Новый запрос (разговор, выбор, ход в бою) не ждёт отложенного повтора (RunState.save_requested).
var save_requested: bool:
	get:
		return RunState.save_requested or failed_save_step >= 0
	set(value):
		RunState.save_requested = value
## Шаг последнего автосохранения: пока время стоит (ход в бою, разговор), не писать каждый вызов.
var last_autosave_step: int = -1
## Шаг последней ошибки записи, -1 — нет ожидающего повтора.
var failed_save_step: int = -1
## При повторе записи смерти резервная копия тоже должна быть после возврата.
var _retry_no_return: bool = false
## До успешной записи не заменяем исправную .bak повреждённым основным файлом.
var _keep_backup: bool = false
## Полоса броска или хватки открыта (ревью наград R10): команда «мимо», которая применится,
## если игру закроют или убьют, пока полоса на экране. Лежит в сохранении, не в мире.
var strip_miss: String = ""
## Сцена показывает смерть и флешбек (есть графика — камп ставит при запуске): после смерти в голове
## ставится Head.flashback_pending, и сохранение с ним пишется до показа. Без графики — false.
var present_deaths: bool = false
## Клетка, откуда пришёл смертельный удар (DeathMark.NO_CELL).
const NO_CELL: Vector2i = DeathMark.NO_CELL
## Исполнитель смерти, которого Ной не видел (каркас, раздел 2).
const UNKNOWN: String = StateSchema.UNKNOWN_EXECUTOR


func reset(test_save_path: String) -> void:
	save_path = test_save_path
	booted = false
	_reset_saves()
	strip_miss = ""
	present_deaths = false
	DeathMark.clear()
	RunState.wake_pending = false


## Встроенная сцена без стартового экрана сохраняет прежний порядок запуска.
func boot() -> void:
	if not try_continue():
		boot_new()


func has_save_files() -> bool:
	return FileAccess.file_exists(save_path) or FileAccess.file_exists(save_path + ".bak")


## Не подменяем неудачную загрузку новой игрой: до выбора в меню даже выход не пишет файл.
func try_continue() -> bool:
	booted = true
	if load_save_data(SaveFile.read(save_path, false)):
		return true
	if load_save_data(SaveFile.read(save_path + ".bak", false), true):
		return true
	booted = false
	return false


## skip_prologue (#333): пролог уже пройден в прошлых прохождениях, игрок выбрал «сразу в лагерь».
## Прежнее прохождение перед этим копируется (archive_old_save, #348).
func boot_new(skip_prologue: bool = false) -> void:
	booted = true
	if has_save_files():
		archive_old_save()
	new_game(_fresh_seed(), skip_prologue)


## Новое прохождение с первой арки. Зерно прохождения выбирает варианты мира;
## копия памяти дара ложится в голову и внутри прохождения не меняется.
func new_game(head_seed: int, skip_prologue: bool = false) -> void:
	Replay.reset()
	_reset_saves()
	strip_miss = ""
	if ArcData.arc_id() != ArcData.first_arc_id():
		ArcData.use_arc(ArcData.first_arc_id())
		World.load_arc()
	var prologue: bool = Prologue.enabled and not skip_prologue
	var point: String = "" if prologue else ArcData.first_point_id()
	Head.new_game(head_seed, point)
	Head.playthrough_seed = head_seed
	Head.variants = Variants.choose(head_seed)
	Head.gift = Outcomes.gift_entries()
	Outcomes.note_new_playthrough()
	Snapshots.prepare(Head.variants)
	WorldState.restore(SnapshotBuilder.start_snapshot() if prologue else Snapshots.for_point(point))
	if point != "":
		Head.zero_head = Head.snapshot_for_wake()  # память точки ноль — для срыва до неё (#118)
	Head.arc_start = Head.start_of_arc()
	Recorder.start_life()
	World.clear_queue()
	Knowledge.update_leads()
	DeathMark.clear()
	save()
	world_restored.emit({"reason": "new_game", "point": point})


func new_game_fresh_seed() -> void:
	new_game(_fresh_seed())


# --- смерть ---------------------------------------------------------------

## Отметка смерти (DeathMark.mark): системы ставят её сами, здесь — для петли и тестов.
func die(cause: String, hit_from: Vector2i = NO_CELL, by: String = "") -> void:
	DeathMark.mark(cause, hit_from, by)


func has_pending_death() -> bool:
	return DeathMark.pending()


## Вся смерть одним куском, в конце шага.
func resolve_death() -> void:
	var cause: String = DeathMark.cause
	var by: String = DeathMark.by
	var way: String = ArcData.death_way(cause)
	var death_step: int = DeathMark.step
	var death_from: Vector2i = DeathMark.from
	DeathMark.clear()
	Replay.stop("diverged")  # в той жизни Ной дожил до последнего решения — значит, мир пошёл иначе
	# Жизнь началась с точки, с которой её пишет Recorder: точка могла уйти вперёд при пробуждении.
	var from_point: String = Recorder.point
	var cell: Vector2i = WorldState.noah_cell()

	# Запись жизни — в голову, к записям всех жизней с точки, с которой жизнь началась.
	# До первой точки и при продолжении пролога у пути нет исходного снимка.
	var rec_index: int = -1
	if from_point != "" and not Recorder.from_prologue:
		if not Head.recordings.has(from_point):
			Head.recordings[from_point] = []
		var recs: Array = Head.recordings[from_point]
		recs.append(StateSchema.life_record(Recorder.to_dict()))  # тот же вид, что после загрузки
		rec_index = recs.size() - 1

	# Цена смерти (раздел 5, «Смерть», пп. 4–5). Новизна — по паре «способ + исполнитель» (каркас, #116).
	# «Новое» одно для всего (решено автором 13 декабря 2026): факт, новое в памяти боя, сложенная
	# фраза, цепочка, проверенная догадка, узнанная черта (Head.saw_new_this_life). Повторная пара стоит
	# вдвое, только если нового не было. Очков смерть не даёт: они копятся в жизни (копилка, #120).
	var is_new: bool = not Head.has_died_by(way, by)
	var learned_new_facts: bool = Head.facts.size() > Head.facts_at_life_start
	var fresh: bool = Head.saw_new_this_life()
	var heavy: bool = ArcData.is_heavy_death(cause)
	var stale: bool = not is_new and not fresh
	Head.stress += Growth.death_cost(heavy, stale)

	# Только опознанный исполнитель ясной смерти попадает на личный лист.
	if WorldState.npcs.has(by) and Head.faces.has(by) and Head.life_pages.clear_cause(cause):
		Head.life_pages.episode(by,"killer",death_step)
	var leaf: Dictionary = Head.life_pages.finish(death_step) if not RunState.simulating and not RunState.building else {}
	Head.life += 1
	Head.total_lives += 1
	# Возврат — в закреплённую точку (каркас, раздел 3; #117): предпоследнее пробуждение этой линии,
	# двигается только вперёд; случайного выбора нет. До первой точки (пролог) — точка ноль.
	var to_point: String = Head.current_point if Head.current_point != "" else ArcData.first_point_id()
	Head.deaths.append({
		"cause": cause,
		"way": way,
		"by": by,
		"step": death_step,
		"x": cell.x,
		"y": cell.y,
		"from": from_point,
		"to": to_point,
		"new": is_new,
		"point": false,  # очков смерть больше не даёт (копилка, #120); поле — для старых читателей
		"arc": Head.arc,
		"heavy": heavy,
		"fresh": fresh,
		"stale": stale,
		"further": Head.further > Head.further_at_life_start,
		"rec": rec_index,
		# Только показ (#386): тень Ноя на месте смерти — куда смотрел и откуда пришёл удар (назад / вперёд).
		"dir": WorldState.noah_heading,
		"hit": [] if death_from == NO_CELL else [death_from.x, death_from.y],
	})
	if not leaf.is_empty():
		Head.deaths.back()["leaf"] = leaf
	var chain: Array = DeathChain.take(death_step)  # строка-цепочка причины (#121): только показ
	if not chain.is_empty():
		(Head.deaths.back() as Dictionary)["chain"] = chain
	if rec_index >= 0:
		(Head.deaths.back() as Dictionary)["rec"] = Replay.prune(from_point)
	Relations.name_nameless(by, "killer")  # безымянный убийца получает прозвище (#125)
	Head.current_point = to_point
	if Head.zero_head.is_empty():
		Head.zero_head = Head.snapshot_for_wake()  # смерть в прологе — первая встреча с точкой ноль
	Head.facts_at_life_start = Head.facts.size()
	Head.news_at_life_start = Head.news
	Head.further_at_life_start = Head.further

	# Показ смерти (раздел 5, «Подача смерти и возврата»): сцена запоминает последний миг старого
	# мира — он ещё на месте. Только для показа; пассивный прогон и расчёт срыва ничего не показывают.
	# crisis — смерть доводит до предела (срыв или конец арки): у них своя подача.
	var crisis: bool = Head.stress >= Development.limit and not (Head.cracked and Settings.test_build_on())
	# Второй предел кончает арку, а не игру (каркас, раздел 5; #119): мир остаётся на миг смерти — по нему
	# считается итог, сохранение цело. Пассивный прогон и расчёт срыва арку не кончают.
	var ends_arc: bool = crisis and Head.cracked and not RunState.simulating and not RunState.building
	if not RunState.simulating and not RunState.building:
		var from: Array = [] if death_from == NO_CELL else [death_from.x, death_from.y]
		# by_cell — где стоит исполнитель-человек в миг смерти: камера держит его (#121); нет — Ноя.
		var by_cell: Array = []
		if WorldState.npcs.has(by):
			var bc: Vector2i = WorldState.person_cell(by)
			by_cell = [bc.x, bc.y]
		death_presenting.emit({"cause": cause, "way": way, "by": by, "n": Head.deaths.size(), "new": is_new,
				"cell": [cell.x, cell.y], "dir": WorldState.noah_heading, "hit_from": from, "crisis": crisis,
				"by_cell": by_cell})
	if ends_arc:
		Development.on_death(cause, by)  # шрамы, обида, раздача — как у любой смерти
		Head.forget_life()
		Head.close_calls = {}
		World.clear_queue()
		Head.flashback_pending = false
		arc_end(Outcomes.worst_outcome(), true)
		return

	# Мир — снимок точки возврата; Ной в нём сначала стоит застывший (stress.json → death).
	# Очередь ввода сбрасывается; запись жизни помнит, что жизнь началась с застывания.
	WorldState.restore(Snapshots.for_point(to_point))
	trim_wakes(to_point)
	WorldState.noah_frozen_until = WorldState.step + Development.frozen_steps
	World.clear_queue()
	Recorder.start_life()
	Knowledge.update_leads()

	# Навыки, порча памяти, срыв.
	Development.on_death(cause, by)
	Head.forget_life()  # пережитое — для карт этой смерти (#120); новая жизнь — с нуля
	Head.close_calls = {}  # что было рядом, осталось в той жизни (#562)

	# Одним файлом, уже с восстановленным миром, до любого показа смерти.
	if RunState.simulating:
		return
	# Флешбек при возврате ждёт показа (закрыли игру посреди — доиграется при загрузке). У срыва
	# своя подача — флешбека нет.
	Head.flashback_pending = present_deaths and not crisis
	save(true)  # .bak — тоже после смерти, не мир, где Ной ещё жив (аудит 11.12, Д3)
	world_restored.emit({"reason": "death", "cause": cause, "way": way, "by": by, "new": is_new,
			"learned": learned_new_facts, "fresh": fresh, "stale": stale, "point": Head.current_point})


## Пробуждения позже точки — из погибшей линии жизни: выбросить (#117).
func trim_wakes(point: String) -> void:
	var at: int = Snapshots.point_step(point) if Snapshots.is_wake(point) else -1
	Head.wakes = Head.wakes.filter(func(w: Dictionary) -> bool: return int(w["step"]) <= at)


# --- пробуждения (каркас, раздел 3; #117) ----------------------------------

## Ной проснулся после настоящего сна (Body.note_wake): снимок — в конце шага, если Ной в нём не умер.
func note_wake() -> void:
	Body.note_wake()


func wake_sleep_steps() -> int:
	return Body.wake_sleep_steps()


## Снимок мира и головы в пробуждение; точка — предпоследнее пробуждение, только вперёд.
## Пробуждения старше недели (return_points.json → keep_wake_days) выбрасываются, точка — никогда.
func record_wake() -> void:
	if not RunState.wake_pending:
		return
	RunState.wake_pending = false
	if has_pending_death():
		return
	var id: String = Snapshots.WAKE_PREFIX + str(WorldState.step)
	if not Head.wake_record(id).is_empty():
		return
	Head.wakes.append({"id": id, "step": WorldState.step, "world": Head.as_saved(WorldState.snapshot()),
			"head": Head.snapshot_for_wake()})
	var fixed: bool = false
	if Head.wakes.size() >= 2:
		var candidate: Dictionary = Head.wakes[Head.wakes.size() - 2]
		if int(candidate["step"]) > Snapshots.point_step(Head.current_point):
			Head.current_point = str(candidate["id"])
			fixed = true
	var oldest: int = WorldState.step - ArcData.return_setting("keep_wake_days") * Clock.STEPS_PER_DAY
	var point: String = Head.current_point
	var zero: String = Head.zero_point  # точку ноль не выбрасывают: туда ведёт глубокий срыв (#226)
	Head.wakes = Head.wakes.filter(func(w: Dictionary) -> bool:
		return int(w["step"]) >= oldest or str(w["id"]) == point or str(w["id"]) == zero)
	Head.dirty = true
	if fixed:
		Development.on_point_fixed()


## Начать жизнь заново с той же точки, пока Ной ещё ничего не сделал (для «Повторить путь»):
## мир — снимок точки, запись жизни — с начала. Голова не трогается. frozen_until — застывание, с
## которым началась повторяемая жизнь (запись жизни, Recorder.frozen_until): повтор начинается так же.
func restart_life(reason: String, frozen_until: int = 0) -> void:
	WorldState.restore(Snapshots.for_point(Head.current_point))
	WorldState.noah_frozen_until = frozen_until
	World.clear_queue()
	Recorder.start_life()
	Knowledge.update_leads()
	if booted:
		save()
	world_restored.emit({"reason": reason, "point": Head.current_point})


## Конец арки: исход закрепляется, мир дальше не шагает. Итог (эпилог по условиям, наследие)
## ложится в летопись головы, исход — в память дара. Пассивный прогон и расчёт срыва
## ничего не закрепляют. limit — арку кончил второй предел (#119).
func arc_end(outcome: String, limit: bool = false) -> void:
	if WorldState.arc_outcome != "" or DeathMark.pending():
		return  # Ной уже умер в этом шаге — исход не закрепляется
	WorldState.arc_outcome = outcome
	if RunState.building or RunState.simulating:
		return
	if not limit:
		CloseCalls.settle()  # арка кончилась посреди беды, а Ной жив — обошёл (#562)
	var record: Dictionary = Outcomes.compose(outcome, limit)
	Head.chronicle.append(record)
	for e: Variant in record["legacy"]:
		if not Head.legacy.has(str(e)):
			Head.legacy.append(str(e))
	Outcomes.remember(Head.arc, outcome)
	Head.dirty = true
	if booted:
		save()
		_write_checkpoint({"reason": "arc_end"})  # выход в меню конец арки не отменяет (#675)
	arc_ended.emit(outcome, record)


## Итог закрытой арки (последняя запись летописи) или {} — арка ещё идёт.
func last_record() -> Dictionary:
	if WorldState.arc_outcome == "" or Head.chronicle.is_empty():
		return {}
	return Head.chronicle[Head.chronicle.size() - 1]


func has_next_arc() -> bool:
	return ArcData.next_arc_id() != ""


## После итога — следующая арка с её первой точки. Голова остаётся (навыки, глаголы, стресс,
## трещина, смерти), знания закрытой арки уходят в летопись, номер жизни начинается заново.
func next_arc() -> bool:
	var next: String = ArcData.next_arc_id()
	if WorldState.arc_outcome == "" or next.is_empty():
		return false
	Head.archive_arc(int(ArcData.stress_data().get("arc_relief", 0)))
	ArcData.use_arc(next)
	World.load_arc()
	Head.arc = next
	Head.playthrough_seed = Rng.head.seed + Head.chronicle.size()
	Head.variants = Variants.choose(Head.playthrough_seed)
	var first: String = ArcData.first_point_id()
	Head.current_point = first
	Head.zero_point = ""
	Head.zero_head = Head.snapshot_for_wake()
	Head.arc_start = Head.start_of_arc()
	Snapshots.prepare(Head.variants)
	WorldState.restore(Snapshots.for_point(first))
	Recorder.start_life()
	World.clear_queue()
	Knowledge.update_leads()
	DeathMark.clear()
	save()
	world_restored.emit({"reason": "next_arc", "point": first, "arc": next})
	return true


## «Начать арку заново» (каркас, раздел 5; #119): после любого конца арки — мир и Ной как на начале
## этой арки (Head.arc_start), прежние концы остаются в летописи как попытки. Наследие этой арки
## уходит вместе с головой (на начале арки его ещё не было).
func can_restart_arc() -> bool:
	return WorldState.arc_outcome != "" and not Head.arc_start.is_empty()


func restart_arc() -> bool:
	if not can_restart_arc():
		return false
	var attempts: Array[Dictionary] = Head.chronicle.duplicate(true)
	var start: Dictionary = Head.arc_start
	Head.from_dict(start)
	Head.arc_start = start
	Head.chronicle = attempts
	Replay.reset()
	_reset_saves()
	strip_miss = ""
	var point: String = Head.current_point
	Snapshots.prepare(Head.variants)
	WorldState.restore(SnapshotBuilder.start_snapshot() if point == "" else Snapshots.for_point(point))
	Recorder.start_life()
	World.clear_queue()
	Knowledge.update_leads()
	DeathMark.clear()
	Head.dirty = true
	save()
	world_restored.emit({"reason": "restart_arc", "point": point, "arc": Head.arc})
	return true


## «Прощающий режим» (Settings.forgiving; каркас, раздел 5; #119): после конца арки — назад на неделю,
## в самое раннее пробуждение не дальше keep_wake_days дней от конца (или в начало арки, если оно
## ближе). Голова остаётся, как при возврате; прежний конец — в летописи как попытка, наследие этой
## арки снимается: арка ещё идёт.
func can_forgive() -> bool:
	return WorldState.arc_outcome != "" and Settings.forgiving_on() and forgive_point() != ""


func forgive_point() -> String:
	var bound: int = WorldState.step - ArcData.return_setting("keep_wake_days") * Clock.STEPS_PER_DAY
	var zero: String = Head.zero()
	if Snapshots.point_step(zero) >= bound:
		return zero
	for w: Variant in Head.wakes:
		if int((w as Dictionary)["step"]) >= bound:
			return str((w as Dictionary)["id"])
	return Head.current_point


func forgive() -> bool:
	if not can_forgive():
		return false
	var point: String = forgive_point()
	var prefix: String = Head.arc + ":"
	var kept: Array[String] = []
	for e: String in Head.legacy:
		if not e.begins_with(prefix):
			kept.append(e)
	Head.legacy = kept
	Head.life += 1
	Head.total_lives += 1
	Head.facts_at_life_start = Head.facts.size()
	Head.news_at_life_start = Head.news
	Head.further_at_life_start = Head.further
	Head.current_point = point
	Head.flashback_pending = false
	WorldState.restore(Snapshots.for_point(point))
	trim_wakes(point)
	Recorder.start_life()
	World.clear_queue()
	Knowledge.update_leads()
	DeathMark.clear()
	Head.dirty = true
	save()
	world_restored.emit({"reason": "forgive", "point": point})
	return true


# --- сохранение -----------------------------------------------------------

func save_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"head": Head.to_dict(),
		"world": WorldState.snapshot(),
		"life_record": Recorder.to_dict(),
		"strip_miss": strip_miss,
	}


## Полоса показана: сразу пишем сохранение с отметкой. Закрыть игру на полосе — честный промах,
## перебросить нельзя.
func open_strip(miss_cmd: String) -> void:
	strip_miss = miss_cmd
	save()


## Полоса закрыта, результат отправлен командой: отметка снимается, сохранение — в конце шага,
## уже с применённым результатом.
func close_strip() -> void:
	strip_miss = ""
	save_requested = true


func _reset_saves() -> void:
	_keep_backup = false
	save_requested = false
	last_autosave_step = -1
	failed_save_step = -1
	_retry_no_return = false


## Проверяем срок до сериализации. При паузе шаг не меняется, явный запрос действует сразу.
func autosave_due(periodic: bool) -> bool:
	if RunState.save_requested:
		return true
	if failed_save_step >= 0:
		return WorldState.step - failed_save_step >= SAVE_RETRY_STEPS
	return Head.dirty or periodic


## no_return — сохранение смерти: прошлая версия в .bak не остаётся (SaveFile.write).
func save(no_return: bool = false) -> bool:
	if RunState.simulating:
		return false  # идёт расчёт срыва: в мире сейчас не тот мир (сохранение с отметкой срыва уже есть)
	_retry_no_return = _retry_no_return or no_return
	var retrying: bool = failed_save_step >= 0
	RunState.save_requested = false
	if SaveFile.write(save_path, save_data(), _retry_no_return, not retrying, _keep_backup) != OK:
		failed_save_step = WorldState.step
		return false
	if retrying:
		print("сохранение снова пишется")
	failed_save_step = -1
	_retry_no_return = false
	_keep_backup = false
	Head.dirty = false
	saved.emit()
	return true


## Проверяем обязательные части до восстановления. Иначе значения по умолчанию
## из restore() превращают неполный файл в новую жизнь с чужой головой.
func _complete_save(data: Dictionary) -> bool:
	if not _whole(data.get("version")) or int(data["version"]) not in [7, SAVE_VERSION]:
		return false
	for key: String in ["head", "world", "life_record"]:
		if not data.get(key) is Dictionary:
			return false
	var head: Dictionary = data["head"]
	var world: Dictionary = data["world"]
	var record: Dictionary = data["life_record"]
	if not head.get("arc") is String or not ArcData.has_arc(head["arc"]) \
			or not head.get("current_point") is String or not head.get("rng_head") is Dictionary \
			or not _whole(head.get("life")) or head["life"] < 1 \
			or not head.get("facts") is Array or not head.get("deaths") is Array:
		return false
	var rng: Dictionary = head["rng_head"]
	if not str(rng.get("seed", "")).is_valid_int() or not str(rng.get("state", "")).is_valid_int():
		return false
	if not _whole(world.get("step")) or not world.get("noah") is Array or world["noah"].size() != 2 \
			or not _whole(world["noah"][0]) or not _whole(world["noah"][1]) \
			or not world.get("npcs") is Dictionary or not world.get("world_seed") is String \
			or not world.get("items") is Dictionary or not _valid_path(world.get("path")):
		return false
	for npc: Variant in world["npcs"].values():
		if not npc is Dictionary or not _valid_path(npc.get("path", [])):
			return false
	for key: String in ["commands", "fingerprints"]:
		if not record.get(key) is Array:
			return false
		var length: int = 3 if key == "commands" else 2
		for row: Variant in record[key]:
			if not row is Array or row.size() != length or not _whole(row[0]) or not row[-1] is String \
					or (length == 3 and not _whole(row[1])):
				return false
	return true


## Проверяем весь путь до восстановления, пока можно безопасно перейти к .bak.
func _valid_path(path: Variant) -> bool:
	if not path is Array:
		return false
	for cell: Variant in path:
		if not cell is Array or cell.size() != 2 or not _whole(cell[0]) or not _whole(cell[1]):
			return false
	return true


## Числа из JSON приходят как float, из save_data() — как int.
func _whole(value: Variant) -> bool:
	return (value is int or value is float) and value >= 0 and value == int(value)


func _valid_point(data: Dictionary) -> bool:
	var head: Dictionary = data["head"]
	var point: String = head["current_point"]
	if point == "":
		var world: Dictionary = data["world"]
		return data["version"] == SAVE_VERSION and Prologue.enabled and head["life"] == 1 \
				and world["step"] < Prologue.first_step and world.get("arc_outcome", "") == ""
	if Snapshots.is_wake(point):
		# Пробуждение — его снимок лежит в голове этого же сохранения (#117).
		for w: Variant in head.get("wakes", []):
			if w is Dictionary and str((w as Dictionary).get("id", "")) == point and (w as Dictionary).get("world") is Dictionary:
				return true
		return false
	for entry: Dictionary in ArcData.return_points():
		if entry["id"] == point:
			return true
	return false


func load_save_data(data: Dictionary, from_backup: bool = false) -> bool:
	if not _complete_save(data):
		return false
	var arc: String = data["head"]["arc"]
	var previous: String = ArcData.arc_id()
	if arc != previous:
		ArcData.use_arc(arc)
		World.load_arc()
	if not _valid_point(data):
		if arc != previous:
			ArcData.use_arc(previous)
			World.load_arc()
		return false
	Head.from_dict(data["head"])
	Snapshots.prepare(Head.variants)
	WorldState.restore(data["world"])
	Recorder.from_dict(data["life_record"])
	if Head.ink.is_empty():
		Head.life_pages.begin()
		var since := Snapshots.point_step(Recorder.point)
		if not Recorder.from_prologue and since >= 0 and since <= WorldState.step:
			Head.ink.start = since
	World.clear_queue()
	DeathMark.clear()
	strip_miss = ""
	_reset_saves()
	_keep_backup = from_backup
	world_restored.emit({"reason": "load", "point": Head.current_point})
	# Игру закрыли на открытой полосе: результат — «мимо», как честный промах (пишется в запись).
	var miss: String = str(data.get("strip_miss", ""))
	if miss != "" and (miss.begins_with("action:") or Combat.waits_for_noah()):
		World.submit(miss)
		save_requested = true
		World.apply_queued()
	return true


## Выход из игры крестиком окна — сохранение в миг выхода (решение автора 18.12, #321).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and booted:
		save()


# --- точка возврата для выхода в меню (#321) --------------------------------------

## Выход в главное меню возвращает жизнь к последнему возврату — и мир, и память Ноя как в тот миг
## (решение автора 18.12): срочно уйти — на рабочий стол, там сохраняется миг выхода; меню же не
## даёт переиграть с выгодой, теряется только время. Копия сохранения в миг возврата — отдельным файлом.
func checkpoint_path() -> String:
	return save_path.get_basename() + "_point.json"


func _ready() -> void:
	world_restored.connect(_write_checkpoint)


## Каждый возврат к жизни (новая игра, смерть, срыв, следующая арка, назад на неделю) и конец арки — новая точка.
## Загрузка точку не меняет: «Продолжить» после рабочего стола помнит прежнюю.
func _write_checkpoint(info: Dictionary) -> void:
	if str(info.get("reason", "")) == "load" or RunState.simulating or RunState.building:
		return
	SaveFile.write(checkpoint_path(), save_data(), true, false)


## Выйти в меню: основное сохранение становится точкой возврата (и .bak — тоже, без мига выхода).
## Точки нет или она негодна (старое сохранение) — сохраняем миг выхода, как раньше.
func leave_to_menu() -> bool:
	var point: Dictionary = SaveFile.read(checkpoint_path(), false)
	if not _complete_save(point):
		save()
		return false
	(point["head"] as Dictionary)["play_seconds"] = Head.play_seconds  # время в игре не откатывается
	if SaveFile.write(save_path, point, true) != OK:
		save()
		return false
	Head.dirty = false
	if FileAccess.file_exists(checkpoint_shot_path()):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(checkpoint_shot_path()),
				ProjectSettings.globalize_path(shot_path()))
	return true


## Стоп-кадр места для главного меню (#333): основного сохранения и точки возврата. Снимает главная сцена.
func shot_path() -> String:
	return save_path.get_basename() + "_shot.png"


func checkpoint_shot_path() -> String:
	return save_path.get_basename() + "_point_shot.png"


## Что лежит в файле сохранения (#333), до загрузки: none — нет, ok — можно продолжить, old — от старой
## версии игры (продолжить нельзя, начнётся новая), broken — не читается.
func save_state() -> String:
	if not has_save_files():
		return "none"
	var data: Dictionary = SaveFile.read(save_path)
	var v: Variant = data.get("version")
	if (v is int or v is float) and int(v) not in [7, SAVE_VERSION]:
		return "old"
	if _can_resume(data) or backup_only():
		return "ok"  # основное негодно, резервное годно — продолжится резервное (#348)
	return "broken"


## Сколько пропадёт при откате к пробуждению (#348), для честного предупреждения в паузе:
## {"point": есть ли годная точка, "seconds": секунд игры с пробуждения, "step": шаг точки}.
func rollback_loss() -> Dictionary:
	var point: Dictionary = SaveFile.read(checkpoint_path(), false)
	if not _complete_save(point):
		return {"point": false, "seconds": 0, "step": -1}
	var played: Variant = (point["head"] as Dictionary).get("play_seconds", 0)
	var then: int = int(played) if (played is int or played is float) else 0
	return {"point": true, "seconds": maxi(0, Head.play_seconds - then),
			"step": int((point["world"] as Dictionary)["step"])}


## В меню нельзя ради проверки переключать мир. Точку другой арки проверит загрузка.
func _can_resume(data: Dictionary) -> bool:
	return _complete_save(data) and (data["head"]["arc"] != ArcData.arc_id() or _valid_point(data))


## Основное сохранение не читается или неполное, а резервная копия годна (#348).
func backup_only() -> bool:
	return not _can_resume(SaveFile.read(save_path, false)) \
			and _can_resume(SaveFile.read(save_path + ".bak", false))


## Перед «Новой игрой» прежнее прохождение не теряется (#348): основной файл (или резервный, если основной
## негоден) копируется в save_old_<дата>.json рядом; хранятся три последних — для отчёта об ошибке.
const OLD_KEEP: int = 3


func archive_old_save() -> String:
	var src: String = ProjectSettings.globalize_path(save_path)
	if not FileAccess.file_exists(src) or backup_only():
		src += ".bak"
	if not FileAccess.file_exists(src):
		return ""
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var dir: String = src.get_base_dir()
	var dest: String = dir.path_join("%s_old_%s.json" % [save_path.get_file().get_basename(), stamp])
	if DirAccess.copy_absolute(src, dest) != OK:
		return ""
	var olds: Array[String] = old_saves()
	while olds.size() > OLD_KEEP:
		DirAccess.remove_absolute(dir.path_join(olds.pop_front()))
	return dest


## Копии прежних прохождений, старые первыми.
func old_saves() -> Array[String]:
	var out: Array[String] = []
	var prefix: String = save_path.get_file().get_basename() + "_old_"
	for f: String in DirAccess.get_files_at(ProjectSettings.globalize_path(save_path).get_base_dir()):
		if f.begins_with(prefix) and f.ends_with(".json"):
			out.append(f)
	out.sort()
	return out


## «Начать жизнь заново» в паузе (#324): как выход в меню — сохранение становится точкой возврата, —
## и сразу «Продолжить» без главного меню (main читает continue_on_start при запуске сцены).
var continue_on_start: bool = false


func restart_from_point() -> void:
	leave_to_menu()
	continue_on_start = true
	Clock.running = false
	booted = false
	get_tree().reload_current_scene()



func _fresh_seed() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0) ^ Time.get_ticks_usec()
