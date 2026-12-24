class_name Thefts
extends RefCounted
## Кражи, за которые Ноя ещё не наказали (решение автора 24.12.2026, #612). Люди помнят «Ной крал»
## (FacesState.knows_noah) до конца жизни, а доносят только о такой краже: за одну и ту же дважды не
## наказывают. Каждая кража — своя запись FacesState.thefts {item — что взял, knows — кто о ней знает}, по
## порядку краж. Никто не видел — записи нет. Наказали — запись снята: донёс тот, кто о ней знает, или
## при поимке нашли саму вещь. Откупился — не наказан.


## Ной украл item на глазах у saw.
static func stolen(item: String, saw: Array[String]) -> void:
	if saw.is_empty():
		return
	var witnesses: Array[String] = saw.duplicate()
	witnesses.sort()
	FacesState.of().thefts.append({"item": item, "knows": witnesses})


## Человек знает о краже, за которую Ноя ещё не наказали.
static func knows(who: String) -> bool:
	for t: Dictionary in FacesState.of().thefts:
		if (t["knows"] as Array).has(who):
			return true
	return false


## from знает о ненаказанной краже, о которой to не слышал, — есть что рассказать.
static func news(from: String, to: String) -> bool:
	for t: Dictionary in FacesState.of().thefts:
		if (t["knows"] as Array).has(from) and not (t["knows"] as Array).has(to):
			return true
	return false


## from рассказал to обо всех ненаказанных кражах, какие знает.
static func tell(from: String, to: String) -> void:
	for t: Dictionary in FacesState.of().thefts:
		var list: Array = t["knows"]
		if list.has(from) and not list.has(to):
			list.append(to)
			list.sort()


## Наказали по доносу who: за всё, что он знал.
static func punished_by_word_of(who: String) -> void:
	var left: Array[Dictionary] = []
	for t: Dictionary in FacesState.of().thefts:
		if not (t["knows"] as Array).has(who):
			left.append(t)
	FacesState.of().thefts = left


## Наказали, найдя у Ноя краденое: за каждую найденную вещь — последняя её кража.
static func punished_with(item: String) -> void:
	var list: Array[Dictionary] = FacesState.of().thefts
	for i: int in range(list.size() - 1, -1, -1):
		if str(list[i]["item"]) == item:
			list.remove_at(i)
			return


## Молва забыла о кражах (Forgetting).
static func forget() -> void:
	FacesState.of().thefts = []
