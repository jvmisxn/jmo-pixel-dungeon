extends RefCounted
## Seeded-run determinism (improvement plan: run_seed drives generation).
##
## Generating every floor of a run twice from the same run_seed must produce
## identical floors: terrain, floor items and starting mobs. A different seed
## must produce a different dungeon. Play rolls after generation stay random,
## so this only covers LevelFactory.create_for_run.

const SEED_A: int = 123456789
const SEED_B: int = 987654321
const MAX_TEST_DEPTH: int = 26


## Stable summary of a generated floor. Leaves out runtime ids that are
## unique per object rather than per seed.
func _fingerprint(level: Level) -> Dictionary:
	var heaps: Array = []
	for heap: Dictionary in level.heaps:
		var item: Variant = heap.get("item")
		heaps.append([
			heap.get("pos", -1),
			heap.get("type", -1),
			ConstantsData.get_prop(item, "item_id", "") if item != null else "",
			ConstantsData.get_prop(item, "level", 0) if item != null else 0,
			ConstantsData.get_prop(item, "quantity", 0) if item != null else 0,
		])
	var mobs: Array = []
	for mob: Variant in level.mobs:
		if mob == null or not is_instance_valid(mob):
			continue
		mobs.append([
			(mob as Object).get_script().resource_path,
			ConstantsData.get_prop(mob, "pos", -1),
		])
	return {
		"map": level.map.duplicate(),
		"entrance": level.entrance,
		"exit_pos": level.exit_pos,
		"feeling": level.feeling,
		"heaps": heaps,
		"mobs": mobs,
	}


func _free_mobs(level: Level) -> void:
	for mob: Variant in level.mobs:
		if mob is Node and is_instance_valid(mob):
			(mob as Node).free()
	level.mobs.clear()


## Build every floor of a fresh run with the given seed.
func _generate_run(run_seed: int) -> Array[Dictionary]:
	GameManager.run_seed = run_seed
	GameManager.limited_drops.clear()
	GameManager.quest_flags.clear()
	GameManager.reset_generator_for_run()
	var floors: Array[Dictionary] = []
	for depth: int in range(1, MAX_TEST_DEPTH + 1):
		GameManager.depth = depth
		var level: Level = LevelFactory.create_for_run(depth, run_seed)
		floors.append(_fingerprint(level))
		_free_mobs(level)
	return floors


func run(t: Object) -> void:
	var prev_depth: int = GameManager.depth
	var prev_seed: int = GameManager.run_seed
	var prev_limited: Dictionary = GameManager.limited_drops.duplicate(true)
	var prev_flags: Dictionary = GameManager.quest_flags.duplicate(true)
	var prev_decks: Dictionary = Generator.serialize_decks()

	t.check(LevelFactory.seed_for_depth(SEED_A, 3) == LevelFactory.seed_for_depth(SEED_A, 3),
		"seed_for_depth is stable for the same run seed and depth")
	t.check(LevelFactory.seed_for_depth(SEED_A, 3) != LevelFactory.seed_for_depth(SEED_A, 4),
		"seed_for_depth differs between depths")

	var first: Array[Dictionary] = _generate_run(SEED_A)
	var second: Array[Dictionary] = _generate_run(SEED_A)
	for i: int in range(first.size()):
		var depth: int = i + 1
		for key: String in first[i].keys():
			t.check(first[i][key] == second[i][key],
				"depth %d: same seed reproduces %s" % [depth, key])

	var other: Array[Dictionary] = _generate_run(SEED_B)
	var differing_floors: int = 0
	for i: int in range(first.size()):
		if first[i]["map"] != other[i]["map"]:
			differing_floors += 1
	t.check(differing_floors > 0,
		"a different seed changes the dungeon (%d floors differ)" % differing_floors)

	# Generation must hand the global RNG back unseeded, so play stays random.
	_free_mobs(LevelFactory.create_for_run(1, SEED_A))
	var roll_a: int = randi()
	_free_mobs(LevelFactory.create_for_run(1, SEED_A))
	var roll_b: int = randi()
	t.check(roll_a != roll_b, "global RNG is re-randomized after seeded generation")

	GameManager.depth = prev_depth
	GameManager.run_seed = prev_seed
	GameManager.limited_drops = prev_limited
	GameManager.quest_flags = prev_flags
	Generator.restore_decks(prev_decks)
