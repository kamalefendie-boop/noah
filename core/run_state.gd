class_name RunState
extends RefCounted
## Режим прогона и запросы к петле — нижний слой (раздел 3 «Слои», шаг 2, #148). Системы мира
## читают и ставят их здесь, а не в модулях петли и обвязки, которые сами стоят выше.

## Идёт пассивный прогон (SnapshotBuilder): конец арки не пишет летопись и память дара, ничего не сохраняется.
static var building: bool = false
## Идёт расчёт срыва (Development): смерти внутри него не запускают ни срыв, ни сохранение.
static var simulating: bool = false
## Команды вводятся из записи жизни. Повтор управляет флагом, системы только читают.
static var replaying: bool = false
## Проверка «мир без Ноя» (NoNoahRun, #303): Ноя никто не видит и не слышит, его нет на месте, убить
## его нельзя (смерть только считается в no_noah_deaths), заметность — ноль. Только тесты и бот.
static var no_noah: bool = false
static var no_noah_deaths: Array[String] = []
## Новый запрос (разговор, выбор, ход в бою) — сохранить, не дожидаясь отложенного повтора (LoopManager).
static var save_requested: bool = false
## Ной проснулся после настоящего сна (Body.wake): снимок пробуждения — в конце шага (#117).
static var wake_pending: bool = false
