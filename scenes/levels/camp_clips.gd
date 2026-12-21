extends RefCounted
## Треки проигрываются внутри модификатора после ходьбы, перед тканью.
## Библиотеки общие, позиция в клипе и номера костей свои у каждого скелета.
const DAILY: AnimationLibrary = preload("res://assets/anim/camp.res")
const JOBS: AnimationLibrary = preload("res://assets/anim/professions.res")
const MIXAMO: AnimationLibrary = preload("res://assets/anim/reserve/mixamo.res")
const GESTURES := [&"gestures_pack_basic_happy_hand_gesture", &"gestures_pack_basic_head_nod_yes",
		&"gestures_pack_basic_acknowledging", &"gestures_pack_basic_weight_shift"]
const CLIP := {"desk":"write","cook":"stir","remedy":"mix","prepare":"chop",
		"sit":"read","eat":"eat","drink":"drink","sleep":"sleep","serve":"tray"}
const SLEEP := [&"sleep_back", &"sleep", &"sleep_turn"]
var bed_slot := 1
var time := 0.
var _tracks := {}
var _sk: Skeleton3D


func bind(sk: Skeleton3D, order: int) -> void:
	_sk = sk
	time = fmod(order*5.413, 26.)


func _map(clip: Animation) -> Array:
	if _tracks.has(clip):
		return _tracks[clip]
	var tracks: Array[Vector3i] = []
	for track: int in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var path := clip.track_get_path(track)
		if path.get_subname_count() != 1:
			continue
		var key := String(path.get_subname(0))
		var bone := _sk.find_bone(key)
		if bone < 0:
			continue
		var lower := key == "Hips" or key.contains("Leg") or key.ends_with("Foot") or key.ends_with("Toes")
		tracks.append(Vector3i(track,bone,int(lower)))
	_tracks[clip] = tracks
	return tracks


func _pose(clip: Animation, at: float, lower: bool, upper: bool, mix: float = 1.) -> void:
	for link: Vector3i in _map(clip):
		if not (lower if link.z==1 else upper):
			continue
		var q := clip.rotation_track_interpolate(link.x,at)
		if mix<1.:
			q = _sk.get_bone_pose_rotation(link.y).slerp(q,mix)
		_sk.set_bone_pose_rotation(link.y,q.normalized())


func action(mode: String, seated: bool) -> StringName:
	if JOBS.has_animation(mode):
		return mode
	if mode == "sleep":
		return SLEEP[bed_slot]
	if mode == "drink" and seated:
		return &"sip"
	return CLIP.get(mode, &"")


func apply(mode: String, seated: bool, scale_factor: float, meal_cycle: float = -1.) -> void:
	if mode=="talk":
		var gesture: Animation = MIXAMO.get_animation(GESTURES[floori(time/7.) % GESTURES.size()])
		var t := fmod(time,7.)
		if t < gesture.length:
			var blend := smoothstep(0.,.42,minf(t,minf(7.,gesture.length)-t))
			_pose(gesture,t,false,true,blend)
		return
	var key := action(mode, seated)
	if key == &"":
		return
	var clip := JOBS.get_animation(key) if JOBS.has_animation(key) else DAILY.get_animation(key)
	var at := fmod(time, clip.length)
	if mode == "explain":
		_pose(clip, at, false, true)
		return
	if mode == "eat" and meal_cycle >= 0.:
		at = meal_cycle * clip.length
	var hips := _sk.find_bone("Hips")
	var offset := clip.position_track_interpolate(clip.get_track_count() - 1, at) * scale_factor
	var base := _sk.get_bone_global_rest(hips).origin
	if seated:
		base = Vector3(0, .52 + .105 * scale_factor, 0)
		offset.y = 0.
	elif mode == "sleep":
		base = Vector3(0, .145 * scale_factor, .035)
	elif mode == "serve":
		offset = Vector3.ZERO
	_sk.set_bone_pose_position(hips, base + offset)
	_pose(clip, at, mode != "serve", true)
