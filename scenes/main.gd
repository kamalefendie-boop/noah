extends Node3D
## Лагерь: вид мира, камера, ввод, интерфейс и отладочные кнопки.
## Всё здесь — производное от WorldState и Head; ввод уходит в мир только командами.
##
## ЛКМ — идти (в бою — шаг или нож в врага), Shift+ЛКМ — бежать, ПКМ по врагу — подойти и ударить, вплотную — толкнуть,
## Ctrl — красться вкл/выкл, 1–3 — кнопки на месте / ответы / карты, J — журнал, пробел — конец хода
## в бою, колесо — приближение. Взгляд следует за курсором.
## Отладка: F3 — подписи и счётчики, F9 — смерть, F10 — тяжёлая смерть, F11 — +1 час,
## F7 — x1/x5, F12 — новая игра. F3 и F9–F12 работают только в отладочной сборке (#73).

const ZOOM_MIN: float = 7.0
const ZOOM_MAX: float = 13.0
const CAMERA_DISTANCE: float = 40.0
## Слова боя о Ное, от которых его портрет вспыхивает (лента боя, U13).
const NOAH_HURT_WORDS: Array[String] = ["ранен", "в спину", "прикрылись"]
## Отладочные клавиши: в релизной сборке молчат и не прерывают повтор (#73).
const DEBUG_KEYS: Array[Key] = [KEY_F3, KEY_F9, KEY_F10, KEY_F11, KEY_F12]

const CampLight = preload("res://scenes/levels/story_camp.gd")
var _camp_light: CampLight
var _view: WorldView
const InteractionMarks = preload("res://scenes/interactions/marks.gd")
var _marks: InteractionMarks
var _prologue: PrologueView = PrologueView.new()
var _camera_panned: bool = false
var _sleep: SleepShow
## Что Ной понял бы, если бы не спал: мысль ждёт пробуждения (#573).
const AFTER_SLEEP: Array[String] = ["point", "lie_exposed"]
var _on_waking: Dictionary[String, String] = {}
var _camera: Camera3D
var _hud_label: Label
var _hud: Hud
const Echoes = preload("res://scenes/afterlife/echoes.gd")
var _echoes: Echoes
var _waiting_for_wound: bool = false
var _quiet_thoughts: QuietThoughts = QuietThoughts.new()
var _messages: VBoxContainer
var _toast: MessageLine
## Служебные строки программы (клавиши, настройки, повтор, «не пройти») — мелко, в углу, без очереди;
## в строке посередине остаются слова Ноя и события (ревью UX 17.12, N8; #337).
var _service: MessageLine
## Остановки дела, о которых строка — сразу, вперёд очереди (#221): поймали, тревога, бой.
const URGENT_STOPS: Array[String] = ["alarm", "caught", "combat"]
var _splash: Tween
var _zoom: float = ZOOM_MIN
var _sneak_on: bool = false
## Отладочные клавиши доступны: только в отладочной сборке. Тесты подменяют, чтобы проверить релиз.
var debug_keys: bool = OS.is_debug_build()
var _fingerprint: String = ""
## Камера на миге смерти держит исполнителя-человека (#121); NO_FOCUS — держит Ноя.
const NO_FOCUS: Vector2i = Vector2i(-1, -1)
var death_focus: Vector2i = NO_FOCUS
## В какой жизни Ной уже узнал своего убийцу (#121; только показ).
var _killer_seen_life: int = -1
var _log: Label
var _log_lines: Array[String] = []
var _errors: Label
var _last_look: int = -1
## Вид игрока: поручение, солнце (время по наведению), Ной (стадия стресса), подслушанное.
var _errand_label: Label
var _sun: DayTasks.DayArc
var _day: DayTasks = DayTasks.new()
## Портрет Ноя в нижней полоске (лицо, полоска дела, копилка, знак «на грани»).
var _noah_face: NoahFace
## Лента боя и прочий интерфейс боя (scenes/combat_hud.gd).
const ActionPreview = preload("res://scenes/action_preview.gd")
var _combat_hud: ActionPreview
var _ctrl_hint: Label
var _journal_hint: Label
const RUN_HINT: String = "Shift + клик — бежать"
## Ожидание словами Ноя, не рассказчика (ревью UX 17.12, N8).
const WAITING: String = "Жду…"
var _waiting_words: String = WAITING
const SERVICE_COLOR: Color = Color(0.72, 0.72, 0.68)
var _text_percent: int = 0
var _run_hint_shown: bool = false
## Заговорить — щелчок по человеку (решено автором 13 декабря 2026): рядом — сразу, дальше — Ной
## идёт к нему и заговаривает, когда подойдёт. Только интерфейс: в запись жизни идут move и talk.
var _talk_to: String = ""
var _talk_since: int = 0
## Строка у курсора (#337): пятно смерти под курсором, а если мышь постояла — тусклая подсказка
## клавиши (Alt над тем, что подсвечивается; Shift над дальней клеткой).
var _cursor_note: Label
## Прицел камня (#357): рука поднята, время стоит, всё, кроме клеток, куда долетит камень, темнеет.
## Только интерфейс: мир узнаёт о броске одной командой action:b:stone:x;y.
var aiming: bool = false
## Щелчок, который ждёт конца показа, и ответ на щелчок (#511).
var _intent: CombatIntent
## Идёт показ действия самого Ноя (не чужого хода): пробел тогда — «дальше конец хода».
var _own_show: bool = false
## Когда пробелом ускоряли показ: сразу после него пробел ход не кончает.
var _rushed_at: int = -10000
var _auto_end: float = -1.0
var _was_playing: bool = false
var _hovered_before: bool = false
## С зажатым пробелом весь показ идёт быстрее. Остальные скорости — data/combat_show.json (#647).
const SHOW_RUSH: float = 4.0
const RUSH_GRACE_MS: int = 350
const AUTO_END: float = 1.2
var _aim_cells: Array[Vector2i] = []
## Опора прицела — куда смотрело тело, когда Ной начал целиться, и угол прицела сейчас (рад, #362).
var _aim_base: float = 0.0
var aim_angle: float = 0.0
var _stone_aim: StoneAim
var _rest_at: Vector2 = Vector2(-1, -1)
var _rest: float = 0.0
var _subtitle: MessageLine
## Строка мысли Ноя (один канал, Thoughts) — отдельно от подслушанной речи.
var _thought: Label
## Граница мест (раздел 9, «Зоны»): доступ на клетке Ноя и тон по краю экрана.
var _last_access: String = "allowed"
var _edge_tone: EdgeTone
var _last_cell: Vector2i = Vector2i(-1, -1)
var _last_busy: String = ""
## Вздрагивание портрета Ноя (мысль группы со style.flinch, #123): последняя показанная мысль.
var _flinch_seq: int = -1
## Подача смерти и возврата (раздел 5): показ последнего мига, камера глаз, флешбек, фантомная боль.
var _show: DeathShow
## Возврат пришёл, пока идёт показ смерти: применить, когда показ кончится.
var _restored_info: Dictionary = {}
## Пауза по Esc (#324): меню с кнопками, мир стоит.
var _pause: PauseMenu
## Настройки открыты из меню паузы (#339): Esc возвращает в паузу, а не в игру.
var settings_from_pause: bool = false
## Главное меню (#333): время в игре и стоп-кадры места — сохранения и точки возврата.
var _play_acc: float = 0.0
## Затухание экрана (#333): вход в игру, выход, откат жизни.
var _fade: ScreenFade
var _shot_due: bool = false
var _point_shot_due: bool = false
const SHOT_SIZE: Vector2i = Vector2i(384, 216)


func _ready() -> void:
	# Встроенный лагерь (проверки сцен, инструменты) запускается сразу.
	if get_tree().current_scene == self:
		# В релизе Godot запрещает передавать путь к сцене. Пробу запускаем один раз,
		# при возврате в меню сохраняем её профиль и показываем обычный выбор.
		const Draft = preload("res://scenes/draft.gd")
		if LoopManager.save_path == LoopManager.DEFAULT_SAVE_PATH and (Draft.requested or OS.get_cmdline_user_args().has("--draft")):
			Draft.requested = false
			if not Draft.prepare():
				_show_start()
				return
			if LoopManager.has_save_files() and not LoopManager.try_continue():
				# Не перезаписываем повреждённое прохождение без выбора игрока.
				_show_start()
				return
			_prepare_scene()
			if not LoopManager.booted:
				LoopManager.boot_new()
			_start_play()
			return
		# Старые сохранения содержат клетки прежней сетки. Оставляем их для старой сборки.
		if LoopManager.save_path == LoopManager.DEFAULT_SAVE_PATH and ArcData.map().get("painted_camp", false):
			LoopManager.save_path = "user://painted_camp_save.json"
		if LoopManager.continue_on_start:
			# «Начать жизнь заново» в паузе (#324): сохранение уже стало точкой возврата — сразу в игру.
			LoopManager.continue_on_start = false
			_prepare_scene()
			if LoopManager.try_continue():
				_start_play()
				_screen_fade().from_black()
				return
		_show_start()
	else:
		_prepare_scene()
		LoopManager.boot()
		_start_play()


func _show_start() -> void:
	# Камера и лагерь не получают ввод, пока игрок выбирает прохождение.
	process_mode = Node.PROCESS_MODE_DISABLED
	var start: StartMenu = StartMenu.new()
	start.process_mode = Node.PROCESS_MODE_ALWAYS
	start.fade = _screen_fade()
	start.chosen.connect(func(fresh: bool) -> void:
		if _hud == null:
			_prepare_scene()
		if fresh:
			LoopManager.boot_new(start.skip_prologue)
		elif not LoopManager.try_continue():
			start.load_failed()
			return
		start.hide()
		start.queue_free()
		_start_play()
		process_mode = Node.PROCESS_MODE_INHERIT
		_fade.from_black())
	add_child(start)
	ArenaMenu.offer(start)


func _prepare_scene() -> void:
	Catches.interactive = true  # в игре при поимке можно откупиться вином
	if not debug_keys:
		Hud.debug = false  # в релизе режим отладки не включается ничем
	_setup_environment()
	_setup_camera()
	var field_layers: Array[CanvasLayer] = _setup_labels()
	_echoes = Echoes.new()
	add_child(_echoes)
	_hud = Hud.new()
	add_child(_hud)
	_combat_hud.strip = _hud.turn_strip
	_combat_hud.hud = _hud
	_pause = PauseMenu.new()
	_pause.fade = _screen_fade()
	add_child(_pause)
	_pause.resumed.connect(func() -> void:
		Clock.paused = _hud.wants_pause()
		_hud.set_process(true)
		if _view != null:
			_view.figure.pause_throw(false)
			_view.set_process(true))
	_pause.settings_wanted.connect(func() -> void:
		_hud.show_journal_page(Hud.SETTINGS_TAB)
		settings_from_pause = true)
	_replay_menu = ReplayMenu.new()
	add_child(_replay_menu)
	_replay_menu.closed.connect(func() -> void: Clock.paused = _hud.wants_pause())
	_replay_menu.chosen.connect(func(rec: int, target: Replay.Target) -> void:
		_start_replay(rec, false, target))
	_sleep = SleepShow.new()
	add_child(_sleep)
	Head.noah_woke.connect(_on_woke)
	_show = DeathShow.new()
	add_child(_show)
	_show.death_shown.connect(_after_death_show)
	# После флешбека — тело: Ной оседает, пока стоит застывший. Строка о смерти и возврате ждёт в
	# мыслях или в шапке карт: сообщения не показываются, пока идёт показ (_messages).
	_show.flashback_done.connect(func() -> void:
		if _view != null and not _view.figure.recovered:
			_view.slump_after_return())
	_show.back_in_camp.connect(_greet_return)
	# Есть графика — смерть показывается, флешбек ждёт показа (Head.flashback_pending).
	LoopManager.present_deaths = DeathShow.can_capture()
	LoopManager.death_presenting.connect(_on_death_presenting)
	_hud.journal.visibility_changed.connect(func() -> void:
		for layer: CanvasLayer in field_layers:
			layer.visible = not _hud.journal.visible
		if _hud.journal.visible:
			_sleep.visible = false
		else:
			settings_from_pause = false
		Clock.paused = _hud.wants_pause())
	_hud.pause_page.visibility_changed.connect(func() -> void:
		if _view != null:
			_view.set_process(not _hud.pause_page.is_visible_in_tree()))
	_hud.skill_panel.visibility_changed.connect(_sync_messages)
	_hud.command.connect(_submit)
	_hud.rehearse_throw.connect(func(uid: String, part: String) -> void:
		if _view != null and not _quiet():
			_view.rehearse_throw(uid, part)
			_sync_combat_playback())
	_hud.action_pressed.connect(func(id: String) -> void:
		_prologue.pressed(id)
		_hud.focus_button(_prologue.button))
	_hud.arc_choice.connect(_on_arc_choice)
	_hud.undone.connect(func() -> void: _intent.drop())  # отменил шаг — и то, что собирался сделать дальше (#648)
	_hud.notice.connect(_show_toast)
	_hud.service.connect(_show_service)
	_hud.stone_aim.connect(start_aim)
	_hud.replay_life.connect(_start_replay)
	_hud.replay_fight.connect(func(rec: int) -> void: _start_replay(rec, true))


func _start_play() -> void:
	LoopManager.world_restored.connect(_on_world_restored)
	LoopManager.saved.connect(func() -> void: _shot_due = true)
	LoopManager.world_restored.connect(func(info: Dictionary) -> void:
		if str(info.get("reason", "")) != "load":
			_point_shot_due = true)
	LoopManager.arc_ended.connect(_on_arc_ended)
	SessionLog.start()  # лог для теста на друзьях: user://session_logs/
	World.ticked.connect(_on_ticked)
	Timeline.fired.connect(func(_id: String, label: String) -> void: _log_line(label))
	Perception.noise_made.connect(func(cell: Vector2i, r: int) -> void:
		if _view != null and not _quiet():
			_view.show_noise(cell, r))
	Perception.footstep.connect(func(cell: Vector2i, r: int) -> void:
		if _view != null and not _quiet():
			_view.show_footstep(cell, r))
	Perception.overheard.connect(func(who: String, text: String) -> void:
		_log_line("%s: «%s»" % [ArcData.npc_name(who), text])
		_show_subtitle("«%s»" % text, who))
	Perception.caught.connect(func(who: String, what: String) -> void:
		var why: String = DeathChain.reason(what)
		_show_toast("Попался: %s%s" % [ArcData.npc_name(who), "" if why == "" else " — " + why], MessageLine.URGENT))
	Knowledge.fact_learned.connect(func(id: String) -> void:
		if ArcData.fact_category(id) != "guess":
			_note_down(ArcData.fact_text(id)))
	# Мысли Ноя — один канал (раздел 14): каждая система кладёт свою мысль в очередь Thoughts.
	Knowledge.guessed.connect(func(_id: String, thought: String) -> void: _think("guess", thought))
	Head.noah_thought.connect(func(kind: String, text: String) -> void: _think(kind, text))
	Knowledge.guess_checked.connect(func(id: String, _ok: bool, thought: String) -> void:
		_think("guess_checked", "%s — %s" % [thought, ArcData.fact_text(id)]))
	Knowledge.chain_found.connect(_note_down)
	# После облегчения — короткая реакция Ноя (ревью наград R2).
	Head.relieved_now.connect(func(kind: String, _amount: int) -> void:
		var after: String = str((ArcData.stress_data().get("relief_thoughts", {}) as Dictionary).get("after", ""))
		_think("revenge" if kind == "revenge" else "relief", after))
	Perception.startled.connect(func(item: String) -> void: _show_toast("Вздрогнул и выронил: " + ArcData.item_name(item)))
	Perception.body_found.connect(func(_finder: String, _victim: String) -> void: 
		var line: String = str(ArcData.murder_data().get("found_line", "Нашли тело. Ищут убийцу."))
		_log_line(line)
		_show_toast(line, MessageLine.URGENT))
	Errands.auto_stopped.connect(func(reason: String) -> void:
		if reason == "waited":
			_log_line("Дождался: " + Clock.format_step(WorldState.step))
		var words: String = DayTasks.stop_words(reason, WorldState.step)
		if words != "":
			_toast.drop(_waiting_words)
			_show_toast(words, MessageLine.URGENT if URGENT_STOPS.has(reason) else ""))
	Actions.finished.connect(func(_id: String, label: String) -> void: _log_line("Сделано: " + label))
	Combat.combat_log.connect(_log_line)
	Combat.told.connect(_on_told)
	Development.broke_down.connect(_on_broke_down)
	_show_data_errors()
	_rebuild_view()
	_quiet_thoughts.reset()
	if not Head.skill_deal.is_empty() and not Head.wake_deal:
		_hud.return_line = _return_words()
		_return_thought()
	_on_ticked()
	if not LoopManager.last_record().is_empty():
		_hud.show_arc_end(LoopManager.last_record())
	# Игру закрыли посреди показа смерти: мир уже восстановлен, флешбек доигрывается.
	if Head.flashback_pending and not _show.play_return():
		_show.clear_pending()
	Clock.running = true


func _exit_tree() -> void:
	Clock.running = false
	LoopManager.present_deaths = false
	_set_show_speed(1.0)


## Скорость x5 поставило автопоручение (вернуть x1, когда оно кончится).
var _auto_speed: bool = false
var _replay_hint: ReplayChip
## Новое в журнале — перо над портретом (#581).
var feather: JournalFeather
enum ReplayHint { UNKNOWN, NONE, PATH, FIGHT }
var _replay_option: ReplayHint = ReplayHint.UNKNOWN
var _eye: VisEye
var _edge_people: EdgeMarks
var _places: Wayfinding


## Повтор шёл в прошлом кадре (кончился — строка, почему).
var _replay_was: bool = false
var _replay_menu: ReplayMenu
const REPLAY_STOPPED: Dictionary = {
	"night": "Повтор: дошёл до ночи",
	"morning": "Повтор: дошёл до утра",
	"fight": "Повтор: дошёл до боя",
	"end": "Повтор дошёл до последнего решения — дальше сам",
	"diverged": "Мир пошёл иначе, чем в той жизни — дальше сам",
	"unavailable": "Того, что было в той жизни, сейчас не сделать — дальше сам",
	"player": "Дальше сам",
}


# При выборе карты мысль о возврате нужна сразу, до следующего кадра.
func _sync_messages() -> void:
	_messages.visible = not _show.covering() and not _hud.skill_panel.visible \
			and (_splash == null or not _splash.is_running())


func _process(delta: float) -> void:
	_count_play_time(delta)
	_take_shots()
	if _view != null and not _view.held:
		_echoes.advance(_view, _hud, delta, not _view.visible or _show.blocking() or _pause.visible \
				or _replay_menu.visible or _hud.is_modal() or _prologue.showing() or Clock.menu_open or aiming)
		_view.memory.advance(delta, _view.visible and not _show.blocking() and not _pause.visible
				and not _replay_menu.visible and not _hud.is_modal() and not _prologue.showing()
				and not Clock.menu_open and not World.skipping and not aiming and _messages.visible)
	if _replay_menu.visible:
		Clock.paused = true
		return
	if Replay.skipping_path():
		_skip_path()
		return
	_sync_combat_playback()
	_sync_show_clock()
	_combat_flow(delta)
	SessionLog.screen = "death" if _show.blocking() else _hud.screen_name()
	if _view != null:
		_view.inspect_all = Input.is_key_pressed(KEY_ALT) and not _hud.is_modal()
		if _hud.is_modal():
			_view.hover_cell = Vector2i(-1, -1)  # под окнами имён и подсветки нет
		_update_cursor_note(get_process_delta_time())
	if _hud.pause_page.is_visible_in_tree() or _pause.visible:
		Clock.paused = true
		_update_edge_people()
		# Перемотка и ожидание шагают сами, в обход часов. На паузе стоят и они.
		return
	if _view != null and _view.noah != null:
		var available: bool = not _hud.is_modal() and not _show.blocking() and not Body.asleep() \
				and not World.skipping and not _playing()
		var center: Vector3 = _prologue.camera_center(_view.noah.position, delta, available)
		_camera.position = center + _camera.global_transform.basis.z * CAMERA_DISTANCE
		_view.focus_light(_prologue.light, _prologue.cell)
		_hud.focus_button(_prologue.button)
	var follow: CameraFollow = get_node_or_null("CameraFollow") as CameraFollow
	var wanted: float = maxf(_zoom, follow.fight_size) if follow != null else _zoom
	_camera.size = lerpf(_camera.size, wanted, minf(1.0, delta * (10.0 if WorldState.combat.is_empty() else 5.0)))
	_show.frame_camera(_camera, _zoom)
	if _view != null:
		_view.waking = _show.phase == DeathShow.Phase.WAKING
	# Показ смерти и флешбек: часы стоят, ввода нет (мир уже восстановлен и записан).
	var showing: bool = _show.blocking()
	if aiming:
		_update_aim()
	# Ной переводит дух — мир уже идёт, но ввода ещё нет.
	Clock.paused = _hud.wants_pause() or _show.covering() or aiming
	if showing:
		_update_edge_people()
		_sync_messages()  # строки и мысли — после показа, не под флешбеком
		if _messages.visible:
			_subtitle.tick(delta)
		return
	if _skip_sleep(delta):
		return
	# Автопоручение идёт на x5 (раздел 10); кончилось — обратно, если скорость ставило оно.
	# Ожидание — без отрисовки (_skip_wait).
	var auto_rate: int = 5 if WorldState.auto_errand or Replay.active else 0
	if auto_rate > 0 and Clock.speed != auto_rate:
		Clock.speed = auto_rate
		_auto_speed = true
	elif auto_rate == 0 and _auto_speed:
		Clock.speed = 1
		_auto_speed = false
	_hud_label.visible = Hud.debug
	_log.visible = Hud.debug
	if Hud.debug:
		_hud_label.text = _hud_text()
	_messages.anchor_right = (_hud.dialogue.anchor_left if _hud.dialogue.visible else 1.0) - _messages.anchor_left
	_sync_messages()
	if _messages.visible:
		_toast.tick(delta)
		_subtitle.tick(delta)
	_service.tick(delta)
	_update_thoughts(delta)
	_rewind()
	_skip_wait()
	_update_wasd()
	_update_talk_to()
	if _replay_was and not Replay.active:
		_show_service(str(REPLAY_STOPPED.get(Replay.stopped_reason, "Повтор кончился")))
		SessionLog.replay("stop", {"reason": Replay.stopped_reason})
	_replay_was = Replay.active
	_update_player_view()
	_update_look()
	_update_edge_people()


func _on_woke(mode: String, reason: String) -> void:
	if Replay.rewinding():
		return
	_sleep.wake(reason)
	for kind: String in _on_waking:
		_think(kind, _on_waking[kind])
	_on_waking.clear()
	if mode == "collapse":
		Thoughts.step_taken()
		_think("collapse_wake", Thoughts.collapse_wake_text())


func _can_skip_sleep() -> bool:
	var blocked: bool = not WorldState.combat.is_empty() or Dialogues.is_open() or Catches.offer_open() \
			or _hud.wants_pause() or _show.blocking()
	return SleepShow.can_skip(WorldState.noah_sleep, blocked, Replay.rewinding(), WorldState.arc_outcome)


## Как при ожидании, шаги идут порциями. Повтор подаёт команды сам в World.step(),
## а перемотка к бою уже пропускает отрисовку и не должна получить второй цикл шагов.
func _skip_sleep(delta: float) -> bool:
	if _hud.wants_pause() or Replay.rewinding() or WorldState.arc_outcome != "":
		if _hud.skill_panel.visible:
			_sleep.clear()  # карты на пробуждении (#695): после выбора экран второй раз не темнеет
		_sleep.visible = false
		_view.visible = true
		return false
	var sleeping: bool = _can_skip_sleep()
	var dark: bool = _sleep.tick(delta, sleeping)
	if _view != null:
		_view.visible = not dark
		_view.sleep_pose(_sleep.crouch())
	if not sleeping:
		return false
	Clock.paused = true
	if not dark:
		return true
	var life: int = Head.life
	var t0: int = Time.get_ticks_msec()
	World.skipping = true
	while _can_skip_sleep() and Head.life == life and Time.get_ticks_msec() - t0 < SKIP_MS:
		World.step()
	World.skipping = false
	if Head.life != life or _show.blocking() or Development.breakdown_running():
		return true
	if not _can_skip_sleep():
		_view.visible = true
		if LoopManager.booted and WorldState.arc_outcome == "":
			LoopManager.save()
		_on_ticked()
	return true


## Сколько миллисекунд кадра отдавать перемотке повтора.
const REWIND_MS: int = 40


## Обычный R: мир шагает порциями без промежуточных кадров и автосохранений.
func _skip_path() -> void:
	Clock.paused = true
	var life: int = Head.total_lives
	var start: int = Time.get_ticks_msec()
	while Replay.skipping_path() and Time.get_ticks_msec() - start < REWIND_MS:
		Replay.skip_step()
	if not Replay.active:
		# При смерти у восстановления свой показ, сохранение и мысль.
		_finish_path(Head.total_lives != life or Development.breakdown_running())


func _finish_path(restored: bool = false) -> void:
	_replay_was = false
	SessionLog.replay("stop", {"reason": Replay.stopped_reason})
	if restored:
		return
	_replay_hint.visible = false
	_rebuild_view()
	_on_ticked()
	if LoopManager.booted and WorldState.arc_outcome == "":
		LoopManager.save()
	_toast.clear()
	Thoughts.step_taken()
	_think("return", str(REPLAY_STOPPED.get(Replay.stopped_reason, "Повтор кончился")))
	_update_thoughts(0.0)
	Clock.paused = _hud.wants_pause() or _show.blocking()


## «Повтор боя по ходам»: до начала боя мир шагает без отрисовки (World не шлёт ticked и не пишет
## сохранение), сколько успеет за кадр; бой начался — вид пересобирается, бой идёт на x5.
func _rewind() -> void:
	if not Replay.rewinding():
		return
	if WorldState.arc_outcome != "":
		Replay.stop("end")  # арка кончилась — дальше крутить нечего (аудит 11.12, К10)
		_rebuild_view()
		_on_ticked()
		return
	Clock.paused = true
	var t0: int = Time.get_ticks_msec()
	while Replay.rewinding() and WorldState.arc_outcome == "" and Time.get_ticks_msec() - t0 < REWIND_MS:
		if WorldState.step > Replay.fight_at:
			Replay.stop("diverged")  # к шагу боя бой не начался — мир шёл иначе
			break
		World.step()
	if not Replay.rewinding():
		_rebuild_view()
		_on_ticked()
		if Replay.active:
			_show_service("Повтор боя: ход за ходом на ускорении. Клик или клавиша — дальше сам")


## Ходьба на WASD (Settings.wasd, F6): вне боя и окон, пока клавиша зажата, — команда move на
## соседнюю клетку по направлению относительно камеры (W — вверх по экрану). Новая команда — когда
## Ной вошёл в переход на последнюю клетку пути, чтобы шаг шёл без остановки. Shift — бег.
func _update_wasd() -> void:
	if not Settings.wasd_on() or not WorldState.combat.is_empty() or _hud.is_modal() or Dialogues.is_open() \
			or Replay.active or World.skipping or not World.queue.is_empty() or WorldState.path.size() > 1 \
			or WorldState.noah_frozen() or aiming:
		return
	var fw: float = (1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0)
	var rt: float = (1.0 if Input.is_physical_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_A) else 0.0)
	if fw == 0.0 and rt == 0.0:
		return
	var step: Vector2i = wasd_step(_camera.global_transform.basis, fw, rt)
	var base: Vector2i = WorldState.path[0] if WorldState.path.size() == 1 else WorldState.noah_cell()
	var target: Vector2i = base + step
	if not Grid.is_walkable(target):
		return
	var run: bool = Input.is_key_pressed(KEY_SHIFT)
	_submit("move:%d,%d%s" % [target.x, target.y, ",run" if run else ""])


## Направление WASD в клетку: вперёд — от камеры по земле, вправо — вправо по экрану; угол
## округляется до одного из 8 направлений сетки.
static func wasd_step(cam_basis: Basis, fw: float, rt: float) -> Vector2i:
	var forward: Vector3 = Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z).normalized()
	var right: Vector3 = Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
	var v: Vector3 = forward * fw + right * rt
	var a: float = snappedf(atan2(v.z, v.x), PI / 4.0)
	return Vector2i(roundi(cos(a)), roundi(sin(a)))


## Поля метки у края: сверху и с боков, снизу — над нижней полоской.
const EDGE_MARGIN: float = 26.0
const EDGE_BOTTOM: float = 110.0


func _update_edge_people() -> void:
	_places.visible = _view != null and _view.visible and not _hud.is_modal() and not Dialogues.is_open() and not _show.covering()
	if not _places.visible:
		_edge_people.exposure(false)
		_hud.focus_target("")
		if _view != null:
			_view._stealth.show_exposure(false)
			_view.light_button_target("")
		_edge_people.marks = []
		_edge_people.queue_redraw()
		return
	var size: Vector2 = get_viewport().get_visible_rect().size
	var rect: Rect2 = Rect2(Vector2(EDGE_MARGIN, EDGE_MARGIN), size - Vector2(EDGE_MARGIN * 2.0, EDGE_MARGIN + EDGE_BOTTOM))
	var control: Control = get_viewport().gui_get_hovered_control()
	_view.feedback.listeners.clear()
	if control == null and not _pause.visible and not _prologue.showing() and not Clock.menu_open and WorldState.combat.is_empty():
		var run: bool = Input.is_key_pressed(KEY_SHIFT)
		if aiming or (_view.inspect_all and not WorldState.sneak and _view.pointed_target() == ""):
			var codes: Array[String] = []
			for code: String in _view._people:
				if _view._people[code].node.visible:
					codes.append(code)
			_view.feedback.listen(aim_landing() if aiming else _view.hover_cell, aiming, run, codes)
	var exposed: bool = false
	var here: Vector2i = WorldState.noah_cell()
	if WorldState.combat.is_empty() and not _prologue.showing():
		var stopped: bool = WorldState.path.is_empty() and Perception.access_at(here) == "suspicious"
		for who: String in _view._people:
			if not WorldState.npcs.has(who) or not _view._people[who].node.visible:
				continue
			if _view.feedback.heard_once(who):
				_view.feedback.listeners[who] = here
			if stopped and not exposed and Perception.present(who):
				exposed = Perception.danger_at(who, here) >= Perception.DANGER_NOTICE
	_view._stealth.show_exposure(exposed)
	_edge_people.exposure(exposed)
	_edge_people.marks = _view.attention_marks(_camera, rect)
	HuntMark.add(_edge_people.marks, _view, _camera, rect)
	_update_wayfinding(control, rect)
	_edge_people.queue_redraw()


func _update_wayfinding(control: Control, frame: Rect2) -> void:
	var peaceful: bool = WorldState.combat.is_empty()
	var target: String = _view.pointed_target() if control == null and peaceful else ""
	_eye.show_standing(target.trim_prefix("npc:") if target.begins_with("npc:") else "")
	var cell: Vector2i = _view.hover_cell if peaceful and control == null and target == "" else Vector2i(-1, -1)
	if cell.x >= 0:
		target = _hud.zone_target_at(cell)
	_hud.focus_target(target)
	var button: String = _hud.hovered_button_target(control) if peaceful else ""
	_view.light_button_target(button)
	var area: Rect2i
	if peaceful and _errand_label.visible:
		area = Wayfinding.errand_area(WorldState.errand, Errands.current(), Rules.ctx()["zone_rects"])
		if Errands.bringing():
			area = Rect2i(Errands.bring_cell(), Vector2i.ONE)
		var mark: Dictionary = Wayfinding.project_errand(area, _camera, frame)
		if not mark.is_empty():
			_edge_people.marks.append(mark)
	var show_area: bool = control == _errand_label and area.has_area()
	if show_area or target != "" or button != "":
		_service.drop(RUN_HINT)
	var outline: Rect2i = area if show_area else Rect2i()
	if button.begins_with("zone:"):
		outline = Rules.ctx()["zone_rects"][button.trim_prefix("zone:")]
	var preview: bool = not aiming and not Clock.menu_open and not _prologue.showing() and not _pause.visible \
			and not _view.inspect_all and not _view.held and not _replay_menu.visible and not World.skipping
	_places.sneak_preview(_camera, cell if preview else Vector2i(-1, -1), _view._stealth.sight)
	_places.places(_camera, Vector2i(-1, -1) if aiming else cell, peaceful and _view.inspect_all and show_area, outline, _view.noah)
	var speaker: Node3D = _view.visible_speaker(_subtitle.speaker)
	_subtitle.text = speech_text(_subtitle.shown_text(), _subtitle.speaker, speaker == null)
	_places.speech(_subtitle, _camera, speaker, _subtitle.source, frame)


## Сколько миллисекунд кадра отдавать ожиданию.
const SKIP_MS: int = 30


## «Подождать» где угодно — без отрисовки: пока стоит WorldState.wait_until, мир шагает молча
## (World.skipping), сколько успеет за кадр; остановило что-то (шум, новое в подслушанном, заметили,
## бой) или дождался — сохранение и вид заново. Время мира то же, что и при показе.
func _skip_wait() -> void:
	# Ожидание двигает мир в обход часов. На паузе сохраняем и цель, и текущую перемотку.
	if _hud.wants_pause():
		return
	var on: bool = WorldState.wait_until >= 0 and WorldState.combat.is_empty() and not Replay.active \
			and WorldState.catch_offer.is_empty() and WorldState.arc_outcome == ""  # К10
	if on:
		if not World.skipping:
			World.skipping = true
			_waiting_words = "Жду до %s · движение прервёт ожидание" % Clock.format_step(WorldState.wait_until).get_slice(" ", 1)
			_show_toast(_waiting_words)
		Clock.paused = true
		var t0: int = Time.get_ticks_msec()
		while WorldState.wait_until >= 0 and WorldState.combat.is_empty() \
				and WorldState.catch_offer.is_empty() and WorldState.arc_outcome == "" and Time.get_ticks_msec() - t0 < SKIP_MS:
			World.step()
		if WorldState.wait_until >= 0 and WorldState.combat.is_empty() and WorldState.catch_offer.is_empty() \
				and WorldState.arc_outcome == "":
			return
	if not World.skipping:
		return
	World.skipping = false
	if LoopManager.booted:
		LoopManager.save()
	_rebuild_view()
	_on_ticked()


## Пока показывается ход остальных, Ной ждёт: клики и пробел в бою не принимаются.
func _playing() -> bool:
	return _view != null and _view.is_playing()


func _sync_combat_playback() -> void:
	var waiting: bool = _view != null and _view.awaiting_wound()
	if _waiting_for_wound and not waiting:
		_quiet_thoughts.update()
	_waiting_for_wound = waiting
	var throwing: bool = _view != null and _view.throwing()
	var changed: bool = _hud.turn_strip.throwing != throwing
	_hud.turn_strip.throwing = throwing
	var acting: String = _acting_fighter()
	if acting != _hud.turn_strip.acting:
		_hud.turn_strip.acting = acting
		changed = true
	if _hud.playing != _playing():
		_hud.playing = _playing()
	elif changed:
		_hud.turn_strip.refresh(_hud.playing)


## Кто сейчас действует на экране (#536). Между событиями — прежний, чтобы рамка не мигала.
func _acting_fighter() -> String:
	if _view == null or not _playing() or WorldState.combat.is_empty():
		return ""
	var who: String = _view.acting()
	return who if (WorldState.combat["units"] as Dictionary).has(who) else _hud.turn_strip.acting


## Показ боя и ввод: скорость, отложенный щелчок, конец хода сам (#511). Мир здесь не трогаем.
func _combat_flow(delta: float) -> void:
	var playing: bool = _playing()
	var fighting: bool = not WorldState.combat.is_empty()
	var busy: bool = _pause.visible or _hud.is_modal() or _show.blocking() or Clock.menu_open or Replay.active \
			or World.skipping or Development.breakdown_running()
	_set_show_speed(_show_speed(playing, busy))
	if _view != null and playing != _was_playing:
		# Показ кончился — подсказки возвращаются сразу, мышь дёргать не нужно.
		if playing:
			_hovered_before = _hovered_before or _view._battle_hover
		elif _hovered_before and fighting:
			_view._battle_hover = true
		_was_playing = playing
	if not fighting:
		_hovered_before = false
		if _intent.waiting():
			_intent.drop()
	elif _show.blocking() or Replay.active or WorldState.noah_frozen():
		_intent.drop()
	elif _hud.minigame.visible or Combat.is_grab() or CombatDodge.is_asking():
		_intent.drop()  # пошла полоса или ждут ответа — щелчок теперь их
	elif _intent.waiting() and not playing and not busy and Combat.is_noah_turn():
		_run_intent(_intent.take())
	_tick_auto_end(delta, playing or busy)


## Мир ждёт у самого начала нового хода, пока вид доигрывает прошлый (#536): иначе новый ход обрывает
## показ на середине. До этой черты мир живёт, как жил, — после показа ждать остаток раунда не надо.
## Повтор пути и пропуск времени идут своим ходом.
func _sync_show_clock() -> void:
	Clock.awaits_show = not Replay.active and not World.skipping
	Clock.shown_serial = -1 if _playing() else Combat.show_serial


func _show_speed(playing: bool, busy: bool) -> float:
	if not playing or busy or _view.throwing():
		return 1.0
	if Input.is_key_pressed(KEY_SPACE):
		_rushed_at = Time.get_ticks_msec()
		return SHOW_RUSH
	return 1.0


func _set_show_speed(speed: float) -> void:
	if not is_equal_approx(Engine.time_scale, speed):
		Engine.time_scale = speed


func _tick_auto_end(delta: float, wait: bool) -> void:
	var free: bool = not wait and not aiming and not _intent.waiting() and not _hud.minigame.visible
	if free and Combat.is_noah_turn() and Combat.is_won(WorldState.combat):
		_submit("cend")  # драться больше не с кем: бой кончается сам (#678)
		return
	var spent: bool = free and Settings.auto_end_turn and Combat.noah_turn_spent() and not bool(WorldState.combat["second_knife"])
	if not spent:
		if _auto_end >= 0.0:
			_auto_end = -1.0
			_hud.show_turn_ending(0.0)
		return
	if _auto_end < 0.0:
		_auto_end = AUTO_END
	_auto_end -= delta
	_hud.show_turn_ending(_auto_end / AUTO_END)
	if _auto_end <= 0.0:
		_auto_end = -1.0
		_hud.show_turn_ending(0.0)
		_submit("cend")


## Удар по Ною на экране: то, что он собирался сделать, могло стать глупостью.
func _on_contact(_who: String, target: String, kind: String, _at: Vector3) -> void:
	if target == Combat.NOAH and kind in ["blood", "blunt", "grab"] and _intent.waiting():
		_intent.drop()
		_intent.answer(CombatGrid.noah(), "Ноя задели — решай заново")


func _run_intent(it: Dictionary) -> void:
	match int(it["kind"]):
		CombatIntent.Kind.END:
			_submit("cend")
		CombatIntent.Kind.MOVE:
			if not _use_field(BattleReach.Forecast.field_at(it["cell"])):
				_ground_click(it["cell"], false)  # рывок — только щелчком, когда цена на экране
		CombatIntent.Kind.PICK:
			if Combat.can_pick(it["cell"]):
				_submit("cpick:%d,%d" % [it["cell"].x, it["cell"].y])
		CombatIntent.Kind.FALLEN:
			if Combat.can_recover(int(it["fallen"])):
				_submit("crecover:%d" % int(it["fallen"]))
		CombatIntent.Kind.TARGET, CombatIntent.Kind.STAB:
			var uid: String = it["uid"]
			var units: Dictionary = WorldState.combat["units"]
			if not units.has(uid) or str(units[uid]["out"]) != "" or not Combat.noah_sees(uid):
				_intent.answer(CombatGrid.noah(), "Цели уже нет")
			elif int(it["kind"]) == CombatIntent.Kind.STAB:
				if Combat.can_stab(uid):
					_submit("cstab:" + uid)
				else:
					_intent.answer(Combat.pos(WorldState.combat, uid), "Не достать")
			else:
				_strike_at(uid, str(it["part"]))


## Щелчок во время показа: запомнить. Во время чужого хода бойцы стоят не там, где кончат, — помним
## самого бойца, а не клетку.
func _hold_click(hit: FigurePick, part: String) -> void:
	if part != "body":
		return
	if hit.fallen >= 0:
		_intent.hold(CombatIntent.Kind.FALLEN, hit.cell, "", part, hit.fallen)
	else:
		var uid: String = _shown_fighter(hit)
		if uid != "":
			_intent.hold(CombatIntent.Kind.TARGET, hit.cell, uid, part)
		elif CombatGrid.walkable(hit.cell):
			_intent.hold(CombatIntent.Kind.MOVE, hit.cell)
		else:
			_intent.answer(hit.cell, "Туда не пройти")
			return
	_intent.answer(hit.cell)


func _shown_fighter(hit: FigurePick) -> String:
	var units: Dictionary = WorldState.combat["units"]
	for uid: String in units:
		if str(units[uid]["out"]) != "":
			continue
		if hit.body != null:
			if WorldView.Motion.entry(_view, uid).get("body") == hit.body:
				return uid
		elif _view._show_pos.get(uid, Combat.pos(WorldState.combat, uid)) == hit.cell and Combat.noah_sees(uid):
			return uid
	return ""


func _strike_at(uid: String, part: String) -> void:
	var at: Vector2i = Combat.pos(WorldState.combat, uid)
	var plan: Dictionary = _hud.selected_attack(uid, part)
	match str(plan["action"]):
		"stab":
			_intent.answer(at)
			_submit("cstab:" + uid)
		"throw":
			_intent.answer(at)
			_hud.throw_at(uid, str(plan["part"]))
		_:
			if part == "body" and _hud.allows_approach() and _approach(uid):
				return
			_intent.answer(at, str(plan["text"]))


## Подойти к врагу и ударить ножом (#511): шаг — своей командой, удар — следующей, когда Ной дошёл.
func _approach(uid: String, at: Vector2i = Vector2i(-1, -1)) -> bool:
	var plan: Dictionary = BattleReach.approach(uid, BattleReach.Forecast.routes(), at)
	if plan.is_empty():
		return false
	_intent.answer(Combat.pos(WorldState.combat, uid))
	if not (plan["path"] as Array).is_empty():
		var cell: Vector2i = plan["cell"]
		_submit("cmove:%d,%d" % [cell.x, cell.y])
		if WorldState.combat.is_empty() or CombatGrid.noah() != cell:
			return true  # по пути остановили
	if _playing():
		_intent.hold(CombatIntent.Kind.STAB, plan["cell"], uid)
	elif Combat.can_stab(uid):
		_submit("cstab:" + uid)
	return true


## Щелчок по земле в свой ход: лежит нож и шагов хватит — подойти и поднять (#548, #585), иначе — шаг.
func _ground_click(cell: Vector2i, dash: bool = true) -> void:
	var routes: Dictionary = BattleReach.Forecast.routes()
	var stand: Vector2i = CombatNoah.pick_stand(cell, routes)
	if stand.x < 0:
		_step_to(cell, dash)
		return
	_intent.answer(cell)
	if stand != CombatGrid.noah():
		_submit("cmove:%d,%d" % [stand.x, stand.y])
		if WorldState.combat.is_empty() or CombatGrid.noah() != stand:
			return  # по пути остановили
	if _playing():
		_intent.hold(CombatIntent.Kind.PICK, cell)
	elif Combat.can_pick(cell):
		_submit("cpick:%d,%d" % [cell.x, cell.y])


## Предмет на поле (#609): рядом — сделать, дальше — подойти за свои шаги и сделать. false — не предмет.
func _use_field(fa: Dictionary) -> bool:
	if fa.is_empty():
		return false
	var stand: Vector2i = BattleReach.Forecast.field_stand(fa, BattleReach.Forecast.routes())
	if stand.x < 0:
		_intent.answer(CombatGrid.from_world(fa["cell"]), "Слишком далеко")
		return true
	if stand != CombatGrid.noah():
		_submit("cmove:%d,%d" % [stand.x, stand.y])
		if WorldState.combat.is_empty() or CombatGrid.noah() != stand:
			return true  # по пути остановили
	if _playing():
		_intent.hold(CombatIntent.Kind.MOVE, CombatGrid.from_world(fa["cell"]))
	else:
		_submit("cuse:%s,%s" % [fa["object"], fa["action"]])
	return true


func _step_to(cell: Vector2i, dash: bool = false) -> void:
	if dash:
		var way: Array[Vector2i] = BattleReach.Forecast.dash_path(cell)
		for _i: int in BattleReach.Forecast.dashes_for_path(WorldState.combat, way):
			_submit("cdash")  # своих шагов не хватит: рывок за силы (#640)
	# Считаем заново: клетки поля во время показа не обновлялись.
	_intent.answer(cell, BattleReach.refusal(cell, BattleReach.Forecast.routes()))
	_submit("cmove:%d,%d" % [cell.x, cell.y])


func _submit(cmd: String) -> void:
	if Combat.is_noah_turn():
		_own_show = cmd != "cend"
	if cmd.begins_with("cface:"):
		_auto_end = -1.0
	if not cmd.begins_with("talk:") and not cmd.begins_with("look:"):
		_talk_to = ""  # другая команда — передумал заговаривать
	Replay.stop("player")  # игрок что-то сделал сам — повтор кончился
	# Маршрут нужно взять до команды, пока все бойцы ещё на исходных местах.
	if cmd.begins_with("cmove:") and _view != null and Combat.is_noah_turn() and not _playing() and not _quiet():
		var coords: PackedStringArray = cmd.trim_prefix("cmove:").split(",")
		if coords.size() == 2:
			_view.prepare_walk(Vector2i(int(coords[0]), int(coords[1])))
	if cmd.begins_with("cstab:") and _view != null and Combat.is_noah_turn() and not _playing() and not _quiet():
		_view.prepare_stab(cmd.trim_prefix("cstab:"))
	World.submit(cmd)
	# В ходе боя, в разговоре и при поимке с откупом время стоит — применить команду сразу.
	if Combat.waits_for_noah() or Dialogues.is_open() or Catches.offer_open():
		World.step()
	elif _hud.wants_pause():
		World.apply_queued()  # журнал открыт: команда применяется, мир не шагает


# --- сцена ----------------------------------------------------------------

func _setup_environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.12, 0.12, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.6, 0.62)
	env.ambient_light_energy = 0.6
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
	sun.shadow_enabled = true
	sun.light_energy = 0.9
	add_child(sun)


## Ортографическая камера под углом сверху, ракурс фиксированный, только приближение.
func _setup_camera() -> void:
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = _zoom
	_camera.rotation_degrees = Vector3(-50.0, 45.0, 0.0)
	_camera.near = 0.1
	_camera.far = 200.0
	add_child(_camera)
	_camera.make_current()


func _setup_labels() -> Array[CanvasLayer]:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	_hud_label = _make_label(15)
	_hud_label.position = Vector2(12, 10)
	layer.add_child(_hud_label)
	_log = _make_label(14)
	_log.anchor_top = 1.0
	_log.anchor_bottom = 1.0
	_log.offset_left = 12.0
	_log.offset_top = -230.0
	layer.add_child(_log)
	_combat_hud = ActionPreview.new()
	layer.add_child(_combat_hud)
	_intent = CombatIntent.new()
	layer.add_child(_intent)
	_combat_hud.view = _view
	_intent.view = _view
	_errors = _make_label(14)
	_errors.anchor_left = 1.0
	_errors.anchor_right = 1.0
	_errors.offset_left = -620.0
	_errors.offset_top = 10.0
	_errors.autowrap_mode = TextServer.AUTOWRAP_WORD
	_errors.custom_minimum_size = Vector2(600, 0)
	_errors.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
	layer.add_child(_errors)
	_errand_label = _make_label(15)
	_errand_label.position = Vector2(14, 12)
	_errand_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_errand_label.add_theme_color_override("font_color", Color(0.9, 0.85, 0.75))
	layer.add_child(_errand_label)
	_sun = DayTasks.DayArc.new()
	layer.add_child(_sun)
	# Щелчок по лицу Ноя — его страница в журнале.
	_noah_face = NoahFace.new()
	_noah_face.opened.connect(func() -> void: _hud.show_journal_page("Ной"))
	_noah_face.people_opened.connect(func() -> void: _hud.show_journal_page("Люди"))
	layer.add_child(_noah_face)
	_journal_hint = _key_hint(_noah_face, "J", Vector2(90, 108))
	# Кто виден Ною, но за краем кадра, — метка у края экрана (камера ближе, взгляд длиннее кадра).
	_edge_people = EdgeMarks.new()
	_edge_people.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edge_people.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_edge_people)
	# Глазок: видно ли Ноя там, где он стоит (свет клетки; замер или в укрытии — глаз закрыт).
	_eye = VisEye.new()
	_eye.cover_pressed.connect(_press_cover)
	_eye.anchor_top = 1.0
	_eye.anchor_bottom = 1.0
	_eye.offset_left = 128.0
	_eye.offset_top = -78.0
	_eye.offset_right = 176.0
	_eye.offset_bottom = -50.0
	layer.add_child(_eye)
	# Отдельный слой поверх панелей. Длинные строки растут вверх от кнопок, не перекрывая друг друга.
	var front: CanvasLayer = CanvasLayer.new()
	front.layer = layer.layer + 1
	add_child(front)
	_messages = VBoxContainer.new()
	_messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_messages.anchor_left = 0.06
	_messages.anchor_right = 0.94
	_messages.anchor_top = 1.0
	_messages.anchor_bottom = 1.0
	_messages.offset_top = -115.0
	_messages.offset_bottom = -115.0
	_messages.grow_vertical = Control.GROW_DIRECTION_BEGIN
	front.add_child(_messages)
	_toast = MessageLine.new()
	_subtitle = MessageLine.new()
	_thought = _make_label(19)
	for line: Label in [_toast, _thought]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.visible = false
		_messages.add_child(line)
	_style_label(_toast, 20)
	_cursor_note = preload("res://scenes/interactions/card.gd").new()
	_style_label(_cursor_note, 16)
	_cursor_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_note.visible = false
	_cursor_note.add_theme_stylebox_override("normal", _caption_paper())
	front.add_child(_cursor_note)
	_service = MessageLine.new()
	_service.replace_only = true
	_service.visible = false
	_service.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_service.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_service.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_service.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_service.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_service.offset_left = -380.0
	_service.offset_right = -18.0
	_service.offset_top = 100.0
	_style_label(_service, 14)
	_service.add_theme_color_override("font_color", SERVICE_COLOR)
	front.add_child(_service)
	_places = Wayfinding.new()
	_edge_people.add_child(_places)
	_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_places.add_child(_subtitle)
	_style_label(_subtitle, 18)
	_subtitle.add_theme_color_override("font_color", Color(0.85, 0.72, 0.48))
	_thought.add_theme_color_override("font_color", Color(0.92, 0.84, 0.66))
	_ctrl_hint = _key_hint(_eye, "Ctrl", Vector2(6, -24))
	# «Повторить путь» сразу после возврата: подсказка, пока Ной ничего не сделал.
	feather = JournalFeather.new()
	feather.anchor_top = 1.0
	feather.anchor_bottom = 1.0
	feather.offset_left = 41.0
	feather.offset_right = 83.0
	feather.offset_top = -190.0
	feather.offset_bottom = -148.0
	feather.pressed.connect(func() -> void:
		feather.drop()
		if not _hud.is_modal() and not _show.blocking():
			_hud.show_journal_page("Память"))
	layer.add_child(feather)
	_replay_hint = ReplayChip.new()
	_replay_hint.anchor_top = 1.0
	_replay_hint.anchor_bottom = 1.0
	_replay_hint.offset_left = 132.0
	_replay_hint.offset_top = -24.0
	_replay_hint.offset_bottom = -2.0
	_replay_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_replay_hint.hide()
	_replay_hint.gui_input.connect(_replay_click)
	front.add_child(_replay_hint)
	_edge_tone = EdgeTone.new()
	_edge_tone.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edge_tone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_edge_tone)
	layer.move_child(_edge_tone, 0)  # под всем интерфейсом
	return [layer, front]


## Мысли Ноя (раздел 14) и граница мест (раздел 9): шаг Ноя — сдвинулся с клетки или начал
## действие; вошёл туда, где доступ хуже, — мысль вида border; тон по краю — по доступу клетки.
func _update_thoughts(delta: float) -> void:
	var cell: Vector2i = WorldState.noah_cell()
	if cell != _last_cell or (WorldState.busy_action != "" and WorldState.busy_action != _last_busy):
		Thoughts.step_taken()
	_last_busy = WorldState.busy_action
	if cell != _last_cell:
		_last_cell = cell
		var acc: String = Perception.access_at(cell)
		var rank: Dictionary = {"allowed": 0, "suspicious": 1, "forbidden": 2}
		if int(rank[acc]) > int(rank[_last_access]) and WorldState.combat.is_empty():
			_think("border", Thoughts.border_text(acc, Perception.zone_thought(cell)))
		_last_access = acc
	_edge_tone.set_level({"allowed": 0, "suspicious": 1, "forbidden": 2}[_last_access] \
			if WorldState.combat.is_empty() else 0)
	if not _messages.visible or _hud.skill_panel.visible:
		_thought.visible = false
		return
	# Несрочную подсказку оставляем до возвращения камеры. Опасность и цену показываем сразу.
	var defer: bool = (_hud.dialogue.visible or Clock.menu_open or _hud.journal.visible or not WorldState.combat.is_empty()) and \
			str(Thoughts.current.get("kind", "")) in ["hunger", "sleepy", "lead_open", "lead_closed", "guess"]
	Thoughts.tick(0.0 if _prologue.showing() or defer else delta)
	if _prologue.showing() and int(Thoughts.current.get("rank", -1)) == Thoughts.rank_of("guess"):
		_thought.visible = false
		return
	var busy: bool = _hud.dialogue.visible or Clock.menu_open or _hud.journal.visible or (not WorldState.combat.is_empty() and defer)
	_thought.visible = Thoughts.text() != "" and (not busy or str(Thoughts.current.get("kind", "")) in [
			"poison", "poison_half", "collapsing", "last_warning", "sleep_warning"])
	if _thought.visible:
		_cursor_note.hide()
		_service.drop(RUN_HINT)
	_thought.text = "«%s»" % Thoughts.text() if _thought.visible else ""
	if _thought.visible and Thoughts.text().contains("\n"):
		var lines: PackedStringArray = Thoughts.text().split("\n")
		lines[0] = "«%s»" % lines[0]
		_thought.text = "\n".join(lines)
	if _thought.visible:
		var kind: String = str(Thoughts.current.get("kind", ""))
		_thought.add_theme_color_override("font_color", Thoughts.color_of(kind))
		var seq: int = int(Thoughts.current.get("seq", -1))
		if seq != _flinch_seq:
			_flinch_seq = seq
			if Thoughts.flinches(kind):
				_noah_face.flinch()
			if kind == "killer_seen":
				_noah_face.recognize()


## Подпись клавиши (#337): после трёх нажатий не гаснет, а тускнеет на том же месте (ревью UX 17.12, N7).
const KEY_DIM: float = 0.38


static func key_alpha(key: String) -> float:
	return 1.0 if Settings.needs_hint(key) else KEY_DIM


func _key_hint(parent: Control, key: String, pos: Vector2) -> Label:
	var hint: Label = _make_label(16)
	hint.position = pos
	hint.text = key
	hint.modulate.a = key_alpha(key)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_color_override("font_color", Color(0.92, 0.84, 0.66))
	parent.add_child(hint)
	return hint


const ALT_TIP: String = "Alt — все имена и дела"
const SHIFT_TIP: String = "Shift + клик — бежать"
## Сколько мышь стоит на месте, прежде чем у курсора появится подсказка клавиши (с).
const CURSOR_REST: float = 0.8


## Строка у курсора: пятно смерти — сразу и ярко; подсказка клавиши — когда мышь постояла, тускло после
## трёх нажатий. Над окнами и кнопками — ничего.
static func _caption_paper() -> StyleBoxTexture:
	const Print = preload("res://scenes/engraving.gd")
	var paper: StyleBoxTexture = Print.plate("black")
	paper.content_margin_left = 11
	paper.content_margin_right = 11
	return paper


func _update_cursor_note(delta: float) -> void:
	var mouse: Vector2 = get_viewport().get_mouse_position()
	if mouse.distance_to(_rest_at) > 4.0:
		_rest_at = mouse
		_rest = 0.0
	else:
		_rest += delta
	var text: String = ""
	var alpha: float = 1.0
	var free: bool = not Clock.menu_open and not _show.blocking() and not _pause.visible \
			and not _thought.visible and not _service.visible and not _hud.is_modal() and get_viewport().gui_get_hovered_control() == null and not aiming
	if free:
		text = _view.hovered_death()
	var info: Dictionary = {}
	if text == "" and free and _marks and not _prologue.showing():
		text = _marks.hint()
		if not text.is_empty(): info = _marks.card
	if text == "" and free and WorldState.sneak and WorldState.combat.is_empty() and _view.inspect_all and _places.visible:
		text = _places.warning
	if text == "" and free and _rest >= CURSOR_REST and not _prologue.showing() and not _view.inspect_all:
		var key: String = ""
		if _view.pointed_target().begins_with("npc:") and WorldState.combat.is_empty():
			text = ArcData.npc_name(_view.pointed_target().trim_prefix("npc:")) + " · Действия"
		elif _view.pointed_target() != "":
			key = "Alt"
			text = ALT_TIP if Settings.needs_hint("Alt") and _view.cells.field_hover.is_empty() else ""  # выучил — не повторяем (#581)
		elif WorldState.combat.is_empty() and WorldState.sneak:
			text = ""  # риск и запрет — знаком на клетке (Wayfinding, #581), словами — по Alt
		elif WorldState.combat.is_empty() and not Body.hungry() and Settings.needs_hint("Shift") and Grid.is_walkable(_view.hover_cell) \
				and Rules.dist(WorldState.noah_cell(), _view.hover_cell) > Actions.NEAR:
			key = "Shift"
			text = SHIFT_TIP
		alpha = key_alpha(key) if key != "" else 1.0
	_cursor_note.call("present", text, info)
	_cursor_note.visible = text != ""
	if not _cursor_note.visible:
		return
	_cursor_note.modulate.a = alpha
	_cursor_note.size = Vector2.ZERO
	var area: Vector2 = get_viewport().get_visible_rect().size
	var at: Vector2 = mouse + Vector2(18, 20)
	if text == _places.warning and not _places._trail.is_empty():
		var end: Vector2 = _places._trail[-1]
		at = end + Vector2(42, -0.5 * _cursor_note.size.y)
		if at.x + _cursor_note.size.x > area.x - 8:
			at.x = end.x - _cursor_note.size.x - 42
		at.y = minf(at.y, area.y - _cursor_note.size.y - 128)
		if Rect2(at, _cursor_note.size).grow(12).has_point(mouse):
			at.y = mouse.y - _cursor_note.size.y - 30
	at.x = clampf(at.x, 4.0, maxf(4.0, area.x - _cursor_note.size.x - 4.0))
	at.y = clampf(at.y, 4.0, maxf(4.0, area.y - _cursor_note.size.y - 4.0))
	_cursor_note.position = at


## Кнопка «Бросить камень»: прицел. Взгляд Ноя застывает — сменить сторону можно, только выйдя из прицела.
func start_aim() -> void:
	if aiming:
		end_aim()  # та же кнопка ещё раз — опустить руку
		return
	if not Actions.can_start("b:stone") or _hud.is_modal() or WorldState.noah_frozen() \
			or not WorldState.combat.is_empty() or Replay.active:
		return
	_aim_base = _view.body_angle() if _view != null else 0.0
	if _view != null:
		_view.facing_locked = true
	aim_angle = _aim_base
	_aim_cells = Actions.stone_cells(aim_angle)
	aiming = true
	if _stone_aim == null:
		_stone_aim = StoneAim.new()
		add_child(_stone_aim)
	_stone_aim.show_cells(_aim_cells)
	if _view != null and _view.figure != null:
		_view.figure.aim(true)


## Опустить руку без броска: тело возвращается туда, куда смотрело.
func end_aim() -> void:
	if not aiming:
		return
	aiming = false
	if _view != null:
		_view.facing_locked = false
		_view.face_angle(_aim_base)
	_aim_cells.clear()
	if _stone_aim != null:
		_stone_aim.hide_aim()
	if _view != null and _view.figure != null:
		_view.figure.aim(false)


## Куда упадёт камень при щелчке сейчас (метка под курсором).
func aim_landing() -> Vector2i:
	return Actions.stone_landing(_view.hover_cell if _view != null else DeathMark.NO_CELL, _aim_cells)


## Бросить в клетку под курсором (или в ближайшую, куда долетит).
func throw_stone() -> void:
	var landing: Vector2i = aim_landing()
	end_aim()
	if landing != DeathMark.NO_CELL:
		var off: Vector2i = landing - WorldState.noah_cell()
		_view.face_angle(atan2(float(off.y), float(off.x)))  # бросил — стоит лицом туда
		_submit("action:" + Actions.stone_id(landing))


func _update_aim() -> void:
	# Камень пропал, началось окно, бой или показ — прицел снимается сам.
	if _hud.is_modal() or not WorldState.combat.is_empty() or _show.blocking() or not Actions.can_start("b:stone"):
		end_aim()
		return
	if _view != null:
		var mouse: Vector2 = get_viewport().get_mouse_position()
		_view.hover_cell = _cell_under(mouse)
		turn_aim(_ground_angle(mouse))
	_stone_aim.show_landing(aim_landing())


## Ной в прицеле поворачивается за мышью (want — угол на точку под курсором), не дальше STONE_TURN от опоры;
## конус и тело — по новому углу.
func turn_aim(want: float) -> void:
	var angle: float = Actions.aim_angle(_aim_base, want)
	_view.face_angle(angle)
	if absf(angle_difference(angle, aim_angle)) < 0.002:
		return
	aim_angle = angle
	var cells: Array[Vector2i] = Actions.stone_cells(aim_angle)
	if cells != _aim_cells:
		_aim_cells = cells
		_stone_aim.show_cells(_aim_cells)


## Угол от Ноя на точку земли под курсором (рад, как у клеток: от оси x к оси y).
func _ground_angle(screen_pos: Vector2) -> float:
	var origin: Vector3 = _camera.project_ray_origin(screen_pos)
	var ray: Vector3 = _camera.project_ray_normal(screen_pos)
	if absf(ray.y) < 0.0001:
		return aim_angle
	var ground: Vector3 = origin + ray * (-origin.y / ray.y)
	var noah: Vector3 = WorldView.cell_center(WorldState.noah_cell())
	if Vector2(ground.x - noah.x, ground.z - noah.z).length_squared() < 0.04:
		return aim_angle
	return atan2(ground.z - noah.z, ground.x - noah.x)


## Ввод в прицеле: левая — бросок, правая и Esc — опустить руку. true — ввод съеден.
func _aim_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			throw_stone()
			return true
		if event.button_index == MOUSE_BUTTON_RIGHT:
			end_aim()
			return true
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		end_aim()
		return true
	return false


func _make_label(size: int) -> Label:
	var l: Label = Label.new()
	_style_label(l, size)
	return l


func _style_label(l: Label, size: int) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color.BLACK)


func _use_camp_light() -> void:
	if _camp_light == null:
		_camp_light = CampLight.new()
		_camp_light.bind(self)
	_camp_light.update()


func _make_view() -> WorldView:
	if not ArcData.map().get("painted_camp", false):
		return WorldView.new()
	_use_camp_light()
	var camp := preload("res://scenes/levels/story_view.gd").new()
	camp.cam = _camera
	camp.layout = preload("res://scenes/levels/camp_grid.gd").new()
	# На сюжетной карте интерактивны объекты арки, без команд полигона.
	camp.layout.footprint.clear()
	for id: String in Actions.object_cells:
		camp.layout.anchors[id] = Vector2(Actions.object_cells[id]) + Vector2(.5, .5)
	return camp


## После отката сцена мира пересоздаётся целиком. Пока идёт показ смерти, вид держит последний миг
## старого мира — пересоберётся, когда показ кончится (_after_death_show).
func _rebuild_view() -> void:
	if _show != null and _show.holding():
		return
	var first_view: bool = _view == null
	if _view != null:
		_view.queue_free()
	_view = _make_view()
	_view.figure_labels().speech = _subtitle
	_view.figure_labels().lines = _messages
	add_child(_view)
	var signs := preload("res://scenes/environment_signs.gd").new()
	_view.add_child(signs)
	signs.bind(_view)
	_marks = InteractionMarks.new()
	_view.add_child(_marks)
	_marks.bind(_view, _hud)
	if _show != null:
		_show.watch(_view)
	# Уже до первого _process луч должен идти от камеры над лагерем.
	if first_view:
		_camera.position = _view.noah.position + _camera.global_basis.z * CAMERA_DISTANCE
	_view.said.connect(_on_told)
	_view.contact_shown.connect(_on_contact)
	_intent.clear()
	_intent.view = _view
	if _combat_hud != null:
		_combat_hud.view = _view
	_sneak_on = WorldState.sneak


## Смерть посчитана, мир ещё прежний: показ последнего мига (DeathShow). Пассивный прогон и
## расчёт срыва ничего не показывают; срыв и конец игры — своя подача (DeathShow.begin это знает).
func _on_death_presenting(info: Dictionary) -> void:
	if _quiet() or _view == null:
		return
	_view.visible = true
	_view.memory.advance(0.0, false)
	if _show.begin(info, _view):
		Clock.paused = true  # до следующего кадра мир не шагает
		var bc: Array = info.get("by_cell", [])
		death_focus = Vector2i(int(bc[0]), int(bc[1])) if bc.size() == 2 else NO_FOCUS


## Показ смерти кончился: вид — заново по восстановленному миру, дальше флешбек.
func _after_death_show() -> void:
	death_focus = NO_FOCUS
	var info: Dictionary = _restored_info
	_restored_info = {}
	if info.is_empty():
		_rebuild_view()
		_on_ticked()
		return
	_on_world_restored(info)


## Срыв применён (#219): сразу откат в выбранную точку — сохранить, вид заново, строка Ноя, куда проснулся.
func _on_broke_down(_voluntary: bool) -> void:
	if LoopManager.booted:
		LoopManager.save()
	_on_world_restored({"reason": "breakdown", "point": Head.current_point})


func _on_world_restored(info: Dictionary) -> void:
	_replay_option = ReplayHint.UNKNOWN
	_prologue = PrologueView.new()
	_hud.focus_button("")
	_sleep.clear()
	if str(info.get("reason", "")) == "death" and _show.holding():
		_restored_info = info  # вид держит последний миг — применить, когда показ кончится
		return
	Thoughts.clear()
	_on_waking.clear()
	_thought.visible = false
	_toast.clear()
	_day = DayTasks.new()
	if _combat_hud != null:
		_combat_hud.clear()
	_subtitle.clear()
	_echoes.restart(str(info.get("reason","")))
	_hud.card_changes = _quiet_thoughts.card_changes() if info.get("reason") == "death" else ""
	_quiet_thoughts.reset()
	_hud.return_line = _return_words() if info.get("reason") in ["death", "breakdown"] or not Head.skill_deal.is_empty() else ""
	_last_access = Perception.access_at(WorldState.noah_cell())
	_last_cell = WorldState.noah_cell()
	_rebuild_view()
	_on_ticked()
	_log_lines.clear()
	_log.text = ""
	var point_id: String = str(info.get("point", ""))
	if point_id == "":
		return  # в прологе ещё нет точки возврата
	var where: String = "%s, %s" % [DayTasks.moment_words(maxi(0, Snapshots.point_step(point_id))), Snapshots.point_label(point_id)]
	match str(info.get("reason", "")):
		"death":
			# Флешбек из стоп-кадров глазами Ноя; строка о смерти и возврате словами Ноя (U2) —
			# после него: в шапке карт или мыслью. Кадров нет (без графики, срыв) — только заливка.
			if not _quiet() and not Development.breakdown_running() and _show.play_return():
				_toast.clear()  # строка прошлой жизни под флешбеком не висит
			else:
				_show.clear_pending()
				_splash = _hud.splash_death(Head.deaths.size())
				if _show.enabled() and not Development.breakdown_running():
					_show.start_phantom()
					_view.slump_after_return()
			_return_thought()
			_last_access = Perception.access_at(WorldState.noah_cell())
		"breakdown":
			# Срыв без прогона (#219): заливка и строка Ноя — где он проснулся.
			_show.clear_pending()
			_splash = _hud.splash_death(Head.deaths.size())
			_return_thought()
		"new_game":
			_show_service("Новая игра → %s" % where)
		"next_arc":
			_show_service("%s → %s" % [ArcData.arc_title(str(info.get("arc", ""))), where])
		"restart_arc":
			_show_service("Арка заново → %s" % where)
		"forgive":
			_show_service("Назад на неделю → %s" % where)


## Ной только что умер, а рядом обычный день: ближайший, кто гоняет бездельников, бросает ему своё
## обычное (npcs.json → idler_line). В той же точке — те же слова, каждый раз. Если рядом и так вот-вот
## заговорят по распорядку — молчим. Только показ.
func _greet_return() -> void:
	if _quiet() or _view == null or not WorldState.combat.is_empty() or Foresight.someone_speaks_soon(WorldState.step):
		return
	var who: String = ""
	var near: float = GREET_METRES
	for code: String in Errands.idler_lines:
		if not Perception.present(code) or not Perception.can_see(code, "noah") or _view.visible_speaker(code) == null:
			continue
		var away: float = Grid.metres(WorldState.person_cell(code), WorldState.noah_cell())
		if away <= near:
			who = code
			near = away
	if who != "":
		_show_subtitle(str(Errands.idler_lines[who]), who)


const GREET_METRES: float = 8.0


## Мысль ждёт закрытия карт: пока они видны, _update_thoughts не расходует время показа.
func _return_thought() -> void:
	var thoughts: Array[Dictionary] = []
	if Growth.on_edge():
		thoughts.append({"kind": "last_warning", "text": Growth.edge_thought()})
	if Body.warn_before_night():
		thoughts.append({"kind": "sleep_warning", "text": Body.night_thought()})
	if bool(Head.last_death().get("further", false)):
		thoughts.append({"kind": "further", "text": LifeWords.further_mark() + "."})
	_quiet_thoughts.after_return(thoughts, _hud.return_line, not Head.skill_deal.is_empty())


func _on_ticked() -> void:
	if _camp_light != null:
		_camp_light.update()
	# Отпечаток мира — только в отладке (F3): sha256 всего мира на каждый шаг (аудит Fable 11 декабря 2026, П5).
	if Hud.debug:
		_fingerprint = WorldState.fingerprint().substr(0, 8)
	if _show != null and _show.holding():
		return  # показ смерти: интерфейс нового мира — после него
	Prologue.collect(_prologue.pending)
	_check_killer_seen()
	if _view != null:
		_view.refresh()
	# Расчёт уже знает исход. Портрет цели должен остаться до прилёта ножа.
	_sync_combat_playback()
	_day.update_errand(_errand_label)
	if not _waiting_for_wound:
		_quiet_thoughts.update()
	var confirming: bool = _day.confirming
	_noah_face.busy_bar.value = _day.progress()
	_noah_face.busy_bar.visible = WorldState.busy_action != ""
	if confirming and not _day.confirming:
		_toast.drop(DayTasks.CONFIRM)
	_hud.refresh()


## Узнавание убийцы (#121): в новой жизни Ной впервые видит того, кто убил его в последний раз в этой
## арке, — мысль вида killer_seen (группа «память»: портрет вздрагивает). Раз за жизнь; только показ.
func _check_killer_seen() -> void:
	if _killer_seen_life == Head.life:
		return
	var by: String = killer_to_recognize()
	if by != "" and Perception.can_see("noah", by):
		_killer_seen_life = Head.life
		Head.noah_thought.emit("killer_seen", Thoughts.killer_seen_text(ArcData.npc_name(by)))


## Кого Ной должен узнать в этой жизни: человек, убивший его в последний раз в этой арке, на месте; иначе пусто.
static func killer_to_recognize() -> String:
	var last: Dictionary = Head.last_death()
	if last.is_empty() or str(last.get("arc", "")) != Head.arc:
		return ""
	var by: String = Head.death_by_of(last)
	if not WorldState.npcs.has(by) or str(WorldState.npcs[by]["out"]) != "":
		return ""
	return by


## Мир шагает не для показа (расчёт срыва, сборка снимков): сигналы не трогают экран (аудит 11.12, К9).
## Строка боя для игрока (Combat.told сразу или WorldView.said по ходу показа): в ленту,
## слово над бойцом; ранили Ноя — портрет вспыхивает.
func _on_told(text: String, who: String, word: String) -> void:
	if _quiet() or _combat_hud == null:
		return
	if _view != null and _view.defer_knife_line(text, who, word):
		return
	_combat_hud.report(text, who, word)
	if word != "" and _view != null:
		_combat_hud.impact(who, word)
		_view.float_word(who, word)
	if who == Combat.NOAH and word in NOAH_HURT_WORDS:
		_flash_face()


func _flash_face() -> void:
	if _noah_face != null:
		_noah_face.flash()


func _quiet() -> bool:
	return RunState.simulating or RunState.building or Replay.skipping_path()


func _think(kind: String, text: String) -> void:
	if _quiet():
		return
	if Body.asleep() and kind in AFTER_SLEEP:
		_on_waking[kind] = text
		return
	Thoughts.push(kind, text)


func _log_line(text: String) -> void:
	if _quiet():
		return
	_log_lines.append("%s  %s" % [Clock.format_step(WorldState.step), text])
	while _log_lines.size() > 8:
		_log_lines.remove_at(0)
	_log.text = "\n".join(_log_lines)


func _on_arc_ended(_outcome: String, record: Dictionary) -> void:
	_sleep.clear()
	_hud.show_arc_end(record)


func _on_arc_choice(choice: String) -> void:
	match choice:
		"next":
			_hud.hide_arc_end()
			LoopManager.next_arc()
		"new_game":
			_hud.hide_arc_end()
			LoopManager.new_game_fresh_seed()
		"restart_arc":
			_hud.hide_arc_end()
			LoopManager.restart_arc()
		"forgive":
			_hud.hide_arc_end()
			LoopManager.forgive()
		"save_path":
			_show_service(Paths.save_life_as_path(LoopManager.last_record()))


func _show_data_errors() -> void:
	if World.data_errors.is_empty():
		_errors.text = ""
		return
	var shown: Array[String] = World.data_errors.slice(0, 8)
	_errors.text = "Ошибки в данных арки (%d):\n%s" % [World.data_errors.size(), "\n".join(shown)]


## Реплика того, кого не видно (#357): с именем, если Ной этого человека знает (есть карточка в «Людях»);
## видно — висит над ним, имя не нужно.
static func speech_text(line: String, who: String, unseen: bool) -> String:
	if line == "" or not unseen or who == "" or who == "noah" or not Head.faces.has(who):
		return line
	var shown: String = ArcData.npc_name(who)
	return line if shown == "" or shown == who else "%s: %s" % [shown, line]


func _show_subtitle(text: String, who: String = "noah") -> void:
	if _quiet():
		return
	_subtitle.push(text, who, WorldState.person_cell(who))


## Запись прошлой жизни меняется при восстановлении мира. В каждом кадре
## проверяем только доступность повтора, поиск боя нужен один раз за жизнь.
func _replay_click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_replay_hint.accept_event()
		if not _hud.is_modal() and not _show.blocking() and not _pause.visible and not Replay.active:
			_request_replay(event.shift_pressed)


func _request_replay(fight: bool) -> void:
	if _hud.is_modal():
		SessionLog.replay_denied("modal")
		return
	var lives: Array[int] = Replay.lives_here()
	if lives.is_empty():
		_replay_denied("no_recording")
	elif not fight and Replay.can_start():
		Clock.paused = true
		_replay_hint.hide()
		_replay_menu.open(lives[0])
	else:
		_start_replay(lives[0], fight and Replay.has_fight(lives[0]))


func _update_replay_hint() -> void:
	_replay_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE if Replay.active or _hud.skill_panel.visible else Control.MOUSE_FILTER_STOP
	if _show.blocking() or Clock.menu_open or _replay_menu.visible:
		_replay_hint.hide()
		return
	if Replay.active and not WorldState.combat.is_empty():
		_replay_hint.text = "Повтор боя, ход %d — клик или клавиша: дальше сам" % int(WorldState.combat["turn"])
		_replay_hint.about = ""
		_replay_hint.running(int(WorldState.combat["turn"]))
		_replay_hint.show()
		return
	var cards: bool = _hud.skill_panel.visible
	if (_hud.is_modal() and not cards) or not Head.recordings.has(Head.current_point) \
			or _replay_option == ReplayHint.NONE or not Replay.can_start():
		if _replay_hint.visible and not _hud.is_modal() and not Replay.active and WorldState.combat.is_empty():
			var blocker: String = Replay.start_blocker()
			if blocker == "expired":
				_show_service("Время повтора истекло")
			elif blocker == "acted":
				_show_service("Путь изменён · повтор доступен до первого действия")
		_replay_hint.hide()
		return
	if _replay_option == ReplayHint.UNKNOWN:
		var lives: Array[int] = Replay.lives_here()
		if lives.is_empty():
			_replay_option = ReplayHint.NONE
			_replay_hint.hide()
			return
		_replay_option = ReplayHint.FIGHT if Replay.has_fight(lives[0]) else ReplayHint.PATH
	var key: String = "После выбора — R" if cards else "[R] Повторить путь"
	var fight: String = " · Shift+R — к бою" if not cards and _replay_option == ReplayHint.FIGHT else ""
	var elapsed: int = maxi(0, WorldState.step - Snapshots.point_step(Head.current_point))
	var left: int = maxi(0, ArcData.replay_window_minutes() - elapsed / Clock.STEPS_PER_MINUTE)
	var remaining: String = "%d мин" % left if left > 0 else "последний миг"
	_replay_hint.text = "%s%s · до первого действия · %s" % [key, fight, remaining]
	_replay_hint.offer(float(left) / maxf(1.0, ArcData.replay_window_minutes()), fight != "", cards)
	_replay_hint.about = "Выбери, до какого момента повторить путь. Доступно, пока Ной только смотрел."
	_replay_hint.show()


## Вид игрока: без чисел. Время — по наведению на солнце, стресс — по лицу Ноя.
func _update_player_view() -> void:
	if _text_percent != Settings.text_percent:
		_text_percent = Settings.text_percent
		for l: Label in [_thought, _toast, _subtitle, _service, _cursor_note, _combat_hud._hover, _hud.minigame.label]:
			var base: int = 19 if l == _thought or l == _subtitle or l == _toast else 16
			l.add_theme_font_size_override("font_size", Settings.reading_size(base))
	var player: bool = not Hud.debug
	_errand_label.visible = player and not _hud.skill_panel.visible
	_sun.visible = player
	_eye.visible = player and WorldState.combat.is_empty() and not _hud.is_modal()
	_ctrl_hint.visible = not _prologue.showing()
	_journal_hint.visible = not _prologue.showing()
	_ctrl_hint.modulate.a = key_alpha("Ctrl")
	_journal_hint.modulate.a = key_alpha("J")
	_noah_face.visible = player and not Catches.offer_open()
	_update_replay_hint()
	if not player:
		return
	_sun.set_step(WorldState.step)
	_sun.tooltip_text = _time_words()
	# Фантомная боль после возврата — лицом и оттенком портрета (край экрана — тон места).
	var pain: float = _show.phantom_left()
	_noah_face.show_state(_day, pain, _hud.noah_page.is_visible_in_tree())
	_eye.set_level(-1 if WorldState.hidden or Perception.frozen() else Senses.light_at(WorldState.noah_cell()),
			WorldState.sneak, _eye_action())


func _eye_action() -> String:
	if _hud.cover_on_eye.is_empty() or not WorldState.combat.is_empty() or _hud.is_modal() \
			or Clock.menu_open or Replay.active or World.skipping or WorldState.noah_frozen() \
			or _pause.visible or _show.blocking() or _prologue.showing():
		return ""
	return _hud.cover_on_eye if WorldState.hidden == (_hud.cover_on_eye == "b:unhide") else ""


func _press_cover(id: String) -> void:
	if id == _eye_action() and not World.queue.has("action:" + id) and Actions.can_start(id):
		_hud.press_button_id(id)


## «второй день, к вечеру» — время словами, без часов.
func _time_words() -> String:
	var t: Dictionary = Clock.step_to_time(WorldState.step)
	var part: String = {"morning": "утро", "noon": "день", "evening": "к вечеру", "night": "ночь", "deep_night": "глухая ночь"}[Clock.day_part(WorldState.step)]
	return "%s день, %s" % [DayTasks.day_words(int(t["day"])), part]


## Та же запись, что в журнале. Время берём в момент возврата, до показа заливки.
func _return_words() -> String:
	var death: Dictionary = Head.last_death()
	if death.is_empty() or Head.current_point == "":
		return ""
	var place: String = Snapshots.point_label(Head.current_point)
	place = place.trim_prefix(str(DayTasks.PARTS[Clock.day_part(WorldState.step)]) + ", ")
	return LifeWords.return_line(death, WorldState.step, place)


## Новая запись — пером, а не строкой (#581): текст — в подсказке пера и в журнале.
func _note_down(line: String) -> void:
	if not _quiet():
		feather.add(line)


func _show_toast(text: String, kind: String = "") -> void:
	if _quiet():
		return
	_toast.push(text, "", Vector2i.ZERO, kind)


## Служебная строка: сразу, без очереди, в углу.
func _show_service(text: String) -> void:
	if _quiet():
		return
	_service.push(text)


func _hud_text() -> String:
	var point_label: String = Snapshots.point_label(Head.current_point) if Head.current_point != "" else ""
	var mode: String = "крадётся" if WorldState.sneak else ("бег" if WorldState.gait == "run" and not WorldState.path.is_empty() else "ходьба")
	var e: Dictionary = Errands.current()
	var errand: String = "—"
	if not e.is_empty():
		errand = "%s (%s)" % [e["text"], {"active": "идёт", "done": "сделано", "abandoned": "брошено"}.get(str(WorldState.errand["status"]), "")]
	var acc: Dictionary = Perception.noah_access()
	var place: String = {"allowed": "", "suspicious": "  ·  здесь подозрительно", "forbidden": "  ·  сюда нельзя"}.get(str(acc["access"]), "")
	return "\n".join([
		"%s   x%d%s%s" % [Clock.format_step(WorldState.step), Clock.speed, "   (пауза)" if Clock.paused else "",
				("   ждёт до %s" % Clock.format_step(WorldState.wait_until)) if WorldState.wait_until >= 0
				else ("   Z — подождать" if Errands.can_wait() else "")],
		"Жизнь %d · пролог" % Head.life if Head.current_point == "" else
				"Жизнь %d · точка %s (%s)" % [Head.life, Head.current_point, point_label],
		"Стадия: %s · стресс %d · очки навыков %d" % [Growth.stage()["label"], Head.stress, Head.skill_points],
		"Поручение: %s" % errand,
		"Режим: %s%s" % [mode, place],
		"Мир: %s" % _fingerprint,
		"",
		"ЛКМ идти · Shift+ЛКМ бежать · Ctrl красться · 1–3 кнопки · J журнал · колесо — приближение",
		"F3 вид игрока · F9 смерть · F10 тяжёлая · F11 +1 час · F7 x1/x5 · F12 новая игра",
	])


# --- ввод -----------------------------------------------------------------

## При переназначении забираем клавишу раньше кнопок интерфейса (пробел, Tab).
var _return_paused: bool = false
var _pause_tag: Label


func _pause_return(on: bool) -> void:
	_return_paused = on
	_show.set_process(not on)
	if is_instance_valid(_show._beat):
		_show._beat.stream_paused = on
	if _pause_tag == null:
		_pause_tag = _make_label(20)
		_pause_tag.add_theme_stylebox_override("normal", _caption_paper())
		_pause_tag.text = "Пауза · Esc — продолжить"
		_pause_tag.position = Vector2(24, 24)
		var layer: CanvasLayer = CanvasLayer.new()
		layer.layer = 120
		add_child(layer)
		layer.add_child(_pause_tag)
	_pause_tag.visible = on


func _input(event: InputEvent) -> void:
	if _hud != null and _hud.minigame.visible and _pause != null and not _pause.visible and not _show.blocking():
		if event is InputEventKey and event.keycode == KEY_SPACE:
			if event.pressed and not event.echo:
				_hud.stop_minigame()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_hud.stop_minigame()
			get_viewport().set_input_as_handled()
			return
	if _show != null and _show.blocking():
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			_pause_return(not _return_paused)
		if event is InputEventKey or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		return
	if _replay_input(event):
		get_viewport().set_input_as_handled()
		return
	if _hud != null and _hud.pause_page.is_visible_in_tree() and _hud.pause_page.listening \
			and event is InputEventKey and event.pressed and not event.echo:
		_hud.pause_page.rebind(event.keycode)
		get_viewport().set_input_as_handled()


## Перехват до кнопок HUD: клик останавливает перемотку и не уходит в мир.
func _replay_input(event: InputEvent) -> bool:
	if _replay_menu != null and _replay_menu.visible:
		if event is InputEventKey:
			_replay_menu.key(event)
			return true
		return false
	if not Replay.skipping_path():
		return false
	_maybe_stop_replay(event)
	if not Replay.active:
		_finish_path()
	return true


func _screen_fade() -> ScreenFade:
	if _fade == null:
		_fade = ScreenFade.new()
		add_child(_fade)
	return _fade


## Время в игре (#333): идёт, пока игра запущена и не на паузе. Только показ в главном меню.
func _count_play_time(delta: float) -> void:
	if not LoopManager.booted or not Clock.running or Clock.paused:
		return
	if Head.current_point != "" and Prologue.enabled and not Settings.prologue_seen:
		Settings.prologue_seen = true  # дошёл до первой точки — пролог пройден (#333)
		Settings.save()
	_play_acc += delta
	if _play_acc >= 1.0:
		Head.play_seconds += int(_play_acc)
		_play_acc -= float(int(_play_acc))


## Стоп-кадр места для главного меню (#333): после сохранения и после возврата к жизни — в первый кадр,
## где на экране только мир (без окон, паузы и показа смерти). Без графики не снимается.
func _take_shots() -> void:
	if not (_shot_due or _point_shot_due) or not shots_possible() or _hud.is_modal() or _pause.visible \
			or _show.blocking() or _replay_menu.visible:
		return
	var img: Image = get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	img.resize(SHOT_SIZE.x, SHOT_SIZE.y, Image.INTERPOLATE_BILINEAR)
	if _shot_due:
		img.save_png(LoopManager.shot_path())
	if _point_shot_due:
		img.save_png(LoopManager.checkpoint_shot_path())
	_shot_due = false
	_point_shot_due = false


static func shots_possible() -> bool:
	return DisplayServer.get_name() != "headless"


## Окно игры потеряло фокус (#348): пауза, если она включена в настройках и игра идёт без своей
## остановки (журнал, окно, показ смерти, срыв, повтор, главное меню).
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and should_pause_unfocused():
		open_pause("focus")


func should_pause_unfocused() -> bool:
	return Settings.pause_unfocused and LoopManager.booted and _pause != null and not _pause.visible \
			and _hud != null and not _hud.is_modal() and not _show.blocking() and not _replay_menu.visible \
			and not Development.breakdown_running() and Head.breakdown_choice.is_empty()


## Пауза по Esc (#324): мир и фигуры стоят, пока открыто меню паузы.
## why — отчего открыта, для лога сессии (#345): esc, focus (окно потеряло фокус), settings_back.
func open_pause(why: String = "esc") -> void:
	Clock.paused = true
	_hud.set_process(false)
	if _view != null:
		_view.figure.pause_throw(true)
		_view.set_process(false)
	_pause.open(why)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.double_click and event.button_index == MOUSE_BUTTON_LEFT and not WorldState.combat.is_empty():
		return
	if _pause != null and _pause.visible:
		# Меню паузы ведёт ввод само; Esc, дошедший сюда, — продолжить.
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			_pause.close("esc")
		return
	if _replay_input(event) or (_replay_menu != null and _replay_menu.visible):
		return
	if Development.breakdown_running() or not Head.breakdown_choice.is_empty() or (_show != null and _show.blocking()):
		return  # срыв считается или ждёт выбора глубины, идёт показ смерти или флешбек — ввода нет
	if aiming and _aim_input(event):
		return
	if event is InputEventKey and event.keycode == KEY_ESCAPE:
		if event.pressed and not event.echo:
			if _hud.journal.visible:
				var back: bool = settings_from_pause and _hud.pause_page.is_visible_in_tree()
				_hud.toggle_journal()
				if back:
					open_pause("settings_back")  # пришли из паузы — назад в паузу (#339)
			else:
				open_pause()
		return
	# Только экран управления перекрывает ввод полностью. В обычном журнале работает Ctrl.
	if _hud.pause_page.is_visible_in_tree():
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_J:
					_hud.show_journal_page("Память")
					Settings.used("J")
				KEY_F5, KEY_F6, KEY_F8:
					_toggle_setting(event.keycode)
					_hud.pause_page.refresh()
		return
	if _blocked_debug_key(event):
		return
	_maybe_stop_replay(event)
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if not mb.pressed:
			return
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				if _hud.minigame.visible:
					_hud.stop_minigame()
				elif not _hud.is_modal():
					# Двойной щелчок — бег, как Shift (#357): играть одной мышью.
					_click(mb.position, mb.shift_pressed or mb.double_click, "body")
			MOUSE_BUTTON_RIGHT:
				if Combat.is_noah_turn() and not _hud.is_modal():
					_approach_click(_view.pick_at(_camera, mb.position))
			MOUSE_BUTTON_WHEEL_UP:
				_take_zoom()
				_zoom = maxf(ZOOM_MIN, _zoom - 1.5)
			MOUSE_BUTTON_WHEEL_DOWN:
				_take_zoom()
				_zoom = minf(ZOOM_MAX, _zoom + 1.5)
	elif event is InputEventKey:
		var key: InputEventKey = event
		if not key.pressed or key.echo:
			return
		if key.keycode == KEY_ESCAPE and _hud.journal.visible:
			_hud.toggle_journal()
			return
		if key.keycode == Settings.precise_keycode() and not WorldState.combat.is_empty() and not _hud.is_modal() and not _playing():
			_hud.toggle_precise()
			return
		match key.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				var i: int = int(key.keycode - KEY_1)
				if _hud.journal.visible:
					return  # журнал закрывает ответы и карты: вслепую не выбираем (#545)
				if _hud.skill_panel.visible and i < 3:
					_hud.take_card(i)
				elif Dialogues.is_open() or Catches.offer_open():
					_hud.say_option(i)
				elif not _hud.is_modal():
					_hud.press_button(i)
			KEY_ALT:
				Settings.used("Alt")
			KEY_J:
				_hud.toggle_journal()
				if _hud.journal.visible:
					Settings.used("J")
			KEY_F3:
				Hud.debug = not Hud.debug
				_on_ticked()
			KEY_SPACE:
				if _hud.minigame.visible:
					_hud.stop_minigame()
				elif not _hud.journal.visible and Dialogues.is_open() and Dialogues.repeat_option() != "":
					_hud.say_repeat()  # «Откуда знаешь?»: прошлый ответ одним нажатием
				elif Combat.is_noah_turn() and not _hud.is_modal():  # К11
					if not _playing():
						if Time.get_ticks_msec() - _rushed_at > RUSH_GRACE_MS:
							_submit("cend")
					elif _own_show:
						_intent.hold(CombatIntent.Kind.END)
			KEY_Q:
				if Combat.is_noah_turn() and not _hud.is_modal() and not _playing():
					_hud.toggle_melee()
			KEY_Z:
				if not _hud.is_modal() and Errands.can_wait():
					Settings.used("Z")
					_submit("wait")
			KEY_R:
				_request_replay(key.shift_pressed)
			KEY_F:
				# Повернуться к курсору в свой ход боя (удар вне очереди, если подставил спину).
				if Combat.is_noah_turn() and not _hud.is_modal() and not _playing():
					var cell: Vector2i = _cell_under(get_viewport().get_mouse_position())
					if cell != Vector2i(-1, -1) and cell != CombatGrid.noah():
						_submit("cface:%d" % Rules.dir_towards(CombatGrid.noah(), cell))
			KEY_CTRL:
				Settings.used("Ctrl")
				# Прошлую команду мир мог не принять (Ной застыл): считаем от мира, пока новой нет в очереди (#545).
				if not World.queue.has("sneak:on") and not World.queue.has("sneak:off"):
					_sneak_on = WorldState.sneak
				_sneak_on = not _sneak_on
				_submit("sneak:on" if _sneak_on else "sneak:off")
			KEY_F9:
				if Hud.debug:
					_submit("debug_die:debug")
			KEY_F10:
				if Hud.debug:
					_submit("debug_die:debug_heavy")
			KEY_F11:
				if Hud.debug:
					World.advance(Clock.STEPS_PER_HOUR)
			KEY_F7:
				if Hud.debug:
					Clock.speed = 5 if Clock.speed == 1 else 1
			KEY_F5, KEY_F6, KEY_F8:
				_toggle_setting(key.keycode)
			KEY_F12:
				if Hud.debug:
					LoopManager.new_game_fresh_seed()


## В релизной сборке F3 и F9–F12 ничего не делают — ни команды, ни остановки повтора (#73).
func _blocked_debug_key(event: InputEvent) -> bool:
	if debug_keys or not (event is InputEventKey):
		return false
	return DEBUG_KEYS.has((event as InputEventKey).keycode)


func _toggle_setting(code: Key) -> void:
	Settings.load_once()
	if code == KEY_F6:
		Settings.wasd = not Settings.wasd
		_show_service("Ходьба на WASD: " + ("вкл" if Settings.wasd else "выкл"))
	elif code == KEY_F5:
		# «Спокойный флешбек»: кадры дольше, без рваной нарезки, переходы плавные (U29).
		Settings.calm_flashback = not Settings.calm_flashback
		_show_service("Спокойный флешбек: " + ("вкл" if Settings.calm_flashback else "выкл"))
	else:
		Settings.slow_needle = not Settings.slow_needle
		_show_service("Медленная стрелка: " + ("вкл" if Settings.slow_needle else "выкл"))
	Settings.save()


## Любое действие игрока во время повтора (клик, клавиша хода) — дальше он сам.
## Журнал, отладка, скорость, приближение повтор не прерывают.
func _maybe_stop_replay(event: InputEvent) -> void:
	if not Replay.active:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
			Replay.stop("player")
	elif event is InputEventKey:
		var key: InputEventKey = event
		if key.pressed and not key.echo and not [KEY_J, KEY_ALT, KEY_F3, KEY_F5, KEY_F7, KEY_F8, KEY_R].has(key.keycode):
			Replay.stop("player")


func _start_replay(rec: int, to_fight: bool = false, target: Replay.Target = Replay.Target.LAST) -> void:
	if Replay.start(rec, to_fight, target):
		SessionLog.replay("start", {"to_fight": to_fight})
		if to_fight:
			_show_service("Перемотка к бою…")
		else:
			Clock.paused = true
			_replay_hint.text = "Повтор пути… Клик или клавиша — дальше сам"
			_replay_hint.about = ""
			_replay_hint.running(0)
			_replay_hint.visible = true
	else:
		_replay_denied(Replay.start_blocker())


func _replay_denied(reason: String) -> void:
	SessionLog.replay_denied(reason if reason != "" else "unavailable")
	match reason:
		"no_recording":
			_show_service("Для этой точки возврата нет записи пути")
		"expired":
			_show_service("Время повтора истекло. С возврата прошло больше %d мин. игры" % ArcData.replay_window_minutes())
		"acted":
			_show_service("Ной уже действовал. Повтор был доступен, пока он только смотрел")
		_:
			_show_service("Сейчас повторить путь нельзя")


func _cell_under(screen_pos: Vector2) -> Vector2i:
	return _view.pick_at(_camera, screen_pos).cell


## Щелчок по видимой фигуре или по земле за ней.
func _click(screen_pos: Vector2, run: bool, part: String) -> void:
	_click_hit(_view.pick_at(_camera, screen_pos), run, part)


## ПКМ в бою: по врагу — подойти и ударить с лучшей стороны; по клетке рядом с врагом — именно оттуда.
func _approach_click(hit: FigurePick) -> void:
	if _playing():
		_intent.drop()  # во время показа ПКМ отменяет отложенный щелчок
		return
	var uid: String = Combat.target_at(hit.cell)
	if uid != "" and Rules.dist(CombatGrid.noah(), Combat.pos(WorldState.combat, uid)) == 1:
		var why_not: String = CombatPush.refusal(uid)  # вплотную ПКМ толкает (#642): бьёт левая
		_intent.answer(hit.cell, why_not)
		if why_not == "":
			_submit("cpush:" + uid)
		return
	if uid != "":
		if not _approach(uid):
			var why: String = str(Hud.attack_plan(uid, "body", "knife", false)["text"])
			_intent.answer(hit.cell, why if bool(WorldState.combat["acted"]) or not CombatStrikes.enemy_of_noah(uid) else "Не подойти для удара")
		return
	var routes: Dictionary = BattleReach.Forecast.routes()
	var best: String = ""
	var wounds: int = 0
	for id: String in Combat.unit_ids(WorldState.combat):
		var plan: Dictionary = BattleReach.approach(id, routes, hit.cell)
		if int(plan.get("wounds", 0)) > wounds:
			wounds = int(plan["wounds"])
			best = id
	if best != "":
		_approach(best, hit.cell)


func _click_hit(hit: FigurePick, run: bool, part: String) -> void:
	var cell: Vector2i = hit.cell
	if not WorldState.combat.is_empty() and _playing():
		_hold_click(hit, part)
		return
	if Combat.waits_for_noah() and not Combat.is_noah_turn():
		return  # схватили или бьют: ждут ответа, а не шага
	if hit.fallen >= 0 and part == "body" and Combat.can_recover(hit.fallen):
		if Combat.is_noah_turn():
			_submit("crecover:%d" % hit.fallen)
		elif WorldState.combat.is_empty():
			_submit("action:b:recover:%d" % hit.fallen)
		return
	if Combat.is_noah_turn():
		for uid: Variant in WorldState.combat["units"]:
			var u: Dictionary = WorldState.combat["units"][uid]
			if str(u["out"]) == "" and Vector2i(int(u["x"]), int(u["y"])) == cell:
				_strike_at(str(uid), part)
				return
		# Подсвеченный предмет на поле рядом — сделать с ним (раздел 15; objects.json → combat_actions).
		if part == "body" and _use_field(BattleReach.Forecast.field_at(cell)):
			return
		_ground_click(cell)
		return
	if part != "body":
		return
	# Щелчок по человеку, с которым есть разговор: рядом — заговорить, дальше — подойти и заговорить.
	var who: String = hit.person
	if who != "" and not Dialogues.talks_with(who, false).is_empty():
		if _start_talk(who):
			return
		if Grid.is_walkable(cell) and _confirm_move():
			_submit("move:%d,%d%s" % [cell.x, cell.y, ",run" if run else ""])
			_talk_to = who
			_talk_since = WorldState.step
			return
	if not Grid.is_walkable(cell) and not Grid.things.has(cell):
		_show_service("Туда не пройти")
		return
	if not _confirm_move():
		return
	if run:
		Settings.used("Shift")
		if not Settings.needs_hint("Shift"):
			_service.drop(RUN_HINT)
		if Body.hungry():
			_think("hunger", "Не могу бежать — пусто в животе")
	elif not WorldState.sneak and not _run_hint_shown and who == "" and _view.pointed_target() == "" and not _prologue.showing() \
			and Rules.dist(WorldState.noah_cell(), cell) > Actions.NEAR and not Body.hungry() \
			and Settings.needs_hint("Shift"):
		_run_hint_shown = true
		_show_service(RUN_HINT)
	_submit("move:%d,%d%s" % [cell.x, cell.y, ",run" if run else ""])


## Только клик на перемещение может оборвать дело. Первый клик не посылает команду миру.
func _confirm_move() -> bool:
	if WorldState.busy_action == "":
		return true
	if not _day.confirming:
		_day.confirming = true
		_show_toast(DayTasks.CONFIRM)
		return false
	_day.confirming = false
	_toast.drop(DayTasks.CONFIRM)
	return true


## Заговорить с человеком, если он рядом: один разговор — сразу, несколько — выбор. false — далеко.
func _start_talk(who: String) -> bool:
	var talks: Array[Dictionary] = Dialogues.talks_with(who)
	if talks.is_empty():
		return false
	_talk_to = ""
	if talks.size() == 1:
		_submit(str(talks[0]["id"]))
	else:
		_hud.choose_talk(talks)
	return true


## Ной идёт к тому, по кому щёлкнули: подошёл — заговорил; дошёл, а тот ушёл, — передумал.
func _update_talk_to() -> void:
	if _talk_to == "":
		return
	if Dialogues.is_open() or not WorldState.combat.is_empty() or _hud.is_modal():
		_talk_to = ""
	elif not _start_talk(_talk_to) and WorldState.path.is_empty() and WorldState.step > _talk_since + 1:
		_talk_to = ""  # ход уже применён, путь кончился, а он не рядом


## Взгляд следует за курсором: команда look — только когда направление сменилось. В бою — только
## в ход Ноя и только головой (не дальше Combat.HEAD_TURN от тела); всем телом — клавиша F.
func _update_look() -> void:
	if _view == null or _hud.is_modal() or get_viewport().gui_get_hovered_control() != null:
		return
	var cell: Vector2i = _cell_under(get_viewport().get_mouse_position())
	_view.hover_cell = cell
	var follow: CameraFollow = get_node_or_null("CameraFollow") as CameraFollow
	if _camera_panned or _prologue.showing() or aiming or (follow != null and follow.settling()):
		return  # перевод камеры под неподвижной мышью не должен поворачивать Ноя; в прицеле взгляд стоит
	if Replay.active or WorldState.noah_frozen():
		return  # застывший Ной не смотрит по сторонам (команда всё равно не принялась бы)
	var fighting: bool = not WorldState.combat.is_empty()
	if fighting and (not Combat.is_noah_turn() or _view.is_playing()):
		return
	if cell == Vector2i(-1, -1) or cell == CombatGrid.noah():
		return
	var v: Vector2i = cell - CombatGrid.noah()
	var d: int = posmod(roundi(atan2(float(v.y), float(v.x)) / (PI / 4.0)), 8)
	if fighting:
		d = Combat.head_dir(d)
	if d != WorldState.noah_dir and d != _last_look:
		_last_look = d
		_submit("look:%d" % d)
	elif d == WorldState.noah_dir:
		_last_look = -1


# --- открытые методы (аудит В11): камера (CameraFollow) -------------------

func camera() -> Camera3D:
	return _camera


## Приближение, которое выбрал игрок.
func zoom() -> float:
	return _zoom


## Колесо в бою берёт приближение на себя с того, что сейчас на экране (#536).
func _take_zoom() -> void:
	var follow: CameraFollow = get_node_or_null("CameraFollow") as CameraFollow
	if follow != null and follow.fight_size > 0.0:
		_zoom = clampf(_camera.size, ZOOM_MIN, ZOOM_MAX)
		follow.release_zoom()


func view() -> WorldView:
	return _view


func hud() -> Hud:
	return _hud


## Камера сдвинута игроком (колесо, край экрана): следовать за Ноем не надо.
func camera_panned() -> bool:
	return _camera_panned


func set_camera_panned(on: bool) -> void:
	_camera_panned = on


## Камера стоит: окно, подача смерти, Ной спит.
func camera_blocked() -> bool:
	return _hud.is_modal() or _show.blocking() or Body.asleep()


func prologue_showing() -> bool:
	return _prologue.showing()


func show_toast(text: String) -> void:
	_show_toast(text)


func show_service(text: String) -> void:
	_show_service(text)
