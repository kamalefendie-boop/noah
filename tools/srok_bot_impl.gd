extends RefCounted
## Ход бота для srok_bot.gd: грузится после автозагрузок. Бой ведёт tools/fuzz_loop_impl.gd.
var Loop: GDScript = load("res://tools/fuzz_loop_impl.gd")
var ev: Dictionary = {}
var says: Dictionary = {}
var acts: Dictionary = {}
var ends: Dictionary = {}
var deaths: Dictionary = {}
var fights: Dictionary = {}

func run() -> void:
	ArcData.arcs_override = [{"id": "srok", "dir": "res://data/srok/", "title": "x"}]
	ArcData.clear_cache()
	ArcData.use_arc("srok")
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	root.get_node("World").call("load_arc")
	LoopManager.reset("user://bot_save.json")
	Outcomes.reset("user://bot_gift.json")
	Catches.interactive = true
	Timeline.fired.connect(func(id: String, _l: String) -> void: ev[id] = true)
	var asked: Dictionary[String, String] = {"point": "rp0", "seed": "1", "runs": "1"}
	for arg: String in OS.get_cmdline_user_args():
		var pair: PackedStringArray = arg.trim_prefix("--").split("=")
		if pair.size() == 2 and asked.has(pair[0]):
			asked[pair[0]] = pair[1]
	var from: int = int(asked["seed"])
	var n: int = int(asked["runs"])
	var point: String = asked["point"]
	for sd: int in range(from, from + n):
		play(sd, point)
		print("ИТОГ ", sd, " ", point, " ", ends, " смерти ", deaths, " бои ", fights)
	var never: Array = Timeline.events.keys().filter(func(id: String) -> bool: return not ev.has(id))
	print("Событий не случилось: ", never.size(), " ", never)


func play(sd: int, point: String) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = sd
	Head.new_game(sd, ArcData.first_point_id())
	WorldState.restore(Snapshots.for_point(point))
	Recorder.start_life()
	World.clear_queue()
	if sd % 2 == 0:
		for f: Dictionary in ArcData.facts():
			Knowledge.learn(str(f["id"]))
	if point == "rp4" and sd % 3 == 1:
		for x: String in ["clear:ulrich_bound", "set:ulrich_free", "trust:ulrich+3", "clear:veronika_blamed", "out:gans=", "clear:edge_dead", "out:patrol_2="]:
			World.apply(x)
	var stuck: int = 0
	var was: int = -1
	var nd: int = 0
	for i: int in 260000:
		if WorldState.arc_outcome != "":
			ends[WorldState.arc_outcome] = int(ends.get(WorldState.arc_outcome, 0)) + 1
			return
		if Head.deaths.size() > nd:
			nd = Head.deaths.size()
			var k: String = str(Head.last_death()["cause"])
			deaths[k] = int(deaths.get(k, 0)) + 1
			if nd > 9:
				ends["много смертей"] = int(ends.get("много смертей", 0)) + 1
				return
		if not WorldState.combat.is_empty():
			fights[str(WorldState.combat["id"])] = int(fights.get(str(WorldState.combat["id"]), 0)) + 1
		var c: String = choose(rng)
		if c != "":
			World.submit(c)
		World.step()
		if WorldState.step == was:
			stuck += 1
			if stuck > 3000:
				print("ВСТАЛО seed %d шаг %d %s бой %s диалог %s карта %s" % [sd, WorldState.step, Clock.step_to_time(WorldState.step), WorldState.combat.get("id", ""), WorldState.dialogue, Head.get("cards")])
				ends["встало"] = int(ends.get("встало", 0)) + 1
				return
		else:
			stuck = 0
			was = WorldState.step
	ends["не дошёл"] = int(ends.get("не дошёл", 0)) + 1

func choose(rng: RandomNumberGenerator) -> String:
	if not WorldState.combat.is_empty():
		return str(Loop.call("_combat_cmd", rng)) if Combat.waits_for_noah() else ""
	if Dialogues.is_open():
		var o: Array[Dictionary] = Dialogues.options()
		if o.is_empty():
			return ""
		var fresh: Array = o.filter(func(x: Dictionary) -> bool: return not says.has(str(x["id"])))
		var pick: Dictionary = (fresh if not fresh.is_empty() else o)[rng.randi_range(0, (fresh if not fresh.is_empty() else o).size() - 1)]
		says[str(pick["id"])] = true
		return "say:" + str(pick["id"])
	if Catches.offer_open():
		var b: Array[Dictionary] = Catches.options()
		return "" if b.is_empty() else "bribe:" + str(b[rng.randi_range(0, b.size() - 1)]["id"])
	if WorldState.busy_action != "" or Body.asleep():
		return ""
	var t: Dictionary = Clock.step_to_time(WorldState.step)
	var h: int = int(t["hour"])
	if not WorldState.path.is_empty():
		return ""
	if rng.randf() > 0.12:
		return ""
	var av: Array = Actions.available_all().map(func(a: Dictionary) -> String: return str(a["id"]))
	for food: String in ["eat_supper", "eat_bread"]:
		if av.has(food) and rng.randf() < 0.3:
			return "action:" + food
	if (h >= 23 or h < 5) and rng.randf() < 0.75:
		if av.has("sleep_bedding"):
			return "action:sleep_bedding"
		return "move:65,98"
	if rng.randf() < 0.45:
		var tl: Array[Dictionary] = Dialogues.available()
		if not tl.is_empty():
			return str(tl[rng.randi_range(0, tl.size() - 1)]["id"])
	if rng.randf() < 0.5:
		var good: Array = av.filter(func(a: String) -> bool: return not a.contains(":") and not acts.has(a) and a != "sleep_bedding")
		if good.is_empty():
			good = av.filter(func(a: String) -> bool: return not a.contains(":") and a != "sleep_bedding" and not a.begins_with("steal") and not a.begins_with("spike") and not a.begins_with("saw"))
		if not good.is_empty():
			var id: String = good[rng.randi_range(0, good.size() - 1)]
			acts[id] = true
			return "action:" + id
	if rng.randf() < 0.06:
		return "sneak:" + ("on" if rng.randf() < 0.4 else "off")
	# куда пойти: к человеку, к делу, по следу
	var r: float = rng.randf()
	if int(t["day"]) == 5 and h >= 7 and h < 17 and r < 0.7:
		if World.check("at:shchuka,lair_rim") and rng.randf() < 0.6:
			var way: Array = ["move:40,44", "move:20,44", "move:18,35", "move:42,22", "move:37,21"]
			return way[rng.randi_range(0, 4)]
		var sh: Vector2i = WorldState.person_cell("shchuka")
		return "move:%d,%d" % [sh.x + rng.randi_range(-2, 2), sh.y + rng.randi_range(1, 3)]
	if r < 0.55:
		var who: Array[String] = ArcData.npc_codes()
		var w: String = who[rng.randi_range(0, who.size() - 1)]
		if str(WorldState.npcs[w]["out"]) == "":
			var pc: Vector2i = WorldState.person_cell(w)
			if pc.y < 113:
				return "move:%d,%d" % [pc.x + rng.randi_range(-1, 1), pc.y + 1]
		return ""
	var zs: Array = ["campfire", "yard", "ford", "forest_edge", "kitchen_tent", "cart", "graves", "edge_bush", "parley", "wagon_edge"]
	var sp: Array = Schedules.spots[zs[rng.randi_range(0, zs.size() - 1)]]
	var cell: Vector2i = sp[rng.randi_range(0, sp.size() - 1)]
	return "move:%d,%d" % [cell.x, cell.y]
