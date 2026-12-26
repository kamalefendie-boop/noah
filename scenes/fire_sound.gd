class_name FireSound
extends Node
## Огонь звучит от самого костра (#432): одна петля, громкость — от расстояния Ноя до горящих костров.
## Костры — узлы группы GROUP: их отмечает тот, кто рисует огонь; погас — вышел из группы.
## Числа — событие fire_near в data/sounds.json: near — клеток, где слышно в полную силу, far — где
## уже не слышно, volume_db — громкость вплотную. Только показ: мир и слух людей этого не видят.
## С #534 огонь звучит со своей стороны: петля стоит у самого громкого костра, уши — SoundEar.

const GROUP: StringName = &"fire_sound"
const EVENT: String = "fire_near"
## За сколько секунд громкость проходит от тишины до полной: шаг по клеткам не щёлкает.
const EASE: float = 0.6
const SILENT: float = 0.001

var player: AudioStreamPlayer3D
## Доля громкости сейчас, 0..1.
var level: float = 0.0
## Где самый громкий горящий костёр (из последнего wanted).
var loudest: Vector3 = Vector3.ZERO


func _ready() -> void:
	player = AudioStreamPlayer3D.new()
	SoundEar.tune(player)
	add_child(player)


## Доля громкости одного костра: в near клетках — 1, к far плавно до нуля.
static func share(distance: float, near: float, far: float) -> float:
	if far <= near:
		return 1.0 if distance <= near else 0.0
	var left: float = 1.0 - clampf((distance - near) / (far - near), 0.0, 1.0)
	return left * left


## Все горящие костры вместе: складывается мощность, больше полной не бывает.
func wanted(ear: Vector3) -> float:
	var info: Dictionary = Sfx.event_info(EVENT)
	var power: float = 0.0
	var best: float = -1.0
	for fire: Node in get_tree().get_nodes_in_group(GROUP):
		var at: Node3D = fire as Node3D
		if at == null or not at.is_visible_in_tree():
			continue
		var way: Vector3 = at.global_position - ear
		var one: float = share(Vector2(way.x, way.z).length(), float(info.get("near", 1.0)), float(info.get("far", 8.0)))
		one *= clampf(float(at.get_meta(&"fire_crackle",1.)),0.,1.)
		power += one * one
		if one > best:
			best = one
			loudest = at.global_position
	return minf(1.0, sqrt(power))


## Раз в кадр. quiet — показ смерти или главное меню: огонь уходит.
func advance(delta: float, quiet: bool) -> void:
	var goal: float = 0.0
	if not quiet:
		goal = wanted(WorldView.cell_center(WorldState.noah_cell()))
	level = move_toward(level, goal, delta / EASE)
	if level < SILENT:
		if player.playing:
			player.stop()
		return
	if not player.playing:
		var list: Array = Sfx.files.get(EVENT, [])
		if list.is_empty():
			return
		var info: Dictionary = Sfx.event_info(EVENT)
		player.stream = Sfx.loop_stream(Sfx.load_stream(str(list[0])))
		player.bus = str(SoundMood.MOOD_BUS.get(Sfx._bus(info), Sfx._bus(info)))
		player.play()
	player.volume_db = float(Sfx.event_info(EVENT).get("volume_db", 0.0)) + linear_to_db(level)
	# Сторона — от самого громкого костра; уши выключены — посередине (#534).
	var heard: bool = is_instance_valid(Sfx.ear) and Sfx.ear.on
	player.panning_strength = SoundEar.panning(Sfx.event_info(EVENT)) if heard else 0.0
	player.global_position = loudest + Vector3.UP * SoundEar.number("height")
