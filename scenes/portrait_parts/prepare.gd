extends Node
## Прогрев портретов, пока игрок осматривается. Сцену, кэш и текстуры трогаем
## только на главном потоке. Рабочий поток получает рецепт и готовые слои Image.
signal finished(key: String, texture: Texture2D)

var _queue: Dictionary = {}
var _loading: Dictionary = {}
var _failed: Dictionary = {}
var _thread := Thread.new()
var _active := ""
var _seed := 0
var _arc := ""
var _job_seed := 0
var _job_arc := ""


func _ready() -> void:
	set_process(false)
	LoopManager.world_restored.connect(_prepare)
	_prepare()


func _prepare(_info: Dictionary = {}) -> void:
	_seed = Head.playthrough_seed
	_arc = ArcData.arc_id() if _seed != 0 else ""
	_queue.clear()
	if _seed == 0:
		return
	for who: String in ArcData.npc_codes():
		var model := Portraits.generated_model(who)
		if not model.is_empty():
			request(model, PortraitIdentity.key_for(who))
	for battle: String in Combat.combats:
		for unit: Dictionary in Combat.combats[battle].get("units", []):
			if unit.has("id") and PortraitIdentity.numbered(unit):
				request(PersonFigure.unit_model(unit), combat_group(battle) + str(unit.id))


static func combat_group(battle: String) -> String:
	return ArcData.arc_id() + "/combat/" + battle + "/"


## Видимый боец опережает ещё не начатые портреты. При загрузке посреди боя
## список берём из самой полосы, даже если в определении боя этого бойца нет.
func request(model: String, person: String, visible_now: bool = false) -> Texture2D:
	if visible_now and (_seed != Head.playthrough_seed or _arc != ArcData.arc_id()):
		_prepare()
	if not PortraitIdentity.catalog().rigs.has(model):
		return null
	var key := model + "/" + person
	var cached := PortraitParts.cached(key)
	if cached != null:
		return cached
	if _active == key and _job_seed == Head.playthrough_seed and _job_arc == ArcData.arc_id():
		return null
	if not visible_now and _queue.size() + PortraitParts._cache.size() >= PortraitParts.LIMIT:
		return null
	if not _queue.has(key):
		_queue[key] = {"model": model, "person": person, "urgent": visible_now}
	elif visible_now:
		_queue[key].urgent = true
	set_process(true)
	return null


func _process(_delta: float) -> void:
	if _thread.is_started():
		if _thread.is_alive():
			return
		var image: Image = _thread.wait_to_finish()
		var done := _active
		_active = ""
		if _job_seed == Head.playthrough_seed and _job_arc == ArcData.arc_id():
			finished.emit(done, PortraitParts.publish(done, image))
	if not _loading.is_empty():
		# Забираем не больше одного листа за кадр. Даже после смены игры
		# завершаем запросы на эти общие для всех прохождений ресурсы.
		for part: String in _loading:
			var path: String = _loading[part]
			if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				continue
			var tex := ResourceLoader.load_threaded_get(path) as Texture2D
			_loading.erase(part)
			if PortraitParts.read_sheet(part, tex) == null:
				_failed[part] = true
			return
		return
	if _seed != Head.playthrough_seed or (_seed != 0 and _arc != ArcData.arc_id()):
		_prepare()
	if _queue.is_empty():
		set_process(false)
		return
	var key: String = _queue.keys()[0]
	for candidate: String in _queue:
		if _queue[candidate].urgent:
			key = candidate
			break
	var job: Dictionary = _queue[key]
	var cached := PortraitParts.cached(key)
	if cached != null:
		_queue.erase(key)
		finished.emit(key, cached)
		return
	var choice := PortraitIdentity.recipe(job.person, _seed)
	for part: String in PortraitParts.layers(job.model, choice):
		if PortraitParts._sheets.has(part):
			continue
		# Без окна у Dummy чтение текстуры из фонового запроса при холодном
		# старте иногда даёт пустой RID. Читаем по одному листу за кадр
		# в основном потоке. Сборка пикселей по-прежнему идёт в фоне.
		if DisplayServer.get_name() == "headless":
			if PortraitParts._sheet(part) == null:
				_queue.erase(key)
				finished.emit(key, null)
			return
		var path := PortraitParts.sheet_path(part)
		if _failed.has(part) or not ResourceLoader.exists(path) or ResourceLoader.load_threaded_request(path, "Texture2D") != OK:
			_queue.erase(key)
			finished.emit(key, null)
			return
		_loading[part] = path
	if not _loading.is_empty():
		return
	_queue.erase(key)
	_job_seed = _seed
	_job_arc = _arc
	var task := PortraitParts.render.bind(job.model, choice, PortraitIdentity.catalog(), PortraitParts._sheets.duplicate())
	if _thread.start(task, Thread.PRIORITY_LOW) == OK:
		_active = key
	else:
		finished.emit(key, PortraitParts.texture(job.model, job.person))


func _exit_tree() -> void:
	if _thread.is_started():
		_thread.wait_to_finish()
	for path: String in _loading.values():
		ResourceLoader.load_threaded_get(path)
	_loading.clear()
	_queue.clear()
