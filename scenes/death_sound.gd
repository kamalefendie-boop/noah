extends Node
## Только выходной микс игры. Последние секунды остаются в ОЗУ до удара.
const PAST_TAIL: float = 0.5
const BREATH: Array[String] = ["fading", "gasp", "gasp_short"]
var _air: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer] = []
var _capture: AudioEffectCapture
var _chunks: Array[PackedVector2Array] = []
var _samples: int = 0
var _rate: int
var _seconds: float
var _clips: Dictionary = {}
var _past: AudioStreamWAV
var _gain: float = 1.0
var _cfg: Dictionary
var _dying: Dictionary
var _filter: AudioEffectLowPassFilter
var _bus: StringName
## Фирменный звук возврата — свой плеер: silence() и wake() его не обрывают, удар сердца
## и хвост доигрывают под ролик пульса и первый вдох.
var _motif: AudioStreamPlayer
## Остальные звуки отступают под звук возврата.
var _under: Tween


func setup(cfg: Dictionary, dying: Dictionary) -> void:
	_cfg = cfg
	_dying = dying
	_seconds = float(cfg.history)
	_rate = int(AudioServer.get_mix_rate())
	for key: String in ["air", "strike", "ground", "fading", "thread", "gasp", "gasp_short", "echo", "pass"]:
		_clips[key] = load("res://assets/audio/return/%s.wav" % key)
	_air = AudioStreamPlayer.new()
	add_child(_air)
	_bus = StringName("NoahAir_%d" % get_instance_id())
	var index: int = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index, _bus)
	AudioServer.set_bus_send(index, &"Ambience")  # «воздух» — часть окружения (#551)
	_filter = AudioEffectLowPassFilter.new()
	_filter.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(index, _filter)
	_air.bus = _bus
	_air.stream = _clips.air
	_air.finished.connect(_air.play.bind(0.0))
	_air.play()
	_motif = AudioStreamPlayer.new()
	add_child(_motif)
	_motif.bus = &"Effects"
	_motif.stream = load(DeathShow.motif_path()) as AudioStream
	_capture = AudioEffectCapture.new()
	_capture.buffer_length = _seconds
	AudioServer.add_bus_effect(0, _capture)


func _exit_tree() -> void:
	if _capture == null:
		return
	_air.stop()
	silence()
	_motif.stop()
	_motif.stream = null
	_air.stream = null
	for player: AudioStreamPlayer in _voices:
		player.stream = null
	var index: int = AudioServer.get_bus_index(_bus)
	if index > 0:
		AudioServer.remove_bus(index)
	for i: int in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _capture:
			AudioServer.remove_bus_effect(0, i)
			break


## bus — чей это ползунок в настройках: дыхание Ноя — «Голоса», удары и звон — «Звуки» (#551).
func _voice(stream: AudioStream, gain: float, speed: float, bus: StringName = &"Effects", from: float = 0.0) -> void:
	if stream == null:
		return
	var player: AudioStreamPlayer
	for v: AudioStreamPlayer in _voices:
		if not v.playing:
			player = v
			break
	if player == null:
		player = AudioStreamPlayer.new()
		add_child(player)
		_voices.append(player)
	player.stream = stream
	player.bus = bus
	player.volume_linear = gain * _gain
	player.pitch_scale = speed
	player.play(from)


func cue(key: String, gain: float = 1.0, speed: float = 1.0) -> void:
	_voice(_clips[key], gain, speed, &"Voices" if key in BREATH else &"Effects")


## Фирменный звук возврата — главный: всегда с начала, остальное под ним тише (раздел motif; в спокойном
## режиме всё вместе тише).
func motif() -> void:
	if _motif.stream == null:
		return
	_stop_under()
	for v: AudioStreamPlayer in _voices:
		if v.playing:
			if _under == null:
				_under = create_tween().set_parallel()
			_under.tween_property(v, "volume_linear", v.volume_linear * DeathShow.num("motif", "under"), DeathShow.num("motif", "under_seconds"))
	_motif.volume_linear = DeathShow.num("motif", "gain") * _gain
	_motif.play()


func _stop_under() -> void:
	if _under != null:
		_under.kill()
	_under = null


func listen() -> void:
	var size: int = _capture.get_frames_available()
	if size <= 0:
		return
	_chunks.append(_capture.get_buffer(size))
	_samples += size
	while not _chunks.is_empty() and _samples - _chunks[0].size() >= int(_seconds * _rate):
		_samples -= _chunks.pop_front().size()


func clear_history() -> void:
	_chunks.clear()
	_samples = 0
	_capture.clear_buffer()


func hit(calm: bool, repeat: bool, dir: String) -> void:
	listen()
	_gain = float(_cfg.calm_volume) if calm else 1.0
	_air.volume_linear = 0.0
	cue("strike")
	cue("fading", 1.0, float(_cfg.fast_breath) if repeat else 1.0)
	# Стерео → моно PCM16. Не сохраняем звук меню и предыдущих жизней.
	var count: int = mini(_samples, int(_seconds * _rate))
	if count > 0 and not calm:
		var pcm: PackedByteArray = PackedByteArray()
		pcm.resize(count * 2)
		var i: int = count - _samples
		for chunk: PackedVector2Array in _chunks:
			for sample: Vector2 in chunk:
				if i >= 0:
					pcm.encode_s16(i * 2, clampi(roundi((sample.x + sample.y) * 16383.0), -32767, 32767))
				i += 1
		var sound: AudioStreamWAV = AudioStreamWAV.new()
		sound.format = AudioStreamWAV.FORMAT_16_BITS
		sound.mix_rate = _rate
		sound.data = pcm
		sound.save_to_wav(dir.path_join("before.wav"))
	clear_history()


func silence() -> void:
	_air.volume_linear = 0.0
	_stop_under()  # иначе он убавил бы следующий звук в том же плеере
	for v: AudioStreamPlayer in _voices:
		v.stop()


func muffle(p: float, darkness: float) -> void:
	_filter.cutoff_hz = float(_dying.muffle_hz)
	_air.volume_linear = db_to_linear(float(_dying.muffle_db)) * (1.0 - p) * (1.0 - darkness)
	# Затемнение теперь может закончиться посреди вдоха. Гасим его вместе с картинкой.
	for player: AudioStreamPlayer in _voices:
		if player.playing and player.stream == _clips.fading:
			player.volume_linear = _gain * (1.0 - darkness)


## lead — секунды до удара в воспоминании: прошлый звук кончается вскоре после него (PAST_TAIL), а не идёт сначала.
func recall(path: String, stage: int, calm: bool, duration: float, lead: float = 0.0) -> void:
	_air.volume_linear = 0.0
	_gain = float(_cfg.calm_volume) if calm else 1.0
	var thread: AudioStream = _clips.thread
	cue("thread", 1.0, thread.get_length() / duration if duration > 0.0 else 1.0)
	if calm:
		return
	var file: String = path.path_join("before.wav")
	if FileAccess.file_exists(file):
		_past = AudioStreamWAV.load_from_file(file)
		# Запись общего звука: ползунки в ней уже учтены, второй раз не убавляем.
		var skip: float = 0.0 if lead <= 0.0 else maxf(0.0, _past.get_length() - (lead + PAST_TAIL) * float(_cfg.recall_pitch))
		_voice(_past, float(_cfg.recall_gain), float(_cfg.recall_pitch), &"Master", skip)
	if stage >= 2:
		cue("echo", float(stage) / 3.0)


func wake(repeat: bool) -> void:
	silence()
	_past = null
	cue("gasp_short" if repeat else "gasp", DeathShow.num("motif", "gasp"))


func air(level: float) -> void:
	_filter.cutoff_hz = lerpf(float(_dying.muffle_hz), 20000.0, level)
	_air.volume_linear = level

