extends RefCounted
## Только вид. Один фронт для леса, лагеря и экипировки. Время — секунды
## игрового мира при 1×. Повтор и загрузка не требуют отдельного сохранения.
const Storm := preload("res://weather/storm.gd")
const Carried := preload("res://weather/carried.gd")
var lamps: Carried
var awning: Node3D
var threads: MeshInstance3D
var stream := ShaderMaterial.new()
var local_weather := Vector4.ZERO
const Drops := preload("res://weather/rain.gdshader")
const SPAN := 336.
const SIDE := 60
var preview := -1.0
var inks: Array[ShaderMaterial] = []
var shower: MultiMeshInstance3D
var rain := ShaderMaterial.new()
var layer: ShaderMaterial
var last_flow := Vector4.ZERO
const Basins := preload("res://weather/basins.gd")
var basins: Basins


## Набегание облаков, дождь, мокрая поверхность, низкий туман.
static func sky(seconds: float) -> Vector4:
	var n := floori(seconds / SPAN)
	var u := fposmod(seconds, SPAN)
	# Сдвиг погоды внутри интервала. На границах всегда ясно.
	u += sin(.92 + n*3.87)*26.*sin(PI*u/SPAN)
	var peak := .56 + .44 * (.5 + .5 * sin(3.2 + n * 2.17))
	var cover := smoothstep(82.,143.,u) * (1. - smoothstep(217.,294.,u))
	var fall := smoothstep(124.,158.,u) * (1. - smoothstep(197.,231.,u))
	var surge := .88 + .12 * sin(.39 * seconds + .75 * sin(.85 * seconds))
	var wet := smoothstep(125.,171.,u) * (1. - smoothstep(234.,327.,u))
	var haze := smoothstep(102.,181.,u) * (1. - smoothstep(231.,297.,u))
	return Vector4(cover, fall * surge, wet, haze) * peak


static func breeze(t: float, cloud: float) -> Vector2:
	var angle := -.50 + .47 * sin(.052*t) + .125 * sin(.91*t)
	var push := .57 + .24 * sin(1.8*t) + .14 * sin(3.57*t + .9) + .05 * sin(6.7*t)
	return Vector2.from_angle(angle) * (.075 + .15*push + cloud*(.21 + .76*push))


func bind(owner: Node3D, forest: Node3D, paint: ShaderMaterial) -> void:
	layer = paint
	var stage := forest.get_parent()
	for brush: ShaderMaterial in forest.get("inks"):
		inks.append(brush)
	var meadow := stage.get_node_or_null("Grass")
	if meadow != null:
		inks.append(meadow.get("material"))
	var wash: Variant = stage.get_parent().get("wash")
	basins = Basins.new()
	basins.setup(Grid.astar.region.size,paint)
	basins.roofs = Storm.roofs(stage.get("objects"),Grid.astar.region.size)
	paint.set_shader_parameter("covers",ImageTexture.create_from_image(basins.roofs))
	awning = stage.get("objects").get("kitchen")
	if awning != null:
		threads = runoff(awning.get("extent"),awning.get("peak"))
		awning.add_child(threads)
	lamps = Carried.new()
	lamps.setup(owner,stage.get_parent())
	if wash != null:
		wash.basins = basins
		wash.echo.bind(paint,meadow,Grid.astar.region.size)
		for fire: Variant in wash.hearths:
			if fire.fire != null:
				inks.append(fire.fire)
			if is_instance_valid(fire.smoke):
				inks.append(fire.smoke._mat)
	shower = MultiMeshInstance3D.new()
	shower.name = "Rain"
	shower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shower.ignore_occlusion_culling = true
	shower.visible = false
	owner.add_child(shower)


## Струйки с низкой стороны дощатого навеса одним проходом.
func runoff(extent: Vector2, peak: float) -> MeshInstance3D:
	var strips := SurfaceTool.new()
	strips.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 21:
		var offset_ratio := fposmod(.81+float(i)*.618034,1.)
		var z := lerpf(-extent.y,extent.y,(float(i)+offset_ratio)/21.)
		for j: int in 4:
			for k: int in [0,1,2,2,1,3]:
				var depth := (float(j)+floorf(k/2.))*.25
				strips.set_uv(Vector2(float(k%2),depth))
				strips.set_color(Color(offset_ratio,0.,0.))
				strips.add_vertex(Vector3(extent.x+.13+.11*depth,(peak-.16)*(1.-depth)+.036,z))
	var piece := MeshInstance3D.new()
	piece.name = "Runoff"
	piece.mesh = strips.commit()
	piece.visible = false
	piece.extra_cull_margin = .4
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stream.shader = preload("res://weather/runoff.gdshader")
	stream.render_priority = 10
	piece.material_override = stream
	return piece


func _build() -> void:
	# Один пакет штрихов. Место падения и фазу задаёт клетка мира в шейдере.
	var rows := MultiMesh.new()
	rows.transform_format = MultiMesh.TRANSFORM_3D
	rows.mesh = QuadMesh.new()
	rows.instance_count = SIDE * SIDE
	rows.custom_aabb = AABB(Vector3(-256., -2., -256.), Vector3(512., 12., 512.))
	shower.multimesh = rows
	rain.shader = Drops
	rain.render_priority = 10
	rain.set_shader_parameter("side", SIDE)
	for key: String in ["land_size", "crowns", "covers"]:
		rain.set_shader_parameter(key, layer.get_shader_parameter(key))
	shower.material_override = rain


func update(t: float, night: float, outdoors: float) -> void:
	if layer == null:
		return
	var conditions := sky(t)
	if preview >= 0.:
		var a := clampf(preview, 0., 1.)
		conditions = Vector4(smoothstep(0.,.68,a), smoothstep(.18,.90,a), smoothstep(.33,1.,a), a)
	local_weather = Storm.pulse(t,conditions,Clock.speed,Settings.calm_flashback_on())
	layer.set_shader_parameter("storm",local_weather)
	# В лагере укрытие задаётся высотой кровли в каждой точке.
	# Если у сцены нет карты крыш, остаётся общий режим помещения.
	var outside := 1. if basins != null and basins.roofs != null else outdoors
	if basins != null:
		basins.soaked = conditions.z
		basins.wet = conditions.z * outside
		basins.night = night
		basins.rain = conditions.y
	var wind := breeze(t,conditions.x)
	# Ветер меняется вместе у крон, плащей, огня и штрихов ливня.
	wind = wind.rotated(-.31*local_weather.y)*(1.+.62*local_weather.y)
	var flow := Vector4(wind.x, wind.y, conditions.z, t)
	if lamps != null:
		lamps.update(t,night,flow,layer)
	for brush: ShaderMaterial in inks:
		brush.set_shader_parameter("squall",flow)
	layer.set_shader_parameter("weather",conditions)
	layer.set_shader_parameter("squall",flow)
	var dripping := conditions.z*smoothstep(.18,.64,conditions.z)
	if is_instance_valid(threads):
		var cut := maxf(awning.get("inside_cut"),awning.get("screen_cut"))
		var water := dripping*outside*(1.-cut)
		threads.visible = water > .06
		if threads.visible:
			stream.set_shader_parameter("flow",flow)
			stream.set_shader_parameter("water",Vector2(water,night))
	shower.visible = maxf(conditions.y,dripping) * outside > .005
	if shower.visible:
		if shower.multimesh == null:
			_build()
		rain.set_shader_parameter("squall", flow)
		rain.set_shader_parameter("strength", conditions.y * outside)
		rain.set_shader_parameter("cutaway", 1. - outdoors)
		rain.set_shader_parameter("night", night)
		rain.set_shader_parameter("drip",dripping*outside)
		rain.set_shader_parameter("storm",local_weather)
		if lamps != null:
			rain.set_shader_parameter("lantern",lamps.points[0])
		rain.set_shader_parameter("hearth", layer.get_shader_parameter("hearth_a"))
	last_flow = flow * Vector4(outdoors,outdoors,1.,1.)
	if basins != null:
		basins.wind = flow * Vector4(outside,outside,1.,1.)
