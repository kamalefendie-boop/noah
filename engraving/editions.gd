extends RefCounted

enum Mode { ORIGINAL, WOODCUT, PAINT }

## Материал тела и его контур уже установлены intaglio/style.gd.
## Переключаем только материалы тела с картой швов, не предметы и кисти.
static func select(body: ShaderMaterial, mode: int) -> bool:
	if not body or mode < 0 or mode > Mode.PAINT: return false
	if body.get_shader_parameter("engraving_mask")==null: return false
	var line:=body.next_pass as ShaderMaterial
	if not line or line.shader!=preload("res://engraving/line.gdshader"): return false
	body.set_shader_parameter("print_mode",mode)
	line.set_shader_parameter("print_mode",mode)
	return true

# Только поле освещения. Положение вершин, веса, UV, индексы ткани и кости
# остаются неизменными. Гладкие нормали привязаны к исходной позе и проходят
# штатный скиннинг. Разрывы UV не превращаются в полосы на границе света.
static var surfaces: Dictionary = {}

static func apply_to(part: MeshInstance3D,mode:int) -> bool:
	var body:=part.get_active_material(0) as ShaderMaterial
	if not select(body,mode):return false
	if not part.has_meta(&"folio_source"):part.set_meta(&"folio_source",part.mesh)
	var src:ArrayMesh=part.get_meta(&"folio_source")
	var target:=src
	if mode!=Mode.ORIGINAL and src.get_blend_shape_count()==0:

		var key:=str(src.get_instance_id())+":"+str(mode)
		target=surfaces[key].get_ref() if surfaces.has(key) else null
		if not target:
			target=lighting_mesh(src,mode,String(part.get_meta(&"etched","")),part.get_meta(&"print_shape_changed",false))
			surfaces[key]=weakref(target)
	if target!=part.mesh:
		var overrides:Array[Material]=[]
		for i:int in src.get_surface_count():
			overrides.append(part.get_surface_override_material(i))
		part.mesh=target
		for i:int in overrides.size():
			part.set_surface_override_material(i,overrides[i])
	return true

static func lighting_mesh(src:ArrayMesh,mode:int,character:String="",changed:bool=false) -> ArrayMesh:
	var dst:=ArrayMesh.new()
	for i:int in src.get_surface_count():
		var a:Array=src.surface_get_arrays(i)
		if i==0:
			var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
			var prepared:=false
			if mode==Mode.WOODCUT and not changed and not character.is_empty():
				var path:="res://engraving/woodcut/"+character+".res"
				if ResourceLoader.exists(path):
					var packet:Resource=load(path)
					if packet.get_meta(&"signature")==hash(p):
						var baked:PackedVector3Array=packet.get_meta(&"smooth")
						if baked.size()==p.size():
							normals=baked
							prepared=true
							dst.set_meta(&"woodcut_ready",true)
			if not prepared:
				# Обновлённая геометрия может потребовать пересборки карт.
				var cell:=.043 if mode==Mode.WOODCUT else .069
				var grid:Dictionary={}
				for j:int in p.size():
					var q:=p[j]/cell
					var origin:=Vector3i(q.floor())
					var f:=q-Vector3(origin)
					for k:int in 8:
						var v:=Vector3i(k&1,(k>>1)&1,(k>>2)&1)
						var w:=Vector3.ONE-(f-Vector3(v)).abs()
						var addr:=origin+v
						var sum:Vector3=grid.get(addr,Vector3.ZERO)
						grid[addr]=sum+normals[j]*w.x*w.y*w.z
				for j:int in p.size():
					var q:=p[j]/cell
					var origin:=Vector3i(q.floor())
					var f:=q-Vector3(origin)
					var sum:=Vector3.ZERO
					for k:int in 8:
						var v:=Vector3i(k&1,(k>>1)&1,(k>>2)&1)
						var w:=Vector3.ONE-(f-Vector3(v)).abs()
						var near_normal:Vector3=grid[origin+v]
						sum+=near_normal.normalized()*w.x*w.y*w.z
					var src_n:=normals[j]
					var unit:=sum.normalized()
					var blend:=smoothstep(-.55,.18,unit.dot(src_n))*(.79 if mode==Mode.WOODCUT else .96)
					normals[j]=src_n.lerp(unit,blend).normalized()
			if changed and mode==Mode.WOODCUT:dst.set_meta(&"woodcut_ready",true)
			a[Mesh.ARRAY_NORMAL]=normals
		dst.add_surface_from_arrays(src.surface_get_primitive_type(i),a,[],{},src.surface_get_format(i))
		dst.surface_set_material(i,src.surface_get_material(i))
		dst.surface_set_name(i,src.surface_get_name(i))
	dst.custom_aabb=src.custom_aabb
	return dst
