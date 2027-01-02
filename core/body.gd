class_name Body
extends RefCounted
## Сытость и сон Ноя (раздел 12, «Сытость и сон Ноя»). Это состояния, а не шкалы: сыт или
## голоден; бодр, сонный или валится с ног. Тело — часть мира: всё лежит в WorldState
## (noah_fed_at, noah_woke_at, noah_still_since, noah_sleep) и откатывается вместе с ним.
## Голод — через body.hunger_hours на любой стадии; сонливость — от стадии стресса (stress.json →
## stages[]: sleepy_hours, collapse_hours); остальное — stress.json → body.
## Зависит только от Head (стадия) и мира, поэтому детерминизм не страдает.

const AWAKE: int = 0
const SLEEPY: int = 1
const COLLAPSING: int = 2


static func _data() -> Dictionary:
	return ArcData.stress_data().get("body", {})


static func _hours(key: String, fallback: int) -> int:
	return int(Growth.stage().get(key, fallback)) * Clock.STEPS_PER_HOUR


## Голоден: с последней еды прошло body.hunger_hours — одно число на всех стадиях. Голодный не бежит.
static func hungry() -> bool:
	return WorldState.step - WorldState.noah_fed_at >= hunger_steps()


static func hunger_steps() -> int:
	return int(_data().get("hunger_hours", 14)) * Clock.STEPS_PER_HOUR


## 0 — бодр, 1 — сонный (конус короче), 2 — валится с ног (заснёт, если долго стоит или прячется).
static func tiredness() -> int:
	var awake: int = WorldState.step - WorldState.noah_woke_at
	if awake >= _hours("collapse_hours", 22):
		return COLLAPSING
	if awake >= _hours("sleepy_hours", 16):
		return SLEEPY
	return AWAKE


static func asleep() -> bool:
	return WorldState.noah_sleep != ""


## На сколько клеток короче взгляд Ноя: сонному — body.sleepy_view, спящему не видно ничего.
static func view_minus() -> int:
	if asleep():
		return 1000
	return int(_data().get("sleepy_view", 2)) if tiredness() >= SLEEPY else 0


## Последствие eat: Ной поел.
static func eat() -> void:
	WorldState.noah_fed_at = WorldState.step


## Последствие sleep: Ной лёг спать (на подстилке). Встаёт сам, когда выспится, или когда
## игрок велит идти; будит громкий шум рядом, поимка, бой, разговор, на рассвете — побудка (wake).
## Лечь можно и заранее, когда в сон ещё не клонит, но заснуть труднее, и сон хуже (решено
## автором 10 декабря 2026). Сытым лёг или нет — запоминается: от этого зависит, заживут ли раны.
static func lie_down() -> void:
	WorldState.noah_sleep = "bed"
	WorldState.noah_sleep_early = tiredness() == AWAKE
	WorldState.noah_sleep_from = WorldState.step
	WorldState.noah_sleep_fed = not hungry()
	WorldState.noah_sleep_acc = 0
	WorldState.path.clear()
	WorldState.follow = ""


## Проснулся. Проспал на подстилке без перерыва body.heal_sleep_hours (сытым —
## body.heal_sleep_hours_fed) — все раны зажили (решено автором 10 декабря 2026).
static func wake(reason: String = "command") -> void:
	if WorldState.noah_sleep == "":
		return
	var mode: String = WorldState.noah_sleep
	if not WorldState.combat.is_empty():
		reason = "combat"
	Trace.write("sleep_ended", [reason])
	if WorldState.noah_sleep == "bed":
		var need: int = int(_data().get("heal_sleep_hours_fed" if WorldState.noah_sleep_fed else "heal_sleep_hours", 8))
		if WorldState.step - WorldState.noah_sleep_from >= need * Clock.STEPS_PER_HOUR:
			WorldState.noah_wounds = 0
			WorldState.noah_heals.clear()
	# Настоящий сон (на подстилке или свалившись) — пробуждение: снимок и точка возврата (#117).
	# Разбудил бой (или Ной проснулся, когда бой уже идёт) — не пробуждение: иначе точка встала бы
	# посреди боя и каждая смерть возвращала бы в его начало (аудит 17.12; решение автора; #264).
	# Только сон, начатый вечером или ночью (return_points.json → wake_from), и один раз за ночь
	# (решение автора 22.12, #476; раньше — ещё и проснуться утром, #276).
	# Растолкали с приказом (#756) — тоже нет: Ной ещё ляжет, а точка посреди ночи ни к чему.
	if reason != "combat" and reason != "order" and WorldState.step - WorldState.noah_sleep_from >= wake_sleep_steps() \
			and night_sleep(WorldState.noah_sleep_from) and not woke_this_night(WorldState.noah_sleep_from):
		note_wake()
		# Безопасность — опора одиночки (#120): проспал до конца в укрытии (zones.json → hideout),
		# и его никто не нашёл. Раз за арку на укрытие.
		var hideout: String = Perception.zone_flag(WorldState.noah_cell(), "hideout")
		if hideout != "" and (reason == "rested" or reason == "command"):
			Growth.relieve("safety:" + hideout, "safety")
	WorldState.noah_sleep = ""
	WorldState.noah_sleep_early = false
	WorldState.noah_still_since = WorldState.step
	if not RunState.building and not RunState.simulating:
		Head.noah_woke.emit(mode, reason)


## Ночной сон: заснул вечером или ночью (части дня — в данных), когда бы ни проснулся.
static func night_sleep(from_step: int) -> bool:
	return ArcData.return_list("wake_from").has(Clock.day_part(from_step))


## Пробуждение этой ночи уже есть: ночь, разбитая на два сна, точку дважды не двигает. Ночь — все
## части wake_from подряд до часа, когда Ной заснул. Точка ноль (конец пролога) — не сон.
static func woke_this_night(from_step: int) -> bool:
	var start: int = from_step
	while start > 0 and from_step - start < Clock.STEPS_PER_DAY and night_sleep(start - 1):
		start -= 1 + posmod(start - 1, Clock.STEPS_PER_HOUR)
	for w: Dictionary in Head.wakes:
		if str(w["id"]) != Head.zero_point and int(w["step"]) > start:
			return true
	return false


## Сколько часов сна — настоящее пробуждение (return_points.json → wake_sleep_hours, общее
## значение — data/return_points.json; #117).
static func wake_sleep_steps() -> int:
	return ArcData.return_setting("wake_sleep_hours") * Clock.STEPS_PER_HOUR


## Пробуждение: снимок мира и головы — в конце шага, если Ной в нём не умер (LoopManager.record_wake).
static func note_wake() -> void:
	if RunState.building or RunState.simulating or Head.current_point == "":
		return
	RunState.wake_pending = true


## Сколько полуран ещё не перевязано (для условия wounded и кнопок лечения).
static func untreated() -> int:
	var pending: int = 0
	for h: Variant in WorldState.noah_heals:
		pending += int((h as Array)[1])
	return maxi(0, WorldState.noah_wounds - pending)


## Шаг мира (после движения Ноя). Перевязанные раны закрываются в свой срок. Сон снимает
## усталость в sleep_quality()/4 раза быстрее, чем она копится: выспался на подстилке — встаёт;
## свалился где стоял — спит, пока не перестанет валиться с ног и клевать носом. Кто валится
## с ног и долго стоит или прячется (body.collapse_idle_minutes), засыпает на месте.
static func on_step(s: int) -> void:
	_close_wounds(s)
	if asleep():
		# За шаг сна усталость стоит на месте и ещё уменьшается на sleep_quality()/4 шага.
		WorldState.noah_sleep_acc += sleep_quality()
		var gain: int = WorldState.noah_sleep_acc / 4
		WorldState.noah_sleep_acc -= gain * 4
		WorldState.noah_woke_at = mini(s + 1, WorldState.noah_woke_at + 1 + gain)
		if WorldState.noah_sleep == "bed" and WorldState.noah_woke_at > s:
			wake("rested")
		elif WorldState.noah_sleep == "collapse" and tiredness() == AWAKE:
			wake("rested")
		return
	if WorldState.wait_until >= 0 and s == WorldState.noah_woke_at + _hours("collapse_hours", 22):
		Errands.stop_auto("tired")  # пора лечь самому, а не свалиться посреди ожидания (#537)
	if not WorldState.path.is_empty() or WorldState.busy_action != "" or not WorldState.combat.is_empty() \
			or not WorldState.dialogue.is_empty():
		WorldState.noah_still_since = s
		return
	var idle: int = int(_data().get("collapse_idle_minutes", 10)) * Clock.STEPS_PER_MINUTE
	if tiredness() == COLLAPSING and s - WorldState.noah_still_since >= idle:
		WorldState.noah_sleep = "collapse"
		WorldState.noah_sleep_from = s
		Trace.write("collapse_started", [s])
		WorldState.follow = ""
		Errands.stop_auto("collapse")


static func _close_wounds(s: int) -> void:
	if WorldState.noah_heals.is_empty():
		return
	var left: Array = []
	for h: Variant in WorldState.noah_heals:
		if int((h as Array)[0]) <= s:
			WorldState.noah_wounds = maxi(0, WorldState.noah_wounds - int((h as Array)[1]))
		else:
			left.append(h)
	WorldState.noah_heals = left


## Качество сна в четвертях (4 — сон снимает усталость с той же скоростью, с какой она
## копится): body.sleep_quality, хуже на early_penalty, если лёг, когда не клонило, и на
## hungry_penalty, если голоден; не меньше 1.
static func sleep_quality() -> int:
	var q: int = int(_data().get("sleep_quality", 8))
	if WorldState.noah_sleep_early:
		q -= int(_data().get("early_penalty", 0))
	if hungry():
		q -= int(_data().get("hungry_penalty", 0))
	return maxi(1, q)


## Сон перед кризисом (решено 10 декабря 2026 по ревью наград R3): если по обычному распорядку
## (без дневного сна) Ной свалится с ног раньше ближайшей ночи, при возврате — мысль
## stress.json → sleep_warning. Ближайшая ночь — начало части дня «ночь» (сейчас ночь — она и есть).
static func warn_before_night() -> bool:
	if asleep():
		return false
	var collapse_at: int = WorldState.noah_woke_at + _hours("collapse_hours", 22)
	return collapse_at < night_start(WorldState.step)


static func night_thought() -> String:
	return str(ArcData.stress_data().get("sleep_warning", ""))


## Начало ближайшей ночи: сам шаг, если уже ночь или глухая ночь, иначе начало следующей «ночи».
static func night_start(step: int) -> int:
	var at: int = step
	for i: int in 8:
		if Clock.day_part(at) in ["night", "deep_night"]:
			return at
		at = Clock.next_day_part_step(at)
	return at


## Значки в нижней полоске рядом с ранами (ревью избыточности B8: портрет — только стресс):
## голод и сон, без чисел. Пусто — значка нет.
static func hunger_icon() -> String:
	return "◔ голоден" if hungry() else ""


static func sleep_icon() -> String:
	if WorldState.noah_sleep == "collapse":
		return "☾ уснул, где стоял"
	if asleep():
		return "☾ спит"
	if tiredness() == COLLAPSING:
		return "☾☾ валится с ног"
	if tiredness() == SLEEPY:
		return "☾ клюёт носом"
	return ""


## Ход Ноя к клетке (команда move или автопоручение): путь по сетке, голодный не бежит.
static func move_command(arg: String, s: int, from_command: bool = false) -> void:
	var p: PackedStringArray = arg.split(",")
	if p.size() < 2:
		return
	var target: Vector2i = Vector2i(p[0].to_int(), p[1].to_int())
	# Переход, который уже начался, доводится до конца; новый путь идёт от его клетки. Стоит перед
	# занятой — не начался: иначе путь назад вёл бы сквозь того, за кем Ной стоит (#573).
	var moving: bool = Occupancy.under_way(Occupancy.NOAH)
	var start: Vector2i = WorldState.path[0] if moving else WorldState.noah_cell()
	target = Grid.beside(target, start)
	if not Grid.is_walkable(target):
		return
	var found: Array[Vector2i] = Grid.astar.get_id_path(start, target)
	if found.is_empty():
		return
	# Голодный не бежит (раздел 12).
	var run: bool = p.size() > 2 and p[2] == "run"
	var hungry_run: bool = run and hungry()
	if from_command and hungry_run:
		Trace.write("blocked", ["move", "hungry"])
	WorldState.gait = "run" if run and not hungry_run else "walk"
	var new_path: Array[Vector2i] = []
	if moving:
		new_path.append(start)
	new_path.append_array(found.slice(1))
	# Слежка и автопоручение прокладывают путь каждую минуту: стоял перед этой же клеткой — ждёт дальше,
	# а не заново, иначе до обхода не дойдёт никогда (#573).
	if new_path.is_empty() or WorldState.path.is_empty() or new_path[0] != WorldState.path[0]:
		Occupancy.forget(Occupancy.NOAH)
	WorldState.path = new_path
	if not moving and not new_path.is_empty():
		WorldState.move_started_step = s
		WorldState.next_cell_step = s + Grid.noah_steps_per_cell()


## Ход Ноя по логике мира (автопоручение), а не по команде игрока: в запись не пишется.
static func route(target: Vector2i, s: int) -> void:
	move_command("%d,%d" % [target.x, target.y], s)
