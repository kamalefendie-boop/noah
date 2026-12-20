extends RefCounted
## Отдельные поверхности печатных моделей. Не меняем материалы импортированных GLB.
const STEEL_FROM: Dictionary={"sword":.135,"falchion":.118,"hunter":.092,"thrower":.081,"heavy_axe":.489,"axe":.34,"spear":1.055,"war_pick":.379,"war_hammer":.345}
static var cache: Dictionary={}

static func install(model: Node3D) -> void:
	var gear:=model.find_child("Equipment",true,false)
	if gear==null or gear.has_meta(&"burin_stock"): return
	# Все поверхности живут до освобождения дочерних MeshInstance3D.
	var mounted: Array[Material]=[]
	for part: MeshInstance3D in gear.find_children("*","MeshInstance3D",true,false):
		if not part.mesh: continue
		for i: int in part.mesh.get_surface_count():
			var base:=part.get_active_material(i) as StandardMaterial3D
			if not base: continue
			var key:=base.resource_name.trim_suffix(" | engraving")
			var steel:=key in ["Steel","Honed steel"]
			var gear_plate:=base.resource_name.ends_with(" | engraving") and base.albedo_texture!=null
			if not steel and not gear_plate and key not in ["Wood","Hide"]: continue
			var id:=base.get_instance_id()
			var mat: ShaderMaterial=cache[id].get_ref() if cache.has(id) else null
			if mat==null:
				mat=ShaderMaterial.new()
				mat.shader=preload("res://burin/gear.gdshader")
				mat.set_shader_parameter("gear_tint",base.albedo_color)
				mat.set_shader_parameter("metal_start",float(STEEL_FROM.get(key,3.)))
				mat.set_shader_parameter("gear_iron",steel)
				mat.set_shader_parameter("gear_board",key=="shield")
				mat.set_shader_parameter("gear_hide",key in ["quiver","reed_quiver","Hide"])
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
			part.set_surface_override_material(i,mat)
	gear.set_meta(&"burin_stock",mounted)
