class_name DeathMoment
extends Control
## Застывший миг удара (решение автора 25.12.2026, #636): Ной наступил туда, где умирал, — на долю секунды
## виден кадр той смерти с каплями крови, повисшими в воздухе. Картинка неподвижна, замедления нет.
## Кадр — из записи глазами Ноя (DeathShow.frames_of), капли — рисованные брызги (data/fx.json → blood_splash).
## Где и какие капли — data/death_trace.json → moment. Только показ, мир его не видит.

const PAINT: Shader = preload("res://shaders/flashback.gdshader")
const DROPS: Shader = preload("res://shaders/death_moment.gdshader")


static func config() -> Dictionary:
	return DeathTrace.data().get("moment", {})


## Видна ли в этой смерти кровь: у яда, петли и воды её нет.
static func bleeds(death: Dictionary) -> bool:
	return LastSight.BLOOD.has(Head.death_way_of(death))


## Секунда падения, на которой застыл миг: удар в лицо — клинок и убийца, в спину — своя рука и земля.
static func moment_at(death: Dictionary) -> float:
	return float(config().get("at_s" if DeathTrace.falls_back(death) else "at_s_forward", 0.0))


## Кадр сразу после удара. Записи с временем нет или крови нет — последний кадр, как раньше.
static func frame_of(death: Dictionary) -> String:
	var frames: Array = (death.get("frames", []) as Array).filter(
			func(p: Variant) -> bool: return DeathShow.profile_frame(str(p)))
	if frames.is_empty():
		return ""
	var best: String = str(frames[-1])
	if not bleeds(death):
		return best
	var off: float = float(config().get("within_s", 0.0))
	var at: float = moment_at(death)
	for path: Variant in frames:
		var t: float = _seconds(str(path))
		if t >= 0.0 and absf(t - at) < off:
			off = absf(t - at)
			best = str(path)
	return best


## Это кадр удара, а не последний взгляд лежащего Ноя.
static func is_blow(death: Dictionary, path: String) -> bool:
	return bleeds(death) and _seconds(path) >= 0.0 \
			and absf(_seconds(path) - moment_at(death)) < float(config().get("within_s", 0.0))


## Секунда записи из имени кадра (DeathShow: t0000500.jpg — полсекунды от начала падения); нет — минус один.
static func _seconds(path: String) -> float:
	var stamp: String = path.get_file().get_basename()
	if stamp.length() != 8 or not stamp.begins_with("t") or not stamp.substr(1).is_valid_int():
		return -1.0
	return float(stamp.substr(1).to_int()) / 1000.0


## tex — кадр, frozen — развесить капли, key — чтобы у каждой смерти они висели по-своему.
func setup(tex: Texture2D, frozen: bool, key: String) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	var sight: TextureRect = TextureRect.new()
	sight.texture = tex
	sight.set_anchors_preset(Control.PRESET_FULL_RECT)
	sight.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sight.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sight)
	if not frozen:
		return
	sight.material = _paint()
	var id: String = str(config().get("effect", ""))
	var files: Array = InkFx.effect(id).get("files", [])
	if files.is_empty():
		return
	var flip: bool = key.sha256_buffer()[1] % 2 == 1
	var i: int = 0
	for spec: Variant in config().get("drops", []):
		var file: String = str(files[(InkFx.pick(id, key) + i) % files.size()])
		_hang(spec, file, flip)
		i += 1


## Тем же письмом, что воспоминание при возврате: мягкие края, холодные тени, красной остаётся только кровь.
func _paint() -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = PAINT
	mat.set_shader_parameter("cinema", true)
	for key: String in ["ink_strength", "blur_px", "shadow_lift"]:
		mat.set_shader_parameter(key, DeathShow.num("flashback", key))
	mat.set_shader_parameter("smoke", 0.0)
	return mat


## Капли: at — место центра в долях кадра, size — в долях высоты, turn — градусы, soft — размытие близких.
func _hang(spec: Dictionary, file: String, flip: bool) -> void:
	var at: Array = spec["at"]
	var x: float = 1.0 - float(at[0]) if flip else float(at[0])
	var half: float = float(spec["size"]) * 0.5
	var drop: ColorRect = ColorRect.new()
	drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = DROPS
	mat.set_shader_parameter("atlas", InkFx._texture(file))
	mat.set_shader_parameter("frames", float(InkFx.frames_of(file)))
	mat.set_shader_parameter("frame", float(spec["frame"]))
	mat.set_shader_parameter("turn", deg_to_rad(float(spec["turn"])))
	mat.set_shader_parameter("mirror", flip)
	mat.set_shader_parameter("soft", float(spec["soft"]))
	mat.set_shader_parameter("tint", Color(str(config().get("color", "7a0c0a")), float(spec["alpha"])))
	drop.material = mat
	add_child(drop)
	# Квадрат по высоте экрана при любом соотношении сторон.
	var place: Callable = func() -> void:
		drop.size = Vector2.ONE * half * 2.0 * size.y
		drop.position = Vector2(x * size.x, float(at[1]) * size.y) - drop.size * 0.5
	resized.connect(place)
	place.call()
