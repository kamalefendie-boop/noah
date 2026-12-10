class_name ReturnRules
extends RefCounted
## Выбор точки возврата (решено). Чистая функция: всё нужное приходит аргументами.
##
## 1. Только назад: кандидаты — точки не позже момента смерти.
## 2. Жизни 2–4 — заданные точки; если заданная позже смерти — ближайшая более ранняя.
##    «earliest» — самая ранняя из кандидатов (вторая жизнь у всех — в самую раннюю точку,
##    ревью наград R4). Заданные точки сильнее правила N.
## 3. С пятой жизни: если N раз подряд умер после одной точки — ближайшая более ранняя.
## 4. Иначе — случайно через поток головы, но ближняя к смерти чаще: вес каждого следующего по
##    удалённости кандидата — farther от веса предыдущего (farther 0,7, пять кандидатов — около
##    36 / 25 / 18 / 12 / 9 %; ревью наград R4, раньше — вдвое). farther 1 — равные шансы.
## 5. Кандидат один — он; кандидатов нет — первая точка.

## points — отсортированы по шагу; life — номер новой жизни (после смерти).
static func choose(points: Array[Dictionary], death_step: int, life: int, set_points: Dictionary,
		n_rule: int, streak_point: String, streak_count: int, rng: RandomNumberGenerator,
		farther: float = 0.7) -> String:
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
		if target == EARLIEST:
			return str(candidates[0]["id"])
		for p: Dictionary in candidates:
			if p["id"] == target:
				return target
		return str(candidates[candidates.size() - 1]["id"])
	if life >= 5 and streak_count >= n_rule:
		for i: int in range(candidates.size()):
			if candidates[i]["id"] == streak_point and i > 0:
				return str(candidates[i - 1]["id"])
	return str(candidates[_weighted(weights(candidates.size(), farther), rng)]["id"])


## Заданная точка «самая ранняя из кандидатов».
const EARLIEST: String = "earliest"
## Вес ближней к смерти точки; остальные — в доле farther от следующей ближней (целые, детерминированно).
const WEIGHT_BASE: int = 1000


## Веса кандидатов (отсортированы по шагу, ближняя к смерти — последняя): у последней WEIGHT_BASE,
## у каждой более ранней — farther от следующей, с округлением.
static func weights(n: int, farther: float) -> Array[int]:
	var out: Array[int] = []
	for i: int in range(n):
		out.append(maxi(1, roundi(WEIGHT_BASE * pow(clampf(farther, 0.0, 1.0), n - 1 - i))))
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
