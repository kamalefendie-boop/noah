extends Node3D
## Жар в плёнке и языки над ней получают одну точку поджога из боя.
## Положение на берегу задаётся в метрах от горловины, а не шагом сетки.
const Paint := preload("res://wash/licks.gdshader")
const DELAY := .45
const SPEED := 4.06
const SEGMENTS := 13
const SIDES := 10
var skins: Array[ShaderMaterial] = []
var lamp: OmniLight3D
var elapsed := 0.
var source: Vector3
var centroid := Vector3.ZERO
var embers: MultiMeshInstance3D
var start_point: Vector3
var rain:Variant
var paint:=ShaderMaterial.new()
var plume:MeshInstance3D


func light(sheet: MeshInstance3D, film: MeshInstance3D, mouth: Vector3, axis: Vector3, event: Dictionary, live: bool) -> void:
	source = CombatGrid.center(Vector2i(event.x,event.y))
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
	plume.mesh=brush(points,centroid,CombatGrid.size())
	plume.extra_cull_margin=1.55
	plume.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.material_override=paint
	add_child(plume)
	plume.add_to_group(&"burning_film")
	plume.global_position=centroid
	lamp=OmniLight3D.new()
	lamp.light_color=Color("ff943d")
	lamp.omni_range=clampf(1.8+sqrt(float(points.size()))*.54,2.1,4.1)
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
	var t:=maxf(0.,elapsed)
	var night:=float(not Clock.is_daylight(WorldState.step))
	var sky:Vector4=rain.wind if rain!=null else Vector4.ZERO
	var wet:float=rain.rain if rain!=null else 0.
	var active:=elapsed>0. and along>0.
	plume.visible=active
	var path:=Vector4(source.x,source.z,t,SPEED) if active else Vector4.ZERO
	var pulse:=.51+.26*sin(t*8.6)+.15*sin(t*17.4)+.08*sin(4.1*t)
	var heat:=(1.-wet*.21)*(.87+.24*pulse)
	if Settings.calm_flashback_on(): heat=.74
	paint.set_shader_parameter("burn_line",path)
	paint.set_shader_parameter("air",Vector4(sky.x,sky.y,heat,night))
	for skin:ShaderMaterial in skins: skin.set_shader_parameter("burn_line",path)
	lamp.global_position=source.lerp(centroid,smoothstep(.01,.45,t))+Vector3.UP*.48
	lamp.light_energy=(.95+1.38*night)*heat*smoothstep(0.,.18,t)*(1.+.3*(1.-smoothstep(.24,.68,t)))*smoothstep(.0,.43,along)



## Спиральные пробы и отбраковка близких ростков разрывают оси сетки.
## Общая форма остаётся на земле. Разные по высоте ленты вырастают из её толщи.
static func brush(points:PackedVector3Array, center:Vector3, side:float) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roots:=PackedVector3Array()
	var count:=clampi(roundi(side*side*20.),5,16)
	for point:Vector3 in points:
		var drift:=point.direction_to(center)
		var spiral:=fposmod(point.x*61.23+point.z*7.17,TAU)
		for n:int in count:
			var a:=spiral+2.39996*n
			var distance:=side*(.097+.39*sqrt(float(n)/count))
			var root:=point+Vector3(cos(a),0.,sin(a))*distance+drift*.115
			var skip:=false
			for other:Vector3 in roots:
				if root.distance_squared_to(other)<.015:
					skip=true
					break
			if skip: continue
			var index:=roots.size()
			roots.append(root)
			var size:=.5+.5*sin(43.52*root.x+69.17*root.z)
			var width:=.112+.068*size
			var height:=.217+.422*size*size+.058*sin(12.4*a)
			var phase:=fposmod(a*37.14,TAU)/TAU
			var first:=index*(SEGMENTS+1)*(SIDES+1)
			for level:int in SEGMENTS+1:
				for ring:int in SIDES+1:
					st.set_uv(Vector2(float(ring)/SIDES,float(level)/SEGMENTS))
					st.set_uv2(Vector2(width,height))
					st.set_normal(Vector3.UP)
					st.set_color(Color(phase,size,0.))
					st.add_vertex(root-center+Vector3.UP*.017)
			for y:int in SEGMENTS:
				for x:int in SIDES:
					var i:=first+y*(SIDES+1)+x
					var j:=i+SIDES+1
					for v:int in [i,i+1,j,j,i+1,j+1]: st.add_index(v)
	return st.commit()
