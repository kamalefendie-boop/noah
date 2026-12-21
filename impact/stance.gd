extends RefCounted
## Только участники боя. Положение на сетке задаёт WorldView.
const STOCK: AnimationLibrary = preload("res://assets/anim/reserve/mixamo.res")
const SHIELD: String = "lite_sword_and_shield_pack_sword_and_shield_"
const BOW: String = "pro_longbow_pack_standing_"
const BLOCK: String = SHIELD + "block_2"
const BOW_BLOCK: String = BOW + "block"
static var _lib: AnimationLibrary

static func library() -> AnimationLibrary:
	if _lib != null:
		return _lib
	_lib = AnimationLibrary.new()
	for name: String in [BLOCK, BOW_BLOCK, BOW + "melee_punch"]:
		var anim: Animation = STOCK.get_animation(name).duplicate() as Animation
		anim.loop_mode = Animation.LOOP_NONE
		var hips: int = anim.find_track("%GeneralSkeleton:Hips", Animation.TYPE_POSITION_3D)
		if hips >= 0 and anim.track_get_key_count(hips) > 1:
			var first: float = anim.track_get_key_time(hips, 0)
			var last: float = anim.track_get_key_time(hips, anim.track_get_key_count(hips)-1)
			var drift: Vector3 = anim.position_track_interpolate(hips, last) - anim.position_track_interpolate(hips, first)
			drift.y = 0.
			for i: int in anim.track_get_key_count(hips):
				var point: Vector3 = anim.track_get_key_value(hips, i)
				anim.track_set_key_value(hips, i, point - drift * (inverse_lerp(first, last, anim.track_get_key_time(hips, i))))
		_lib.add_animation(name, anim)
	return _lib


static func install(mixer: AnimationPlayer) -> void:
	if not mixer.has_animation_library(&"arms"):
		mixer.add_animation_library(&"arms", library())
