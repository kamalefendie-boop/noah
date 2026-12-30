extends RefCounted
## Полог с двумя шестами. Срезаем переднюю оттяжку у колышка.
## Вся геометрия полотна по одну сторону от опор даже при повороте площадки.
const Contact = preload("res://scenes/field_contact.gd")
var _shade: Contact
const Kit = preload("res://scenes/levels/prop_kit.gd")
const Wind = preload("res://scenes/field_fabric.gdshader")
const REST := 1.79
const KNOT := 1.985
const GAP := .105
static var _split: Dictionary[bool, ArrayMesh] = {}
static var _line_mesh: ArrayMesh
var mast: MeshInstance3D
var fixed: MeshInstance3D
var cloth: MeshInstance3D
var front: Vector3
var across: Vector3
var depth: Vector3
var size: Vector2
var coats: Array[ShaderMaterial] = []
var _line: ShaderMaterial
var _anchor: Vector3
var _drape: Array[ShaderMaterial] = []
var _covered := PackedVector4Array()
var _standing := PackedVector3Array()
var _tops := PackedVector3Array()


## Колышек и шест с намоткой оставляем из набора, разъединяем у свободного
## промежутка между ними. Исходник общий для всех экземпляров лагеря.
static func _post(parent: Node3D, high: bool, at: Vector3) -> MeshInstance3D:
	var piece := Kit.make("guy_cut")
	if not _split.has(high):
		var mesh := ArrayMesh.new()
		for s: int in piece.mesh.get_surface_count():
			var data: Array = piece.mesh.surface_get_arrays(s)
			var xyz: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var tri: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			for i: int in range(0,tri.size(),3):
				if (xyz[tri[i]].z > .65) == high:
					keep.append_array(tri.slice(i,i+3))
			if high:
				for i: int in xyz.size():
					xyz[i].z -= 1.2
				data[Mesh.ARRAY_VERTEX] = xyz
			data[Mesh.ARRAY_INDEX] = keep
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
			mesh.surface_set_material(s,piece.mesh.surface_get_material(s))
		_split[high] = mesh
	var paint: Material = piece.get_surface_override_material(0)
	var ink: Material = piece.get_surface_override_material(1)
	piece.mesh = _split[high]
	piece.set_surface_override_material(0,paint)
	piece.set_surface_override_material(1,ink)
	parent.add_child(piece)
	piece.position = at
	return piece


func _cord(parent: Node3D, peg: Vector3, head: Vector3, moves: bool) -> ShaderMaterial:
	if _line_mesh == null:
		var tube := CylinderMesh.new()
		tube.top_radius = .021
		tube.bottom_radius = .021
		tube.radial_segments = 7
		tube.rings = 33
		tube.height = 1.
		_line_mesh = ArrayMesh.new()
		_line_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,tube.get_mesh_arrays())
	var rope := MeshInstance3D.new()
	rope.mesh = _line_mesh
	rope.extra_cull_margin = maxf(peg.length(),head.length())+1.
	rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(rope)
	var mat := ShaderMaterial.new()
	mat.shader = Wind
	mat.set_shader_parameter("kind",1)
	mat.set_shader_parameter("base",peg+Vector3(-.006,.29,.045))
	mat.set_shader_parameter("head",head)
	mat.set_shader_parameter("released",moves)
	mat.set_shader_parameter("anchor",_anchor)
	rope.material_override = mat
	if moves:
		coats.append(mat)
	return mat


func build(parent: Node3D, rect: Rect2, fallen: bool) -> void:
	if rect.size.x <= .1 or rect.size.y <= .1:
		rect = Rect2(-1.5,1.,3.,3.)
	var middle := rect.get_center()
	# Выбираем обращённую к колышку сторону прямоугольника в координатах предмета.
	var side := absf(middle.x) - rect.size.x*.5 > absf(middle.y) - rect.size.y*.5
	var sx := 1. if middle.x >= 0. else -1.
	var sz := 1. if middle.y >= 0. else -1.
	across = Vector3.BACK*sz if side else Vector3.RIGHT*sx
	depth = Vector3.RIGHT*sx if side else Vector3.BACK*sz
	size = Vector2(rect.size.y,rect.size.x) if side else rect.size
	front = Vector3(middle.x,0.,middle.y) - across*size.x*.5 - depth*size.y*.5
	_anchor = front - across*GAP
	var other := front + across*(size.x+GAP)
	var foot := _post(parent,false,Vector3.ZERO)
	foot.name = "Peg"
	mast = _post(parent,true,_anchor)
	mast.name = "FreePost"
	fixed = _post(parent,true,other)
	fixed.name = "FixedPost"
	var stay := other + .39*across - depth*.76
	_post(parent,false,stay)
	_line = _cord(parent,Vector3.ZERO,_anchor+Vector3.UP*KNOT,true)
	_cord(parent,stay,other+Vector3.UP*KNOT,false)
	for corner: Vector3 in [_anchor,other]:
		var pin := _post(parent,false,corner+depth*size.y)
		pin.scale = Vector3.ONE*.52
	cloth = Kit.make("fallen_canvas")
	cloth.name = "Sheet"
	parent.add_child(cloth)
	cloth.position = front
	cloth.basis = Basis(across,Vector3.UP,depth)
	cloth.custom_aabb = AABB(Vector3(-.3,-.1,-.3),Vector3(size.x+.6,3.,size.y+.6))
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	var uv: PackedVector2Array = cloth.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var box := Rect2(uv[0],Vector2.ZERO)
	for coord: Vector2 in uv:
		box = box.expand(coord)
	for i: int in cloth.mesh.get_surface_count():
		var original: Material = cloth.get_surface_override_material(i)
		var mat := ShaderMaterial.new()
		mat.shader = Wind
		mat.set_shader_parameter("kind",2)
		mat.set_shader_parameter("stretch",Vector3(size.x,KNOT,size.y))
		mat.set_shader_parameter("bounds",Vector4(box.position.x,box.position.y,box.size.x,box.size.y))
		if original is ShaderMaterial:
			mat.set_shader_parameter("paint",original.get_shader_parameter("paint"))
		else:
			mat.set_shader_parameter("ink",true)
		cloth.set_surface_override_material(i,mat)
		coats.append(mat)
		_drape.append(mat)
	_shade = Contact.new(parent,_anchor + depth,Vector2(3.8,3.8),.139)
	var fixed_shade := Contact.new(parent,other,Vector2(1.,1.),.15)
	fixed_shade.place(other,other,.8)
	pose(REST if fallen else 0.)


## За ближней кромкой освобождается петля. Шест ложится вдоль внешней
## стороны полога. Ступня не уезжает, второй шест и задние колышки неподвижны.
func pose(t: float) -> void:
	var s := clampf((t-.032)/.68,0.,1.)
	var after := maxf(0.,t-.712)
	var bounce := absf(sin(19.*after))*exp(-7.*after)*(1.-smoothstep(.52,.8,after))
	var tilt := 1.547*(.17*s + .83*s*s) - .19*bounce
	mast.basis = Basis(Vector3.UP.cross((depth-.23*across).normalized()),tilt)
	var top := mast.transform * (Vector3.UP*KNOT)
	_line.set_shader_parameter("head",top)
	_shade.place(mast.position,top,.91)
	for material: ShaderMaterial in coats:
		material.set_shader_parameter("seconds",t)


## Берём положение с экрана. Не открываем фигур, которых сейчас не видно,
## и не выдаём новую позицию врага до завершения его шага.
func _near(point: Vector3) -> bool:
	var p := cloth.to_local(point)
	return Rect2(Vector2.ZERO,size).grow(2.25).has_point(Vector2(p.x,p.z))


func cover(view: WorldView, cut: bool) -> void:
	if view == null:
		return
	var bodies := PackedVector4Array()
	var standing := PackedVector3Array()
	var tops := PackedVector3Array()
	if view.noah.visible and _near(view.noah.global_position):
		standing.append(view.noah.global_position)
		tops.append(view.noah.global_position+Vector3.UP*1.57)
	for id: String in view._units:
		var actor: Node3D = view._units[id].node
		if not actor.is_visible_in_tree() or not _near(actor.global_position):
			continue
		var p := cloth.to_local(actor.global_position)
		# Реальный наклон отображаемой фигуры. Предсказания боя здесь не нужны.
		var body := view._units[id].get("body") as Node3D
		var axis := body.global_basis.y.normalized() if body != null else Vector3.UP
		if cut and axis.y < .6 and Rect2(Vector2.ZERO,size).has_point(Vector2(p.x,p.z)) and bodies.size() < 6:
			var fall := cloth.global_basis.inverse() * axis
			bodies.append(Vector4(p.x,p.z,fall.x*1.54,fall.z*1.54))
		if standing.size() < 12:
			standing.append(actor.global_position)
			tops.append(actor.global_position+axis*1.69)
	if bodies == _covered and standing == _standing and tops == _tops:
		return
	_covered = bodies
	_standing = standing
	_tops = tops
	var ends := tops.duplicate()
	ends.resize(12)
	var pad := bodies.duplicate()
	pad.resize(6)
	var people := standing.duplicate()
	people.resize(12)
	for mat: ShaderMaterial in _drape:
		mat.set_shader_parameter("body_count",bodies.size())
		mat.set_shader_parameter("bodies",pad)
		mat.set_shader_parameter("people_count",standing.size())
		mat.set_shader_parameter("people",people)
		mat.set_shader_parameter("shoulders",ends)
