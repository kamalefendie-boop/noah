extends "res://tools/_smk_base.gd"
var n: int = 0
func shoot(frames: int) -> void:
	for i: int in frames:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("user://film/%04d.jpg" % n, 0.92)
		n += 1
		await process_frame
func go() -> void:
	RenderingServer.render_loop_enabled = false
	for i: int in 20: await process_frame
	var W: Node = root.get_node("World"); var S: Node = root.get_node("WorldState"); var C: Node = root.get_node("Clock")
	S.call("restore", load("res://core/snapshots.gd").call("for_point", "rp0"))
	root.get_node("Recorder").call("start_life")
	C.set("paused", true)
	S.set("noah_x", 45); S.set("noah_y", 66)
	var g: int = int(C.call("time_to_step", 1, 20, 12))
	while int(S.get("step")) < g: W.call("step")
	W.call("apply", "wake")
	S.set("noah_woke_at", S.get("step")); S.set("noah_fed_at", S.get("step"))
	S.set("noah_x", 69); S.set("noah_y", 92)
	C.set("paused", true)
	root.warp_mouse(Vector2(930, 300))
	for i: int in 8: await process_frame
	C.set("paused", true)
	for l: Node in root.find_children("*", "Light3D", true, false): (l as Light3D).shadow_enabled = false
	C.set("paused", false)
	RenderingServer.render_loop_enabled = true
	await process_frame
	await shoot(50)
	print("ПРИКАЗ ", W.call("check", "flag:smudge_asked"), " ", S.get("step"))
	W.call("submit", "move:67,91")
	await shoot(30)
	W.call("submit", "action:take_smudge")
	await shoot(22)
	W.call("submit", "move:78,84")
	for i: int in 60:
		await shoot(1)
		if bool(W.call("check", "flag:smudge_broke")): break
	print("BROKE кадр ", n, " ", S.get("noah_x"), ",", S.get("noah_y"))
	await shoot(118)
	W.call("submit", "move:67,91")
	await shoot(30)
	W.call("submit", "action:take_smudge")
	await shoot(24)
	print("КОНЕЦ ", n, " ", S.get("items"))
	quit()
