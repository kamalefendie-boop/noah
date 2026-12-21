extends Node3D
## Неподвижный слепок в позе ожидания. В списки целей и преград не входит.
const GHOST: Shader = preload("res://shaders/walk_ghost.gdshader")


func build(figure: NoahFigure) -> void:
	hide()
	if figure._noah_anim == null:
		return
	var model: Node3D = (load(NoahFigure.NOAH_MODEL) as PackedScene).instantiate()
	add_child(model)
	model.rotation.y = NoahFigure.NOAH_MODEL_YAW
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = GHOST
	mat.render_priority = 6
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		mesh.material_override = mat
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pose: AnimationPlayer = AnimationPlayer.new()
	model.add_child(pose)
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(NoahFigure.ANIM_IDLE, figure._noah_anim.get_animation(NoahFigure.ANIM_IDLE))
	pose.add_animation_library(&"", library)
	pose.play(NoahFigure.ANIM_IDLE)
	pose.advance(0.0)
	pose.pause()


func preview(move: Dictionary) -> void:
	visible = not move.is_empty() and get_child_count() > 0
	if not visible:
		return
	position = WorldView.cell_center(move.steps.back())
	var d: Vector2i = WorldState.DIRS[move.heading]
	look_at(position + Vector3(d.x, 0, d.y), Vector3.UP, true)
