class_name InkRecord
extends RefCounted
## Память наблюдателя. Никаких расчётов будущего или чтения маршрутов из расписания.
static var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/life_memory.json"))
const PREFIX := "remember."


static func begin() -> void:
	Head.ink = {"start": WorldState.step, "saves": Head.rescued.size(), "secrets": secrets(),
			"sketch": Head.ink.get("sketch",{}).duplicate(true),
			"portraits": Head.ink.get("portraits",{}).duplicate(),
			"places": [], "seen": {}, "answers": {}, "versions": Head.ink.get("versions",{}).duplicate(true), "betrayed": [], "visits": {}}


static func secrets() -> int:
	var count := 0
	for id: String in Head.facts:
		if ArcData.fact_category(id) == "secret":
			count += 1
	return count


static func mark(pos: Vector2i) -> String:
	return "%d,%d" % [pos.x, pos.y]


static func cell(key: String) -> Vector2i:
	return Vector2i(int(key.get_slice(",", 0)), int(key.get_slice(",", 1)))


static func sample(s: int) -> void:
	if RunState.simulating or RunState.building or DeathMark.pending() or Body.asleep():
		return
	if Head.ink.is_empty():
		begin()
	var pos := WorldState.noah_cell()
	if WorldState.combat.is_empty() and WorldState.quiet_combat.is_empty():
		_survey(pos)
	var places: Array = Head.ink.places
	if places.is_empty() or cell(places.back()).distance_to(pos) >= float(cfg.map_spacing):
		places.append(mark(pos))
		if places.size() > int(cfg.max_places):
			places.pop_front()
	if not WorldState.combat.is_empty():
		return
	var seen: Dictionary = Head.ink.seen
	# Сохраняем виденное лицо после вытеснения маршрута. Слух сюда не попадает.
	if not Head.ink.has("portraits"):
		Head.ink.portraits = {}
	var frame: Dictionary = {}
	for id: String in WorldState.npcs:
		if Perception.present(id) and pos.distance_squared_to(WorldState.person_cell(id)) <= Grid.cells(12) ** 2 and Perception.can_see("noah", id):
			frame[id] = mark(WorldState.person_cell(id))
			Head.ink.portraits[Faces.subject_of(id)] = id
	if not frame.is_empty():
		seen[str(s)] = frame
		if seen.size() > int(cfg.max_samples):
			seen.erase(seen.keys()[0])


# Рисунки хранятся только в памяти головы. При срыве их возвращает снимок пробуждения.
static func sketches() -> Dictionary:
	return Head.ink.get("sketch",{})


static func _can_record() -> bool:
	return not Head.ink.is_empty() and not RunState.building and not RunState.simulating and not RunState.no_noah and not DeathMark.pending()


static func _impression(page: Dictionary) -> void:
	Head.ink.sketch = page
	Head.dirty = true
	if not RunState.replaying:
		Head.sketch_added.emit()


# Момент, когда Ной сам это заметил. Не шаг чужой смерти и не место собеседника.
static func _source(page: Dictionary, key: String, step: int = -1) -> void:
	if not page.has("sources"):
		page.sources = {}
	if not page.sources.has(key):
		page.sources[key] = {}
	page.sources[key][str(Head.life)] = {
		"step": WorldState.step if step<0 else step,
		"at": mark(WorldState.noah_cell()) if step<0 else ""
	}


static func dates(key: String, legacy: int = 0) -> PackedStringArray:
	var known: Array = sketches().get("sources",{}).get(key,{}).keys()
	if legacy>0 and not known.has(str(legacy)):
		known.append(str(legacy))
	var who := key.get_slice("/",1)
	var kind := key.get_slice("/",0)
	var lives: Dictionary = sketches().get("lives",{}).get(who,{})
	for life: String in lives:
		if kind in lives[life] and not known.has(life):
			known.append(life)
	known.sort_custom(func(a: String,b: String) -> bool: return int(a)<int(b))
	return PackedStringArray(known)


static func carried(item: String, picked_up: bool = true) -> void:
	if not _can_record() or item not in cfg.sketch.meals or sketches().has(item):
		return
	var page := sketches()
	page[item] = Head.life
	if picked_up:
		_source(page,"item/"+item)
	_impression(page)


# Результат чужого действия за спиной Ноя не выдаём через рисунок или след на экране.
static func witnessed_kill(who: String) -> void:
	if not _can_record() or Body.asleep() or who=="" or not WorldState.npcs.has(who):
		return
	var fight := WorldState.combat
	if not fight.is_empty():
		for uid: String in fight.get("units",{}):
			if fight.units[uid].get("npc","")==who and Combat.noah_sees(uid):
				episode(who,"killed")
				return
	elif Perception.can_see("noah",who):
		episode(who,"killed")


static func clear_cause(cause: String) -> bool:
	return not ArcData.is_unclear_death(cause) and cause!=Combat.fallback_cause()


static func in_this_life(who: String, kind: String) -> bool:
	return kind in sketches().get("lives",{}).get(who,{}).get(str(Head.life),[])


static func saw_loss(who: String, step: int) -> void:
	if not _can_record():
		return
	var page := sketches()
	var known: Dictionary = page.get("losses",{})
	known["%s:%d" % [who,step]] = true
	page.losses = known
	Head.ink.sketch = page
	episode(who,"lost")


static func episode(who: String, kind: String, moment: int = -1) -> void:
	if not _can_record():
		return
	var page := sketches()
	var people: Dictionary = page.get("people",{})
	if not people.has(who):
		people[who] = {}
	people[who][kind] = true
	page.people = people
	# Одна зарисовка на вид события за жизнь. Старым рисункам не выдумываем дату.
	var lives: Dictionary = page.get("lives",{})
	var life := str(Head.life)
	if not lives.has(who):
		lives[who] = {}
	if not lives[who].has(life):
		lives[who][life] = []
	if kind in lives[who][life]:
		return
	lives[who][life].append(kind)
	page.lives = lives
	# Спасение засчитывается позднее по таймеру. Где в ту минуту был Ной, к делу не относится.
	if kind!="saved":
		_source(page,kind+"/"+who,moment)
	_impression(page)


static func conversation(a: String, b: String) -> void:
	if not _can_record() or a==b or not WorldState.npcs.has(a) or not WorldState.npcs.has(b):
		return
	if Faces.subject_of(a)!=a or Faces.subject_of(b)!=b:
		return
	# На первом шаге встречи Faces может ещё не открыть карточки. Имя покажет только открытая карточка.
	if not Head.ink.has("portraits"):
		Head.ink.portraits = {}
	Head.ink.portraits[a] = a
	Head.ink.portraits[b] = b
	var pair := [a,b]
	pair.sort()
	var key := JSON.stringify(pair)
	var page := sketches()
	var talks: Dictionary = page.get("talks",{})
	var history: Dictionary = page.get("sources",{}).get("talk/"+key,{})
	if history.has(str(Head.life)) or int(talks.get(key,-1))==Head.life:
		return
	_source(page,"talk/"+key)
	if not talks.has(key):
		talks[key] = Head.life
	page.talks = talks
	_impression(page)


static func _survey(pos: Vector2i) -> void:
	# Обратная совместимость для предметов, уже лежавших в карманах при загрузке.
	for id: String in cfg.sketch.meals:
		if not sketches().has(id) and (WorldState.items.hands==id or id in WorldState.items.pockets):
			carried(id,false)
	var page := sketches()
	Head.ink.sketch = page
	var known: Dictionary = page.get("ground",{})
	page.ground = known
	known[mark(pos)] = true
	if not Grid.painted_camp:
		return
	# Видимые клетки, включая наружную сторону стены. Содержимое за ней не читаем.
	var reach := Grid.cells(int(cfg.sketch.reach))
	var span := Grid.astar.region.size
	for y: int in range(maxi(0,pos.y-reach),mini(span.y,pos.y+reach+1)):
		for x: int in range(maxi(0,pos.x-reach),mini(span.x,pos.x+reach+1)):
			var at := Vector2i(x,y)
			var key := mark(at)
			if not known.has(key) and Perception.noah_sees_cell(at) and Grid.metres(pos,at)<=Perception.noah_view_range(at):
				known[key] = true


static func editable() -> bool:
	return not Head.ink.is_empty() and not RunState.simulating and not RunState.building and not RunState.replaying \
			and WorldState.combat.is_empty() and WorldState.quiet_combat.is_empty()


static func known_site(id: String) -> bool:
	if sketches().get("ground",{}).has(id) or id == mark(WorldState.noah_cell()):
		return true
	if id in Head.ink.get("places",[]) or id in Head.previous_ink.get("places",[]):
		return true
	for d: Dictionary in Head.deaths:
		if not Head.is_breakdown(d) and d.get("arc","")==Head.arc and int(d.get("x",-1))>=0 and id==mark(Vector2i(d.x,d.y)):
			return true
	return false


# Меняется только порядок известных карточек. Сведения о человеке берём из Faces.
static func arrange(order: Array[String]) -> bool:
	if not editable() or order.is_empty():
		return false
	var seen := {}
	for id: String in order:
		if not id.begins_with("who/") or not Head.faces.has(id.trim_prefix("who/")) or seen.has(id):
			return false
		seen[id] = true
	var page := sketches()
	page.order = order.duplicate()
	Head.ink.sketch = page
	Head.dirty = true
	return true


# Вместе со стёртым или заменённым знаком уходят только его собственные нити.
static func _forget_pin(page: Dictionary, spot: String) -> void:
	var key := "pin/"+spot
	page.get("rings",{}).erase(key)
	var ties: Dictionary = page.get("ties",{})
	for id: String in ties.keys():
		var pair: Variant = JSON.parse_string(id)
		if pair is Array and key in pair:
			ties.erase(id)
			page.get("struck",{}).erase(id)


static func annotate(kind: String, id: String, value: String) -> bool:
	if kind not in ["pins","ties","rings","struck"] or id.is_empty() or not editable():
		return false
	var page := sketches()
	var table: Dictionary = page.get(kind,{})
	if kind=="struck" and not page.get("ties",{}).has(id):
		return false
	if kind == "pins" and not value.is_empty():
		if value not in ["danger","shelter","return"]:
			return false
		if not known_site(id):
			return false
	if kind=="pins" and table.has(id):
		_forget_pin(page,id)
	if value.is_empty() or table.get(id,"") == value:
		if not table.erase(id):
			return false
		if kind=="ties":
			page.get("struck",{}).erase(id)
	else:
		if not table.has(id) and table.size() >= int(cfg.sketch.notes):
			return false
		table[id] = value
		if kind=="pins":
			if not page.has("ground"):
				page.ground = {}
			page.ground[id] = true
	page[kind] = table
	Head.ink.sketch = page
	Head.dirty = true
	return true


static func finish(step: int) -> Dictionary:
	var ink := Head.ink
	if ink.is_empty():
		return {}
	var versions: Dictionary = ink.get("versions",{})
	if not ink.answers.is_empty():
		versions[str(Head.life)] = ink.answers.duplicate(true)
		ink.versions = versions
	Head.previous_ink = {"places": ink.places, "seen": ink.seen}
	return {"duration": maxi(0, step - int(ink.start)), "rescues": maxi(0, Head.rescued.size() - int(ink.saves)),
			"secrets": maxi(0, secrets() - int(ink.secrets)), "betrayals": ink.betrayed.size(),
			"life": Head.life}


static func read_page(raw: Dictionary) -> Dictionary:
	if raw.is_empty():
		return {}
	var out := raw.duplicate(true)
	for key: String in ["start", "saves", "secrets"]:
		if out.has(key):
			out[key] = int(out[key])
	var page: Dictionary = out.get("sketch",{})
	# В старых листах есть отметка утраты без точного шага или номера жизни.
	if not page.has("lives") and not page.has("losses"):
		for who: String in page.get("people",{}):
			if page.people[who].has("lost"):
				page.people[who].legacy_loss = true
	for item: String in cfg.sketch.meals:
		if page.has(item):
			page[item] = int(page[item])
	for pair: String in page.get("talks",{}):
		page.talks[pair] = int(page.talks[pair])
	for records: Dictionary in page.get("sources",{}).values():
		for source: Dictionary in records.values():
			source.step = int(source.step)
	if out.has("seen"):
		var keys: Array = out.seen.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return int(a) < int(b))
		var ordered := {}
		for key: String in keys:
			ordered[key] = out.seen[key]
		out.seen = ordered
	return out


static func restore_card(card: Dictionary) -> Dictionary:
	if card.is_empty():
		return {}
	var out := card.duplicate(true)
	for key: String in ["duration", "rescues", "secrets", "betrayals", "life"]:
		out[key] = int(out.get(key, 0))
	return out


## Уже известное Ною место и тот же человек в той же клетке. Никаких подсказок сквозь стены.
static func visible_cell(at: Vector2i) -> bool:
	var here := WorldState.noah_cell()
	return here != at and Perception.noah_sees_cell(at) and Grid.metres(here,at) <= Perception.noah_view_range(at) \
			and not Perception.bush_hides(here,at,false)


static func vision(now: int) -> Dictionary:
	var seen: Dictionary = Head.previous_ink.get("seen", {})
	var step := now - 1 - posmod(now - 1, Clock.STEPS_PER_MINUTE)
	var before: Dictionary = seen.get(str(step), {})
	var future: Dictionary = seen.get(str(step + int(cfg.future_minutes) * Clock.STEPS_PER_MINUTE), {})
	var names := before.keys()
	names.sort()
	for id: String in names:
		if not future.has(id) or future[id] == before[id] or not WorldState.npcs.has(id):
			continue
		var at := cell(str(future[id]))
		if Perception.present(id) and WorldState.person_cell(id) == cell(str(before[id])) \
				and Perception.can_see("noah", id) and visible_cell(at):
			return {"who": id, "cell": at}
	return {}


static func near_death(pos: Vector2i, skip: Dictionary = {}) -> Dictionary:
	for i: int in range(Head.deaths.size() - 1, -1, -1):
		var d := Head.deaths[i]
		if Head.is_breakdown(d) or d.get("arc", Head.arc) != Head.arc or int(d.get("x", -1)) < 0:
			continue
		var place := Vector2i(int(d.x), int(d.y))
		if not skip.has(place) and Grid.metres(pos, place) <= int(cfg.radius):
			return d
	return {}


static func thought(d: Dictionary) -> String:
	var key := "first"
	if Head.life > 2:
		key = "again"
	if Growth.stage_index() >= 2:
		key = "hard"
	if d.get("leaf",{}).get("betrayals",0) > 0:
		key = "betrayed"
	if not Head.ink.is_empty() and Head.rescued.size() > int(Head.ink.saves):
		key = "saved"
	return str(cfg.phrases.get(key, "")) if not d.is_empty() else ""


static func observe_chain(ids: Array) -> void:
	if Head.ink.is_empty() or ids.size() < 2 or RunState.building or RunState.simulating or DeathMark.pending():
		return
	var words := Knowledge.chain_line(ids)
	if not words.is_empty():
		Head.ink.answers["chain/" + str(ids.front())] = words


## Засчитываем тех, кого Ной подставил краденым или оклеветал и ему поверили.
static func betray(who: String) -> void:
	if RunState.simulating or RunState.building or DeathMark.pending() or Head.ink.is_empty():
		return
	if not Head.ink.betrayed.has(who):
		Head.ink.betrayed.append(who)
		episode(who,"betrayed")



static func choice(did: String, node: String, oid: String, words: String) -> void:
	if RunState.simulating or RunState.building or DeathMark.pending() or Head.ink.is_empty():
		return
	if not oid.begins_with("gossip.") and not oid.begins_with(PREFIX) and words != "" and words != "…" and node != Dialogues.HOW:
		Head.ink.answers[did + "/" + node] = words


static func sources(who: String) -> Array:
	var out: Array = []
	for person: String in Head.faces:
		if person != who and WorldState.npcs.has(person):
			out.append(person)
	out.sort()
	return out


## Рассказывать можно только целые, не испорченные и ещё не известные этой жизни тайны.
static func offers(who: String, opts: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if Head.life < 2 or Head.ink.is_empty() or Head.ink.visits.has(who):
		return result
	for i: int in range(Head.facts.size() - 1, -1, -1):
		var fact := Head.facts[i]
		if Head.corrupted.has(fact) or not Knowledge.is_impossible(fact) or ArcData.fact_category(fact) != "secret":
			continue
		if opts.any(func(o: Dictionary) -> bool: return o.get("uses", "") == fact):
			continue
		result.append({"id": PREFIX + fact, "text": "Я знаю кое-что. " + ArcData.fact_text(fact),
				"type": "", "uses": fact, "risky": true, "next": "end"})
	return result
