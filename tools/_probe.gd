extends SceneTree
## Осмотр без графики: насколько анимации общей библиотеки гнут пальцы относительно покоя скелета
## Ноя (у модели пальцы срослись — WorldView.NOAH_FINGERS_FUSED). Запуск:
## godot_console --headless -s res://tools/_probe.gd


func _initialize() -> void:
	var model: Node3D = (load("res://assets/characters/noah/noah_rigged.glb") as PackedScene).instantiate()
	var sk: Skeleton3D = model.find_child("GeneralSkeleton", true, false)
	var lib: AnimationLibrary = load("res://assets/anim/humanoid/humanoid.tres")
	for an: StringName in lib.get_animation_list():
		var anim: Animation = lib.get_animation(an)
		var worst: float = 0.0
		var worst_bone: String = ""
		var spread: float = 0.0
		for t: int in range(anim.get_track_count()):
			if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
				continue
			var bone: String = str(anim.track_get_path(t).get_subname(0))
			if not (bone.contains("Index") or bone.contains("Middle") or bone.contains("Ring") or bone.contains("Little") or bone.contains("Thumb")):
				continue
			var i: int = sk.find_bone(bone)
			if i < 0:
				continue
			var rest: Quaternion = sk.get_bone_rest(i).basis.get_rotation_quaternion()
			for k: int in range(anim.track_get_key_count(t)):
				var q: Quaternion = anim.track_get_key_value(t, k)
				var d: Quaternion = rest.inverse() * q
				var ang: float = rad_to_deg(2.0 * acos(clampf(absf(d.w), 0.0, 1.0)))
				if ang > worst:
					worst = ang
					worst_bone = bone
				if bone.ends_with("Proximal") and not bone.contains("Thumb"):
					# Разведение — поворот вокруг оси, перпендикулярной ладони (локальная Z кости профиля).
					var e: Vector3 = d.get_euler()
					spread = maxf(spread, absf(rad_to_deg(e.z)))
		print("%s: пальцы от покоя до %.0f° (%s), разведение до %.0f°" % [an, worst, worst_bone, spread])
	model.free()
	quit(0)
