extends RefCounted
## Одна карта углублений для краски на земле и контактов подошв.
## Рисунок неподвижен в координатах мира. По мере высыхания кромка
## отступает к самым глубоким местам.
const SCALE := 6
var roofs: Image
var bed: Image
var relief: ImageTexture
var size: Vector2
var wet := 0.
var rain := 0.
var soaked := 0.
var night := 0.


# Влажность поленьев нарастает медленнее дождя и спадает после него.
# Порог зависит от размера костра. Короткая морось оставляет огонь.
static func flame(water: float, drizzle: float, small: bool) -> float:
	var quench := smoothstep(.24,.67,water) if small else smoothstep(.29,.78,water)
	return (1.-quench)*(1.-.24*drizzle)


func setup(extent: Vector2i, paint: ShaderMaterial) -> void:
	size = Vector2(extent)
	var noise := FastNoiseLite.new()
	noise.seed = 492
	noise.frequency = .056
	noise.fractal_octaves = 4
	noise.fractal_gain = .48
	bed = noise.get_image(extent.x*SCALE,extent.y*SCALE)
	bed.convert(Image.FORMAT_R8)
	# Исключаем непроходимые клетки. Плавная кромка скрывает границы сетки.
	var mask := Image.create_empty(extent.x,extent.y,false,Image.FORMAT_R8)
	for y: int in extent.y:
		for x: int in extent.x:
			if not Grid.is_walkable(Vector2i(x,y)):
				mask.set_pixel(x,y,Color.WHITE)
	mask.resize(bed.get_width(),bed.get_height(),Image.INTERPOLATE_CUBIC)
	var values := bed.get_data()
	var blocks := mask.get_data()
	for i: int in values.size():
		if blocks[i] > 0:
			values[i] = maxi(0,values[i]-blocks[i])
	bed.set_data(bed.get_width(),bed.get_height(),false,Image.FORMAT_R8,values)
	relief = ImageTexture.create_from_image(bed)
	paint.set_shader_parameter("basin",relief)


func level(at: Vector3) -> float:
	if wet <= .001 or bed == null:
		return 0.
	var p := Vector2(at.x,at.z)*SCALE-Vector2(.5,.5)
	if p.x < 0. or p.y < 0. or p.x >= bed.get_width()-1 or p.y >= bed.get_height()-1:
		return 0.
	var x := floori(p.x)
	var y := floori(p.y)
	var a := lerpf(bed.get_pixel(x,y).r,bed.get_pixel(x+1,y).r,p.x-x)
	var b := lerpf(bed.get_pixel(x,y+1).r,bed.get_pixel(x+1,y+1).r,p.x-x)
	var local := wet
	if roofs != null:
		var roof := roofs.get_pixel(roundi(p.x),roundi(p.y))
		if roof.r > .01:
			return 0.
		local = minf(1.,local*(1.+.48*smoothstep(.01,.065,roof.g)))
	return smoothstep(-.015,.095,lerpf(a,b,p.y-y)-(.94-.39*local))*smoothstep(.12,.51,local)


static func dirt(old: float, damp: float, depth: float, speed: float) -> float:
	var soil := smoothstep(.12,.78,damp)
	return minf(1.,old+soil*(.062+.21*depth)*clampf(speed/2.45,.42,1.55))


func contact(parent: Node3D, model: Node3D, step: Dictionary, key: String, quiet: bool) -> float:
	var at: Vector3 = step.at
	var depth := level(at)
	if model != null and model.has_meta(&"field_material") and not step.pivot:
		var mud: Vector3 = model.get_meta(&"boot_mud",Vector3.ZERO)
		var side: int = step.side
		mud[side] = dirt(mud[side],wet,depth,step.speed)
		model.set_meta(&"boot_mud",mud)
	if depth > .075 and not step.pivot and InkFx.can_show():
		var force := (.32+.68*depth)*(.59 if quiet else 1.)*clampf(step.speed/2.45,.68,1.28)
		var fx := InkFx.fly(parent,"water_splash",at+Vector3.UP*.11,step.dir,key)
		if fx != null:
			var tint := Color("b2c1bc").lerp(Color("6f8799"),night)
			tint.a = .37+.45*force
			fx.dress(.38+.4*force,tint)
			fx._fps = 19.
			fx.lift(9)
			var surface := fx.get_node("StepRing") as MeshInstance3D
			surface.position.y = -.087
			surface.scale = Vector3.ONE*(.49+.35*force)
			fx._ring.shader = preload("res://weather/ring.gdshader")
			fx._ring.render_priority = 8
			fx._ring.set_shader_parameter("basin",relief)
			fx._ring.set_shader_parameter("land_size",size)
			fx._ring.set_shader_parameter("margin",.94-.39*wet)
			fx._ring.set_shader_parameter("force",force)
			fx._ring.set_shader_parameter("night",night)
	return depth


func coat(model: Node3D, delta: float) -> void:
	if model == null or not model.has_meta(&"boot_mud") or not model.has_meta(&"field_material"):
		return
	var mud: Vector3 = model.get_meta(&"boot_mud")
	var mat := model.get_meta(&"field_material") as ShaderMaterial
	if mat == null:
		return
	# Налипшая грязь остаётся на сухом участке, осыпается медленно.
	if delta > 0.:
		mud.x = maxf(0.,mud.x-delta*.004)
		mud.y = maxf(0.,mud.y-delta*.004)
	mat.set_shader_parameter("boot_mud",Vector3(mud.x,mud.y,wet))
	if mud.x + mud.y <= 0.:
		model.remove_meta(&"boot_mud")
	else:
		model.set_meta(&"boot_mud",mud)
