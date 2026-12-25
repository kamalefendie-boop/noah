class_name DeathTrace
extends Node3D
## След смерти на земле (#386, только показ — мир его не видит). На клетке прошлой смерти лежит тень Ноя
## в позе падения (назад или вперёд — как упал, повёрнута, куда смотрел); край тени дышит, вблизи Ноя тень
## бледнеет. Ной встал на клетку смерти — «миг смерти»: на долю секунды удар той смерти с кровью, повисшей
## в воздухе (DeathMoment), и удар сердца (звук death_echo). Раз за заход; не в бою, не в разговоре,
## не в прологе, не застывшим; «Спокойный флешбек» — только звук. Модели Ноя нет или нет графики — бледная клякса, как раньше.
## Силуэт снимается один раз за запуск: модель Ноя в последнем кадре падения сверху (SubViewport).
## Числа — data/death_trace.json.

const DATA: String = "res://data/death_trace.json"
const COLOR_INK: Color = Color(0.05, 0.05, 0.07)

const SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec4 ink : source_color = vec4(0.05, 0.05, 0.07, 1.0);
uniform float fade = 1.0;
uniform float strength = 0.55;
uniform float breathe = 0.08;
uniform float speed = 0.6;
uniform float seed = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	float m = texture(mask, UV).a;
	float t = TIME * speed + seed;
	float n = noise(UV * 9.0 + vec2(t, -t * 0.7));
	float edge = 0.35 + breathe * sin(t * 1.7 + n * 3.0) + (n - 0.5) * 0.25;
	ALBEDO = ink.rgb;
	ALPHA = smoothstep(edge - 0.12, edge + 0.12, m) * strength * fade;
}
"""

## Силуэты на весь запуск: "back" / "forward" → Texture2D. Пусто — ещё не сняты или снять нельзя.
static var silhouettes: Dictionary = {}
static var _shooting: bool = false
static var _shader: Shader

## Метки: {cell: Vector2i, node: MeshInstance3D, mat: ShaderMaterial|null, death: индекс в Head.deaths}.
var marks: Array[Dictionary] = []
var _on_cell: Vector2i = Vector2i(-99999, -99999)
var _echo_at_ms: int = -100000
## Что сработало последним — для тестов: "flash" / "sound" (Спокойный флешбек) / "".
var last_echo: String = ""
var _flash: CanvasLayer


static func data() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return parsed if parsed is Dictionary else {}


static func num(key: String, fallback: float) -> float:
	var v: Variant = data().get(key, fallback)
	return float(v) if v is float or v is int else fallback


## Упал назад или вперёд — по записи смерти (у старых записей направления нет — вперёд).
static func falls_back(d: Dictionary) -> bool:
	if not d.has("dir"):
		return false
	return WorldView.death_falls_back(Vector2i(int(d["x"]), int(d["y"])), int(d["dir"]), d.get("hit", []))


## Поворот тени: модель смотрит в +Z, повёрнута туда, куда Ной смотрел.
static func yaw_of(d: Dictionary) -> float:
	var f: Vector2i = WorldState.DIRS[posmod(int(d.get("dir", 2)), WorldState.DIRS.size())]
	return atan2(float(f.x), float(f.y))


## Насколько видна тень, если Ной в dist клетках: вблизи — min_alpha, дальше far — целиком.
static func fade_at(dist: float) -> float:
	var near: float = num("near", 1.0)
	var far: float = maxf(near + 0.01, num("far", 4.0))
	return clampf(num("min_alpha", 0.15) + (1.0 - num("min_alpha", 0.15)) * (dist - near) / (far - near),
			num("min_alpha", 0.15), 1.0)


## Пересобрать метки по Head.deaths (вид пересоздаётся после каждого возврата).
func build(blots: Array[Texture2D]) -> void:
	for m: Dictionary in marks:
		(m["node"] as Node).queue_free()
	marks.clear()
	var last_at: Dictionary = {}  # на клетке — последняя смерть сверху
	for i: int in range(Head.deaths.size()):
		var d: Dictionary = Head.deaths[i]
		if int(d["x"]) < 0:
			continue  # запись срыва — без места (#219)
		last_at[Vector2i(int(d["x"]), int(d["y"]))] = i
	var cells: Array = last_at.keys()
	cells.sort()
	for cell: Vector2i in cells:
		var i: int = int(last_at[cell])
		var d: Dictionary = Head.deaths[i]
		var pose: String = "back" if falls_back(d) else "forward"
		var mark: Dictionary = {"cell": cell, "death": i, "pose": pose, "mat": null}
		mark["node"] = _shadow_node(d, pose, i) if silhouettes.has(pose) else _blot_node(blots, i)
		mark["shadow"] = silhouettes.has(pose)
		(mark["node"] as Node3D).position = WorldView.cell_center(cell) + Vector3(0, 0.02 + 0.001 * (i % 7), 0)
		add_child(mark["node"] as Node3D)
		marks.append(mark)
	_on_cell = WorldState.noah_cell()  # проснулся на клетке смерти — не вздрагивает
	if not silhouettes.has("back") and _can_shoot():
		_shoot_silhouettes(blots)


func _shadow_node(d: Dictionary, pose: String, i: int) -> MeshInstance3D:
	var plane: PlaneMesh = PlaneMesh.new()
	var size: float = num("shot_m", 3.6)
	plane.size = Vector2(size, size)
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("mask", silhouettes[pose])
	mat.set_shader_parameter("ink", COLOR_INK)
	mat.set_shader_parameter("strength", num("strength", 0.55))
	mat.set_shader_parameter("breathe", num("breathe", 0.08))
	mat.set_shader_parameter("speed", num("speed", 0.6))
	mat.set_shader_parameter("seed", float(i) * 1.37)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = mat
	mi.rotation.y = yaw_of(d)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Запасная клякса (нет модели, нет графики): прежняя, только бледнее.
func _blot_node(blots: Array[Texture2D], i: int) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var tex: Texture2D = blots[i % blots.size()] if not blots.is_empty() else null
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(COLOR_INK, num("blot_alpha", 0.35))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if tex != null:
		var plane: PlaneMesh = PlaneMesh.new()
		plane.size = Vector2(1.0, 1.0)
		mat.albedo_texture = tex
		mi.mesh = plane
	else:
		var disc: CylinderMesh = CylinderMesh.new()
		disc.top_radius = 0.35
		disc.bottom_radius = 0.35
		disc.height = 0.02
		mi.mesh = disc
	mi.material_override = mat
	mi.rotation.y = float((i * 137) % 360) * PI / 180.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _can_shoot() -> bool:
	return not _shooting and DisplayServer.get_name() != "headless" \
			and ResourceLoader.exists(NoahFigure.NOAH_MODEL) and ResourceLoader.exists(NoahFigure.HUMANOID_ANIMS)


## Снять силуэты «назад» и «вперёд»: модель Ноя в последнем кадре падения, камера сверху, фон прозрачный.
## Потом метки этого вида пересобираются с тенью. Не вышло — остаются кляксы.
func _shoot_silhouettes(blots: Array[Texture2D]) -> void:
	_shooting = true
	var px: int = int(num("shot_px", 320))
	var got: Dictionary = {}
	for pose: String in ["back", "forward"]:
		var vp: SubViewport = SubViewport.new()
		vp.size = Vector2i(px, px)
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var cam: Camera3D = Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = num("shot_m", 3.6)
		cam.position = Vector3(0, 5, 0)
		vp.add_child(cam)
		cam.look_at_from_position(Vector3(0, 5, 0), Vector3.ZERO, Vector3(0, 0, -1))
		var body: Node3D = Node3D.new()
		vp.add_child(body)
		var fig: NoahFigure = NoahFigure.new()
		fig.build(body, StandardMaterial3D.new(), StandardMaterial3D.new())
		add_child(vp)
		var length: float = fig.noah_death_length(pose == "back")
		if length <= 0.0:
			vp.queue_free()
			continue
		fig.play_noah_death(pose == "back", 1.0, length, false)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			_shooting = false
			return
		var img: Image = vp.get_texture().get_image()
		vp.queue_free()
		var tex: Texture2D = silhouette_from(img, int(num("blur_px", 48)))
		if tex != null:
			got[pose] = tex
	_shooting = false
	if got.size() == 2:
		silhouettes = got
		build(blots)


## Силуэт из снимка: чёрный, альфа — мягкая (уменьшить и вернуть — размытие края). null — снимок пуст.
static func silhouette_from(img: Image, blur_px: int) -> Texture2D:
	if img == null or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGBA8)
	var any: bool = false
	for y: int in range(0, img.get_height(), 4):
		for x: int in range(0, img.get_width(), 4):
			if img.get_pixel(x, y).a > 0.5:
				any = true
				break
		if any:
			break
	if not any:
		return null
	var w: int = img.get_width()
	var h: int = img.get_height()
	var a: PackedFloat32Array = PackedFloat32Array()
	a.resize(w * h)
	for y: int in range(h):
		for x: int in range(w):
			a[y * w + x] = img.get_pixel(x, y).a
	var r: int = maxi(1, blur_px / 6)
	for _pass: int in range(3):  # три прохода коробкой — почти гаусс
		a = _box(a, w, h, r, true)
		a = _box(a, w, h, r, false)
	var mask: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in range(h):
		for x: int in range(w):
			mask.set_pixel(x, y, Color(0, 0, 0, a[y * w + x]))
	return ImageTexture.create_from_image(mask)


## Размытие коробкой по строкам или столбцам (скользящая сумма).
static func _box(src: PackedFloat32Array, w: int, h: int, r: int, rows: bool) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(w * h)
	var lines: int = h if rows else w
	var n: int = w if rows else h
	for l: int in range(lines):
		var sum: float = 0.0
		for k: int in range(-r, r + 1):
			sum += src[_at(l, clampi(k, 0, n - 1), w, rows)]
		for k: int in range(n):
			out[_at(l, k, w, rows)] = sum / float(2 * r + 1)
			sum += src[_at(l, mini(k + r + 1, n - 1), w, rows)] - src[_at(l, maxi(k - r, 0), w, rows)]
	return out


static func _at(line: int, k: int, w: int, rows: bool) -> int:
	return line * w + k if rows else k * w + line


func _process(_delta: float) -> void:
	var noah: Vector2i = WorldState.noah_cell()
	for m: Dictionary in marks:
		var cell: Vector2i = m["cell"]
		var dist: float = Vector2(cell - noah).length()
		var node: MeshInstance3D = m["node"]
		if bool(m["shadow"]):
			(node.material_override as ShaderMaterial).set_shader_parameter("fade", fade_at(dist))
	if noah != _on_cell:
		_on_cell = noah
		step_on(noah)


## Ной встал на клетку: если тут умирал — «миг смерти».
func step_on(cell: Vector2i) -> void:
	for m: Dictionary in marks:
		if m["cell"] == cell:
			echo(Head.deaths[int(m["death"])])
			return


static func echo_allowed() -> bool:
	return WorldState.combat.is_empty() and not Dialogues.is_open() and not Prologue.active() \
			and not WorldState.noah_frozen() and not RunState.simulating and not RunState.building


## Удар сердца и, если можно, на долю секунды — застывший миг удара той смерти (DeathMoment, #636).
func echo(d: Dictionary) -> void:
	var e: Dictionary = data().get("echo", {})
	var now: int = Time.get_ticks_msec()
	if not echo_allowed() or now - _echo_at_ms < int(float(e.get("cooldown_s", 3.0)) * 1000.0):
		return
	_echo_at_ms = now
	Sfx.play("death_echo")
	last_echo = "sound"
	if Settings.calm_flashback:
		return
	var path: String = DeathMoment.frame_of(d)
	if path == "" or not is_inside_tree() or not FileAccess.file_exists(path):
		return
	var img: Image = Image.load_from_file(path)
	if img == null or img.is_empty():
		return
	last_echo = "flash"
	if img.get_format() == Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGBA8)
	var moment: DeathMoment = DeathMoment.new()
	var blow: bool = DeathMoment.is_blow(d, path)
	moment.setup(ImageTexture.create_from_image(img), blow, "death:%s:%s,%s" % [d.get("step", 0), d.get("x", 0), d.get("y", 0)])
	# Миг удара надо успеть разглядеть: он плотнее и держится чуть дольше простого кадра.
	var c: Dictionary = DeathMoment.config()
	_show_flash(moment, e, float(c["strength"]) if blow else float(e.get("flash_alpha", 0.55)),
			float(c["hold"]) if blow else float(e.get("hold", 0.12)))


func _show_flash(rect: DeathMoment, e: Dictionary, strength: float, hold: float) -> void:
	if _flash != null:
		_flash.queue_free()
	_flash = CanvasLayer.new()
	_flash.layer = 30
	rect.modulate.a = 0.0
	_flash.add_child(rect)
	add_child(_flash)
	var tw: Tween = rect.create_tween()
	tw.tween_property(rect, "modulate:a", strength, float(e.get("flash_in", 0.05)))
	tw.tween_interval(hold)
	tw.tween_property(rect, "modulate:a", 0.0, float(e.get("flash_out", 0.35)))
	tw.tween_callback(_flash.queue_free)
