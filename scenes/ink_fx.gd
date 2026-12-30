class_name InkFx
extends Node3D
## Эффект тушью (#179): рисованные кадры из атласа assets/fx/<файл>.png (кадры 512×512 в строку),
## описание — data/fx.json. Только показ: логика мира эффектов не видит, на них не подписывается.
## Летящий (fly) — квадрат лицом к камере, своей для каждой (игровой и камере глаз во флешбеке):
## поворот к камере и по направлению на экране считает шейдер. Лежащий (ground) — Decal сверху.
## Вариант — от ключа события (sha256), не случайно. Без графики (headless) эффектов нет.

const Cloud := preload("res://wash/ink_cloud.gd")
var _ink_smoke := false
const FILE: String = "res://data/fx.json"
const DIR: String = "res://assets/fx/"
const FRAME: int = 512
const SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform int wash_kind = 0;
uniform bool cycling = false;
uniform float frames = 1.0;
uniform float frame = 0.0;
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec3 dir_world = vec3(1.0, 0.0, 0.0);
uniform bool directed = false;
uniform float near_limit = 1.5;
uniform float size = 1.0;
uniform bool flame = false;
uniform bool mirror = false;
uniform float anchor = 0.0;
void vertex() {
	vec2 v = (VERTEX.xy + vec2(anchor,0.0)) * size;
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	if (directed) {
		vec3 d = (VIEW_MATRIX * vec4(dir_world, 0.0)).xyz;
		float a = length(d.xy)>.001 ? atan(d.y, d.x) : 0.;
		v = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * v;
	}
	if(wash_kind==1) {
		v.y *= 1.17;
		v.x *= .79+.048*frame;
		v.y += .016*frame*size;
	}
	if(wash_kind==2) v += vec2(.018*frame,.019*frame)*size;
	if(wash_kind==3) v.y *= 1.13;
	v *= clamp(-center.z / near_limit, 0.2, 1.0);
	VERTEX = center + vec3(v, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}
vec4 brush(vec2 uv, float col){
	// Не позволяем соседнему кадру просочиться через край листа при отдалении.
	vec2 p=clamp(uv,vec2(.011),vec2(.989));
	return texture(atlas,vec2((p.x+col)/frames,p.y));
}
void fragment() {
	float col = floor(frame);
	vec2 uv = vec2(mirror ? 1.-UV.x : UV.x, UV.y);
	vec4 t = brush(uv,col);
	if(wash_kind>0 || cycling){
		float next=cycling ? mod(col+1.,frames) : min(col+1.,frames-1.);
		float blend=smoothstep(.14,.89,fract(frame));
		t=mix(t,brush(uv,next),blend);
		if(wash_kind==1 || wash_kind==2){
			float w=wash_kind==2 ? .033 : .017;
			vec2 dp=vec2(w,.009);
			float soft=brush(uv+dp,col).a+brush(uv-dp,col).a;
			float tail=brush(uv+dp,next).a+brush(uv-dp,next).a;
			float paper=mix(soft,tail,blend);
			t.a=min(1.,t.a*(wash_kind==2 ? 1.17 : .82)+.25*paper);
			// Рассеянная серединка пара и взвеси подорвана по краям сухой кистью.
			vec2 center=wash_kind==2 ? vec2(.292+.068*frame,.572-.032*frame) : vec2(.5,.54);
			vec2 scale=wash_kind==2 ? vec2(.24,.093) : vec2(.31,.047);
			vec2 q=(uv-center)/scale;
			float feather=.14*sin(21.*uv.x+sin(42.*uv.y)+frame)+.13*cos(51.*uv.y-.8*frame);
			float loft=1.-smoothstep(.22,1.19,length(q)+feather);
			float life=smoothstep(.01,1.87,frame)*(1.-smoothstep(2.1,4.64,frame));
			t.a+=loft*life*(wash_kind==2 ? .16 : .115)*(1.-t.a);
		}
		if(!cycling) t.a*=1.-smoothstep(frames-1.,frames,frame);
	}
	ALBEDO = tint.rgb;
	if (flame) {
		// Внутренняя краска повторяет рисунок того же кадра с общей линией основания.
		vec2 core = (uv - vec2(.5,.842))*vec2(1.46,1.52)+vec2(.5,.842);
		float hot = texture(atlas,vec2((clamp(core.x,.002,.998)+col)/frames,clamp(core.y,.002,.998))).a;
		vec3 amber = mix(vec3(.81,.106,.017),vec3(1.,.51,.115),smoothstep(.19,.89,uv.y));
		ALBEDO = mix(amber,vec3(1.,.85,.41),hot)*1.38;
	}
	float border=min(min(uv.x,1.-uv.x),min(uv.y,1.-uv.y));
	ALPHA = t.a * tint.a * smoothstep(.0,.023,border);
}
"""

static var _d: Dictionary = {}
static var _shader: Shader = null
static var _textures: Dictionary = {}
static var _sheets: Dictionary = {}
var _finish: ShaderMaterial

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
	if not ResourceLoader.exists(DIR + file + ".png"):
		return 0
	return _texture(file).get_width() / FRAME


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
		if e.get("kind") in ["fly", "ground"]:
			if typeof(e.get("loop")) != TYPE_BOOL or (e.kind == "ground" and bool(e.loop)):
				errors.append(at + " — неверная петля")
			if float(e.get("fps", 0.)) <= 0. or float(e.get("size", 0.)) <= 0.:
				errors.append(at + " — неверная частота или размер")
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


## Позволяет различать соседние огни без обращения к генератору мира.
func dress(size: float, color: Color, phase: int = 0) -> void:
	_mat.set_shader_parameter("size", size)
	_mat.set_shader_parameter("tint", color)
	_t = float(phase % _frames) / _fps
	_mat.set_shader_parameter("frame", float(phase % _frames))


## Размер и цвет на ходу, кадры идут как шли.
func recolor(size: float, color: Color) -> void:
	_mat.set_shader_parameter("size", size)
	_mat.set_shader_parameter("tint", color)


## Поверх каких прозрачных слоёв рисовать.
func lift(priority: int) -> void:
	_mat.render_priority = priority


## Летящий эффект в точке at (мир), dir — направление удара в мире (для направленных). key — для варианта.
static func fly(parent: Node3D, id: String, at: Vector3, dir: Vector3, key: String, secondary: bool = false) -> InkFx:
	var site:Variant
	var depth:=0.
	var damp:=0.
	if id=="dust_fall" and can_show() and is_instance_valid(parent) and parent.is_inside_tree():
		var wash:Variant=parent.get("wash")
		if wash==null and parent.get_parent()!=null: wash=parent.get_parent().get("wash")
		if wash!=null and wash.has_method("landing"):
			depth=wash.landing(at)
			site=wash.basins
			if wash.basins!=null: damp=wash.basins.wet
			if depth>.12:
				id="water_splash"
				at.y=.20
	var kind := Cloud.effect(id, key)
	var battle := kind != id
	id = kind
	var e: Dictionary = effect(id)
	if not can_show() or e.is_empty() or str(e["kind"]) != "fly" or parent == null or not parent.is_inside_tree():
		return null
	var choice := key + ":" + str(parent.get_child_count()) if battle else key
	var file: String = str((e["files"] as Array)[pick(id, choice)])
	var fx: InkFx = InkFx.new()
	fx._setup(e, frames_of(file))
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	fx._mat = ShaderMaterial.new()
	fx._ink_smoke = id in ["billows", "pot_wisp"]
	fx._mat.shader = Cloud.PAINT if fx._ink_smoke else _shader
	if not fx._ink_smoke:
		fx._mat.set_shader_parameter("wash_kind",family(id))
		fx._mat.set_shader_parameter("cycling",id in ["smoke_loop","fire_loop"])
	fx._mat.set_shader_parameter("atlas", _texture(file))
	fx._mat.set_shader_parameter("frames", float(fx._frames))
	fx._mat.set_shader_parameter("tint", _color(e))
	fx._mat.set_shader_parameter("flame", id == "fire_loop")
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
	if depth>.12:
		var splash:=Color("bacbc7dc") if Clock.is_daylight(WorldState.step) else Color("718aa1ce")
		if secondary: splash.a*=.64
		fx.dress((1.03+.5*depth)*(.71 if secondary else 1.),splash)
		fx._fps=15.
		fx.lift(9)
		if site!=null and site.level(at)>.12:
			fx._ring.shader=preload("res://weather/ring.gdshader")
			fx._ring.set_shader_parameter("basin",site.relief)
			fx._ring.set_shader_parameter("land_size",site.size)
			fx._ring.set_shader_parameter("margin",.94-.39*site.wet)
			fx._ring.set_shader_parameter("force",.25+.45*depth)
			fx._ring.set_shader_parameter("subtle",.36 if secondary else .61)
			fx._ring.set_shader_parameter("night",site.night)
			fx.get_node("StepRing").scale=Vector3.ONE*(.61+depth*.32)*(.75 if secondary else 1.)
		fx._ring.render_priority=8
	elif id=="dust_fall":
		var ink:=Color("c5a77d7e") if secondary else _color(e)
		ink.a*=1.-.88*damp
		fx.dress(.92 if secondary else 1.48,ink,1 if secondary else 0)
		fx.lift(8)
	if fx._ink_smoke:
		Cloud.prepare(fx, fx._mat, parent, battle, id == "pot_wisp")
	return fx


## Лежащий эффект на земле в точке at: Decal сверху; кадры роста, потом остаётся stain (или последний кадр).
static func ground(parent: Node3D, id: String, at: Vector3, key: String, stamp: int = -1) -> InkFx:
	var e: Dictionary = effect(id)
	if not can_show() or e.is_empty() or str(e["kind"]) != "ground" or parent == null or not parent.is_inside_tree():
		return null
	var v: int = pick(id, key)
	var file: String = str((e["files"] as Array)[v])
	# Один набор текстур на атлас. Повторный шаг не читает изображение с видеокарты.
	if not _sheets.has(file):
		var img: Image = _image(file)
		if img == null:
			return null
		var tiles: Array[Texture2D] = []
		for i: int in range(img.get_width() / FRAME):
			var tile := img.get_region(Rect2i(i * FRAME, 0, FRAME, FRAME))
			tile.generate_mipmaps()
			tiles.append(ImageTexture.create_from_image(tile))
		_sheets[file] = tiles
	var fx := InkFx.new()
	var sheet: Array[Texture2D] = _sheets[file]
	if bool(e.get("still", false)):
		var one: int = stamp if stamp >= 0 else key.sha256_buffer()[1]
		fx._ground_frames.append(sheet[one % sheet.size()])
	else:
		fx._ground_frames.append_array(sheet)
		var stains: Array = e.get("stains", [])
		if not stains.is_empty():
			fx._ground_frames.append(_texture(str(stains[v])))
	fx._setup(e, fx._ground_frames.size())
	fx._loop = false
	fx._decal = Decal.new()
	var s: float = float(e.get("size", 1.0))
	fx._decal.size = Vector3(s, 0.095, s)
	fx._decal.modulate = _color(e)
	fx._decal.texture_albedo = fx._ground_frames[0]
	fx._decal.cull_mask = 1
	fx.add_child(fx._decal)
	parent.add_child(fx)
	fx.global_position = at + Vector3(0, 0.012, 0)
	if id in ["ink_death", "blood_drip", "blood_pool"] and parent.has_meta(&"painted_soil"):
		fx.add_finish(s, _color(e), .14 if id == "ink_death" else .50)
	return fx


## Тонкий слой краски над светящейся росписью и отблеск по границе жидкости.
func add_finish(width: float, color: Color, wet: float) -> ShaderMaterial:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * width
	var face := MeshInstance3D.new()
	face.mesh = plane
	face.position.y = .002
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_finish = ShaderMaterial.new()
	_finish.shader = preload("res://wash/surface.gdshader")
	_finish.set_shader_parameter("stamp", _decal.texture_albedo)
	_finish.set_shader_parameter("pigment", color)
	_finish.set_shader_parameter("wet", wet)
	face.material_override = _finish
	add_child(face)
	return _finish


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


static func family(id: String) -> int:
	match id:
		"dust_fall","dust_run": return 1
		"breath_loop": return 2
		"water_splash": return 3
	return 0


func _setup(e: Dictionary, frames: int) -> void:
	_fps = maxf(1.0, float(e.get("fps", 10)))
	_frames = maxi(1, frames)
	_loop = bool(e.get("loop", false))


func _process(delta: float) -> void:
	_t += delta
	if _ink_smoke:
		_mat.set_shader_parameter("frame", fmod(_t * _fps, float(_frames)))
		return
	var f: int = int(_t * _fps)
	if _decal != null:
		_decal.texture_albedo = _ground_frames[mini(f, _ground_frames.size() - 1)]
		if _finish != null:
			_finish.set_shader_parameter("stamp", _decal.texture_albedo)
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
	_mat.set_shader_parameter("frame", float(f)+fposmod(_t*_fps,1.))
