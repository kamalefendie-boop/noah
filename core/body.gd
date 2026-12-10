class_name Body
extends RefCounted
## Сытость и сон Ноя (раздел 12, «Сытость и сон Ноя»). Это состояния, а не шкалы: сыт или
## голоден; бодр, сонный или валится с ног. Тело — часть мира: всё лежит в WorldState
## (noah_fed_at, noah_woke_at, noah_still_since, noah_sleep) и откатывается вместе с ним.
## Как быстро приходят голод и сонливость — от стадии стресса (stress.json → stages[]:
## hunger_hours, sleepy_hours, collapse_hours), остальное — stress.json → body.
## Зависит только от Head (стадия) и мира, поэтому детерминизм не страдает.

const AWAKE: int = 0
const SLEEPY: int = 1
const COLLAPSING: int = 2


static func _data() -> Dictionary:
	return ArcData.stress_data().get("body", {})


static func _hours(key: String, fallback: int) -> int:
	return int(Development.stage().get(key, fallback)) * Clock.STEPS_PER_HOUR


## Голоден: с последней еды прошло hunger_hours. Голодный не бежит.
static func hungry() -> bool:
	return WorldState.step - WorldState.noah_fed_at >= _hours("hunger_hours", 14)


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
## игрок велит идти; будит громкий шум рядом, поимка, бой, разговор. Лечь можно и заранее,
## когда в сон ещё не клонит, но заснуть труднее, и сон хуже (решено автором 10 декабря 2026).
static func lie_down() -> void:
	WorldState.noah_sleep = "bed"
	WorldState.noah_sleep_early = tiredness() == AWAKE
	WorldState.path.clear()
	WorldState.follow = ""


static func wake() -> void:
	if WorldState.noah_sleep == "":
		return
	WorldState.noah_sleep = ""
	WorldState.noah_sleep_early = false
	WorldState.noah_still_since = WorldState.step


## Шаг мира (после движения Ноя). Сон снимает усталость в body.sleep_rate раз быстрее,
## чем она копится: выспался на подстилке — встаёт; свалился где стоял — спит, пока не
## перестанет валиться с ног и клевать носом. Кто валится с ног и долго стоит или прячется
## (body.collapse_idle_minutes), засыпает на месте.
static func on_step(s: int) -> void:
	if asleep():
		# За шаг сна усталость уменьшается на sleep_rate() шагов (а за шаг без сна растёт на один).
		WorldState.noah_woke_at = mini(s + 1, WorldState.noah_woke_at + sleep_rate() + 1)
		if WorldState.noah_sleep == "bed" and WorldState.noah_woke_at > s:
			wake()
		elif WorldState.noah_sleep == "collapse" and tiredness() == AWAKE:
			wake()
		return
	if not WorldState.path.is_empty() or WorldState.busy_action != "" or not WorldState.combat.is_empty() \
			or not WorldState.dialogue.is_empty():
		WorldState.noah_still_since = s
		return
	var idle: int = int(_data().get("collapse_idle_minutes", 10)) * Clock.STEPS_PER_MINUTE
	if tiredness() == COLLAPSING and s - WorldState.noah_still_since >= idle:
		WorldState.noah_sleep = "collapse"
		WorldState.follow = ""
		Errands.stop_auto("collapse")


## Во сколько раз сон снимает усталость быстрее, чем она копится: хуже, если Ной лёг, когда
## в сон ещё не клонило (body.early_penalty), и если он голоден (body.hungry_penalty).
static func sleep_rate() -> int:
	var rate: int = int(_data().get("sleep_rate", 6))
	if WorldState.noah_sleep_early:
		rate -= int(_data().get("early_penalty", 0))
	if hungry():
		rate -= int(_data().get("hungry_penalty", 0))
	return maxi(1, rate)


## Строка мыслей для интерфейса (по портрету и мыслям, без чисел).
static func thoughts() -> Array[String]:
	var out: Array[String] = []
	if WorldState.noah_sleep == "collapse":
		out.append("уснул, где стоял")
	elif asleep():
		out.append("спит")
	elif tiredness() == COLLAPSING:
		out.append("валится с ног")
	elif tiredness() == SLEEPY:
		out.append("клюёт носом")
	if hungry():
		out.append("живот сводит от голода")
	if WorldState.noah_wounds > 0 and WorldState.combat.is_empty():
		out.append("болят побои")
	return out
