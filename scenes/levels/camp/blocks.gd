extends Node3D
## Серые объёмы. Ширина, глубина и высота указаны в мировых метрах.
var material: StandardMaterial3D = StandardMaterial3D.new()


func build(row: Dictionary) -> void:
	var w: float = row["size"][0]
	var d: float = row["size"][1]
	var h: float = row.height
	material.albedo_color = Color("646568")
	material.roughness = 1.
	material.metallic_specular = 0.
	match row.shape:
		"wheel":
			var wheel: MeshInstance3D = _round(w*.5,w*.5,d,h*.5)
			wheel.rotation.x = PI*.5
		"round_tent":
			_round(w*.5,w*.5,h*.45,h*.225)
			_round(w*.5,0.,h*.55,h*.725)
		"fire":
			_round(w*.5,w*.24,h,h*.5)
		"tripod":
			_round(w*.41,w*.47,h*.43,h*.42)
			for i: int in 3:
				var p: Vector3 = Vector3(w*.44,0,0).rotated(Vector3.UP,i*TAU/3.)
				var end: Vector3 = Vector3.UP*h
				var pole: MeshInstance3D = _box(Vector3(.08,p.distance_to(end),.08),(end+p)*.5)
				pole.quaternion = Quaternion(Vector3.UP,(end-p).normalized())
		"shed":
			_box(Vector3(w,.18,d),Vector3(0,h-.09,0))
			for x: float in [-1.,1.]:
				for z: float in [-1.,1.]:
					_box(Vector3(.18,h-.18,.18),Vector3(x*(w-.18),h-.18,z*(d-.18))*.5)
		_:
			if h<=0.:
				var plane: PlaneMesh = PlaneMesh.new()
				plane.size = Vector2(w,d)
				material.albedo_color = Color("474545")
				_add(plane,Vector3.UP*.027).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif row.id == "palisade":
				for i: int in 38:
					_box(Vector3(.28,h,d),Vector3(lerpf(-w*.5+.14,w*.5-.14,i/37.),h*.5,0))
			else:
				_box(Vector3(w,h,d),Vector3.UP*h*.5)


func _round(bottom: float, top: float, h: float, center: float) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = h
	mesh.radial_segments = 24
	mesh.rings = 0
	return _add(mesh,Vector3.UP*center)


func _box(size: Vector3, at: Vector3) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	return _add(box,at)


func _add(shape: Mesh, at: Vector3) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	add_child(node)
	node.mesh = shape
	node.material_override = material
	node.position = at
	return node
