extends Node
## Звук (#334; решение автора 18.12): найденные файлы остаётся только положить.
## assets/sound/<папка>/<событие>.ogg|wav или <событие>_01, _02… — событие по имени файла, варианты
## чередуются по кругу (без случайности мира). Нет файла — событие молчит. Что за события, их шины,
## громкость и пауза между повторами — data/sounds.json. Слушает сигналы игры и ничего в мире не меняет:
## повтор жизни, снимки и пути от звука не зависят.

signal effect_heard(event: String, stream: AudioStream)

const ROOT: String = "res://assets/sound"
const DATA: String = "res://data/sounds.json"
const LEVELS: String = "res://data/sound_levels.json"
const EXTS: Array[String] = ["ogg", "wav", "mp3"]
## Сколько одновременных коротких звуков.
const VOICES: int = 12

## Событие → пути файлов (по имени, по порядку).
var files: Dictionary = {}
var data: Dictionary = {}
## Что сыграно (событие) — для тестов и отчёта; держит последние 64.
var played: Array[String] = []
var _next: Dictionary = {}
var _last_ms: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
## Звуки с места в мире (#534): играют от своей клетки, слышны ушами SoundEar.
var _pool3d: Array[AudioStreamPlayer3D] = []
## Уши игрока: у Ноя, повёрнуты как камера (#534).
var ear: SoundEar
var _amb: AudioStreamPlayer
var _music: AudioStreamPlayer
var _amb_event: String = ""
var _music_event: String = ""
## Где остановилась музыка с resume в данных: вернётся с того же места, а не с начала (#576).
var _paused_at: Dictionary = {}
## Который бой идёт — по нему чередуются треки боя. Только показ: мир этого не видит.
var _fight_count: int = 0
var _noah_cell: Vector2i = Vector2i(-99999, -99999)
var _death: bool = false
## Поправка громкости последнего взятого файла.
var _trim: float = 0.0
var _view: WorldView
var _menu: CanvasLayer
var _show: DeathShow
## Звук костра по расстоянию (#432).
var fire: FireSound
## Вода от самой воды и живые звуки: занятия людей, природа, голоса в бою (#538).
var water: WaterSound
var life: LivingSounds
## Голоса гоблинов делят один канал. Ранение прерывает замах, гибель прерывает смех.
var _goblin: AudioStreamPlayer3D
var _goblin_priority: int = 0
var _speaking: String = ""
## Последний удар ещё показывают, когда бой уже убран из мира.
var _shown_units: Dictionary = {}
## Шаги в бою — по фигурам на экране (#551).
var fight: FightSteps = FightSteps.new()
## Стены, стресс, опасность, рана, возврат и порядок громкости (#559).
var mood: SoundMood
## Поправка громкости файла, дБ (data/sound_levels.json, tools/sound_levels.py): варианты одного
## события звучат ровно (#551). Нет строки — без поправки.
var levels: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reload()
	for i: int in range(VOICES):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
		var p3: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		SoundEar.tune(p3)
		add_child(p3)
		_pool3d.append(p3)
	ear = SoundEar.new()
	add_child(ear)
	_goblin = AudioStreamPlayer3D.new()
	SoundEar.tune(_goblin)
	add_child(_goblin)
	_amb = AudioStreamPlayer.new()
	_music = AudioStreamPlayer.new()
	add_child(_amb)
	add_child(_music)
	fire = FireSound.new()
	add_child(fire)
	water = WaterSound.new()
	add_child(water)
	life = LivingSounds.new()
	add_child(life)
	mood = SoundMood.new()
	add_child(mood)
	World.ticked.connect(_on_ticked)
	Perception.footstep.connect(func(cell: Vector2i, _r: int) -> void:
		life.gear_step(cell)
		play_step("step_npc", cell, true))
	Perception.caught.connect(func(who: String, _what: String) -> void: _play_from_person("caught", who))
	Perception.body_found.connect(func(finder: String, _v: String) -> void: _play_from_person("alarm", finder))
	Perception.startled.connect(func(_it: String) -> void:
		play("startle")
		play("drop"))
	Combat.told.connect(func(_t: String, who: String, word: String) -> void: _combat_word(word, who))
	Combat.combat_ended.connect(func(_o: String) -> void:
		life.lines.reset()
		play("combat_end"))
	Knowledge.fact_learned.connect(func(_id: String) -> void: play("ui_quill"))
	Knowledge.guessed.connect(func(_id: String, _t: String) -> void: play("ui_quill"))
	Knowledge.chain_found.connect(func(_t: String) -> void: play("ui_chain"))
	Actions.stone_landed.connect(_on_stone_landed)
	Actions.finished.connect(func(id: String, _l: String) -> void: play(_by_prefix("actions", id)))
	Dialogues.node_shown.connect(_on_node_shown)
	Head.noah_woke.connect(func(_m: String, _r: String) -> void: play("wake"))
	Head.relieved_now.connect(func(_k: String, _a: int) -> void: play("relief"))
	Development.broke_down.connect(func(_v: bool) -> void: play("breakdown"))
	LoopManager.death_presenting.connect(func(_i: Dictionary) -> void:
		_death = true
		play("death_thud")
		play("death_ring"))
	get_tree().node_added.connect(_on_node_added)


## Перечитать данные и папку звуков (новые файлы — после перезапуска или этим вызовом).
func reload() -> void:
	var d: Variant = ArcData.load_json(DATA)
	data = d if d is Dictionary else {}
	files = scan(ROOT)
	var l: Variant = ArcData.load_json(LEVELS)
	levels = l.get("files", {}) if l is Dictionary else {}


## Файлы папки: «<событие>.ext» и «<событие>_NN.ext»; в собранной игре — по .import / .remap.
static func scan(root: String) -> Dictionary:
	var out: Dictionary = {}
	for path: String in _walk(root):
		var event: String = event_of(path)
		if event == "":
			continue
		if not out.has(event):
			out[event] = []
		if not (out[event] as Array).has(path):
			(out[event] as Array).append(path)
	for e: Variant in out:
		(out[e] as Array).sort()
	return out


## Имя события по пути: step_walk_02.ogg → step_walk; не звук — "".
static func event_of(path: String) -> String:
	var file: String = path.get_file().trim_suffix(".import").trim_suffix(".remap")
	if not EXTS.has(file.get_extension().to_lower()):
		return ""
	var base: String = file.get_basename()
	var tail: String = base.get_slice("_", base.get_slice_count("_") - 1)
	if base.contains("_") and tail.is_valid_int():
		base = base.left(base.length() - tail.length() - 1)
	return base


static func _walk(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return out
	for f: String in dir.get_files():
		out.append(dir_path.path_join(f.trim_suffix(".import").trim_suffix(".remap")))
	for sub: String in dir.get_directories():
		out.append_array(_walk(dir_path.path_join(sub)))
	return out


## Походка Ноя — событие шага: крадётся, бег, шаг (с ношей — шаг).
static func gait_event() -> String:
	return "step_sneak" if WorldState.sneak else ("step_run" if WorldState.gait == "run" else "step_walk")


## Поверхность клетки для звука (#391): из Senses (floor в zones.json); нет или неизвестна — земля.
func floor_sound(cell: Vector2i) -> String:
	var fl: String = Senses.floor_at(cell)
	var floors: Array = data.get("floors", [])
	return "step_" + (fl if floors.has(fl) else str(data.get("default_floor", "earth")))


## Шаг по поверхности (#391): файлы — поверхности (step_grass_01…), общие для походок; громкость, высота
## и пауза — от походки (step_walk, step_run, step_sneak, step_npc). Нет файлов поверхности — земли;
## нет и их — файлы самой походки, если есть.
## placed — шаг звучит от своей клетки (чужие шаги, #534); шаги самого Ноя — посередине.
func play_step(gait: String, cell: Vector2i, placed: bool = false) -> bool:
	var sound: String = floor_sound(cell)
	if not files.has(sound):
		sound = "step_" + str(data.get("default_floor", "earth"))
	if not files.has(sound):
		sound = gait
	return play_at(gait, WorldView.cell_center(cell), sound) if placed else play(gait, sound)


func event_info(event: String) -> Dictionary:
	return (data.get("events", {}) as Dictionary).get(event, {})


## Сыграть событие. Нет файла или рано (cooldown) — тишина. Возвращает, прозвучало ли.
## sound — чьи файлы взять (шаги: файлы поверхности, настройки походки); пусто — самого события.
## extra_db — прибавка к громкости события.
func play(event: String, sound: String = "", extra_db: float = 0.0) -> bool:
	var stream: AudioStream = _take(event, sound)
	if stream == null:
		return false
	var info: Dictionary = event_info(event)
	var p: AudioStreamPlayer = _free_player()
	p.stream = stream
	p.bus = _bus(info)
	p.volume_db = float(info.get("volume_db", 0.0)) + _trim + extra_db
	p.pitch_scale = _pitch(event, sound, info)
	p.play()
	effect_heard.emit(event, stream)
	_note(event)
	return true


## Сыграть событие от места at в мире (#534): сторона — по экрану (уши SoundEar), громкость — от
## расстояния до Ноя (near / far события или раздела space). Дальше far — тишина, вернёт false.
## Уши выключены (меню, показ смерти) — звучит как play, посередине.
func play_at(event: String, at: Vector3, sound: String = "", solo: AudioStreamPlayer3D = null) -> bool:
	if not is_instance_valid(ear) or not ear.on:
		return play(event, sound)
	var info: Dictionary = event_info(event)
	var share: float = SoundEar.gain(WorldView.cell_center(WorldState.noah_cell()), at,
			SoundEar.number("near", info), SoundEar.number("far", info))
	if share <= 0.0:
		return false
	var stream: AudioStream = _take(event, sound)
	if stream == null:
		return false
	var p: AudioStreamPlayer3D = solo if solo != null else _free_player3d()
	p.stream = stream
	p.bus = mood.bus_at(_bus(info), at)
	p.volume_db = float(info.get("volume_db", 0.0)) + _trim + linear_to_db(share)
	p.panning_strength = SoundEar.panning(info)
	p.pitch_scale = _pitch(event, sound, info)
	p.global_position = at + Vector3.UP * SoundEar.number("height")
	p.play()
	effect_heard.emit(event, stream)
	_note(event)
	if event == "blade_swing":
		_swing_voice(at)
	return true


## Мир считается не для игрока: сборка, прогон, перемотка пути.
static func hidden() -> bool:
	return RunState.building or RunState.simulating or Replay.skipping_path() or Replay.rewinding()


## Файл события, если сейчас можно играть: не стройка снимков, не пауза между повторами (cooldown) и не
## перемотка (#551): под чёрным экраном сна и ожидания звучит только то, что её прерывает (skip в данных).
func _take(event: String, sound: String) -> AudioStream:
	if event == "" or hidden():
		return null
	var info: Dictionary = event_info(event)
	if World.skipping and not bool(info.get("skip", false)):
		return null
	var now: int = Time.get_ticks_msec()
	if now - int(_last_ms.get(event, -100000)) < int(info.get("cooldown_ms", 0)):
		return null
	var stream: AudioStream = _stream(str(info.get("files", event)) if sound == "" else sound)
	if stream != null:
		_last_ms[event] = now
		if info.has("duck"):
			mood.duck(float(info["duck"]), stream.get_length())
	return stream


## Разброс высоты — по кругу из счётчика, не случайностью: мир и голова его не видят.
func _pitch(event: String, sound: String, info: Dictionary) -> float:
	var spread: float = float(info.get("pitch", 0.0))
	return float(info.get("rate", 1.0)) + spread * (float((int(_next.get(event if sound == "" else sound, 0)) * 7) % 5) / 2.0 - 1.0)


func _note(event: String) -> void:
	played.append(event)
	if played.size() > 64:
		played.pop_front()


## Событие от человека (код из WorldState.npcs); нет такого — посередине.
func _play_from_person(event: String, who: String) -> bool:
	if WorldState.npcs.has(who):
		return play_at(event, WorldView.cell_center(WorldState.person_cell(who)))
	return play(event)


## Камень упал — звук оттуда, куда упал (последний лежащий на земле, #543).
func _on_stone_landed() -> void:
	var event: String = _by_prefix("actions", "b:stone")
	if WorldState.ground.is_empty():
		play(event)
		return
	var last: Array = WorldState.ground.back()
	play_at(event, WorldView.cell_center(Vector2i(int(last[0]), int(last[1]))))


## Где боец боя в мире (клетка боя 0,75 м — через CombatGrid); не боец или боя нет — null.
static func fighter_at(who: String) -> Variant:
	var units: Variant = WorldState.combat.get("units")
	if who == "" or not units is Dictionary or not (units as Dictionary).has(who):
		return null
	var u: Dictionary = (units as Dictionary)[who]
	if not u.has("x") or not u.has("y"):
		return null
	return CombatGrid.center(Vector2i(int(u["x"]), int(u["y"])))


func _stream(event: String) -> AudioStream:
	var list: Array = files.get(event, [])
	if list.is_empty():
		return null
	var i: int = int(_next.get(event, 0))
	_next[event] = i + 1
	var path: String = str(list[i % list.size()])
	_trim = float(levels.get(path.get_file(), 0.0))
	return load_stream(path)


## Файл звука: импортированный — через ресурсы; только что положенный, ещё без импорта, — прямо с диска.
static func load_stream(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	match path.get_extension().to_lower():
		"wav":
			return AudioStreamWAV.load_from_file(path)
		"ogg":
			return AudioStreamOggVorbis.load_from_file(path)
		"mp3":
			return AudioStreamMP3.load_from_file(path)
	return null


func _bus(info: Dictionary) -> String:
	var bus: String = str(info.get("bus", "Effects"))
	return bus if AudioServer.get_bus_index(bus) >= 0 else "Master"


func _free_player() -> AudioStreamPlayer:
	for p: AudioStreamPlayer in _pool:
		if not p.playing:
			return p
	return _pool[0]


func _free_player3d() -> AudioStreamPlayer3D:
	for p: AudioStreamPlayer3D in _pool3d:
		if not p.playing:
			return p
	return _pool3d[0]


## Событие по началу кода (actions, commands): длинное совпадение важнее.
func _by_prefix(section: String, code: String) -> String:
	var best: String = ""
	var map: Dictionary = data.get(section, {})
	for k: Variant in map:
		if code.begins_with(str(k)) and str(k).length() > best.length():
			best = str(k)
	return str(map[best]) if best != "" else ""


## Метка взмаха приходит от видимой фигуры. Проверяем и параллельные удары в стороне от Ноя.
func _swing_voice(at: Vector3) -> void:
	if not is_instance_valid(_view) or _view.held:
		return
	# Даже если крик замаха ещё на паузе, лезвие должно прозвучать отчётливо.
	if _speaking != "":
		_goblin.stop()
		_speaking = ""
	for uid: Variant in _view._units:
		var actor: Node3D = _view._units[uid].get("node")
		if is_instance_valid(actor) and actor.global_position.is_equal_approx(at):
			goblin_voice(str(uid), str(life.data.get("foes", {}).get("swing", "")))
			return


func _is_goblin(who: String) -> bool:
	var units: Dictionary = WorldState.combat.get("units", _shown_units)
	return who != Combat.NOAH and str(units.get(who, {}).get("kind", "")) == "goblin"


func fighter_visible(who: String) -> bool:
	if not is_instance_valid(_view) or _view.held:
		return false
	var entry: Dictionary = _view._units.get(who, {})
	var node: Node3D = entry.get("node")
	return is_instance_valid(node) and node.is_visible_in_tree() and not entry.has("sight_fade")


func goblin_voice(who: String, event: String, idle: bool = false) -> bool:
	if event == "" or not ear.on or not is_instance_valid(_view) or _view.held or not _is_goblin(who):
		return false
	if music_state() in ["menu", "death"] or mood.silence_left > 0.0 or (idle and _view.is_playing()):
		return false
	if not fighter_visible(who) or (idle and CombatDodge.is_asking()):
		return false
	var node: Node3D = _view._units[who].node
	var priority: int = int(event_info(event).get("priority", 0))
	if _goblin.playing and priority <= _goblin_priority:
		return false
	if not play_at(event, node.global_position, "", _goblin):
		return false
	_goblin_priority = priority
	_speaking = who if event.begins_with("goblin_") else ""
	return true


## В обычном показе слова приходят от WorldView по ходу удара, без показа — от Combat.told.
func _shown_voice(_text: String, who: String, word: String) -> void:
	life.lines.heard(who, word, life.data.get("goblin_lines", {}))
	if _is_goblin(who):
		goblin_voice(who, str(life.data.get("voices", {}).get("goblin", {}).get(word, "")))


## Слово над бойцом — от места бойца (#534); над Ноем или без бойца — посередине. Раненый и убитый
## ещё и подают голос — свой у Ноя, мужчин, женщин и гоблинов (#538, data/living_sounds.json → voices).
func _combat_word(word: String, who: String = "", knife_at: Variant = null) -> void:
	# Бросок уже рассчитан, но refresh ещё не видел новый нож. Последний
	# удар может закрыть бой раньше полёта, поэтому запоминаем его участников.
	if knife_at == null and is_instance_valid(_view) and _view.awaits_knife_wound(who, word):
		_shown_units = WorldState.combat.get("units", {})
		return
	var event: String = str((data.get("combat_words", {}) as Dictionary).get(word, ""))
	var cry: String = life.voice_event(who, word)
	_shown_voice("", who, word)
	if _is_goblin(who):
		cry = ""
	var at: Variant = knife_at
	if at == null and who != Combat.NOAH:
		at = fighter_at(who)
	for one: String in [event, cry]:
		if at is Vector3:
			play_at(one, at as Vector3)
		else:
			play(one)
	if who == Combat.NOAH and not hidden() and SoundMood.heavy(word, WorldState.noah_wounds):
		mood.hurt()
	if word == "убит" and knife_at == null and at is Vector3:  # для ножа есть контакт тела с землёй
		var delay: float = float(event_info("body_fall").get("delay", 0.4))
		get_tree().create_timer(delay).timeout.connect(play_at.bind("body_fall", at as Vector3))


## В момент попадания видна ещё живая фигура. Падение прозвучит отдельно от движения тела.
func knife_result(who: String, word: String, at: Vector3) -> void:
	play_at("knife_land", at)
	if word != "":
		_combat_word(word, who, at)


func knife_audible(view: WorldView) -> bool:
	return view == _view and not view.held and not view.is_queued_for_deletion() and not hidden() and not World.skipping \
			and music_state() not in ["menu", "death"]


func _view_word(text: String, who: String, word: String, view: WorldView) -> void:
	# Отложенная строка для интерфейса не должна повторить уже озвученный результат.
	if view != _view or view.reporting_knife:
		return
	_shown_voice(text, who, word)


func _on_node_shown(dialogue: String, _node: String) -> void:
	var who: String = str(((Dialogues.dialogues.get(dialogue, {}) as Dictionary)).get("who", ""))
	if not play("voice_" + who):
		play("voice")


## Сцены приходят и уходят (меню, игра после возврата): подключаемся к ним по мере появления.
func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var button: BaseButton = node as BaseButton
		button.pressed.connect(func() -> void:
			if not button.has_meta(MenuSounds.OWN):  # у кнопки свой звук — без второго щелчка (#551)
				play("ui_click"))
	elif node is WorldView:
		_view = node as WorldView
		_shown_units = {}
		_view.said.connect(_view_word.bind(_view))
		life.lines.reset()
		_goblin.stop()
	elif node is VideoStreamPlayer:
		if (node as VideoStreamPlayer).bus == &"Master":  # звук роликов слушается ползунка «Звуки» (#551)
			(node as VideoStreamPlayer).bus = &"Effects"
	elif node is Hud:
		var hud: Hud = node as Hud
		hud.command.connect(func(cmd: String) -> void: play(_by_prefix("commands", cmd)))
		hud.ready.connect(func() -> void:
			hud.journal.visibility_changed.connect(func() -> void:
				play("ui_journal_open" if hud.journal.visible else "ui_journal_close")), CONNECT_ONE_SHOT)
	elif node is SkillCards:
		(node as SkillCards).picked.connect(func(_i: int) -> void: play("ui_card"))
	elif node is DeathShow:
		_show = node as DeathShow
		# Резкий возврат (#522): лагерь слышен в тот же миг, что и виден. Мягкий — сперва тишина.
		_show.back_in_camp.connect(func() -> void:
			_death = false
			mood.awake())
		_show.flashback_done.connect(func() -> void:
			if _death:
				_death = false
				mood.returned())
	elif node is StartMenu:
		_menu = node as StartMenu


## В главном меню мир не шагает: музыка игры уходит сама, свою музыку играет меню.
func _process(delta: float) -> void:
	var state: String = music_state()
	ear.follow(state not in ["menu", "death"] and is_instance_valid(get_viewport().get_camera_3d()))
	var quiet: bool = state in ["menu", "death"] or mood.silence_left > 0.0
	if quiet or (_speaking != "" and _goblin.playing and (not GoblinLines.can_speak(_speaking) \
			or CombatDodge.is_asking() or Clock.paused or Clock.menu_open or hidden() or World.skipping)):
		_goblin.stop()
		_speaking = ""
	if quiet or state != "combat":
		life.lines.reset()
	if state == "combat":
		_shown_units = WorldState.combat.get("units", {})
	elif not is_instance_valid(_view) or not _view.is_playing():
		_shown_units = {}
	fire.advance(delta, quiet)
	water.advance(delta, quiet)
	life.advance(delta, quiet)
	mood.advance(delta, state)
	fight.advance(_view if is_instance_valid(_view) else null, state == "combat")  # сцену мира пересоздают после отката
	if state in ["menu", "death"]:  # мир не шагает: музыка игры и фон лагеря уходят сами (#551)
		_set_loop(_music, "_music_event", _music_slot(state))
		_set_loop(_amb, "_amb_event", "")


## Шаги Ноя, фон по части суток и музыка — раз в шаг мира, по тому, что уже случилось.
func _on_ticked() -> void:
	var cell: Vector2i = WorldState.noah_cell()
	if cell != _noah_cell:
		var shown: bool = not WorldState.combat.is_empty() and is_instance_valid(_view)  # в бою — FightSteps
		if _noah_cell.x > -99999 and (cell - _noah_cell).length() < 2.0 and not shown:
			play_step(gait_event(), cell)
			life.noah_stepped(cell)
		_noah_cell = cell
	# Смерть без показа (срыв, конец игры) не шлёт flashback_done — музыка не должна пропасть.
	if _death and not (is_instance_valid(_show) and _show.blocking()):
		_death = false
	if not WorldState.combat.is_empty() and not _slot_list("combat").has(_music_event) and not _death:
		play("combat_start")
		_fight_count += 1
	var state: String = music_state()
	if mood.silence_left > 0.0:  # миг возврата (#559)
		_set_loop(_amb, "_amb_event", "")
	else:
		_set_loop(_amb, "_amb_event", "" if state in ["menu", "death"] else _ambience(),
				mood.num("back", "fade", 0.12) if mood.sudden else -1.0)
		mood.sudden = false
	_set_loop(_music, "_music_event", "" if state == "camp" and mood.music_left > 0.0 else _music_slot(state))


## Что сейчас для музыки: death, combat, camp; меню — пока на экране главное меню.
func music_state() -> String:
	if _death:
		return "death"
	if is_instance_valid(_menu) and _menu.is_inside_tree() and _menu.visible:
		return "menu"
	return "combat" if not WorldState.combat.is_empty() else "camp"


## Трек для состояния. Лагерь: тревога, пока за Ноем присматривают или гонятся, иначе ночью — свой (#576).
## Несколько треков — по очереди, по счёту боёв.
func _music_slot(state: String) -> String:
	var slot: String = state
	if state == "camp":
		if mood.tense_left > 0.0:
			slot = "tension"
		elif Clock.day_part(WorldState.step) in ["night", "deep_night"]:
			slot = "night"
	var list: Array = _slot_list(slot)
	if list.is_empty() and slot != state:
		list = _slot_list(state)
	return "" if list.is_empty() else str(list[posmod(_fight_count - 1, list.size())])


## Треки слота со звуком; ни у одного нет файла — как есть (слот молчит под своим именем).
func _slot_list(slot: String) -> Array:
	var value: Variant = (data.get("music", {}) as Dictionary).get(slot, [])
	var all: Array = value if value is Array else [value]
	var heard: Array = all.filter(func(e: Variant) -> bool: return files.has(str(e)))
	if heard.is_empty() and slot in ["menu", "death", "camp", "combat"]:
		return all.slice(0, 1)
	return heard


func _ambience() -> String:
	var part: String = "amb_" + Clock.day_part(WorldState.step)
	return part if files.has(part) else "amb_camp"


## Петля (фон, музыка): смена — с переходом (rise — за сколько секунд, меньше нуля — обычный); нет файла — тишина.
func _set_loop(p: AudioStreamPlayer, field: String, event: String, rise: float = -1.0) -> void:
	if str(get(field)) == event:
		return
	var sounding: String = str(p.get_meta("event", ""))  # что играет на деле: прошлая смена могла не дойти
	if p.playing and bool(event_info(sounding).get("resume", false)):
		_paused_at[sounding] = p.get_playback_position()
	if p.has_meta("tween"):  # прошлая смена не должна спорить с этой за громкость
		(p.get_meta("tween") as Tween).kill()
	set(field, event)
	var list: Array = files.get(event, [])
	var fade: float = float(event_info(event).get("fade", data.get("fade_seconds", 1.5)))
	var tw: Tween = create_tween()
	p.set_meta("tween", tw)
	if p.playing:
		tw.tween_property(p, "volume_db", -40.0, fade)
	if list.is_empty():
		tw.tween_callback(p.stop)
		return
	var stream: AudioStream = loop_stream(load_stream(str(list[0])))
	var info: Dictionary = event_info(event)
	tw.tween_callback(func() -> void:
		p.stream = stream
		p.set_meta("event", event)
		p.bus = str(SoundMood.MOOD_BUS.get(_bus(info), _bus(info)))
		p.volume_db = -40.0
		var from: float = float(_paused_at.get(event, 0.0))
		p.play(from if from < stream.get_length() else 0.0))
	tw.tween_property(p, "volume_db", float(info.get("volume_db", 0.0)), fade if rise < 0.0 else rise)


## Фон и музыка идут по кругу сами: галочку Loop при импорте ставить не нужно.
static func loop_stream(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		var wav: AudioStreamWAV = stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	return stream


## Отчёт о покрытии (#334): какие события со звуком, какие молчат, лишние файлы (имя ни к чему не
## подходит — скорее опечатка) и файлы без строки в LICENSES.csv. licensed — имена файлов из списка.
static func report(found: Dictionary, events: Dictionary, licensed: Array) -> Dictionary:
	var sounding: Array[String] = []
	var silent: Array[String] = []
	for e: Variant in events:
		# Походка звучит файлами поверхностей (#391): хватит земли — поверхность по умолчанию.
		var by_floor: bool = events[e] is Dictionary and bool((events[e] as Dictionary).get("by_floor", false))
		var other: String = str((events[e] as Dictionary).get("files", "")) if events[e] is Dictionary else ""
		if found.has(e) or found.has(other) or (by_floor and found.has("step_earth")):
			sounding.append(str(e))
		else:
			silent.append(str(e))
	var stray: Array[String] = []
	var unlicensed: Array[String] = []
	for e: Variant in found:
		for path: Variant in found[e]:
			if not events.has(e) and not str(e).begins_with("voice_"):
				stray.append(str(path))
			if not licensed.has(str(path).get_file()):
				unlicensed.append(str(path))
	return {"ready": sounding, "silent": silent, "stray": stray, "unlicensed": unlicensed}


## Имена файлов из assets/sound/LICENSES.csv (первый столбец; строка-заголовок пропускается).
static func licensed_files(csv_path: String = ROOT + "/LICENSES.csv") -> Array[String]:
	var out: Array[String] = []
	if not FileAccess.file_exists(csv_path):
		return out
	var lines: PackedStringArray = FileAccess.get_file_as_string(csv_path).split("\n", false)
	for i: int in range(1, lines.size()):
		var file: String = lines[i].get_slice(",", 0).strip_edges().get_file()
		if file != "":
			out.append(file)
	return out
