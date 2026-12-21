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


func test_radial_lamp_keeps_world_light() -> void:
	var before := WorldState.fingerprint()
	assert_almost_eq(StealthOverlay.lamp_strength(0.,3.,7.), 2., .001)
	assert_almost_eq(StealthOverlay.lamp_strength(8.,3.,7.), 0., .001)
	assert_gt(StealthOverlay.lamp_strength(3.,3.,7.), StealthOverlay.lamp_strength(Vector2(3,3).length(),3.,7.))
	var last := 2.0
	for i: int in 85:
		var value := StealthOverlay.lamp_strength(float(i) * .1, 3., 7.)
		assert_true(value <= last)
		last = value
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
