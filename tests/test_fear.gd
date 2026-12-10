extends GutTest
## Рычаг «страх» (аура смерти в разговорах, раздел 16): виден с «кошмаров»; слабый говорит
## больше, сильный злится; каждое использование растит witchcraft.


func before_each() -> void:
	TestKit.reset()


func _ids() -> Array[String]:
	var out: Array[String] = []
	for o: Dictionary in Dialogues.options():
		out.append(str(o["id"]))
	return out


func _stage(id: String) -> void:
	Head.stress = 0
	for st: Variant in Development.stages:
		if str((st as Dictionary)["id"]) == id:
			Head.stress = int((st as Dictionary)["from"])
	assert_eq(str((Development.stages[Development.stage_index()] as Dictionary)["id"]), id)


func _open(did: String) -> void:
	WorldState.dialogue = {"id": did, "node": str(Dialogues.dialogues[did]["start"]), "back": "", "fact": "", "option": ""}


func test_fear_appears_only_from_nightmares() -> void:
	_open("yon")
	assert_false(_ids().has("yon_fear"), "на «норме» страха нет")
	_stage("tremor")
	assert_false(_ids().has("yon_fear"), "и на «дрожи» нет")
	_stage("nightmares")
	assert_true(_ids().has("yon_fear"), "с «кошмаров» — есть")
	var o: Dictionary = {}
	for x: Dictionary in Dialogues.options():
		if str(x["id"]) == "yon_fear":
			o = x
	assert_eq(str(o["type"]), "fear")


func test_weak_talks_and_witchcraft_grows() -> void:
	_stage("nightmares")
	_open("yon")
	var w: int = WorldState.witchcraft
	Dialogues.command("say", "yon_fear")
	assert_eq(str(WorldState.dialogue["node"]), "afraid", "слабый говорит то, что иначе не сказал бы")
	assert_eq(WorldState.witchcraft, w + 1, "страх растит подозрение в колдовстве")
	assert_eq(str(WorldState.npc_state("yon", "mood")), "calm")


func test_strong_gets_angry() -> void:
	_stage("nightmares")
	_open("sivy")
	var w: int = WorldState.witchcraft
	Dialogues.command("say", "sivy_fear")
	assert_eq(str(WorldState.npc_state("sivy", "mood")), "angry", "сильный злится")
	assert_eq(str(WorldState.dialogue.get("node", "")), "angry", "и идёт в узел #angry")
	assert_eq(WorldState.witchcraft, w + 1)


func test_fear_not_said_below_its_stage() -> void:
	_open("yon")
	Dialogues.command("say", "yon_fear")
	assert_eq(str(WorldState.dialogue["node"]), "start", "реплики нет — выбор не проходит")
