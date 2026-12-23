class_name WaterSound
extends Node
## Вода слышна от самой воды (#538): одна петля стоит у ближайшего к Ною берега или брода, громкость —
## по расстоянию (near и far события water_near в data/sounds.json), сторона — ушами SoundEar, как у костра.
## Где вода — из карты: полосы реки (props вида bank) и места с полом water. Только показ.

const EVENT: String = "water_near"

var player: AudioStreamPlayer3D
var level: float = 0.0
## Полосы воды: клетки x, y и длина вправо.
var _strips: Array[Vector3i] = []
var _key: String = ""
var _cell: Vector2i = Vector2i(-99999, -99999)
var _nearest: Vector2i = Vector2i.ZERO
var _distance: float = INF


func _ready() -> void:
	player = AudioStreamPlayer3D.new()
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.max_distance = 0.0
	add_child(player)


## Полосы воды карты и мест.
static func strips(map: Dictionary, zones: Dictionary) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for p: Dictionary in map.get("props", []):
		if str(p.get("kind", "")) == "bank":
			out.append(Vector3i(int(p["x"]), int(p["y"]), int(p.get("w", 1))))
	for id: Variant in zones:
		var z: Dictionary = zones[id]
		if str(z.get("floor", "")) != "water" or not z.has("rect"):
			continue
		var r: Array = z["rect"]
		for y: int in int(r[3]):
			out.append(Vector3i(int(r[0]), int(r[1]) + y, int(r[2])))
	return out


## Ближайшая к клетке вода: [клетка, расстояние]; воды нет — расстояние INF.
static func nearest(all: Array[Vector3i], cell: Vector2i) -> Array:
	var best: Vector2i = Vector2i.ZERO
	var least: float = INF
	for s: Vector3i in all:
		var at: Vector2i = Vector2i(clampi(cell.x, s.x, s.x + s.z - 1), s.y)
		var d: float = Vector2(at - cell).length()
		if d < least:
			least = d
			best = at
	return [best, least]


func advance(delta: float, quiet: bool) -> void:
	var list: Array = Sfx.files.get(EVENT, [])
	if list.is_empty():
		return
	var info: Dictionary = Sfx.event_info(EVENT)
	var goal: float = 0.0
	if not quiet:
		_look()
		goal = FireSound.share(_distance, SoundEar.number("near", info), SoundEar.number("far", info))
	level = move_toward(level, goal, delta / FireSound.EASE)
	if level < FireSound.SILENT:
		if player.playing:
			player.stop()
		return
	if not player.playing:
		player.stream = Sfx.loop_stream(Sfx.load_stream(str(list[0])))
		player.bus = Sfx._bus(info)
		player.play()
	player.volume_db = float(info.get("volume_db", 0.0)) + linear_to_db(level)
	player.panning_strength = SoundEar.number("pan", info) if Sfx.ear.on and _distance > 1.0 else 0.0
	player.global_position = WorldView.cell_center(_nearest) + Vector3.UP * SoundEar.number("height")


## Пересчёт — только когда Ной сменил клетку или сменилась карта.
func _look() -> void:
	var key: String = ArcData.dir()
	var cell: Vector2i = WorldState.noah_cell()
	if key != _key:
		_strips = strips(ArcData.map(), ArcData.zones())
		_key = key
		_cell = Vector2i(-99999, -99999)
	if cell == _cell:
		return
	_cell = cell
	var found: Array = nearest(_strips, cell)
	_nearest = found[0]
	_distance = found[1]


## Слышна ли сейчас вода: Ной не дальше far от неё.
func near_water() -> bool:
	_look()
	return _distance < SoundEar.number("far", Sfx.event_info(EVENT))


## Место ближайшей воды в мире.
func place() -> Vector3:
	return WorldView.cell_center(_nearest)
