extends RefCounted
## Только вид. Один фронт для леса, лагеря и экипировки. Время — секунды
## игрового мира при 1×. Повтор и загрузка не требуют отдельного сохранения.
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
	if wash != null:
		wash.basins = basins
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
	for key: String in ["land_size", "crowns"]:
		rain.set_shader_parameter(key, layer.get_shader_parameter(key))
	shower.material_override = rain


func update(t: float, night: float, outdoors: float) -> void:
	if layer == null:
		return
	var conditions := sky(t)
	if preview >= 0.:
		var a := clampf(preview, 0., 1.)
		conditions = Vector4(smoothstep(0.,.68,a), smoothstep(.18,.90,a), smoothstep(.33,1.,a), a)
	if basins != null:
		basins.soaked = conditions.z
		basins.wet = conditions.z * outdoors
		basins.night = night
		basins.rain = conditions.y
	var wind := breeze(t,conditions.x)
	var flow := Vector4(wind.x, wind.y, conditions.z, t)
	for brush: ShaderMaterial in inks:
		brush.set_shader_parameter("squall",flow)
	layer.set_shader_parameter("weather",conditions)
	layer.set_shader_parameter("squall",flow)
	shower.visible = conditions.y * outdoors > .005
	if shower.visible:
		if shower.multimesh == null:
			_build()
		rain.set_shader_parameter("squall", flow)
		rain.set_shader_parameter("strength", conditions.y * outdoors)
		rain.set_shader_parameter("night", night)
		rain.set_shader_parameter("hearth", layer.get_shader_parameter("hearth_a"))
	last_flow = flow * Vector4(outdoors,outdoors,1.,1.)
