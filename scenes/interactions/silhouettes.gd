extends TextureRect
## В отдельный мир передаются только ссылки на уже загруженные меши и скелеты.
## Материалы, слои, тени и наведение основной сцены не затрагиваются.
var _mask: SubViewport
var _eye: Camera3D
var _styles: Array[StandardMaterial3D] = []
var _hearth: Array[ShaderMaterial] = []
var _copies: Dictionary = {}
var _used: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if DisplayServer.get_name() == "headless":
		return
	_mask = SubViewport.new()
	_mask.world_3d = World3D.new()
	_mask.transparent_bg = true
	_mask.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_mask)
	_eye = Camera3D.new()
	_mask.add_child(_eye)
	texture = _mask.get_texture()
	var edge := ShaderMaterial.new()
	edge.shader = preload("edge.gdshader")
	material = edge
	for tint: Color in [Color.RED, Color.GREEN, Color.BLUE, Color.WHITE, Color(1., .32, 0.)]:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = tint
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_styles.append(mat)
		var fire := ShaderMaterial.new()
		fire.shader = preload("hearth_mask.gdshader")
		fire.set_shader_parameter("tint", tint)
		_hearth.append(fire)


func begin(cam: Camera3D) -> void:
	_used.clear()
	if not _mask or not cam:
		return
	size = get_viewport_rect().size
	var pixels := Vector2i(size)
	if _mask.size != pixels:
		_mask.size = pixels
	_eye.keep_aspect = cam.keep_aspect
	_eye.set_orthogonal(cam.size, cam.near, cam.far)
	_eye.global_transform = cam.get_camera_transform()


func trace(part: MeshInstance3D, style: int, hearth: bool) -> void:
	if not _mask or part.mesh == null or not part.is_visible_in_tree() or part.layers == 0:
		return
	if part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or part.transparency > .65:
		return
	var key := part.get_instance_id()
	var rid: RID
	if not _copies.has(key):
		rid = RenderingServer.instance_create2(part.mesh.get_rid(), _mask.world_3d.scenario)
		RenderingServer.instance_geometry_set_cast_shadows_setting(rid, RenderingServer.SHADOW_CASTING_SETTING_OFF)
		_copies[key] = rid
		var skin := part.get_skin_reference()
		if skin:
			RenderingServer.instance_attach_skeleton(rid, skin.get_skeleton())
	else:
		rid = _copies[key]
	var mask: Material = _styles[style]
	if hearth:
		mask = _hearth[style]
	RenderingServer.instance_geometry_set_material_override(rid, mask.get_rid())
	RenderingServer.instance_set_transform(rid, part.global_transform)
	_used[key] = true


func finish() -> void:
	for key: int in _copies.keys():
		if not _used.has(key):
			RenderingServer.free_rid(_copies[key])
			_copies.erase(key)
	visible = not _used.is_empty()
	if _mask:
		_mask.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED


func _exit_tree() -> void:
	for rid: RID in _copies.values():
		RenderingServer.free_rid(rid)
	_copies.clear()
