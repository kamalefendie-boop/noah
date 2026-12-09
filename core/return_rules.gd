class_name ReturnRules
extends RefCounted
## Выбор точки возврата (решено). Чистая функция: всё нужное приходит аргументами.
##
## 1. Только назад: кандидаты — точки не позже момента смерти.
## 2. Жизни 2–4 — заданные точки; если заданная позже смерти — ближайшая более ранняя.
##    Заданные точки сильнее правила N.
## 3. С пятой жизни: если N раз подряд умер после одной точки — ближайшая более ранняя.
## 4. Иначе — случайно с равными шансами среди кандидатов, через поток головы.
## 5. Кандидат один — он; кандидатов нет — первая точка.

## points — отсортированы по шагу; life — номер новой жизни (после смерти).
static func choose(points: Array[Dictionary], death_step: int, life: int, set_points: Dictionary,
		n_rule: int, streak_point: String, streak_count: int, rng: RandomNumberGenerator) -> String:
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
	return str(candidates[rng.randi_range(0, candidates.size() - 1)]["id"])
