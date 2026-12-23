extends GutTest
## Портрет в очереди подсвечивает своего бойца (#569): свои, чужие и сам Ной; невиденного не выдаём.
var _screen: SubViewport
var _arena: Node


func before_each() -> void:
	TestKit.reset(12345, true)
	_screen = SubViewport.new()
	_screen.size = Vector2i(1280, 720)
	_screen.own_world_3d = true
	add_child(_screen)
	_arena = (load("res://scenes/arena/arena.tscn") as PackedScene).instantiate()
	_screen.add_child(_arena)
	await get_tree().process_frame
	_arena.call("play", "chief")
	for i: int in range(6):
		await get_tree().process_frame


func after_each() -> void:
	_screen.free()
	Engine.time_scale = 1.0
	Combat.no_quiet = false
	TestKit.reset()


func _move(at: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	_screen.push_input(motion)
	await get_tree().process_frame
	await get_tree().process_frame


func _slot(uid: String) -> Control:
	var portraits: Control = (_arena.get("_hud") as Hud).turn_strip.portraits
	for k: int in portraits.call("shown"):
		var fighter: Control = portraits.call("slot", k)
		if str(fighter.get("fighter_id")) == uid:
			return fighter
	return null


func test_hovering_a_portrait_lights_its_fighter() -> void:
	var view: WorldView = _arena.get("_view")
	var glow: FighterGlow = _arena.get("glow")
	var tried: int = 0
	for uid: String in ["horst", "a_m1", Combat.NOAH]:
		var slot: Control = _slot(uid)
		if slot == null:
			continue
		tried += 1
		await _move(slot.get_global_rect().get_center())
		assert_eq(glow.lit, WorldView.Motion.entry(view, uid)["node"], uid)
		assert_gt(glow.count(), 0, uid)
	assert_gt(tried, 1)
	await _move(Vector2(640, 420))
	assert_null(glow.lit, "курсор ушёл — погасло")
	assert_eq(glow.count(), 0)


func test_overlay_returns_and_unseen_stay_hidden() -> void:
	var view: WorldView = _arena.get("_view")
	var glow: FighterGlow = FighterGlow.new()
	var before: Dictionary = {}
	for part: Node in view.noah.find_children("*", "MeshInstance3D", true, false):
		before[part] = (part as MeshInstance3D).material_overlay
	glow.light(view.noah)
	glow.clear()
	for part: Node in before:
		assert_eq((part as MeshInstance3D).material_overlay, before[part])
	var hidden: String = ""
	for uid: String in view._units:
		if not (view._units[uid]["node"] as Node3D).visible and not view.ghosts.ghost_shown(uid):
			hidden = uid
	if hidden == "":
		hidden = str(view._units.keys()[0])
		(view._units[hidden]["node"] as Node3D).hide()
		view.ghosts.forget(hidden)
	assert_null(FighterGlow.body_of(view, hidden))
	assert_null(FighterGlow.body_of(view, ""))


func test_panel_uses_the_whole_width() -> void:
	var hud: Hud = _arena.get("_hud")
	assert_gt(hud.end_turn_btn.get_global_rect().position.x, 1100.0, "конец хода — справа")
	assert_almost_eq((hud.throw_btn.get_global_rect().position.x + (_arena.get("fight_panel") as FightPanel)._things.get_global_rect().end.x) * 0.5, 640.0, 12.0)
