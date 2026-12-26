extends GutTest
## Зрение в бою в обе стороны (#706): кого Ной видит и достанет ножом, тот, стоя к нему лицом, видит и Ноя.

const PROFILE: String = "user://test_two_way/"
## Бои, где у преград были «слепые» клетки: бот брал дуэль с одной из них за ход.
const FIGHTS: Array[String] = ["duel", "archers", "knight"]


func before_each() -> void:
	TestKit.reset(12345, true)


func after_each() -> void:
	WorldState.combat = {}
	TestKit.reset()


## Клетки, с которых Ной бросил бы нож в готового врага, а тот — лицом к нему и уже видел его — «не видит».
func _blind(c: Dictionary, uid: String) -> Array[Vector2i]:
	var at: Vector2i = Combat.pos(c, uid)
	var u: Dictionary = c["units"][uid]
	var facing: int = int(u["dir"])
	var out: Array[Vector2i] = []
	var far: int = CombatGrid.cells(CombatStrikes.THROW_RANGE, c)
	for y: int in range(-far, far + 1):
		for x: int in range(-far, far + 1):
			var from: Vector2i = at + Vector2i(x, y)
			if from == at or not CombatGrid.walkable(from, c) or not CombatStrikes.can_hit_from(c, from, at) \
					or Perception.view_range(CombatGrid.world(from, c)) < CombatStrikes.THROW_RANGE:
				continue  # из темноты бить честно: там Ноя и правда не видно
			if Combat.concealed(c, uid, Combat.NOAH, at, from):
				continue
			u["dir"] = Rules.dir_towards(at, from)
			if CombatOpen.why(c, uid, Combat.NOAH, from) == "unseen":
				out.append(from)
	u["dir"] = facing
	return out


func test_no_cell_hits_a_ready_enemy_unseen() -> void:
	ArenaSession.enter(PROFILE)
	for id: String in FIGHTS:
		assert_eq(ArenaSession.set_up(id), [] as Array[String])
		ArenaSession.begin(id)
		var c: Dictionary = WorldState.combat
		for uid: String in Combat.unit_ids(c):
			assert_eq(_blind(c, uid), [] as Array[Vector2i], "%s: %s" % [id, uid])
		WorldState.combat = {}
	ArenaSession.leave()


func test_the_line_and_the_smoke_are_the_same_both_ways() -> void:
	ArenaSession.enter(PROFILE)
	for id: String in FIGHTS:
		ArenaSession.set_up(id)
		ArenaSession.begin(id)
		var c: Dictionary = WorldState.combat
		var me: Vector2i = CombatGrid.noah(c)
		c["smoke"] = [[me.x + 2, me.y + 1, 9], [me.x - 1, me.y + 2, 9]]
		var bad: int = 0
		for y: int in range(-8, 9):
			for x: int in range(-8, 9):
				var to: Vector2i = me + Vector2i(x, y)
				if CombatGrid.clear(c, me, to) != CombatGrid.clear(c, to, me) or Combat.smoke_between(c, me, to) != Combat.smoke_between(c, to, me):
					bad += 1
		assert_eq(bad, 0, id)
		WorldState.combat = {}
	ArenaSession.leave()


## Сам по себе взгляд не всевидящий: стена, темнота и спина по-прежнему делают врага открытым.
func test_a_back_is_still_open() -> void:
	ArenaSession.enter(PROFILE)
	ArenaSession.set_up("duel")
	ArenaSession.begin("duel")
	var c: Dictionary = WorldState.combat
	var uid: String = Combat.unit_ids(c)[0]
	c["units"][uid]["dir"] = Rules.dir_towards(CombatGrid.noah(c), Combat.pos(c, uid))
	assert_eq(CombatOpen.why(c, uid, Combat.NOAH), "back")
	ArenaSession.leave()
