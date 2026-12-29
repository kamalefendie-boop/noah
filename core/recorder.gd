extends Node
## Запись ввода текущей жизни командами со смыслом, привязанными к шагу мира,
## и контрольный отпечаток мира раз в игровую минуту.
## Запись — отдельная часть сохранения, в отпечаток мира не входит.
## При смерти в Head уходят только записи, начатые из снимка точки.

## [[шаг, порядковый номер, команда], ...] — в одном шаге может быть несколько команд.
var commands: Array = []
## Производный признак для R. В сохранении достаточно самих команд.
var has_non_look: bool = false
## [[шаг, отпечаток], ...]
var fingerprints: Array = []
## С каким застыванием началась жизнь (WorldState.noah_frozen_until на её начале; 0 — без него):
## жизнь после смерти начинается с застывания, и «Повторить путь» начинает её так же.
var frozen_until: int = 0
## Путь начат в мире, унаследованном от пролога. Снимок точки его не восстановит.
var from_prologue: bool = false
## Точка, с которой началась эта жизнь (#117: Head.current_point может уйти вперёд при пробуждении).
var point: String = ""


func reset() -> void:
	start_life()
	frozen_until = 0


## Новая жизнь: мир уже восстановлен (и застывание поставлено) — запись берёт его отсюда.
func start_life(continued_prologue: bool = false) -> void:
	if not continued_prologue and not RunState.building and not RunState.simulating:
		Head.life_pages.begin()
	from_prologue = continued_prologue
	point = Head.current_point
	commands = []
	has_non_look = false
	fingerprints = []
	frozen_until = WorldState.noah_frozen_until


func record(step: int, cmd: String) -> void:
	if Head.current_point == "":
		return  # до первой точки возврата путь не записывается
	var seq: int = 0
	if not commands.is_empty():
		var last: Array = commands[commands.size() - 1]
		if int(last[0]) == step:
			seq = int(last[1]) + 1
	commands.append([step, seq, cmd])
	if not cmd.begins_with("look:"):
		has_non_look = true


## Где в записи стоит команда этого шага: последней — её номер, ещё не записана — конец записи.
func place_of(step: int, cmd: String) -> int:
	var n: int = commands.size()
	if n > 0 and int(commands[n - 1][0]) == step and str(commands[n - 1][2]) == cmd:
		return n - 1
	return n


## Забыть команды с места from: отмена шага в бою (CombatUndo) — будто их не было.
func cut(from: int) -> void:
	commands.resize(mini(from, commands.size()))
	has_non_look = _any_decision()


func record_fingerprint(step: int, fp: String) -> void:
	fingerprints.append([step, fp])


func to_dict() -> Dictionary:
	var out: Dictionary = {"commands": commands.duplicate(true), "fingerprints": fingerprints.duplicate(true),
			"frozen_until": frozen_until, "point": point}
	if from_prologue:
		out["from_prologue"] = true
	return out


func from_dict(d: Dictionary) -> void:
	var n: Dictionary = normalize(d)
	commands = n["commands"]
	has_non_look = _any_decision()
	fingerprints = n["fingerprints"]
	frozen_until = int(n["frozen_until"])
	from_prologue = bool(d.get("from_prologue", false))
	point = str(d.get("point", Head.current_point))


func _any_decision() -> bool:
	return commands.any(func(entry: Array) -> bool: return not str(entry[2]).begins_with("look:"))


## Привести запись из JSON к нужным типам (форма — StateSchema.life_record).
func normalize(d: Variant) -> Dictionary:
	return StateSchema.life_record(d)