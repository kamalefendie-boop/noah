extends GutTest
## Эффекты тушью (#179): атласы и описание проверяются, вариант — от ключа, без графики эффектов нет.


func test_data_and_atlases() -> void:
	assert_eq(InkFx.check(), [] as Array[String])


func test_frames_match_the_atlas_width() -> void:
	assert_eq(InkFx.frames_of("fx_blood_splash_a"), 8)
	assert_eq(InkFx.frames_of("fx_blood_pool_a"), 6)
	assert_eq(InkFx.frames_of("fx_oil_puddle_a"), 1)


func test_variant_is_deterministic() -> void:
	var a: int = InkFx.pick("blood_splash", "combat:3:hit:2")
	assert_eq(InkFx.pick("blood_splash", "combat:3:hit:2"), a, "тот же ключ — тот же вариант")
	assert_between(a, 0, 2)
	var seen: Dictionary = {}
	for i: int in range(30):
		seen[InkFx.pick("blood_splash", "k%d" % i)] = true
	assert_eq(seen.size(), 3, "все три варианта встречаются")
	assert_eq(InkFx.pick("blunt_hit", "x"), 0, "один вариант")


func test_headless_shows_nothing() -> void:
	var root: Node3D = Node3D.new()
	add_child_autofree(root)
	assert_false(InkFx.can_show())
	assert_null(InkFx.fly(root, "blood_splash", Vector3.ZERO, Vector3.RIGHT, "k"))
	assert_null(InkFx.ground(root, "blood_pool", Vector3.ZERO, "k"))
	assert_eq(root.get_child_count(), 0)


func test_bad_data_is_reported() -> void:
	var d: Dictionary = ArcData.load_json(InkFx.FILE)
	d["effects"]["bad"] = {"files": ["fx_nothing"], "kind": "flying", "color": "green"}
	ArcData.overlay[InkFx.FILE] = d
	assert_eq(InkFx.check().size(), 3)
	ArcData.overlay.erase(InkFx.FILE)
	InkFx.check()
