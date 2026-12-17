class_name Variants
extends RefCounted
## Варианты мира (раздел 5, «Реиграбельность между прохождениями»): у переменной мира
## несколько вариантов (variants.json). Выбор — чистая функция от зерна прохождения, арки
## и кода переменной; лежит в Head.variants и держится всё прохождение. Внутри прохождения
## мир повторяется точно; между прохождениями — отличается.


## Выбор для зерна: переменная -> вариант.
static func choose(playthrough_seed: int) -> Dictionary:
	var out: Dictionary = {}
	var vars: Dictionary = ArcData.variants()
	var names: Array = vars.keys()
	names.sort()
	for n: Variant in names:
		var v: Dictionary = vars[n]
		var options: Array = v.get("options", [])
		var weights: Array = v.get("weights", [])
		var total: int = 0
		for i: int in range(options.size()):
			total += int(weights[i]) if i < weights.size() else 1
		var roll: int = _roll("%d:%s:%s" % [playthrough_seed, ArcData.arc_id(), n], total)
		for i: int in range(options.size()):
			roll -= int(weights[i]) if i < weights.size() else 1
			if roll < 0:
				out[str(n)] = str(options[i])
				break
	return out


## Сочетание по умолчанию: первый вариант у каждой переменной. Для него снимки лежат в данных.
static func defaults() -> Dictionary:
	var out: Dictionary = {}
	var vars: Dictionary = ArcData.variants()
	for n: Variant in vars:
		var options: Array = (vars[n] as Dictionary).get("options", [])
		if not options.is_empty():
			out[str(n)] = str(options[0])
	return out


## По умолчанию ли сочетание для снимков: переменные с same_snapshots (пассивный Ной их не
## замечает — например, где лежит чужой тайник) не в счёт, снимки для них общие.
static func is_default(chosen: Dictionary) -> bool:
	var d: Dictionary = defaults()
	var vars: Dictionary = ArcData.variants()
	for n: Variant in d:
		if bool((vars[n] as Dictionary).get("same_snapshots", false)):
			continue
		if str(chosen.get(n, d[n])) != str(d[n]):
			return false
	return true


## Проверка variants.json: у каждой переменной хотя бы один вариант (в демо — ровно один, ревью
## избыточности B3), веса — по числу вариантов.
static func check_data(errors: Array[String]) -> void:
	var vars: Dictionary = ArcData.variants()
	for n: Variant in vars:
		var v: Dictionary = vars[n]
		var options: Array = v.get("options", [])
		if options.is_empty():
			errors.append("variants.json: у «%s» нет вариантов" % n)
		var weights: Array = v.get("weights", [])
		if not weights.is_empty() and weights.size() != options.size():
			errors.append("variants.json: у «%s» весов не столько, сколько вариантов" % n)
		for w: Variant in weights:
			if int(w) < 1:
				errors.append("variants.json: у «%s» вес меньше 1" % n)


## Целое 0..total-1 из sha256 строки: одинаково на любой машине.
static func _roll(key: String, total: int) -> int:
	if total <= 1:
		return 0
	var h: String = key.sha256_text().substr(0, 8)
	return h.hex_to_int() % total


## Бросок 0..total-1 — чистая функция ключа (sha256); для поимок и памяти боя (аудит В11).
static func roll_of(key: String, total: int) -> int:
	return _roll(key, total)
