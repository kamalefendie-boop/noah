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


func test_woodpile_keeps_the_axe_on_the_block_and_out_of_the_path() -> void:
	var wood := Prop.new()
	add_child_autofree(wood)
	wood.build({"id":"woodpile", "height":.9, "size":[2.,1.3]}, Vector3.ZERO, Vector3.BACK)
	var groups := {"logs":0, "block":0, "axe":0}
	var layout := preload("res://scenes/levels/camp_grid.gd").new()
	var center: Vector2 = layout.anchors["woodpile"]
	var handles := 0
	for part: Node in wood.get_children():
		if not part is MeshInstance3D:
			continue
		var group: String = part.get_meta(&"wood_part", "logs")
		groups[group] += 1
		if part.mesh is QuadMesh:
			continue
		var bounds: AABB = part.transform * part.get_aabb()
		for i: int in 8:
			var corner := bounds.get_endpoint(i)
			var cell := Vector2i(center + Vector2(corner.x, corner.z))
			assert_eq(layout.footprint.get(cell), "woodpile", group + " выходит на дорожку")
		if group == "axe" and bounds.size.x > .5:
			handles += 1
			# На рисунке рукоять идёт от лезвия вправо, свободный конец перед дровами.
			assert_almost_eq(bounds.position.x, Prop.CHOPPING_BLOCK.x, .05)
			assert_gt(bounds.end.x, Prop.CHOPPING_BLOCK.x + .60)
			assert_gt(bounds.position.y, .54)
	assert_eq(handles, 1)
	assert_gt(groups.logs, 0)
	assert_gt(groups.block, 1)
	assert_eq(groups.axe, 2)


func test_foreshortened_fire_still_clears_the_logs() -> void:
	var elevation := deg_to_rad(50.)
	for jets: Array in [Hearth.BIG, Hearth.LITTLE]:
		var tallest := 0.
		var foreground := 0.
		for jet: Vector4 in jets:
			var projected := jet.w * cos(elevation)
			tallest = maxf(tallest, projected)
			if jet.x + jet.y > .18:
				foreground = maxf(foreground, projected)
		assert_gt(tallest, foreground + .12)
		assert_gt(tallest, .36)
		assert_lt(tallest, .80)


func test_light_and_coals_breathe_at_the_same_rate() -> void:
	for i: int in 60:
		var t := float(i) / 5.
		var low := Hearth.fire_beat(t, 0.)
		var high := Hearth.fire_beat(t, 1.)
		assert_between(low, .75, .95)
		assert_between(high, 1., 1.25)
		assert_gt(high, low)


func test_outline_does_not_cross_flame() -> void:
	var marks := preload("res://scenes/interactions/marks.gd")
	var stone := MeshInstance3D.new()
	var log_part := MeshInstance3D.new()
	add_child_autofree(stone)
	add_child_autofree(log_part)
	stone.name = "rubble2"
	log_part.name = "bark4"
	assert_eq(marks.hearth_edges([stone, log_part]), [stone])
	assert_eq(marks.hearth_edges([log_part]), [log_part])


func test_lamp_keeps_daylight_and_decreases_with_wet_coals() -> void:
	assert_almost_eq(Hearth.light_power(false, 0., 1., 1.), 2.2, .001)
	assert_almost_eq(Hearth.light_power(true, 0., 1., 1.), 1.68, .001)
	for small: bool in [true, false]:
		var high := Hearth.light_power(small, 1., 1., 1.)
		assert_gt(high, Hearth.light_power(small, 0., 1., 1.))
		assert_lt(high, 3.65 if small else 5.85)
		assert_almost_eq(Hearth.light_power(small, 1., 1., .25), high * .25, .001)
		assert_eq(Hearth.light_power(small, 1., 1., 0.), 0.)
