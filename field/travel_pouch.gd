extends "res://field/belt.gd"
## Клинки на перевязи входят в единую сетку героя. В пути их закрывает кожаный карман.
static var _travel_mesh: ArrayMesh


func install(rig: Skeleton3D) -> BoneAttachment3D:
	var mount := BoneAttachment3D.new()
	mount.name = "TravelPouch"
	rig.add_child(mount)
	mount.bone_idx = rig.find_bone("Chest")
	var part := MeshInstance3D.new()
	mount.add_child(part)
	part.transform = rig.get_bone_global_rest(mount.bone_idx).affine_inverse() * Transform3D(
			Basis(Vector3.BACK,-.28).scaled_local(Vector3(.94,.97,1)), Vector3(.003,.992,0))
	if _travel_mesh == null:
		_travel_mesh = _sew()
	part.mesh = _travel_mesh
	return mount


func _sew() -> ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Основа с закруглёнными углами и клапан с фигурным краем.
	var outline := PackedVector2Array([Vector2(-.087,.102), Vector2(.087,.102),
			Vector2(.091,.087), Vector2(.091,-.084), Vector2(.076,-.104),
			Vector2(-.076,-.104), Vector2(-.091,-.084), Vector2(-.091,.087)])
	_layer(outline, .054, .15, Color("412a21"))
	var flap := PackedVector2Array([Vector2(-.091,.091),Vector2(-.083,.103),Vector2(.083,.103),Vector2(.091,.091),
			Vector2(.091,.027),Vector2(.077,.013),Vector2(0,-.013),
			Vector2(-.077,.013),Vector2(-.091,.027)])
	_layer(flap, .13, .159, Color("603827"))
	for side: int in [-1,1]:
		for i: int in 6:
			var x := (.017+i*.011)*side
			var y := absf(x)*.34-.004
			var stitch := Transform3D(Basis(Vector3.BACK,.33*side),Vector3(x,y,.159-.92*x*x+.001))
			bar(stitch, Vector3.ZERO, Vector3(.006,.0016,.0018), Color("c4945d"))
	bar(Transform3D.IDENTITY,Vector3(0,-.019,.161),Vector3(.026,.068,.009),Color("402219"))
	var stud := Transform3D(Basis(Vector3.RIGHT,PI*.5), Vector3(0,-.027,.165))
	ring(stud,.012,.012,0,.005,BLACK)
	ring(stud,.010,.010,.005,.009,BRASS,12,.73)
	var leather := StandardMaterial3D.new()
	leather.vertex_color_use_as_albedo = true
	leather.vertex_color_is_srgb = true
	leather.cull_mode = BaseMaterial3D.CULL_DISABLED
	leather.roughness = .93
	st.set_material(leather)
	st.index()
	return st.commit()


func _layer(path: PackedVector2Array, back: float, front: float, dye: Color) -> void:
	var center := Vector3(0, .046 if front > .15 else 0., front)
	for i: int in path.size():
		var a := path[i]
		var b := path[(i+1)%path.size()]
		var v := Vector3(a.x,a.y,front-.92*a.x*a.x)
		var w := Vector3(b.x,b.y,front-.92*b.x*b.x)
		panel(Vector3(a.x,a.y,back),v,w,Vector3(b.x,b.y,back),BLACK)
		var inset_v := v.lerp(center,.029) + Vector3.BACK*.0001
		var inset_w := w.lerp(center,.029) + Vector3.BACK*.0001
		panel(v,inset_v,inset_w,w,BLACK)
		v = inset_v
		w = inset_w
		var n := (w-center).cross(v-center).normalized()
		for p: Vector3 in [center,v,w]:
			vertex(p,n,dye)
