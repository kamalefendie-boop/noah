class_name Forgetting
## Молва: мелкое забывается, громкое — нет (решение автора 15.12; #300). Мелкий поступок Ноя, который он
## не повторял relations.json → forget.days дней, лагерь забывает: поступок вычеркивается из того, что
## люди знают о Ное (FacesState.knows_noah) — уходят заметность, прозвище, доносы, поводы обыска. Громкий
## (forget.loud) и повторённый не меньше forget.infamy_from раз (дурная слава) помнятся до конца арки.
## Сдвиг доверия и страха от забытого остаётся (решение 18.12, вариант а): люди забывают повод, осадок
## остаётся. Забывание — в мире, голова Ноя не трогается. Нет раздела forget — ничего не забывается.

const KEYS: Array[String] = ["days", "loud", "infamy_from", "thought", "act_words"]

static var _on: bool = false
static var _days: int = 3
static var _loud: Array[String] = []
static var _infamy_from: int = 0
static var _thought: String = ""
static var _words: Dictionary = {}


static func load_arc(errors: Array[String]) -> void:
	configure(Relations.data(), errors)


## Настройки из relations.json (отдельно — чтобы тест подсунул свои).
static func configure(rel: Dictionary, errors: Array[String]) -> void:
	var raw: Variant = rel.get("forget", {})
	_on = raw is Dictionary and not (raw as Dictionary).is_empty()
	if not _on:
		return
	var d: Dictionary = raw
	var at: String = "relations.json — forget"
	var acts: Dictionary = rel.get("acts", {})
	for k: Variant in d:
		if not KEYS.has(str(k)) and not str(k).begins_with("_"):
			errors.append("%s: неизвестное поле «%s» (%s)" % [at, k, ", ".join(KEYS)])
	var days: Variant = d.get("days", 3)
	if not (days is float or days is int) or float(days) < 1.0 or float(days) != floorf(float(days)):
		errors.append("%s.days: целое от одного" % at)
		days = 3
	_days = int(days)
	_loud = []
	for a: Variant in d.get("loud", []):
		if not acts.has(str(a)):
			errors.append("%s.loud: нет поступка «%s» в acts" % [at, a])
		_loud.append(str(a))
	_infamy_from = maxi(0, int(d.get("infamy_from", 0)))
	_thought = str(d.get("thought", ""))
	_words = {}
	var words: Variant = d.get("act_words", {})
	if words is Dictionary:
		for a: Variant in words:
			if not acts.has(str(a)):
				errors.append("%s.act_words: нет поступка «%s» в acts" % [at, a])
			_words[str(a)] = str((words as Dictionary)[a])
	else:
		errors.append("%s.act_words: словарь {поступок: как Ной о нём думает}" % at)


static func enabled() -> bool:
	return _on


## Ной совершил поступок (Relations.act): счёт и срок с этого шага.
static func acted(kind: String) -> void:
	if not _on:
		return
	var st: ForgettingState = ForgettingState.of()
	var prev: Array = st.acts.get(kind, [0, 0])
	st.acts[kind] = [int(prev[0]) + 1, WorldState.step]


## Этот поступок помнится до конца арки: громкий или дурная слава.
static func lasting(kind: String) -> bool:
	if _loud.has(kind):
		return true
	var a: Array = ForgettingState.of().acts.get(kind, [0, 0])
	return _infamy_from > 0 and int(a[0]) >= _infamy_from


## Раз в минуту: мелкое, не повторённое days дней, забывается (по порядку поступков).
static func on_minute(s: int) -> void:
	if not _on:
		return
	var st: ForgettingState = ForgettingState.of()
	var kinds: Array = st.acts.keys()
	kinds.sort()
	for k: Variant in kinds:
		var kind: String = str(k)
		if lasting(kind):
			continue
		if s - int((st.acts[kind] as Array)[1]) < _days * Clock.STEPS_PER_DAY:
			continue
		st.acts.erase(kind)
		if _forget(kind) and _thought != "" and not RunState.building and not RunState.simulating:
			Head.noah_thought.emit("face", _thought.replace("{act}", str(_words.get(kind, kind))))


## Вычеркнуть поступок из того, что люди знают о Ное. true — кто-то знал.
static func _forget(kind: String) -> bool:
	var knew: bool = false
	var people: Array = FacesState.of().knows_noah.keys()
	people.sort()
	for who: Variant in people:
		var list: Array = FacesState.of().knows_noah[who]
		if list.has(kind):
			list.erase(kind)
			knew = true
	if kind == "theft":
		Thefts.forget()
	return knew
