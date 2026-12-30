extends RefCounted
## Один переход игровой вещи. Все времена в секундах показа при скорости 1×.
const Painted = preload("res://scenes/levels/camp_objects.gd")
const Wind = preload("res://scenes/field_fabric.gdshader")
const Tip = preload("res://scenes/field_tip.gd")
const Serving = preload("res://scenes/field_serving.gd")
const Kettle = preload("res://scenes/field_kettle.gd")
var _kettle: Kettle
var _serving: Serving
var _boiling := false
const Awning = preload("res://scenes/field_awning.gd")
const SPILL_START := Tip.SPILL_START
const IMPACT := Tip.IMPACT
const FORD_REST := 1.65
var _tip: Tip
var _awning: Awning
const CUTS: Dictionary = {"guy_rope":"tight", "ford_rope":"tight", "tether":"tied"}
var _show: String = ""
var _events: int = 0
var _prop: Node3D
var _reach := Vector3.ZERO
var _splash: MultiMeshInstance3D
var elapsed: float = 0.0
var _end: float = 0.0
var _body: MeshInstance3D
var _light: OmniLight3D
var _yaw: float
var _pot: Painted
var _ember: MeshInstance3D
var _puddle: MeshInstance3D
var _jet: MeshInstance3D
var _broth: ShaderMaterial
var _coats: Array[ShaderMaterial] = []


static func can_start(kind: String, before: String, after: String) -> bool:
	if kind == "brazier":
		return before == "lit" and after == "tipped"
	if kind == "stew":
		return before == "full" and after == "spilled"
	return CUTS.has(kind) and before == CUTS[kind] and after == "cut"


func advance(delta: float, settle: bool = false) -> bool:
	var before := elapsed
	elapsed = _end if settle else elapsed + delta
	if elapsed < _end and InkFx.can_show() and not Settings.calm_flashback_on(): _impact()
	if _tip != null:
		_tip.apply(_body, minf(_sample(before,IMPACT),_end), _light)
	elif _awning != null:
		_awning.pose(minf(elapsed,_end))
	for coat: ShaderMaterial in _coats:
		coat.set_shader_parameter("seconds", minf(elapsed,_end))
	if elapsed >= _end:
		if is_instance_valid(_splash): _splash.queue_free()
		if _pot != null:
			if _serving != null:
				_serving.pose(_end)
			_kettle.finish(_pot,_body)
			_puddle.scale = Vector3.ONE
			_puddle.position = _pot.basis * Vector3(-1.02, 0., 0.)
			_puddle.show()
			_jet.hide()
			_jet.queue_free()
		return true
	if _pot != null:
		_pour_frame(_sample(before,Kettle.HIT))
	return false


## При 15 кадрах/с вся первая отдача может пройти между двумя кадрами.
## Даём один кадр касания без сдвига часов или задержки следующих событий.
func _sample(before: float, hit: float) -> float:
	if before < hit and elapsed >= hit and elapsed-hit < .067:
		return hit
	return elapsed


func tip_brazier(bowl: MeshInstance3D, glow: OmniLight3D, yaw: float) -> void:
	_body = bowl
	_show = "brazier"
	_prop = bowl.get_parent()
	_light = glow
	_yaw = yaw
	_tip = Tip.new(yaw)
	_end = Tip.REST


func pour(pot: Painted, pool: MeshInstance3D, boiling: bool = false) -> void:
	_end = Kettle.REST
	_pot = pot
	_boiling = boiling
	if not _boiling:
		_serving = Serving.new(pot,pot.fill)
	_prop = pot
	_show = "stew"
	_body = pot.find_child("Body", true, false) as MeshInstance3D
	_ember = pot.find_child("Ember", true, false) as MeshInstance3D
	_yaw = pot.rotation.y
	_kettle = Kettle.new(_body,_yaw)
	_puddle = pool
	_jet = MeshInstance3D.new()
	pot.add_child(_jet)
	_broth = ShaderMaterial.new()
	_broth.shader = preload("res://scenes/field_pour.gdshader")
	_broth.set_shader_parameter("boiling",_boiling)
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 9
	tube.rings = Kettle.RINGS-2
	tube.cap_top = false
	tube.cap_bottom = false
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tube.get_mesh_arrays())
	mesh.surface_set_material(0, _broth)
	_jet.mesh = mesh
	_jet.extra_cull_margin = .6

func _pour_frame(when: float) -> void:
	if _serving != null:
		_serving.pose(elapsed)
	var angle := _kettle.angle(when)
	var tilt := _kettle.tilt(angle)
	_body.transform = tilt * Transform3D(_kettle.spin,Vector3.ZERO)
	if _boiling:
		# Горизонтальное сечение наклонённого котла. По достижении
		# края свободная поверхность следует за самой низкой точкой.
		var level := minf(.628,.69*cos(angle)-.326*sin(angle)+.012)
		level -= .132*smoothstep(Kettle.LAND,Kettle.EMPTY,elapsed)
		_pot.fill.position = tilt.origin + Vector3.UP*(level-.628)
		_pot.fill.visible = elapsed < Kettle.EMPTY
		var surface := _pot.fill.get_active_material(0) as ShaderMaterial
		surface.set_shader_parameter("section",Vector3(cos(angle),sin(angle),level))
	else:
		_pot.fill.basis = _kettle.spin
		var empty: float = smoothstep(Kettle.POUR-.08,Kettle.HIT,elapsed)
		_pot.fill.visible = empty < 1.
		_pot.fill.scale = Vector3(1. - .9 * empty, 1., 1. - .78 * empty)
		# Уровень похлёбки остаётся горизонтальным, пока чаша поворачивается под ним.
		_pot.fill.position = tilt * Vector3(-.32*empty, .628 + .043*empty, 0.) - Vector3.UP * .628
	var lip: Vector3 = tilt * Vector3(-.35, .685, 0.)
	var progress := clampf((elapsed-Kettle.LAND)/(Kettle.END_STREAM+.065-Kettle.LAND),0.,1.)
	var spread := progress*(2.-progress)
	_puddle.visible = spread > 0.
	_puddle.scale = Vector3(maxf(.001, sqrt(spread)), 1., maxf(.001, spread))
	_puddle.position = _pot.basis * Vector3(lerpf(_kettle.packet(Kettle.POUR,Kettle.LAND).x,-1.02,spread),0.,0.)
	if elapsed > Kettle.HIT-.06:
		_ember.hide()
	_jet.visible = elapsed > Kettle.POUR and elapsed < Kettle.END_STREAM
	if _jet.visible:
		_broth.set_shader_parameter("stream",_kettle.stream(elapsed))
	_broth.set_shader_parameter("lip", lip)
	_broth.set_shader_parameter("seconds", elapsed)


func drop_canvas(awning: Awning) -> void:
	_end = Awning.REST
	_show = "canvas"
	_prop = awning.cloth.get_parent()
	_awning = awning
	_reach = awning.front + awning.across*awning.size.x*.5 + awning.depth*awning.size.y*.5


func cut_span(rope: MeshInstance3D, end: MeshInstance3D) -> void:
	_end = FORD_REST
	_show = "ford"
	_prop = rope.get_parent()
	_reach = rope.basis.x
	_bend(rope, 3)
	_bend(end, 6)


## На общем меше не меняем ни вершины, ни материал. Для движения используем
## локальные копии с той же росписью и тем же контуром.
func _bend(piece: MeshInstance3D, kind: int) -> void:
	piece.extra_cull_margin = 4.0
	for i: int in piece.mesh.get_surface_count():
		var original: Material = piece.get_surface_override_material(i)
		var coat := ShaderMaterial.new()
		coat.shader = Wind
		coat.set_shader_parameter("kind", kind)
		coat.set_shader_parameter("base", piece.position)
		coat.set_shader_parameter("stretch", piece.scale)
		if original is ShaderMaterial:
			coat.set_shader_parameter("paint", original.get_shader_parameter("paint"))
		else:
			coat.set_shader_parameter("ink", true)
		piece.set_surface_override_material(i, coat)
		_coats.append(coat)


func cut_knot(rope: MeshInstance3D, loose: MeshInstance3D) -> void:
	_end = .68
	_bend(rope,5)
	_bend(loose,4)


## Рисованные кадры проекта. Каждая точка срабатывает один раз даже на редком кадре.
func _stroke(at: float, flag: int, kind: String, pos: Vector3, size: float, tint: Color) -> InkFx:
	if elapsed<at or (_events & flag)!=0: return null
	_events |= flag
	var fx := InkFx.fly(_prop,kind,_prop.to_global(pos),Vector3.UP,_show+str(flag))
	if fx!=null: fx.dress(size,tint)
	return fx


func _impact() -> void:
	match _show:
		"brazier":
			var edge := _tip.lip(IMPACT) + Vector3.UP*.09
			_stroke(IMPACT,1,"dust_fall",edge,1.17,Color("bd9872c2"))
		"canvas":
			# Воздух выходит сначала с одной, затем с другой стороны.
			_stroke(.72,1,"dust_fall",_awning.mast.position+_awning.depth*1.81+Vector3.UP*.13,1.04,Color("bd987288"))
			_stroke(.86,2,"dust_fall",_reach - _awning.across*.58 + Vector3.UP*.14,1.26,Color("c5a47c7a"))
			_stroke(1.04,4,"dust_fall",_reach+_awning.depth*.7+Vector3.UP*.13,1.38,Color("bb977779"))
		"ford":
			if elapsed>.35 and elapsed<1.24: _splash_frame(true)
			elif is_instance_valid(_splash): _splash.hide()
			_stroke(.38,1,"water_splash",_reach*.36+Vector3.UP*.2,1.38,Color("bbd3cddd"))
			_stroke(.51,2,"water_splash",_reach*.52+Vector3.UP*.2,1.93,Color("c6e1e3ef"))
			_stroke(.71,4,"water_splash",_reach*.62+Vector3.UP*.2,.78,Color("c9dadddf"))
		"stew":
			var steam: InkFx = null
			if not _boiling:
				steam = _stroke(Kettle.LAND+.035,1,"breath_loop",Vector3(-1.,.23,.03),1.68,Color("efdcc6cb"))
			if steam!=null:
				steam._loop=false
				steam.create_tween().tween_property(steam,"position",steam.position+Vector3(-.28,.7,.04),.82)
			if elapsed>Kettle.LAND: _splash_frame()


## От обода отделяется порция густой похлёбки. Брызги вытягиваются
## по скорости, у земли теряют высоту, ещё немного растекаются.
func _splash_frame(water: bool=false) -> void:
	if _splash==null:
		_splash=MultiMeshInstance3D.new()
		_prop.add_child(_splash)
		var mesh:=MultiMesh.new()
		mesh.transform_format=MultiMesh.TRANSFORM_3D
		mesh.use_colors=true
		var sphere:=SphereMesh.new()
		sphere.radial_segments=6
		sphere.rings=3
		mesh.mesh=sphere
		mesh.instance_count=49 if water else 32
		var dye:=StandardMaterial3D.new()
		dye.vertex_color_use_as_albedo=true
		dye.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		_splash.material_override=dye
		_splash.multimesh=mesh
		_splash.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i: int in _splash.multimesh.instance_count:
		var r := fposmod(i*.6180339,1.)
		var s := fposmod(i*.35147,1.)
		if water:
			var along := fposmod(.2419*i+.4,1.)
			var t_water := elapsed-.365-.26*along-.055*r
			var rise := .17+.26*r
			var f := clampf(t_water/rise,0.,1.)
			var loc := _reach*(.344+.316*along)+Vector3.UP*(.036+4.905*rise*rise*f*(1.-f))
			var dir:=_reach.normalized().rotated(Vector3.UP,1.571*(1. if i%2==0 else -1.)+s-.5)
			loc += dir*(.16+.43*s)*f
			var w := (.018+.025*s)*smoothstep(.0,.12,f)*(1.-smoothstep(.73,1.,f))
			var slope := Basis(dir.cross(Vector3.UP),1.93*f-.80).scaled_local(Vector3(w,w*(1.51-absf(f-.5)),w))
			_splash.multimesh.set_instance_transform(i,Transform3D(slope,loc))
			_splash.multimesh.set_instance_color(i,Color("73978e").lerp(Color("fff3c9"),r))
			continue
		if i>=29:
			# Три отдельные капли отделяются от обода после основной струи.
			var start := Kettle.EMPTY-.026+.064*(i-29)
			var drop := _kettle.packet(start,elapsed)
			var amount := .026*(1.-smoothstep(.09,.15,elapsed-start)) if elapsed>start else 0.
			var shape := Basis.IDENTITY.scaled(Vector3(1.,1.65,1.)*amount)
			var at := Vector3(drop.x-.064*(elapsed-start),drop.y,(i-30)*.045)
			_splash.multimesh.set_instance_transform(i,Transform3D(shape,at))
			_splash.multimesh.set_instance_color(i,Color("ded2b8") if _boiling else Color("bd612c"))
			continue
		var a := sin(i*4.9)*1.39
		var v := Vector3(-cos(a),0.,sin(a))
		var t := elapsed-Kettle.LAND-.14*s
		var flight := .12+.19*r
		var u := clampf(t/flight,0.,1.)
		var flat := maxf(.0,t-flight)
		var p := Vector3(-1.11-.08*s,.037,0.)+v*(.14+.36*r+.09*sin(i*3.1))*(u+minf(.11,flat))
		p.y+=4.905*flight*flight*u*(1.-u)
		var radius := (.022+.032*s)*(1.-.48*s)*(1.-smoothstep(.0,.16,flat)) if t>0. else .0
		var basis := Basis(Vector3.UP,a).scaled_local(Vector3(radius*1.66,radius*lerpf(.51,.13,smoothstep(.0,.04,flat)),radius))
		_splash.multimesh.set_instance_transform(i,Transform3D(basis,p))
		var tint := Color("8b8271").lerp(Color("efdcbb"),s) if _boiling else Color("873713").lerp(Color("ffd587"),s)
		_splash.multimesh.set_instance_color(i,tint)
