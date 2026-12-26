extends SceneTree
var shots: int = 0
func _initialize() -> void:
	root.add_child((load("res://scenes/draft.tscn") as PackedScene).instantiate())
	go.call_deferred()
func snap(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://shots/smk_%s.png" % n)
	RenderingServer.render_loop_enabled = false
	print("SHOT ", n, " ", Time.get_ticks_msec())
func go() -> void:
	RenderingServer.render_loop_enabled = false
	for i: int in 20: await process_frame
	var W: Node = root.get_node("World")
	var S: Node = root.get_node("WorldState")
	var C: Node = root.get_node("Clock")
	var Snap: Variant = load("res://core/snapshots.gd")
	S.call("restore", Snap.call("for_point", "rp0"))
	root.get_node("Recorder").call("start_life")
	C.set("paused", true)
	var g: int = int(C.call("time_to_step", 1, 20, 13))
	while int(S.get("step")) < g: W.call("step")
	W.call("apply", "wake")
	S.set("noah_woke_at", S.get("step")); S.set("noah_fed_at", S.get("step"))
	S.set("noah_x", 69); S.set("noah_y", 92)
	for i: int in 6: await process_frame
	for l: Node in root.find_children("*", "Light3D", true, false): (l as Light3D).shadow_enabled = false
	C.set("paused", false)
	for f: Node in root.find_children("*", "", true, false):
		if f.get_script() != null and str(f.get_script().resource_path).ends_with("ink_fx.gd") and f._mat != null: print("FX ", f.get_path(), " ", f.global_position, " ", f.is_visible_in_tree(), " ", f._mat.get_shader_parameter("size"), f._mat.get_shader_parameter("tint"), f._frames)
	for i: int in 12: await process_frame
	await snap("1order")
	W.call("submit", "move:67,91")
	for i: int in 70: await process_frame
	await snap("2pots")
	W.call("submit", "action:take_smudge")
	for i: int in 30: await process_frame
	W.call("submit", "move:78,84")
	for i: int in 400:
		await process_frame
		if bool(W.call("check", "flag:smudge_broke")): break
	print("клетка ", S.get("noah_x"), ",", S.get("noah_y"))
	for k: int in 5:
		for i: int in 8: await process_frame
		await snap("3smoke%d" % k)
	for i: int in 30: await process_frame
	await snap("4after")
	quit()
