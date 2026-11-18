extends "res://tests/test_case.gd"

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func test_all_eight_awakening_choices_require_catalyst_and_show_evolved_description() -> void:
	assert_eq(CONTENT.arts.size(), 8)
	for art: Dictionary in CONTENT.arts:
		var description: String = str(art.get("awaken_description", ""))
		assert_false(description.is_empty(), str(art.id))
		assert_ne(description, str(art.description), str(art.id))
		var model: NightSession = NightSession.new()
		model.setup(CONTENT, "ah_ying", {}, 1117)
		model.arts.clear()
		model.arts[str(art.id)] = 5
		model.wicks[str(art.wick)] = 1
		# Normal XP level-up choices NEVER offer awakenings directly
		for normal_card: Dictionary in model.choices():
			assert_ne(str(normal_card.kind), "awaken")
		# Awakening Catalyst offers the evolved skill card
		var choice: Dictionary = model.catalyst_choices()[0]
		assert_eq(choice.kind, "awaken")
		assert_eq(choice.id, art.id)
		assert_eq(choice.description, description)
		assert_eq(CONTENT.find_entry(CONTENT.arts, str(art.id)).description, art.description)
		model.pending_catalysts = 1
		model.opening_catalyst = true
		model.apply_choice(choice)
		assert_true(model.awakened.has(str(art.id)))
		for later: Dictionary in model.catalyst_choices():
			assert_ne(str(later.kind), "awaken", "Already awakened art cannot recur")


func test_normal_upgrade_descriptions_remain_base_effects() -> void:
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, "ah_ying", {}, 1117)
	var checked: int = 0
	for index: int in range(40):
		for choice: Dictionary in model.choices():
			if str(choice.kind) == "art":
				var art: Dictionary = CONTENT.find_entry(CONTENT.arts, str(choice.id))
				assert_eq(choice.description, art.description)
				checked += 1
	assert_gt(checked, 0)
