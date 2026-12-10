class_name ReturnRules
extends RefCounted
## Выбор точки возврата (решено). Чистая функция: всё нужное приходит аргументами.
##
## 1. Только назад: кандидаты — точки не позже момента смерти.
## 2. Жизни 2–4 — заданные точки; если заданная позже смерти — ближайшая более ранняя.
##    Заданные точки сильнее правила N.
## 3. С пятой жизни: если N раз подряд умер после одной точки — ближайшая более ранняя.
## 4. Иначе — случайно через поток головы, но ближняя к смерти чаще: каждый следующий по удалённости
##    кандидат в nearer раз реже предыдущего (nearer 2, три кандидата — 4 : 2 : 1, то есть
##    примерно 57 / 29 / 14 %; решено 10 декабря 2026 по ревью). nearer 1 — равные шансы.
## 5. Кандидат один — он; кандидатов нет — первая точка.

## points — отсортированы по шагу; life — номер новой жизни (после смерти).
static func choose(points: Array[Dictionary], death_step: int, life: int, set_points: Dictionary,
		n_rule: int, streak_point: String, streak_count: int, rng: RandomNumberGenerator,
		nearer: int = 2) -> String:
	var candidates: Array[Dictionary] = []
	for p: Dictionary in points:
		if int(p["step"]) <= death_step:
			candidates.append(p)
	if candidates.is_empty():
		return str(points[0]["id"])
	if candidates.size() == 1:
		return str(candidates[0]["id"])
	if life >= 2 and life <= 4 and set_points.has(life):
		var target: String = str(set_points[life])
		for p: Dictionary in candidates:
			if p["id"] == target:
				return target
		return str(candidates[candidates.size() - 1]["id"])
	if life >= 5 and streak_count >= n_rule:
		for i: int in range(candidates.size()):
			if candidates[i]["id"] == streak_point and i > 0:
				return str(candidates[i - 1]["id"])
	return str(candidates[_weighted(weights(candidates.size(), nearer), rng)]["id"])


## Веса кандидатов (отсортированы по шагу, ближняя к смерти — последняя): у последней nearer^(n-1),
## у первой 1.
static func weights(n: int, nearer: int) -> Array[int]:
	var out: Array[int] = []
	var w: int = 1
	for i: int in range(n):
		out.append(w)
		w *= maxi(1, nearer)
	return out


static func _weighted(w: Array[int], rng: RandomNumberGenerator) -> int:
	var total: int = 0
	for x: int in w:
		total += x
	var roll: int = rng.randi_range(0, total - 1)
	for i: int in range(w.size()):
		roll -= w[i]
		if roll < 0:
			return i
	return w.size() - 1
