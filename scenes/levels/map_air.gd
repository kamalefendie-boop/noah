extends MeshInstance3D
## Лист над трёхмерной картой. Читаем глубину непрозрачных тел, оставляем
## интерфейс, подсветку целей и анимацию огня в их собственных проходах.
const Cycle = preload("res://scenes/levels/sky_cycle.gd")
const Ink = preload("res://shaders/map_air.gdshader")
const FOREST = preload("res://scenes/levels/forest/forest.gd")
const RES := 3
const HOURS := [0., 4.5, 6., 7., 9., 11., 13., 16., 18., 19., 20., 21., 24.]
const MIST := [.105, .13, .27, .23, .125, .045, .025, .04, .062, .08, .10, .115, .105]
const SUN := [0.,0.,.20,.85,1.,.79,.44,.73,.92,.62,.06,0.,0.]
var grove := preload("res://weather/woodlife.gd").new()
var weather := preload("res://weather/front.gd").new()
var paint := ShaderMaterial.new()
var indoors: OmniLight3D
var fires: Array[OmniLight3D] = []
var last_step := -1
var exposure := 1.
static var _fibres: ImageTexture


static func weight(curve: Array, hour: float) -> float:
	for i: int in range(1,HOURS.size()):
		if hour <= float(HOURS[i]):
			return lerpf(curve[i-1],curve[i],smoothstep(HOURS[i-1],HOURS[i],hour))
	return float(curve.back())


## Поле охвата крон строится из размещённых деревьев, один раз при входе.
## Не подменяет свет, тени и расчёт обзора мира.
static func canopy(cells: Dictionary, extent: Vector2i) -> Image:
	var mask := Image.create_empty(extent.x*RES,extent.y*RES,false,Image.FORMAT_R8)
	for bin: Array in cells.values():
		for tree: FOREST.Branch in bin:
			var p := Vector2(tree.foot.x,tree.foot.z)*RES
			var r := (tree.radius+1.6)*RES
			var n := ceili(r)
			for y: int in range(maxi(0,int(p.y)-n),mini(mask.get_height(),int(p.y)+n+1)):
				for x: int in range(maxi(0,int(p.x)-n),mini(mask.get_width(),int(p.x)+n+1)):
					var d := Vector2(x+.5,y+.5).distance_squared_to(p)/(r*r)
					if d < 1.:
						var a := 1.-smoothstep(.055,1.,d)
						if a > mask.get_pixel(x,y).r:
							mask.set_pixel(x,y,Color(a,0.,0.))
	return mask


static func fibres() -> ImageTexture:
	if _fibres == null:
		var noise := FastNoiseLite.new()
		noise.seed = 83
		noise.frequency = .038
		noise.fractal_octaves = 4
		var image := noise.get_seamless_image(256,256)
		image.generate_mipmaps()
		_fibres = ImageTexture.create_from_image(image)
	return _fibres


func prepare(forest: FOREST, shelter: OmniLight3D, props: Dictionary) -> void:
	name = "MapAir"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ignore_occlusion_culling = true
	extra_cull_margin = 300.
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2.,2.)
	mesh = sheet
	paint.shader = Ink
	paint.render_priority = 7
	paint.set_shader_parameter("paper",fibres())
	var extent := Grid.astar.region.size
	paint.set_shader_parameter("land_size",Vector2(extent))
	paint.set_shader_parameter("crowns",ImageTexture.create_from_image(canopy(forest.cells,extent)))
	material_override = paint
	indoors = shelter
	weather.bind(self, forest, paint)
	grove.setup(self,paint)
	var logs := PackedVector2Array()
	for angle: float in preload("res://scenes/levels/paint_probe/hearth.gd").BENCH_ANGLES:
		logs.append(Vector2.from_angle(angle))
	paint.set_shader_parameter("timbers",logs)
	bind_hearths(props)


## Центры опор не гуляют вслед за пламенем. У каждого костра свой слот,
## даже если в проверочной сцене нет одного из них.
func bind_hearths(props: Dictionary) -> void:
	fires.clear()
	for id: String in ["big_fire", "small_fire"]:
		var light: OmniLight3D
		var anchor := Vector2.ZERO
		if props.has(id):
			var fire: Node3D = props[id]
			anchor = Vector2(fire.global_position.x, fire.global_position.z)
			for part: Node in fire.get_children():
				if part is OmniLight3D:
					light = part
					break
		fires.append(light)
		paint.set_shader_parameter("pit" if id == "big_fire" else "spit_pit", anchor)


func _process(delta: float) -> void:
	var step := WorldState.step
	if step != last_step:
		last_step = step
		var hour := Cycle.hour_at(step)
		var beam := Cycle.direction(hour)
		paint.set_shader_parameter("sun",beam)
		paint.set_shader_parameter("climate",Vector4(weight(MIST,hour),weight(SUN,hour),Cycle.dusk(step),smoothstep(14.,19.,hour)))
	exposure = move_toward(exposure,0. if indoors.visible else 1.,delta*3.5)
	var t := (float(step)+Clock.fraction)/Clock.STEPS_PER_SECOND
	paint.set_shader_parameter("air",Vector2(t,exposure))
	for i: int in fires.size():
		var lamp := fires[i]
		var heat := Vector4.ZERO
		if is_instance_valid(lamp) and lamp.is_visible_in_tree():
			var p := lamp.global_position
			heat = Vector4(p.x, p.y, p.z, lamp.light_energy)
		paint.set_shader_parameter("hearth_a" if i == 0 else "hearth_b", heat)
	weather.update(t, Cycle.dusk(step), exposure)
	if weather.layer != null:
		get_viewport().set_meta(&"outdoor_air", weather.last_flow)
		grove.show_sky(paint,t,weather.last_flow,Cycle.dusk(step),exposure)


func _exit_tree() -> void:
	if weather.layer != null and get_viewport() != null:
		get_viewport().remove_meta(&"outdoor_air")
