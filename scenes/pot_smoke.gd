class_name PotSmoke
extends Node3D
## Дым вне боя (#637): разбился дымокур — место на несколько секунд заволакивает. Читает EmbersState.smoke,
## мира не меняет. Мягкие клубы и поверх них рисованные струйки — те же кадры, что у дыма в бою и у костров
## (InkFx, smoke_loop). Без графики считает облака, но ничего не рисует.

## Горшок бьётся — тот же звук, что у упавших котелков.
const SOUND: String = "pots_fall"
const TINT := Color("cfc6b4")
const BODY := Color("6f675d")
const BODY_ALPHA: float = 0.6
const LINE_ALPHA: float = 0.7
## Клубы: сдвиг от середины клетки по земле, высота и размер, метры.
const PUFFS: Array[Vector4] = [
	Vector4(0.0, 0.0, 0.6, 2.6), Vector4(-1.0, 0.4, 0.45, 2.2), Vector4(1.0, -0.35, 0.5, 2.3),
	Vector4(0.3, 1.05, 0.35, 2.0), Vector4(-0.4, -1.05, 0.55, 2.1), Vector4(0.1, 0.1, 1.3, 2.2)]
## Струйки поверх: сдвиг по земле, высота и размер.
const LINES: Array[Vector4] = [
	Vector4(-0.75, 0.2, 0.75, 1.9), Vector4(0.7, 0.35, 0.8, 1.8), Vector4(0.0, -0.5, 0.9, 2.1),
	Vector4(0.25, 0.95, 0.7, 1.6), Vector4(-0.3, -0.95, 0.7, 1.7)]
## За сколько секунд расползается и расходится.
const RISE: float = 0.6
const FADE: float = 1.6
## Рисовать после ночного тона земли (map_air — 7): иначе дым на земле темнее, чем на людях.
const LAYER: int = 8
const SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
uniform vec4 tint : source_color = vec4(1.0);
uniform float size = 1.0;
uniform float phase = 0.0;
float grain(vec2 p) { return fract(sin(dot(floor(p), vec2(127.1, 311.7))) * 43758.5453); }
float soft(vec2 p) {
	vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(p), grain(p + vec2(1.0, 0.0)), f.x),
			mix(grain(p + vec2(0.0, 1.0)), grain(p + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	// Ближе к камере, чем клетка: иначе нижнюю половину клуба режет земля, а Ной стоит перед дымом.
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX * size, 1.0)).xyz + vec3(0.0, 0.0, 1.6);
}
void fragment() {
	vec2 p = UV * 3.0 + vec2(phase, phase * 0.7 + TIME * 0.35);
	float n = soft(p) * 0.65 + soft(p * 2.3 + 5.0) * 0.35;
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = tint.rgb * (0.86 + 0.28 * n);
	ALPHA = tint.a * smoothstep(1.0, 0.35, d + (n - 0.5) * 0.55);
}
"""

static var _shader: Shader = null
## Ключ облака -> {root, body, lines, age, over, gone}.
var _clouds: Dictionary = {}


func _process(delta: float) -> void:
	sync()
	for k: Variant in _clouds.keys():
		var c: Dictionary = _clouds[k]
		c["age"] = float(c["age"]) + delta
		if bool(c["over"]):
			c["gone"] = float(c["gone"]) + delta
			if float(c["gone"]) >= FADE:
				(c["root"] as Node3D).queue_free()
				_clouds.erase(k)
				continue
		_dress(c)


## Облака на экране — те, что есть в мире; лишние расходятся.
func sync() -> void:
	var now: Dictionary = {}
	for row: Variant in EmbersState.of().smoke:
		var r: Array = row
		var k: String = "%d,%d,%d" % [int(r[0]), int(r[1]), int(r[2])]
		now[k] = true
		if not _clouds.has(k):
			_clouds[k] = _cloud(Vector2i(int(r[0]), int(r[1])))
			if is_inside_tree() and not Replay.skipping_path():
				Sfx.play_at(SOUND, (_clouds[k]["root"] as Node3D).global_position)
	for k: Variant in _clouds:
		if not now.has(k):
			_clouds[k]["over"] = true


func count() -> int:
	return _clouds.size()


func _cloud(cell: Vector2i) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	root.position = WorldView.cell_center(cell)
	var body: Array[ShaderMaterial] = []
	var lines: Array[InkFx] = []
	if InkFx.can_show():
		for i: int in PUFFS.size():
			body.append(_puff(root, PUFFS[i], i))
		for i: int in LINES.size():
			var at := Vector3(LINES[i].x, LINES[i].z, LINES[i].y)
			var fx: InkFx = InkFx.fly(root, "smoke_loop", root.global_position + at, Vector3.ZERO, "smoke")
			if fx != null:
				fx.dress(0.1, Color(TINT, 0.0), i * 3)
				fx.lift(LAYER + 1)
				lines.append(fx)
	return {"root": root, "body": body, "lines": lines, "age": 0.0, "over": false, "gone": 0.0}


static func _puff(root: Node3D, p: Vector4, i: int) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.render_priority = LAYER
	mat.set_shader_parameter("phase", i * 1.7)
	mat.set_shader_parameter("tint", Color(BODY, 0.0))
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.material_override = mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.extra_cull_margin = 4.0
	root.add_child(quad)
	quad.position = Vector3(p.x, p.z, p.y)
	return mat


static func _dress(c: Dictionary) -> void:
	var grown: float = ease(clampf(float(c["age"]) / RISE, 0.0, 1.0), 0.4)
	var left: float = 1.0 - clampf(float(c["gone"]) / FADE, 0.0, 1.0)
	var wide: float = (0.35 + 0.65 * grown) * (1.25 - 0.25 * left)
	var body: Array = c["body"]
	for i: int in body.size():
		var mat: ShaderMaterial = body[i]
		mat.set_shader_parameter("size", PUFFS[i].w * wide)
		mat.set_shader_parameter("tint", Color(BODY, BODY_ALPHA * grown * left))
	var lines: Array = c["lines"]
	for i: int in lines.size():
		(lines[i] as InkFx).recolor(LINES[i].w * wide, Color(TINT, LINE_ALPHA * grown * left))


## Струйка над тлеющим горшком. Лагерь собирают до входа в дерево — тогда ждём его.
static func plume(parent: Node3D, at: Vector3, phase: int) -> void:
	if not parent.is_inside_tree():
		parent.ready.connect(plume.bind(parent, at, phase), CONNECT_ONE_SHOT)
		return
	var fx: InkFx = InkFx.fly(parent, "smoke_loop", parent.global_position + at, Vector3.ZERO, "smoke")
	if fx != null:
		fx.dress(1.3, Color(TINT, 0.6), phase)
		fx.lift(LAYER + 1)
