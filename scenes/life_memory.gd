extends Node3D
## Воспоминание живёт только в представлении. Оно не участвует в выборе целей,
## освещении, шагах мира и записи пути. В сцене остаётся только текущее воспоминание.
const INK: String = """
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform sampler2D paper : source_color, hint_default_white;
uniform float appear;
uniform float dissolve;
uniform vec3 origin;
uniform bool reflection = false;
varying vec3 p;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - origin;
	if (reflection) {
		// Только у силуэта из прошлой жизни. Ступни остаются на месте.
		float height = smoothstep(.02,1.6,p.y);
		float shift = (.14+.16*dissolve+.022*sin(p.y*21.))*height;
		POSITION = PROJECTION_MATRIX*(MODELVIEW_MATRIX*vec4(VERTEX,1.)+vec4(-shift,.07*height,0.,0.));
	} else {
		POSITION = PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
	}
}
void fragment() {
	vec4 tex = texture(paper, UV);
	float luma = sqrt(dot(tex.rgb, vec3(.3,.6,.1)));
	float rim = pow(1.0 - clamp(dot(NORMAL,VIEW),0.,1.), 2.0);
	float ink = smoothstep(.28,.74, sin(dot(FRAGCOORD.xy,vec2(.87,1.18)) + p.y*4.));
	float grain = sin(p.x*27.+p.z*32.) * .045 + sin(p.y*43.+p.z*15.) * .025;
	float h = p.y + grain + .09*sin(p.x*10.+p.z*7.);
	float ash = h*.45 + (p.x-p.z)*.24 + grain + .51;
	float edge = min(appear*2.2-h-.24, ash-dissolve*1.15);
	float line = 1.-smoothstep(.0,.14,edge);
	float light = clamp(luma*1.42 + rim*.4 - ink*.14,0.,1.);
	ALBEDO = mix(vec3(.075,.028,.019),vec3(1.45,.94,.46),light)
			+ vec3(1.1,.76,.39)*(rim*.72+line);
	ALPHA = tex.a * smoothstep(-.07,.05,edge) * appear * (1.-dissolve)
			* (.52 + rim*.33 + line*.13);
	if (reflection) {
		ALBEDO = vec3(.012,.007,.009)+vec3(.38,.21,.09)*line;
		ALPHA *= .85*smoothstep(.01,.34,p.y);
	}
}
"""
const HATCH: String = """
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
void vertex() { VERTEX += NORMAL * .003; }
void fragment() {
	float hatch = sin(dot(FRAGCOORD.xy,vec2(.69,.92)));
	float cross_line = sin(dot(FRAGCOORD.xy,vec2(.84,-.53)));
	float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	ALBEDO = vec3(1.,.62,.27);
	ALPHA = .47 * smoothstep(.55,.96,max(hatch,cross_line)) + .42 * rim;
}
"""

var _config: Dictionary = DeathTrace.data()["memory"]
var _sites: Array[Dictionary] = []
var _shown: Dictionary = {}
var _warned: Dictionary = {}
var _objects: Dictionary = {}
var _body: Node3D
var _figure: NoahFigure
var _inks: Array[ShaderMaterial] = []
var _elapsed: float = 0.0
var _rest: float = 0.0
var _falling: bool = false
var active: Dictionary = {}


## Подсветить предмет, только если действие есть и в записи законченной жизни,
## и в цепочке последствий, которую Ной сам запомнил.
static func remembered_objects() -> Dictionary:
	var known: Dictionary = {}
	for chain: Array in Head.chains:
		for link: String in chain:
			if not link.begins_with("a:"):
				continue
			var id: String = link.trim_prefix("a:")
			var action: Dictionary = Actions.actions.get(id, {})
			if action.get("kind") == "object":
				known[id] = action["target"]
	var objects: Dictionary = {}
	if known.is_empty():
		return objects
	for d: Dictionary in Head.deaths:
		var rec: int = int(d.get("rec", -1))
		if rec < 0 or str(d.get("arc", "")) != Head.arc or int(d["x"]) < 0:
			continue
		var records: Array = Head.records_for(str(d["from"]))
		if rec >= records.size():
			continue
		for entry: Array in records[rec].get("commands", []):
			var cmd: String = str(entry[2])
			if cmd.begins_with("action:"):
				var id: String = cmd.trim_prefix("action:").get_slice("#", 0)
				if known.has(id):
					objects[known[id]] = true
	return objects


func build(marks: Array[Dictionary], bodies: Dictionary) -> void:
	for mark: Dictionary in marks:
		var d: Dictionary = Head.deaths[int(mark["death"])]
		if str(d.get("arc", "")) == Head.arc:
			_sites.append({"cell": mark["cell"], "pose": mark["pose"], "death": mark["death"]})
	for id: String in remembered_objects():
		if not bodies.has(id):
			continue
		var source: MeshInstance3D = bodies[id]
		var lines: MeshInstance3D = MeshInstance3D.new()
		lines.mesh = source.mesh
		lines.transform = source.transform
		lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = Shader.new()
		mat.shader.code = HATCH
		lines.material_override = mat
		lines.hide()
		add_child(lines)
		_objects[id] = lines


func _seen(cell: Vector2i) -> bool:
	var here: Vector2i = WorldState.noah_cell()
	return Vector2(here - cell).length() <= float(_config["radius"]) \
			and Rules.dist(here, cell) <= Perception.noah_view_range(cell) \
			and Perception.can_see_cell(here, WorldState.noah_dir, cell)


func nearest() -> Dictionary:
	var here: Vector2i = WorldState.noah_cell()
	var best: Dictionary = {}
	var distance: int = 0
	for mark: Dictionary in _sites:
		var cell: Vector2i = mark["cell"]
		var dist: int = here.distance_squared_to(cell)
		if dist == 0 or _shown.has(cell) or (not best.is_empty() and dist > distance) or not _seen(cell):
			continue
		if not best.is_empty() and dist == distance and int(mark["death"]) < int(best["death"]):
			continue
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null and not camera.is_position_in_frustum(WorldView.cell_center(cell) + Vector3.UP):
			continue
		best = mark
		distance = dist
	return best


func advance(delta: float, available: bool) -> void:
	if _sites.is_empty() and _objects.is_empty():
		return
	visible = available and DeathTrace.echo_allowed() and not Body.asleep() and not Replay.active
	if not visible:
		_stop()
		return
	for id: String in _objects:
		(_objects[id] as MeshInstance3D).visible = _seen(Actions.object_cells[id])
	_rest = maxf(0.0, _rest - delta)
	if Settings.calm_flashback:
		_stop()
		return
	if not active.is_empty() and (WorldState.noah_cell() == active["cell"] or not _seen(active["cell"])):
		_stop()
	if active.is_empty():
		if _rest > 0.0:
			return
		var mark: Dictionary = nearest()
		if mark.is_empty():
			return
		_start(mark)
	_elapsed += delta
	var appear: float = float(_config["appear_s"])
	var fall: float = float(_config["fall_s"])
	var vanish: float = float(_config["vanish_s"])
	if _elapsed >= appear + fall + vanish:
		_stop()
		return
	if _body == null or not _body.visible:
		return
	if not _falling and _elapsed >= appear:
		_falling = true
		var back: bool = active["pose"] == "back"
		_figure.play_noah_death(back, _figure.noah_death_length(back) / fall)
	for mat: ShaderMaterial in _inks:
		mat.set_shader_parameter("appear", smoothstep(0.0, appear, _elapsed))
		mat.set_shader_parameter("dissolve", smoothstep(appear + fall, appear + fall + vanish, _elapsed))


func _start(mark: Dictionary) -> void:
	active = mark
	_elapsed = 0.0
	_falling = false
	if not _warned.has(mark["cell"]) and Thoughts.text().is_empty() and Thoughts.queued() == 0:
		_warned[mark["cell"]] = true
		Thoughts.push("death_place", str(_config["thought"]))
		Thoughts.step_taken()
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(NoahFigure.NOAH_MODEL):
		return
	if _body == null:
		_build_figure()
	if _figure.noah_death_length(false) <= 0.0:
		_body.hide()
		return
	_body.position = WorldView.cell_center(mark["cell"])
	_body.rotation.y = DeathTrace.yaw_of(Head.deaths[int(mark["death"])])
	for mat: ShaderMaterial in _inks:
		mat.set_shader_parameter("origin", _body.global_position)
	_body.process_mode = Node.PROCESS_MODE_INHERIT
	_figure.restart_memory()
	_body.show()


func _stop() -> void:
	if active.is_empty():
		return
	# Взгляд скользнул мимо, меню открылось до падения — дать досмотреть при возвращении.
	if _elapsed >= float(_config["appear_s"]) + float(_config["fall_s"]) * 0.5:
		_shown[active["cell"]] = true
	active = {}
	_rest = float(_config["rest_s"])
	if _body != null:
		_body.hide()
		# При выгрузке лагеря скрытый скелет оставался связан со светом очага.
		_body.queue_free()
		_body = null
		_figure = null
		_inks.clear()


func _build_figure() -> void:
	_body = Node3D.new()
	_body.hide()
	add_child(_body)
	_figure = NoahFigure.new()
	_figure.build(_body, StandardMaterial3D.new(), StandardMaterial3D.new())
	var shader: Shader = Shader.new()
	shader.code = INK
	for mesh: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mesh.mesh == null:
			continue
		for i: int in mesh.mesh.get_surface_count():
			var src: BaseMaterial3D = mesh.get_active_material(i) as BaseMaterial3D
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = shader
			if src != null and src.albedo_texture != null:
				mat.set_shader_parameter("paper", src.albedo_texture)
			var reflection := mat.duplicate() as ShaderMaterial
			reflection.set_shader_parameter("reflection",true)
			reflection.render_priority = -1
			mat.next_pass = reflection
			_inks.append(reflection)
			mesh.set_surface_override_material(i, mat)
			_inks.append(mat)
