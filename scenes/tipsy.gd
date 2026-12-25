class_name Tipsy
extends SkeletonModifier3D
## Пьяного видно издалека (#663): стойка — запись Drunk Idle, на ходу ноги идут своим шагом, а корпус,
## голову и руки качает запись Drunk Walk — в своём темпе, не в такт ногам. Только показ: путь, скорость и
## клетки мира прежние, стопу по-прежнему держит GroundStep (он стоит после).
const TAKES: AnimationLibrary = preload("res://assets/anim/drunk.res")
const LIBRARY := &"tipsy"
const SWAY := &"drunk_walk"
## Доля чужой записи в корпусе и сдвиг таза в сторону, по степени опьянения.
const SHARE: Array[float] = [0., .72, 1.]
const DRIFT: Array[float] = [0., .7, 1.2]
const IDLES: Array[StringName] = [&"", &"tipsy/drunk_idle", &"tipsy/stumble_idle"]
## За сколько секунд качка появляется с первым шагом и уходит.
const EASE := .5
const UPPER: Array[String] = ["Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "LeftUpperArm", "LeftLowerArm",
	"LeftHand", "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]
var level := 0
var clock := 0.
var _player: AnimationPlayer
var _share := 0.
var _drift := 0.
var _tracks: Dictionary[int, int] = {}
var _side: int
var _middle := 0.


func install(sk: Skeleton3D, mixer: AnimationPlayer) -> void:
	name = "Tipsy"
	_player = mixer
	mixer.add_animation_library(LIBRARY, TAKES)
	var take := TAKES.get_animation(SWAY)
	for bone: String in UPPER:
		var track := take.find_track(NodePath("%GeneralSkeleton:" + bone), Animation.TYPE_ROTATION_3D)
		if track >= 0:
			_tracks[sk.find_bone(bone)] = track
	_side = take.find_track(^"%GeneralSkeleton:Hips", Animation.TYPE_POSITION_3D)
	for i: int in 30:
		_middle += take.position_track_interpolate(_side, take.length * i / 30.).x / 30.
	sk.add_child(self)
	active = false


## Стойка вместо обычной; трезвому — пусто.
func idle() -> StringName:
	return IDLES[level]


func update(drunk: int, delta: float) -> void:
	level = clampi(drunk, 0, 2)
	var walking := _player.assigned_animation in [&"walk", &"run"]
	_share = move_toward(_share, SHARE[level] if walking else 0., delta / EASE)
	_drift = move_toward(_drift, DRIFT[level] if walking else 0., delta / EASE)
	clock = fmod(clock + delta, TAKES.get_animation(SWAY).length)
	active = _share > 0.


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _share <= 0.:
		return
	var take := TAKES.get_animation(SWAY)
	for bone: int in _tracks:
		var turn := take.rotation_track_interpolate(_tracks[bone], clock)
		sk.set_bone_pose_rotation(bone, sk.get_bone_pose_rotation(bone).slerp(turn, _share).normalized())
	var hips := sk.find_bone("Hips")
	var at := sk.get_bone_pose_position(hips)
	at.x += (take.position_track_interpolate(_side, clock).x - _middle) * sk.motion_scale * _drift
	sk.set_bone_pose_position(hips, at)
