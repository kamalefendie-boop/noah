extends Node3D
## Живёт вместе с пустой бочкой в узле State. При загрузке сразу ставим
## последнюю позу. Время показа и координаты модели не участвуют в бое.
const Painted = preload("res://scenes/levels/camp_objects.gd")
const Wash = preload("res://wash/effects.gd")
const LAND := .40
const END := 1.15
const REACH := .64
var cask: Painted
var direction: Vector3
var shadow: MeshInstance3D
var stream: MeshInstance3D
var pigment: Color
var coats: Array[ShaderMaterial] = []
var age := 0.


## Горло к ближайшему месту разлива по ходу толчка. Из двух равных
## вариантов выбираем тот, где бочка меньше закрывает фигуру на экране.
static func heading(base: Vector3, push: Vector3, wet: Array[Vector3]) -> Vector3:
	var best := -INF
	var result := Vector3.RIGHT
	for point: Vector3 in wet:
		var delta := point - base
		delta.y = 0.
		if delta.length() < .25:
			continue
		var dir := delta.normalized()
		var score := push.normalized().dot(dir) - absf(delta.length() - REACH) * 1.6
		score += .25 * absf(dir.x - dir.z)
		if score > best:
			best = score
			result = dir
	return result


## При наклоне бочка опирается на обод дна, затем на выпуклые клёпки.
## После удара коротко качается и перекатывается поперёк своей оси.
static func pose(dir: Vector3, seconds: float) -> Transform3D:
	var u := clampf(seconds / LAND, 0., 1.)
	var t := maxf(0., seconds - LAND)
	var tilt := PI * .5 * (.32 * u + .68 * u * u)
	tilt += .17 * sin(24. * t) * exp(-9. * t) * (1. - smoothstep(.32, .58, t))
	var axis := Vector3.UP.cross(dir)
	var roll := .22 * smoothstep(0., .30, t) - .07 * smoothstep(.30, .50, t)
	var spin := Basis(axis, tilt) * Basis(Vector3.UP, roll)
	var height := maxf(.315 * sin(tilt) + .47 * absf(cos(tilt)), .395)
	var slide := .17 * smoothstep(0., 1., u) + .07 * sin(PI * u)
	var center := dir * slide + Vector3.UP * height - axis * (.395 * roll)
	return Transform3D(spin, center - spin.y * .47)


func setup(thing: Painted, wash: Wash, cell: Vector2i, live: bool) -> void:
	cask = thing
	var at := CombatGrid.from_world(cell)
	var wet := Wash.spill_cells(WorldState.combat)
	var points: Array[Vector3] = []
	var faces: Array[MeshInstance3D] = []
	for tile: Vector2i in CombatGrid.area(at):
		if not wet.has(tile):
			continue
		var key := "oil/%d/%d/" % [tile.x, tile.y]
		var face: MeshInstance3D = wash.areas.get(key + "0", wash.areas.get(key + "1"))
		if face != null:
			points.append(CombatGrid.center(tile))
			faces.append(face)
	var push := global_position - CombatGrid.center(CombatGrid.noah())
	direction = heading(global_position, push, points)
	shadow = _contact_shadow()
	if not faces.is_empty():
		pigment = faces[0].material_override.get_shader_parameter("pigment")
		var seat := CombatGrid.center(at)
		# Под непреодолимой бочкой нет игровой клетки лужи. Соединяем
		# пятна под корпусом, не помечая скользкими соседние сухие места.
		if not wet.has(at) and not CombatGrid.walkable(at, WorldState.combat):
			var under := MeshInstance3D.new()
			add_child(under)
			faces[0].tree_exiting.connect(under.queue_free)
			under.global_position = seat + Vector3.UP * .014
			wet[at] = pigment
			Wash.paint_spill(under, at, wet, CombatGrid.size())
			faces.append(under)
		var mouth := global_position + direction * REACH
		for face: MeshInstance3D in faces:
			var coat := face.material_override as ShaderMaterial
			coat.set_shader_parameter("mouth", Vector2(mouth.x, mouth.z))
			coat.set_shader_parameter("seat", Vector2(seat.x, seat.z))
			coats.append(coat)
		if live:
			stream = _jet()
			faces[0].tree_exiting.connect(stream.hide)
	age = 0. if live else END
	_draw_pose()
	if not live:
		coats.clear()
	set_process(live)


func _process(delta: float) -> void:
	age = minf(END, age + delta)
	_draw_pose()
	if age >= END:
		coats.clear()
		set_process(false)


func _draw_pose() -> void:
	var p := pose(direction, age)
	cask.pose_cask(p, age < .18)
	shadow.position = p * Vector3.UP * .47
	shadow.position.y = .016
	shadow.rotation.y = atan2(-direction.z, direction.x)
	shadow.scale.x = .72 + .42 * sin(minf(age / LAND, 1.) * PI * .5)
	var f := clampf((age - .24) / (END - .24), 0., 1.)
	for coat: ShaderMaterial in coats:
		coat.set_shader_parameter("front", 1. - (1. - f) * (1. - f))
	if stream != null:
		if age >= .77:
			stream.queue_free()
			stream = null
		elif age >= .14:
			_pour(p)


func _contact_shadow() -> MeshInstance3D:
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(.5,.5)
	fade.fill_to = Vector2(1.,.5)
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color("100802ed"), Color("10080200")])
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = fade
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.render_priority = 1
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.42, 1.02)
	var face := MeshInstance3D.new()
	face.mesh = plane
	face.material_override = mat
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)
	return face


func _jet() -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var jet := MeshInstance3D.new()
	jet.material_override = mat
	jet.mesh = ImmediateMesh.new()
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(jet)
	return jet


## Струя начинается на нижней кромке горловины, тянется по дуге к земле.
func _pour(p: Transform3D) -> void:
	var mesh := stream.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var side := Vector3.UP.cross(direction)
	var lip := p * Vector3.UP * .93 + side.cross(p.basis.y) * .285
	var width := .125 * smoothstep(.14, .25, age) * (1. - smoothstep(.42, .77, age))
	var reach := .24 * (1. - smoothstep(.36, .80, age))
	var bands := [-1., -.75, -.52, 1.]
	for k: int in 3:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i: int in 11:
			var f := float(i) * .1 * smoothstep(.14, .27, age)
			var point := lip + direction * (reach * f)
			point.y = lerpf(lip.y, .018, f * f)
			var span := side * width * (1. - .27 * sin(f * PI) + .09 * sin(f * 17. - age * 26.))
			var shine := .37 + .28 * cos(f * 14. - age * 33.)
			mesh.surface_set_color(pigment.lerp(Color("f5db9e"), shine if k == 1 else .025))
			mesh.surface_add_vertex(point + span * float(bands[k]))
			mesh.surface_add_vertex(point + span * float(bands[k+1]))
		mesh.surface_end()
