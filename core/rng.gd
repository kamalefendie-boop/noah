extends Node
## Единственный источник случайности. Никогда не вызывать randf(), randi(), randomize().
## Потоки: мир (состояние сохраняется в WorldState) и голова (состояние в Head,
## только для того, что мир не меняет: выбор точки возврата и т. п.).
## Поток боя — чистая функция от кода боя, хода, бойца и действия — появится на шаге 6.

var world: RandomNumberGenerator = RandomNumberGenerator.new()
var head: RandomNumberGenerator = RandomNumberGenerator.new()


func reset() -> void:
	world.seed = 0
	head.seed = 0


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
