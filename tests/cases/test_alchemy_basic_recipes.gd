extends RefCounted
## Basic alchemy matches upstream SPD: any 3 seeds make a potion
## (Potion.SeedToPotion) and one scroll makes two of its runestone
## (Scroll.ScrollToStone). The old inverted stone -> scroll list is gone, so
## two Stones of Augmentation can no longer mint a Scroll of Upgrade.


func run(t: Object) -> void:
	var prev_limited: Dictionary = GameManager.limited_drops.duplicate(true)
	GameManager.limited_drops.clear()
	_test_stones_no_longer_make_scrolls(t)
	_test_upgrade_makes_two_enchantment_stones(t)
	_test_every_scroll_maps_to_a_stone(t)
	_test_single_seed_type_gives_its_potion(t)
	_test_mixed_seeds_always_give_a_potion(t)
	_test_seed_slot_rules(t)
	_test_cooking_hp_counter(t)
	_test_known_recipe_rows(t)
	GameManager.limited_drops = prev_limited


func _stack(item_id: String, qty: int) -> Item:
	var item: Item = Generator.create_item(item_id)
	item.quantity = qty
	return item


func _test_stones_no_longer_make_scrolls(t: Object) -> void:
	var aug: Item = Recipe.ScrollToStone.make_stone("augmentation")
	aug.quantity = 2
	t.check(Recipe.find_recipe([aug, aug]) == null, "two augmentation stones match no recipe")
	var aug_a: Item = Recipe.ScrollToStone.make_stone("augmentation")
	var aug_b: Item = Recipe.ScrollToStone.make_stone("augmentation")
	t.check(Recipe.find_recipe([aug_a, aug_b]) == null, "two separate augmentation stones match no recipe")
	t.check(Recipe.find_recipe_for("upgrade") == null, "no recipe produces a Scroll of Upgrade")


func _test_upgrade_makes_two_enchantment_stones(t: Object) -> void:
	var hero: Hero = Hero.new()
	var scroll: Item = _stack("upgrade", 2)
	hero.belongings.add_item(scroll)
	var recipe: Recipe = Recipe.find_recipe([scroll])
	t.check(recipe is Recipe.ScrollToStone, "a lone scroll matches ScrollToStone")
	var result: Item = recipe.craft(hero, [scroll])
	t.check(result is Stone, "Scroll of Upgrade brews a Stone, not the same-id scroll")
	t.check(result != null and result.item_id == "enchantment", "Upgrade becomes Stone of Enchantment")
	t.check(result != null and result.quantity == 2, "one scroll yields two stones")
	t.check(scroll.quantity == 1, "exactly one scroll is consumed")
	t.check(scroll.is_identified(), "the brewed scroll is identified")
	hero.free()


func _test_every_scroll_maps_to_a_stone(t: Object) -> void:
	for scroll_id: String in Recipe.ScrollToStone.STONES.keys():
		var scroll: Item = Generator.create_item(scroll_id)
		t.check(scroll is Scroll, "%s is a scroll" % scroll_id)
		t.check(Recipe.find_recipe([scroll]) is Recipe.ScrollToStone, "%s converts to stones" % scroll_id)
		var stone: Item = Recipe.ScrollToStone.make_stone(Recipe.ScrollToStone.STONES[scroll_id])
		t.check(stone is Stone, "%s maps to a real stone" % scroll_id)
	t.check(Recipe.find_recipe([Generator.create_item("rage")]) == null, "Rage has no stone (Aggression unported)")


func _test_single_seed_type_gives_its_potion(t: Object) -> void:
	var hero: Hero = Hero.new()
	var seeds: Item = _stack("seed_of_icecap", 3)
	hero.belongings.add_item(seeds)
	var slots: Array = [seeds, seeds, seeds]
	var recipe: Recipe = Recipe.find_recipe(slots)
	t.check(recipe is Recipe.SeedToPotion, "one stack in three slots matches SeedToPotion")
	t.check(recipe.preview_name(slots) == Generator.create_item("frost").item_name, "preview names the matching potion")
	var result: Item = recipe.craft(hero, slots)
	t.check(result != null and result.item_id == "frost", "three icecap seeds brew Frost")
	t.check(result != null and result.is_identified(), "a single-type brew is identified")
	t.check(hero.belongings.count_item("seed_of_icecap") == 0, "all three seeds are consumed")
	hero.free()


func _test_mixed_seeds_always_give_a_potion(t: Object) -> void:
	seed(4242)
	var all_potions: bool = true
	for _i: int in range(40):
		var hero: Hero = Hero.new()
		var a: Item = _stack("seed_of_firebloom", 1)
		var b: Item = _stack("seed_of_fadeleaf", 1)
		var c: Item = _stack("seed_of_stormvine", 1)
		for item: Item in [a, b, c]:
			hero.belongings.add_item(item)
		var recipe: Recipe = Recipe.find_recipe([a, b, c])
		var result: Item = recipe.craft(hero, [a, b, c]) if recipe != null else null
		if not (result is Potion):
			all_potions = false
		hero.free()
	t.check(all_potions, "three different seeds always brew a potion")
	randomize()


func _test_seed_slot_rules(t: Object) -> void:
	var two: Item = _stack("seed_of_sungrass", 2)
	t.check(Recipe.find_recipe([two, two]) == null, "two seeds are not enough")
	t.check(Recipe.find_recipe([two, two, two]) == null, "a stack of 2 can't fill three slots")
	var stone: Item = Recipe.ScrollToStone.make_stone("blink")
	t.check(Recipe.find_recipe([two, two, stone]) == null, "a non-seed slot breaks the seed recipe")


func _test_cooking_hp_counter(t: Object) -> void:
	GameManager.limited_drops.clear()
	var hero: Hero = Hero.new()
	var seeds: Item = _stack("seed_of_sungrass", 3)
	hero.belongings.add_item(seeds)
	var result: Item = Recipe.find_recipe([seeds, seeds, seeds]).craft(hero, [seeds, seeds, seeds])
	t.check(result != null and result.item_id == "healing", "first sungrass brew is Healing")
	t.check(GameManager.get_limited_drop_count("cooking_hp") == 1, "brewed Healing counts toward COOKING_HP")
	hero.free()


func _test_known_recipe_rows(t: Object) -> void:
	var rows: Array[Dictionary] = Recipe.get_known_recipes()
	t.check(rows.size() == 1 + Recipe.ScrollToStone.STONES.size(), "one seed row plus one row per scroll")
	for row: Dictionary in rows:
		t.check(row.get("output_name", "") != "", "every recipe row names its output")
