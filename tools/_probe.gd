extends SceneTree


func _initialize() -> void:
	print("display: ", DisplayServer.get_name())
	print("driver: ", RenderingServer.get_current_rendering_driver_name())
	print("method: ", RenderingServer.get_current_rendering_method())
	print("version: ", Engine.get_version_info()["string"])
	for p: Dictionary in ClassDB.class_get_method_list("SkeletonModifier3D", true):
		print("  m ", p["name"], " flags=", p["flags"])
	var lib: AnimationLibrary = load("res://assets/anim/humanoid/humanoid.tres")
	for n: StringName in lib.get_animation_list():
		var a: Animation = lib.get_animation(n)
		print(n, " len=", a.length, " loop=", a.loop_mode)
	print("lowpass: ", ClassDB.class_exists("AudioEffectLowPassFilter"), " bus0=", AudioServer.get_bus_name(0))
	var scene: PackedScene = load("res://assets/characters/noah/noah_rigged.glb")
	var model: Node3D = scene.instantiate()
	var sk: Skeleton3D = model.find_child("GeneralSkeleton", true, false)
	for b: String in ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"]:
		var i: int = sk.find_bone(b)
		print(b, " idx ", i, " rest basis ", sk.get_bone_rest(i).basis.get_euler() if i >= 0 else Vector3.ZERO)
	model.free()
	quit(0)
