extends Node
## Единственный источник случайности. Никогда не вызывать randf(), randi(), randomize().
## Три потока (раздел 3 спецификации, решено 10 декабря 2026):
## - мир: зерно лежит в WorldState, а число — чистая функция от зерна, человека, момента
##   и смысла броска. Общей очереди нет, поэтому вмешательство Ноя в одном месте
##   не меняет случайность в другом;
## - бой: чистая функция от отпечатка боя в начале хода, кода бойца и номера действия.
##   Шанса попадания нет: бой бросает только между примерно равными вариантами;
## - голова: обычный генератор, состояние в Head; только то, что мир не меняет
##   (выбор точки возврата, раздача карт, ложные значки, порча журнала).

## Зерно мира текущей жизни (строкой: 64-битные числа портятся в JSON). Пишет и читает WorldState.
var world_seed: String = "0"
var head: RandomNumberGenerator = RandomNumberGenerator.new()


func reset() -> void:
	world_seed = "0"
	head.seed = 0


## Число 0..total-1 для мира: кто, на каком шаге, зачем (например «npc:<код>», 1200, «spot»).
func world_roll(who: String, step: int, what: String, total: int) -> int:
	return roll("w|%s|%s|%d|%s" % [world_seed, who, step, what], total)


## Число 0..total-1 для боя: отпечаток боя в начале хода, боец, номер его действия в ходу.
func combat_roll(fight_fp: String, fighter: String, action: int, total: int) -> int:
	return roll("c|%s|%s|%d" % [fight_fp, fighter, action], total)


## Целое 0..total-1 из sha256 строки: одинаково на любой машине.
static func roll(key: String, total: int) -> int:
	if total <= 1:
		return 0
	return key.sha256_text().substr(0, 8).hex_to_int() % total


## seed и state генератора — строками: в JSON 64-битные числа портятся.
func dump(rng: RandomNumberGenerator) -> Dictionary:
	return {"seed": str(rng.seed), "state": str(rng.state)}


## Сначала seed, потом state. В ручных снимках только seed.
func load_into(rng: RandomNumberGenerator, data: Dictionary) -> void:
	rng.seed = _to_int(data.get("seed", "0"))
	if data.has("state"):
		rng.state = _to_int(data["state"])


func _to_int(v: Variant) -> int:
	if v is String:
		return (v as String).to_int()
	return int(v)
