extends RefCounted
## Половник и морковь уже есть в Fill. Отделяем их по областям атласа
## stew_cauldron из tools/art/props/build.py и сохраняем тушевые контуры.
static var _parts: Array[ArrayMesh] = []
const Kettle = preload("res://scenes/field_kettle.gd")
const SPOON := Vector3(.06,.655,-.04)
var _spoon: MeshInstance3D
var _bits: MeshInstance3D
var _start: Basis
var _land: Basis


static func _split(source: Mesh) -> void:
	for i: int in 3:
		_parts.append(ArrayMesh.new())
	for s: int in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var sets: Array[PackedInt32Array] = [PackedInt32Array(),PackedInt32Array(),PackedInt32Array()]
		for i: int in range(0,index.size(),3):
			var coord := uv[index[i]]
			var group := 0
			if coord.x > .848:
				group = 1 if coord.y > .664 else 2
			sets[group].append_array(index.slice(i,i+3))
		for group: int in 3:
			arrays[Mesh.ARRAY_INDEX] = sets[group]
			_parts[group].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			_parts[group].surface_set_material(s,source.surface_get_material(s))


func _init(pot: Node3D, fill: MeshInstance3D) -> void:
	if _parts.is_empty():
		_split(fill.mesh)
	_start = pot.basis.inverse()
	var handle := Vector3(.60,.66,-.60).normalized()
	_land = Basis(Quaternion(handle,Vector3(-.859,0.,.51).normalized()))
	var paint := fill.get_surface_override_material(0)
	var ink := fill.get_surface_override_material(1)
	_spoon = MeshInstance3D.new()
	_spoon.name = "Ladle"
	_bits = MeshInstance3D.new()
	_bits.name = "Roots"
	pot.add_child(_spoon)
	pot.add_child(_bits)
	var nodes: Array[MeshInstance3D] = [fill,_spoon,_bits]
	for i: int in nodes.size():
		nodes[i].mesh = _parts[i]
		nodes[i].set_surface_override_material(0,paint)
		nodes[i].set_surface_override_material(1,ink)


func pose(t: float) -> void:
	var dt := clampf(t-.32,0.,.58)
	var u := dt/.58
	var end := maxf(0.,t-.90)
	var hop := absf(sin(23.*end))*exp(-10.*end)*(1.-smoothstep(.20,.37,end))
	var bowl := (_start*SPOON).lerp(Vector3(-1.13,.042,-.383),u)
	bowl.y += 4.36*dt*(.58-dt)+.086*hop
	bowl.z -= .112*smoothstep(.0,.24,end)
	var turn := _start.slerp(_land,smoothstep(0.,1.,u))
	turn = Basis(Vector3.RIGHT,.22*hop)*turn
	_spoon.transform = Transform3D(turn,bowl-turn*SPOON)
	var f := clampf((t-Kettle.POUR)/.43,0.,1.)
	var tilt := Basis(Vector3.UP,2.45*f)
	var center := Vector3(-1.27*f,lerpf(.63,.047,f)+.90*f*(1.-f),.2*f*f)
	center.x -= .095*smoothstep(.875,1.035,t)
	center.y += .043*sin(PI*smoothstep(.875,1.065,t))
	_bits.transform = Transform3D(tilt*_start,center-Vector3.UP*.632)
