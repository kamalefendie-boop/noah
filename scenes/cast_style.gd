extends RefCounted
## Собираем дорожки один раз на роль. Имена клипов и маркеры остаются
## прежними для привязок оружия, шага и расчёта контакта.
const SINGLE: AnimationLibrary = preload("res://assets/anim/one_hand.res")
const WEAPONS: AnimationLibrary = preload("res://assets/anim/mixamo_weapons.res")
const GREAT: AnimationLibrary = preload("res://assets/anim/great_sword.res")
const CONFIG := "res://assets/anim/styles.json"
const STOCK: AnimationLibrary = preload("res://assets/anim/reserve/mixamo.res")
const FISTS: AnimationLibrary = preload("res://assets/anim/unarmed.res")
const BASE: AnimationLibrary = preload("res://assets/anim/humanoid/humanoid.tres")
static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
static var _sets: Dictionary[String, AnimationLibrary] = {}
const RUN := {"stride":"action_adventure_pack_running","female":"female_locomotion_pack_running",
		"mutant":"creature_npc_pack_mutant_run","march":"pro_melee_axe_pack_unarmed_run_forward",
		"injured":"male_injured_pack_injured_run","walk":"run"}


static func role(model: String, identity: String) -> String:
	return identity if data.people.has(identity) else model


static func profile(player: AnimationPlayer) -> Dictionary:
	return data.people.get(player.get_meta(&"cast_style", ""), {}) if player != null else {}


static func _source(id: String, running: bool = false) -> Animation:
	if FISTS.has_animation(id):
		return FISTS.get_animation(id)
	var key: String = RUN[id] if running else data.clips[id]
	return BASE.get_animation(key) if BASE.has_animation(key) else STOCK.get_animation(key)


static func _bank(take: String) -> AnimationLibrary:
	for lib: AnimationLibrary in [WEAPONS, GREAT, SINGLE]:
		if lib.has_animation(take):
			return lib
	return STOCK


static func _copy(source: AnimationLibrary) -> AnimationLibrary:
	var result := AnimationLibrary.new()
	for key: StringName in source.get_animation_list():
		result.add_animation(key, source.get_animation(key))
	return result


static func _replace(lib: AnimationLibrary, key: StringName, anim: Animation) -> void:
	if lib.has_animation(key):
		lib.remove_animation(key)
	lib.add_animation(key,anim)


static func _upper(path: NodePath) -> bool:
	var bone := String(path.get_subname(0))
	return bone in ["Spine","Chest","UpperChest","Neck","Head"] or bone.ends_with("Shoulder") or bone.ends_with("Arm") or bone.ends_with("Hand")


## Совместить опорные ноги двух записей по ходу бедра. Иначе при
## смешивании встречных фаз колени сближаются, а стопы скользят.
static func _phase(clip: Animation) -> float:
	var id := clip.find_track(^"%GeneralSkeleton:LeftUpperLeg",Animation.TYPE_ROTATION_3D)
	var best := -INF
	var phase := 0.
	for i: int in 48:
		var q := clip.rotation_track_interpolate(id,clip.length*i/48.)
		var swing := (q * Vector3.UP).z
		if swing > best:
			best = swing
			phase = i/48.
	return phase


static func _in_place(source: Animation) -> Animation:
	var clip := source.duplicate() as Animation
	clip.loop_mode = Animation.LOOP_LINEAR
	var track := clip.find_track(^"%GeneralSkeleton:Hips",Animation.TYPE_POSITION_3D)
	var last := clip.track_get_key_count(track)-1
	var start: Vector3 = clip.track_get_key_value(track,0)
	var drift: Vector3 = clip.track_get_key_value(track,last) - start
	var span := clip.track_get_key_time(track,last)
	if span > 0.:
		for i: int in last+1:
			var p: Vector3 = clip.track_get_key_value(track,i)
			p -= drift * clip.track_get_key_time(track,i)/span
			clip.track_set_key_value(track,i,p-Vector3(start.x,0,start.z))
	return clip


static func _gait(p: Dictionary, run: bool) -> Animation:
	var anim := _in_place(_source(p.walk,run))
	var other := _in_place(_source(p.other,run))
	var shift := _phase(other)-_phase(anim)
	for i: int in anim.get_track_count():
		var kind := anim.track_get_type(i)
		if kind not in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D]:
			continue
		var path := anim.track_get_path(i)
		var src := other.find_track(path,kind)
		if src < 0:
			continue
		var weight: float = p.ratio if _upper(path) else p.ratio*.48
		for j: int in anim.track_get_key_count(i):
			var t := fposmod(anim.track_get_key_time(i,j)/anim.length+shift,1.)*other.length
			if kind == Animation.TYPE_ROTATION_3D:
				var q: Quaternion = anim.track_get_key_value(i,j)
				anim.track_set_key_value(i,j,q.slerp(other.rotation_track_interpolate(src,t),weight).normalized())
			else:
				var v: Vector3 = anim.track_get_key_value(i,j)
				anim.track_set_key_value(i,j,v.lerp(other.position_track_interpolate(src,t),weight))
	return anim


## У стойки сохраняем ноги, у удара — точную позу кистей в контакте.
## Вторая запись задаёт замах и выход из удара. Координаты клетки
## и перемещение таза при ударе принадлежат исходному клипу.
static func _layer(base: Animation, donor: Animation, weight: float, hit: float = -1., peak: float = .5, guard: bool = false) -> Animation:
	var clip := base.duplicate() as Animation
	for track: int in clip.get_track_count():
		var path := clip.track_get_path(track)
		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D or not _upper(path):
			continue
		var src := donor.find_track(path, Animation.TYPE_ROTATION_3D)
		if src < 0:
			continue
		var influence := weight
		var bone := String(path.get_subname(0))
		if bone in ["Head","Neck"] or bone.ends_with("Hand"):
			influence *= .42
		if hit >= 0. and bone.begins_with("Left"):
			# Свободная рука не повторяет замах второй записи за спиной.
			influence *= .32
		for j: int in clip.track_get_key_count(track):
			var t := clip.track_get_key_time(track,j)/clip.length
			var sample := 0. if guard else t
			var amount := influence
			if hit >= 0.:
				sample = peak*t/hit if t < hit else lerpf(peak,1.,(t-hit)/(1.-hit))
				amount *= smoothstep(0.,.16,t)*smoothstep(0.,.21,1.-t)
				amount *= smoothstep(.045,.19,absf(t-hit))
			var q: Quaternion = clip.track_get_key_value(track,j)
			var pose := donor.rotation_track_interpolate(src,sample*donor.length)
			# Вблизи 180° кратчайшая дуга может сменить знак между ключами.
			amount *= smoothstep(.02,.58,absf(q.dot(pose)))
			clip.track_set_key_value(track,j,q.slerp(pose,amount).normalized())
		if hit >= 0. and bone.ends_with("Arm"):
			_smooth_arc(clip, track, hit)
	return clip


## Убираем изломы между ключами двух записей. Сам кадр контакта
## и оба конца клипа сохраняются без временного сдвига.
static func _smooth_arc(clip: Animation, track: int, hit: float) -> void:
	var points: Array[Quaternion] = []
	for i: int in clip.track_get_key_count(track):
		var t := clip.track_get_key_time(track,i)
		var phase := t/clip.length
		var radius := clip.length * minf(.063, minf(absf(phase-hit)*.72, minf(phase,1.-phase)))
		var q: Quaternion = clip.track_get_key_value(track,i)
		for step: int in [1,2,3]:
			var dt := radius*step/3.
			var a := clip.rotation_track_interpolate(track,t-dt).normalized()
			var b := clip.rotation_track_interpolate(track,t+dt).normalized()
			q = q.slerp(a.slerp(b,.5), .55/step)
		points.append(q.normalized())
	for i: int in points.size():
		clip.track_set_key_value(track,i,points[i])


static func movement(player: AnimationPlayer, id: String) -> AnimationLibrary:
	player.set_meta(&"cast_style",id)
	if not data.people.has(id):
		return BASE
	if not _sets.has(id):
		var p: Dictionary = data.people[id]
		var lib := _copy(BASE)
		_replace(lib,"walk",_gait(p,false))
		_replace(lib,"run",_gait(p,true))
		_replace(lib,"idle",_layer(_in_place(_source(p.idle)),BASE.get_animation("idle"),p.ratio*.68))
		if data.step_width_cm.has(id):
			var sk := player.get_parent().find_child("GeneralSkeleton", true, false) as Skeleton3D
			for key: String in data.step_width_cm[id]:
				var width: float = data.step_width_cm[id][key]*.01
				_replace(lib, key, _narrow(sk, lib.get_animation(key), width))
		_sets[id] = lib
	return _sets[id]


static func battle(player: AnimationPlayer, source: AnimationLibrary, stance: String, attack: String, contact: float, reactions: Array[String]) -> AnimationLibrary:
	var p := profile(player)
	if p.is_empty() or p.hit == "native" or data.recordings.has(player.get_meta(&"cast_style", "")):
		return source
	var id: String = str(player.get_meta(&"cast_style")) + "/" + attack
	if not _sets.has(id):
		var lib := _copy(source)
		if p.guard != "native":
			var base := source.get_animation(stance)
			if p.guard == "fists":
				_replace(lib,stance,_layer(player.get_animation("idle"),_source(p.strike),p.guard_mix,-1.,.5,true))
			else:
				_replace(lib,stance,_layer(base,_source(p.guard),p.guard_mix))
			if attack != "" and p.guard != "fists":
				var action := source.get_animation(attack)
				_replace(lib,attack,_layer(action,_source(p.strike),p.strike_mix,contact,data.hits[p.strike]))
		for name: String in reactions:
			var weight: float = p.hit_mix if name == reactions.front() else p.hit_mix*.38
			_replace(lib,name,_layer(source.get_animation(name),_source(p.hit),weight))
		_sets[id] = lib
	return _sets[id]


static func unarmed(player: AnimationPlayer, source: AnimationLibrary, punch: String) -> AnimationLibrary:
	var p := profile(player)
	if p.get("guard","") != "fists":
		return source
	var id := str(player.get_meta(&"cast_style")) + "/arms"
	if not _sets.has(id):
		var lib := _copy(source)
		_replace(lib,punch,FISTS.get_animation(p.strike))
		var second: String = data.alternates.get(player.get_meta(&"cast_style"), "")
		if FISTS.has_animation(second):
			lib.add_animation("alt_" + punch, FISTS.get_animation(second))
		_sets[id] = lib
	return _sets[id]


## У каждого профиля своя библиотека. Очередь ударов живёт только
## у конкретного бойца, исходные клипы и выбор соседей не меняются.
static func repertoire(player: AnimationPlayer, base: AnimationLibrary, attack: String, contact: float) -> AnimationLibrary:
	var role_id: String = player.get_meta(&"cast_style", "")
	var donor: String = data.alternates.get(role_id, "")
	if data.recordings.has(role_id) or donor.is_empty() or attack.is_empty() or FISTS.has_animation(donor):
		return base
	var key := role_id + "/alt_" + attack
	if not _sets.has(key):
		var lib := _copy(base)
		var primary := base.get_animation(attack)
		var alt: Animation
		match donor:
			"boss_swing":
				alt = preload("res://assets/anim/bossy.res").get_animation(donor)
			"mega_spear":
				alt = _jab(primary, contact)
			_:
				# Кисть приходит в проверенную точку удара. До неё
				# и после неё плечи и руки ведёт вторая запись.
				alt = _layer(primary, _source(donor), .96, contact, data.hits[donor])
				alt.set_meta(&"source", data.clips[donor])
		lib.add_animation("alt_" + attack, alt)
		_sets[key] = lib
	return _sets[key]


## Короткий укол Mega Spear на шаге Human Melee. Обе точки хвата
## пересчитываем в том же времени, что и плечи, до и после контакта.
static func _jab(base: Animation, contact: float) -> Animation:
	var jab := preload("res://assets/anim/reserve/mega_spear.res").get_animation("polearm_thrust")
	var peak := jab.get_marker_time(&"contact") / jab.length
	var clip := _layer(base, jab, .95, contact, peak)
	clip.set_meta(&"source", jab.get_meta(&"source"))
	for hand: String in ["front", "rear"]:
		var path: PackedVector3Array = base.get_meta(hand).duplicate()
		var other: PackedVector3Array = jab.get_meta(hand)
		for i: int in path.size():
			var t := float(i) / (path.size() - 1)
			var at := peak*t/contact if t < contact else lerpf(peak,1.,(t-contact)/(1.-contact))
			var frame := clampf(at, 0., 1.) * (other.size()-1)
			var point := other[floori(frame)].lerp(other[ceili(frame)], fmod(frame, 1.))
			var blend := smoothstep(0., .14, t) * smoothstep(0., .24, 1.-t)
			path[i] = path[i].lerp(point, blend * smoothstep(.03, .17, absf(t-contact)))
		clip.set_meta(hand, path)
	return clip


## Стопы ставим один раз, отдельно для каждой модели. При переносе веса
## меняется высота и положение таза, а не длина голеней или шаг по карте.
static func balanced(player: AnimationPlayer, source: AnimationLibrary, guard: String, reactions: Array[String]) -> AnimationLibrary:
	var id: String = player.get_meta(&"cast_style", "noah")
	if not data.balance.has(id):
		return source
	var sk := player.get_parent().find_child("GeneralSkeleton", true, false) as Skeleton3D
	if sk == null:
		return source
	var key := "%s/%s/%s" % [id, guard, source.get_instance_id()]
	if not _sets.has(key):
		var lib := _copy(source)
		var rest := source.get_animation(guard)
		if data.recordings.has(id):
			var takes: Dictionary = data.recordings[id]
			var bank := _bank(takes.idle)
			rest = bank.get_animation(takes.idle)
			if takes.has("bow"):
				# При попадании сохраняем хват лука из Pro Longbow.
				_replace(lib,"pro_melee_axe_pack_standing_react_large_gut",STOCK.get_animation("pro_longbow_pack_standing_react_small_from_front"))
				_replace(lib, "shooting_arrow", _aimed_shot())
				lib.add_animation("alt_shooting_arrow", _quick_shot())
			elif takes.has("strike"):
				var slash: String = data.clips.sweep
				# Кадр касания указан в исходной записи Mixamo (30 кадров/с).
				var frames: Array = takes.get("frames", [15 if takes.strike == "parry" else 28, 30])
				_replace(lib, slash, _sword(takes.strike, frames[0]))
				var second := SINGLE.get_animation(takes.second) if SINGLE.has_animation(takes.second) else _sword(takes.second, frames[1])
				lib.add_animation("alt_" + slash, second)
				if id == "goblin_chief":
					# В исходном блоке левая ладонь закрывает вторую рукоять топора.
					_replace(lib, data.clips.guard, _source("small"))
					# В тесноте — готовый одноручный удар Human Melee с собственной меткой.
					lib.add_animation("close_" + slash, SINGLE.get_animation("one_hand"))
			else:
				for move: String in takes:
					if move not in ["idle","stabbing"]:
						_replace(lib, move, _bank(takes[move]).get_animation(takes[move]))
		if id in ["horst", "knight", "goblin_chief", "spearman"]:
			var attack: String = "polearm_thrust" if id == "spearman" else data.clips.sweep
			for key_name: String in [attack, "alt_" + attack, "close_" + attack]:
				if lib.has_animation(key_name):
					var paced := _pace_strike(lib.get_animation(key_name), id)
					if id == "goblin_chief":
						# На коротких ногах вожака исходный подшаг выходит за клетку.
						# Оставляем обе стопы на тех же опорах, что и в стойке.
						paced = planted(sk, paced, id, rest)
					_replace(lib, key_name, paced)
		var idle := planted(sk, rest, id)
		if data.recordings.has(id):
			idle.set_meta(&"source", data.recordings[id].idle)
		idle.loop_mode = Animation.LOOP_LINEAR
		if id == "spearman":
			# Замах из реакции с топором разворачивает локоть через ось
			# древка. Сохраняем направление отдачи, смягчая её стойкой копейщика.
			for reaction: String in reactions:
				if reaction.ends_with("react_large_from_left"):
					_replace(lib, reaction, _layer(lib.get_animation(reaction), idle, .58, -1., .5, true))
		if id == "noah":
			for move: String in ["stabbing", "knife_cut", "knife_thrust"]:
				var strike := lib.get_animation(move)
				if strike.has_marker(&"contact"):
					_replace(lib, move, knife_finish(strike, idle, &"contact"))
			for name: String in reactions:
				_replace(lib, name, _knife_reaction(lib.get_animation(name), idle))
		_replace(lib, guard, idle)
		_sets[key] = lib
	return _sets[key]


## Возвращаем таз и верх тела в Knife Idle ещё внутри записи. Иначе после
## отключения опоры AnimationPlayer снова примешивает широкую конечную позу.
## Дорожки и метки до контакта, включая выпуск ножа, остаются исходными.
static func knife_finish(source: Animation, guard: Animation, marker: StringName) -> Animation:
	var clip := source.duplicate() as Animation
	var hit := source.get_marker_time(marker)
	var tail := source.length - hit
	var throwing := marker == &"release"
	var begin := hit + tail * (.06 if throwing else .22)
	var end := hit + tail * (.99 if throwing else .88)
	if end <= begin:
		return clip
	for track: int in source.get_track_count():
		if source.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var path := source.track_get_path(track)
		var bone := String(path.get_subname(0))
		if not (bone.ends_with("Arm") or bone.ends_with("Hand") or bone.ends_with("Shoulder")
				or bone in ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"]):
			continue
		var rest := guard.find_track(path, Animation.TYPE_ROTATION_3D)
		if rest < 0:
			continue
		var target := guard.rotation_track_interpolate(rest, 0.).normalized()
		for j: int in range(clip.track_get_key_count(track) - 1, -1, -1):
			if clip.track_get_key_time(track, j) <= begin:
				break
			clip.track_remove_key(track, j)
		var count := ceili((end - begin) * 60.)
		for j: int in count + 1:
			var t := lerpf(begin, end, float(j) / count)
			var sample := t
			var weight := smoothstep(begin, end, t)
			if throwing:
				# В исходной записи обе руки опускаются в нейтральную позу.
				# Доигрываем проводку, гасим её скорость и переходим прямо
				# в Knife Idle. Свободная рука прикрывает корпус первой.
				var coast := tail * .14
				sample = begin + coast * (1. - exp(-(t - begin) / coast))
				if bone.begins_with("Left") or bone == "RightLowerArm":
					weight = smoothstep(begin, hit + tail * .60, t)
				elif bone == "RightUpperArm":
					weight = smoothstep(hit + tail * .20, end, t)
			var q := source.rotation_track_interpolate(track, sample).normalized()
			clip.rotation_track_insert_key(track, t, q.slerp(target, weight).normalized())
		clip.rotation_track_insert_key(track, clip.length, target)
	return clip


## Реакции Pro Melee Axe заканчиваются широким хватом топора.
## К концу записи возвращаем Ноя в первый кадр его Knife Idle.
## Во время отдачи оставляем часть ножевого хвата на руках.
static func _knife_reaction(raw: Animation, guard: Animation) -> Animation:
	var clip := raw.duplicate() as Animation
	for i: int in clip.get_track_count():
		var kind := clip.track_get_type(i)
		if kind not in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D]:
			continue
		var path := clip.track_get_path(i)
		var rest := guard.find_track(path, kind)
		if rest < 0:
			continue
		var bone := String(path.get_subname(0))
		var arm := bone.ends_with("Shoulder") or bone.ends_with("Arm") or bone.ends_with("Hand")
		# У сжатых дорожек последний ключ может быть задолго до конца.
		# Добавляем отсчёты исходника для плавного перехода даже на паузе.
		for sample: int in range(0 if arm else 12, 31):
			var at := raw.length * sample / 30.
			if kind == Animation.TYPE_ROTATION_3D:
				clip.rotation_track_insert_key(i, at, raw.rotation_track_interpolate(i, at))
			else:
				clip.position_track_insert_key(i, at, raw.position_track_interpolate(i, at))
		for j: int in clip.track_get_key_count(i):
			var t := clip.track_get_key_time(i, j) / clip.length
			if not arm and t <= .40:
				continue
			var recoil := 1. - smoothstep(.40, .98, t)
			if arm:
				recoil *= .28 * smoothstep(0., .29, t)
			if kind == Animation.TYPE_ROTATION_3D:
				var q: Quaternion = clip.track_get_key_value(i, j)
				var idle := guard.rotation_track_interpolate(rest, 0.).normalized()
				clip.track_set_key_value(i, j, idle.slerp(q.normalized(), recoil).normalized())
			else:
				var p: Vector3 = clip.track_get_key_value(i, j)
				clip.track_set_key_value(i, j, guard.position_track_interpolate(rest, 0.).lerp(p, recoil))
	return clip


## Читаем исходную запись медленнее в самой быстрой части дуги.
## Первый и последний кадры, длительность и время события остаются прежними.
static func _pace_strike(raw: Animation, role_id: String) -> Animation:
	var clip := raw.duplicate() as Animation
	var hit := raw.get_marker_time(&"contact") if raw.has_marker(&"contact") else raw.length * .4
	var spear := role_id == "spearman"
	var quick := raw == SINGLE.get_animation("one_hand")
	var peak := hit / raw.length
	# У Human Melee сталь пересекает цель кадром позже метки.
	var sample_peak := peak + (1. / 60. / raw.length if quick else 0.)
	var rate := .35 if quick else (.64 if role_id in ["knight","goblin_chief"] else .74)
	var count := ceili(raw.length * 60.)
	var samples := PackedFloat32Array()
	for i: int in count + 1:
		var t := float(i) / count
		var u := (t-peak) / (peak if t < peak else 1.-peak)
		var curved := u * (rate + (1.-rate) * (u*u if quick else absf(u)))
		var at := sample_peak + curved * (sample_peak if u < 0. else 1.-sample_peak)
		if spear:
			# Разносим по времени перенос веса и резкий вынос рук.
			at = t + .037 * sin(TAU * (t - .09) / peak) * smoothstep(.09,.20,t) * (1.-smoothstep(.285,peak,t))
		samples.append(clampf(at,0.,1.))
	clip.set_meta(&"strike_samples", samples)
	for track: int in raw.get_track_count():
		var kind := raw.track_get_type(track)
		if kind not in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D]:
			continue
		var path := raw.track_get_path(track)
		var bone := String(path.get_subname(0))
		if bone.ends_with("Leg") or bone.ends_with("Foot") or bone.ends_with("Toes"):
			continue
		for i: int in range(clip.track_get_key_count(track)-1,-1,-1):
			clip.track_remove_key(track, i)
		for i: int in count + 1:
			var time := raw.length * i / count
			var at := raw.length * samples[i]
			if kind == Animation.TYPE_ROTATION_3D:
				var turn := raw.rotation_track_interpolate(track,at).normalized()
				if not spear and not quick and role_id != "knight":
					# Сглаживаем стык двух записей по обе стороны от удара.
					# На самом контакте оставляем исходную ориентацию.
					var spread := minf(.106 * raw.length, minf(at, raw.length-at))
					spread *= smoothstep(.0,.13,absf(at-hit)/raw.length)
					var total := 1.
					for j: int in range(1,6):
						var d := spread * j / 5.
						var left := raw.rotation_track_interpolate(track,at-d).normalized()
						var right := raw.rotation_track_interpolate(track,at+d).normalized()
						var weight := 2. * exp(-.09 * j*j)
						total += weight
						turn = turn.slerp(left.slerp(right,.5),weight/total).normalized()
				clip.rotation_track_insert_key(track,time,turn)
			else:
				var point := raw.position_track_interpolate(track,at)
				clip.position_track_insert_key(track,time,point)
	return clip


## Сокращаем только подготовку. После выпуска оставляем перенос веса
## и опускание плеч из Shooting Arrow до самого конца записи.
static func _aimed_shot() -> Animation:
	var shot := STOCK.get_animation("shooting_arrow").duplicate() as Animation
	shot.loop_mode = Animation.LOOP_NONE
	shot.set_meta(&"source","Mixamo / Shooting Arrow")
	var loose := preload("res://scenes/cast_equipment.gd").RELEASE
	for i: int in shot.get_track_count():
		for j: int in range(shot.track_get_key_count(i)-1,-1,-1):
			var t := shot.track_get_key_time(i,j)
			if t < 2.26 and shot.track_get_key_count(i)>1:
				shot.track_remove_key(i,j)
		for j: int in shot.track_get_key_count(i):
			var t := shot.track_get_key_time(i,j)
			if t < loose:
				shot.track_set_key_time(i,j,maxf(0.,(t-2.26)*loose/(loose-2.26)))
	return shot


## Две последовательные фазы Pro Longbow. Только стык, без наложения
## на другой выстрел. Время выпуска общее с тетивой и полётом стрелы.
static func _quick_shot() -> Animation:
	var draw := _source("draw")
	var release := WEAPONS.get_animation("aim_recoil")
	var shot := Animation.new()
	shot.length = STOCK.get_animation("shooting_arrow").length
	shot.set_meta(&"source", "Standing Draw Arrow / Standing Aim Recoil")
	var loose := preload("res://scenes/cast_equipment.gd").RELEASE
	var scale := (shot.length - loose) / (release.length - release.get_marker_time(&"contact"))
	var start := shot.length - release.length * scale
	for i: int in release.get_track_count():
		var kind := release.track_get_type(i)
		var path := release.track_get_path(i)
		var j := draw.find_track(path, kind)
		if j < 0:
			continue
		var track := shot.add_track(kind)
		shot.track_set_path(track, path)
		for k: int in draw.track_get_key_count(j):
			var t := draw.track_get_key_time(j,k) / draw.length
			if t >= .62:
				shot.track_insert_key(track, (t-.62)/.38 * (start - .28), draw.track_get_key_value(j,k))
		for k: int in release.track_get_key_count(i):
			var t := start + release.track_get_key_time(i,k) * scale
			shot.track_insert_key(track, t, release.track_get_key_value(i,k))
	return shot


## Перемещение по карте ведёт CombatMotion. Все вращения из Mixamo.
static func _sword(take: String, frame: int) -> Animation:
	var clip := _source(take).duplicate() as Animation
	var hips := clip.find_track(^"%GeneralSkeleton:Hips",Animation.TYPE_POSITION_3D)
	for i: int in clip.track_get_key_count(hips):
		var pos: Vector3 = clip.track_get_key_value(hips, i)
		clip.track_set_key_value(hips, i, Vector3(0., pos.y, 0.))
	clip.loop_mode = Animation.LOOP_NONE
	clip.add_marker(&"contact", frame / 30.)
	clip.set_meta(&"source", data.clips[take])
	return clip


class Support:
	var thigh: Vector3
	var shin: Vector3
	var ankle: Vector3
	var foot: Transform3D
	var pole: Vector3
	var upper: Basis
	var lower: Basis
	var tracks: Array[int] = []

	func _init(sk: Skeleton3D, guard: Animation, clip: Animation, side: String, where: Vector3, moving: bool = false) -> void:
		var top := sk.find_bone(side + "UpperLeg")
		var mid := sk.find_bone(side + "LowerLeg")
		var end := sk.find_bone(side + "Foot")
		var toe := sk.find_bone(side + "Toes")
		thigh = sk.get_bone_rest(top).origin
		shin = sk.get_bone_rest(mid).origin
		ankle = sk.get_bone_rest(end).origin
		upper = NoahFigure.bone_pose_at(guard, sk, top, 0.).basis
		lower = NoahFigure.bone_pose_at(guard, sk, mid, 0.).basis
		foot = NoahFigure.bone_pose_at(guard, sk, end, 0.)
		var toes := NoahFigure.bone_pose_at(guard, sk, toe, 0.)
		var forward := (toes.origin - foot.origin).slide(Vector3.UP).normalized()
		# Сохраняем разворот корпуса, но не уводим заднее колено вбок.
		pole = forward.lerp(Vector3.BACK, .40 if guard.resource_name == "knife_idle" else .36).normalized()
		foot.basis = Basis(Quaternion(forward, pole)) * foot.basis
		foot.origin.x = where.x
		foot.origin.z = where.z
		for bone: int in [top, mid, end, toe]:
			if moving and bone == toe:
				return
			var path := NodePath("%%%s:%s" % [sk.name, sk.get_bone_name(bone)])
			var track := clip.find_track(path, Animation.TYPE_ROTATION_3D)
			if track < 0:
				track = clip.add_track(Animation.TYPE_ROTATION_3D)
				clip.track_set_path(track, path)
			for i: int in range(clip.track_get_key_count(track)-1, -1, -1):
				clip.track_remove_key(track, i)
			tracks.append(track)
		var toe_track := guard.find_track(clip.track_get_path(tracks[3]), Animation.TYPE_ROTATION_3D)
		var angle := sk.get_bone_rest(toe).basis.get_rotation_quaternion()
		if toe_track >= 0:
			angle = guard.rotation_track_interpolate(toe_track, 0.)
		clip.rotation_track_insert_key(tracks[3], 0., angle)

	func height(hips: Transform3D, reach: float) -> float:
		var delta := (hips * thigh) - foot.origin
		var length := (shin.length() + ankle.length()) * reach
		return sqrt(maxf(0., length*length - delta.x*delta.x - delta.z*delta.z)) - delta.y

	func keyframe(clip: Animation, hips: Transform3D, t: float) -> void:
		var span := foot.origin - (hips * thigh)
		var axis := span.normalized()
		var along := (shin.length_squared() + span.length_squared() - ankle.length_squared()) / (2.*span.length())
		var bend := sqrt(maxf(0., shin.length_squared() - along*along))
		var knee := axis*along + pole.slide(axis).normalized()*bend
		var up := Basis(Quaternion((upper*shin).normalized(), knee.normalized())) * upper
		var down := Basis(Quaternion((lower*ankle).normalized(), (span-knee).normalized())) * lower
		clip.rotation_track_insert_key(tracks[0], t, (hips.basis.inverse()*up).get_rotation_quaternion())
		clip.rotation_track_insert_key(tracks[1], t, (up.inverse()*down).get_rotation_quaternion())
		clip.rotation_track_insert_key(tracks[2], t, (down.inverse()*foot.basis).get_rotation_quaternion())


## Только поперечная ширина. Сохраняем длину шага, фазу касания,
## высоту пятки и перекат носка. GroundStep уже видит новые следы.
static func _narrow(sk: Skeleton3D, source: Animation, width: float) -> Animation:
	var clip := source.duplicate() as Animation
	var frames := ceili(source.length*30.)
	var hips := sk.find_bone("Hips")
	for side: String in ["Left", "Right"]:
		var top := sk.find_bone(side+"UpperLeg")
		var mid := sk.find_bone(side+"LowerLeg")
		var end := sk.find_bone(side+"Foot")
		var leg := Support.new(sk, source, clip, side, Vector3.ZERO, true)
		var sign_x := 1. if side == "Left" else -1.
		var center := 0.
		for i: int in 12:
			center += NoahFigure.bone_pose_at(source, sk, end, source.length*i/12.).origin.x/12.
		var shift := maxf(0., sign_x*center - width*.5)
		for i: int in frames+1:
			var t := source.length*i/frames
			var hip := NoahFigure.bone_pose_at(source, sk, hips, t)
			var thigh := NoahFigure.bone_pose_at(source, sk, top, t)
			var knee := NoahFigure.bone_pose_at(source, sk, mid, t)
			var ankle := NoahFigure.bone_pose_at(source, sk, end, t)
			var axis := thigh.origin.direction_to(ankle.origin)
			leg.pole = (knee.origin-thigh.origin).slide(axis).normalized()
			if leg.pole.is_zero_approx():
				leg.pole = Vector3.BACK
			leg.upper = thigh.basis
			leg.lower = knee.basis
			leg.foot = ankle
			var amount := clampf(sign_x*ankle.origin.x-width*.3, 0., shift)
			leg.foot.origin.x -= sign_x*amount
			leg.foot.basis = Basis(Vector3.UP, -sign_x*amount*.9)*ankle.basis
			leg.keyframe(clip, hip, t)
	return clip


static func _idle_position(pose: Transform3D, p: Dictionary, axis: Vector3, left: Support, right: Support, t: float) -> Vector3:
	var phase: float = TAU * (p.phase + p.cycles * t)
	var shift := axis * float(p.sway) * .01 * sin(phase)
	pose.origin.x = shift.x
	pose.origin.z = shift.z
	var rise := minf(left.height(pose, p.reach), right.height(pose, p.reach))
	pose.origin.y += minf(.055, rise) + .004 * sin(phase*2.)
	return pose.origin


## Подготовка клипа при первом подключении. Бросок использует те же точки
## опоры, но сохраняет записанное движение таза и момент выпуска ножа.
static func planted(sk: Skeleton3D, original: Animation, id: String, stance: Animation = null) -> Animation:
	var p: Dictionary = data.balance[id]
	var base := original if stance == null else stance
	var clip := original.duplicate() as Animation
	var width := float(p.width) * .01
	var depth := sqrt(pow(float(p.span) * .01, 2.) - width*width)
	var axis := Vector3(width, 0., depth).normalized()
	var offset := Vector3(width, 0., depth)*.5
	var left := Support.new(sk, base, clip, "Left", offset)
	var right := Support.new(sk, base, clip, "Right", -offset)
	# В начале стойки резчика после переноса на другой скелет одна нога
	# ещё поднята. Не фиксируем её в воздухе на весь цикл ожидания.
	if id == "goblin" and right.foot.origin.y - left.foot.origin.y > .035:
		# При этом развороте подошва справа на 9,4 мм ниже относительно щиколотки.
		right.foot.origin.y = left.foot.origin.y + .0094
	var root := sk.find_bone("Hips")
	var track := clip.find_track(^"%GeneralSkeleton:Hips", Animation.TYPE_POSITION_3D)
	for j: int in range(clip.track_get_key_count(track)-1, -1, -1):
		clip.track_remove_key(track,j)
	var frames := ceili(original.length * 30.)
	var release := original.get_marker_time(&"release") if stance != null and original.has_marker(&"release") else INF
	var ready := Vector3.ZERO
	if release < original.length:
		ready = _idle_position(NoahFigure.bone_pose_at(base, sk, root, 0.), p, axis, left, right, 0.)
	for i: int in frames + 1:
		var t := original.length * i / frames
		var pose := NoahFigure.bone_pose_at(original, sk, root, t)
		if stance == null:
			pose.origin = _idle_position(pose, p, axis, left, right, float(i) / frames)
		elif t > release:
			pose.origin = pose.origin.lerp(ready, smoothstep(release, original.length, t))
			pose.origin.y += minf(0., minf(left.height(pose, .996), right.height(pose, .996)))
		else:
			# В начале и конце броска возвращаем высоту новой стойки.
			var rest := NoahFigure.bone_pose_at(base, sk, root, 0.)
			rest.origin = Vector3.ZERO
			var height := minf(left.height(rest, p.reach), right.height(rest, p.reach))
			var edge := smoothstep(0., .18, minf(t, original.length-t))
			pose.origin.y = lerpf(minf(pose.origin.y+.055, height), pose.origin.y, edge)
			pose.origin.y += minf(0., minf(left.height(pose, .996), right.height(pose, .996)))
		clip.position_track_insert_key(track, t, pose.origin/sk.motion_scale)
		left.keyframe(clip, pose, t)
		right.keyframe(clip, pose, t)
	return clip
