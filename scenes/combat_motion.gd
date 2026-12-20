extends RefCounted
## Один отрезок показа. Расчёт шага, попадания и урона уже выполнен в Combat.
const Gear = preload("res://scenes/cast_equipment.gd")
const STOCK: AnimationLibrary = preload("res://assets/anim/reserve/mixamo.res")
const AXE: String = "pro_melee_axe_pack_standing_"
const BOW: String = "pro_longbow_pack_standing_"
const SWORD: String = "lite_sword_and_shield_pack_sword_and_shield_attack_4"
const SHOT: String = "shooting_arrow"
const SPEAR: String = "bayonet_stab"
const SLASH: String = AXE + "melee_attack_horizontal"
const CHOP: String = AXE + "melee_attack_downward"
const FRONT: String = BOW + "react_small_from_front"
const BLOCK: String = AXE + "block_react_large"
const LEFT: String = AXE + "react_large_from_left"
const RIGHT: String = AXE + "react_large_from_right"
const DODGE: String = BOW + "dodge_backward"
const GUARD: String = AXE + "idle"
const BOW_GUARD: String = BOW + "idle_01"
const GUT: String = AXE + "react_large_gut"
const EVADE_LEFT: String = BOW + "dodge_left"
const EVADE_RIGHT: String = BOW + "dodge_right"
const STAB: String = "knife_thrust"
const CUT: String = "knife_cut"
const EVADE_LEAD: float = 0.24
## Доля клипа до выноса правой кисти, для лука — до выпуска тетивы.
const CONTACT: Dictionary = {SWORD: 0.50, SPEAR: 0.38, SLASH: 0.39, CHOP: 0.36}
static var _library: AnimationLibrary
var event: Dictionary = {}
var elapsed: float = 0.0
var duration: float = 0.0
var contact: float = 0.0
var cue: float = -1.0
var landed: bool = false
var start: Vector3
var finish: Vector3
var yaw: float
var goal: float
var attacker: Node3D
var victim: Node3D
var bow: Gear
var clip: String = ""
var hit_weapon: String = ""


static func library() -> AnimationLibrary:
	if _library == null:
		_library = AnimationLibrary.new()
		for name: String in [SWORD, SPEAR, SLASH, CHOP, SHOT, FRONT, BLOCK, LEFT, RIGHT, DODGE,
				GUARD, BOW_GUARD, GUT, EVADE_LEFT, EVADE_RIGHT]:
			var anim: Animation = STOCK.get_animation(name).duplicate() as Animation
			anim.loop_mode = Animation.LOOP_LINEAR if name in [GUARD, BOW_GUARD] else Animation.LOOP_NONE
			if name in [EVADE_LEFT, EVADE_RIGHT]:
				_sidestep(anim, 1.0 if name == EVADE_LEFT else -1.0)
			# Уклонение в исходнике уносит персонажа на две клетки назад.
			if name == DODGE:
				var hips: int = anim.find_track("%GeneralSkeleton:Hips", Animation.TYPE_POSITION_3D)
				if hips >= 0:
					for i: int in anim.track_get_key_count(hips):
						var p: Vector3 = anim.track_get_key_value(hips, i)
						anim.track_set_key_value(hips, i, Vector3(0, p.y, 0))
			_library.add_animation(name, anim)
		_library.add_animation(STAB, _knife_attack(false))
		_library.add_animation(CUT, _knife_attack(true))
	return _library


## В исходном уклоне Mixamo персонаж приземляется в соседней клетке.
## Разгружаем ногу, уводим таз в сторону и возвращаем вес к опорной ноге.
static func _sidestep(anim: Animation, side: float) -> void:
	var hips: int = anim.find_track("%GeneralSkeleton:Hips", Animation.TYPE_POSITION_3D)
	for i: int in anim.track_get_key_count(hips):
		var t: float = anim.track_get_key_time(hips, i) / anim.length
		var sway: float = smoothstep(0.0, 0.34, t) * (1.0 - smoothstep(0.42, 1.0, t))
		var p: Vector3 = anim.track_get_key_value(hips, i)
		anim.track_set_key_value(hips, i, Vector3(side * 0.37 * sway, p.y - 0.06 * sway, -0.07 * sway))


## Два коротких движения на базе Mixamo. Выпад берём из середины Bayonet Stab.
## Свободная рука остаётся в защите. Для реза добавляем дугу горизонтального удара.
static func _knife_attack(cut: bool) -> Animation:
	var thrust: Animation = STOCK.get_animation(SPEAR)
	var sweep: Animation = STOCK.get_animation(SLASH)
	var guard: Animation = STOCK.get_animation(GUARD)
	var result: Animation = Animation.new()
	result.length = 0.90 if cut else 0.80
	result.step = 1.0 / 60.0
	var hit: float = 0.40 if cut else 0.35
	result.add_marker(&"contact", hit)
	for i: int in thrust.get_track_count():
		var kind: int = thrust.track_get_type(i)
		if kind != Animation.TYPE_POSITION_3D and kind != Animation.TYPE_ROTATION_3D:
			continue
		var path: NodePath = thrust.track_get_path(i)
		var idle: int = guard.find_track(path, kind)
		var arc: int = sweep.find_track(path, kind)
		if idle < 0 or arc < 0:
			continue
		var track: int = result.add_track(kind)
		result.track_set_path(track, path)
		var bone: String = path.get_subname(0)
		var free_arm: bool = bone.begins_with("Left") and not bone.ends_with("Leg") and bone not in ["LeftFoot", "LeftToes"]
		for frame: int in range(roundi(result.length * 60.0) + 1):
			var t: float = frame / 60.0
			var u: float = (t - hit) / (hit if t < hit else result.length - hit)
			var sample: float = 1.20 + u * (0.76 if u < 0.0 else 0.88)
			var weight: float = smoothstep(0.0, 0.17, t) * (1.0 - smoothstep(result.length - 0.25, result.length, t))
			if kind == Animation.TYPE_POSITION_3D:
				var pos: Vector3 = thrust.position_track_interpolate(i, sample)
				result.position_track_insert_key(track, t, guard.position_track_interpolate(idle, t).lerp(pos, weight))
			else:
				var q: Quaternion = thrust.rotation_track_interpolate(i, sample).normalized()
				var rest: Quaternion = guard.rotation_track_interpolate(idle, t).normalized()
				if cut and not bone.ends_with("Leg") and not bone.ends_with("Foot") and not bone.ends_with("Toes"):
					var turn: Quaternion = sweep.rotation_track_interpolate(arc, 0.93 + 0.50 * u).normalized()
					q = q.slerp(turn, 0.49 if bone.begins_with("Right") else 0.28)
				result.rotation_track_insert_key(track, t, rest.slerp(q, 0.0 if free_arm else weight).normalized())
	return result


static func ready(mixer: AnimationPlayer, archer: bool = false) -> void:
	if not mixer.has_animation_library(&"fight"):
		mixer.add_animation_library(&"fight", library())
	var key: String = "fight/" + (BOW_GUARD if archer else GUARD)
	mixer.speed_scale = 1.0
	if mixer.current_animation != key:
		mixer.play(key, 0.17)


static func acting(mixer: AnimationPlayer) -> bool:
	return mixer.is_playing() and mixer.current_animation.begins_with("fight/") \
			and mixer.current_animation.get_file() not in [GUARD, BOW_GUARD]


static func entry(view: WorldView, uid: String) -> Dictionary:
	if uid == Combat.NOAH:
		return {"node":view.noah, "figure":view.figure}
	var unit: Dictionary = WorldState.combat.get("units", {}).get(uid, {})
	var code: String = str(unit.get("npc", ""))
	return view._units.get(uid, view._people.get(code if code != "" else uid, {}))


static func anchor(view: WorldView, uid: String, leg: bool = false, arm: bool = false) -> Vector3:
	var data: Dictionary = entry(view, uid)
	var root: Node3D = data.get("node")
	if root == null:
		return Vector3.ZERO
	var figure: Variant = data.get("figure")
	var sk: Skeleton3D = null
	if figure is NoahFigure:
		sk = figure._noah_skeleton
	elif figure is PersonFigure:
		sk = figure.skeleton
	if sk != null:
		var joint: int = sk.find_bone("LeftLowerLeg" if leg else ("LeftUpperArm" if arm else "Chest"))
		if joint >= 0:
			return sk.to_global(sk.get_bone_global_pose(joint).origin)
	return root.global_position + Vector3.UP * (0.36 if leg else WorldView.INK_HEIGHT)


static func player(data: Dictionary) -> AnimationPlayer:
	var fig: Variant = data.get("figure")
	if fig is NoahFigure:
		return fig._noah_anim
	if fig is PersonFigure:
		return fig._anim
	return null


static func fall(data: Dictionary, uid: String) -> float:
	var fighter: PersonFigure = data.get("figure") as PersonFigure
	if fighter != null:
		for i: int in range(WorldState.fallen.size() - 1, -1, -1):
			var record: Dictionary = WorldState.fallen[i]
			if record.uid == uid or record.npc == uid:
				return fighter.begin_fall(record)
		return fighter.begin_fall({})
	return 0.77


static func play(data: Dictionary, name: String, seconds: float) -> void:
	var mixer: AnimationPlayer = player(data)
	if mixer == null:
		return
	if not mixer.has_animation_library(&"fight"):
		mixer.add_animation_library(&"fight", library())
	var key: String = "fight/" + name
	if not mixer.has_animation(key):
		return
	mixer.speed_scale = mixer.get_animation(key).length / seconds
	# Ножевые движения уже начинаются в стойке. Второе смешивание удерживает
	# кисть в старой позе, если первый кадр попал сразу на контакт.
	var blend: float = 0.0 if name in [STAB, CUT] else minf(0.10, seconds * 0.18)
	mixer.play(key, blend)


static func react(view: WorldView, target: String, source: Node3D, result: String) -> void:
	var data: Dictionary = entry(view, target)
	var actor: Node3D = data.get("node")
	if actor == null or not actor.is_visible_in_tree() or result == "death":
		return
	if target == Combat.NOAH and (view.held or view.throwing() or view.walking_in_combat()):
		return
	var side: float = 0.0
	if source != null:
		side = actor.global_basis.x.dot(actor.global_position.direction_to(source.global_position))
	var reaction: String = LEFT if side > 0.52 else (RIGHT if side < -0.52 else FRONT)
	if result == "armor":
		reaction = BLOCK
	elif result == "miss":
		var mixer: AnimationPlayer = player(data)
		if mixer != null and mixer.current_animation.get_file() in [EVADE_LEFT, EVADE_RIGHT] and mixer.is_playing():
			return
		reaction = EVADE_LEFT if source == null or actor.global_basis.x.dot(source.global_basis.x) < 0.0 else EVADE_RIGHT
	elif result in ["blood", "wound", "blunt"] and reaction == FRONT:
		reaction = GUT
	play(data, reaction, 0.84 if reaction == GUT else (0.68 if result == "miss" else 0.60))


func begin(view: WorldView, e: Dictionary) -> void:
	event = e
	elapsed = 0.0
	landed = false
	contact = -1.0
	cue = -1.0
	clip = ""
	var who: String = str(e["who"])
	var data: Dictionary = entry(view, who)
	attacker = data.get("node")
	victim = entry(view, str(e.get("target", ""))).get("node")
	var slow: int = int(bool(e.get("slow", false)))
	var previous: Vector2i = view._show_pos.get(who, e.get("cell", Vector2i.ZERO))
	start = WorldView.cell_center(previous) if view._show_pos.has(who) else (attacker.position if attacker != null else Vector3.ZERO)
	finish = start
	yaw = attacker.rotation.y if attacker != null else 0.0
	goal = yaw
	if e.k == "knife_fall":
		duration = fall(data, who)
		return
	if e.k in ["step", "turn"]:
		duration = WorldView.PLAY_TURN[slow]
		if e.k == "step":
			finish = WorldView.cell_center(e.cell)
			view._show_pos[who] = e.cell
			duration = WorldView.PLAY_STEP[slow] * maxf(1.0, start.distance_to(finish))
		view._show_dir[who] = int(e.dir)
		var dir: Vector2i = WorldState.DIRS[e.dir]
		goal = atan2(float(dir.x), float(dir.y))
		return
	var fig: PersonFigure = data.get("figure") as PersonFigure
	var equipment: Gear = fig.skeleton.get_node_or_null("Equipment") as Gear if fig != null else null
	var weapon: String = equipment.weapon if equipment != null else ""
	hit_weapon = "knife" if who == Combat.NOAH else weapon
	clip = SWORD
	match weapon:
		"shortbow", "bow": clip = SHOT
		"spear": clip = SPEAR
		"heavy_axe": clip = CHOP
		"axe", "falchion", "sword": clip = SLASH
	if e.k == "grab":
		clip = SPEAR
	var distance: float = 1.0
	if victim != null:
		var facing: Vector3 = victim.position - start
		distance = facing.length()
		goal = atan2(facing.x, facing.z)
	duration = (0.78 if slow else 0.52) * (1.24 if clip in [CHOP, SPEAR, SLASH] else 1.0)
	contact = duration * float(CONTACT.get(clip, 0.5))
	if who == Combat.NOAH and e.k == "hit":
		clip = CUT if distance < 1.2 and e.get("fx", "") == "armor" else STAB
		var action: Animation = library().get_animation(clip)
		duration = action.length
		contact = action.get_marker_time(&"contact")
		cue = contact - 0.10
	elif clip == SHOT:
		bow = equipment
		duration = 1.95 if slow else 1.36
		var speed: float = STOCK.get_animation(SHOT).length / duration
		var flight: float = clampf(distance / 14.0, 0.10, 0.44)
		cue = Gear.RELEASE / speed
		contact = cue + flight
		if victim != null:
			bow.aim_shot(anchor(view, e.target), flight * speed)
	elif e.k == "hit" and weapon != "heavy_axe" and e.get("fx", "") != "blunt":
		cue = contact - 0.10
	play(data, clip, duration)


func place() -> void:
	if not is_instance_valid(attacker) or event.is_empty():
		return
	var t: float = clampf(elapsed / duration, 0.0, 1.0)
	var turn: float = smoothstep(0.0, 1.0 if event.k == "turn" else 0.38, t)
	attacker.rotation.y = lerp_angle(yaw, goal, turn)
	attacker.position = start.lerp(finish, t)
	if clip != "" and clip != SHOT and is_instance_valid(victim):
		var push: float = clampf(start.distance_to(victim.position) - (1.56 if clip == SPEAR else 0.94), 0.0, 0.43)
		if clip in [STAB, CUT]:
			push = clampf(start.distance_to(victim.position) - 0.99, 0.0, 0.44)
		var weight: float = smoothstep(0, contact, elapsed) * (1.0 - smoothstep(contact, duration, elapsed))
		attacker.position += start.direction_to(victim.position) * push * weight


func stop() -> void:
	hit_weapon = ""
	if is_instance_valid(bow):
		bow.clear_shot()
	bow = null
	if is_instance_valid(attacker):
		attacker.position = finish
	event = {}
	attacker = null
	victim = null
