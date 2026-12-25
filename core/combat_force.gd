class_name CombatForce
## Бой: силы Ноя (решение автора 25.12.2026, #638, #640) — точки, которыми он платит за всё сверх
## обычного хода: рывок, второе действие, уворот, вырваться. Сами не возвращаются, только «отдышаться».
## Кончились — Ной открыт (CombatOpen). У остальных сил нет: они устают (CombatFatigue).
## Числа — data/combat.json → force; остаток — WorldState.combat["noah_force"].

const NUMBERS: Array[String] = ["full", "hungry", "low", "dash", "dash_steps", "second", "free", "free_easy", "rest", "rest_unseen", "dodge_new", "dodge_known"]

static var FULL: int = 0
static var N: Dictionary[String, int] = {}


static func left(c: Dictionary) -> int:
	return int(c.get("noah_force", FULL))


## Новый бой: полный запас; голодный или невыспавшийся начинает с меньшим.
static func begin(c: Dictionary) -> void:
	c["noah_force"] = N["hungry"] if Body.hungry() or Body.tiredness() >= 1 else FULL


static func pay(c: Dictionary, cost: int) -> void:
	var before: int = tier(c)
	c["noah_force"] = maxi(0, left(c) - cost)
	if tier(c) > before and CombatMemory.records(c):
		Head.noah_thought.emit("combat_tired", CombatFatigue.tier_thought(tier(c)))


## Ступень для позы и слова: свежий, запыхался, выдохся (сил нет).
static func tier(c: Dictionary) -> int:
	if left(c) <= 0:
		return Combat.SPENT
	return Combat.WINDED if left(c) <= N["low"] else Combat.FRESH


# --- второе действие ----------------------------------------------------------

## Второе действие — одно за ход. Потерянное от испуга силами не вернуть.
static func can_second(c: Dictionary) -> bool:
	return Combat.is_noah_turn() and bool(c["acted"]) and not bool(c.get("act_lost", false)) \
			and int(c.get("second", -1)) != int(c["turn"]) and left(c) >= N["second"]


static func second(c: Dictionary) -> void:
	pay(c, N["second"])
	c["second"] = int(c["turn"])


# --- рывок ----------------------------------------------------------------------

static func dash_steps(c: Dictionary) -> int:
	return CombatGrid.steps(N["dash_steps"], c)


## Сколько рывков Ной ещё может сделать.
static func dashes(c: Dictionary) -> int:
	if not Combat.is_noah_turn() or CombatHolds.holder_in(c) != "":
		return 0
	return left(c) / N["dash"]


## Сколько рывков нужно, чтобы пройти cells клеток: 0 — хватит своих шагов, -1 — не хватит и сил.
static func dashes_for(c: Dictionary, cells: int) -> int:
	var short: int = cells * CombatNoah.noah_step_cost() - int(c["moves"])
	var need: int = maxi(0, ceili(float(short) / dash_steps(c)))
	return need if need <= dashes(c) else -1


static func dash() -> void:
	var c: Dictionary = WorldState.combat
	if dashes(c) == 0:
		Trace.write("blocked", ["cdash", "cannot"])
		return
	pay(c, N["dash"])
	c["moves"] = int(c["moves"]) + dash_steps(c)


# --- отдышаться -------------------------------------------------------------------

## Действие хода, шаги остаются. Вторым действием не отдышаться: заплатил бы больше, чем вернул.
static func can_rest() -> bool:
	return _wants_rest() and not coughs()


## В самом дыму не отдышаться: кашель (#644). Кнопка при этом видна, но погашена.
static func coughs() -> bool:
	return _wants_rest() and CombatSmoke.inside(WorldState.combat, Combat.NOAH)


static func _wants_rest() -> bool:
	var c: Dictionary = WorldState.combat
	return Combat.is_noah_turn() and not bool(c["acted"]) and left(c) < FULL


## Сколько сил вернёт «отдышаться» сейчас: больше, когда никто из врагов Ноя не видит.
static func rest_gain(c: Dictionary) -> int:
	return mini(FULL - left(c), N["rest"] if Combat.enemy_sees_noah(c) else N["rest_unseen"])


static func rest() -> void:
	if not can_rest():
		Trace.write("blocked", ["crest", "cannot"])
		return
	var c: Dictionary = WorldState.combat
	var gain: int = rest_gain(c)
	Combat.spend_action(c)
	c["noah_force"] = left(c) + gain
	Combat.tell("Ной переводит дух", Combat.NOAH, "отдышался")


# --- вырваться ----------------------------------------------------------------------

## «Пуганый» и третья ступень «Ножа вблизи» вырываются легче.
static func free_cost() -> int:
	return N["free_easy"] if Growth.has_scar("jumpy") or Head.skill_rank("knife_close") >= 3 else N["free"]


# --- данные ---------------------------------------------------------------------------

static func load_numbers(d: Dictionary, errors: Array[String]) -> void:
	var src: Dictionary = d.get("force", {})
	N = {}
	for k: String in NUMBERS:
		var v: Variant = src.get(k)
		if not (v is int or v is float) or int(v) != v or int(v) < 1:
			errors.append("combat.json — force.%s: целое от единицы" % k)
			v = 1
		N[k] = int(v)
	FULL = N["full"]
	if N["hungry"] > FULL or N["low"] >= FULL:
		errors.append("combat.json — force: hungry не больше full, low меньше full")
