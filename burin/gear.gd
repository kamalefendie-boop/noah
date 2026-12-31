extends RefCounted
## Отдельные поверхности печатных моделей. Не меняем материалы импортированных GLB.
const STEEL_FROM: Dictionary={"falchion":.118,"hunter":.092,"thrower":.081,"heavy_axe":.489,"axe":.34,"spear":1.055,"war_pick":.379,"war_hammer":.345}
static var cache: Dictionary={}

static func install(model: Node3D) -> void:
	var gear:=model.find_child("Equipment",true,false)
	var holder: Node = gear if gear != null else model
	if holder.has_meta(&"burin_stock"): return
	# Все поверхности живут до освобождения дочерних MeshInstance3D.
	var mounted: Array[Material]=[]
	var primary: Node3D = gear.get("main") as Node3D if gear != null else null
	var kind := String(gear.get("weapon")) if gear != null else ""
	var scanned:=ResourceLoader.exists("res://foundry/stock.res")
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not part.mesh: continue
		for i: int in part.mesh.get_surface_count():
			var base:=part.get_active_material(i) as StandardMaterial3D
			if not base: continue
			var key:=base.resource_name.trim_suffix(" | engraving")
			# Рога находятся на теле, в том числе у безоружных фигур.
			# Прочие поверхности тела остаются у материала персонажа.
			if key != "Horn" and (gear == null or not gear.is_ancestor_of(part)): continue
			# Старые одноповерхностные GLB несут случайное имя текстуры.
			# Различаем их по назначению в правой руке, не по идентификатору файла.
			var held:=scanned and primary!=null and primary.is_ancestor_of(part)
			var single:=held and part.mesh.get_surface_count()==1 and STEEL_FROM.has(kind) and base.albedo_texture!=null
			if single:key=kind
			if held and kind=="spear":
				if key in ["ash","dark"]:key="Wood"
				elif key=="hide":key="Hide"
				elif key in ["iron","cold","black","edge","brass"]:key="Steel"
			var steel:=key in ["Steel","Honed steel"]
			var gear_plate:=single or (base.resource_name.ends_with(" | engraving") and base.albedo_texture!=null)
			if not steel and not gear_plate and key not in ["Wood","Hide","Wire","Ink","Linen","Horn"]: continue
			var id:=str(base.get_instance_id())+":"+key
			var mat: ShaderMaterial=cache[id].get_ref() if cache.has(id) else null
			if mat==null:
				mat=ShaderMaterial.new()
				mat.shader=preload("res://burin/gear.gdshader")
				mat.set_shader_parameter("gear_tint",base.albedo_color)
				# Цвет древка, обмотки и наконечника копья записан в вершинах GLB.
				mat.set_shader_parameter("gear_vertex_color",base.vertex_color_use_as_albedo)
				mat.set_shader_parameter("gear_vertex_srgb",base.vertex_color_is_srgb)
				mat.set_shader_parameter("metal_start",float(STEEL_FROM.get(key,3.)))
				mat.set_shader_parameter("gear_iron",steel)
				mat.set_shader_parameter("gear_board",key=="shield")
				mat.set_shader_parameter("gear_hide",key in ["quiver","reed_quiver","Hide","sword","falchion","hunter","thrower"])
				mat.set_shader_parameter("gear_shaft",key in ["Wood","bow","shortbow","heavy_axe","axe","war_hammer","war_pick","spear"])
				if gear_plate:
					var atlas:=base.albedo_texture
					if not atlas.has_mipmaps():
						var img:=atlas.get_image()
						if img.is_compressed(): img.decompress()
						img.generate_mipmaps()
						atlas=ImageTexture.create_from_image(img)
					mat.set_shader_parameter("gear_plate",atlas)
				mat.next_pass=base.next_pass
				cache[id]=weakref(mat)
			mounted.append(mat)
			if part.material_override == base:
				part.material_override = mat
			else:
				part.set_surface_override_material(i,mat)
	holder.set_meta(&"burin_stock",mounted)
