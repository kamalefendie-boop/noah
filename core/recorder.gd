extends Node
## Запись ввода текущей жизни командами со смыслом, привязанными к шагу мира,
## и контрольный отпечаток мира раз в игровую минуту.
## Запись — отдельная часть сохранения, в отпечаток мира не входит.
## При смерти уходит в Head как запись для точки, с которой жизнь началась.

## [[шаг, порядковый номер, команда], ...] — в одном шаге может быть несколько команд.
var commands: Array = []
## [[шаг, отпечаток], ...]
var fingerprints: Array = []
## С каким застыванием началась жизнь (WorldState.noah_frozen_until на её начале; 0 — без него):
## жизнь после смерти начинается с застывания, и «Повторить путь» начинает её так же.
var frozen_until: int = 0


func reset() -> void:
	start_life()
	frozen_until = 0


## Новая жизнь: мир уже восстановлен (и застывание поставлено) — запись берёт его отсюда.
func start_life() -> void:
	commands = []
	fingerprints = []
	frozen_until = WorldState.noah_frozen_until


func record(step: int, cmd: String) -> void:
	var seq: int = 0
	if not commands.is_empty():
		var last: Array = commands[commands.size() - 1]
		if int(last[0]) == step:
			seq = int(last[1]) + 1
	commands.append([step, seq, cmd])


func record_fingerprint(step: int, fp: String) -> void:
	fingerprints.append([step, fp])


## Команды, записанные на этом шаге, в порядке записи.
func commands_at(step: int) -> Array[String]:
	var out: Array[String] = []
	for c: Variant in commands:
		var entry: Array = c
		if int(entry[0]) == step:
			out.append(str(entry[2]))
	return out


func to_dict() -> Dictionary:
	return {"commands": commands.duplicate(true), "fingerprints": fingerprints.duplicate(true),
			"frozen_until": frozen_until}


func from_dict(d: Dictionary) -> void:
	var n: Dictionary = normalize(d)
	commands = n["commands"]
	fingerprints = n["fingerprints"]
	frozen_until = int(n["frozen_until"])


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
