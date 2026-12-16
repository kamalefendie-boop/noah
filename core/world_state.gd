extends Node
## Мир текущей жизни. Всё, что откатывается при смерти, лежит здесь и только здесь.
## snapshot() / restore() — снимок и восстановление по явной схеме типов
## (после JSON все числа становятся float, а ключи — строками).

const SCHEMA_VERSION: int = 1
## 8 направлений взгляда: 0 = +x, дальше по часовой (в координатах клеток, y вниз).
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1),
		Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
const MAX_POCKETS: int = 3

## Номер шага мира, который будет сделан следующим. Единственное место, где он хранится.
var step: int = 0
## Клетка, на которой Ной стоит (или с которой уходит).
var noah_x: int = 0
var noah_y: int = 0
## Оставшийся путь; path[0] — клетка, на которую Ной сейчас переходит.
var path: Array[Vector2i] = []
## «walk» или «run» — задаётся последней командой хода.
var gait: String = "walk"
var sneak: bool = false
## Шаг, на котором начался текущий переход, и шаг, на котором Ной встанет на path[0].
var move_started_step: int = 0
var next_cell_step: int = 0
## Куда смотрит Ной (номер из DIRS). Взгляд следует за курсором (команда look), в бою — нет.
var noah_dir: int = 2
## Куда Ной шёл последним шагом: с этим взглядом он входит в бой (раздел 15, «Вход в бой»).
var noah_heading: int = 2
## Режимы: спрятался (hide), следит за человеком (follow). Подслушивания режимом нет: стоит тихо —
## слышит дальше (Perception.listening).
var hidden: bool = false
var follow: String = ""
## Действие, которое Ной сейчас делает, и шаг, когда оно кончится.
var busy_action: String = ""
var busy_until: int = 0
## Доза идущего действия (полоса: 0–100; -1 — у действия дозы нет).
var busy_arg: int = -1
## Что Ной подсыпал в общий котёл или бочку: предмет -> {вещь: доза}; и в миски раздачи
## («Кухня» 3): человек -> {вещь: доза}. Действует, когда из котла едят или миски розданы.
var vessel_doses: Dictionary = {}
var bowls: Dictionary = {}
## Вещи Ноя: руки (одна крупная), карманы (до трёх мелких), ножи на перевязи.
var items: Dictionary = {"hands": "", "pockets": [], "knives": 0}
## Вещи на земле: [[x, y, вещь], …]; тайники: зона -> [вещи].
var ground: Array = []
var stashes: Dictionary = {}
## Шумы, на которые люди ещё не отозвались: [[x, y, радиус, отвлекающий], …]. Отзываются в
## Perception.on_step; шум, сделанный позже в шаге (поимка, бой), ждёт следующего (аудит 11.12, Д2).
var noises: Array = []
## Состояния предметов окружения: код -> состояние.
var objects: Dictionary = {}
## Текущее поручение: {id, status (active/done/abandoned), away, stay}.
var errand: Dictionary = {}
## Поручение на автомате (раздел 10): Ной сам идёт и делает, показ на x5; встаёт при любом
## событии рядом или любой команде игрока.
var auto_errand: bool = false
## «Подождать до…»: шаг, на котором ожидание кончается (-1 — Ной не ждёт).
var wait_until: int = -1
## «Бездельника гоняют»: с какого шага Ной ждёт на виду у того, кто гоняет бездельников (-1 — нет).
var idler_since: int = -1
## Кто что видел в этой жизни: [[шаг, кто, что], …].
var observations: Array = []
## Реактивные события, которые уже сработали в этой жизни.
var fired_once: Array = []
## Повторяемые реактивные события (once_per_loop: false), условие которых сейчас верно.
var when_active: Array = []
var noah_wounds: int = 0
## Яд (концепт, «Гоблины»): шаг, на котором Ной умрёт от отравленной раны (0 — яда нет),
## и причина смерти. Рана сама не проходит, лечат Хильда или «Травы и раны».
var noah_poison: int = 0
var poison_half_step: int = 0  # только для мысли о середине срока
var poison_cause: String = ""
var poison_by: String = ""  # кто отравил — исполнитель смерти от яда (#116); пусто — «неизвестный»
## Ной застыл после возврата (раздел 5, «Подача смерти и возврата»): до этого шага (не включая) он
## не двигается и не действует, команды игрока не принимаются; 0 — не застыл. В снимках точек — 0.
var noah_frozen_until: int = 0
## Тело Ноя (раздел 12, «Сытость и сон»; class Body): шаг последней еды, шаг, с которого
## копится усталость (сон сдвигает его вперёд), шаг, с которого Ной стоит без дела,
## и сон: "" — не спит, «bed» — лёг на подстилку, «collapse» — свалился, где стоял.
var noah_fed_at: int = 0
var noah_woke_at: int = 0
var noah_still_since: int = 0
var noah_sleep: String = ""
## Лёг на подстилку, когда в сон ещё не клонило: сон хуже (Body.sleep_quality).
var noah_sleep_early: bool = false
## Шаг, когда лёг на подстилку, и был ли сыт: от этого зависит, заживут ли раны во сне.
var noah_sleep_from: int = 0
var noah_sleep_fed: bool = false
## Остаток сна в четвертях шага (сон снимает усталость дробно, а шаги целые).
var noah_sleep_acc: int = 0
## Перевязанные раны: [[шаг, когда закроются, полураны], …].
var noah_heals: Array = []
## Идущий бой (пусто — боя нет).
var combat: Dictionary = {}
## Затихший бой (раздел 15, «Бой затихает»): враги никого со стороны Ноя не заметили — бой ждёт в
## мире, пока кто-то из них не увидит Ноя или своих, или пока Ной не нападёт первым. Пусто — нет.
var quiet_combat: Dictionary = {}
## Открытый разговор {id, node, back, fact, option} (пусто — разговора нет).
var dialogue: Dictionary = {}
## Ноя поймал тот, кто берёт вино: {by, what}. Пока не ответил — время стоит (Catches).
var catch_offer: Dictionary = {}
## Ложь Ноя: [[кому, на кого сослался, факт, шаг, минуты рядом (-1 — вскрылась)]].
var lies: Array = []
## Флаги событий.
var flags: Dictionary = {}
## Что Ной узнал в этой петле (включая алиби из снимка точки возврата).
var learned: Array[String] = []
## Код услышанной в этой жизни реплики -> слышал целиком (false — пока только обрывок).
var heard_lines: Dictionary = {}
## Отклик: изменения этой жизни и шаги ответов с ограничением частоты.
var changes: Array[Dictionary] = []
var response_steps: Dictionary = {}
## Отложенные ответы Отклика (after, #123): [{at, response, type, participants, speaker}] по порядку постановки.
var responses_later: Array[Dictionary] = []
## Шаг смерти людей этой жизни и кто убил (#141, Rescues): код -> {step, by}.
var dead_at: Dictionary = {}
## Отношения (#125, Relations): кто -> {к кому (noah или человек) -> {trust, fear}}, только изменённые.
var rel: Dictionary = {}
## Что человек видел за Ноем в этой жизни (#125): кто -> [поступок].
var knows_noah: Dictionary = {}
## Молва (#125): сколько минут пара «a|b» пробыла вместе, пока одному есть что рассказать.
var talk: Dictionary = {}
## Доносы этой жизни (#125, шаг 3): кто -> поступок, за которым идёт, или «done».
var reports: Dictionary = {}
## Носители ролей, изменённые в этой жизни (#126): роль -> код ("" — пуста).
var role_holders: Dictionary = {}
## Смута (#126, шаг 2): роль -> шаг, когда кончится.
var unrest: Dictionary = {}
## Нити замыслов (#127): кто -> {stage, branch}.
var plans: Dictionary = {}
var witchcraft: int = 0
## Драматург (#128): план цикла — {cycle, notice, plan [[шаг, кусок]], held [куски], done [куски]}; пусто — не начинал.
var drama: Dictionary = {}
## Люди: код -> {x, y, path, gait, move_started_step, next_cell_step, entry, activity, dir,
## states {drunk, mood, awake, alert, debt, bribed, hurt}, catches, cooldown, alert_until, goto, wounds, out,
## notice, seen, chase, chase_what, heard_at, heard_last, noise_until, eyed}.
## out: "" — в строю, «dead» — убит, «fled» — сбежал.
var npcs: Dictionary = {}
## Счётчики мира (camp_suspicion и т. п.; witchcraft — отдельным полем выше).
var counters: Dictionary = {}
## Отложенные события: [[шаг, код события, звено-причина], …] в порядке постановки.
var event_queue: Array = []
## Цепочки (раздел 11): кто последним менял состояние — ключ («flag:x», «state:кто.что», «count:x»,
## «object:x», «item:x», «out:кто») -> [звено, шаг]; связи звеньев этой жизни — звено -> [предыдущее, видел ли Ной].
var chain_cause: Dictionary = {}
var chain_prev: Dictionary = {}
## Убийства и нападения Ноя на людей лагеря (раздел 9, «Убийство в лагере»):
## [{who, x, y, step, killed, witnesses, found, report_at}]; report_at -1 — уже доложили.
var murders: Array = []
## Исход арки, если она закончилась; пока пусто — арка идёт.
var arc_outcome: String = ""


func reset() -> void:
	restore({})


func noah_cell() -> Vector2i:
	return Vector2i(noah_x, noah_y)


func snapshot() -> Dictionary:
	var path_out: Array = []
	for c: Vector2i in path:
		path_out.append([c.x, c.y])
	var learned_out: Array = []
	for f: String in learned:
		learned_out.append(f)
	var out: Dictionary = {
		"v": SCHEMA_VERSION,
		"step": step,
		"noah": [noah_x, noah_y],
		"path": path_out,
		"gait": gait,
		"sneak": sneak,
		"move_started_step": move_started_step,
		"next_cell_step": next_cell_step,
		"noah_dir": noah_dir,
		"noah_heading": noah_heading,
		"hidden": hidden,
		"follow": follow,
		"busy_action": busy_action,
		"busy_until": busy_until,
		"busy_arg": busy_arg,
		"vessel_doses": vessel_doses.duplicate(true),
		"bowls": bowls.duplicate(true),
		"items": items.duplicate(true),
		"ground": ground.duplicate(true),
		"noises": noises.duplicate(true),
		"stashes": stashes.duplicate(true),
		"objects": objects.duplicate(true),
		"errand": errand.duplicate(true),
		"auto_errand": auto_errand,
		"wait_until": wait_until,
		"idler_since": idler_since,
		"observations": observations.duplicate(true),
		"fired_once": fired_once.duplicate(true),
		"when_active": when_active.duplicate(true),
		"noah_wounds": noah_wounds,
		"noah_poison": noah_poison,
		"poison_cause": poison_cause,
		"noah_frozen_until": noah_frozen_until,
		"noah_fed_at": noah_fed_at,
		"noah_woke_at": noah_woke_at,
		"noah_still_since": noah_still_since,
		"noah_sleep": noah_sleep,
		"noah_sleep_early": noah_sleep_early,
		"noah_sleep_from": noah_sleep_from,
		"noah_sleep_fed": noah_sleep_fed,
		"noah_sleep_acc": noah_sleep_acc,
		"noah_heals": noah_heals.duplicate(true),
		"combat": combat.duplicate(true),
		"dialogue": dialogue.duplicate(true),
		"catch_offer": catch_offer.duplicate(true),
		"lies": lies.duplicate(true),
		"flags": flags.duplicate(true),
		"learned": learned_out,
		"witchcraft": witchcraft,
		"npcs": npcs.duplicate(true),
		"counters": counters.duplicate(true),
		"event_queue": event_queue.duplicate(true),
		"chain_cause": chain_cause.duplicate(true),
		"chain_prev": chain_prev.duplicate(true),
		"murders": murders.duplicate(true),
		"arc_outcome": arc_outcome,
		"world_seed": Rng.world_seed,
	}
	if not changes.is_empty():
		out["changes"] = changes.duplicate(true)
	if not response_steps.is_empty():
		out["response_steps"] = response_steps.duplicate()
	if not drama.is_empty():
		out["drama"] = drama.duplicate(true)
	if not responses_later.is_empty():
		out["responses_later"] = responses_later.duplicate(true)
	if not heard_lines.is_empty():
		out["heard_lines"] = heard_lines.duplicate()
	if poison_half_step > 0:
		out["poison_half_step"] = poison_half_step
	if poison_by != "":
		out["poison_by"] = poison_by
	if not quiet_combat.is_empty():
		out["quiet_combat"] = quiet_combat.duplicate(true)  # только когда есть: снимки не меняются
	if not dead_at.is_empty():
		out["dead_at"] = dead_at.duplicate(true)
	if not rel.is_empty():
		out["rel"] = rel.duplicate(true)
	if not knows_noah.is_empty():
		out["knows_noah"] = knows_noah.duplicate(true)
	if not talk.is_empty():
		out["talk"] = talk.duplicate()
	if not reports.is_empty():
		out["reports"] = reports.duplicate()
	if not role_holders.is_empty():
		out["role_holders"] = role_holders.duplicate()
	if not unrest.is_empty():
		out["unrest"] = unrest.duplicate()
	if not plans.is_empty():
		out["plans"] = plans.duplicate(true)
	return out


## Восстановить мир из снимка. Недостающие поля получают значения по умолчанию
## (из start.json и objects.json).
func restore(s: Dictionary) -> void:
	var start: Dictionary = ArcData.start()
	step = int(s.get("step", 0))
	var noah: Array = s.get("noah", start.get("noah", [0, 0]))
	noah_x = int(noah[0])
	noah_y = int(noah[1])
	path.clear()
	for c: Variant in s.get("path", []):
		var cell: Array = c
		path.append(Vector2i(int(cell[0]), int(cell[1])))
	gait = str(s.get("gait", "walk"))
	sneak = bool(s.get("sneak", false))
	move_started_step = int(s.get("move_started_step", step))
	next_cell_step = int(s.get("next_cell_step", step))
	noah_dir = int(s.get("noah_dir", 2))
	noah_heading = int(s.get("noah_heading", noah_dir))
	hidden = bool(s.get("hidden", false))
	follow = str(s.get("follow", ""))
	busy_action = str(s.get("busy_action", ""))
	busy_until = int(s.get("busy_until", 0))
	busy_arg = int(s.get("busy_arg", -1))
	vessel_doses = _dose_table(s.get("vessel_doses", {}))
	bowls = _dose_table(s.get("bowls", {}))
	var src_items: Dictionary = s.get("items", start.get("items", {}))
	var pockets: Array = []
	for it: Variant in src_items.get("pockets", []):
		pockets.append(str(it))
	items = {"hands": str(src_items.get("hands", "")), "pockets": pockets, "knives": int(src_items.get("knives", 0))}
	ground = []
	for g: Variant in s.get("ground", []):
		var e: Array = g
		ground.append([int(e[0]), int(e[1]), str(e[2])])
	noises = []
	for nz: Variant in s.get("noises", []):
		var e: Array = nz
		noises.append([int(e[0]), int(e[1]), int(e[2]), bool(e[3])])
	stashes = {}
	var src_stash: Dictionary = s.get("stashes", {})
	for z: Variant in src_stash:
		var list: Array = []
		for it: Variant in src_stash[z]:
			list.append(str(it))
		stashes[str(z)] = list
	objects = {}
	var src_obj: Dictionary = s.get("objects", {})
	for o: Variant in ArcData.objects():
		var od: Dictionary = o
		objects[str(od["id"])] = str(src_obj.get(od["id"], od.get("state", "")))
	auto_errand = bool(s.get("auto_errand", false))
	wait_until = int(s.get("wait_until", -1))
	idler_since = int(s.get("idler_since", -1))
	var src_errand: Dictionary = s.get("errand", {})
	errand = {}
	if not src_errand.is_empty():
		errand = {"id": str(src_errand.get("id", "")), "status": str(src_errand.get("status", "")),
				"away": int(src_errand.get("away", 0)), "stay": int(src_errand.get("stay", 0))}
	observations = []
	for o: Variant in s.get("observations", []):
		var e: Array = o
		observations.append([int(e[0]), str(e[1]), str(e[2])])
	fired_once = []
	for f: Variant in s.get("fired_once", []):
		fired_once.append(str(f))
	when_active = []
	for f: Variant in s.get("when_active", []):
		when_active.append(str(f))
	noah_wounds = int(s.get("noah_wounds", 0))
	noah_poison = int(s.get("noah_poison", 0))
	poison_half_step = int(s.get("poison_half_step", 0)) if noah_poison > 0 else 0
	noah_frozen_until = int(s.get("noah_frozen_until", 0))
	poison_cause = str(s.get("poison_cause", ""))
	poison_by = str(s.get("poison_by", "")) if noah_poison > 0 else ""
	# Без снимка — из start.json: когда Ной в последний раз ел и проснулся (по умолчанию — в начале арки).
	var start_step: int = Clock.try_parse_time(str(start.get("time", "")))
	var ate: int = Clock.try_parse_time(str(start.get("noah_ate", "")))
	var woke: int = Clock.try_parse_time(str(start.get("noah_woke", "")))
	noah_fed_at = int(s.get("noah_fed_at", ate if ate >= 0 else maxi(0, start_step)))
	noah_woke_at = int(s.get("noah_woke_at", woke if woke >= 0 else maxi(0, start_step)))
	noah_still_since = int(s.get("noah_still_since", step))
	noah_sleep = str(s.get("noah_sleep", ""))
	noah_sleep_early = bool(s.get("noah_sleep_early", false))
	noah_sleep_from = int(s.get("noah_sleep_from", 0))
	noah_sleep_fed = bool(s.get("noah_sleep_fed", false))
	noah_sleep_acc = int(s.get("noah_sleep_acc", 0))
	noah_heals = []
	for h: Variant in s.get("noah_heals", []):
		noah_heals.append([int((h as Array)[0]), int((h as Array)[1])])
	combat = CombatSchema.combat(s.get("combat", {}))
	quiet_combat = CombatSchema.combat(s.get("quiet_combat", {}))
	catch_offer = {}
	var src_offer: Dictionary = s.get("catch_offer", {})
	if src_offer.has("by"):
		catch_offer = {"by": str(src_offer["by"]), "what": str(src_offer.get("what", ""))}
	dialogue = {}
	var src_dlg: Dictionary = s.get("dialogue", {})
	for key: String in ["id", "node", "back", "fact", "option"]:
		if src_dlg.has(key):
			dialogue[key] = str(src_dlg[key])
	lies = []
	for l: Variant in s.get("lies", []):
		var e: Array = l
		lies.append([str(e[0]), str(e[1]), str(e[2]), int(e[3]), int(e[4])])
	flags = {}
	var src_flags: Dictionary = s.get("flags", {})
	for key: Variant in src_flags:
		flags[str(key)] = bool(src_flags[key])
	learned.clear()
	for f: Variant in s.get("learned", []):
		learned.append(str(f))
	changes.clear()
	if s.get("changes") is Array:
		for entry: Variant in s.changes:
			if entry is Dictionary and entry.get("type") in StateSchema.CHANGE_TYPES and entry.get("participants") is Dictionary:
				changes.append({"step": int(entry.get("step", 0)), "type": entry.type,
						"participants": entry.participants.duplicate(true), "response": str(entry.get("response", "")),
						"speaker": str(entry.get("speaker", ""))})
	response_steps = _int_values(s.get("response_steps", {}))
	responses_later.clear()
	if s.get("responses_later") is Array:
		for entry: Variant in s.responses_later:
			if entry is Dictionary and entry.get("participants") is Dictionary:
				var parts: Dictionary = {}
				for key: Variant in entry.participants:
					parts[str(key)] = str(entry.participants[key])
				responses_later.append({"at": int(entry.get("at", 0)), "response": str(entry.get("response", "")),
						"type": str(entry.get("type", "")), "participants": parts, "speaker": str(entry.get("speaker", ""))})
	dead_at = {}
	var src_dead: Dictionary = s.get("dead_at", {})
	for who: Variant in src_dead:
		var dd: Dictionary = src_dead[who]
		dead_at[str(who)] = {"step": int(dd.get("step", 0)), "by": str(dd.get("by", ""))}
	rel = {}
	var src_rel: Dictionary = s.get("rel", {})
	for who: Variant in src_rel:
		var mine: Dictionary = {}
		for other: Variant in src_rel[who]:
			var pair: Dictionary = {}
			for sc: Variant in src_rel[who][other]:
				pair[str(sc)] = int(src_rel[who][other][sc])
			mine[str(other)] = pair
		rel[str(who)] = mine
	knows_noah = {}
	var src_kn: Dictionary = s.get("knows_noah", {})
	for who: Variant in src_kn:
		var acts: Array = []
		for a: Variant in src_kn[who]:
			acts.append(str(a))
		knows_noah[str(who)] = acts
	talk = _int_values(s.get("talk", {}))
	reports = {}
	var src_rep: Dictionary = s.get("reports", {})
	for who: Variant in src_rep:
		reports[str(who)] = str(src_rep[who])
	role_holders = {}
	var src_roles: Dictionary = s.get("role_holders", {})
	for r: Variant in src_roles:
		role_holders[str(r)] = str(src_roles[r])
	unrest = {}
	var src_unrest: Dictionary = s.get("unrest", {})
	for r: Variant in src_unrest:
		unrest[str(r)] = int(src_unrest[r])
	plans = {}
	var src_plans: Dictionary = s.get("plans", {})
	for who: Variant in src_plans:
		var pv: Dictionary = src_plans[who]
		plans[str(who)] = {"stage": str(pv.get("stage", "")), "branch": str(pv.get("branch", "main"))}
	heard_lines = {}
	if s.get("heard_lines") is Dictionary:
		for id: Variant in s["heard_lines"]:
			if id is String and s["heard_lines"][id] is bool:
				heard_lines[id] = s["heard_lines"][id]
	witchcraft = int(s.get("witchcraft", 0))
	drama = {}
	var src_drama: Variant = s.get("drama", {})
	if src_drama is Dictionary and not (src_drama as Dictionary).is_empty():
		var sd: Dictionary = src_drama
		var plan: Array = []
		for p: Variant in sd.get("plan", []):
			plan.append([int((p as Array)[0]), str((p as Array)[1])])
		var held: Array = []
		for h: Variant in sd.get("held", []):
			held.append(str(h))
		var done: Array = []
		for d: Variant in sd.get("done", []):
			done.append(str(d))
		drama = {"cycle": int(sd.get("cycle", -1)), "notice": int(sd.get("notice", 0)), "plan": plan,
				"held": held, "done": done}
	npcs = {}
	var src_npcs: Dictionary = s.get("npcs", {})
	var start_npcs: Dictionary = start.get("npcs", {})
	for code: String in ArcData.npc_codes():
		npcs[code] = _restore_npc(src_npcs.get(code, {}), start_npcs.get(code, {}))
	counters = {}
	var src_counters: Dictionary = s.get("counters", {})
	for key: Variant in src_counters:
		counters[str(key)] = int(src_counters[key])
	event_queue = []
	for q: Variant in s.get("event_queue", []):
		var entry: Array = q
		event_queue.append([int(entry[0]), str(entry[1]), str(entry[2]) if entry.size() > 2 else ""])
	chain_cause = {}
	var src_cc: Dictionary = s.get("chain_cause", {})
	for key: Variant in src_cc:
		var cc: Array = src_cc[key]
		chain_cause[str(key)] = [str(cc[0]), int(cc[1])]
	chain_prev = {}
	var src_cp: Dictionary = s.get("chain_prev", {})
	for key: Variant in src_cp:
		var cp: Array = src_cp[key]
		chain_prev[str(key)] = [str(cp[0]), bool(cp[1])]
	murders = []
	for m: Variant in s.get("murders", []):
		var md: Dictionary = m
		var wit: Array = []
		for w: Variant in md.get("witnesses", []):
			wit.append(str(w))
		murders.append({"who": str(md.get("who", "")), "x": int(md.get("x", 0)), "y": int(md.get("y", 0)),
				"step": int(md.get("step", 0)), "killed": bool(md.get("killed", true)), "witnesses": wit,
				"found": bool(md.get("found", false)), "report_at": int(md.get("report_at", 0))})
	arc_outcome = str(s.get("arc_outcome", ""))
	Rng.world_seed = str(s.get("world_seed", start.get("world_seed", "0")))


func _restore_npc(src: Dictionary, start: Dictionary) -> Dictionary:
	var cell: Array = src.get("cell", start.get("cell", [0, 0]))
	if src.has("x"):
		cell = [src["x"], src["y"]]
	var path_out: Array = []
	for c: Variant in src.get("path", []):
		var p: Array = c
		path_out.append([int(p[0]), int(p[1])])
	var states: Dictionary = StateSchema.default_states()
	var src_states: Dictionary = src.get("states", start.get("states", {}))
	for key: String in StateSchema.NPC_STATES:
		if src_states.has(key):
			var schema: Dictionary = StateSchema.NPC_STATES[key]
			if schema.has("values"):
				states[key] = str(src_states[key])
			else:
				states[key] = int(src_states[key])
	var goto: Array = []
	for v: Variant in src.get("goto", []):
		goto.append(int(v))
	return {
		"x": int(cell[0]),
		"y": int(cell[1]),
		"path": path_out,
		"gait": str(src.get("gait", "walk")),
		"move_started_step": int(src.get("move_started_step", step)),
		"next_cell_step": int(src.get("next_cell_step", step)),
		"entry": int(src.get("entry", -1)),
		"activity": str(src.get("activity", "idle")),
		"dir": int(src.get("dir", 2)),
		"states": states,
		"catches": int(src.get("catches", 0)),
		"cooldown": int(src.get("cooldown", 0)),
		"alert_until": int(src.get("alert_until", 0)),
		"goto": goto,
		"wounds": int(src.get("wounds", 0)),
		"out": str(src.get("out", "")),
		"sign": str(src.get("sign", "")),
		"sign_until": int(src.get("sign_until", 0)),
		# Скрытность (senses.json): внимание к Ною, где видел последним, погоня («Не разглядели»),
		# когда слышал (дважды за минуту — идёт проверить).
		"notice": int(src.get("notice", 0)),
		"seen": _ints(src.get("seen", [])),
		"chase": int(src.get("chase", 0)),
		"chase_what": str(src.get("chase_what", "")),
		"heard_at": int(src.get("heard_at", 0)),
		"heard_last": int(src.get("heard_last", 0)),
		# На шум ходят раз в час (аудит 11.12, М7б): до какого шага второй раз не пойдёт — оглядится.
		"noise_until": int(src.get("noise_until", 0)),
		# Ной в подозрительной зоне на виду у него (М7а): [шаг, с которого видит, зона] или [].
		"eyed": _eyed(src.get("eyed", [])),
		# Обещанное вино (ревью наград R5): шаг, когда выходит срок; -1 — срок вышел, идёт взыскивать.
		"debt_until": int(src.get("debt_until", 0)),
		# Сколько чего выпил и съел подсыпанного (переносимость: npcs.json → tolerance): вещь -> доза;
		# свалился от сонной травы — до какого шага спит (0 — нет).
		"doses": _int_values(src.get("doses", {})),
		"knocked_until": int(src.get("knocked_until", 0)),
	}


static func _eyed(v: Variant) -> Array:
	var e: Array = v
	return [int(e[0]), str(e[1])] if e.size() == 2 else []


## {ключ: число} после JSON (числа — float).
static func _int_values(v: Variant) -> Dictionary:
	var out: Dictionary = {}
	if v is Dictionary:
		for k: Variant in v:
			out[str(k)] = int((v as Dictionary)[k])
	return out


## {ключ: {вещь: доза}} после JSON.
static func _dose_table(v: Variant) -> Dictionary:
	var out: Dictionary = {}
	if v is Dictionary:
		for k: Variant in v:
			out[str(k)] = _int_values((v as Dictionary)[k])
	return out


static func _ints(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for x: Variant in v:
			out.append(int(x))
	return out


# --- люди и счётчики ------------------------------------------------------

func person_cell(who: String) -> Vector2i:
	if who == "noah":
		return noah_cell()
	var n: Dictionary = npcs[who]
	return Vector2i(int(n["x"]), int(n["y"]))


func person_dir(who: String) -> int:
	if who == "noah":
		return noah_dir
	return int(npcs[who]["dir"])


func npc_state(who: String, key: String) -> Variant:
	return (npcs[who]["states"] as Dictionary)[key]


func set_npc_state(who: String, key: String, value: Variant) -> void:
	(npcs[who]["states"] as Dictionary)[key] = value


func counter(counter_name: String) -> int:
	if counter_name == "witchcraft":
		return witchcraft
	return int(counters.get(counter_name, 0))


## Отравленная рана: срок — через hours игровых часов; второй яд срок не сдвигает.
func poison(hours: int, cause: String = "poison", by: String = "") -> void:
	var at: int = step + hours * Clock.STEPS_PER_HOUR
	if noah_poison == 0 or at < noah_poison:
		poison_half_step = step + (at - step) / 2
		noah_poison = at
	poison_cause = cause
	poison_by = by


func cure_poison() -> void:
	noah_poison = 0
	poison_half_step = 0
	poison_cause = ""
	poison_by = ""


## Ной застыл после возврата (шаг мира step < noah_frozen_until).
func noah_frozen() -> bool:
	return step < noah_frozen_until


func set_counter(counter_name: String, value: int) -> void:
	if counter_name == "witchcraft":
		witchcraft = value
	else:
		counters[counter_name] = value


# --- вещи Ноя -------------------------------------------------------------

## Есть ли у Ноя вещь. Ножи лежат не в руках и карманах, а на перевязи — числом (аудит 11.12, К7).
func has_item(id: String) -> bool:
	if str(ArcData.items().get(id, {}).get("slot", "pocket")) == "knives":
		return int(items["knives"]) > 0
	return items["hands"] == id or (items["pockets"] as Array).has(id)


## Дать Ною вещь: крупная — в руки, мелкая — в карман. Некуда — падает под ноги.
func give_item(id: String) -> void:
	var slot: String = str(ArcData.items().get(id, {}).get("slot", "pocket"))
	if slot == "knives":
		items["knives"] = int(items["knives"]) + 1  # нож с земли — обратно на перевязь
		return
	if slot == "hands":
		if str(items["hands"]) == "":
			items["hands"] = id
			return
	elif (items["pockets"] as Array).size() < MAX_POCKETS:
		(items["pockets"] as Array).append(id)
		return
	ground.append([noah_x, noah_y, id])


func take_item(id: String) -> void:
	if str(ArcData.items().get(id, {}).get("slot", "pocket")) == "knives":
		items["knives"] = maxi(0, int(items["knives"]) - 1)
		return
	if items["hands"] == id:
		items["hands"] = ""
		return
	(items["pockets"] as Array).erase(id)


func fingerprint() -> String:
	var state: Dictionary = snapshot()
	state.erase("poison_half_step")  # показ мысли не влияет на мир и старые повторы
	return JSON.stringify(state, "", true).sha256_text()
