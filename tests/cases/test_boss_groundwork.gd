extends RefCounted
## Boss groundwork: Char.take_damage honours is_invulnerable() overrides,
## Yog is shielded while a fist lives, the Dwarf King's summon slots free up
## when minions die, and Yog's laser / Tengu's shuriken roll to hit.

func _make_level() -> Level:
	var level := Level.new()
	level.depth = 20
	level.map.resize(ConstantsData.LENGTH)
	level.map.fill(ConstantsData.Terrain.EMPTY)
	level.entrance = ConstantsData.xy_to_pos(1, 1)
	level.exit_pos = ConstantsData.xy_to_pos(30, 30)
	level.build_flag_maps()
	return level

## A hostile dummy the bosses can target. Infinite evasion makes every
## attack roll miss, so a miss path is deterministic.
func _make_dummy(level: Level, pos: int, untouchable: bool) -> Mob:
	var dummy := Mob.new()
	dummy.mob_id = "rat"
	dummy.mob_name = "Dummy"
	dummy.setup(500, 1, 1000000 if untouchable else 0, 1, 1, 0)
	dummy.state = Mob.AIState.HUNTING
	dummy.pos = pos
	dummy.level = level
	return dummy

func run(t: Object) -> void:
	_test_yog_fist_shield(t)
	_test_king_summon_slots(t)
	_test_attack_rolls(t)

func _test_yog_fist_shield(t: Object) -> void:
	var level: Level = _make_level()
	var yog := Yog.new()
	yog.pos = ConstantsData.xy_to_pos(16, 16)
	yog.level = level
	level.add_mob(yog)
	yog.target = _make_dummy(level, ConstantsData.xy_to_pos(16, 24), false)

	t.check(not yog.is_invulnerable(null), "Yog is vulnerable before its fists exist")
	yog._spawn_fists()
	t.check(yog.has_live_fist(), "Yog spawns its fists")
	var before: int = yog.hp
	var dealt: int = yog.take_damage(50, null)
	t.check(dealt == 0 and yog.hp == before, "Yog takes no damage while a fist lives")

	for m: Variant in level.mobs.duplicate():
		if m is YogFist:
			(m as YogFist).take_damage(9999, null)
	t.check(not yog.has_live_fist(), "both fists are dead")
	dealt = yog.take_damage(50, null)
	t.check(dealt > 0 and yog.hp < before, "Yog takes damage once its fists are dead")

func _test_king_summon_slots(t: Object) -> void:
	var level: Level = _make_level()
	var king := DwarfKing.new()
	king.pos = ConstantsData.xy_to_pos(16, 16)
	king.level = level
	level.add_mob(king)
	king.target = _make_dummy(level, ConstantsData.xy_to_pos(16, 28), false)

	for _i: int in range(DwarfKing.MAX_UNDEAD):
		king._try_summon()
	t.check(king._count_live_undead() == DwarfKing.MAX_UNDEAD,
		"King has a full set of summoned undead")

	var victim: Skeleton = null
	for m: Variant in level.mobs:
		if m is Skeleton:
			victim = m as Skeleton
			break
	victim.take_damage(9999, null)
	t.check(king._count_live_undead() == DwarfKing.MAX_UNDEAD - 1,
		"a dead minion frees its summon slot")

	king.summon_cooldown = 0
	king._act_hunting()
	t.check(king._count_live_undead() == DwarfKing.MAX_UNDEAD,
		"King summons again after a minion dies")
	t.check(king.undead_count == DwarfKing.MAX_UNDEAD,
		"undead_count tracks the live minions after the refresh")

func _test_attack_rolls(t: Object) -> void:
	var level: Level = _make_level()

	var yog := Yog.new()
	yog.pos = ConstantsData.xy_to_pos(16, 16)
	yog.level = level
	var dodger: Mob = _make_dummy(level, ConstantsData.xy_to_pos(16, 20), true)
	yog.target = dodger
	yog._fire_laser()
	t.check(dodger.hp == dodger.hp_max, "Yog's laser can miss (rolls to hit)")
	var victim: Mob = _make_dummy(level, ConstantsData.xy_to_pos(16, 20), false)
	yog.target = victim
	yog._fire_laser()
	var lost: int = victim.hp_max - victim.hp
	t.check(lost >= 20 and lost <= 30, "Yog's laser deals 20-30 when it hits")

	var tengu := Tengu.new()
	tengu.pos = ConstantsData.xy_to_pos(4, 4)
	tengu.level = level
	var tengu_dodger: Mob = _make_dummy(level, ConstantsData.xy_to_pos(4, 8), true)
	tengu.target = tengu_dodger
	tengu._throw_shuriken()
	t.check(tengu_dodger.hp == tengu_dodger.hp_max, "Tengu's shuriken can miss (rolls to hit)")
