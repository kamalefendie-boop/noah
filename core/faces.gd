class_name Faces
extends RefCounted
## Лица, шаг 1 (каркас 14.12, раздел 8 «Понять людей»; #124). Черты людей по граням из закрытого
## каталога (data/traits.json): угроза, что злит, кого бережёт, слабость; распорядок — из распорядка.
## Черты раздаёт сюжет: людям — npcs.json → character, безымянным — набор по виду (nameless.json арки),
## 1–2 черты выпадают раз на прохождение от зерна прохождения и одинаковы во всех жизнях; одна
## карточка на вид. Мир черты не меняют: Ной видит человека, пока проявление черты верно, — черта
## узнана (голова, Head.faces, уровень SEEN); слух (rumor:кто.черта, реплика с trait) — HEARD,
## половина. Распорядок — увидел человека в routine_places разных записях его распорядка за арку.
## Желание и страх замысла со стороны не видны: их Ной узнаёт из дела или разговора (Designs.told; #591).
## Условия knows:кто.грань|черта и heard:… открывают действия и реплики.

const HEARD: int = 1
const SEEN: int = 2

## Человек -> [{trait, conds}]: проявления, которые проверяются, пока Ной его видит.
static var _watch: Dictionary = {}
static var _routine_places: int = 3
## Черты человека или вида — на арку и прохождение (traits_of зовут каждый шаг; #255).
static var _traits_cache: Dictionary = {}
static var _traits_seed: int = -1


## Черты, которые меняют одно из пяти действий (решение автора 21.12.2026, #440; traits.json → lever, use):
## что именно — в коде: drinks — Actions._pour, sound_sleeper — Perception._wake_sleepers, fears_dark —
## Perception.lights_changed, hates_night_noise — Perception._react_to_noises, guards_things —
## Senses.notice_rate, greedy и superstitious — Gossip.
const CODE_TRAITS: Array[String] = ["drinks", "sound_sleeper", "fears_dark", "hates_night_noise",
		"guards_things", "greedy", "superstitious"]
## Черты, которые показывают себя сами в действии (Ной видит, как черта сработала, — узнал): им
## проявление shows в данных не обязательно.
const SELF_SHOWING: Array[String] = ["sound_sleeper", "fears_dark", "hates_night_noise", "guards_things", "superstitious"]


## Черта сработала на глазах у Ноя — узнана (#440).
static func showed(who: String, trait_id: String) -> void:
	if Perception.can_see("noah", who):
		see(subject_of(who), trait_id)


## Есть ли у человека черта (по данным: имя — npcs.json → character, безымянный — выпавшие на прохождение).
static func has_trait(who: String, trait_id: String) -> bool:
	return traits_of(subject_of(who)).has(trait_id)


## Как узнанная Ноем черта человека меняет этот рычаг: «Пьёт — подмешанное в питьё выпьет и не
## заметит» или "" (черты нет, Ной её не знает или она этот рычаг не трогает). Только показ (голова).
static func lever_use(who: String, lever: String) -> String:
	if not WorldState.npcs.has(who):
		return ""
	var subject: String = subject_of(who)
	var cat: Dictionary = ArcData.traits_catalog().get("traits", {})
	var out: Array[String] = []
	for t: String in traits_of(subject):
		var td: Dictionary = cat.get(t, {})
		if str(td.get("lever", "")) == lever and level(subject, t) >= HEARD:
			out.append("%s — %s" % [label_of(subject, t), str(td.get("use", ""))])
	return "\n".join(out)


static func load_arc(errors: Array[String]) -> void:
	_watch = {}
	_traits_cache = {}
	var cat: Dictionary = ArcData.traits_catalog()
	var traits: Dictionary = cat.get("traits", {})
	_routine_places = int(cat.get("routine_places", 3))
	for id: String in traits:
		var td: Dictionary = traits[id]
		var tf: String = str(td.get("facet", ""))
		if not StateSchema.FACETS.has(tf) or tf == StateSchema.ROUTINE or StateSchema.DESIGN_FACETS.has(tf):
			errors.append("traits.json: у черты «%s» грань бывает %s (кроме routine, want, fear — они из замысла)" % [id, StateSchema.FACETS])
	for id: String in traits:
		var td2: Dictionary = traits[id]
		if td2.has("use") and not Actions.LEVERS.has(str(td2.get("lever", ""))):
			errors.append("traits.json: у черты «%s» с use нужен lever — %s" % [id, ", ".join(Actions.LEVERS)])
	for id: String in CODE_TRAITS:
		if not traits.has(id):
			errors.append("traits.json: нет черты «%s» — её знает код (Faces.CODE_TRAITS)" % id)
	var kinds: Dictionary = ArcData.nameless()
	for kind: String in kinds:
		var kd: Dictionary = kinds[kind]
		if ArcData.npcs().has(kind):
			errors.append("nameless.json: вид «%s» совпадает с кодом человека" % kind)
		var count: Array = kd.get("count", [1, 2])
		if count.size() != 2 or int(count[0]) < 1 or int(count[1]) < int(count[0]):
			errors.append("nameless.json: %s — count [от, до], от 1" % kind)
		for t: Variant in kd.get("traits", []):
			if str(t).begins_with("guards") or not traits.has(str(t)):
				errors.append("nameless.json: %s — нет такой черты «%s» (без guards)" % [kind, t])
			elif ((traits[str(t)] as Dictionary).get("shows", []) as Array).is_empty() and not SELF_SHOWING.has(str(t)):
				errors.append("nameless.json: %s — у черты «%s» нет проявления по умолчанию" % [kind, t])
	for who: String in ArcData.npc_codes():
		var nd: Dictionary = ArcData.npcs()[who]
		var list: Array[Dictionary] = []
		var kind: String = str(nd.get("nameless", ""))
		if kind != "":
			if not kinds.has(kind):
				errors.append("npcs.json: %s — нет такого вида безымянных «%s» (nameless.json)" % [who, kind])
				continue
			for t: Variant in (kinds[kind] as Dictionary).get("traits", []):
				if traits.has(str(t)):
					list.append(_compile(who, str(t), {}, traits, errors))
		var own: Dictionary = nd.get("character", {})
		for t: String in own:
			list.append(_compile(who, t, own[t] if own[t] is Dictionary else {}, traits, errors))
		_watch[who] = list


static func _compile(who: String, id: String, own: Dictionary, traits: Dictionary, errors: Array[String]) -> Dictionary:
	var where: String = "npcs.json: %s, черта %s" % [who, id]
	var base: String = id.get_slice(":", 0)
	var target: String = id.get_slice(":", 1) if id.contains(":") else ""
	if base == StateSchema.TEACHES:
		if not ArcData.skills().has(target):
			errors.append("%s — нет такого навыка «%s» (skills.json)" % [where, target])
		if not own.has("shows"):
			errors.append("%s — у умения нет проявления (shows): Ной должен видеть его за работой" % where)
		var raw_t: Array = []
		for c: Variant in own.get("shows", []):
			raw_t.append(str(c).replace("{who}", who))
		return {"trait": id, "conds": Rules.compile_world_conditions(raw_t, where, errors)}
	if not traits.has(base):
		errors.append("%s — нет такой черты в traits.json" % where)
		return {"trait": id, "conds": [] as Array[Dictionary]}
	if (base == "guards") != (target != ""):
		errors.append("%s — цель пишется только у guards: guards:<кто>" % where)
	elif target != "" and not ArcData.npcs().has(target):
		errors.append("%s — нет такого человека «%s»" % [where, target])
	var shows: Array = own.get("shows", (traits[base] as Dictionary).get("shows", []))
	if shows.is_empty() and not SELF_SHOWING.has(base):
		errors.append("%s — у черты нет проявления (shows): мир должен показывать её сам" % where)
	var raw: Array = []
	for c: Variant in shows:
		raw.append(str(c).replace("{who}", who).replace("{target}", target))
	return {"trait": id, "conds": Rules.compile_world_conditions(raw, where, errors)}


## Кому принадлежит знание: безымянный — его вид (одна карточка на вид), иначе сам человек.
static func subject_of(who: String) -> String:
	var kind: String = str((ArcData.npcs().get(who, {}) as Dictionary).get("nameless", ""))
	return kind if kind != "" else who


## Черты человека или вида. Безымянным — выпавшие в этом прохождении.
static func traits_of(subject: String) -> Array[String]:
	if _traits_seed != Head.playthrough_seed:
		_traits_cache = {}
		_traits_seed = Head.playthrough_seed
	if not _traits_cache.has(subject):
		_traits_cache[subject] = _traits_of(subject)
	var out: Array[String] = []
	out.assign(_traits_cache[subject])
	return out


static func _traits_of(subject: String) -> Array[String]:
	var out: Array[String] = []
	var kinds: Dictionary = ArcData.nameless()
	if kinds.has(subject):
		return rolled(subject, Head.playthrough_seed)
	for t: String in ((ArcData.npcs().get(subject, {}) as Dictionary).get("character", {}) as Dictionary):
		out.append(t)
	for f: String in StateSchema.DESIGN_FACETS:
		if not Designs.facet(subject, f).is_empty():
			out.append(f)
	return out


## Черты вида безымянных на прохождение: чистая функция от зерна прохождения и вида.
static func rolled(kind: String, playthrough: int) -> Array[String]:
	var kd: Dictionary = ArcData.nameless().get(kind, {})
	var pool: Array[String] = []
	for t: Variant in kd.get("traits", []):
		pool.append(str(t))
	var count: Array = kd.get("count", [1, 2])
	var bytes: PackedByteArray = ("%d:%s" % [playthrough, kind]).sha256_buffer()
	var n: int = mini(pool.size(), int(count[0]) + bytes[0] % (int(count[1]) - int(count[0]) + 1))
	var out: Array[String] = []
	for i: int in range(n):
		out.append(pool.pop_at(bytes[i + 1] % pool.size()))
	out.sort()
	return out


static func facet_of(trait_id: String) -> String:
	if StateSchema.DESIGN_FACETS.has(trait_id):
		return trait_id
	var td: Dictionary = (ArcData.traits_catalog().get("traits", {}) as Dictionary).get(trait_id.get_slice(":", 0), {})
	return str(td.get("facet", ""))


## Что Ной знает: черта (HEARD / SEEN, 0 — ничего) или грань — лучшая из её черт.
static func level(subject: String, name: String) -> int:
	var known: Dictionary = Head.faces.get(subject, {})
	if not StateSchema.FACETS.has(name) or name == StateSchema.ROUTINE:
		return int(known.get(name, 0))
	var best: int = 0
	for t: String in known:
		if facet_of(t) == name:
			best = maxi(best, int(known[t]))
	return best


static func _counts() -> bool:
	return not RunState.building and not RunState.simulating and not DeathMark.pending()


## Ной увидел проявление: черта узнана целиком. Новое для цены застоя.
static func see(subject: String, name: String) -> void:
	_raise(subject, name, SEEN)


## Слух: половина, только если черта ещё не узнана. Спящий не слышит (#573).
static func hear(subject: String, name: String) -> void:
	if Body.asleep():
		return
	_raise(subject, name, HEARD)


static func _raise(subject: String, name: String, to: int) -> void:
	if not _counts() or level(subject, name) >= to:
		return
	if not Head.faces.has(subject):
		Head.faces[subject] = {}
	(Head.faces[subject] as Dictionary)[name] = to
	Head.note_new()
	Head.dirty = true
	_say_learned(subject, name, to)  # копилку знание людей не наполняет (решение автора 17.12, #284)


## Узнанное видно в моменте (#249; решение автора 17.12): тихая мысль словами Ноя —
## traits.json → learned.seen / learned.heard, {кто} и {черта}. Нет шаблона — молча.
static func _say_learned(subject: String, name: String, to: int) -> void:
	if not shown_on_cards(name):
		return
	var learned: Dictionary = ArcData.traits_catalog().get("learned", {})
	var how: String = "seen" if to >= SEEN else "heard"
	var secret: bool = StateSchema.DESIGN_FACETS.has(name)
	var text: String = str(learned.get("%s_%s" % [name, how] if secret else how, ""))
	if text == "":
		return
	var traits: Dictionary = ArcData.traits_catalog().get("traits", {})
	var what: String = str((traits.get(name.get_slice(":", 0), {}) as Dictionary).get("said", label_of(subject, name)))
	text = text.replace("{кто}", name_of(subject)).replace("{черта}", _inside(what))
	Head.noah_thought.emit("secret" if secret else "face", text)


## Подпись посреди фразы: с маленькой буквы, если это не имя человека (#487: «Сивый — агнес…»).
static func _inside(what: String) -> String:
	for code: String in ArcData.npc_codes():
		if what.begins_with(ArcData.npc_name(code)):
			return what
	return what.substr(0, 1).to_lower() + what.substr(1)


## Имя на карточке: человек — имя, вид безымянных — прозвище Ноя или подпись вида.
static func name_of(subject: String) -> String:
	if ArcData.nameless().has(subject):
		return str(Head.nicknames.get(subject, (ArcData.nameless()[subject] as Dictionary).get("label", subject)))
	return ArcData.npc_name(subject)


## Подпись черты (или грани замысла, или распорядка) для карточки и мысли.
static func label_of(subject: String, name: String) -> String:
	var cat: Dictionary = ArcData.traits_catalog()
	if name == StateSchema.ROUTINE:
		return str(cat.get("routine_label", name))
	var facet: String = facet_of(name)
	if StateSchema.DESIGN_FACETS.has(facet):
		return str(Designs.facet(subject, facet).get("label", name))
	var target: String = name.get_slice(":", 1) if name.contains(":") else ""
	var td: Dictionary = (cat.get("traits", {}) as Dictionary).get(name.get_slice(":", 0), {})
	var label: String = str(td.get("label", name))
	if bool((ArcData.npcs().get(subject, {}) as Dictionary).get("woman", false)):
		label = str(td.get("label_f", label))
	return label.replace("{target}", ArcData.npc_name(target))


## Черта видна на карточке «Людей»: у неё есть грань (или это распорядок). Умение учителя
## («teaches:…») без грани — его не показывают и о нём не думают вслух.
static func shown_on_cards(name: String) -> bool:
	return name == StateSchema.ROUTINE or facet_of(name) != ""


## Узнанное, которого игрок ещё не видел на странице «Люди» (#249): уровень в голове выше показанного.
static func is_news(subject: String, name: String) -> bool:
	return shown_on_cards(name) and level(subject, name) > int((Head.faces_shown.get(subject, {}) as Dictionary).get(name, 0))


## Есть ли в «Людях» непоказанное — перо у портрета.
static func has_news() -> bool:
	for subject: Variant in Head.faces:
		for name: Variant in Head.faces[subject]:
			if is_news(str(subject), str(name)):
				return true
	return false


## Страница «Люди» показана: всё узнанное — увиденным. Только показ.
static func mark_shown() -> void:
	if Head.faces_shown != Head.faces:
		Head.faces_shown = Head.faces.duplicate(true)
		Head.dirty = true


## Реплика с пометкой trait («кто.черта») услышана целиком — слух.
static func hear_ref(ref: String) -> void:
	if ref == "":
		return
	hear(subject_of(ref.get_slice(".", 0)), ref.substr(ref.find(".") + 1))


## Раз в игровую минуту: тайны людей (желание и страх), двери которых Ной уже открыл (Designs.told; #591).
static func on_minute() -> void:
	if not _counts() or Body.asleep():
		return
	for who: String in Designs.with_secrets():
		for f: String in StateSchema.DESIGN_FACETS:
			var known: int = level(who, f)
			if known < SEEN:
				var now: int = Designs.told(who, f)
				if now > known:
					_raise(who, f, now)


## Каждый шаг мира: кого Ной видит — проявления его черт и запись распорядка.
static func on_step() -> void:
	if not _counts():
		return
	for who: String in _watch:
		var n: Dictionary = WorldState.npcs[who]
		if str(n["out"]) != "" or not _pending(who) or not Perception.can_see("noah", who):
			continue
		var subject: String = subject_of(who)
		if not Head.faces.has(subject):
			Head.faces[subject] = {}  # встретил — карточка в журнале, все клетки пустые
			Head.dirty = true
		var has: Array[String] = traits_of(subject)
		for w: Dictionary in _watch[who]:
			var t: String = w["trait"]
			if has.has(t) and level(subject, t) < SEEN and Rules.check(w["conds"]):
				see(subject, t)
		if subject == who:
			_note_routine(subject, int(n["entry"]))  # у безымянных распорядка как грани нет


## Есть ли что узнать о человеке, если Ной его увидит: карточки ещё нет, черта не узнана, распорядок
## не открыт. Нечего — видимость не считаем (скорость, #255; поведение то же).
static func _pending(who: String) -> bool:
	var subject: String = subject_of(who)
	if not Head.faces.has(subject):
		return true
	if subject == who and level(subject, StateSchema.ROUTINE) < SEEN:
		return true
	var has: Array[String] = traits_of(subject)
	for w: Dictionary in _watch[who]:
		var t: String = w["trait"]
		if has.has(t) and level(subject, t) < SEEN:
			return true
	return false


static func _note_routine(subject: String, entry: int) -> void:
	if entry < 0 or level(subject, StateSchema.ROUTINE) >= SEEN:
		return
	var seen: Array = Head.routine_seen.get(subject, [])
	if seen.has(entry):
		return
	seen.append(entry)
	Head.routine_seen[subject] = seen
	Head.dirty = true
	if seen.size() >= _routine_places:
		see(subject, StateSchema.ROUTINE)


## Ной знает учителя навыка (#120): видел его умение за работой или был с ним близок (облегчение
## «близость» с ним снято в этой арке).
static func knows_teacher(who: String, skill: String) -> bool:
	return level(who, "%s:%s" % [StateSchema.TEACHES, skill]) >= SEEN or Head.relieved.has("closeness:" + who)


## Страница «Люди» журнала (#124, шаг 2): кого Ной встречал — в порядке кодов, сначала люди, потом
## виды безымянных. {subject, name, portrait, facets: [{label, items: [{text, level}]}]}; у неузнанной
## грани items пуст — пустая клетка. Сколько у человека черт, страница не выдаёт.
static func cards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var order: Array[String] = []
	for who: String in ArcData.npc_codes():
		if Head.faces.has(who):
			order.append(who)
	var kinds: Array[String] = []
	for k: String in ArcData.nameless():
		if Head.faces.has(k):
			kinds.append(k)
	kinds.sort()
	order.append_array(kinds)
	var cat: Dictionary = ArcData.traits_catalog()
	var labels: Dictionary = cat.get("facets", {})
	for subject: String in order:
		var known: Dictionary = Head.faces[subject]
		var nameless: bool = ArcData.nameless().has(subject)
		var facets: Array[Dictionary] = []
		for f: String in StateSchema.FACETS:
			if nameless and (f == "guards" or f == StateSchema.ROUTINE or StateSchema.DESIGN_FACETS.has(f)):
				continue  # у безымянных — без «кого бережёт» и без распорядка
			var items: Array[Dictionary] = []
			if f == StateSchema.ROUTINE:
				if int(known.get(StateSchema.ROUTINE, 0)) >= SEEN:
					items.append({"text": str(cat.get("routine_label", "")), "level": SEEN,
							"new": is_news(subject, StateSchema.ROUTINE)})
			else:
				var ids: Array = known.keys()
				ids.sort()
				for t: Variant in ids:
					if facet_of(str(t)) != f:
						continue
					items.append({"text": label_of(subject, str(t)), "level": int(known[t]), "new": is_news(subject, str(t)),
							"use": str(((cat.get("traits", {}) as Dictionary).get(str(t), {}) as Dictionary).get("use", ""))})
			facets.append({"label": str(labels.get(f, f)), "items": items})
		var first: String = subject
		if nameless:
			for who: String in ArcData.npc_codes():
				if subject_of(who) == subject:
					first = who
					break
		out.append({"subject": subject, "portrait": first, "facets": facets,
				"attitude": "" if nameless else Relations.words(subject),
				"knows": [] as Array[String] if nameless else Relations.known_words(subject),
				"name": name_of(subject)})
	return out
