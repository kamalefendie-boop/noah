extends Node3D
## Локальные оси: X вдоль жерди, вход у +X, высота по Y.
const HALF: float = 2.25
const SIDE: float = 1.7
const HIGH: float = 2.5
const LOW: float = .55
const DURATION: float = .30
const SLOPE: float = 2.587
const PANELS: int = 36
const Items = preload("res://scenes/levels/tent/items.gd")

const INTERIOR_LAYER: int = 2

var post: ShaderMaterial
var post_cut: float = 0.
var opaque: StandardMaterial3D = StandardMaterial3D.new()
var cut: float = 0.0
var fades: Array[ShaderMaterial] = []
var interior: Items
var wood: ShaderMaterial
var rope: StandardMaterial3D = StandardMaterial3D.new()


static func camera_side(normal: Vector3, axes: Basis, view: Vector3) -> bool:
	return (axes * normal).dot(view) > .0001


func contains(point: Vector3) -> bool:
	var p: Vector3 = to_local(point)
	return absf(p.x) <= HALF and absf(p.z) <= SIDE


func follow_actor(point: Vector3, delta: float) -> void:
	var local: Vector3 = to_local(point)
	var in_door: bool = absf(local.x-HALF) < .55 and absf(local.z) < .80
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
	post.set_shader_parameter("cut_top",2.4)
	var binding: ShaderMaterial = _material(true,true)
	rope.albedo_color = Color("59402a")
	rope.roughness = 1
	for signum: float in [-1.,1.]:
		var near_side: bool = camera_side(Vector3.BACK*signum, global_basis, view)
		var near_end: bool = camera_side(Vector3.RIGHT*signum, global_basis, view)
		_side(signum, near_side)
		_end(signum, near_end)
		_rod(Vector3(signum*HALF,0,0), Vector3(signum*HALF,HIGH+.1,0), .059, post if signum>0. else wood)
		for y: float in [2.41,2.44,2.47]:
			_rod(Vector3(signum*HALF,y,0),Vector3(signum*HALF,y+.023,0),.071,rope)
		for offset: float in [-.11,-.085,-.06,.06,.085,.11]:
			var end: Vector3 = Vector3(signum*HALF+offset,HIGH,0)
			_rod(end,end+Vector3.RIGHT*.021,.069,binding)
		for x: float in [-HALF,-.75,.75,HALF]:
			var foot: Vector3 = Vector3(x*1.10,0,signum*2.35)
			_stake(foot)
			_rod(foot+Vector3.UP*.15,Vector3(x,LOW,signum*SIDE),.012,rope)
			var tie: Vector3 = Vector3(x,LOW,signum*SIDE)
			_rod(tie-Vector3.UP*.036,tie+Vector3.UP*.042,.027,wood)
		for z: float in [-SIDE,SIDE]:
			_stake(Vector3(signum*(HALF+.08),0,z))
	_rod(Vector3(-2.44,HIGH,0), Vector3(2.44,HIGH,0), .058, binding)
	interior = Items.new()
	add_child(interior)
	interior.furnish()
	for part: MeshInstance3D in interior.find_children("*","MeshInstance3D",true,false):
		part.layers = INTERIOR_LAYER


func _material(fade: bool, timber: bool = false, patch: bool = false) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://shaders/tent/canvas.gdshader")
	mat.set_shader_parameter("canvas", preload("res://assets/tent/wood.png") if timber else preload("res://assets/tent/canvas.png"))
	mat.set_shader_parameter("timber", timber)
	mat.set_shader_parameter("repairs", patch)
	for i: int in range(1,4):
		mat.set_shader_parameter("patch%d" % i,load("res://assets/tent/patch%d.png" % i))
	if fade:
		fades.append(mat)
	return mat


func _rod(a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.radial_segments = 8
	cylinder.rings = 0
	cylinder.height = a.distance_to(b)
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius * 1.04
	var rod: MeshInstance3D = _mesh(cylinder, mat)
	rod.position = (a+b)*.5
	rod.quaternion = Quaternion(Vector3.UP,(b-a).normalized())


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
	if shape is ArrayMesh or mat == post or (mat is ShaderMaterial and mat in fades):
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
	st.set_uv2(Vector2(p.x+HALF, (HIGH-p.y)*SLOPE/(HIGH-LOW)))
	st.add_vertex(p)


func _side(s: float, near_side: bool) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Складки натянуты между четырьмя оттяжками. Общая развёртка от конька до земли.
	var rows: Array[float] = [0.,.04,.36,.78,.985,1.,1.02,1.07,1.19,1.+LOW/SLOPE]
	for i: int in PANELS+1:
		var t: float = float(i)/PANELS
		var pull: float = sin(t*PI*3.0)**2
		var crease: float = .025*sin(t*PI*18)+.012*sin(t*PI*30)
		for j: int in rows.size():
			var v: float = rows[j]
			var edge: float = minf(v,1.)
			var y: float = HIGH - (HIGH-LOW)*edge - maxf(v-1.,0.)*SLOPE
			var drape: float = edge*(crease-.042*pull) * minf(1.,y/.55)
			var p: Vector3 = Vector3(lerpf(-HALF,HALF,t), y+drape*.56, (SIDE*edge+drape)*s)
			var normal: Vector3 = Vector3(-.32*cos(t*PI*18)*edge, .87 if v<1. else .03, s).normalized()
			var shade: float = (.87 + crease*2.) * (.46 if j==5 else 1.)
			_vertex(st,p,Vector2(.08+t*.747, .468+v*.429),normal,shade)
			if i>0 and j>0:
				var k: int = i*rows.size()+j
				var a: int = k-rows.size()
				var indices: Array[int] = [a-1,a,k,k,k-1,a-1]
				if s<0:
					indices.reverse()
				for index: int in indices:
					st.add_index(index)
	_mesh(st.commit(),_material(near_side,false,true))


func _end(s: float, near_end: bool) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.,1.]:
		var base: int = 0 if side < 0 else 10
		for i: int in 5:
			var y: float = [0.,.55,1.03,1.68,HIGH][i]
			var span: float = SIDE*minf(1.,(HIGH-y)/(HIGH-LOW))
			# Полог у входа подобран и перевязан по краям проёма.
			var gap: float = [ .51,.79,.64,.22,0. ][i] if s>0 else 0.
			for j: int in 2:
				var z: float = side*(gap if j==0 else span)
				var lift: float = .09 if j==0 and s>0 and i<4 else 0.
				var p: Vector3 = Vector3(s*(HALF+lift),y,z)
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
