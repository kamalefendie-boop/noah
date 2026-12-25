extends RefCounted
## Редкая выборка сетки с настоящими весами. Одна на все экземпляры формы.
const LIMIT=4200
const POINTS=&"sable_points"
const CUTS=&"sable_cuts"

static func prepare(dst: ArrayMesh,attrs: Array) -> void:
	var vertices: PackedVector3Array=attrs[Mesh.ARRAY_VERTEX]
	if vertices.is_empty() or attrs[Mesh.ARRAY_BONES]==null or attrs[Mesh.ARRAY_WEIGHTS]==null: return
	var bones: PackedInt32Array=attrs[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array=attrs[Mesh.ARRAY_WEIGHTS]
	var stride:=bones.size()/vertices.size()
	var pos:=PackedVector3Array()
	var ids:=PackedInt32Array()
	var power:=PackedFloat32Array()
	var count:=mini(LIMIT,vertices.size())
	for j: int in count:
		var v:=int(float(j)*vertices.size()/count)
		pos.append(vertices[v])
		for k: int in stride:
			ids.append(bones[v*stride+k])
			power.append(weights[v*stride+k])
	dst.set_meta(POINTS,[pos,ids,power,stride])

static func pin(model: Node3D,at: Vector3) -> Dictionary:
	var rig:=model.find_child("GeneralSkeleton",true,false) as Skeleton3D
	if not rig: return {}
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not part.has_meta(&"etched") or part.skin==null: continue
		# После росписи и смены детализации веса остались у исходной сетки.
		var source := part.get_meta(&"folio_source", part.mesh) as Mesh
		if source==null or not source.has_meta(POINTS): continue
		var bones: Array[Transform3D]=[]
		for k: int in part.skin.get_bind_count():
			var index:=rig.find_bone(part.skin.get_bind_name(k))
			if index<0: index=part.skin.get_bind_bone(k)
			if index<0: return {}
			bones.append(rig.get_bone_global_pose(index)*part.skin.get_bind_pose(k))
		var sample: Array=source.get_meta(POINTS)
		var points: PackedVector3Array=sample[0]
		var ids: PackedInt32Array=sample[1]
		var weights: PackedFloat32Array=sample[2]
		var stride: int=sample[3]
		var local:=rig.to_local(at)
		var d2:=INF
		var nearest:=Vector3.ZERO
		var anchor:=Vector3.ZERO
		for i: int in points.size():
			var p:=points[i]
			var posed:=Vector3.ZERO
			for j: int in stride:
				var slot:=i*stride+j
				if weights[slot]>.0001: posed+=(bones[ids[slot]]*p)*weights[slot]
			var diff:=posed.distance_squared_to(local)
			if diff<d2:
				d2=diff
				anchor=p
				nearest=posed
		var world:=rig.to_global(nearest)
		return {"rest":anchor,"world":world,"gap":at.distance_to(world)}
	return {}

static func stitch(receiver: WeakRef,at: Vector3,weapon: String,key: String) -> void:
	var model:=receiver.get_ref() as Node3D
	if not model or not model.is_inside_tree() or not model.has_meta(&"field_material"): return
	var seam:=pin(model,at)
	if seam.is_empty() or seam.gap>.32: return
	var r: Vector3=seam.rest
	var width: float=.112 if weapon in ["bow","shortbow","thrower","hunter"] else .184 if weapon in ["war_hammer","heavy_axe","war_pick"] else .151
	if key.hash()&1: width=-width
	var marks: Array=model.get_meta(CUTS,[])
	marks.push_front(Vector4(r.x,r.y,r.z,width))
	if marks.size()>3: marks.pop_back()
	model.set_meta(&"sable_last",seam)
	model.set_meta(&"sable_blood",3)
	write(model,marks)

static func write(model: Node3D,marks: Array) -> void:
	var mat: ShaderMaterial=model.get_meta(&"field_material")
	model.set_meta(CUTS,marks)
	for i: int in 3:
		mat.set_shader_parameter("wound"+str(i),marks[i] if i<marks.size() else Vector4.ZERO)
