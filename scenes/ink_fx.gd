class_name InkFx
extends Node3D
## Эффект тушью (#179): рисованные кадры из атласа assets/fx/<файл>.png (кадры 512×512 в строку),
## описание — data/fx.json. Только показ: логика мира эффектов не видит, на них не подписывается.
## Летящий (fly) — квадрат лицом к камере, своей для каждой (игровой и камере глаз во флешбеке):
## поворот к камере и по направлению на экране считает шейдер. Лежащий (ground) — Decal сверху.
## Вариант — от ключа события (sha256), не случайно. Без графики (headless) эффектов нет.

const FILE: String = "res://data/fx.json"
const DIR: String = "res://assets/fx/"
const FRAME: int = 512
const SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform float frames = 1.0;
uniform float frame = 0.0;
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec3 dir_world = vec3(1.0, 0.0, 0.0);
uniform bool directed = false;
uniform float near_limit = 1.5;
uniform float size = 1.0;
void vertex() {
	vec2 v = VERTEX.xy * size;
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	if (directed) {
		vec3 d = (VIEW_MATRIX * vec4(dir_world, 0.0)).xyz;
		float a = atan(d.y, d.x);
		v = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * v;
	}
	v *= clamp(-center.z / near_limit, 0.2, 1.0);
	VERTEX = center + vec3(v, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	float col = floor(frame);
	vec4 t = texture(atlas, vec2((UV.x + col) / frames, UV.y));
	ALBEDO = tint.rgb;
	ALPHA = t.a * tint.a;
}
"""

static var _d: Dictionary = {}
static var _shader: Shader = null
static var _textures: Dictionary = {}

var _fps: float = 10.0
var _frames: int = 1
var _loop: bool = false
var _t: float = 0.0
var _mat: ShaderMaterial = null
var _spray: MeshInstance3D
var _ring: ShaderMaterial
var _decal: Decal = null
var _ground_frames: Array[Texture2D] = []


static func data() -> Dictionary:
	if _d.is_empty():
		var raw: Variant = ArcData.load_json(FILE)
		if raw is Dictionary:
			_d = raw
	return _d


static func effect(id: String) -> Dictionary:
	return (data().get("effects", {}) as Dictionary).get(id, {})


## Есть чем рисовать: не headless.
static func can_show() -> bool:
	return DisplayServer.get_name() != "headless"


## Вариант эффекта от ключа события: sha256 → номер, без случайности.
static func pick(id: String, key: String) -> int:
	var n: int = maxi(1, (effect(id).get("files", []) as Array).size())
	return key.sha256_buffer()[0] % n


## Сколько кадров в атласе: ширина / 512.
static func frames_of(file: String) -> int:
	var img: Image = _image(file)
	return 0 if img == null else img.get_width() / FRAME


static func _image(file: String) -> Image:
	if not ResourceLoader.exists(DIR + file + ".png"):
		return null
	var tex: Texture2D = load(DIR + file + ".png") as Texture2D
	return null if tex == null else tex.get_image()


static func _texture(file: String) -> Texture2D:
	if not _textures.has(file):
		_textures[file] = load(DIR + file + ".png") as Texture2D
	return _textures[file]


static func _color(e: Dictionary) -> Color:
	var c: Array = (data().get("colors", {}) as Dictionary).get(str(e.get("color", "ink")), [0, 0, 0, 1])
	return Color(float(c[0]), float(c[1]), float(c[2]), float(c[3]))


## Проверка описания: у каждого эффекта есть атласы, кадров целое число, цвет и вид известны.
static func check() -> Array[String]:
	_d = {}
	var errors: Array[String] = []
	for id: Variant in data().get("effects", {}):
		var e: Dictionary = effect(str(id))
		var at: String = "fx.json: %s" % id
		if not ["fly", "ground"].has(str(e.get("kind", ""))):
			errors.append(at + " — kind: fly или ground")
		if not (data().get("colors", {}) as Dictionary).has(str(e.get("color", ""))):
			errors.append(at + " — нет такого цвета «%s»" % e.get("color", ""))
		var files: Array = e.get("files", [])
		if files.is_empty():
			errors.append(at + " — нет files")
		for f: Variant in files + (e.get("stains", []) as Array):
			var img: Image = _image(str(f))
			if img == null:
				errors.append(at + " — нет атласа %s" % f)
			elif img.get_height() != FRAME or img.get_width() % FRAME != 0:
				errors.append(at + " — %s: кадры не 512×512 в строку" % f)
		if e.has("stains") and (e["stains"] as Array).size() != files.size():
			errors.append(at + " — stains: по одной на вариант")
	return errors


## Летящий эффект в точке at (мир), dir — направление удара в мире (для направленных). key — для варианта.
static func fly(parent: Node3D, id: String, at: Vector3, dir: Vector3, key: String) -> InkFx:
	var e: Dictionary = effect(id)
	if not can_show() or e.is_empty() or str(e["kind"]) != "fly" or parent == null or not parent.is_inside_tree():
		return null
	var file: String = str((e["files"] as Array)[pick(id, key)])
	var fx: InkFx = InkFx.new()
	fx._setup(e, frames_of(file))
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	fx._mat = ShaderMaterial.new()
	fx._mat.shader = _shader
	fx._mat.set_shader_parameter("atlas", _texture(file))
	fx._mat.set_shader_parameter("frames", float(fx._frames))
	fx._mat.set_shader_parameter("tint", _color(e))
	fx._mat.set_shader_parameter("directed", bool(e.get("dir", false)) and dir.length() > 0.01)
	fx._mat.set_shader_parameter("dir_world", dir.normalized() if dir.length() > 0.01 else Vector3.RIGHT)
	fx._mat.set_shader_parameter("near_limit", float(data().get("near_limit", 1.5)))
	fx._mat.set_shader_parameter("size", float(e.get("size", 1.0)))
	var quad: MeshInstance3D = MeshInstance3D.new()
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2.ONE
	quad.mesh = mesh
	quad.material_override = fx._mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.extra_cull_margin = 4.0
	fx.add_child(quad)
	if id == "water_splash":
		fx._spray = quad
		fx._add_ring()
	parent.add_child(fx)
	fx.global_position = at
	return fx


## Лежащий эффект на земле в точке at: Decal сверху; кадры роста, потом остаётся stain (или последний кадр).
static func ground(parent: Node3D, id: String, at: Vector3, key: String) -> InkFx:
	var e: Dictionary = effect(id)
	if not can_show() or e.is_empty() or str(e["kind"]) != "ground" or parent == null or not parent.is_inside_tree():
		return null
	var v: int = pick(id, key)
	var file: String = str((e["files"] as Array)[v])
	var img: Image = _image(file)
	if img == null:
		return null
	var fx: InkFx = InkFx.new()
	var n: int = img.get_width() / FRAME
	if bool(e.get("still", false)):
		var one: int = key.sha256_buffer()[1] % n
		fx._ground_frames.append(ImageTexture.create_from_image(img.get_region(Rect2i(one * FRAME, 0, FRAME, FRAME))))
	else:
		for i: int in range(n):
			fx._ground_frames.append(ImageTexture.create_from_image(img.get_region(Rect2i(i * FRAME, 0, FRAME, FRAME))))
		var stains: Array = e.get("stains", [])
		if not stains.is_empty():
			fx._ground_frames.append(_texture(str(stains[v])))
	fx._setup(e, fx._ground_frames.size())
	fx._loop = false
	fx._decal = Decal.new()
	var s: float = float(e.get("size", 1.0))
	fx._decal.size = Vector3(s, 0.6, s)
	fx._decal.modulate = _color(e)
	fx._decal.texture_albedo = fx._ground_frames[0]
	fx._decal.cull_mask = 1
	fx.add_child(fx._decal)
	parent.add_child(fx)
	fx.global_position = at + Vector3(0, 0.05, 0)
	return fx


# Всплеск уже ставится на 20 см выше воды. Круги затухают ещё полсекунды после брызг.
func _add_ring() -> void:
	var surface: MeshInstance3D = MeshInstance3D.new()
	surface.name = "StepRing"
	surface.mesh = PlaneMesh.new()
	surface.position.y = -.182
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring = ShaderMaterial.new()
	_ring.shader = preload("res://shaders/step_ring.gdshader")
	surface.material_override = _ring
	add_child(surface)


func _setup(e: Dictionary, frames: int) -> void:
	_fps = maxf(1.0, float(e.get("fps", 10)))
	_frames = maxi(1, frames)
	_loop = bool(e.get("loop", false))


func _process(delta: float) -> void:
	_t += delta
	var f: int = int(_t * _fps)
	if _decal != null:
		_decal.texture_albedo = _ground_frames[mini(f, _ground_frames.size() - 1)]
		if f >= _ground_frames.size():
			set_process(false)  # лежит последним кадром
		return
	if _ring != null:
		_ring.set_shader_parameter("age", _t)
		if f >= _frames:
			_spray.hide()
			if _t >= 1.0:
				queue_free()
			return
	if _loop:
		f %= _frames
	elif f >= _frames:
		queue_free()
		return
	_mat.set_shader_parameter("frame", float(f))
