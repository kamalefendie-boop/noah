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
	has_non_look = false
	for entry: Array in commands:
		if not str(entry[2]).begins_with("look:"):
			has_non_look = true
			break
	fingerprints = n["fingerprints"]
	frozen_until = int(n["frozen_until"])
	from_prologue = bool(d.get("from_prologue", false))
	point = str(d.get("point", Head.current_point))


## Привести запись из JSON к нужным типам.
func normalize(d: Variant) -> Dictionary:
	var src: Dictionary = d if d is Dictionary else {}
	var cmds: Array = []
	for c: Variant in src.get("commands", []):
		var entry: Array = c
		cmds.append([int(entry[0]), int(entry[1]), str(entry[2])])
	var fps: Array = []
	for f: Variant in src.get("fingerprints", []):
		var entry: Array = f
		fps.append([int(entry[0]), str(entry[1])])
	return {"commands": cmds, "fingerprints": fps, "frozen_until": int(src.get("frozen_until", 0))}
