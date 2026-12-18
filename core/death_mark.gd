class_name DeathMark
extends RefCounted
## Отметка смерти Ноя в этом шаге — нижний слой (раздел 3 «Слои», шаг 2, #148). Система, что убила,
## ставит её здесь; откат делает петля в конце шага (раздел 4, «Смерть посреди шага»).
## Голова в шаге смерти не меняется (аудит 11.12, К5) — Head смотрит сюда же.

## Клетка, откуда пришёл смертельный удар (только для показа смерти; NO_CELL — неизвестно).
const NO_CELL: Vector2i = Vector2i(-99999, -99999)

static var cause: String = ""
static var by: String = ""
static var step: int = 0
static var from: Vector2i = NO_CELL


## hit_from — клетка того, кто нанёс смертельный удар (бой, проснувшийся спящий): по ней показ
## выбирает падение назад или вперёд. На мир не влияет.
## executor — исполнитель (каркас, раздел 2; #116), его даёт система, что убила: код человека,
## «kind:вид» для безымянного, «place:зона» для места, неизвестный — Ной не видел. Пусто — запасной
## killer причины из deaths.json, иначе неизвестный. Для казни — тот, кто приказал.
static func mark(death_cause: String, hit_from: Vector2i = NO_CELL, executor: String = "") -> void:
	if cause != "":
		return  # в одном шаге считается первая смерть
	if WorldState.arc_outcome != "":
		return  # арка уже закончилась в этом шаге — смерть не считается
	if RunState.no_noah:
		RunState.no_noah_deaths.append(death_cause)  # «мир без Ноя» (#303): убить нельзя, только счёт
		return
	if not ArcData.has_death_cause(death_cause):
		push_error("DeathMark: причины «%s» нет в deaths.json" % death_cause)
	cause = death_cause
	by = executor if executor != "" else ArcData.death_killer(death_cause)
	if by == "":
		by = StateSchema.UNKNOWN_EXECUTOR
	step = WorldState.step
	from = hit_from


static func pending() -> bool:
	return cause != ""


static func clear() -> void:
	cause = ""
	by = ""
	step = 0
	from = NO_CELL
