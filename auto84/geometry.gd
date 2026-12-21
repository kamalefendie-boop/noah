extends RefCounted

# На совместимой изменённой модели берём актуальную форму уже после ткани и гравюры.
# Данные живут ровно столько, сколько и подготовленная сетка.
static func shell(part:MeshInstance3D)->ArrayMesh:
	if part.mesh.has_meta(&"print84_shadow"):return part.mesh.get_meta(&"print84_shadow")
	var result:=ArrayMesh.new()
	for i:int in part.mesh.get_surface_count():
		var a:=simplify(part.mesh.surface_get_arrays(i),.021 if i==0 else .008)
		if a.is_empty():continue
		var flags:int=part.mesh.surface_get_format(i)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},flags)
	if result.get_surface_count()==0:return null
	result.set_meta(&"binds",part.skin.get_bind_count())
	result.set_meta(&"points",part.mesh.surface_get_array_len(0))
	part.mesh.set_meta(&"print84_shadow",result)
	return result

static func simplify(src: Array,grid: float) -> Array:
	var xyz: PackedVector3Array=src[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array=src[Mesh.ARRAY_INDEX]
	var joint: PackedInt32Array=src[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array=src[Mesh.ARRAY_WEIGHTS]
	var stride:=joint.size()/xyz.size()
	var groups: Dictionary={}
	var mapping:=PackedInt32Array()
	var pos:=PackedVector3Array()
	var bone:=PackedInt32Array()
	var power:=PackedFloat32Array()
	var index:=PackedInt32Array()
	for i: int in xyz.size():
		var bucket:=Vector3i((xyz[i]/grid).round())
		if not groups.has(bucket):
			groups[bucket]=pos.size()
			pos.append(xyz[i])
			for j: int in stride:
				bone.append(joint[stride*i+j])
				power.append(weights[stride*i+j])
		mapping.append(groups[bucket])
	for k: int in range(0,ids.size(),3):
		var a:=mapping[ids[k]]
		var b:=mapping[ids[k+1]]
		var c:=mapping[ids[k+2]]
		if a==b or a==c or b==c: continue
		index.append(a)
		index.append(b)
		index.append(c)
	if index.is_empty(): return []
	var dst: Array=[]
	dst.resize(Mesh.ARRAY_MAX)
	dst[Mesh.ARRAY_VERTEX]=pos
	dst[Mesh.ARRAY_BONES]=bone
	dst[Mesh.ARRAY_WEIGHTS]=power
	dst[Mesh.ARRAY_INDEX]=index
	return dst

static func levels(source:ArrayMesh)->Array:
	if source.has_meta(&"print84_levels"):return source.get_meta(&"print84_levels")
	var dst:=[ArrayMesh.new(),ArrayMesh.new()]
	for idx:int in source.get_surface_count():
		var a:=source.surface_get_arrays(idx)
		var m:=ImporterMesh.new()
		var input:=a.duplicate()
		input[Mesh.ARRAY_BONES]=null
		input[Mesh.ARRAY_WEIGHTS]=null
		m.add_surface(Mesh.PRIMITIVE_TRIANGLES,input)
		m.generate_lods(60.,180.,[])
		var options:Array=[a[Mesh.ARRAY_INDEX]]
		var counts:Array=[options[0].size()/3]
		for k:int in m.get_surface_lod_count(0):
			var indices:=m.get_surface_lod_indices(0,k)
			options.append(indices)
			counts.append(indices.size()/3)
		for level:int in 2:
			var budget:=([32000,9700] if level==0 else [13500,4500])[mini(idx,1)] as int
			var chosen:=0
			for k:int in counts.size():
				if abs(counts[k]-budget)<abs(counts[chosen]-budget):chosen=k
			var arrays:=compact(a,options[chosen])
			var result:ArrayMesh=dst[level]
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},source.surface_get_format(idx))
			result.surface_set_name(idx,source.surface_get_name(idx))
	for level:int in 2:
		var result:ArrayMesh=dst[level]
		result.custom_aabb=source.custom_aabb
		result.set_meta(&"woodcut_ready",true)
		result.set_meta(&"original_points",source.surface_get_array_len(0))
	source.set_meta(&"print84_levels",dst)
	return dst

static func compact(a:Array,idx:PackedInt32Array)->Array:
	var n:int=a[0].size()
	var map:=PackedInt32Array()
	map.resize(n)
	map.fill(-1)
	var keep:=PackedInt32Array()
	var output:=idx.duplicate()
	for j:int in idx.size():
		var i:=idx[j]
		assert(i<n)
		if map[i]<0:
			map[i]=keep.size()
			keep.append(i)
		output[j]=map[i]
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_INDEX]=output
	for c:int in Mesh.ARRAY_INDEX:
		if a[c]==null:continue
		var src:Variant=a[c]
		var dst:Variant=src.duplicate()
		var width:int=src.size()/n
		dst.resize(keep.size()*width)
		for j:int in keep.size():
			for l:int in width:
				dst[j*width+l]=src[keep[j]*width+l]
		arrays[c]=dst
	return arrays
