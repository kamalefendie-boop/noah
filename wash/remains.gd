extends MeshInstance3D
## Остатки деревянного щита и переломленные стрелы. Вся россыпь в одной геометрии.
const LIMIT := 64
const G := 9.8
var parts: Array[Dictionary] = []
var batch := ImmediateMesh.new()
var material := StandardMaterial3D.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = .94
	mesh = batch
	set_process(false)


func scatter(pos: Vector3, direction: Vector3, key: String, wood: bool, arrow: bool) -> void:
	var phase := float(key.hash()%317)*.113
	var back := -direction.slide(Vector3.UP).normalized()
	if back.is_zero_approx(): back = Vector3.RIGHT
	var planks := 4 if wood else 0
	for i: int in planks+(2 if arrow else 0):
		var tip := i>=planks
		var spin := sin(phase+float(i)*3.61)
		var k := .5+.5*cos(phase+float(i)*5.02)
		var v := back.rotated(Vector3.UP,spin*1.58)*(.73+1.16*k)+Vector3.UP*(.38+.65*spin)
		var fall := (v.y+sqrt(v.y*v.y+2.*G*maxf(.0,pos.y-.022)))/G
		var length := (.36 if i==planks else .24) if tip else (.072+.092*k)
		parts.append({"p":pos,"v":v,"age":0.,"fall":fall,"angle":phase+i*2.13,"spin":spin,
			"len":length,"width":.019 if tip else .012+.017*k,"tip":tip,"feather":i==planks})
	while parts.size()>LIMIT: parts.pop_front()
	set_process(true)


func _process(delta: float) -> void:
	var moving := false
	batch.clear_surfaces()
	batch.surface_begin(Mesh.PRIMITIVE_TRIANGLES,material)
	for piece: Dictionary in parts:
		piece.age += delta
		var stop := float(piece.fall)
		var t := minf(stop,piece.age)
		var vel: Vector3 = piece.v
		var p: Vector3 = piece.p+vel*t-Vector3.UP*(.5*G*t*t)
		var hop := clampf((piece.age-stop)/.18,0.,1.)
		var roll := sin(hop*PI)
		p += vel.slide(Vector3.UP)*hop*.06
		p.y = maxf(.022,p.y)+.032*roll
		var angle: float = piece.angle+piece.spin*(t*9.+hop)
		var pitch := sin(t*12.+angle)*smoothstep(0.,.19,stop-t)+.22*roll
		var x: Vector3 = Vector3(cos(angle),pitch,sin(angle)).normalized()*piece.len*.5
		var z: Vector3 = Vector3.UP.cross(x).normalized()*piece.width*.5
		_chip(p,x,z,piece.tip,piece.feather)
		if hop<1.: moving = true
	batch.surface_end()
	set_process(moving)


func _face(a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	var normal := (b-a).cross(c-a).normalized()
	batch.surface_set_normal(normal if normal.y>=0. else -normal)
	batch.surface_set_color(color)
	batch.surface_add_vertex(a)
	batch.surface_add_vertex(b)
	batch.surface_add_vertex(c)


func _chip(p: Vector3,x: Vector3,z: Vector3,shaft: bool,feather: bool) -> void:
	var a := p-x-z
	var b := p-x*.69+z
	var c := p+x+z*.62
	var d := p+x*.79-z
	var r := p+Vector3.UP*.021
	_face(a,b,r,Color("6e4328"))
	_face(b,c,r,Color("dda664"))
	_face(c,d,r,Color("7e5133"))
	_face(d,a,r,Color("b88049"))
	_face(a,c,b,Color("392014"))
	_face(a,d,c,Color("392014"))
	_face(a.lerp(r,.29),d.lerp(r,.35),a.lerp(r,.46),Color("462519"))
	if shaft and feather:
		for side: float in [-1.,1.]:
			_face(p-x*.85,p-x*.97+z*side*3.+Vector3.UP*.022,p-x*.21+Vector3.UP*.012,Color("c0ae87"))
	if shaft and not feather:
		_face(c-z*3.,c+z*2.,c+x*.47+Vector3.UP*.008,Color("898479"))
