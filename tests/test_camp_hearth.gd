extends GutTest

const Hearth = preload("res://wash/hearth.gd")
const Prop = preload("res://scenes/levels/camp/prop.gd")


func test_both_fires_use_separate_volumetric_meshes() -> void:
	var counts: Array[int] = []
	for size_flag: bool in [false, true]:
		var fire := Hearth.new()
		add_child_autofree(fire)
		fire.small = size_flag
		fire._build_fire()
		var piece := fire.get_child(0) as MeshInstance3D
		assert_eq(fire.fire.shader, Hearth.FLAME)
		assert_eq(piece.material_override, fire.fire)
		assert_gt(fire.fire.render_priority, Hearth.GROUND)
		counts.append(piece.mesh.surface_get_array_len(0))
	assert_gt(counts[0], counts[1])
	assert_gt(counts[1], 100)


func test_logs_block_and_axe_have_separate_paint_anchors() -> void:
	var wood := Prop.new()
	add_child_autofree(wood)
	wood.build({"id":"woodpile", "height":.9, "size":[2.,1.3]}, Vector3.ZERO, Vector3.BACK)
	var groups := {"logs":0, "block":0, "axe":0}
	for part: Node in wood.get_children():
		if part is MeshInstance3D:
			groups[part.get_meta(&"wood_part", "logs")] += 1
	assert_gt(groups.logs, 0)
	assert_gt(groups.block, 1)
	assert_eq(groups.axe, 2)
