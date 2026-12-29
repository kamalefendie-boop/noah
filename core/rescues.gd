class_name Rescues
extends RefCounted
## Спасение по миру (каркас, раздел 17; #141). Пометок на событиях нет: система засчитывает спасение,
## если (1) в прошлой жизни Ной видел смерть человека или его тело — голова помнит, кто, на каком шаге
## и кто убил (Head.deaths_seen); (2) в этой жизни человек пережил тот шаг на
## stress.json → rescue_margin_minutes и он на месте; (3) в этой жизни Ной был связан с ним или с его
## убийцей — в журнале изменений Отклика есть «Ной действовал на него» (noah_acted) или долг между
## ними (relation_changed). Ложные срабатывания допустимы. Одно спасение одного человека от одной
## смерти — раз за арку (Head.rescued, ключ «кто:шаг»). Даёт облегчение вида rescue; долг спасённого
## (#125) и копилка (#120) читают Head.rescued.

## Если в данных арки нет rescue_margin_minutes (серая арка до перевода на каркас, #129).
const DEFAULT_MARGIN_MINUTES: int = 60


## Ной действовал на человека (действие, разговор, удар, откуп): запись в журнале Отклика, одна на
## человека за жизнь. Вызывать только из логики мира.
static func note_acted(who: String) -> void:
	if who == "" or who == "noah" or not WorldState.npcs.has(who) or acted_on(who):
		return
	Responses.record("noah_acted", {"who": who})


## В этой жизни Ной был связан с человеком (журнал Отклика).
static func acted_on(who: String) -> bool:
	for ch: Dictionary in ResponsesState.of().changes:
		var p: Dictionary = ch["participants"]
		if str(p.get("who", "")) != who:
			continue
		# Связь — поступок Ноя или долг между ними; сдвиг доверия или страха (#247) связью не считается:
		# его даёт и Молва без Ноя.
		if ch["type"] == "noah_acted" or (ch["type"] == "relation_changed" and str(p.get("other", "")) == "noah" \
				and str(p.get("relation", "")) == "debt"):
			return true
	return false


## Конец шага (World._after_step): шаг смерти людей — в мир; смерть или тело, которые видит Ной, —
## в голову; раз в игровую минуту — проверка спасений.
static func after_step() -> void:
	if DeathMark.pending():
		return  # мир этого шага откатится
	for who: String in WorldState.npcs:
		if str(WorldState.npcs[who]["out"]) == "dead" and not WorldState.dead_at.has(who):
			WorldState.dead_at[who] = {"step": WorldState.step, "by": _executor(who)}
	if RunState.building or RunState.simulating:
		return
	for who: String in WorldState.dead_at:
		var d: Dictionary = WorldState.dead_at[who]
		if Head.saw_death_of(who,int(d["step"])) and Head.life_pages.in_this_life(who,"lost"):
			continue
		if Perception.can_see("noah", who):
			Head.note_death_seen(who, int(d["step"]), str(d["by"]))
	if WorldState.step % Clock.STEPS_PER_MINUTE == 0:
		_check()


static func margin_steps() -> int:
	return int(ArcData.stress_data().get("rescue_margin_minutes", DEFAULT_MARGIN_MINUTES)) * Clock.STEPS_PER_MINUTE


static func _check() -> void:
	for seen: Dictionary in Head.deaths_seen:
		var who: String = seen["who"]
		var key: String = "%s:%d" % [who, int(seen["step"])]
		var rewarded := Head.rescued.has(key)
		var page: Dictionary = Head.life_pages.sketches()
		var remembered: bool = page.get("losses",{}).has(key) or page.get("people",{}).get(who,{}).has("legacy_loss")
		if rewarded and (not remembered or Head.life_pages.in_this_life(who,"saved")):
			continue
		if not WorldState.npcs.has(who) or str(WorldState.npcs[who]["out"]) != "":
			continue
		if WorldState.step < int(seen["step"]) + margin_steps():
			continue
		var by: String = seen["by"]
		if not acted_on(who) and not (WorldState.npcs.has(by) and acted_on(by)):
			continue
		# Одно и то же спасение можно вспомнить в двух жизнях. Награда остаётся разовой.
		if remembered:
			Head.life_pages.episode(who,"saved")
		if rewarded:
			continue
		Head.rescued.append(key)
		Head.dirty = true
		Growth.relieve("rescue:" + key, "rescue")


## Кто убил: в бою — последний, кто ранил (код человека, noah, kind:вид); убийство Ноем вне боя —
## noah; иначе неизвестно.
static func _executor(who: String) -> String:
	for c: Dictionary in [WorldState.combat, WorldState.quiet_combat]:
		if c.is_empty():
			continue
		var units: Dictionary = c["units"]
		for uid: String in units:
			var u: Dictionary = units[uid]
			if str(u.get("npc", "")) != who:
				continue
			var by: String = str(u.get("hurt_by", ""))
			if by == "" or by == Combat.NOAH or not units.has(by):
				return by
			var killer: Dictionary = units[by]
			if str(killer.get("npc", "")) != "":
				return str(killer["npc"])
			return "kind:" + str(killer.get("kind", ""))
	for m: Dictionary in WorldState.murders:
		if str(m["who"]) == who and bool(m["killed"]):
			return "noah"
	return ""
