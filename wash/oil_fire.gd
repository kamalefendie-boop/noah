extends Node3D
## Жар в плёнке и языки над ней получают одну точку поджога из боя.
## Положение на берегу задаётся в метрах от горловины, а не шагом сетки.
const Paint := preload("res://wash/licks.gdshader")
const DELAY := .45
const SPEED := 3.16
const SEGMENTS := 16
const SIDES := 10
var skins: Array[ShaderMaterial] = []
var lamp: OmniLight3D
var elapsed := 0.
var _ignition_distance := 0.
var _waited := 0.
var source: Vector3
var centroid := Vector3.ZERO
var embers: MultiMeshInstance3D
var start_point: Vector3
var rain:Variant
var paint:=ShaderMaterial.new()
var plume:MeshInstance3D


func light(sheet: MeshInstance3D, film: MeshInstance3D, mouth: Vector3, axis: Vector3, event: Dictionary, live: bool) -> void:
	source = CombatGrid.center(Vector2i(event.x,event.y))
	# Та же вытянутая граница струи, что в CaskFall.arrival и spill.gdshader.
	# Угли могут прилететь раньше, чем масло достигнет дальнего края.
	var offset := (source - mouth).slide(Vector3.UP)
	var across := offset.dot(Vector3.UP.cross(axis)) * 1.38
	_ignition_distance = maxf(0., Vector2(offset.dot(axis), across).length() - .095)
	elapsed = -DELAY if live else 1.6
	for face: MeshInstance3D in [sheet,film]:
		if is_instance_valid(face): skins.append(face.material_override as ShaderMaterial)
	var points:=PackedVector3Array()
	for tile:Array in event.tiles:
		var p:=CombatGrid.center(Vector2i(tile[0],tile[1]))
		points.append(p)
		centroid+=p
	if points.is_empty() or skins.is_empty():
		set_process(false)
		return
	centroid/=float(points.size())
	paint.shader=Paint
	paint.render_priority=9
	paint.set_shader_parameter("grain",preload("res://assets/fx/fx_fire_loop_a.png"))
	paint.set_shader_parameter("inlet",Vector4(mouth.x,mouth.z,axis.x,axis.z))
	plume=MeshInstance3D.new()
	var beds := stream(points, mouth, axis, CombatGrid.size())
	plume.mesh = brush(beds, centroid)
	var count := beds.size()
	beds.resize(MAX_WICKS)
	for skin: ShaderMaterial in skins:
		skin.set_shader_parameter("wick_count", count)
		skin.set_shader_parameter("wicks", beds)
	plume.extra_cull_margin=1.55
	plume.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.material_override=paint
	add_child(plume)
	plume.add_to_group(&"burning_film")
	plume.global_position=centroid
	lamp=OmniLight3D.new()
	lamp.light_color=Color("ff9b49")
	lamp.omni_range=clampf(1.98+sqrt(float(points.size()))*.54,2.1,4.1)
	lamp.light_specular=.24
	lamp.shadow_enabled=false
	add_child(lamp)
	if live and WorldState.objects.get("arena_brazier") == "tipped" and Actions.object_cells.has("arena_brazier"):
		var where: Vector2i = Actions.object_cells.arena_brazier
		start_point = Vector3(where.x+.5,.82,where.y+.5)/Grid.per_metre
		_scatter()
	_tick()


func _scatter() -> void:
	embers = MultiMeshInstance3D.new()
	var cloud := MultiMesh.new()
	cloud.transform_format = MultiMesh.TRANSFORM_3D
	var coal := PrismMesh.new()
	coal.size = Vector3(.031,.027,.070)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("ffad47")
	coal.material = glow
	cloud.mesh = coal
	cloud.instance_count = 13
	embers.multimesh = cloud
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(embers)


func _process(delta: float) -> void:
	elapsed += delta
	_tick()


func _tick() -> void:
	if is_instance_valid(embers):
		for i: int in 13:
			var f := clampf((elapsed+.35-.007*i)/.35,0.,1.)
			var p := start_point.lerp(source,f)
			p += Vector3(.48*cos(i*2.5),0.,.43*sin(i*3.7))*f
			p.y += (.46+.08*(i%3))*f*(1.-f)
			var k := (.61+.2*(i%4))*smoothstep(0.,.07,f)*(1.-smoothstep(.90,1.,f))
			var b := Basis(Vector3.UP,i*2.4).rotated(Vector3.RIGHT,i+f*8.).scaled(Vector3.ONE*maxf(.001,k))
			embers.multimesh.set_instance_transform(i,Transform3D(b,embers.to_local(p)))
		if elapsed>.16:
			embers.queue_free()
			embers = null
	# Дождаться фактической струи, в том числе при поджоге на первом ходу.
	var front:=float(skins[0].get_shader_parameter("front"))
	var contact:=float(skins[0].get_shader_parameter("contact"))
	var along:=clampf((front-contact)/maxf(.001,1.-contact),0.,1.)
	var reach:=float(skins[0].get_shader_parameter("oil_reach"))*along
	paint.set_shader_parameter("reach",reach if along<.999 else 10.)
	var arrived := along > 0. and (reach >= _ignition_distance or along >= 1.)
	# Отдельный отсчёт для розжига оставляет полёт углей непрерывным.
	if not arrived:
		_waited = maxf(0., elapsed)
	var t := maxf(0., elapsed - _waited)
	var night:=float(not Clock.is_daylight(WorldState.step))
	var sky:Vector4=rain.wind if rain!=null else Vector4.ZERO
	var wet:float=rain.rain if rain!=null else 0.
	var active := arrived and t > 0.
	plume.visible=active
	var path:=Vector4(source.x,source.z,t,SPEED) if active else Vector4.ZERO
	var pulse:=.51+.26*sin(t*8.6)+.15*sin(t*17.4)+.08*sin(4.1*t)
	var heat:=(1.-wet*.21)*(.87+.24*pulse)
	if Settings.calm_flashback_on(): heat=.74
	paint.set_shader_parameter("burn_line",path)
	paint.set_shader_parameter("air",Vector4(sky.x,sky.y,heat,night))
	for skin:ShaderMaterial in skins: skin.set_shader_parameter("burn_line",path)
	lamp.global_position=source.lerp(centroid,smoothstep(.01,.45,t))+Vector3.UP*.68
	lamp.light_energy=(1.08+1.92*night)*heat*smoothstep(0.,.18,t)*(1.+.3*(1.-smoothstep(.24,.68,t)))*smoothstep(.0,.43,along)


# x и y — вдоль и поперёк струи от горловины, z и w — радиус и высота.
# Длинный изгиб, короткий широкий рукав и почти погасший отвод.
const MAX_WICKS := 20
const STROKES := [
	Vector4(.028, .015, .069, .29), Vector4(.168, .060, .118, .43),
	Vector4(.302, .027, .144, .73), Vector4(.415,-.082, .098, .31),
	Vector4(.537,-.178, .136, .57), Vector4(.704,-.203, .164, .84),
	Vector4(.860,-.122, .133, .46), Vector4(.973,-.074, .084, .24),
	Vector4(1.113,-.091, .107, .45), Vector4(1.258,-.151, .063, .17),
	Vector4(1.353,-.224, .035, .09),
	Vector4(.144, .212, .094, .21), Vector4(.203, .356, .102, .48),
	Vector4(.334, .473, .147, .65), Vector4(.454, .541, .107, .35),
	Vector4(.578, .532, .061, .19),
	Vector4(.629, .138, .087, .25), Vector4(.708, .273, .119, .50),
	Vector4(.845, .386, .109, .32), Vector4(1.044, .442, .083, .19)
]


## Одни опоры у горячих прожилок на земле и у объёмных языков.
## Клетки только ограничивают разлив у стен. Состав не зависит от порядка клеток.
static func stream(points: PackedVector3Array, mouth: Vector3, axis: Vector3, side: float) -> PackedVector4Array:
	var roots := PackedVector4Array()
	if points.is_empty(): return roots
	var across := Vector3(-axis.z, 0., axis.x)
	var turn := mouth.x*7.71 + mouth.z*3.94
	for knot: Vector4 in STROKES:
		var point := mouth + axis*knot.x + across*(knot.y+.034*sin(8.*knot.x+turn+2.4*knot.y))
		var gap := INF
		var second := INF
		for cell: Vector3 in points:
			var d := Vector2(cell.x-point.x,cell.z-point.z).length()/side
			second = minf(second, maxf(gap,d))
			gap = minf(gap,d)
		# На перемычке между двумя мокрыми участками не осаждаем огонь до точек.
		var bridge := 1.-smoothstep(.72, .89, second)
		var depth := 1.-smoothstep(.45+.156*bridge, .69+.073*bridge, gap)
		if depth < .09: continue
		roots.append(Vector4(point.x, point.z, knot.z*sqrt(depth), knot.w*depth))
	# Узкая щель у препятствия может отсечь даже короткий отвод.
	if roots.is_empty():
		var near := points[0]
		for p: Vector3 in points:
			var dist := p.distance_squared_to(mouth)
			if dist < near.distance_squared_to(mouth) or (dist == near.distance_squared_to(mouth) and p < near):
				near = p
		roots.append(Vector4(near.x, near.z, .093, .265))
	return roots


static func brush(roots: PackedVector4Array, center: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in roots.size():
		var wick := roots[index]
		var root := Vector3(wick.x, .016, wick.y)
		var phase := fposmod(3.173*wick.x + 5.211*wick.y + index*.618, 1.)
		var first := index*(SEGMENTS+1)*(SIDES+1)
		for level: int in SEGMENTS+1:
			for ring: int in SIDES+1:
				st.set_uv(Vector2(float(ring)/SIDES,float(level)/SEGMENTS))
				st.set_uv2(Vector2(wick.z,wick.w))
				st.set_normal(Vector3.UP)
				st.set_color(Color(phase,wick.w,0.))
				st.add_vertex(root-center)
		for y: int in SEGMENTS:
			for x: int in SIDES:
				var i := first+y*(SIDES+1)+x
				var j := i+SIDES+1
				for v: int in [i,i+1,j,j,i+1,j+1]: st.add_index(v)
	return st.commit()
