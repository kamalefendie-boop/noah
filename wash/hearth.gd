extends Node3D
## Свет и темпера для двух очагов. Игровые якоря, посадочные места и геометрия не меняются.
const SkyCycle = preload("res://scenes/levels/sky_cycle.gd")
const DisplayOptions = preload("res://core/settings.gd")
const FLAME = preload("res://wash/flame.gdshader")
const COALS = preload("res://wash/kiln.gdshader")
# Приёмник теней лагеря рисуется с приоритетом 5.
const GROUND := 6
const TONGUES := 9
var surfaces: Array[ShaderMaterial] = []
var fire: ShaderMaterial
var smoke: InkFx
var lamp: OmniLight3D
var lamp_anchor := Vector3.ZERO
var ground_glow: ShaderMaterial
var prop: Node3D
var cfg: Dictionary
var last_dark := false
var phase := 0.
var small := false

func setup(owner_prop: Node3D, key: String, size: float, settings: Dictionary, dark: bool) -> void:
	prop = owner_prop
	global_position = prop.global_position
	cfg = settings
	small = key=="small_fire"
	var start := int(key.sha256_buffer()[0])
	phase = float(start)*.29
	var radius := .51 if small else .94
	for node: Node in prop.get_children():
		if not node is MeshInstance3D or node.material_overlay != null: continue
		var part := node as MeshInstance3D
		var kind := -1
		if part.mesh is QuadMesh: kind=0
		elif part.name.begins_with("bark"): kind=1
		elif part.name.begins_with("rubble"): kind=2
		if kind<0: continue
		var paint := part.material_override as ShaderMaterial
		if paint==null or paint.get_shader_parameter("paint")==null: continue
		var mat := ShaderMaterial.new()
		mat.shader = COALS
		mat.render_priority = GROUND
		mat.set_shader_parameter("paint",paint.get_shader_parameter("paint"))
		mat.set_shader_parameter("center_px",paint.get_shader_parameter("center_px"))
		mat.set_shader_parameter("origin",global_position)
		mat.set_shader_parameter("surface_id",kind)
		mat.set_shader_parameter("radius",radius)
		part.material_overlay = mat
		surfaces.append(mat)
	_build_fire()
	smoke = InkFx.fly(self,"smoke_loop",global_position+Vector3.UP*size*.34,Vector3.ZERO,key)
	var part := smoke.get_child(0) as MeshInstance3D
	var patch := part.mesh as QuadMesh
	patch.subdivide_width = 8
	patch.subdivide_depth = 14
	smoke.rotation.y = .67
	var sheet: Texture2D = smoke._mat.get_shader_parameter("atlas")
	smoke._mat.shader = FLAME
	smoke._mat.set_shader_parameter("atlas",sheet)
	smoke._mat.set_shader_parameter("frames",float(smoke._frames))
	smoke._mat.set_shader_parameter("size",size*1.96)
	smoke._mat.set_shader_parameter("seed",phase)
	smoke._mat.render_priority = TONGUES-1
	smoke._mat.set_shader_parameter("smoke",true)
	smoke._mat.set_shader_parameter("fire_ink",preload("res://assets/fx/fx_fire_loop_a.png"))
	smoke._mat.set_shader_parameter("mirror",small)
	smoke.set_process(false)
	last_dark = not dark
	update_heat(0.,dark)

# Сечения языков огня размещены между поленьями из paint_probe/hearth.gd.
# В каждом векторе X, Z центра, радиус и высота. Для ближнего ряда оставляем просветы.
const BIG := [
	Vector4(-.354,-.153,.111,.373), Vector4(-.076,-.217,.143,.86),
	Vector4(-.393,.026,.123,.425), Vector4(.167,-.262,.126,.52),
	Vector4(-.222,.083,.119,.74), Vector4(.34,-.096,.091,.33),
	Vector4(.04,-.032,.168,1.08), Vector4(.244,.03,.115,.68),
	Vector4(-.247,.23,.076,.279), Vector4(.068,.252,.093,.407),
	Vector4(.241,.178,.071,.278)
]
const LITTLE := [
	Vector4(-.13,-.126,.082,.39), Vector4(.043,-.092,.101,.62),
	Vector4(-.164,.036,.089,.29), Vector4(.166,-.044,.092,.335),
	Vector4(-.036,.084,.091,.47), Vector4(.094,.111,.067,.23)
]
const AROUND := 14
const LEVELS := 16

func _build_fire() -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sources := LITTLE if small else BIG
	for j: int in sources.size():
		var jet: Vector4 = sources[j]
		var first := j*(LEVELS+1)*(AROUND+1)
		for y: int in LEVELS+1:
			for i: int in AROUND+1:
				mesh.set_uv(Vector2(float(i)/AROUND,float(y)/LEVELS))
				mesh.set_uv2(Vector2(jet.z,jet.w))
				mesh.set_normal(Vector3.UP)
				mesh.set_color(Color(float(j+1)/16.,0.,0.))
				mesh.add_vertex(Vector3(jet.x,.047 if small else .062,jet.y))
		for y: int in LEVELS:
			for i: int in AROUND:
				var a := first+y*(AROUND+1)+i
				var b := a+AROUND+1
				for idx: int in [a,a+1,b,b,a+1,b+1]:
					mesh.add_index(idx)
	var piece := MeshInstance3D.new()
	piece.mesh = mesh.commit()
	piece.custom_aabb = AABB(Vector3(-.94,-.06,-.88),Vector3(1.85,1.52,1.74))
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire = ShaderMaterial.new()
	fire.shader = FLAME
	fire.render_priority = TONGUES
	fire.set_shader_parameter("fire_ink",preload("res://assets/fx/fx_fire_loop_a.png"))
	piece.material_override = fire
	add_child(piece)

# Один ритм для высоты языков, жара углей, пятна света на земле и источника.
static func fire_beat(t: float, surge: float) -> float:
	return .84 + .30 * surge + .032 * sin(2.34 * t) + .015 * sin(3.84 * t)


## Более мягкая ближняя зона. Не сжигаем штрихи на ткани рядом с огнём.
static func light_power(little: bool, dusk: float, beat: float, heat: float) -> float:
	return lerpf(1.68 if little else 2.2, 2.74 if little else 4.12, dusk) * beat * heat


func update_heat(age: float,dark: bool,burn: float = 1.) -> void:
	if not is_instance_valid(prop): return
	var dusk := SkyCycle.dusk(WorldState.step)
	if dark!=last_dark:
		smoke._mat.set_shader_parameter("tint",Color(cfg.ash_night if dark else cfg.ash_day))
		last_dark=dark
	# Пар остаётся над углями. Свет, звук и тени гаснут вместе с пламенем.
	var glow := .012+.988*burn*burn
	prop.set_meta(&"fire_crackle",burn)
	fire.set_shader_parameter("burn",burn)
	smoke._mat.set_shader_parameter("burn",burn)
	var t := age*4.4+phase
	var surge := .5+.26*sin(t*.71)+.16*sin(t*1.39+.65)+.08*sin(t*2.85)
	var beat := fire_beat(t, surge)
	if ground_glow != null:
		ground_glow.set_shader_parameter("strength", lerpf(.20,.41,dusk) * beat * glow)
	for mat: ShaderMaterial in surfaces:
		mat.set_shader_parameter("pulse",t*.38)
		mat.set_shader_parameter("heat",beat*lerpf(.76,1.31,dusk)*lerpf(.22,1.,burn))
	var flow := Vector4(t,age,surge,lerpf(1.,1.46,dusk))
	fire.set_shader_parameter("flow",flow)
	smoke._mat.set_shader_parameter("flow",flow)
	smoke._mat.set_shader_parameter("frame",fposmod(age*(6.5 if small else 7.5)+phase,float(smoke._frames)))
	# Свет добавляется в camp_backdrop после создания очага.
	if not is_instance_valid(lamp):
		for child: Node in prop.get_children():
			if child is OmniLight3D:
				lamp=child
				lamp_anchor = lamp.position
				break
	if is_instance_valid(lamp):
		# Источник ходит за вершиной пламени. Ночь и реальная геометрия
		# задают тени, исходное положение лампы не дрейфует.
		var tip := Vector3(.079*sin(t*.9)+.048*sin(1.71*t),.12*(surge-.5),.073*cos(t*.76))
		lamp.position = lamp_anchor + tip*burn*(.61 if small else 1.)
		lamp.light_color = Color("ffac60").lerp(Color("ffb66c"),dusk)
		lamp.omni_attenuation = lerpf(2.,1.31,dusk)
		lamp.light_energy = light_power(small, dusk, beat, glow)
		var occlusion := .83 * burn * smoothstep(.08,.84,dusk) if DisplayOptions.shadows == "high" else 0.
		if lamp.shadow_enabled != (occlusion > .001):
			lamp.shadow_enabled = occlusion > .001
		lamp.shadow_opacity = occlusion
