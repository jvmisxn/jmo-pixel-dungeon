class_name Tengu
extends Mob
## Second boss (depth 10). Teleports around, throws shurikens, sets traps.

var teleport_cooldown: int = 0
const TELEPORT_INTERVAL: int = 3
var phase: int = 1  # Phase 2 at half HP
const PHASE_2_SHURIKEN_BONUS: float = 4.0

func _init() -> void:
	super._init()
	mob_id = "tengu"
	mob_name = "Tengu"
	description = "A famous and enigmatic assassin, named for the mask grafted to his face.\n\nTengu is held down with large clasps on his wrists and knees, though he seems to have gotten rid of his chains long ago.\n\nHe will try to use traps, deceptive magic, and precise attacks to eliminate the only thing stopping his escape: you."
	setup(160, 20, 15, 6, 14, 8)
	xp_value = 40
	max_level = 15
	awareness = 1.0
	aggro_range = 99
	base_speed = 1.3
	state = AIState.HUNTING

func _act_hunting() -> void:
	if target == null or not target.is_alive:
		_find_hero_target()
		if target == null:
			spend_turn()
			return

	teleport_cooldown = maxi(0, teleport_cooldown - 1)

	# Phase transition
	@warning_ignore("integer_division")
	if phase == 1 and hp <= hp_max / 2:
		phase = 2
		_teleport_away()
		if MessageLog:
			MessageLog.add_warning("Tengu becomes more aggressive!")
		spend_turn()
		return

	# Throw shuriken at range
	var dist: int = distance_to(target.pos)
	if dist >= 2 and dist <= 6 and can_see(target.pos):
		_throw_shuriken()
		# Teleport away after attacking
		if teleport_cooldown <= 0:
			_teleport_away()
		spend_attack()
		return

	# If adjacent, melee then teleport
	if is_adjacent(target.pos):
		attack(target)
		if teleport_cooldown <= 0:
			_teleport_away()
		spend_attack()
		return

	_move_toward(target.pos)
	spend_move()

func _throw_shuriken() -> void:
	did_visible_action = true
	if target == null:
		return
	if MessageLog:
		MessageLog.add_negative("Tengu hurls a shuriken!")
	# Upstream Tengu's ranged attack is a normal attack: it rolls to hit and
	# goes through armor, rather than landing a flat roll every time.
	var bonus: float = PHASE_2_SHURIKEN_BONUS if phase == 2 else 0.0
	attack(target, 1.0, bonus)

func _teleport_away() -> void:
	teleport_cooldown = TELEPORT_INTERVAL
	did_visible_action = true
	if level == null:
		return
	for _attempt: int in range(30):
		var random_pos: int = randi_range(0, ConstantsData.LENGTH - 1)
		if level.has_method("is_passable") and level.is_passable(random_pos):
			if level.has_method("find_char_at") and level.find_char_at(random_pos) == null:
				var dist_from_hero: int = 0
				if target:
					var dx: int = absi(ConstantsData.pos_to_x(random_pos) - ConstantsData.pos_to_x(target.pos))
					var dy: int = absi(ConstantsData.pos_to_y(random_pos) - ConstantsData.pos_to_y(target.pos))
					dist_from_hero = maxi(dx, dy)
				if dist_from_hero >= 3:
					pos = random_pos
					return

func _find_hero_target() -> void:
	var heroes: Array[Char] = _find_visible_heroes()
	if not heroes.is_empty():
		target = heroes[0]

func _on_death(source: Variant) -> void:
	if MessageLog:
		MessageLog.add_positive("Tengu is defeated! The prison gates open.")
	if level and level.has_method("unseal"):
		level.unseal()
	# Upstream Tengu.die drops Tengu's Mask; this port's subclass item is
	# the Potion of Mastery.
	if level and level.has_method("drop_item") and Generator:
		var mastery: Variant = Generator.create_item("mastery")
		if mastery != null:
			level.drop_item(pos, mastery)
	super._on_death(source)

func serialize() -> Dictionary:
	var data: Dictionary = super.serialize()
	data["teleport_cooldown"] = teleport_cooldown
	data["phase"] = phase
	return data

func deserialize(data: Dictionary) -> void:
	super.deserialize(data)
	teleport_cooldown = int(data.get("teleport_cooldown", teleport_cooldown))
	phase = int(data.get("phase", phase))
