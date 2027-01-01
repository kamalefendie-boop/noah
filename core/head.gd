extends Node
## Голова Ноя — постоянная память. При смерти не сбрасывается никогда.

## Мысль Ноя от системы мира (только интерфейс): вид — data/thoughts.json → kinds. Сигналы мыслей
## и подъёма — у головы (нижний слой): их шлют системы мира, слушает интерфейс.
signal noah_thought(kind: String, text: String)
## Одноразовый знак для интерфейса. Чтение сохранения не испускает сигнал.
signal sketch_added
## Только для показа подъёма Ноя. Причина известна в момент пробуждения, до конца шага.
signal noah_woke(mode: String, reason: String)
## Облегчение сняло стресс (kind — важный факт, спасение, близость, пакость, месть; amount — сколько).
## Для интерфейса: короткая реакция Ноя (ревью наград R2).
signal relieved_now(kind: String, amount: int)

## Факты журнала по порядку узнавания и сколько их было на начало текущей жизни.
var facts: Array[String] = []
var facts_at_life_start: int = 0
## Смерти: {cause, step, x, y, from, to, new, point, arc, heavy, fresh, stale, rec[, frames]}. frames — пути
## к стоп-кадрам показа смерти глазами Ноя (пишет сцена; без графики их нет). point — смерть дала очко
## навыка. from — точка, с которой началась жизнь, to — точка, в которую Ной вернулся. heavy — тяжёлая
## причина; fresh — с прошлой смерти Ной увидел новое (факт или news); stale — повторная без нового,
## стоила вдвое; rec — номер записи этой жизни в recordings[from] (-1 — записи нет).
## Запись срыва (Development._apply_breakdown): cause — BREAKDOWN, без места (x, y = -1), voluntary — добровольный;
## на новизну причин (has_died_of) она не влияет. У старых записей может быть real_cause.
var deaths: Array[Dictionary] = []
## Системы видимости и диалогов сами обращаются к Head. Загружаем их наблюдателя
## после инициализации автозагрузок, чтобы не замыкать зависимости скриптов при выходе.
var life_pages: GDScript:
	get:
		if life_pages == null:
			life_pages = load("res://core/life_memory.gd")
		return life_pages
var ink: Dictionary = {}
var previous_ink: Dictionary = {}
## Причина записи срыва (deaths.json → breakdown): словами Ноя в списке смертей — она.
const BREAKDOWN: String = "breakdown"
## Новое, кроме фактов (раздел 5, «Смерть», п. 5): сколько раз Ной видел то, чего раньше не видел, —
## план или реакцию бойца, ход боя, до которого не доживал, фразу, сложенную из обрывков
## (цепочки журнала — когда появятся). news_at_life_start — сколько было в начале жизни.
var news: int = 0
var news_at_life_start: int = 0
## «В этот раз — дальше» (раздел 16; ревью наград R7): сколько раз Ной дожил в бою до нового хода или
## увидел новую цепочку; further_at_life_start — сколько было в начале жизни.
var further: int = 0
var further_at_life_start: int = 0
## Дальше какого хода Ной доживал в каждом бою: код боя -> номер хода.
var combat_turns: Dictionary = {}
var stress: int = 0
## Что уже сняло стресс в этой арке («fact:код», «event:код»): каждое — один раз за арку.
var relieved: Array[String] = []
## Обиды Ноя на людей (раздел 5, «Обиды и месть»): код -> ["mortal"] (убивал Ноя) и/или ["petty"]
## (ударил, высмеял). Мир их не помнит, Ной помнит.
var grudges: Dictionary = {}
## Жестокость: сколько раз Ной убил человека (читает эпилог). Не откатывается.
var cruelty: int = 0
## Была большая месть: после неё близость больше не снимает стресс.
var avenged: bool = false
## Жестокие реплики (раздел 8): кому Ной сказал жестокое в этой арке — код -> true. Близость с ним
## до конца арки не снимает стресс. Сбрасывается в archive_arc.
var cruel_to: Dictionary = {}
## Дела людей, которые Ной видел в этой арке, во всех жизнях (#279): «о_ком.поступок» -> true.
## Рассказать о том, чего в этой жизни не видел, — невозможное знание. Сбрасывается в archive_arc.
var seen_deeds: Dictionary = {}
## Сколько секунд игрок провёл в игре за это прохождение (#333; только показ в главном меню).
var play_seconds: int = 0
## Высшая достигнутая стадия стресса (индекс в stress.json → stages; ревью избыточности B6): шрам
## остаётся, даже если стало легче — стресс может опуститься ниже начала этой стадии. -1 — не считали
## (старое сохранение: берётся по стрессу).
var top_stage: int = -1
## Поступки (раздел 5, «Поступки»): первый раз каждого вида, по порядку. Без счётчика, не
## откатывается; эпилог читает условием deed:, страница «Ной» — словами Ноя (deeds.json).
var deeds: Array[String] = []
## Поручения, которые Ной уже делал в этой арке (вид поручения, errands.json → kind):
## их можно выполнить на автомате (раздел 10, «Автопоручение»).
var errands_done: Array[String] = []
## Очки навыков (копилка, каркас, раздел 7; #120): копятся в жизни, тратятся на смерти и на пробуждении,
## которое закрепило точку возврата (#695), — по карте на очко.
var skill_points: int = 0
## Сколько очков дала эта арка (потолок — stress.json → points_per_arc; решение автора 17.12, #284).
var arc_points: int = 0
## Противники, из боя с которыми Ной выходил живым за арку (код именного или «kind:вид»): бой с новым — очко.
var fought: Array[String] = []
## Пережитые угрозы за арку: «способ|исполнитель» — каждая пара даёт очко один раз.
var survived: Array[String] = []
## Способы смерти, которые Ной пережил в этой жизни (#120): карты после смерти — и по ним.
var survived_life: Array[String] = []
## Чем грозили новые противники этой жизни — способы смерти (#695): карты на пробуждении — и по ним.
var faced_life: Array[String] = []
## Угрозы, которые уже убивали: какая сейчас рядом и когда Ной был у её места (CloseCalls.IDLE, #562):
## «способ|исполнитель» -> {at, wounds, off, seen, away, was}. С новой жизни — пусто.
var close_calls: Dictionary = {}
var life: int = 1
## Точка возврата (каркас, раздел 3; #117): канонический снимок начала арки (точка ноль) или
## пробуждение этой жизни («w:<шаг>», снимок — в wakes). Двигается только вперёд: при пробуждении
## становится предпоследним пробуждением. В прологе до первой точки — пусто.
var current_point: String = ""
## Снимки пробуждений этой линии жизни (#117): [{id, step, world, head}] по порядку, за последнюю
## неделю игрового времени (точку не выбрасывают). Возврат — в current_point; после возврата
## пробуждения позже точки (они из погибшей линии) выбрасываются. head — голова на миг пробуждения
## без wakes и recordings (для срыва с откатом памяти, #118).
var wakes: Array = []
## Уже показанные фокусы пролога. Как и другие воспоминания, переживают смерть.
var prologue_seen: Array[String] = []
## Записи ввода всех жизней с каждой точки возврата: код точки -> [запись Recorder, ...] по порядку
## («Повторить путь», раздел 5).
var recordings: Dictionary = {}
## Навыки: код -> ступень (1–3). Открытых глаголов больше нет: всё доступно сразу (раздел 14;
## ревью избыточности B12 — открытие по жизням вырезано).
var skills: Dictionary = {}
## Навыки, которые Ной видел лицом в раздаче или взял вслепую.
var seen_skills: Array[String] = []
## Раздача трёх карт после смерти (раздел 16, «Три карты»): [{skill, closed, blot}].
## Не пусто — выбор ещё не сделан; загрузка посреди выбора показывает те же карты.
var skill_deal: Array[Dictionary] = []
## Карты на столе — от пробуждения, а не от смерти (#695): в шапке нет слов о смерти.
var wake_deal: bool = false
## Шрамы смерти (коды из stress.json): получены, когда Ной впервые дошёл до стадии.
var scars: Array[String] = []
## Порядок открытия зацепок (для «свежие сверху»): код -> номер.
var lead_order: Dictionary = {}
## Обрывки подслушанных реплик: код реплики -> [номера услышанных частей].
var fragments: Dictionary = {}
## Какой обрывок уже слышал издали: код реплики -> [номер жизни, номер части].
var fragment_lives: Dictionary = {}
## Записи журнала, которые память исказила при высоком стрессе: код факта -> true.
var corrupted: Dictionary = {}
## В скольких разных жизнях Ной узнал факт: код -> [сколько жизней, номер последней (total_lives)].
## Узнанное в третьей жизни не портится и переживает срыв (FIRM_LIVES); вторая и третья — новое для цены
## застоя («стало твёрже», раздел 5, «Смерть», п. 5).
var fact_lives: Dictionary = {}
## Проверенные догадки: код догадки -> «confirmed» (обвёл) или «refuted» (зачеркнул).
var guess_marks: Dictionary = {}
## Цепочки журнала (раздел 11): списки звеньев «a:действие» / «e:событие» от первого к последнему.
var chains: Array = []
## «Откуда знаешь?»: что Ной в прошлый раз ответил этому человеку и чем кончилось.
## Код человека -> {answer: код ответа, result: believed | disbelieved}.
var how_answers: Dictionary = {}
## Первый предел стресса пройден (срыв был).
var cracked: bool = false
## Срыв ждёт выбора глубины (#118): {near, far — коды точек, voluntary}; пусто — не ждёт.
var breakdown_choice: Dictionary = {}
## Забытое при срыве (#118): факты, которых нет в памяти той точки, — журнал показывает их размытыми.
## Узнал снова — запись возвращается, но новым это не считается (очка не даёт).
var forgotten: Array[String] = []
## Память на миг точки ноль (начало арки после пролога) — откат памяти при срыве до неё (#118).
var zero_head: Dictionary = {}
## Точка ноль этой арки (#226): пробуждение этой жизни в конце пролога (мир игрока); пусто — каноническая
## первая точка (у арки нет пролога или пролог ещё идёт). Читать — zero().
var zero_point: String = ""
## Голова на начало арки целиком (без пробуждений и записей жизней) — «Начать арку заново» (#119).
var arc_start: Dictionary = {}
## Черты людей, которые Ной знает (#124): человек или вид безымянных -> {черта или routine -> 1 слух, 2 видел}.
var faces: Dictionary = {}
## Что игрок уже видел на странице «Люди» (#249): та же форма, что faces, — уровни на момент последнего
## показа страницы. Только показ: перо у портрета и «Новое» на карточке; мир не читает.
var faces_shown: Dictionary = {}
## Записи распорядка, в которых Ной видел человека за арку (#124): кто -> [номер записи].
var routine_seen: Dictionary = {}
## Смерти людей, которые Ной видел (или видел тело) в этой арке (#141): [{who, step, by}].
var deaths_seen: Array[Dictionary] = []
## Прозвища безымянных, которые Ной им дал (#125): вид или «kind:вид» -> прозвище.
var nicknames: Dictionary = {}
## Засчитанные спасения этой арки (#141): «кто:шаг» — раз за арку.
var rescued: Array[String] = []
## Флешбек при возврате ещё не показан (раздел 5, «Подача смерти и возврата»): ставит смерть, когда
## сцена показывает смерти (LoopManager.present_deaths), снимает сцена, показав флешбек. Закрыли игру
## посреди показа — при загрузке флешбек доигрывается.
var flashback_pending: bool = false
## Память боя по бойцам: код боя -> {боец -> {план -> сколько раз Ной видел, как он его выполнял}}.
var combat_memory: Dictionary = {}
## Последние замеченные укрытия по бою и противнику, отдельно от планов.
var bush_memory: Dictionary = {}
## «Увидел — знаю»: вид оружия (reach / heavy / light) -> сколько раз Ной видел его реакцию.
var reactions_seen: Dictionary = {}
## Услышанные реплики разговоров (для «пропуска знакомого»): ключ -> true.
var heard: Dictionary = {}
## Голова изменилась с прошлого сохранения.
var dirty: bool = false

## --- прохождение целиком (раздел 5, «Исходы, пути и наследие», «Реиграбельность») ---
## Арка, которая идёт сейчас (код из data/arcs.json).
var arc: String = ""
## Варианты мира этого прохождения: переменная -> вариант. Выбираются при новой игре.
var variants: Dictionary = {}
## Зерно прохождения: варианты мира и броски «раз за прохождение» (кто из доносчиц когда
## закладывает). Задаётся при новой игре и при переходе к следующей арке.
var playthrough_seed: int = 0
## Наследие закрытых арок: строки «арка:что» (arc1:outcome=x, arc1:out:who=dead, arc1:flag:x).
var legacy: Array[String] = []
## Копия памяти дара на начало прохождения: строки «арка:outcome=x». Внутри прохождения не меняется.
var gift: Array[String] = []
## Летопись: записи закрытых арок {arc, outcome, epilogue, lives, deaths, stage, facts}.
var chronicle: Array[Dictionary] = []
## Сколько жизней прожито за всю игру (life — только в текущей арке).
var total_lives: int = 1


func reset() -> void:
	new_game(0, "")


## Новая игра: чистая голова, зерно потока головы задаётся один раз.
func new_game(head_seed: int, first_point: String) -> void:
	facts.clear()
	facts_at_life_start = 0
	news = 0
	news_at_life_start = 0
	further = 0
	further_at_life_start = 0
	combat_turns = {}
	ink = {}
	previous_ink = {}
	deaths.clear()
	stress = 0
	relieved.clear()
	errands_done.clear()
	grudges = {}
	cruelty = 0
	avenged = false
	cruel_to = {}
	seen_deeds = {}
	play_seconds = 0
	top_stage = -1
	deeds.clear()
	skill_points = 0
	arc_points = 0
	fought.clear()
	survived.clear()
	forget_life()
	close_calls = {}
	life = 1
	current_point = first_point
	prologue_seen.clear()
	wakes = []
	recordings = {}
	skills = {}
	seen_skills.clear()
	wake_deal = false
	skill_deal.clear()
	scars.clear()
	lead_order = {}
	fragments = {}
	fragment_lives = {}
	corrupted = {}
	fact_lives = {}
	guess_marks = {}
	chains = []
	how_answers = {}
	cracked = false
	breakdown_choice = {}
	forgotten.clear()
	zero_head = {}
	zero_point = ""
	playthrough_seed = 0  # зерно прохождения задаёт тот, кто начинает игру (аудит 17.12, К4)
	arc_start = {}
	deaths_seen.clear()
	rescued.clear()
	nicknames = {}
	faces = {}
	faces_shown = {}
	routine_seen = {}
	flashback_pending = false
	combat_memory = {}
	bush_memory = {}
	reactions_seen = {}
	heard = {}
	dirty = false
	arc = ArcData.arc_id()
	variants = {}
	legacy.clear()
	gift.clear()
	chronicle.clear()
	total_lives = 1
	Rng.head.seed = head_seed
	if first_point != "":
		zero_head = snapshot_for_wake()  # память точки ноль — пустая: срыв до неё забывает всё (#118)


## Арка закрыта: знания этой арки уходят в летопись (запись уже в chronicle), номер жизни
## начинается заново, отметки «уже снимало стресс» сбрасываются, стресс немного снимается. Навыки, глаголы, очки,
## трещина и список смертей остаются: новизна смерти считается по всей игре.
func archive_arc(relief: int) -> void:
	ink = {}
	previous_ink = {}
	facts.clear()
	facts_at_life_start = 0
	news_at_life_start = news
	further_at_life_start = further
	combat_turns = {}
	lead_order = {}
	fragments = {}
	fragment_lives = {}
	corrupted = {}
	fact_lives = {}
	guess_marks = {}
	chains = []
	how_answers = {}
	cruel_to = {}
	seen_deeds = {}
	heard = {}
	recordings = {}
	combat_memory = {}
	bush_memory = {}
	reactions_seen = {}
	wakes = []
	deaths_seen.clear()
	rescued.clear()
	nicknames = {}
	faces = {}
	faces_shown = {}
	routine_seen = {}
	arc_points = 0
	fought.clear()
	survived.clear()
	forget_life()
	close_calls = {}
	life = 1
	relieved.clear()
	errands_done.clear()
	stress = maxi(0, stress - relief)
	current_point = ""
	prologue_seen.clear()
	dirty = true


## Новая жизнь: что Ной пережил и кого встретил — с нуля.
func forget_life() -> void:
	survived_life.clear()
	faced_life.clear()


## Ной увидел новое (не факт): план или реакцию бойца (первый, второй или третий раз), новый ход боя,
## сложенную фразу, цепочку, факт во второй или третьей жизни, проверенную догадку.
## В шаге смерти (после отметки die) — ничего: момент смерти нового не даёт (аудит 11.12, К5).
func note_new() -> void:
	if DeathMark.pending():
		return
	news += 1
	dirty = true


## С начала жизни (с прошлой смерти) в голове прибавилось новое: факт или news.
func saw_new_this_life() -> bool:
	return facts.size() > facts_at_life_start or news > news_at_life_start


## Цепочка из звеньев ids: новая или длиннее известной — запомнить, это новое. Уже известная
## (или её начало) — ничего. Вернёт true, если цепочка новая. В шаге смерти — ничего (К5).
func add_chain(ids: Array) -> bool:
	if DeathMark.pending():
		return false
	life_pages.observe_chain(ids)
	for i: int in range(chains.size()):
		var known: Array = chains[i]
		if _starts_with(known, ids):
			return false
		if _starts_with(ids, known):
			chains[i] = ids.duplicate()
			note_new()
			further += 1
			return true
	chains.append(ids.duplicate())
	note_new()
	further += 1
	return true


static func _starts_with(list: Array, head: Array) -> bool:
	if head.size() > list.size():
		return false
	for i: int in range(head.size()):
		if str(list[i]) != str(head[i]):
			return false
	return true


## В скольких разных жизнях Ной узнал этот факт.
func fact_life_count(id: String) -> int:
	return int((fact_lives.get(id, [0, -1]) as Array)[0])


## Узнанное в стольких разных жизнях — твёрдое: не портится на стадии «на грани» и переживает срыв (#696).
const FIRM_LIVES: int = 3


func is_firm(id: String) -> bool:
	return fact_life_count(id) >= FIRM_LIVES


## Оставить у точки одну запись — последнюю, которую есть что повторить (Replay.keep_all_lives —
## все). Номера записей в смертях (rec) правятся: оставшаяся — 0, выброшенные — -1. Вернёт номер
## последней добавленной записи после чистки (-1 — её не оставили).
## Пробуждение по коду (пусто — нет такого).
func wake_record(id: String) -> Dictionary:
	for w: Variant in wakes:
		if str((w as Dictionary)["id"]) == id:
			return w
	return {}


## Голова на миг пробуждения: всё, кроме самих пробуждений и записей жизней (#117, для #118).
func snapshot_for_wake() -> Dictionary:
	var d: Dictionary = to_dict()
	d.erase("wakes")
	d.erase("recordings")
	d.erase("zero_head")
	d.erase("arc_start")
	return as_saved(d)


## Ной видел эту смерть (или тело) — #141.
func saw_death_of(who: String, step: int) -> bool:
	for d: Dictionary in deaths_seen:
		if d["who"] == who and int(d["step"]) == step:
			return true
	return false


func note_death_seen(who: String, step: int, by: String) -> void:
	if DeathMark.pending():
		return
	life_pages.saw_loss(who,step)
	if saw_death_of(who,step):
		return
	deaths_seen.append({"who": who, "step": step, "by": by})
	dirty = true


## Голова на начало арки (#119): как snapshot_for_wake, но с памятью точки ноль.
## Точка ноль арки: пробуждение этой жизни после пролога, иначе каноническая первая точка (#226).
func zero() -> String:
	return zero_point if zero_point != "" else ArcData.first_point_id()


func start_of_arc() -> Dictionary:
	var d: Dictionary = to_dict()
	d.erase("wakes")
	d.erase("recordings")
	d.erase("arc_start")
	return as_saved(d)


## Как после записи и чтения файла (числа — float): снимок в голове одинаков до и после загрузки.
static func as_saved(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


## Ключи памяти Ноя (#118): при срыве откатываются к точке, кроме твёрдых фактов (#696); навыки, очки, стресс, шрамы, трещина,
## смерти, обиды, поступки и жестокость остаются.
const MEMORY_KEYS: Array[String] = ["ink", "previous_ink", "facts", "lead_order", "fragments", "fragment_lives", "corrupted",
		"fact_lives", "guess_marks", "chains", "how_answers", "heard", "combat_memory", "reactions_seen",
		"combat_turns", "bush_memory", "errands_done", "faces", "routine_seen"]


## Откатить память к снимку головы точки (snapshot_for_wake или zero_head). Забытые факты — в forgotten.
## Твёрдое (is_firm) остаётся: факт, счёт жизней и пометка в журнале (#696).
func restore_memory(snapshot: Dictionary) -> void:
	var kept: Array = snapshot.get("facts", [])
	var firm: Array[String] = facts.filter(is_firm)
	for f: String in facts:
		if not kept.has(f) and not firm.has(f) and not forgotten.has(f):
			forgotten.append(f)
	var d: Dictionary = to_dict()
	for key: String in MEMORY_KEYS:
		if snapshot.has(key):
			d[key] = (snapshot[key] as Variant)
		elif d[key] is Array:
			d[key] = []  # в той точке этого ещё не было
		else:
			d[key] = {}
	for key: String in ["facts", "fact_lives", "corrupted", "guess_marks"]:
		d[key] = d[key].duplicate(true)  # снимок пробуждения не трогаем: к нему ещё вернутся
	for f: String in firm:
		if not (d["facts"] as Array).has(f):
			(d["facts"] as Array).append(f)
		d["fact_lives"][f] = fact_lives[f]
		(d["corrupted"] as Dictionary).erase(f)
		if guess_marks.has(f):
			d["guess_marks"][f] = guess_marks[f]
	from_dict(d)
	for f: String in facts:
		forgotten.erase(f)
	facts_at_life_start = facts.size()
	news_at_life_start = news


## Записи жизней с этой точки.
func records_for(point: String) -> Array:
	return recordings.get(point, [])


## Ной умирал от этой причины сам. Записи срыва не в счёт: сидящий Ной этой смерти не прожил
## (аудит 11.12, М3: иначе первая настоящая смерть от неё — повторная, без очка и карт).
func has_died_of(cause: String) -> bool:
	for d: Dictionary in deaths:
		if d["cause"] == cause and not is_breakdown(d):
			return true
	return false


## Способ записи смерти; у записей до #116 — код причины.
static func death_way_of(d: Dictionary) -> String:
	return str(d["way"]) if d.has("way") else ArcData.death_way(str(d.get("cause", "")))


## Исполнитель записи смерти; у записей до #116 — запасной killer причины или «неизвестный».
static func death_by_of(d: Dictionary) -> String:
	if d.has("by"):
		return str(d["by"])
	var killer: String = ArcData.death_killer(str(d.get("cause", "")))
	return killer if killer != "" else StateSchema.UNKNOWN_EXECUTOR


## Ной уже умирал так: тот же способ, тот же исполнитель (каркас, раздел 2; #116). Срыв не считается.
func has_died_by(way: String, by: String) -> bool:
	for d: Dictionary in deaths:
		if death_way_of(d) == way and death_by_of(d) == by and not is_breakdown(d):
			return true
	return false


## Ной умирал этим способом (death:способ) или этой парой (death:способ:исполнитель), или этой
## причиной (старые данные). Для условий и зацепок.
func has_died_matching(key: String) -> bool:
	for d: Dictionary in deaths:
		if is_breakdown(d):
			continue
		var way: String = death_way_of(d)
		if key == str(d["cause"]) or key == way or key == way + ":" + death_by_of(d):
			return true
	return false


static func is_breakdown(d: Dictionary) -> bool:
	return str(d.get("cause", "")) == BREAKDOWN


## Метка остаётся с прохождением, даже если Ной потом снизил стресс.
func beyond_limit() -> bool:
	for death: Dictionary in deaths:
		if death.get("second_limit", false):
			return true
	return false


## Последняя настоящая смерть (не запись срыва) или {} — для пометок после возврата и лога.
func last_death() -> Dictionary:
	for i: int in range(deaths.size() - 1, -1, -1):
		if not is_breakdown(deaths[i]):
			return deaths[i]
	return {}


func skill_rank(skill: String) -> int:
	return int(skills.get(skill, 0))


func note_skill(skill: String) -> void:
	if not seen_skills.has(skill):
		seen_skills.append(skill)
		dirty = true


func to_dict() -> Dictionary:
	var facts_out: Array = []
	for f: String in facts:
		facts_out.append(f)
	var deaths_out: Array = []
	for d: Dictionary in deaths:
		deaths_out.append(d.duplicate(true))
	var deal_out: Array = []
	for c: Dictionary in skill_deal:
		deal_out.append(c.duplicate())
	return {
		"facts": facts_out,
		"facts_at_life_start": facts_at_life_start,
		"news": news,
		"news_at_life_start": news_at_life_start,
		"further": further,
		"further_at_life_start": further_at_life_start,
		"combat_turns": combat_turns.duplicate(true),
		"deaths": deaths_out,
		"ink": ink.duplicate(true), "previous_ink": previous_ink.duplicate(true),
		"stress": stress,
		"relieved": _plain(relieved),
		"errands_done": _plain(errands_done),
		"grudges": grudges.duplicate(true),
		"cruelty": cruelty,
		"avenged": avenged,
		"cruel_to": cruel_to.duplicate(),
		"seen_deeds": seen_deeds.duplicate(),
		"play_seconds": play_seconds,
		"top_stage": top_stage,
		"deeds": deeds.duplicate(),
		"skill_points": skill_points,
		"arc_points": arc_points,
		"fought": _plain(fought),
		"survived": _plain(survived),
		"survived_life": _plain(survived_life),
		"faced_life": _plain(faced_life),
		"close_calls": close_calls.duplicate(true),
		"life": life,
		"current_point": current_point,
		"prologue_seen": _plain(prologue_seen),
		"wakes": wakes.duplicate(true),
		"recordings": recordings.duplicate(true),
		"skills": skills.duplicate(true),
		"seen_skills": _plain(seen_skills),
		"skill_deal": deal_out,
		"wake_deal": wake_deal,
		"scars": _plain(scars),
		"lead_order": lead_order.duplicate(true),
		"fragments": fragments.duplicate(true),
		"fragment_lives": fragment_lives.duplicate(true),
		"corrupted": corrupted.duplicate(true),
		"fact_lives": fact_lives.duplicate(true),
		"guess_marks": guess_marks.duplicate(true),
		"chains": chains.duplicate(true),
		"how_answers": how_answers.duplicate(true),
		"cracked": cracked,
		"breakdown_choice": breakdown_choice.duplicate(true),
		"forgotten": _plain(forgotten),
		"zero_head": zero_head.duplicate(true),
		"zero_point": zero_point,
		"arc_start": arc_start.duplicate(true),
		"deaths_seen": deaths_seen.duplicate(true),
		"rescued": _plain(rescued),
		"nicknames": nicknames.duplicate(),
		"faces": faces.duplicate(true),
		"faces_shown": faces_shown.duplicate(true),
		"routine_seen": routine_seen.duplicate(true),
		"flashback_pending": flashback_pending,
		"combat_memory": combat_memory.duplicate(true),
		"bush_memory": bush_memory.duplicate(true),
		"reactions_seen": reactions_seen.duplicate(true),
		"heard": heard.duplicate(true),
		"rng_head": Rng.dump(Rng.head),
		"arc": arc,
		"variants": variants.duplicate(true),
		"playthrough_seed": str(playthrough_seed),
		"legacy": _plain(legacy),
		"gift": _plain(gift),
		"chronicle": chronicle.duplicate(true),
		"total_lives": total_lives,
	}


func from_dict(d: Dictionary) -> void:
	facts.clear()
	for f: Variant in d.get("facts", []):
		facts.append(str(f))
	facts_at_life_start = int(d.get("facts_at_life_start", 0))
	news = int(d.get("news", 0))
	news_at_life_start = int(d.get("news_at_life_start", news))
	further = int(d.get("further", 0))
	further_at_life_start = int(d.get("further_at_life_start", further))
	combat_turns = {}
	var src_ct: Dictionary = d.get("combat_turns", {})
	for key: Variant in src_ct:
		combat_turns[str(key)] = int(src_ct[key])
	ink = life_pages.read_page(d.get("ink", {}))
	previous_ink = life_pages.read_page(d.get("previous_ink", {}))
	deaths.clear()
	for e: Variant in d.get("deaths", []):
		var src: Dictionary = e
		var death: Dictionary = {
			"cause": str(src["cause"]),
			"step": int(src["step"]),
			"x": int(src["x"]),
			"y": int(src["y"]),
			"from": str(src["from"]),
			"to": str(src["to"]),
			"new": bool(src["new"]),
			"point": bool(src.get("point", false)),
			"arc": str(src.get("arc", "")),
			"heavy": bool(src.get("heavy", false)),
			"fresh": bool(src.get("fresh", true)),
			"stale": bool(src.get("stale", false)),
			"further": bool(src.get("further", false)),
			"rec": int(src.get("rec", -1)),
		}
		if src.has("way"):
			death["way"] = str(src["way"])  # пара «способ + исполнитель» (#116); у старых записей нет
		if src.has("by"):
			death["by"] = str(src["by"])
		if src.has("real_cause"):
			death["real_cause"] = str(src["real_cause"])  # старая запись срыва «Ной сидит»
		if src.has("voluntary"):
			death["voluntary"] = bool(src["voluntary"])  # запись срыва: добровольный
		if src.get("second_limit", false):
			death["second_limit"] = true
		if src.has("chain"):
			var chain: Array = []
			for l: Variant in src["chain"]:
				chain.append((l as Array).map(func(part: Variant) -> String: return str(part)))
			death["chain"] = chain  # строка-цепочка причины (#121): [[вид, кто, за что — если известно]]
		if src.has("dir"):
			death["dir"] = int(src["dir"])  # тень на месте смерти (#386): куда смотрел; у старых записей нет
		if src.has("hit"):
			var hit: Array = []
			for c: Variant in src["hit"]:
				hit.append(int(c))
			death["hit"] = hit  # откуда пришёл удар: падение назад или вперёд (#386)
		if src.has("frames"):
			var frames: Array = []
			for p: Variant in src["frames"]:
				frames.append(str(p))
			death["frames"] = frames  # стоп-кадры показа смерти: пути к кадрам (user://deaths/…)
		if e.has("leaf"):
			death["leaf"] = life_pages.restore_card(e.leaf)
		deaths.append(death)
	stress = int(d.get("stress", 0))
	relieved.clear()
	for r: Variant in d.get("relieved", []):
		relieved.append(str(r))
	errands_done.clear()
	for r: Variant in d.get("errands_done", []):
		errands_done.append(str(r))
	grudges = {}
	var src_gr: Dictionary = d.get("grudges", {})
	for key: Variant in src_gr:
		var kinds: Array = []
		for k: Variant in src_gr[key]:
			kinds.append(str(k))
		grudges[str(key)] = kinds
	cruelty = int(d.get("cruelty", 0))
	avenged = bool(d.get("avenged", false))
	cruel_to = {}
	var src_cr: Dictionary = d.get("cruel_to", {})
	for key: Variant in src_cr:
		cruel_to[str(key)] = true
	seen_deeds = {}
	for key: Variant in d.get("seen_deeds", {}):
		seen_deeds[str(key)] = true
	var played: Variant = d.get("play_seconds", 0)
	play_seconds = maxi(0, int(played)) if (played is int or played is float) else 0
	top_stage = int(d.get("top_stage", -1))
	deeds.clear()
	for k: Variant in d.get("deeds", []):
		deeds.append(str(k))
	skill_points = int(d.get("skill_points", 0))
	arc_points = int(d.get("arc_points", 0))
	fought.clear()
	for e: Variant in d.get("fought", []):
		fought.append(str(e))
	survived.clear()
	for e: Variant in d.get("survived", []):
		survived.append(str(e))
	survived_life.clear()
	for e: Variant in d.get("survived_life", []):
		survived_life.append(str(e))
	faced_life.clear()
	for e: Variant in d.get("faced_life", []):
		faced_life.append(str(e))
	close_calls = {}
	for k: Variant in d.get("close_calls", {}):
		var cc: Dictionary = d["close_calls"][k]
		close_calls[str(k)] = {"at": int(cc["at"]), "wounds": int(cc["wounds"]), "off": int(cc["off"]),
				"seen": bool(cc["seen"]), "away": str(cc["away"]), "was": {}}
		for id: Variant in cc["was"]:
			close_calls[str(k)]["was"][str(id)] = int(cc["was"][id])
	life = int(d.get("life", 1))
	current_point = str(d.get("current_point", ""))
	prologue_seen.clear()
	for id: Variant in d.get("prologue_seen", []):
		prologue_seen.append(str(id))
	wakes = []
	for w: Variant in d.get("wakes", []):
		var wd: Dictionary = w
		wakes.append({"id": str(wd["id"]), "step": int(wd["step"]), "world": wd["world"], "head": wd.get("head", {})})
	recordings = {}
	var src_rec: Dictionary = d.get("recordings", {})
	for key: Variant in src_rec:
		# Старый формат — одна запись на точку.
		var list: Array = src_rec[key] if src_rec[key] is Array else [src_rec[key]]
		var recs: Array = []
		for r: Variant in list:
			recs.append(StateSchema.life_record(r))
		recordings[str(key)] = recs
	skills = {}
	var src_sk: Dictionary = d.get("skills", {})
	for key: Variant in src_sk:
		skills[str(key)] = int(src_sk[key])
	seen_skills.clear()
	for skill: Variant in d.get("seen_skills", []):
		note_skill(str(skill))
	wake_deal = bool(d.get("wake_deal", false))
	skill_deal.clear()
	for c: Variant in d.get("skill_deal", []):
		var card: Dictionary = c
		skill_deal.append({"skill": str(card["skill"]), "closed": bool(card["closed"]), "blot": bool(card["blot"])})
		if not bool(card["closed"]):
			note_skill(str(card["skill"]))  # открытая раздача из старого сохранения
	scars.clear()
	for e: Variant in d.get("scars", []):
		scars.append(str(e))
	lead_order = {}
	var src_lo: Dictionary = d.get("lead_order", {})
	for key: Variant in src_lo:
		lead_order[str(key)] = int(src_lo[key])
	fragments = {}
	var src_fr: Dictionary = d.get("fragments", {})
	for key: Variant in src_fr:
		var parts: Array = []
		for p: Variant in src_fr[key]:
			parts.append(int(p))
		fragments[str(key)] = parts
	fragment_lives = {}
	var src_lives: Dictionary = d.get("fragment_lives", {})
	for key: Variant in src_lives:
		var entry: Array = src_lives[key]
		fragment_lives[str(key)] = [int(entry[0]), int(entry[1])]
	corrupted = {}
	var src_co: Dictionary = d.get("corrupted", {})
	for key: Variant in src_co:
		corrupted[str(key)] = bool(src_co[key])
	fact_lives = {}
	var src_fl: Dictionary = d.get("fact_lives", {})
	for key: Variant in src_fl:
		var fl: Array = src_fl[key]
		fact_lives[str(key)] = [int(fl[0]), int(fl[1])]
	guess_marks = {}
	var src_gm: Dictionary = d.get("guess_marks", {})
	for key: Variant in src_gm:
		guess_marks[str(key)] = str(src_gm[key])
	chains = []
	for c: Variant in d.get("chains", []):
		var ids: Array = []
		for e: Variant in c:
			ids.append(str(e))
		chains.append(ids)
	how_answers = {}
	var src_ha: Dictionary = d.get("how_answers", {})
	for key: Variant in src_ha:
		var ha: Dictionary = src_ha[key]
		how_answers[str(key)] = {"answer": str(ha.get("answer", "")), "result": str(ha.get("result", ""))}
	cracked = bool(d.get("cracked", false))
	breakdown_choice = {}
	var src_choice: Dictionary = d.get("breakdown_choice", {})
	for k: Variant in src_choice:
		if str(k) == "voluntary":
			breakdown_choice[str(k)] = bool(src_choice[k])
		else:
			breakdown_choice[str(k)] = str(src_choice[k])
	forgotten.clear()
	for f: Variant in d.get("forgotten", []):
		forgotten.append(str(f))
	zero_head = d.get("zero_head", {})
	zero_point = str(d.get("zero_point", ""))
	arc_start = d.get("arc_start", {})
	deaths_seen.clear()
	for e: Variant in d.get("deaths_seen", []):
		var ds: Dictionary = e
		deaths_seen.append({"who": str(ds["who"]), "step": int(ds["step"]), "by": str(ds.get("by", ""))})
	rescued.clear()
	for e: Variant in d.get("rescued", []):
		rescued.append(str(e))
	nicknames = {}
	var src_nick: Dictionary = d.get("nicknames", {})
	for k: Variant in src_nick:
		nicknames[str(k)] = str(src_nick[k])
	faces = {}
	var src_faces: Dictionary = d.get("faces", {})
	for subject: Variant in src_faces:
		var known: Dictionary = {}
		for t: Variant in src_faces[subject]:
			known[str(t)] = int(src_faces[subject][t])
		faces[str(subject)] = known
	faces_shown = {}
	var src_shown: Dictionary = d.get("faces_shown", {})
	for subject: Variant in src_shown:
		var shown: Dictionary = {}
		for t2: Variant in src_shown[subject]:
			shown[str(t2)] = int(src_shown[subject][t2])
		faces_shown[str(subject)] = shown
	routine_seen = {}
	var src_rs: Dictionary = d.get("routine_seen", {})
	for subject: Variant in src_rs:
		var entries: Array = []
		for e: Variant in src_rs[subject]:
			entries.append(int(e))
		routine_seen[str(subject)] = entries
	flashback_pending = bool(d.get("flashback_pending", false))
	combat_memory = CombatSchema.memory(d.get("combat_memory", {}))
	bush_memory = {}
	var memories: Dictionary = d.get("bush_memory", {})
	for key: String in memories:
		var m: Dictionary = memories[key]
		if m.has_all(["battle","uid","x","y","dir","life","kind"]):
			bush_memory[key] = {"battle":str(m.battle),"uid":str(m.uid),"x":int(m.x),"y":int(m.y),
					"dir":posmod(int(m.dir),8),"life":int(m.life),"kind":str(m.kind),"ai":str(m.get("ai","")),"grid":int(m.get("grid",2))}
	reactions_seen = CombatSchema.reactions(d.get("reactions_seen", {}))
	heard = {}
	var src_heard: Dictionary = d.get("heard", {})
	for key: Variant in src_heard:
		heard[str(key)] = true
	arc = str(d.get("arc", ""))
	playthrough_seed = int(str(d.get("playthrough_seed", "0")))
	variants = {}
	var src_var: Dictionary = d.get("variants", {})
	for key: Variant in src_var:
		variants[str(key)] = str(src_var[key])
	legacy.clear()
	for e: Variant in d.get("legacy", []):
		legacy.append(str(e))
	gift.clear()
	for e: Variant in d.get("gift", []):
		gift.append(str(e))
	chronicle.clear()
	for e: Variant in d.get("chronicle", []):
		chronicle.append(StateSchema.chronicle_record(e))
	total_lives = int(d.get("total_lives", life))
	dirty = false
	Rng.load_into(Rng.head, d.get("rng_head", {"seed": "0"}))


## Копия списка строк для JSON (не ссылка на сам список).
static func _plain(list: Array[String]) -> Array:
	var out: Array = []
	for e: String in list:
		out.append(e)
	return out


## Поступок вида kind: записать, если такого ещё не было (раздел 5, «Поступки»). В шаге смерти —
## ничего: мир откатится, поступка не было (К5).
func note_deed(kind: String) -> void:
	if kind != "" and not deeds.has(kind) and not DeathMark.pending():
		deeds.append(kind)
		dirty = true
