@tool
extends RefCounted

static var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://auto84/approved.json"))

static func reduce_map(t:Texture2D, limit:int, normal:bool=false) -> Texture2D:
	if not t:return null
	if maxi(t.get_width(),t.get_height())<=limit and t.has_mipmaps():return t
	var im:=t.get_image()
	if im==null or (im.is_compressed() and im.decompress()!=OK):return t
	if maxi(im.get_width(),im.get_height())<=limit and im.has_mipmaps():return t
	im.clear_mipmaps()
	while maxi(im.get_width(),im.get_height())>limit:
		im.resize(maxi(1,im.get_width()/2),maxi(1,im.get_height()/2),Image.INTERPOLATE_BILINEAR)
	im.generate_mipmaps(normal)
	var result:=ImageTexture.create_from_image(im)
	result.resource_name=t.resource_name
	return result

## В публичной версии работают стандартные материалы. Сохраняем рельеф, ORM и настройки освещения.
static func prepare(part: MeshInstance3D, _key: String) -> void:
	for i: int in part.mesh.get_surface_count():
		var base := part.mesh.surface_get_material(i) as BaseMaterial3D
		if not base:
			continue
		var limit := 1024 if i == 0 else 512
		base.albedo_texture = reduce_map(base.albedo_texture, limit)
		base.normal_texture = reduce_map(base.normal_texture, limit, true)
		var channels: Dictionary = {}
		for slot: StringName in [&"roughness_texture", &"metallic_texture", &"ao_texture"]:
			var tex := base.get(slot) as Texture2D
			if tex == null:
				continue
			if not channels.has(tex):
				channels[tex] = reduce_map(tex, limit)
			base.set(slot, channels[tex])
