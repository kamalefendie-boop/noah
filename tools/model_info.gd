extends SceneTree
## Что внутри импортированной модели или анимации (glb, fbx, tscn) — без графики:
##   godot_console --headless -s res://tools/model_info.gd -- res://assets/characters/noah/noah_rigged.glb
## Печатает дерево узлов, кости скелетов, материалы и анимации с числом дорожек.
## Нужен, когда добавляешь героя или анимации: проверить имена костей после BoneMap.

const KEY_BONES: Array[String] = ["Hips", "Head", "LeftArm", "LeftUpperArm", "LeftForeArm", "LeftLowerArm",
		"LeftHand", "LeftFoot", "LeftToeBase", "LeftToes"]


func _initialize() -> void:
	var paths: PackedStringArray = OS.get_cmdline_user_args()
	if paths.is_empty():
		print("Укажи путь после «--»: res://…glb или res://…fbx")
		quit(1)
		return
	for path: String in paths:
		_dump(path)
	quit(0)


func _dump(path: String) -> void:
	print("=== ", path)
	var res: Resource = load(path)
	if res is AnimationLibrary:
		_dump_library(res as AnimationLibrary)
		return
	if not (res is PackedScene):
		print("  не сцена и не библиотека: ", res)
		return
	var scene_root: Node = (res as PackedScene).instantiate()
	_walk(scene_root, scene_root, 1)
	scene_root.free()


func _walk(scene_root: Node, node: Node, depth: int) -> void:
	var pad: String = "  ".repeat(depth)
	print("%s%s (%s) %s" % [pad, node.name, node.get_class(), scene_root.get_path_to(node)])
	if node is Node3D and not (node as Node3D).transform.is_equal_approx(Transform3D.IDENTITY):
		print("%s  трансформ: %s" % [pad, (node as Node3D).transform])
	if node is Skeleton3D:
		var sk: Skeleton3D = node
		var names: PackedStringArray = []
		for i: int in range(sk.get_bone_count()):
			names.append(sk.get_bone_name(i))
		print("%s  костей: %d, motion_scale %.3f" % [pad, sk.get_bone_count(), sk.motion_scale])
		print("%s  %s" % [pad, ", ".join(names)])
		# Где ключевые кости в покое: по ним видно позу (T или A) и куда смотрит лицо.
		for i: int in range(sk.get_bone_count()):
			var bn: String = sk.get_bone_name(i)
			for key: String in KEY_BONES:
				if bn.ends_with(key):
					print("%s  %s: %s" % [pad, bn, sk.get_bone_global_rest(i).origin])
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		if mi.mesh != null:
			for s: int in range(mi.mesh.get_surface_count()):
				var m: Material = mi.get_active_material(s)
				var info: String = str(m)
				if m is BaseMaterial3D:
					var bm: BaseMaterial3D = m
					info = "%s прозрачность=%d шероховатость=%.2f металл=%.2f" % [
							bm.get_class(), bm.transparency, bm.roughness, bm.metallic]
				print("%s  поверхность %d: %s" % [pad, s, info])
			var aabb: AABB = mi.get_aabb()
			print("%s  AABB: %s" % [pad, aabb])
	if node is AnimationPlayer:
		var ap: AnimationPlayer = node
		for lib_name: StringName in ap.get_animation_library_list():
			print("%s  библиотека «%s»" % [pad, lib_name])
			_dump_library(ap.get_animation_library(lib_name), pad + "  ")
	for ch: Node in node.get_children():
		_walk(scene_root, ch, depth + 1)


func _dump_library(lib: AnimationLibrary, pad: String = "  ") -> void:
	for anim_name: StringName in lib.get_animation_list():
		var a: Animation = lib.get_animation(anim_name)
		var tracks: PackedStringArray = []
		for t: int in range(mini(a.get_track_count(), 6)):
			tracks.append("%s[%d]" % [a.track_get_path(t), a.track_get_type(t)])
		print("%s  «%s»: %.2f с, петля %d, дорожек %d: %s…" % [pad, anim_name, a.length, a.loop_mode,
				a.get_track_count(), ", ".join(tracks)])
