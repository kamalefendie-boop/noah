extends SceneTree
## Самостоятельная съёмка объёмных каркасов. Из игры не вызывается.
const Atlas = preload("res://scenes/levels/forest/atlas.gd")
const Frame = preload("res://scenes/levels/forest/frame.gd")
var camera: Camera3D
var holder: Node3D


func _initialize() -> void:
	call_deferred("_shoot")


func _shoot() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var viewport := SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.own_world_3d = true
	root.add_child(viewport)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.rotation_degrees = Atlas.VIEW
	camera.position = camera.basis.z*55.
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.WHITE
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = .84
	camera.environment = env
	viewport.add_child(camera)
	var sun := DirectionalLight3D.new()
	viewport.add_child(sun)
	sun.look_at(Vector3(1.,-1.25,-.11),Vector3.UP)
	for sheet: int in Atlas.SHEETS.size():
		var size: Vector2 = Atlas.SIZES[sheet]
		viewport.size = Vector2i(size*Atlas.PPM)
		camera.size = size.y
		holder = Node3D.new()
		viewport.add_child(holder)
		for id: int in Atlas.HEIGHTS.size():
			if Atlas.sheet(id)!=sheet:
				continue
			var part := MeshInstance3D.new()
			var mat := StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo = true
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.roughness = 1.
			part.mesh = Frame.new().build(id)
			part.material_override = mat
			var offset: Vector2 = Atlas.anchor(id)-size*.5
			part.position = camera.basis.x*offset.x-camera.basis.y*offset.y
			holder.add_child(part)
		for i: int in 5:
			await RenderingServer.frame_post_draw
		var img: Image = viewport.get_texture().get_image()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://forest"))
		var path: String = "user://forest/"+Atlas.SHEETS[sheet]
		print(path," ",img.get_size()," ",img.save_png(path+".png"))
		img.resize(768,roundi(size.y*768/size.x),Image.INTERPOLATE_LANCZOS)
		img.save_jpg(path+".jpg",.96)
		holder.queue_free()
	quit()
