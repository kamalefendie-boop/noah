extends GutTest
## Пробная сцена «гибрид» собирается и палатка устроена как задумано.


func test_hybrid_scene_builds() -> void:
	var scene: Node = load("res://scenes/proto/hybrid_test.tscn").instantiate()
	add_child_autofree(scene)
	await wait_process_frames(2)
	var grid: AStarGrid2D = scene.get("_grid")
	assert_false(grid.is_point_solid(TentLayout.DOOR), "вход открыт")
	assert_true(grid.is_point_solid(Vector2i(8, 8)), "западная стена — сплошная")
	assert_true(TentLayout.inside(Vector2i(12, 8)))
	assert_false(TentLayout.inside(TentLayout.DOOR), "на пороге — ещё снаружи")


func test_bake_projection_frames_the_tent() -> void:
	var vp: Projection = TentLayout.bake_view_projection()
	var clip: Vector4 = vp * Vector4(TentLayout.BAKE_TARGET.x, TentLayout.BAKE_TARGET.y, TentLayout.BAKE_TARGET.z, 1.0)
	assert_almost_eq(clip.x / clip.w, 0.0, 0.001, "центр кадра — точка, куда смотрит камера")
	assert_almost_eq(clip.y / clip.w, 0.0, 0.001)
