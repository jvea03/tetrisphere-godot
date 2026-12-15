# Tier Skips and Pass Tickets: inbox gifts give them; a Tier Skip moves the
# pass up one tier; ten tickets unlock this season's premium track, and not
# when it's already unlocked or short of ten.
# Run with:
#   Godot.exe --headless --path . res://tests/pass_currency_test.tscn
extends Node

var _failures := 0


func _press(screen: Node, text: String) -> void:
	for b in (screen._gift["box"] as Node).get_children():
		if b is Button and (b as Button).text == text:
			(b as Button).pressed.emit()
			return


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _ready() -> void:
	TSProfile.use_test_profile(20)
	TSProfile.tier_skips = 0
	TSProfile.pass_tickets = 0
	TSProfile.inbox_done = {}
	var gift: Array = TSInbox.parse(JSON.stringify({"messages": [{"id": "g", "title": "Gift", "rewards": {"tier_skips": 2, "pass_tickets": 9}}]}))
	_check("an inbox gift can carry them", (gift[0]["rewards"] as Dictionary) == {"tier_skips": 2, "pass_tickets": 9})
	TSInbox.claim(gift[0])
	_check("collecting it gives them", TSProfile.tier_skips == 2 and TSProfile.pass_tickets == 9)

	var tier := TSProfile.battle_pass_tier()
	_check("a Tier Skip moves the pass up a tier", TSProfile.use_tier_skip() and TSProfile.battle_pass_tier() == tier + 1 and TSProfile.tier_skips == 1)

	TSProfile.battle_pass_purchased = false
	_check("nine tickets aren't enough", not TSProfile.redeem_pass_tickets() and not TSProfile.battle_pass_purchased)
	TSProfile.pass_tickets = 12
	_check("ten unlock premium, and are spent", TSProfile.redeem_pass_tickets() and TSProfile.battle_pass_purchased and TSProfile.pass_tickets == 2)
	TSProfile.pass_tickets = 10
	_check("not again once it's unlocked", not TSProfile.redeem_pass_tickets() and TSProfile.pass_tickets == 10)
	# The pass itself gives tickets from the Christmas season on: 2 free, 3 premium.
	var free_n := 0
	var paid_n := 0
	var autumn := 0
	for t in range(1, TSProfile.BATTLE_PASS_TIER_COUNT + 1):
		free_n += int(TSProfile.battle_pass_free_reward(t, 2).get("pass_tickets", 0))
		paid_n += int(TSProfile.battle_pass_paid_reward(t, 2).get("pass_tickets", 0))
		autumn += int(TSProfile.battle_pass_free_reward(t, 1).get("pass_tickets", 0)) + int(TSProfile.battle_pass_paid_reward(t, 1).get("pass_tickets", 0))
	_check("Christmas: %d free, %d premium; autumn none (%d)" % [free_n, paid_n, autumn], free_n == 2 and paid_n == 3 and autumn == 0)
	_check("later seasons too", int(TSProfile.battle_pass_free_reward(12, 7).get("pass_tickets", 0)) == 1)
	var had := TSProfile.pass_tickets
	TSProfile._apply_reward(TSProfile.battle_pass_free_reward(12, 2))
	_check("claiming that tier gives the ticket", TSProfile.pass_tickets == had + 1)
	# Collect All: every reached tier, both tracks; every finished quest.
	TSProfile.battle_pass_free_claimed.fill(false)
	TSProfile.battle_pass_paid_claimed.fill(false)
	TSProfile.battle_pass_purchased = true
	TSProfile.battle_pass_xp = TSProfile.battle_pass_stars_for_tier(4)
	var got := TSProfile.claim_all_battle_pass()
	_check("Collect All takes 4 tiers on both tracks (%d)" % got, got == 8 and not TSProfile.has_claimable_battle_pass_reward())
	_check("and again finds nothing", TSProfile.claim_all_battle_pass() == 0)
	TSProfile.daily_quest_rows()   # rolls the day
	for i in TSProfile.quest_daily_done.size():
		TSProfile.quest_daily_done[i] = true
		TSProfile.quest_daily_claimed[i] = false
	var quests := TSProfile.claim_all_quests()
	_check("Collect All takes every finished quest (%d)" % quests, quests == TSProfile.quest_daily_done.size() and not TSProfile.has_unclaimed_daily_quests())
	# Sticker and challenge quests.
	TSProfile.quest_daily_progress = {}
	TSProfile.quest_daily_done.fill(false)
	TSProfile.quest_daily_claimed.fill(false)
	var daily := TSProfile.daily_quest_rows().filter(func(q: Dictionary) -> bool: return q["name"] == "Send a sticker")
	_check("a daily sticker quest", daily.size() == 1 and not daily[0]["done"])
	TSProfile.record_quest_event("sticker")
	daily = TSProfile.daily_quest_rows().filter(func(q: Dictionary) -> bool: return q["name"] == "Send a sticker")
	_check("sending one finishes it", daily[0]["done"])
	var weekly: Array = TSProfile.weekly_quest_groups()[0]["rows"]
	var names := weekly.map(func(q: Dictionary) -> String: return q["name"])
	_check("weekly: Send 5 stickers and Win a challenge level", names.has("Send 5 stickers") and names.has("Win a challenge level"))
	var hunt_stats := []
	for day in TSHunt.QUESTS:
		for q in day:
			hunt_stats.append(q["stat"])
	_check("the 7-day event has sticker and challenge quests", hunt_stats.count("sticker") == 2 and hunt_stats.has("challenge_played"))
	# A pass ship part: a free step, or its top upgrade's price when it can't take one.
	var cockpit := TSProfile.PART_COCKPIT
	var price: int = int(TSProfile.PARTS[cockpit]["fix"]) * TSProfile.PART_MAX_LEVEL
	TSProfile.part_builds = {}
	TSProfile.part_level[cockpit] = 1
	var c0 := TSProfile.coin_count
	TSProfile._apply_reward({"part": cockpit})
	_check("a ship part reward upgrades the part", TSProfile.part_level_of(cockpit) == 2 and TSProfile.coin_count == c0)
	TSProfile.part_builds = {cockpit: {"end": int(Time.get_unix_time_from_system()) + 600, "critter": 0}}
	c0 = TSProfile.coin_count
	TSProfile._apply_reward({"part": cockpit})
	_check("mid-build, it pays %d coins instead" % price, TSProfile.part_level_of(cockpit) == 2 and TSProfile.coin_count == c0 + price)
	TSProfile.part_builds = {}
	TSProfile.part_level[cockpit] = TSProfile.PART_MAX_LEVEL
	c0 = TSProfile.coin_count
	TSProfile._apply_reward({"part": cockpit})
	_check("fully upgraded, it pays the coins too", TSProfile.coin_count == c0 + price)
	# The Battle Pass's counters at the top, and the cards they open.
	TSProfile.battle_pass_purchased = false
	TSProfile.battle_pass_xp = 0
	TSProfile.tier_skips = 2
	TSProfile.pass_tickets = 10
	var pass_screen: Node = (load("res://scenes/battle_pass.tscn") as PackedScene).instantiate()
	add_child(pass_screen)
	var skips: Label = pass_screen._skip_count.get_meta("label")
	var tickets: Label = pass_screen._ticket_count.get_meta("label")
	_check("the pass counts them at the top", skips.text == "2" and tickets.text == "10/10")
	var tier_before := TSProfile.battle_pass_tier()
	pass_screen._skip_count.pressed.emit()
	_check("a tap alone spends nothing", TSProfile.tier_skips == 2 and (pass_screen._gift["root"] as Control).visible)
	_press(pass_screen, "Use 1")
	_check("Use 1 moves up a tier", TSProfile.tier_skips == 1 and TSProfile.battle_pass_tier() == tier_before + 1 and skips.text == "1")
	pass_screen._ticket_count.pressed.emit()
	_press(pass_screen, "Use 10")
	_check("Use 10 unlocks premium", TSProfile.battle_pass_purchased and tickets.text == "0/10")
	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)
