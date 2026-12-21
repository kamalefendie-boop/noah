extends GutTest

const Marks = preload("res://scenes/interactions/marks.gd")
const Hearth = preload("res://wash/hearth.gd")

func before_each() -> void:
	TestKit.reset()


func test_badges_clear_names_at_all_zooms() -> void:
	for zoom: float in [7., 11., 13.]:
		var head := Vector2(640., 450. - 1.8 * 900. / zoom)
		var title := Rect2(head - Vector2(43., 37.), Vector2(86., 30.))
		var busy: Array[Rect2] = [title, Rect2(head - Vector2(30., 0.), Vector2(60., 142.))]
		for side: float in [24., 32.]:
			var ideal := Rect2(head - Vector2(side, side), Vector2(side * 2., side))
			var row := Marks.badge_box(Rect2(0, 0, 1600, 900), ideal, busy)
			assert_eq(row.size, ideal.size)
			assert_false(row.intersects(title.grow(3.0)))
			assert_true(row.end.y < title.position.y)
			assert_eq(busy.size(), 2)


func test_crowd_and_top_edge() -> void:
	var busy: Array[Rect2] = [Rect2(320., 8., 112., 32.), Rect2(360., 46., 64., 93.)]
	var window := Rect2(0.,0.,800.,600.)
	var row := Marks.badge_box(window, Rect2(344., 8., 64., 32.), busy)
	assert_true(window.encloses(row))
	for blocked: Rect2 in busy:
		assert_false(row.intersects(blocked.grow(3.)))


func test_painted_night_does_not_draw_detection_cells() -> void:
	var before := WorldState.fingerprint()
	var tint := StealthOverlay.night_tint(Vector2i(16, 16), true)
	for y in 16:
		for x in 16:
			assert_eq(tint.get_pixel(x, y).to_rgba32(), StealthOverlay.NIGHT[Senses.DARK].to_rgba32())
	assert_eq(before, WorldState.fingerprint())


func test_fire_uses_two_sets_of_real_tongues() -> void:
	for jets: Array in [Hearth.BIG, Hearth.LITTLE]:
		assert_gt(jets.size(), 1)
		for jet: Vector4 in jets:
			assert_gt(jet.w, jet.z)

func test_person_hint_is_actions_only() -> void:
	var targets := preload("res://scenes/interactions/targets.gd").new()
	targets.refresh_commands()
	var count := 0
	for key: String in targets.ids:
		if not key.begins_with("npc:") or not targets.has_target(key):
			continue
		var text: String = targets.describe(key, true).tip
		assert_false(text.is_empty())
		assert_false(text.begins_with("\n"))
		assert_ne(text.get_slice("\n", 0), ArcData.npc_name(key.get_slice(":", 1)))
		count += 1
	assert_gt(count, 0)
	assert_true(str(targets.describe("object:wine_barrel", true).tip).begins_with(Actions.object_labels.wine_barrel))

func test_only_one_sign_and_each_action_separate() -> void:
	var targets := preload("res://scenes/interactions/targets.gd").new()
	targets.refresh_commands()
	for key: String in targets.ids:
		if not targets.has_target(key): continue
		var info := targets.describe(key, true)
		assert_true(info.rows.size() > 0)
		var primary := Marks.primary(info)
		assert_true(primary == "" or primary in info.icons)
		if info.active.has("say"): assert_eq(primary, "say")
		assert_true(targets.describe(key,false).rows.is_empty())

func test_fire_highlights_keep_midtones_and_noon_palette() -> void:
	var scene := Node3D.new()
	add_child_autofree(scene)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	scene.add_child(sky)
	var lighting := preload("res://scenes/levels/story_camp.gd").new()
	lighting.bind(scene)
	var saved := WorldState.step
	WorldState.step = Clock.time_to_step(2, 23, 0)
	lighting.update()
	var night := lighting.daylight.sample(23. / 24.)
	assert_almost_eq(lighting.tint.sample(.5).r, night.r*.5, .001)
	assert_gt(lighting.tint.sample(1.).r, night.r+.20)
	WorldState.step = Clock.time_to_step(2, 12, 0)
	lighting.update()
	for value: float in [0., .45, .64, .92, 1.]:
		assert_true(lighting.tint.sample(value).is_equal_approx(Color(value,value,value)))
	WorldState.step = saved
