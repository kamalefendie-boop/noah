extends RefCounted
## Один отрезок показа. Расчёт шага, попадания и урона уже выполнен в Combat.
const Stance = preload("res://impact/stance.gd")
const Style = preload("res://scenes/cast_style.gd")
const Footwork = preload("res://scenes/combat_footwork.gd")
const Gear = preload("res://scenes/cast_equipment.gd")
const Order = preload("res://scenes/combat_order.gd")
const STOCK: AnimationLibrary = preload("res://assets/anim/reserve/mixamo.res")
const AXE: String = "pro_melee_axe_pack_standing_"
const BOW: String = "pro_longbow_pack_standing_"
const SWORD: String = "lite_sword_and_shield_pack_sword_and_shield_attack_4"
const PUNCH := BOW + "melee_punch"
const SHOT: String = "shooting_arrow"
const BAYONET: String = "bayonet_stab"
## При импорте статическая библиотека оружия ещё не инициализирована.
static var POLEARMS: AnimationLibrary:
	get:
		return Gear.POLEARMS
const SPEAR: String = Gear.POLE_ATTACK
const SLASH: String = AXE + "melee_attack_horizontal"
const HEAVY: AnimationLibrary = preload("res://assets/anim/bossy.res")
const HEAVY_GUARD := "boss_idle"
const CHOP := "boss_swing"
const DOWNWARD := AXE + "melee_attack_downward"
const FRONT: String = BOW + "react_small_from_front"
const BLOCK: String = AXE + "block_react_large"
const LEFT: String = AXE + "react_large_from_left"
const RIGHT: String = AXE + "react_large_from_right"
const DODGE: String = BOW + "dodge_backward"
const GUARD: String = AXE + "idle"
const BOW_GUARD: String = BOW + "idle_01"
const SWORD_GUARD: String = Stance.SHIELD + "idle"
const POLE_GUARD: String = Gear.POLE_IDLE
const GUARDS := [GUARD, BOW_GUARD, SWORD_GUARD, POLE_GUARD, HEAVY_GUARD]
const GUT: String = AXE + "react_large_gut"
const EVADE_LEFT: String = BOW + "dodge_left"
const EVADE_RIGHT: String = BOW + "dodge_right"
const STABBING: String = "stabbing"
const STAB: String = "knife_thrust"
const CUT: String = "knife_cut"
const EVADE_LEAD: float = 0.24
## Доля клипа до выноса правой кисти, для лука — до выпуска тетивы.
const CONTACT: Dictionary = {SWORD: 0.50, SPEAR: 15.0 / 41.0, SLASH: 0.40, CHOP: 26.0 / 68.0}
## Насколько фигура стоит за центром своей клетки (метры), по оружию: чтобы на клетке 0,75 м
## соседи по прямой не наваливались друг на друга, а нож доставал и наискосок. Сдвиг один для
## стойки, ударов и реакций, поэтому при ударе никто не шагает, а записи играют как есть (#480, #488).
const STAND_OFF: Dictionary = {"": .05, "knife": .05, "hunter": .05, "thrower": .05, "axe": .16,
	"sword": .18, "falchion": .18, "spear": .20, "heavy_axe": .22, "bow": .05, "shortbow": .05}
static var _library: AnimationLibrary
static var _shifted: Dictionary = {}
var event: Dictionary = {}
## Во сколько раз быстрее обычного идёт это событие: чужая драка — быстрее, то, что касается Ноя, — нет.
var rush: float = 1.0
## Номера событий показа, которые кончатся вместе с этим (удар и поворот после него), и их строки боя.
var numbers: Array[int] = []
var says: Array[Dictionary] = []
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
var alternate := false
var hand: Gear
var feet: Footwork
var attack_time: float
var guarded: bool = false
var hit_weapon: String = ""
var step_in := true
var step_out := true


## Смягчаем только края пути. Кубическая дуга приходит в прямой
## участок с той же скоростью, не сдвигая границы клеток во времени.
static func step_fraction(t: float, seconds: float, entering: bool, leaving: bool) -> float:
	var width := minf(.38, .09 / maxf(.001, seconds))
	if entering and t < width:
		var x := t / width
		return t * x * (2. - x)
	if leaving and t > 1. - width:
		var x := (1. - t) / width
		return 1. - (1. - t) * x * (2. - x)
	return t


static func library() -> AnimationLibrary:
	if _library == null:
		_library = AnimationLibrary.new()
		for name: String in [SWORD, BAYONET, SLASH, SHOT, FRONT, BLOCK, LEFT, RIGHT, DODGE,
				GUARD, BOW_GUARD, SWORD_GUARD, GUT, EVADE_LEFT, EVADE_RIGHT]:
			var anim: Animation = STOCK.get_animation(name).duplicate() as Animation
			anim.loop_mode = Animation.LOOP_LINEAR if name in GUARDS else Animation.LOOP_NONE
			if name == SLASH:
				_slow_edge(anim, .399)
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
		for name: StringName in HEAVY.get_animation_list():
			_library.add_animation(name, Style._sword("down", 26) if name == CHOP else HEAVY.get_animation(name))
		for name: String in [POLE_GUARD, SPEAR]:
			_library.add_animation(name, POLEARMS.get_animation(name))
		_library.add_animation(STABBING, _stabbing_from_guard())
		_library.add_animation(STAB, Style.WEAPONS.get_animation("rear_reverse"))
		_library.add_animation(CUT, Style.WEAPONS.get_animation("lead_forward"))
	return _library


## Исходный Stabbing начинается с поднятой свободной руки. Смешиваем
## края со стойкой в самом клипе, чтобы при переходе сразу на контакт
## не удерживать кисть в исходной позе из-за смешивания AnimationPlayer.
static func _stabbing_from_guard() -> Animation:
	var anim: Animation = Style.WEAPONS.get_animation("rear_forward").duplicate() as Animation
	var guard: Animation = Style.WEAPONS.get_animation("knife_idle")
	for i: int in anim.get_track_count():
		var kind: int = anim.track_get_type(i)
		if kind not in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D]:
			continue
		var idle: int = guard.find_track(anim.track_get_path(i), kind)
		if idle < 0:
			continue
		for j: int in anim.track_get_key_count(i):
			var t: float = anim.track_get_key_time(i, j)
			var mix: float = smoothstep(0.0, 0.16, t)
			if mix >= 1.0:
				continue
			if kind == Animation.TYPE_ROTATION_3D:
				var turn: Quaternion = anim.track_get_key_value(i, j)
				var rest: Quaternion = guard.rotation_track_interpolate(idle, 0.0).normalized()
				anim.track_set_key_value(i, j, rest.slerp(turn.normalized(), mix).normalized())
			else:
				var pos: Vector3 = anim.track_get_key_value(i, j)
				anim.track_set_key_value(i, j, guard.position_track_interpolate(idle, 0.0).lerp(pos, mix))
	return anim


## В исходных записях вся дуга проходит почти за два кадра показа.
## Оставляем позы и длительность, даём больше кадров проходу кромки.
static func _slow_edge(anim: Animation, at: float) -> void:
	for track: int in anim.get_track_count():
		var count := anim.track_get_key_count(track)
		for index: int in range(count):
			var t := anim.track_get_key_time(track,index) / anim.length
			if t >= at: break
			var shift := .052 * smoothstep(0., .18, t) * tanh((t-at)*32.)
			anim.track_set_key_time(track, index, (t+shift)*anim.length)
		for index: int in range(count-1,-1,-1):
			var t := anim.track_get_key_time(track,index) / anim.length
			if t <= at: break
			var shift := .052 * (1.-smoothstep(.54,1.,t)) * tanh((t-at)*32.)
			anim.track_set_key_time(track, index, (t+shift)*anim.length)


## В исходном уклоне Mixamo персонаж приземляется в соседней клетке.
## Разгружаем ногу, уводим таз в сторону и возвращаем вес к опорной ноге.
static func _sidestep(anim: Animation, side: float) -> void:
	var hips: int = anim.find_track("%GeneralSkeleton:Hips", Animation.TYPE_POSITION_3D)
	for i: int in anim.track_get_key_count(hips):
		var t: float = anim.track_get_key_time(hips, i) / anim.length
		var sway: float = smoothstep(0.0, 0.34, t) * (1.0 - smoothstep(0.42, 1.0, t))
		var p: Vector3 = anim.track_get_key_value(hips, i)
		anim.track_set_key_value(hips, i, Vector3(side * 0.37 * sway, p.y - 0.06 * sway, -0.07 * sway))


static func _guard(archer: bool, weapon: String) -> String:
	var stance: String = BOW_GUARD if archer else GUARD
	if weapon in ["sword", "falchion"]:
		stance = SWORD_GUARD
	elif weapon == "spear":
		stance = POLE_GUARD
	elif weapon == "heavy_axe":
		stance = HEAVY_GUARD
	return stance


static func _install(mixer: AnimationPlayer) -> void:
	if mixer.has_animation_library(&"fight"):
		return
	var gear := mixer.get_parent().find_child("Equipment",true,false) as Gear
	var weapon := gear.weapon if gear != null else ""
	var stance := _guard(gear != null and gear.is_bow(), weapon)
	var attack := SLASH
	var at := .40
	match weapon:
		"spear":
			attack = SPEAR
			at = CONTACT[SPEAR]
		"heavy_axe":
			attack = CHOP
			at = CONTACT[CHOP]
		"shortbow","bow":
			attack = SHOT
			at = Gear.RELEASE / STOCK.get_animation(SHOT).length
		"hunter","thrower":
			attack = STAB
			at = library().get_animation(STAB).get_marker_time(&"contact") / library().get_animation(STAB).length
		"": attack = ""
	var reactions: Array[String] = [GUT, FRONT, LEFT, RIGHT, BLOCK]
	var base := Style.battle(mixer, library(), stance, attack, at, reactions)
	var repertoire := Style.repertoire(mixer, base, attack, at)
	mixer.add_animation_library(&"fight", _set_back(mixer, Style.balanced(mixer, repertoire, stance, reactions)))


## Та же библиотека, но таз во всех клипах на STAND_OFF дальше от противника.
static func _set_back(mixer: AnimationPlayer, source: AnimationLibrary) -> AnimationLibrary:
	var sk := mixer.get_parent().find_child("GeneralSkeleton", true, false) as Skeleton3D
	if sk == null:
		return source
	var gear := mixer.get_parent().find_child("Equipment", true, false) as Gear
	var back: float = STAND_OFF.get(gear.weapon if gear != null else "", STAND_OFF[""])
	var key := "%d/%.3f/%.4f" % [source.get_instance_id(), back, sk.motion_scale]
	if not _shifted.has(key):
		var lib := AnimationLibrary.new()
		for name: StringName in source.get_animation_list():
			lib.add_animation(name, set_back(source.get_animation(name), sk, back))
		# Исходную библиотеку держим рядом: её номер — часть ключа.
		_shifted[key] = [lib, source]
	return _shifted[key][0]


## Повороты костей, длительность и метки прежние.
static func set_back(source: Animation, sk: Skeleton3D, metres: float) -> Animation:
	var anim: Animation = source.duplicate() as Animation
	var hips: int = anim.find_track("%GeneralSkeleton:Hips", Animation.TYPE_POSITION_3D)
	if hips >= 0:
		for i: int in anim.track_get_key_count(hips):
			var p: Vector3 = anim.track_get_key_value(hips, i)
			anim.track_set_key_value(hips, i, p - Vector3(0, 0, metres / sk.motion_scale))
	return anim


static func ready(mixer: AnimationPlayer, archer: bool = false, weapon: String = "", settled: bool = false) -> void:
	_install(mixer)
	var key: String = "fight/" + _guard(archer,weapon)
	mixer.set_meta(&"guard_key", key)
	mixer.speed_scale = 1.0
	if mixer.current_animation != key:
		# Скелет уже дошёл до стойки через Footwork. У AnimationPlayer ещё
		# хранится исходный конец клипа без модификаторов. Не подмешиваем его.
		var support := mixer.get_parent().find_child("Footwork", true, false) as Footwork
		if support != null and support.finished_in_guard(key):
			settled = true
		var pace := clampf(mixer.get_animation(key).length / 2.45, .76, 1.)
		var blend := .23 if key == "fight/" + GUARD else .22
		if archer:
			blend = .29
		if mixer.assigned_animation.begins_with("draw/"):
			blend = .42 if archer else .32
		if weapon == "spear":
			mixer.set_meta(&"pole_enter", not mixer.assigned_animation.begins_with("fight/"))
		if not settled and mixer.current_animation == "idle":
			var profile: Dictionary = Gear._clearance.get(mixer.get_meta(&"cast_style", ""), {})
			if profile.has(key):
				var gear := mixer.get_parent().find_child("Equipment", true, false) as Gear
				if gear != null:
					_support(gear.get_skeleton()).enter_guard(mixer, key, profile[key], blend)
		mixer.play(key, 0. if settled else blend, pace)
		if settled:
			# В живом кадре AnimationPlayer мог уже отработать до WorldView.
			# После снятия модификаторов на костях снова сырой конец удара.
			# Ставим первый кадр стойки сейчас, без продвижения времени.
			mixer.advance(0.)


static func acting(mixer: AnimationPlayer) -> bool:
	if mixer.is_playing() and mixer.current_animation.begins_with("draw/"):
		return true
	if mixer.is_playing() and mixer.current_animation.begins_with("arms/"):
		return mixer.get_animation(mixer.current_animation).loop_mode == Animation.LOOP_NONE
	return mixer.is_playing() and mixer.current_animation.begins_with("fight/") \
			and mixer.current_animation.get_file() not in GUARDS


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
			var at: Transform3D = sk.get_bone_global_pose(joint)
			# У рига Mixamo сустав груди Ноя выше, чем был; бьют по тому же месту тела.
			var low: Vector3 = Vector3.DOWN * 0.047 if figure is NoahFigure and not leg and not arm else Vector3.ZERO
			return sk.to_global(at * low)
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
		for i: int in range(FallenState.of().bodies.size() - 1, -1, -1):
			var record: Dictionary = FallenState.of().bodies[i]
			if record.uid == uid or record.npc == uid:
				fighter.begin_fall(record)
				return fighter.fall.blocking_time()
		return fighter.begin_fall({})
	return 0.77


static func play(data: Dictionary, name: String, seconds: float, alternate_take: bool = false, compact: bool = false) -> void:
	var mixer: AnimationPlayer = player(data)
	if mixer == null:
		return
	_install(mixer)
	var key: String = "fight/" + name
	if name in [Stance.BLOCK, Stance.BOW_BLOCK, PUNCH]:
		if not mixer.has_animation_library(&"arms"):
			mixer.add_animation_library(&"arms", _set_back(mixer, Style.unarmed(mixer,Stance.library(),PUNCH)))
		key = "arms/" + name
	if compact:
		key = "fight/close_" + name
	elif alternate_take:
		key = key.get_base_dir() + "/alt_" + name
	if not mixer.has_animation(key):
		return
	# Тот же дубль можно передать как полное имя клипа или как флаг.
	# В обоих случаях используем тайминг атаки и один способ возврата.
	name = name.trim_prefix("alt_").trim_prefix("close_")
	# Меняем скорость только нового клипа. Общий speed_scale ускорял ещё
	# и смешивание, на длинных исходниках на него оставалось 1–2 кадра.
	var rate: float = mixer.get_animation(key).length / seconds
	mixer.speed_scale = 1.0
	var blend: float = minf(0.22, seconds * 0.28)
	if data.get("figure") is NoahFigure:
		blend = minf(.19, seconds * .25)
		if name == STABBING:
			blend = 0.
	elif name == SHOT:
		blend = .32
	elif name in [GUT, FRONT, LEFT, RIGHT] and Style.data.recordings.get(mixer.get_meta(&"cast_style", ""), {}).has("bow"):
		# При попадании рука с поднятым луком проходит длинную дугу до пояса.
		blend = seconds * .49
	elif name == Stance.BOW_BLOCK:
		# Переход от натяжения к защите пересекает ось лука.
		blend = seconds * 0.51
	elif name in [STAB, CUT]:
		blend = 0.12
	# Снимаем опору до смены клипа. Модификатор должен отработать до
	# доводки кистей, иначе возможное приседание сместит остриё.
	var fig: Variant = data.get("figure")
	var sk: Skeleton3D = fig._noah_skeleton if fig is NoahFigure else fig.skeleton
	if sk != null:
		var stance := _support(sk)
		if fig is PersonFigure and fig.civilian:
			mixer.set_meta(&"guard_key", String(NoahFigure.ANIM_IDLE))
		elif not mixer.has_meta(&"guard_key"):
			var gear := sk.get_node_or_null("Equipment") as Gear
			mixer.set_meta(&"guard_key", "fight/" + _guard(gear != null and gear.is_bow(), gear.weapon if gear != null else ""))
		stance.plant(sk, mixer, key, data.node.global_position)
		if name in [STABBING, STAB, CUT, SHOT, SLASH, CHOP, SPEAR, PUNCH, BAYONET, SWORD]:
			var take := mixer.get_animation(key)
			var at: float = take.get_marker_time(&"contact") if take.has_marker(&"contact") else take.length * CONTACT.get(name,.4)
			if name == SPEAR and mixer.current_animation == "fight/" + POLE_GUARD:
				mixer.set_meta(&"spear_start", mixer.current_animation_position / mixer.current_animation_length)
			elif name == SPEAR:
				mixer.set_meta(&"spear_start", 0.)
			if stance.action_blend(sk, rate, Gear.RELEASE/rate if name == SHOT else at/rate, seconds, name == SHOT):
				blend = 0. if name == STABBING else .055
		else:
			stance.action_blend(sk, rate, -1., seconds, false, name in [EVADE_LEFT, EVADE_RIGHT, DODGE])
		var style: String = mixer.get_meta(&"cast_style", "")
		stance.blend_grip(sk, Gear._clearance.get(style, {}), blend)
		if fig._ground != null and fig._ground.active:
			fig._ground.hand_over(stance)
			blend = maxf(blend, .13)
	var repeat := mixer.current_animation == key
	mixer.play(key, blend, rate)
	if repeat:
		# Два попадания подряд могут вызвать одну и ту же реакцию.
		# play() на текущем клипе сам по себе не начинает её заново.
		mixer.seek(0.)
	mixer.advance(0.)


static func heavy_hit(direction: Vector3) -> String:
	if absf(direction.x) > absf(direction.z):
		return "boss_left" if direction.x > 0 else "boss_right"
	return "boss_front" if direction.z >= 0 else "boss_back"


static func react(view: WorldView, target: String, source: Node3D, result: String, faster: float = 1.0) -> void:
	var data: Dictionary = entry(view, target)
	var actor: Node3D = data.get("node")
	if actor == null or not actor.is_visible_in_tree() or result == "death":
		return
	if target == Combat.NOAH and (view.held or view.throwing() or view.walking_in_combat()):
		return
	# Толчок и уворот по клеткам — без записей: движения для них автор подберёт сам (решение 26.12.2026, #669).
	# Правило видно клеткой, знаком и звуком.
	if result == "push" or target == Combat.NOAH and result == "miss" and view.dodging() != Vector3.ZERO:
		return
	var heavy := actor.find_child("Equipment", true, false) as Gear
	if heavy != null and heavy.weapon == "heavy_axe" and result != "miss":
		var incoming := actor.global_basis.z if source == null else actor.global_position.direction_to(source.global_position)
		var clip_name := heavy_hit(actor.global_basis.inverse() * incoming)
		_install(player(data))
		play(data, clip_name, player(data).get_animation("fight/" + clip_name).length / faster)
		return
	var side: float = 0.0
	if source != null:
		side = actor.global_basis.x.dot(actor.global_position.direction_to(source.global_position))
	var reaction: String = LEFT if side > 0.52 else (RIGHT if side < -0.52 else FRONT)
	if result == "armor":
		reaction = BLOCK
		var gear := actor.find_child("Equipment", true, false) as Gear
		if gear != null:
			if gear.offhand != null and source != null and actor.global_basis.z.dot(actor.global_position.direction_to(source.global_position)) > .55:
				reaction = Stance.BLOCK
			elif gear.is_bow():
				reaction = Stance.BOW_BLOCK
	elif result == "miss":
		var mixer: AnimationPlayer = player(data)
		if mixer != null and mixer.current_animation.get_file() in [EVADE_LEFT, EVADE_RIGHT] and mixer.is_playing():
			return
		reaction = EVADE_LEFT if source == null or actor.global_basis.x.dot(source.global_basis.x) < 0.0 else EVADE_RIGHT
	elif result in ["blood", "wound", "blunt"] and reaction == FRONT:
		reaction = GUT
	play(data, reaction, (0.84 if reaction == GUT else (0.68 if result == "miss" else 0.60)) / faster)


## Доворачиваемся отдельным движением. До постановки второй ноги
## не запускаем клип, звук и отсчёт времени удара.
func start_event(view: WorldView, e: Dictionary) -> void:
	if e.k in ["hit", "grab"] and not e.get("at_hit", false):
		var data := entry(view, e.who)
		var node: Node3D = data.get("node")
		var target: Node3D = entry(view, e.target).get("node")
		if node != null and target != null:
			var facing := target.position - node.position
			var heading := atan2(facing.x, facing.z)
			if absf(angle_difference(node.rotation.y, heading)) > .10:
				begin(view, {"k":"face", "who":e.who, "heading":heading, "next":e,
						"near":e.get("near", false), "slow":e.get("slow", false), "target":e.target, "fx":e.get("fx","")})
				return
	begin(view, e)


## Ни начала, ни конца события Ной не видит. Удар виден, если видно хоть одного из двоих.
static func unseen(view: WorldView, e: Dictionary, from: Vector2i) -> bool:
	if str(e.who) == Combat.NOAH or str(e.get("target", "")) == Combat.NOAH or not e.k in ["step", "turn", "hit", "grab"]:
		return false
	for uid: String in [str(e.who), str(e.get("target", ""))]:
		var node: Node3D = entry(view, uid).get("node") if uid != "" else null
		if node != null and node.is_visible_in_tree():
			return false
	var battle: Dictionary = WorldState.combat
	if battle.is_empty():
		return false
	return not Combat.noah_sees_cell(battle, from) and (e.k != "step" or not Combat.noah_sees_cell(battle, e.cell))


func finish_turn(view: WorldView) -> bool:
	if event.get("k") != "face":
		return false
	var pending: Dictionary = event.next
	stop()
	begin(view, pending)
	return true


func _pivot(data: Dictionary) -> void:
	var angle := angle_difference(yaw, goal)
	if absf(angle) < .10:
		return
	duration = .095 + absf(angle)*.145
	var mixer := player(data)
	if mixer == null:
		return
	var fig: Variant = data.figure
	var sk: Skeleton3D = fig._noah_skeleton if fig is NoahFigure else fig.skeleton
	var gear: Gear = sk.get_node_or_null("Equipment") as Gear
	feet = _support(sk)
	# К концу пореза Footwork уже свёл корпус и кисти со стойкой.
	# Повторное смешивание вернуло бы на экран сырую позу конца удара.
	var settled: bool = event.k == "turn" and feet.active and feet.recorded and feet.action == mixer.assigned_animation \
			and feet.action.get_file() in [STABBING, STAB, CUT]
	ready(mixer, gear != null and gear.is_bow(), gear.weapon if gear != null else "", settled)
	if settled:
		# Если запись уже кончилась, до следующего такта на скелете ещё
		# осталась кисть обратного хвата. Сразу считываем первую позу стойки.
		mixer.advance(0.)
	feet.plant(sk, mixer, mixer.current_animation, attacker.global_position)
	if fig._ground != null and fig._ground.active:
		fig._ground.hand_over(feet)
	feet.begin_pivot(sk, angle)


static func _support(sk: Skeleton3D) -> Footwork:
	var stance := sk.get_node_or_null("Footwork") as Footwork
	if stance == null:
		stance = Footwork.new()
		stance.name = "Footwork"
		sk.add_child(stance)
		sk.move_child(stance, 0)
	return stance


func begin(view: WorldView, e: Dictionary) -> void:
	event = e
	elapsed = 0.0
	landed = false
	contact = -1.0
	cue = -1.0
	clip = ""
	alternate = false
	guarded = false
	var who: String = str(e["who"])
	var data: Dictionary = entry(view, who)
	attacker = data.get("node")
	victim = entry(view, str(e.get("target", ""))).get("node")
	var close: bool = Order.near(e)
	rush = 1.0 if close or not e.k in ["face", "turn", "hit", "grab"] else view.show_pace
	var previous: Vector2i = view._show_pos.get(who, e.get("cell", Vector2i.ZERO))
	start = CombatGrid.center(previous, Combat.show_grid) if view._show_pos.has(who) else (attacker.position if attacker != null else Vector3.ZERO)
	finish = start
	yaw = attacker.rotation.y if attacker != null else 0.0
	goal = yaw
	if e.k == "face":
		goal = e.heading
		_pivot(data)
		return
	if unseen(view, e, previous):
		# Чего Ной не видит, на экране нет: событие проходит сразу и времени показа не занимает (#536).
		if e.k in ["step", "turn"]:
			view._show_pos[who] = e.get("cell", previous)
			view._show_dir[who] = int(e.dir)
		else:
			contact = 0.0
		duration = 0.0
		return
	if e.k == "knife_fall":
		duration = fall(data, who)
		return
	if e.k in ["step", "turn"]:
		duration = Order.num("turn")
		if e.k == "step":
			finish = CombatGrid.center(e.cell, Combat.show_grid)
			view._show_pos[who] = e.cell
			duration = Order.num("step_near" if close else "step_far") * maxf(CombatGrid.size(Combat.show_grid), start.distance_to(finish))
		view._show_dir[who] = int(e.dir)
		var dir: Vector2i = WorldState.DIRS[e.dir]
		goal = atan2(float(dir.x), float(dir.y))
		if e.k == "turn":
			_pivot(data)
		return
	if e.get("at_hit", false):
		# Замах, от которого ушёл Ной, идёт дальше (#641): бьющий уже бьёт, здесь — только тот, кому досталось.
		attacker = null
		contact = 0.0
		duration = 0.35
		attack_time = duration
		return
	if e.get("fx", "") == "push":
		contact = 0.0
		duration = 0.35
		attack_time = duration
		return
	start_strike(view, e, who, data)


## Для воспоминания сюда передаётся отдельная модель и отдельная дорожка.
## Выбор оружия, варианта замаха и времени касания общий с настоящим ударом.
func start_strike(view: WorldView, e: Dictionary, who: String, data: Dictionary) -> void:
	var fig: PersonFigure = data.get("figure") as PersonFigure
	if fig != null and fig.civilian and e.k in ["hit", "grab"]:
		event = {}
		duration = 0.0
		return
	var equipment: Gear = fig.skeleton.get_node_or_null("Equipment") as Gear if fig != null else null
	hand = view.figure._held_knife if who == Combat.NOAH else equipment
	var weapon: String = equipment.weapon if equipment != null else ""
	var tempo: float = Style.profile(player(data)).get("seconds",1.)
	hit_weapon = "knife" if who == Combat.NOAH else weapon
	clip = SWORD
	match weapon:
		"shortbow", "bow": clip = SHOT
		"spear": clip = SPEAR
		"hunter", "thrower": clip = STAB
		"": clip = PUNCH
		"heavy_axe": clip = CHOP
		"axe", "falchion", "sword": clip = SLASH
	if e.k == "grab":
		clip = BAYONET
	var distance: float = 1.0
	if victim != null:
		var facing: Vector3 = victim.position - start
		distance = facing.length()
		goal = atan2(facing.x, facing.z)
	# Замедлений нет и у ударов по Ною (решение автора 25.12.2026, #638): запись идёт как есть.
	duration = 0.52 * (1.24 if clip in [CHOP, SPEAR, SLASH] else 1.0)
	if clip == SLASH:
		duration = .97 * tempo
		if weapon in ["sword","falchion"] and not Style.data.recordings.has(player(data).get_meta(&"cast_style", "")):
			duration = maxf(duration, 1.28)
	contact = duration * float(CONTACT.get(clip, 0.5))
	if victim != null and e.get("fx", "") == "armor" and victim.basis.z.dot(victim.position.direction_to(start)) > .7:
		guarded = preload("res://impact/shield.gd").shield_of(victim) != null
	# Та же точка для отпечатка и подведения к щиту.
	if guarded and hand != null and clip != SHOT:
		hand.aiming = true
		hand.aim_world = preload("res://impact/shield.gd").shield_of(victim).to_global(Vector3(.092,-.218,.148))
	var mixer := player(data)
	var compact := false
	if e.k == "hit" and mixer != null:
		var last: String = mixer.get_meta(&"last_attack", "")
		if who == Combat.NOAH or clip == STAB:
			var choices := [STABBING, CUT, STAB] if who == Combat.NOAH else [STAB, CUT]
			clip = choices[(choices.find(last) + 1) % choices.size()]
			if last.is_empty() and distance < 1.2 and e.get("fx", "") == "armor" and not guarded:
				clip = CUT
		else:
			alternate = last == clip and Style.data.alternates.has(mixer.get_meta(&"cast_style", ""))
			if weapon == "falchion" and mixer.get_meta(&"cast_style", "") == "goblin_chief":
				# Первым идёт компактный удар сверху. Перед широким замахом проверяем
				# свободное место у вооружённой руки на карте мира (метры, не боевые клетки).
				alternate = last.is_empty() or alternate
				compact = not alternate and not _sweep_room(start, goal)
		mixer.set_meta(&"last_attack", ("alt_" if alternate else "") + clip)
	if clip in [STAB, CUT, SLASH] and mixer != null and Style.data.recordings.has(mixer.get_meta(&"cast_style", "")):
		_install(mixer)
		var prefix := "close_" if compact else ("alt_" if alternate else "")
		var action := mixer.get_animation("fight/" + prefix + clip)
		duration = action.length
		contact = action.get_marker_time(&"contact") * duration / action.length
		cue = contact - .10
	elif clip in [STABBING, STAB, CUT]:
		var action: Animation = library().get_animation(clip)
		duration = action.length * tempo
		contact = action.get_marker_time(&"contact") * tempo
		cue = contact - 0.10
	elif clip == PUNCH:
		duration = 1.10 * tempo
		var punch: String = Style.profile(mixer).get("strike","")
		if alternate:
			punch = Style.data.alternates[mixer.get_meta(&"cast_style")]
		if Style.FISTS.has_animation(punch):
			var action := Style.FISTS.get_animation(punch)
			contact = duration * action.get_marker_time(&"contact") / action.length
		else:
			contact = duration * .266
	elif clip in [SPEAR, CHOP]:
		var action := library().get_animation(clip)
		if mixer != null:
			_install(mixer)
			action = mixer.get_animation("fight/" + ("alt_" if alternate else "") + clip)
		duration = action.length
		contact = action.get_marker_time(&"contact") * duration / action.length
		cue = contact - 0.10
	elif clip == BAYONET:
		duration = .96
		contact = duration * .366
	elif clip == SHOT:
		bow = equipment
		duration = 1.36 * tempo
		if alternate:
			duration = 1.84
		var flight: float = clampf(distance / 14.0, 0.10, 0.44)
		# Даже у быстрого выстрела на предельной дальности стрела
		# должна долететь до снятия позы и очистки снаряда.
		var length := STOCK.get_animation(SHOT).length
		duration = maxf(duration, (flight + .035) / (1. - Gear.RELEASE / length))
		var speed: float = length / duration
		cue = Gear.RELEASE / speed
		contact = cue + flight
		if victim != null:
			bow.aim_shot(anchor(view, e.target), flight * speed)
	elif e.k == "hit" and weapon != "heavy_axe" and e.get("fx", "") != "blunt":
		cue = contact - 0.10
	attack_time = duration
	play(data, clip, duration / rush, alternate, compact)
	if hand != null:
		hand.assist = null
		var role: String = "noah" if who == Combat.NOAH else (fig._key if fig != null else "")
		if victim != null and mixer != null and e.k == "hit" and Gear.Assist.accepts(role, hit_weapon, e.get("fx", "")):
			var target := hand.aim_world if guarded else anchor(view, e.target)
			var edge: Vector3 = preload("res://trace/trail.gd").EDGE[hand.weapon]
			hand.assist = Gear.Assist.new(mixer.assigned_animation, contact, attack_time, target,
					attacker.global_position.direction_to(victim.global_position), edge, guarded, hit_weapon == "spear")
			if role == "noah" and clip == CUT and not guarded and distance > .94:
				var foe := entry(view, e.target).get("figure") as PersonFigure
				if foe != null and foe._key == "goblin_chief" and victim.global_basis.z.dot(-hand.assist.forward) > .7:
					hand.assist.long_cut = smoothstep(.94, 1.06, distance)
			if role == "knight" and clip == SLASH and not alternate:
				hand.assist.arm_take = Style.SINGLE.get_animation("one_hand")
			hand.assist.sweep = role == "goblin_chief" and clip == SLASH and not alternate and not compact
			if guarded:
				hand.assist.plate = preload("res://impact/shield.gd").shield_of(victim)
				if role == "noah" and clip == STABBING and distance < .9:
					hand.assist.short_block = true
					hand.assist.arm_take = mixer.get_animation(mixer.assigned_animation)
	if e.k == "hit" and view.motion == self:
		view.trace_attack()
	if attacker != null:
		feet = attacker.find_child("Footwork", true, false) as Footwork


static func _sweep_room(at: Vector3, heading: float) -> bool:
	var side := Vector3.LEFT.rotated(Vector3.UP, heading)
	var ahead := Vector3.BACK.rotated(Vector3.UP, heading)
	# Клинок начинает дугу за плечом. На границе двух сеток одной
	# проверки сбоку мало, особенно рядом с углом палатки.
	for arc: Vector2 in [Vector2(.32, -1.08), Vector2(.76, -.86), Vector2(1., -.48),
			Vector2(1.10, 0.), Vector2(1., .4)]:
		for scale: float in [.5, 1.]:
			var p := at + (side * arc.x + ahead * arc.y) * scale
			if not Grid.is_walkable(Vector2i(floori(p.x), floori(p.z))):
				return false
	return true


func place() -> void:
	if not is_instance_valid(attacker) or event.is_empty():
		return
	# Ожидание конца падения не растягивает уже начавшийся удар.
	var span := attack_time if event.k in ["hit", "grab"] else duration
	var t: float = clampf(elapsed / span, 0.0, 1.0)
	if event.k in ["face","turn"]:
		attacker.rotation.y = lerp_angle(yaw, goal, smoothstep(.03, .92, t))
		if is_instance_valid(feet):
			feet.phase = t
		return
	var turn: float = smoothstep(0.0, .38, t)
	if event.k == "step":
		var angle := absf(angle_difference(yaw, goal))
		var end := clampf(angle / (12. * maxf(.001, duration)), .38, 1.)
		turn = smoothstep(0., end, t)
		t = step_fraction(t, duration, step_in, step_out)
	if clip == STABBING:
		turn = smoothstep(0.0, contact * 0.75, elapsed)
	attacker.rotation.y = lerp_angle(yaw, goal, turn)
	# Удар и захват играют с той клетки, где боец стоит (решение автора 22.12, #480):
	# корень движется только при переходе между клетками, шаги в запись не добавляем.
	attacker.position = start.lerp(finish, t)


func stop() -> void:
	if is_instance_valid(feet) and feet.pivoting:
		feet.active = false
		feet.pivoting = false
	elif is_instance_valid(feet):
		feet.phase = 0.0
	feet = null
	hit_weapon = ""
	if is_instance_valid(hand):
		hand.aiming = false
		hand.assist = null
	hand = null
	if is_instance_valid(bow):
		bow.clear_shot()
	bow = null
	if is_instance_valid(attacker):
		attacker.position = finish
	event = {}
	attacker = null
	victim = null
