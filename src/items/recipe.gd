class_name Recipe
extends RefCounted
## An alchemy recipe. Each ingredient slot holds one unit of an item; the same
## stack may fill several slots while it has enough quantity. Subclasses match
## ingredient patterns the way upstream Recipe classes do (SeedToPotion,
## ScrollToStone); the base class is a fixed-ingredient recipe built by make().

var ingredients: Array[String] = []
var result_id: String = ""
var energy_cost: int = 0

static func make(p_ingredients: Array[String], p_result: String, p_energy: int) -> Recipe:
	var recipe: Recipe = Recipe.new()
	recipe.ingredients = p_ingredients
	recipe.result_id = p_result
	recipe.energy_cost = p_energy
	return recipe

## Whether these ingredient slots match this recipe. Base: the slot ids are
## exactly this recipe's ingredient ids, in any order.
func can_craft(available_items: Array) -> bool:
	if available_items.size() != ingredients.size() or not _slots_have_stock(available_items):
		return false
	var needed: Dictionary[String, int] = {}
	for ing_id: String in ingredients:
		needed[ing_id] = needed.get(ing_id, 0) + 1
	for item: Variant in available_items:
		var item_id: String = _item_id_of(item)
		if needed.get(item_id, 0) <= 0:
			return false
		needed[item_id] -= 1
	return true

## Consume one unit per ingredient slot and return the result, or null when the
## slots don't match.
func craft(hero: Hero, available_items: Array) -> Item:
	if hero == null or hero.belongings == null or not can_craft(available_items):
		return null
	for item: Variant in available_items:
		if item.quantity > 1:
			item.quantity -= 1
		else:
			hero.belongings.remove_item(item)
	var result: Item = _brew(available_items)
	if result == null:
		push_error("Recipe.craft: failed to create a result.")
	return result

## Build the result item. Ingredients are already consumed.
func _brew(_available_items: Array) -> Item:
	return Generator.create_item(result_id)

## The item shown in the alchemy window before brewing, or null when the result
## isn't known ahead of time.
func preview_item(_available_items: Array) -> Item:
	return Generator.create_item(result_id)

## The result label shown in the alchemy window before brewing.
func preview_name(_available_items: Array) -> String:
	return get_output_name()

## Rows for the known-recipe list: {input_names, output_name, energy_cost, result_id}.
func describe_rows() -> Array[Dictionary]:
	return [{
		"input_names": get_input_names(),
		"output_name": get_output_name(),
		"energy_cost": energy_cost,
		"result_id": result_id,
	}]

func get_input_names() -> Array[String]:
	var names: Array[String] = []
	for ing_id: String in ingredients:
		names.append(_display_name_for_id(ing_id))
	return names

func get_output_name() -> String:
	return _display_name_for_id(result_id)

func get_description() -> String:
	return "%s -> %s" % [", ".join(get_input_names()), get_output_name()]

static func get_all_recipes() -> Array[Recipe]:
	var recipes: Array[Recipe] = []
	recipes.append(SeedToPotion.new())
	recipes.append(ScrollToStone.new())
	return recipes

static func find_craftable(available_items: Array) -> Array[Recipe]:
	var craftable: Array[Recipe] = []
	for recipe: Recipe in get_all_recipes():
		if recipe.can_craft(available_items):
			craftable.append(recipe)
	return craftable

static func find_recipe_for(result_item_id: String) -> Recipe:
	for recipe: Recipe in get_all_recipes():
		if recipe.result_id == result_item_id:
			return recipe
	return null

static func find_recipe(ingredients_list: Array) -> Recipe:
	for recipe: Recipe in get_all_recipes():
		if recipe.can_craft(ingredients_list):
			return recipe
	return null

static func get_known_recipes() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for recipe: Recipe in get_all_recipes():
		result.append_array(recipe.describe_rows())
	return result

## True when no stack fills more slots than its quantity.
static func _slots_have_stock(available_items: Array) -> bool:
	if available_items.is_empty():
		return false
	var uses: Dictionary = {}
	for item: Variant in available_items:
		if item == null or not (item is Item):
			return false
		uses[item] = int(uses.get(item, 0)) + 1
	for item: Variant in uses.keys():
		if int(uses[item]) > maxi(1, int(item.quantity)):
			return false
	return true

static func _item_id_of(item: Variant) -> String:
	if item == null or item.get("item_id") == null:
		return ""
	return str(item.item_id)

static func _display_name_for_id(item_id: String) -> String:
	var item: Item = Generator.create_item(item_id)
	if item != null:
		return item.item_name
	return item_id.replace("_", " ").capitalize()


## Upstream Potion.SeedToPotion: any 3 seeds make a potion. One seed type gives
## that seed's potion, identified. Two types roll a random potion 1 in 4, three
## types 1 in 2; otherwise a random slot's seed decides. Each healing result
## raises the chance that the next one rerolls (LimitedDrops.COOKING_HP).
class SeedToPotion:
	extends Recipe

	## Dreamfoil stands in for upstream Mageroyal (Purity).
	const TYPES: Dictionary[String, String] = {
		"seed_of_blindweed": "invisibility",
		"seed_of_dreamfoil": "purity",
		"seed_of_earthroot": "paralytic_gas",
		"seed_of_fadeleaf": "mind_vision",
		"seed_of_firebloom": "liquid_flame",
		"seed_of_icecap": "frost",
		"seed_of_rotberry": "strength",
		"seed_of_sorrowmoss": "toxic_gas",
		"seed_of_starflower": "experience",
		"seed_of_stormvine": "levitation",
		"seed_of_sungrass": "healing",
		"seed_of_swiftthistle": "haste",
	}
	const COOKING_HP_KEY: String = "cooking_hp"

	func can_craft(available_items: Array) -> bool:
		if available_items.size() != 3 or not Recipe._slots_have_stock(available_items):
			return false
		for item: Variant in available_items:
			if not (item is SeedItem) or not TYPES.has(Recipe._item_id_of(item)):
				return false
		return true

	func _brew(available_items: Array) -> Item:
		var seed_ids: Array[String] = _distinct_seed_ids(available_items)
		var result: Item = null
		if (seed_ids.size() == 2 and randi() % 4 == 0) or (seed_ids.size() == 3 and randi() % 2 == 0):
			result = Generator.random_potion_using_defaults()
		else:
			var picked: Variant = available_items[randi() % available_items.size()]
			result = Generator.create_item(TYPES[Recipe._item_id_of(picked)])
		if seed_ids.size() == 1 and result != null:
			result.identify()
		var cooked_hp: int = GameManager.get_limited_drop_count(COOKING_HP_KEY) if GameManager else 0
		while result != null and result.item_id == "healing" and randi() % 10 < cooked_hp:
			result = Generator.random_potion_using_defaults()
		if result != null and result.item_id == "healing" and GameManager:
			GameManager.count_limited_drop(COOKING_HP_KEY)
		return result

	func preview_item(_available_items: Array) -> Item:
		return null

	func preview_name(available_items: Array) -> String:
		var seed_ids: Array[String] = _distinct_seed_ids(available_items)
		if seed_ids.size() == 1:
			return Recipe._display_name_for_id(TYPES[seed_ids[0]])
		return "Random potion"

	func describe_rows() -> Array[Dictionary]:
		return [{
			"input_names": ["Any 3 seeds"] as Array[String],
			"output_name": "Potion (3 of one seed give its potion)",
			"energy_cost": 0,
			"result_id": "",
		}]

	func _distinct_seed_ids(available_items: Array) -> Array[String]:
		var ids: Array[String] = []
		for item: Variant in available_items:
			var item_id: String = Recipe._item_id_of(item)
			if item_id != "" and not ids.has(item_id):
				ids.append(item_id)
		return ids


## Upstream Scroll.ScrollToStone: one scroll becomes two of its runestone and
## identifies the scroll. Remove Curse maps to Disarming, the port's stand-in
## for the unported Stone of Detect Magic; Rage is skipped because Stone of
## Aggression is unported.
class ScrollToStone:
	extends Recipe

	const STONES: Dictionary[String, String] = {
		"identify": "intuition",
		"lullaby": "deepened_sleep",
		"magic_mapping": "clairvoyance",
		"mirror_image": "flock",
		"retribution": "blast",
		"recharging": "shock",
		"remove_curse": "disarming",
		"teleportation": "blink",
		"terror": "fear",
		"transmutation": "augmentation",
		"upgrade": "enchantment",
	}
	const STONES_PER_SCROLL: int = 2

	func can_craft(available_items: Array) -> bool:
		if available_items.size() != 1 or not Recipe._slots_have_stock(available_items):
			return false
		var item: Variant = available_items[0]
		return item is Scroll and STONES.has(Recipe._item_id_of(item))

	func _brew(available_items: Array) -> Item:
		var scroll: Item = available_items[0]
		scroll.identify()
		var stone: Item = make_stone(STONES[scroll.item_id])
		if stone != null:
			stone.quantity = STONES_PER_SCROLL
		return stone

	func preview_item(available_items: Array) -> Item:
		var scroll: Item = available_items[0]
		if ItemCatalog and not ItemCatalog.is_item_known(scroll.item_id):
			return null
		var stone: Item = make_stone(STONES[scroll.item_id])
		if stone != null:
			stone.quantity = STONES_PER_SCROLL
		return stone

	func preview_name(available_items: Array) -> String:
		var preview: Item = preview_item(available_items)
		if preview == null:
			return "%dx runestone" % STONES_PER_SCROLL
		return "%dx %s" % [STONES_PER_SCROLL, preview.item_name]

	func describe_rows() -> Array[Dictionary]:
		var rows: Array[Dictionary] = []
		for scroll_id: String in STONES.keys():
			var stone: Item = make_stone(STONES[scroll_id])
			rows.append({
				"input_names": [Recipe._display_name_for_id(scroll_id)] as Array[String],
				"output_name": "%dx %s" % [STONES_PER_SCROLL, stone.item_name if stone != null else STONES[scroll_id]],
				"energy_cost": 0,
				"result_id": STONES[scroll_id],
			})
		return rows

	## Stone.create directly: Generator.create_item("enchantment") resolves to
	## the scroll (scroll ids are checked before stones). Decorated the way
	## Generator.create_item decorates its results.
	static func make_stone(stone_id: String) -> Item:
		var stone: Item = Stone.create(stone_id)
		if stone == null:
			return null
		if Generator.SPRITE_INDICES.has(stone_id):
			stone.sprite_index = Generator.SPRITE_INDICES[stone_id]
		if ItemAppearance:
			ItemAppearance.apply_appearance(stone)
		if ItemCatalog:
			ItemCatalog.apply_knowledge(stone)
		return stone
