# Early-game retention: calm first Home, Doc by the campfire, board polish,
# and Mystery Egg gift amounts matching TSInbox.welcome_back_gifts().
#   Godot --headless --path . res://tests/retention_test.tscn
extends Node

var _failures := 0


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _ready() -> void:
	TSProfile.use_test_profile(5)
	TSProfile.home_tutorial_seen = true
	TSProfile.daily_callout_seen = true
	TSProfile.camp_callout_seen = true
	TSProfile.collection_tutorial_seen = true
	TSProfile.ship_story_seen = true
	TSProfile.last_level = 5
	TSProfile.coin_count = 2020
	TSProfile.materials = 144
	_run()


func _run() -> void:
	_check("Mystery Egg chips read the real welcome-back gift", int(TSMysteryEgg.gift_rewards().get("coins", 0)) == 1000 \
		and int(TSMysteryEgg.gift_rewards().get("bomb", 0)) == 2 and int(TSMysteryEgg.gift_rewards().get("swap", 0)) == 2)

	var home: Control = load("res://scenes/home.tscn").instantiate()
	add_child(home)
	for _i in 8:
		await get_tree().process_frame
	_check("until Level 5 is won, the streak tile stays hidden", home.streak_btn != null and not home.streak_btn.visible)
	var tabs: Array = []
	if home.nav != null:
		for b in home.nav.find_children("*", "Button", true, false):
			for l in (b as Node).find_children("*", "Label", true, false):
				tabs.append((l as Label).text)
	_check("and the locked Ranks and Clubs tabs stay off the bar", not tabs.has("Ranks") and not tabs.has("Clubs") and tabs.has("Home"))
	var shop_dot_hidden := true
	if home.nav != null:
		for d in home.nav.find_children("*", "Panel", true, false):
			if (d as Control).visible and (d as Control).get_parent() is Button:
				var labels := (d as Control).get_parent().find_children("*", "Label", true, false)
				if labels.size() > 0 and (labels[0] as Label).text == "Shop":
					shop_dot_hidden = false
	_check("Shop's red dot stays hidden on that first Home", shop_dot_hidden)
	home.queue_free()
	await get_tree().process_frame

	# The first visit: one tap lights the campfire, and nothing covers it.
	TSProfile.collection_gift_claimed = false
	TSProfile.collection_tutorial_seen = false
	TSProfile.camp_callout_seen = false
	TSProfile.unlock_floor = 0
	TSProfile.part_level[TSProfile.CAMP_FIRE] = 0
	var camp: Control = load("res://scenes/home.tscn").instantiate()
	add_child(camp)
	for _i in 8:
		await get_tree().process_frame
	camp._open_part(TSProfile.CAMP_FIRE)
	for _i in 3:
		await get_tree().process_frame
	_check("one tap lights the first campfire", TSNav.first_visit_due() and TSProfile.part_level_of(TSProfile.CAMP_FIRE) == 1 and camp._campfire_payoff != null)
	_check("no build button over the fire, or tappable, while it is celebrated", camp._world.nodes_hushed and camp._world._node_hits.is_empty())
	_check("the coins it cost are paid", TSProfile.coin_count < 2020)
	camp.queue_free()
	await get_tree().process_frame
	TSProfile.collection_gift_claimed = true
	TSProfile.collection_tutorial_seen = true
	TSProfile.camp_callout_seen = true

	TSProfile.last_level = 6
	TSProfile.first_play_date = TSClock.date_string()
	TSProfile.inbox_done = {}
	var home2: Control = load("res://scenes/home.tscn").instantiate()
	add_child(home2)
	for _i in 8:
		await get_tree().process_frame
	_check("after Level 5, the Mystery Egg badge can show on day 1", home2.mystery_btn != null and home2.mystery_btn.visible)
	home2.queue_free()
	await get_tree().process_frame

	TSProfile.last_level = 2
	TSProfile.tutorial_seen = true
	TSProfile.slide_tutorial_seen = true
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	for _i in 12:
		await get_tree().process_frame
	_check("Level 2: the egg's own critter peeks over the goal", game._peek != null and game._peek.visible and game._peek.index == game._creature.kind + 1)
	game._show_miss_x([Vector2i(0, 3)])
	await get_tree().process_frame
	_check("and a free miss uses the miss cue", game._miss_x != null and game._miss_x.visible)
	_check("NEXT is the higher-contrast size", game.NEXT_PX == 19.0)
	game.queue_free()

	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)
