extends Node3D
## Локальные оси: X вдоль жерди, вход у одного из торцов, высота по Y.
const LOW: float = .55
const DURATION: float = .30
const PANELS: int = 36
const Items = preload("res://scenes/levels/tent/items.gd")

const INTERIOR_LAYER: int = 2

# По умолчанию сохраняется проба одиночной палатки.
var half_length: float = 2.25
var half_width: float = 1.7
var peak: float = 2.5
var slope: float = 2.587
var door: float = 1.
var light_layer: int = INTERIOR_LAYER
var tent_id: String = ""
var places: int = 5
var tint: Vector3 = Vector3.ONE
var clean: bool = false
var post: ShaderMaterial
var post_cut: float = 0.
var opaque: StandardMaterial3D = StandardMaterial3D.new()
var cut: float = 0.0
var fades: Array[ShaderMaterial] = []
var interior: Items
var wood: ShaderMaterial
var batches: Dictionary[Material,SurfaceTool] = {}
var rope: StandardMaterial3D = StandardMaterial3D.new()


func configure(size: Vector3, entrance: float, layer: int, key: String, beds: int,
		color: Vector3, washed: bool) -> void:
	half_length = size.x*.5
	half_width = size.z*.5
	peak = size.y
	slope = Vector2(half_width,peak-LOW).length()
	door = entrance
	light_layer = layer
	tent_id = key
	places = beds
	tint = color
	clean = washed
	var lamp: OmniLight3D = $CanvasLight
	lamp.position.y = peak-.21
	lamp.light_cull_mask = layer
	lamp.omni_range = size.x+1.


static func camera_side(normal: Vector3, axes: Basis, view: Vector3) -> bool:
	return (axes * normal).dot(view) > .0001


func contains(point: Vector3) -> bool:
	var p: Vector3 = to_local(point)
	return absf(p.x) <= half_length and absf(p.z) <= half_width


func follow_actor(point: Vector3, delta: float) -> void:
	var local: Vector3 = to_local(point)
	var in_door: bool = absf(local.x-door*half_length) < .55 and absf(local.z) < .80
	var next: float = move_toward(post_cut, float(in_door), delta / DURATION)
	if next != post_cut:
		post_cut = next
		post.set_shader_parameter("cut",post_cut)
	advance(contains(point),delta)


func advance(inside: bool, delta: float) -> void:
	var next: float = move_toward(cut, float(inside), delta / DURATION)
	if next == cut:
		return
	cut = next
	for mat: ShaderMaterial in fades:
		mat.set_shader_parameter("cut", cut)


func build(view: Vector3) -> void:
	opaque.cull_mode = BaseMaterial3D.CULL_DISABLED
	wood = _material(false, true)
	post = _material(false,true)
	post.set_shader_parameter("rim",-.01)
	post.set_shader_parameter("cut_top",peak-.1)
	var binding: ShaderMaterial = _material(true,true)
	rope.albedo_color = Color("59402a")
	rope.roughness = 1
	for signum: float in [-1.,1.]:
		var near_side: bool = camera_side(Vector3.BACK*signum, global_basis, view)
		var near_end: bool = camera_side(Vector3.RIGHT*signum, global_basis, view)
		_side(signum, near_side)
		_end(signum, near_end)
		_rod(Vector3(signum*half_length,0,0), Vector3(signum*half_length,peak+.1,0), .059, post if signum==door else wood)
		for y: float in [peak-.09,peak-.06,peak-.03]:
			_rod(Vector3(signum*half_length,y,0),Vector3(signum*half_length,y+.023,0),.071,rope)
		for offset: float in [-.11,-.085,-.06,.06,.085,.11]:
			var end: Vector3 = Vector3(signum*half_length+offset,peak,0)
			_rod(end,end+Vector3.RIGHT*.021,.069,binding)
		for x: float in [-half_length,-half_length/3.,half_length/3.,half_length]:
			var foot: Vector3 = Vector3(x*1.10,0,signum*(half_width+.65))
			_stake(foot)
			_rod(foot+Vector3.UP*.15,Vector3(x,LOW,signum*half_width),.012,rope)
			var tie: Vector3 = Vector3(x,LOW,signum*half_width)
			_rod(tie-Vector3.UP*.036,tie+Vector3.UP*.042,.027,wood)
		for z: float in [-half_width,half_width]:
			_stake(Vector3(signum*(half_length+.08),0,z))
	_rod(Vector3(-half_length-.19,peak,0), Vector3(half_length+.19,peak,0), .058, binding)
	# На весь набор колышков, жердей и верёвок достаточно одного меша на материал.
	for mat: Material in batches:
		_mesh(batches[mat].commit(),mat)
	batches.clear()
	interior = Items.new()
	add_child(interior)
	interior.furnish(tent_id,places,Vector2(half_length,half_width),door)
	for part: MeshInstance3D in interior.find_children("*","MeshInstance3D",true,false):
		part.layers = light_layer


func _material(fade: bool, timber: bool = false, patch: bool = false) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://shaders/tent/canvas.gdshader")
	mat.set_shader_parameter("canvas", preload("res://assets/tent/wood.png") if timber else preload("res://assets/tent/canvas.png"))
	mat.set_shader_parameter("timber", timber)
	mat.set_shader_parameter("repairs", patch)
	mat.set_shader_parameter("length_m",half_length*2.)
	mat.set_shader_parameter("tint",tint)
	mat.set_shader_parameter("clean",clean)
	for i: int in range(1,4):
		mat.set_shader_parameter("patch%d" % i,load("res://assets/tent/patch%d.png" % i))
	if fade:
		fades.append(mat)
	return mat


func _repairs(mat: ShaderMaterial, side: float) -> void:
	# У каждой заплаты своя треть ската. Ноль в масштабе выключает её.
	var key: String = tent_id + ("/left" if side<0. else "/right")
	var count: int = 0 if clean else 1 + key.hash()%3
	var first: int = (key+"/first").hash()%3
	for i: int in 3:
		var pattern: int = (i+first)%3
		var bits: int = (key+str(i)).md5_text().left(6).hex_to_int()
		var x: float = (i+.32+.36*float(bits%256)/255.) / 3.
		var y: float = .22 + .55*float((bits>>8)%256)/255.
		var turn: float = float((bits>>16)%256)/255. - .5
		var patch_scale: float = .91+turn*.28 if i<count else 0.
		mat.set_shader_parameter("sew%d" % (pattern+1),Vector4(x*2.*half_length,y*slope,patch_scale,turn))


func _rod(a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.radial_segments = 8
	cylinder.rings = 0
	cylinder.height = a.distance_to(b)
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius * 1.04
	var axes: Basis = Basis(Quaternion(Vector3.UP,(b-a).normalized()))
	if tent_id.is_empty():
		var rod: MeshInstance3D = _mesh(cylinder,mat)
		rod.transform = Transform3D(axes,(a+b)*.5)
		return
	if not batches.has(mat):
		var batch: SurfaceTool = SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[mat] = batch
	batches[mat].append_from(cylinder,0,Transform3D(axes,(a+b)*.5))


func _stake(p: Vector3) -> void:
	var top: Vector3 = p + Vector3(p.x*.02,.26,p.z*.022)
	_rod(p,top,.033,wood)
	_rod(p.lerp(top,.56),p.lerp(top,.69),.04,rope)


func _mesh(shape: Mesh, mat: Material) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = shape
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(node)
	# Срез меняет только видимый проход. Полотнища, жердь и стойка
	# сохраняют исходную геометрию в карте теней, включая переход.
	if mat is ShaderMaterial and (mat == post or mat in fades or not mat.get_shader_parameter("timber")):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var caster: MeshInstance3D = MeshInstance3D.new()
		caster.name = "FullShadow"
		caster.mesh = shape
		caster.material_override = opaque
		caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		node.add_child(caster)
	return node


func _vertex(st: SurfaceTool, p: Vector3, uv: Vector2, n: Vector3, shade: float) -> void:
	st.set_normal(n)
	st.set_color(Color(shade,shade,shade))
	st.set_uv(uv)
	st.set_uv2(Vector2(p.x+half_length, (peak-p.y)*slope/(peak-LOW)))
	st.add_vertex(p)


func _side(s: float, near_side: bool) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Складки натянуты между четырьмя оттяжками. Общая развёртка от конька до земли.
	var rows: Array[float] = [0.,.04,.36,.78,.985,1.,1.02,1.07,1.19,1.+LOW/slope]
	for i: int in PANELS+1:
		var t: float = float(i)/PANELS
		var pull: float = sin(t*PI*3.0)**2
		var crease: float = .025*sin(t*PI*18)+.012*sin(t*PI*30)
		for j: int in rows.size():
			var v: float = rows[j]
			var edge: float = minf(v,1.)
			var y: float = peak - (peak-LOW)*edge - maxf(v-1.,0.)*slope
			var drape: float = edge*(crease-.042*pull) * minf(1.,y/.55)
			var p: Vector3 = Vector3(lerpf(-half_length,half_length,t), y+drape*.56, (half_width*edge+drape)*s)
			var normal: Vector3 = Vector3(-.32*cos(t*PI*18)*edge, .87 if v<1. else .03, s).normalized()
			var shade: float = (.87 + crease*2.) * (.46 if j==5 else 1.)
			_vertex(st,p,Vector2(.5+(t-.5)*half_length*.332, .989-(slope+LOW-v*slope)*.166),normal,shade)
			if i>0 and j>0:
				var k: int = i*rows.size()+j
				var a: int = k-rows.size()
				var indices: Array[int] = [a-1,a,k,k,k-1,a-1]
				if s<0:
					indices.reverse()
				for index: int in indices:
					st.add_index(index)
	var fabric: ShaderMaterial = _material(near_side,false,true)
	if not tent_id.is_empty():
		_repairs(fabric,s)
	_mesh(st.commit(),fabric)


func _end(s: float, near_end: bool) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.,1.]:
		var base: int = 0 if side < 0 else 10
		for i: int in 5:
			var y: float = [0.,LOW,1.03,minf(1.68,peak-.44),peak][i]
			var span: float = half_width*minf(1.,(peak-y)/(peak-LOW))
			# Полог у входа подобран и перевязан по краям проёма: рядом с шестом проходит человек (#722).
			var gap: float = minf([ .54,.82,.74,.52,0. ][i],span-.07) if s==door and i<4 else 0.
			for j: int in 2:
				var z: float = side*(gap if j==0 else span)
				var lift: float = .09 if j==0 and s==door and i<4 else 0.
				var p: Vector3 = Vector3(s*(half_length+lift),y,z)
				_vertex(st,p,Vector2(.5+z*.166,.991-y*.166),Vector3(s,0,0),.57 if j==0 else .86)
			if i>0:
				var k: int = base+2*i
				var indices: Array[int] = [k-2,k-1,k]
				if i<4:
					indices.append_array([k,k-1,k+1])
				if s*side<0:
					indices.reverse()
				for index: int in indices:
					st.add_index(index)
	_mesh(st.commit(),_material(near_end))
