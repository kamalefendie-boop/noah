class_name Systems
## Реестр систем мира (решение автора 17.12; находка К1 аудита 17.12 — каждая система правила 7–8
## общих файлов). Здесь — порядок, в котором World читает данные арки и вызывает системы в шаге
## и раз в игровую минуту. Новая система — строка в нужном списке, world.gd не трогается.
## Порядок шага — часть детерминизма: перестановка меняет мир (тест 2 и пути это поймают).
## Подпись у всех одна: чтение данных — (errors), шаг и минута — (s). Где у системы своя подпись,
## строка оборачивает её вызов.

## Слова языка условий: каждая строка регистрирует свои слова в Rules (реестр систем, шаг 3; #235).
## Зовёт World при создании — раньше данных и инструментов без графики.
static func register_words() -> void:
	RuleWords.register()  # слова, которые проводит RuleWords (исполнитель — в системе)
	Relations.register_words()  # trust, fear, seen
	Roles.register_words()  # role, unrest, order
	Designs.register_words()  # plan
	Gossip.register_words()  # did, knows_of (#279)
	Perception.register_words()  # hands (#438)
	Witnesses.register_words()  # alarm (#438)
	CloseCalls.register_words()  # peace (#562)
	Offstage.register_words()  # bring (#628)
	Embers.register_words()  # smoke (#637)
	Troubles.register_words()  # noah, fell (#680)


## Чтение и проверка данных арки, по порядку. Перед ними World чистит кэши, строит сетку и зовёт
## сторожа каркаса (Guard).
static func loaders() -> Array[Callable]:
	if _loaders.is_empty():
		_loaders = [
			Tuning.load_arc,  # числа подгонки мира — раньше всех, их читают проверки данных
			Knowledge.load_arc,
			Timeline.load_arc,
			Schedules.load_arc,
			Perception.load_arc,
			Errands.load_arc,
			Actions.load_arc,
			Senses.load_arc,  # после Actions: свет может висеть на предмете окружения
			Combat.load_arc,
			Development.load_arc,
			Dialogues.load_arc,
			Outcomes.load_arc,
			Variants.check_data,
			World.check_start,
			World.check_npcs,
			Prologue.load_arc,
			Responses.load_arc,
			Faces.load_arc,
			Relations.load_arc,
			Gossip.load_arc,  # после Relations: слова о поступках из её списка (#279)
			Forgetting.load_arc,  # после Relations: забывание мелкого (#300)
			Roles.load_arc,
			Designs.load_arc,
			Drama.load_arc,  # после Timeline: куски истории — события
			Occupancy.load_arc,  # слова тех, кому Ной загородил проход (#495)
			Searches.load_arc,  # обыск без поимки (#297): черты, Молва, зоны
			WorldTraces.load_data,
			Hunts.load_arc,  # после Actions: где Ной спит (#620)
			CloseCalls.load_arc,  # после событий и боёв: где Ноя уже могли убить (#562)
			Embers.load_arc,  # тлеющие вещи (#637)
			Troubles.load_arc,  # беды, которые приходят к Ною сами (#680): черты, слова, места, где он спит
		]
	return _loaders


## Системы шага мира, по порядку. Идут после команд игрока, если время не стоит (ход в бою,
## разговор, откуп).
static func on_step() -> Array[Callable]:
	if _steps.is_empty():
		_steps = [
			Timeline.on_step,
			Errands.on_step,
			Schedules.on_step,
			World.follow_step,
			func(s: int) -> void:  # шаг Ноя с правилом «одна клетка — один человек» (#400)
				if Occupancy.noah_may_step(s):
					var from: Vector2i = WorldState.noah_cell()
					World.move_noah_step(s)
					Perception.bush_rustle(from)  # шорох куста: слышат люди мира и враги затихшего боя
					CombatFatigue.bush_rustle(from),
			Body.on_step,
			Actions.on_step,
			World.poison_step,
			Perception.on_step,
			Catches.on_step,
			Searches.on_step,  # обыск без поимки: дошёл до Ноя — окно (#297)
			Occupancy.separate,  # кто оказался на чужой клетке (перенос) — на ближайшую свободную (#400)
			Combat.on_step,
			Dialogues.on_step,
			func(_s: int) -> void: Faces.on_step(),
			Troubles.on_step,  # беда: пока Ной стоит, где велено, с него не спускают глаз (#680)
		]
	return _steps


## Раз в игровую минуту (шаг кратен Clock.STEPS_PER_MINUTE), после систем шага, по порядку.
## После них World проверяет конец арки условием на мир (Outcomes.end_reached).
static func on_minute() -> Array[Callable]:
	if _minutes.is_empty():
		_minutes = [
			func(_s: int) -> void: Relations.on_minute(),  # Молва (#125)
			Forgetting.on_minute,  # Молва забывает мелкое (#300)
			func(_s: int) -> void: Gossip.on_minute(),  # Молва о людях (#279)
			func(_s: int) -> void: Responses.on_minute(),  # отложенные ответы Отклика (#123)
			Relations.influence_minute,  # донесёт, избегает, предупредит
			Roles.on_minute,  # смута: выбыл носитель роли (#126)
			func(_s: int) -> void: Designs.on_minute(),  # замыслы именных: шаг к желанию (#127)
			func(_s: int) -> void: Faces.on_minute(),  # тайны людей из дела и разговора (#591), только голова
			_drama_minute,  # Драматург: план цикла и куски истории (#128)
			func(s: int) -> void: Head.life_pages.sample(s),
			Foresight.on_minute,  # «сейчас скажет» — слышанное в прошлой жизни (#561), только показ
			Searches.on_minute,  # обыск без поимки: кто идёт требовать карманы (#297)
			_hunt_minute,  # донос дошёл: за Ноем послали (#620)
			_trouble_minute,  # беда сама идёт к Ною (#680)
			Orders.on_minute,  # приказ ищет Ноя (#756)
			CloseCalls.on_minute,  # угроза, которая уже убивала, рядом — и мимо (#562), только голова
			Embers.on_minute,  # угли в карманах и на земле гаснут, дым расходится (#637)
		]
	return _minutes


## Драматург в прологе выключен.
static func _drama_minute(s: int) -> void:
	if not (Prologue.enabled and s < Prologue.first_step):
		Drama.on_minute(s)


## Пролог учит, а не ловит: за Ноем не посылают, пока он не кончится.
static func _hunt_minute(s: int) -> void:
	if not (Prologue.enabled and s < Prologue.first_step):
		Hunts.on_minute(s)


## Беды начинаются после пролога.
static func _trouble_minute(s: int) -> void:
	if not (Prologue.enabled and s < Prologue.first_step):
		Troubles.on_minute(s)


# Списки собираются один раз: в них только ссылки на функции, состояния мира здесь нет.
static var _loaders: Array[Callable] = []
static var _steps: Array[Callable] = []
static var _minutes: Array[Callable] = []
