extends Node
## Лог для теста на друзьях («Летопись», раздел 17; очередь «Лог для теста на друзьях», «Лог: награды
## и цена»). Игра сама пишет, что делал тестер, — без записи экрана и опросов; тестер присылает папку.
##
## Только запись в файлы: мир и голову лог не меняет, детерминизм не страдает. Включает сцена
## лагеря (start); в тестах, снимках, пассивном прогоне и расчёте срыва лог молчит.
##
## Файлы (папка user://session_logs/; user://logs/ занята логом самого Godot):
## - session_<дата>_<время>.jsonl — события этой сессии, по строке JSON на событие: t (секунды
##   реального времени от начала сессии), kind, step (шаг мира), life (жизнь за игру), replay
##   (идёт «Повторить путь»), дальше поля события;
## - playthrough_<зерно>.json — итог прохождения, копится через все сессии (награды и цена,
##   счётчики); переписывается целиком при каждой смерти и при выходе.

const DIR: String = "user://session_logs/"
## Бездействие: столько реального времени без клавиш и кнопок мыши.
const IDLE_MS: int = 60000
## Выход: что было за последнюю минуту.
const LAST_MINUTE_MS: int = 60000
## Быстрый ответ в знакомом узле разговора — считается пропуском знакомого.
const QUICK_SAY_MS: int = 2000
const SUMMARY_VERSION: int = 1

var enabled: bool = false
## Где сейчас игрок (ставит сцена каждый кадр).
var screen: String = "world":
	set(value):
		if value == screen:
			return
		if not _quiet():
			_add_screen_time(Time.get_ticks_msec())
		screen = value
		# Сколько игрок думает (#373): с первого показа карт и окна срыва до выбора.
		if value == "cards" and _cards_seen_ms == NOT_SEEN:
			_cards_seen_ms = Time.get_ticks_msec()
		elif value == "breakdown" and _breakdown_seen_ms == NOT_SEEN:
			_breakdown_seen_ms = Time.get_ticks_msec()
var dir: String = DIR
## Куда пишет лог, если папку не назвали (start()): игра — DIR, тесты — папка своего прогона (#240).
var default_dir: String = DIR

var _file: FileAccess
var _session_path: String = ""
var _t0: int = 0
var _recent: Array[Dictionary] = []
var _last_input_ms: int = 0
var _idle_since: int = -1
var _speed: int = 1
var _life_ms: int = 0
var _screen_since_ms: int = 0
var _screen_life: int = 0
var _screen_ms: Dictionary = {}
var _action_started_at: int = -1
var _collapse_at: int = -1
var _first_new_ms: int = -1
var _life_rewards: Dictionary = {}
var _node_ms: int = 0
var _node_familiar: bool = false
var _deaths_this_session: int = 0
var _summary: Dictionary = {}
## Сколько настоящих смертей (не записей срыва) уже в логе: срыв пишется после своей смерти. Без
## графики срыв считается ещё до того, как смерть дошла до лога, — тогда он ждёт её (_breakdown_waits).
var _deaths_logged: int = 0
var _breakdown_waits: bool = false
## Когда была последняя смерть (мс), пока игрок после неё ничего не нажал; -1 — ждать нечего.
## Первое нажатие — событие death_first_input (ux U29: сколько длится подача смерти для игрока).
var _death_ms: int = -1
## Когда игрок впервые увидел карты этой раздачи и окно выбора глубины срыва (#373); -1 — не видел.
const NOT_SEEN: int = -1
var _cards_seen_ms: int = NOT_SEEN
var _breakdown_seen_ms: int = NOT_SEEN
## Нажатия в главном меню до начала лога (#345): пишутся при start, со временем от запуска игры.
var _early: Array[Dictionary] = []
const EARLY_MAX: int = 100


# --- включение и выключение ----------------------------------------------------------

## Экспорт Windows задаёт версию в override.cfg рядом с исполняемым файлом.
## Системы мира пишут в лог через Trace (нижний слой): лог — приёмник (раздел 3 «Слои», #148).
func _init() -> void:
	Trace.sink = _on_trace


func _on_trace(what: String, args: Array) -> void:
	callv(what, args)


func build_version() -> String:
	var version: String = str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	return version if not version.is_empty() else "из исходников"


## Начать сессию: новый файл событий, итог прохождения — из его файла (или новый).
func start(log_dir: String = "") -> void:
	if enabled:
		return
	dir = log_dir if log_dir != "" else default_dir
	DirAccess.make_dir_recursive_absolute(dir)
	var stamp: String = Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	_session_path = dir + "session_%s.jsonl" % stamp
	_file = FileAccess.open(_session_path, FileAccess.WRITE)
	if _file == null:
		return
	enabled = true
	_t0 = Time.get_ticks_msec()
	_last_input_ms = _t0
	_idle_since = -1
	_recent = []
	_speed = Clock.speed
	_deaths_this_session = 0
	_deaths_logged = _real_deaths()
	_breakdown_waits = false
	_death_ms = -1
	_cards_seen_ms = -1
	_breakdown_seen_ms = -1
	_new_life()
	_screen_since_ms = _t0
	_screen_life = Head.total_lives
	_screen_ms.clear()
	_action_started_at = -1
	_collapse_at = -1
	_load_summary()
	_summary["sessions"] = int(_summary.get("sessions", 0)) + 1
	_connect()
	event("session_start", {"arc": Head.arc, "point": Head.current_point, "stress": Head.stress,
			"stage": str(Growth.stage()["id"]), "deaths": Head.deaths.size(), "points": Head.skill_points,
			"playthrough": str(Head.playthrough_seed), "file": _session_path.get_file(), "build": build_version(),
			"launch_s": snappedf(float(_t0) / 1000.0, 0.1)})  # секунды от запуска игры до игры (#345)
	for e: Dictionary in _early:
		event("menu", {"screen": str(e["screen"]), "button": str(e["button"]),
				"at_launch_s": snappedf(float(int(e["ms"])) / 1000.0, 0.1)})
		_count_in("menu_presses", "%s:%s" % [e["screen"], e["button"]])
	_early.clear()
	print("Лог сессии: ", ProjectSettings.globalize_path(_session_path))


## Выключить (тесты): без записи выхода.
func stop() -> void:
	if not enabled:
		return
	_disconnect()
	enabled = false
	if _file != null:
		_file.close()
	_file = null


func session_path() -> String:
	return _session_path


func summary() -> Dictionary:
	return _summary


func _quiet() -> bool:
	return not enabled or RunState.building or RunState.simulating


# --- запись -------------------------------------------------------------------

## Записать событие. Общие поля добавляются сами.
func event(kind: String, data: Dictionary = {}, life: int = -1) -> void:
	if _quiet() or _file == null:
		return
	var now: int = Time.get_ticks_msec()
	var line: Dictionary = {"t": snappedf(float(now - _t0) / 1000.0, 0.1), "kind": kind,
			"step": WorldState.step, "life": Head.total_lives if life < 0 else life}
	if Replay.active:
		line["replay"] = true
	line.merge(data)
	_file.store_line(JSON.stringify(line))
	_file.flush()
	_recent.append({"ms": now, "kind": kind})
	while not _recent.is_empty() and now - int(_recent[0]["ms"]) > LAST_MINUTE_MS:
		_recent.pop_front()


# --- меню (#345; аудит меню 18.12, пункт 13): читают ли предупреждение ----------------

## Нажата кнопка меню: where — start или pause, button — код кнопки. До начала лога — в очередь.
func menu(where: String, button: String) -> void:
	if not enabled:
		if _early.size() < EARLY_MAX:
			_early.append({"ms": Time.get_ticks_msec(), "screen": where, "button": button})
		return
	_count_in("menu_presses", "%s:%s" % [where, button])
	_ux_event("menu", {"screen": where, "button": button})


## Открыта пауза: why — esc, focus (окно потеряло фокус), settings_back (назад из настроек).
func pause_opened(why: String) -> void:
	if _quiet():
		return
	_count_in("pause_opened", why)
	_ux_event("pause_open", {"why": why})


## Пауза закрыта: continue, esc, settings, desktop, menu, restart.
func pause_closed(how: String) -> void:
	if _quiet():
		return
	_count_in("pause_closed", how)
	_ux_event("pause_close", {"how": how})


## Откат (в меню или жизнь заново) отменён на подтверждении: what — menu или restart.
func rollback_cancelled(what: String) -> void:
	if _quiet():
		return
	_count_in("rollback_cancelled", what)
	_ux_event("rollback_cancel", {"what": what})


func _count(key: String, by: int = 1) -> void:
	_summary[key] = int(_summary.get(key, 0)) + by


func _count_in(key: String, sub: String, by: int = 1) -> void:
	var d: Dictionary = _summary.get(key, {})
	d[sub] = int(d.get(sub, 0)) + by
	_summary[key] = d


func _ux_event(kind: String, data: Dictionary, life: int = -1) -> void:
	if _quiet():
		return
	_count_in("event_counts", kind)
	event(kind, data, life)


# --- итог прохождения -------------------------------------------------------------

func _summary_path() -> String:
	return dir + "playthrough_%s.json" % str(Head.playthrough_seed)


func _load_summary() -> void:
	var d: Dictionary = SaveFile.read(_summary_path())
	if int(d.get("version", 0)) != SUMMARY_VERSION:
		d = {"version": SUMMARY_VERSION, "playthrough": str(Head.playthrough_seed), "arc": Head.arc}
	_summary = d


func _write_summary() -> void:
	if not enabled:
		return
	_summary["real_minutes"] = snappedf(float(_summary.get("real_ms_before", 0)) / 60000.0
			+ float(Time.get_ticks_msec() - _t0) / 60000.0, 0.1)
	_summary["deaths_total"] = Head.deaths.size()
	_summary["stress_now"] = Head.stress
	_summary["stage_now"] = str(Growth.stage()["id"])
	SaveFile.write(_summary_path(), _summary)


# --- жизнь и награды -------------------------------------------------------------------

func _new_life() -> void:
	_life_ms = Time.get_ticks_msec()
	_first_new_ms = -1
	_life_rewards = {}


## Награда этой жизни (ревью наград R7): факт, цепочка, фраза, карта, облегчение, новое в памяти боя.
func reward(kind: String) -> void:
	if _quiet():
		return
	if not _life_rewards.has(kind):
		_life_rewards[kind] = true
		event("reward", {"what": kind})


# --- сигналы систем ------------------------------------------------------------------

func _connect() -> void:
	LoopManager.world_restored.connect(_on_restored)
	LoopManager.arc_ended.connect(_on_arc_ended)
	Knowledge.fact_learned.connect(_on_fact)
	Knowledge.chain_found.connect(_on_chain)
	Head.relieved_now.connect(_on_relief)
	Actions.finished.connect(_on_action)
	Dialogues.node_shown.connect(_on_node)
	Dialogues.closed.connect(_on_dialogue_closed)
	Dialogues.said.connect(_on_said)
	Errands.auto_stopped.connect(_on_auto_stopped)
	Perception.caught.connect(_on_caught)
	Combat.combat_ended.connect(_on_combat_ended)
	Development.broke_down.connect(_on_breakdown)
	LoopManager.death_presenting.connect(_on_death_presenting)


func _disconnect() -> void:
	for pair: Array in [[LoopManager.world_restored, _on_restored], [LoopManager.arc_ended, _on_arc_ended],
			[Knowledge.fact_learned, _on_fact], [Knowledge.chain_found, _on_chain],
			[Head.relieved_now, _on_relief], [Actions.finished, _on_action],
			[Dialogues.node_shown, _on_node], [Dialogues.closed, _on_dialogue_closed],
			[Dialogues.said, _on_said], [Errands.auto_stopped, _on_auto_stopped],
			[Perception.caught, _on_caught], [Combat.combat_ended, _on_combat_ended],
			[Development.broke_down, _on_breakdown], [LoopManager.death_presenting, _on_death_presenting]]:
		var sig: Signal = pair[0]
		if sig.is_connected(pair[1]):
			sig.disconnect(pair[1])


func _on_restored(info: Dictionary) -> void:
	var reason: String = str(info.get("reason", ""))
	_action_started_at = -1
	_collapse_at = -1
	if reason == "death" or reason == "new_game" or reason == "next_arc" or _screen_life != Head.total_lives:
		_log_screen_time(reason, Time.get_ticks_msec())
	if reason == "death":
		_on_death()
	elif reason == "new_game":
		_count_in("woke_at", str(info.get("point", "")))
		event("new_game", {"point": info.get("point", "")})
		_new_life()
	elif reason != "load":
		event("restart", {"reason": reason, "point": info.get("point", "")})
		_new_life()


## Срыв применён (игрок выбрал глубину; в тестах и без графики — сразу после смерти): отдельным
## событием, всегда после события смерти.
func _on_breakdown(_voluntary: bool) -> void:
	var last: Dictionary = Head.deaths[-1] if not Head.deaths.is_empty() else {}
	if not Head.is_breakdown(last):
		return
	if _real_deaths() > _deaths_logged:
		_breakdown_waits = true  # без графики: смерть, после которой срыв, ещё не в логе
		return
	_log_breakdown(last)


func _log_breakdown(last: Dictionary) -> void:
	_count("breakdowns")
	var line: Dictionary = {"voluntary": bool(last.get("voluntary", false)), "at": last["step"], "to": last["to"],
			"stress": Head.stress, "stage": str(Growth.stage()["id"])}
	var think: float = _think_s(_breakdown_seen_ms)
	if think >= 0.0:
		line["think_s"] = think  # сколько думал над глубиной (#373)
		_count("breakdown_think_s", roundi(think))
	_breakdown_seen_ms = -1
	event("breakdown", line)
	_write_summary()


## Смерть: последняя настоящая (запись срыва идёт после неё — отдельным событием breakdown).
## Ступень усталости Ноя, если он умер в бою (мир ещё старый: показ смерти идёт до отката).
var _death_fatigue: String = ""
## Где умер Ной (#436, карта смертей для подгонки): клетка до отката, ставит показ смерти.
var _death_cell: Array = []


func _on_death_presenting(_info: Dictionary) -> void:
	_death_cell = [WorldState.noah_x, WorldState.noah_y]
	_death_fatigue = ["fresh", "winded", "spent"][Combat.tier(Combat.NOAH)] if Combat.tier(Combat.NOAH) >= 0 else ""


## Копилка дала очко (#120, Trace из Growth): источник — fight, survive, dodge или parted (#562).
func point_gained(source: String) -> void:
	if _quiet():
		return
	reward("point")
	_count("points")
	_count_in("points_by_source", source)


## Половина очка: сбежал из боя (#694).
func half_point_gained(source: String) -> void:
	if not _quiet():
		_count_in("half_points_by_source", source)


func _on_death() -> void:
	var d: Dictionary = Head.last_death()
	if d.is_empty():
		return
	var now: int = Time.get_ticks_msec()
	var cause: String = str(d["cause"])
	var cost: int = Growth.death_cost(bool(d["heavy"]), bool(d["stale"]))
	var life_s: float = snappedf(float(now - _life_ms) / 1000.0, 0.1)
	# Повтор знакомого: сколько реального времени жизнь шла до первого нового (всё — если нового не было).
	var familiar_s: float = life_s if _first_new_ms < 0 else snappedf(float(_first_new_ms - _life_ms) / 1000.0, 0.1)
	var rewards: Array = _life_rewards.keys()
	rewards.sort()
	_deaths_this_session += 1
	_count("deaths")
	if bool(d["new"]):
		_count("new_deaths")
	_count("stress_from_deaths", cost)
	_count("familiar_seconds", int(familiar_s))
	_count_in("woke_at", str(d["to"]))
	# Серия жизней без награды (цель — не больше двух).
	if rewards.is_empty():
		_count("lives_without_reward")
		if int(_summary["lives_without_reward"]) > int(_summary.get("longest_without_reward", 0)):
			_summary["longest_without_reward"] = _summary["lives_without_reward"]
			_summary["longest_ended_at_death"] = Head.deaths.size()
	else:
		_summary["lives_without_reward"] = 0
	event("death", {"cause": cause, "new": d["new"], "point": d["point"], "heavy": d["heavy"],
			"stale": d["stale"], "fresh": d["fresh"], "further": d.get("further", false),
			"stress_cost": cost, "stress": Head.stress, "stage": str(Growth.stage()["id"]),
			"from": d["from"], "to": d["to"], "life_s": life_s,
			"familiar_s": familiar_s, "rewards": rewards, "deaths": Head.deaths.size(),
			"fatigue": _death_fatigue, "cell": _death_cell})
	if d.get("second_limit", false):
		event("second_limit", {"cause": cause, "stress": Head.stress})
	_death_fatigue = ""
	_death_cell = []
	_glances.clear()
	_new_life()
	_write_summary()
	_death_ms = now
	_deaths_logged = _real_deaths()
	if _breakdown_waits:
		_breakdown_waits = false
		if Head.is_breakdown(Head.deaths[-1]):
			_log_breakdown(Head.deaths[-1])


## Сколько в голове настоящих смертей (без записей срыва).
func _real_deaths() -> int:
	var n: int = 0
	for d: Dictionary in Head.deaths:
		if not Head.is_breakdown(d):
			n += 1
	return n


func _on_arc_ended(outcome: String, _record: Dictionary) -> void:
	if Body.asleep():
		sleep_ended("arc_end")
	_summary["outcome"] = outcome
	event("arc_end", {"outcome": outcome, "deaths": Head.deaths.size()})
	_write_summary()


func _on_fact(id: String) -> void:
	reward("fact")
	event("fact", {"id": id})


func _on_chain(_text: String) -> void:
	reward("chain")


func _on_relief(kind: String, amount: int) -> void:
	reward("relief")
	_count("relief_total", amount)
	_count_in("relief_by_kind", kind, amount)
	event("relief", {"what": kind, "amount": amount})


func _on_action(id: String, _label: String) -> void:
	_count_in("actions", id)
	event("action", {"id": id})


func _on_node(dialogue: String, node: String) -> void:
	_node_ms = Time.get_ticks_msec()
	_node_familiar = Dialogues.fresh_keys.is_empty()
	if node == Dialogues.HOW:
		_count("how_opened")
		event("how_open", {"dialogue": dialogue, "has_prev": Dialogues.repeat_option() != ""})


func _on_dialogue_closed() -> void:
	event("dialogue_closed")


func _on_said(dialogue: String, option: String) -> void:
	var react: int = Time.get_ticks_msec() - _node_ms
	var quick: bool = _node_familiar and react < QUICK_SAY_MS
	_count("says")
	if _node_familiar:
		_count("familiar_says")
	if quick:
		_count("quick_familiar_says")
	event("say", {"dialogue": dialogue, "option": option, "react_s": snappedf(float(react) / 1000.0, 0.1),
			"familiar": _node_familiar})


## «Откуда знаешь?»: ответ и повторён ли прошлый (зовёт Dialogues до ответа).
func how_answer(who: String, option: String, prev: String) -> void:
	if prev != "" and option == prev:
		_count("how_repeated")
	event("how_answer", {"who": who, "option": option, "prev": prev, "repeated": prev != "" and option == prev})


func _on_auto_stopped(reason: String) -> void:
	event("auto_stop", {"reason": reason})


func _on_caught(who: String, what: String) -> void:
	_count("caught")
	event("caught", {"who": who, "what": what})


func _on_combat_ended(outcome: String) -> void:
	event("combat_end", {"outcome": outcome})


# --- вызовы из систем (не сигналы) ------------------------------------------------------

func cards_dealt(cause: String, cards: Array) -> void:
	if _quiet() or cards.is_empty():
		return
	var list: Array = []
	for c: Variant in cards:
		var cd: Dictionary = c
		list.append({"skill": cd["skill"], "closed": cd["closed"], "cracked": cd["blot"]})
		_count_in("cards_offered", str(cd["skill"]))
	_cards_seen_ms = Time.get_ticks_msec() if screen == "cards" else -1
	event("cards", {"cause": cause, "cards": list})


func card_taken(skill: String, blind: bool) -> void:
	if _quiet():
		return
	reward("card")
	_count_in("cards_taken", skill)
	if blind:
		_count("cards_taken_blind")
	var line: Dictionary = {"skill": skill, "blind": blind}
	var think: float = _think_s(_cards_seen_ms)
	if think >= 0.0:
		line["think_s"] = think
		_count("card_think_s", roundi(think))
		_count("card_think_n")
	_cards_seen_ms = -1
	event("card_taken", line)


## Секунды с показа до выбора; -1 — окно не показывалось (без графики, в тестах систем).
func _think_s(seen_ms: int) -> float:
	return -1.0 if seen_ms == NOT_SEEN else snappedf(float(Time.get_ticks_msec() - seen_ms) / 1000.0, 0.1)


func combat_new(_plan: String) -> void:
	if _quiet():
		return
	reward("combat")


func phrase(id: String) -> void:
	if _quiet():
		return
	reward("phrase")
	event("phrase", {"id": id})


## Жестокий ответ в разговоре (Dialogues._cruel): кому, какой, подменил ли мягкий («на грани»).
func cruel(who: String, option: String, edge: bool) -> void:
	if _quiet():
		return
	_count("cruel_says")
	event("cruel", {"who": who, "option": option, "edge": edge})


func promise(who: String, kind: String) -> void:
	if _quiet():
		return
	_count_in("wine", kind)
	event("wine_" + kind, {"who": who})


## Обыск без поимки (#297): повод (zone, knows, notice) — пошёл; shown, paid, refused, gave_up — чем кончилось.
func search(who: String, kind: String) -> void:
	if _quiet():
		return
	_count_in("search", kind)
	event("search_" + kind, {"who": who})


func errand_mode(kind: String) -> void:
	if _quiet():
		return
	_count(kind)
	event(kind)


func replay(what: String, data: Dictionary = {}) -> void:
	if _quiet():
		return
	if what == "start":
		_count("replays")
	event("replay_" + what, data)


func replay_denied(reason: String) -> void:
	_ux_event("replay_denied", {"reason": reason})


func sneak(on: bool) -> void:
	_ux_event("sneak", {"on": on})


## Ширина — доля шкалы, проходы считаются с единицы. Для дозы результат — количество 0–100.
func minigame(game: String, width: float, result: Variant, pass_number: int, elapsed_ms: int) -> void:
	_ux_event("minigame", {"game": game, "zone_width": width, "result": result,
			"pass": pass_number, "elapsed_ms": elapsed_ms})


## Стелс для подгонки чисел (#436): где и как заметили — свет, походка, расстояние, доступ,
## край глаза, насторожен ли; при поимке и погоне — сколько прошло от «?» (react_s, react_steps).
## Счётчики итога: stealth_glances, stealth_escapes (ушёл после «?»), stealth_caught, stealth_chases.
var _glances: Dictionary = {}


func notice(who: String, phase: String, what: String = "") -> void:
	var data: Dictionary = {"who": who, "phase": phase, "what": what}
	if not _quiet() and WorldState.npcs.has(who):
		data.merge(_stealth_context(who))
		var mark: Array = _glances.get(who, [])
		match phase:
			"glance":
				_glances[who] = [Time.get_ticks_msec(), WorldState.step]
				_count("stealth_glances")
			"reset":
				if not mark.is_empty():
					_count("stealth_escapes")
				_glances.erase(who)
			"caught", "chase":
				_count("stealth_caught" if phase == "caught" else "stealth_chases")
				if not mark.is_empty():
					data["react_s"] = snappedf(float(Time.get_ticks_msec() - int(mark[0])) / 1000.0, 0.1)
					data["react_steps"] = WorldState.step - int(mark[1])
				if phase == "caught":
					_glances.erase(who)
	_ux_event("notice", data)


func _stealth_context(who: String) -> Dictionary:
	var noah: Vector2i = WorldState.noah_cell()
	var me: Vector2i = WorldState.person_cell(who)
	var gait: String = "still" if WorldState.path.is_empty() else ("sneak" if WorldState.sneak else WorldState.gait)
	return {"cell": [noah.x, noah.y], "light": Senses.light_at(noah), "gait": gait,
			"dist": Grid.metres(me, noah), "access": Perception.access_at(noah),
			"alert": int(WorldState.npc_state(who, "alert")) > 0,
			"edge": not Perception.in_center(me, WorldState.person_dir(who), noah)}


## Вход через границу зоны, которая сейчас определяет доступ. Вызывается до проверки поимок.
func border(from: Vector2i) -> void:
	if _quiet():
		return
	var access: Dictionary = Perception.noah_access()
	var zone: String = str(access["zone"])
	if zone != "" and not Rules.in_zone(from, zone):
		_ux_event("border", access)


## Ной убил или ранил человека лагеря, и нашли ли тело (#506).
func crime(victim: String, killed: bool, witnesses: Array) -> void:
	_ux_event("crime", {"victim": victim, "killed": killed, "witnesses": witnesses.duplicate()})


func blocked(action: String, reason: String) -> void:
	_ux_event("blocked", {"action": action, "reason": reason})


## У сна на земле нет шага начала в сохранении. Храним его только для лога текущей жизни.
func collapse_started(step: int) -> void:
	if not _quiet():
		_collapse_at = step


func sleep_ended(reason: String) -> void:
	if _quiet():
		return
	var mode: String = WorldState.noah_sleep
	var slept_from: int = WorldState.noah_sleep_from if mode == "bed" else _collapse_at
	# При загрузке посреди сна на земле полная длительность неизвестна.
	var hours: Variant = null
	if slept_from >= 0:
		hours = float(WorldState.step - slept_from) / Clock.STEPS_PER_HOUR
	event("sleep", {"mode": mode, "hours": hours, "reason": reason})
	_collapse_at = -1


func action_started(step: int) -> void:
	if not _quiet():
		_action_started_at = step


func interrupt(step: int) -> void:
	if _quiet() or WorldState.busy_action == "":
		return
	# В старом сохранении могло остаться начатое дело. Шаг его начала в сохранении отсутствует.
	var progress: Variant = null
	var duration: int = WorldState.busy_until - _action_started_at
	if _action_started_at >= 0 and duration > 0:
		progress = clampf(float(step - _action_started_at) / float(duration), 0.0, 1.0)
	_ux_event("interrupt", {"action": WorldState.busy_action, "progress": progress})
	_action_started_at = -1


var _over_shown: int = 0


## На месте больше пяти кнопок (ошибка наполнения: лишние не видны). Пишется, когда число
## сменилось, а не каждый кадр.
func buttons_over(n: int) -> void:
	if n == _over_shown:
		return
	_over_shown = n
	_ux_event("buttons_over", {"count": n})


func _add_screen_time(now: int) -> void:
	_screen_ms[screen] = int(_screen_ms.get(screen, 0)) + now - _screen_since_ms
	_screen_since_ms = now


func _log_screen_time(reason: String, now: int) -> void:
	if _quiet():
		return
	_add_screen_time(now)
	var seconds: Dictionary = {}
	for screen_name: String in _screen_ms:
		seconds[screen_name] = float(_screen_ms[screen_name]) / 1000.0
	_ux_event("screen_time", {"seconds": seconds, "reason": reason}, _screen_life)
	_screen_ms.clear()
	_screen_life = Head.total_lives


func journal(page: String) -> void:
	if _quiet():
		return
	_count("journal_opens")
	event("journal", {"page": page})


# --- кадр: бездействие, скорость, первое новое; выход -------------------------------------

func _input(e: InputEvent) -> void:
	if not enabled:
		return
	var pressed: bool = (e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo) \
			or (e is InputEventMouseButton and (e as InputEventMouseButton).pressed)
	if not pressed:
		return
	var now: int = Time.get_ticks_msec()
	if _idle_since >= 0:
		var secs: int = (now - _idle_since + IDLE_MS) / 1000
		_count("idle_periods")
		_count("idle_seconds", secs)
		event("idle_end", {"seconds": secs, "screen": screen})
		_idle_since = -1
	_last_input_ms = now
	# Первое нажатие после смерти: сколько прошло и где игрок (death — ещё идёт показ или флешбек,
	# ввод не принимается).
	if _death_ms >= 0:
		var after: float = snappedf(float(now - _death_ms) / 1000.0, 0.1)
		_count("death_first_input_ms", now - _death_ms)
		_count("death_first_inputs")
		event("death_first_input", {"after_s": after, "screen": screen})
		_death_ms = -1


func _process(_delta: float) -> void:
	if not enabled:
		return
	var now: int = Time.get_ticks_msec()
	if _idle_since < 0 and now - _last_input_ms > IDLE_MS:
		_idle_since = now
		event("idle_start", {"screen": screen})
	if Clock.speed != _speed:
		event("speed", {"from": _speed, "to": Clock.speed, "auto": WorldState.auto_errand, "replay": Replay.active})
		_speed = Clock.speed
	if _first_new_ms < 0 and Head.saw_new_this_life():
		_first_new_ms = now
		event("first_new", {"after_s": snappedf(float(now - _life_ms) / 1000.0, 0.1)})


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and enabled:
		exit()
	elif what == NOTIFICATION_PREDELETE and Trace.sink.is_valid() and Trace.sink.get_object() == self:
		Trace.sink = Callable()  # статическая ссылка не переживает лог: иначе падение при выходе


## Выход из игры: что было за минуту до него и на какой смерти.
func exit() -> void:
	if not enabled:
		return
	var now: int = Time.get_ticks_msec()
	_log_screen_time("exit", now)
	var last: Array = []
	for r: Dictionary in _recent:
		if now - int(r["ms"]) <= LAST_MINUTE_MS:
			last.append({"ago_s": snappedf(float(now - int(r["ms"])) / 1000.0, 0.1), "kind": r["kind"]})
	var since_death: float = snappedf(float(now - _life_ms) / 1000.0, 0.1)
	event("exit", {"screen": screen, "deaths": Head.deaths.size(), "deaths_this_session": _deaths_this_session,
			"since_return_s": since_death, "stress": Head.stress, "stage": str(Growth.stage()["id"]),
			"last_minute": last})
	var exits: Array = _summary.get("exits", [])
	exits.append({"deaths": Head.deaths.size(), "screen": screen, "since_return_s": since_death,
			"stage": str(Growth.stage()["id"])})
	_summary["exits"] = exits
	_write_summary()
	_summary["real_ms_before"] = int(_summary.get("real_ms_before", 0)) + now - _t0
	_t0 = now
	SaveFile.write(_summary_path(), _summary)
	stop()
