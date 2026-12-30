# Headless checks for the menus' systems -- coins, chests, the Battle Pass,
# quests, streaks, the Eggsperience, the collection, clubs, sales and purchases --
# on a throwaway profile that never touches the real save. A scene (not a
# --script SceneTree) so the autoloads, Online among them, are loaded. Run with:
#   Godot.exe --headless --path . res://tests/meta_test.tscn
extends Node

var _failures := 0


func _ready() -> void:
	TSProfile.use_test_profile(1)
	_test_wins_and_stars()
	_test_chests()
	_test_battle_pass()
	_test_quests()
	_test_streaks()
	_test_time_skips()
	_test_building()
	_test_collection()
	_test_clubs()
	_test_hunt()
	_test_purchases()
	_test_no_ads_price()
	_test_levels()
	_test_boosters()
	_test_level_music()
	_test_skies()
	_test_parked_ball()
	_test_clock()
	_test_soon()
	_test_meta_events()
	_test_ad_rewards()
	# A date preview starts from the real save, but not once it was restarted.
	var pv := "user://meta_test_preview.cfg"
	_check("a preview with no save starts from the real one", TSProfile._save_paths(pv)[0] == TSProfile.SAVE_PATH)
	FileAccess.open(pv + TSProfile.FRESH_MARK, FileAccess.WRITE).close()
	_check("Restart Progress: it starts fresh instead", not TSProfile._save_paths(pv).has(TSProfile.SAVE_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(pv + TSProfile.FRESH_MARK))
	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


## The rewarded ads around the game: their daily caps, and what each pays.
func _test_ad_rewards() -> void:
	var was := TSClock.offset
	TSProfile.ad_rewards_used = {}
	_check("pieces off on a long streak past level 50: 1 at 5 wins, up to 6 from 15; none at level 50", [4, 5, 7, 9, 11, 12, 13, 14, 15, 30].map(func(s: int) -> int: return TSLevels.streak_piece_cut(51, s)) == [0, 1, 2, 3, 4, 4, 5, 5, 6, 6] and TSLevels.streak_piece_cut(50, 30) == 0)
	_check("but never below 7", TSLevels.after_streak_cut(12, 51, 15) == 7 and TSLevels.after_streak_cut(22, 51, 15) == 16 and TSLevels.after_streak_cut(6, 51, 15) == 6 and TSLevels.after_streak_cut(12, 50, 15) == 12)
	_check("ads a day: Double Coins without a limit, 3 speed a chest, 3 speed a build", TSProfile.ad_rewards_left("win_coins") >= 1000000 and TSProfile.ad_rewards_left("chest") == 3 and TSProfile.ad_rewards_left("build") == 3)
	for k in 3:
		TSProfile.use_ad_reward("chest")
	_check("the chest's are used up after 3, the others untouched", TSProfile.ad_rewards_left("chest") == 0 and TSProfile.ad_rewards_left("build") == 3)
	TSClock.offset = was + 86400
	_check("and back the next day", TSProfile.ad_rewards_left("chest") == 3)
	TSClock.offset = was
	# A chest: half an hour off, opening it if that is all it had left.
	TSChests.slots[0] = {"rarity": TSChests.LEGENDARY, "unlock_end": TSChests._now() + 3 * 3600}
	var left := TSChests.seconds_left(0)
	_check("an ad takes half an hour off a chest", TSChests.ad_skip(0) and TSChests.seconds_left(0) <= left - 1800 and TSChests.is_unlocking(0))
	TSChests.slots[0]["unlock_end"] = TSChests._now() + 600
	_check("and opens one with less left", TSChests.ad_skip(0) and TSChests.is_ready(0))
	TSChests.open(0)
	# A build: the same.
	TSProfile.materials = 100000
	TSProfile.coin_count = 10000000
	var p := -1
	for i in TSProfile.PART_COUNT:
		if not TSProfile.is_part_building(i) and TSProfile.part_build_block(i) == "":
			p = i
			break
	_check("a build to speed up (%d)" % p, p >= 0 and TSProfile.start_part_build(p))
	TSProfile.part_builds[p]["end"] = TSProfile._now_unix() + 3 * 3600
	left = TSProfile.part_build_seconds_left(p)
	_check("an ad takes half an hour off a build", TSProfile.ad_skip_build(p) and TSProfile.part_build_seconds_left(p) <= left - 1800 and not TSProfile.is_part_build_done(p))
	TSProfile.part_builds[p]["end"] = TSProfile._now_unix() + 600
	_check("and finishes one with less left", TSProfile.ad_skip_build(p) and TSProfile.is_part_build_done(p) and not TSProfile.ad_skip_build(p))
	TSProfile.finish_part_build(p)
	# The mine: its last haul again, once.
	TSProfile.mine_since = TSProfile._now_unix() - 3600
	var mats := TSProfile.materials
	var n := TSProfile.collect_mine()
	_check("an ad doubles the mine's haul (%d), once" % n, n > 0 and TSProfile.double_mine_haul() == n and TSProfile.materials == mats + 2 * n and TSProfile.double_mine_haul() == 0)
	# Today's login coins: again, once, only once claimed.
	TSProfile.login_streak_last_date = TSClock.date_string()
	TSProfile.login_reward_claimed_date = ""
	TSProfile.login_reward_doubled_date = ""
	_check("the login coins can't be doubled before they are claimed", not TSProfile.can_double_login_reward())
	var coins := TSProfile.coin_count
	var got := TSProfile.claim_login_reward()
	_check("an ad doubles the login coins (%d), once a day" % got, got > 0 and TSProfile.double_login_reward() == got and TSProfile.coin_count == coins + 2 * got and not TSProfile.can_double_login_reward() and TSProfile.double_login_reward() == 0)


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _test_wins_and_stars() -> void:
	TSProfile.last_level = TSNav.FEATURES_UNLOCK_LEVEL - 1
	var before := TSProfile.coin_count
	var stars := TSProfile.add_stars(2, 2, 0)
	_check("before home features a win pays coins but no stars", stars == 0 and TSProfile.coin_count > before)
	TSProfile.last_level = TSNav.FEATURES_UNLOCK_LEVEL
	var xp := TSProfile.battle_pass_xp
	before = TSProfile.coin_count
	stars = TSProfile.add_stars(3, 2, 0)
	_check("a win pays hearts left + bonus as stars (5)", stars == 5)
	_check("each star pays %d coins" % TSProfile.coins_per_star(), TSProfile.coin_count - before == 5 * TSProfile.coins_per_star() * (1.0 + TSProfile.camp_coin_bonus_percent() / 100.0))
	_check("stars climb the Battle Pass", TSProfile.battle_pass_xp == xp + 5)
	before = TSProfile.coin_count
	TSProfile.add_stars(1, 0, TSLevels.DIFF_EXTREME)
	_check("Extreme pays double", TSProfile.coin_count - before == roundi(2 * TSProfile.coins_per_star() * (1.0 + TSProfile.camp_coin_bonus_percent() / 100.0)))
	_check("wallet totals shorten from 100,000", TSProfile.fmt_wallet(99999) == "99,999" and TSProfile.fmt_wallet(100000) == "100k" and TSProfile.fmt_wallet(254321) == "254k" and TSProfile.fmt_wallet(1000000) == "1M" and TSProfile.fmt_wallet(1250000) == "1.2M")
	_check("the Camp level adds 1%% coins a level (+%d%% at Lv %d)" % [TSProfile.camp_coin_bonus_percent(), TSProfile.camp_level()], TSProfile.camp_coin_bonus_percent() == TSProfile.camp_level())
	_check("the Collection level adds materials to a win, not coins", TSProfile.win_materials(false) == TSProfile.boost_earned_materials(roundi(TSProfile.MATERIALS_PER_WIN * (1.0 + TSProfile.collection_material_bonus_percent() / 100.0))))


func _test_chests() -> void:
	TSChests.slots = [{}, {}, {}, {}]
	TSChests.win_progress = 0
	TSChests.record_win()
	TSChests.record_win()
	var r := TSChests.record_win()
	_check("every 3rd win earns a chest (%s)" % r, r != "" and not TSChests.is_empty(0))
	_check("a new chest waits for a tap", not TSChests.is_unlocking(0) and not TSChests.is_ready(0))
	_check("its timer starts", TSChests.start_unlock(0) and TSChests.is_unlocking(0))
	TSChests.slots[1] = {"rarity": "common", "unlock_end": 0}
	_check("only one chest unlocks at a time without the pass", not TSChests.start_unlock(1))
	TSProfile.coin_count = 1000000
	var before := TSProfile.coin_count
	_check("a running chest can be finished for coins", TSChests.skip_unlock(0) and TSProfile.coin_count < before and TSChests.is_ready(0))
	before = TSProfile.coin_count
	var got := TSChests.open(0)
	_check("opening pays its coins (%d)" % int(got.get("coins", 0)), not got.is_empty() and TSProfile.coin_count - before == int(got["coins"]) and TSChests.is_empty(0))
	_check("the 4th slot is the pass's", not TSChests.slot_open(3))


func _test_battle_pass() -> void:
	# The calendar: season 1 from Oct 16 to Dec 1 (carrying on the old bucket
	# 740), season 2 -- Christmas -- for BATTLE_PASS_DAYS from Dec 1, then on.
	var was := TSClock.offset
	var at := func(when: String) -> void:
		TSClock.offset = Time.get_unix_time_from_datetime_string(when) - Time.get_unix_time_from_system()
	at.call("2026-10-16T09:00:00")
	var s1 := TSProfile.battle_pass_season_number() == 1 and TSProfile._battle_pass_key() == TSProfile.BATTLE_PASS_FIRST_KEY and TSProfile.season_theme() == "autumn"
	var s1_left := absi(TSProfile.battle_pass_seconds_remaining() - (Time.get_unix_time_from_datetime_string("2026-12-01T00:00:00") - Time.get_unix_time_from_datetime_string("2026-10-16T09:00:00"))) <= 2
	at.call("2026-11-30T23:59:00")
	var still_1 := TSProfile.battle_pass_season_number() == 1
	at.call("2026-12-01T00:00:30")
	var s2 := TSProfile.battle_pass_season_number() == 2 and TSProfile.season_theme() == "christmas" and int(TSProfile.season_rewards()["paid_critters"][1]) == 91
	var s2_left := absi(TSProfile.battle_pass_seconds_remaining() - (TSProfile.BATTLE_PASS_DAYS * 86400 - 30)) <= 2
	at.call("2026-12-29T00:00:30")
	var s3 := TSProfile.battle_pass_season_number() == 3 and TSProfile.season_theme() == "newyear" and int(TSProfile.season_rewards()["paid_critters"][1]) == 32
	at.call("2027-01-26T00:00:30")
	var s4 := TSProfile.battle_pass_season_number() == 4 and TSProfile.season_theme() == "valentine" and int(TSProfile.season_rewards()["paid_critters"][1]) == 42
	at.call("2027-02-14T12:00:00")
	var vday := TSProfile.season_theme() == "valentine"
	TSClock.offset = was
	_check("season 1 runs Oct 16 - Nov 30 (autumn, the old season's key); time left counts to Dec 1", s1 and s1_left and still_1)
	_check("season 2 is Christmas from Dec 1 for %d days (Santa at premium tier 1)" % TSProfile.BATTLE_PASS_DAYS, s2 and s2_left)
	_check("season 3 is New Year's from Dec 29 (Firework), season 4 Valentine's from Jan 26 (Cupid), over Feb 14", s3 and s4 and vday)
	var was_coins := TSProfile.coin_count
	TSProfile.coin_count = 10000000
	_check("pass-only critters can't be bought with coins", not TSProfile.is_critter_unlocked(101) and not TSProfile.unlock_critter(101))
	TSProfile.coin_count = was_coins
	# Premium critters are pass-only while their season runs (and before it);
	# once it has ended coins can buy them, out of hiding.
	var season_was := TSClock.offset
	TSClock.offset = Time.get_unix_time_from_datetime_string("2027-01-03T12:00:00") - Time.get_unix_time_from_system()   # season 3, New Year
	var past_ok := [52, 82, 91, 71].all(func(c: int) -> bool: return not TSProfile.is_critter_pass_exclusive(c) and not TSProfile.is_critter_hidden(c))
	var now_ok := [32, 4, 42, 101].all(func(c: int) -> bool: return TSProfile.is_critter_pass_exclusive(c))
	TSProfile.coin_count = 10000000
	var santa_bought := not TSProfile.is_critter_unlocked(91) and TSProfile.unlock_critter(91)
	var firework_held := not TSProfile.is_critter_unlocked(32) and not TSProfile.unlock_critter(32)
	TSProfile.critter_unlocked[91] = false
	TSProfile.critter_level[91] = 0
	TSProfile.coin_count = was_coins
	TSClock.offset = season_was
	_check("past seasons' premium critters can be bought with coins (Camper, Turkey, Santa, Frost Queen in season 3)", past_ok and santa_bought)
	_check("this season's and later ones' premium critters stay pass-only (Firework, Goldie, Cupid, Princess)", now_ok and firework_held)
	TSProfile._roll_battle_pass()
	TSProfile.last_level = TSNav.FEATURES_UNLOCK_LEVEL
	TSProfile.battle_pass_xp = 0
	TSProfile.battle_pass_purchased = false
	TSProfile.battle_pass_free_claimed.fill(false)
	TSProfile.battle_pass_paid_claimed.fill(false)
	_check("tier 1 is free from the start", TSProfile.battle_pass_tier() == 1)
	var before := TSProfile.coin_count
	var r := TSProfile.claim_battle_pass_free(1)
	_check("claiming tier 1's free reward pays coins", not r.is_empty() and TSProfile.coin_count > before)
	_check("a reward is claimed once", TSProfile.claim_battle_pass_free(1).is_empty())
	_check("premium needs the pass", not TSProfile.can_claim_battle_pass_paid(1))
	TSProfile.battle_pass_xp = TSProfile.battle_pass_stars_for_tier(15)
	_check("tier 15 reached", TSProfile.battle_pass_tier() == 15)
	var season := TSProfile.season_rewards()
	var critter := int(season["free_critters"][15])
	TSProfile.claim_battle_pass_free(15)
	_check("tier 15 hands over a critter (%s)" % TSProfile.critter_name(critter), TSProfile.is_critter_unlocked(critter) and TSProfile.is_critter_new(critter))
	TSProfile.purchase_battle_pass()
	var bombs := TSProfile.bomb_count
	TSProfile.claim_battle_pass_paid(2)
	_check("premium tiers pay bombs", TSProfile.bomb_count > bombs)
	TSProfile.coin_count = 1000000
	var tier := TSProfile.battle_pass_tier()
	_check("a tier can be bought for coins", TSProfile.purchase_battle_pass_tier() and TSProfile.battle_pass_tier() == tier + 1)
	# Past the last tier: a Bonus Chest every BONUS_CHEST_STARS stars, for good.
	var top := TSProfile.battle_pass_stars_for_tier(TSProfile.BATTLE_PASS_TIER_COUNT)
	TSProfile.battle_pass_bonus_claimed = 0
	TSProfile.battle_pass_free_claimed.fill(true)   # the tiers' own rewards (a ship part...) stay out of it
	TSProfile.battle_pass_paid_claimed.fill(true)
	TSProfile.battle_pass_xp = top + TSProfile.BONUS_CHEST_STARS - 1
	_check("no Bonus Chest a star short of the first (%d/%d)" % [TSProfile.battle_pass_bonus_progress(), TSProfile.BONUS_CHEST_STARS], TSProfile.battle_pass_bonus_ready() == 0 and TSProfile.battle_pass_bonus_progress() == TSProfile.BONUS_CHEST_STARS - 1)
	TSProfile.add_battle_pass_xp(1 + TSProfile.BONUS_CHEST_STARS * 2)
	_check("stars past the last tier keep filling chests (3 ready)", TSProfile.battle_pass_bonus_ready() == 3 and TSProfile.has_claimable_battle_pass_reward())
	var coins_b := TSProfile.coin_count
	var mats_b := TSProfile.materials
	var got_b := TSProfile.claim_battle_pass_bonus()
	_check("a Bonus Chest pays coins and materials, doubled with premium (%s)" % str(got_b), int(got_b.get("coins", 0)) >= TSProfile.BONUS_CHEST_COINS * 2 and int(got_b.get("materials", 0)) == TSProfile.boost_earned_materials(TSProfile.BONUS_CHEST_MATERIALS * 2) and TSProfile.coin_count > coins_b and TSProfile.materials > mats_b and TSProfile.battle_pass_bonus_ready() == 2)
	TSProfile.claim_all_battle_pass()
	_check("Collect All opens the rest", TSProfile.battle_pass_bonus_ready() == 0 and TSProfile.claim_battle_pass_bonus().is_empty())
	TSProfile.add_battle_pass_xp(TSProfile.BONUS_CHEST_STARS)
	var key_b := TSProfile.battle_pass_key
	var mats_left := TSProfile.materials
	TSProfile.battle_pass_key = "S0"   # pretend the season just ended with one chest unopened
	TSProfile.battle_pass_auto_claimed = {}
	TSProfile._roll_battle_pass()
	_check("an unopened Bonus Chest is collected when the season ends (+%d materials)" % (TSProfile.materials - mats_left), TSProfile.materials > mats_left and TSProfile.battle_pass_bonus_claimed == 0)
	TSProfile.battle_pass_key = key_b


func _test_quests() -> void:
	TSProfile.last_level = TSNav.FEATURES_UNLOCK_LEVEL
	TSProfile.quest_daily_date = ""
	TSProfile.record_quest_event("clear", 30)
	var rows := TSProfile.daily_quest_rows()
	var clear_row: Dictionary = {}
	for q in rows:
		if q["stat"] == "clear":
			clear_row = q
	_check("clearing 30 pieces finishes the daily quest", bool(clear_row.get("done", false)))
	var xp := TSProfile.battle_pass_xp
	var got := TSProfile.claim_quest("", int(clear_row["index"]))
	_check("collecting it pays its stars into the pass (%d)" % got, got == int(clear_row["points"]) and TSProfile.battle_pass_xp == xp + got)
	_check("a quest is collected once", TSProfile.claim_quest("", int(clear_row["index"])) == -1)
	# The mini-game quests: only for a player who has the games.
	var named := func(quests: Array, what: String) -> Dictionary:
		for q: Dictionary in quests:
			if q["name"] == what:
				return q
		return {}
	var opens := TSProfile.expeditions_season
	var had := TSProfile.critter_unlocked.duplicate()
	TSProfile.expeditions_season = 999
	_check("no mini-game quests before the games start", named.call(TSProfile.daily_quest_rows(), "Play a mini game").is_empty() and named.call(TSProfile.weekly_quest_groups()[0]["rows"], "Run 5 expedition trails").is_empty())
	TSProfile.expeditions_season = 0
	TSProfile.critter_unlocked.fill(false)
	_check("no trail quest with no critter to send", named.call(TSProfile.weekly_quest_groups()[0]["rows"], "Run 5 expedition trails").is_empty())
	TSProfile.critter_unlocked[int(TSExpeditions.week_set()["critters"][0])] = true
	_check("with one, it is up", not named.call(TSProfile.weekly_quest_groups()[0]["rows"], "Run 5 expedition trails").is_empty())
	TSProfile.critter_unlocked = had
	TSProfile.mine_bonus_at = 0
	TSProfile.mine_ahead = 0
	_check("the mini-game quest is up", int(named.call(TSProfile.daily_quest_rows(), "Play a mini game").get("progress", -1)) == 0)
	var played := TSProfile.start_mine_bonus()
	_check("a mine round finishes it, and counts toward the week's ten", played and bool(named.call(TSProfile.daily_quest_rows(), "Play a mini game")["done"]) and int(named.call(TSProfile.weekly_quest_groups()[0]["rows"], "Play 10 rounds in the mine")["progress"]) == 1)
	TSProfile.expeditions_season = opens


func _test_streaks() -> void:
	TSProfile.login_streak_last_date = ""
	TSProfile.login_reward_claimed_date = ""
	TSProfile.record_login()
	_check("a first login starts the streak", TSProfile.login_streak_count == 1)
	var before := TSProfile.coin_count
	_check("today's login coins can be collected", TSProfile.claim_login_reward() > 0 and TSProfile.coin_count > before)
	_check("once a day", TSProfile.claim_login_reward() == 0)
	TSProfile.login_streak_last_date = TSProfile._yesterday_of(Time.get_date_string_from_system())
	TSProfile.login_streak_count = 6
	var bombs := TSProfile.bomb_count
	var skips_before := TSProfile.time_skips
	TSProfile.record_login()
	_check("the 7th day in a row pays %d bombs" % TSProfile.STREAK_REWARD_BOMBS, TSProfile.login_streak_count == 7 and TSProfile.bomb_count == bombs + TSProfile.STREAK_REWARD_BOMBS)
	_check("...and %d time skips" % TSProfile.boost_earned_skips(TSProfile.STREAK_REWARD_SKIPS), TSProfile.time_skips == skips_before + TSProfile.boost_earned_skips(TSProfile.STREAK_REWARD_SKIPS))


## Time skips: bundles carry them, and they work on a chest as on a build.
func _test_time_skips() -> void:
	TSProfile.time_skips = 0
	var coins := TSProfile.coin_count
	var billing: Node = (load("res://scripts/meta/billing.gd") as GDScript).new()
	billing._grant("egg_bundle_starter")
	var products: Dictionary = billing.PRODUCTS
	_check("a bundle carries time skips (10)", TSProfile.time_skips == 10 and TSProfile.coin_count == coins + 10000)
	_check("every bundle and pop-up sale does", products.keys().all(func(k): return not (str(k).begins_with("egg_bundle") or str(k).begins_with("egg_popup") or str(k).begins_with("egg_featured")) or int(products[k].get("skips", 0)) > 0))
	TSChests.slots[0] = {"rarity": TSChests.RARE, "unlock_end": TSChests._now() + 1000}   # a bit under 17 minutes
	var need := TSChests.time_skips_to_finish(0)
	_check("a chest's timer counts in time skips (%d)" % need, need == 17)
	TSProfile.time_skips = 5
	var left := TSChests.seconds_left(0)
	_check("5 skips take 5 minutes off it", TSChests.use_time_skips(0, 5) == 5 and TSProfile.time_skips == 0 and TSChests.seconds_left(0) <= left - 300 and TSChests.is_unlocking(0))
	TSProfile.time_skips = 99
	_check("no more are used than it needs", TSChests.use_time_skips(0, 99) == 12 and TSProfile.time_skips == 87 and TSChests.is_ready(0))
	_check("a ready or empty chest takes none", TSChests.use_time_skips(0, 5) == 0 and TSChests.use_time_skips(1, 5) == 0)
	TSChests.slots[0] = {}


func _test_building() -> void:
	TSProfile.coin_count = 1000000
	TSProfile.materials = 0
	TSProfile.part_builds = {}
	var p := TSProfile.CAMP_FIRE
	_check("a build needs materials", TSProfile.part_build_block(p) == "materials" and not TSProfile.start_part_build(p))
	TSProfile.materials = 1000
	var mats := TSProfile.part_next_materials(p)
	var secs := TSProfile.part_build_seconds(p)
	_check("with materials it starts (%d materials, %ds)" % [mats, secs], TSProfile.start_part_build(p) and TSProfile.materials == 1000 - mats and TSProfile.is_part_building(p) and TSProfile.part_level_of(p) == 0)
	_check("a critter is put on it, and isn't free for another", TSProfile.part_builder(p) == TSProfile.avatar() and not TSProfile.free_builders().has(TSProfile.avatar()))
	var owned := TSProfile.builder_count()
	_check("with every critter busy, nothing else can start (%d critter)" % owned, owned > 1 or TSProfile.part_build_block(TSProfile.CAMP_TENT) == "builder")
	_check("it isn't done before its time", not TSProfile.is_part_build_done(p) and not TSProfile.finish_part_build(p))
	TSProfile.part_builds[p]["end"] = TSProfile._now_unix() - 1
	_check("once the time is up it finishes, a level up, and the critter is free", TSProfile.finish_part_build(p) and TSProfile.part_level_of(p) == 1 and not TSProfile.is_part_building(p) and TSProfile.free_builders().has(TSProfile.avatar()))
	_check("each level takes longer and more materials", TSProfile.part_build_seconds(p) == secs * 2 and TSProfile.part_next_materials(p) == mats * 2)
	_check("later waves take longer still", TSProfile.part_build_seconds(TSProfile.CAMP_HAMMOCK) > TSProfile.part_build_seconds(TSProfile.CAMP_WELL) and TSProfile.part_build_seconds(TSProfile.PART_ENGINE) > TSProfile.part_build_seconds(TSProfile.CAMP_STATUE))
	# Time skips: a minute off each, never more than a build needs.
	TSProfile.start_part_build(p)
	TSProfile.time_skips = 5
	TSProfile.part_builds[p]["end"] = TSProfile._now_unix() + 150   # three minutes' worth of skips
	var left := TSProfile.part_build_seconds_left(p)
	_check("a time skip takes a minute off", TSProfile.use_time_skips(p, 1) == 1 and TSProfile.time_skips == 4 and TSProfile.part_build_seconds_left(p) <= left - 60)
	_check("and no more are used than it takes to finish (%d needed)" % TSProfile.time_skips_to_finish(p), TSProfile.use_time_skips(p, 99) == 2 and TSProfile.is_part_build_done(p) and TSProfile.time_skips == 2)
	TSProfile.finish_part_build(p)
	TSChests.slots[0] = {"rarity": TSChests.LEGENDARY, "unlock_end": 1}
	var skips_before := TSProfile.time_skips
	var opened := TSChests.open(0)
	var got_skips := int(opened.get("skips", 0))
	_check("the Battle Pass gives time skips, twice the base by default", int(TSProfile.battle_pass_free_reward(5).get("skips", 0)) == 10 and not TSProfile.battle_pass_free_reward(4).has("skips"))
	_check("a legendary chest gives time skips too (%d)" % got_skips, got_skips >= 20 and got_skips <= 30 and TSProfile.time_skips == skips_before + got_skips)
	TSTunables.apply({"skips_earned_percent": 100})
	_check("and the remote setting changes it", int(TSProfile.battle_pass_free_reward(5).get("skips", 0)) == 5)
	TSTunables.apply({"skips_earned_percent": 200})

	# The mine under the ship: fills by the hour with the Collection level, up to six hours.
	TSProfile.mine_since = TSProfile._now_unix() - 3600
	var rate := TSProfile.mine_per_hour()
	_check("an hour in, the mine holds an hour's worth (%d)" % rate, TSProfile.mine_stored() == rate and not TSProfile.is_mine_full())
	TSProfile.mine_since = TSProfile._now_unix() - 9 * 3600
	_check("it stops filling at six hours' worth", TSProfile.mine_stored() == rate * 6 and TSProfile.is_mine_full())
	var mats_before := TSProfile.materials
	_check("emptying it pays its materials and starts it over", TSProfile.collect_mine() == rate * 6 and TSProfile.materials == mats_before + rate * 6 and TSProfile.mine_stored() == 0)
	_check("an empty mine pays nothing", TSProfile.collect_mine() == 0)
	_check("a higher Collection level fills it faster", TSProfile.MINE_PER_LEVEL_PER_HOUR > 0 and rate == TSProfile.boost_earned_materials(TSProfile.MINE_BASE_PER_HOUR + TSProfile.MINE_PER_LEVEL_PER_HOUR * TSProfile.collection_level()))
	TSProfile.start_part_build(p)
	var coins := TSProfile.coin_count
	var skip := TSProfile.part_build_skip_cost(p)
	_check("finishing early costs %d coins" % skip, skip > 0 and skip == maxi(1, ceili(TSProfile.part_build_seconds_left(p) / 60.0)) * 40 and TSProfile.skip_part_build(p) and TSProfile.coin_count == coins - skip and TSProfile.part_level_of(p) == 3)
	# Where materials come from.
	var before := TSProfile.materials
	TSProfile.claim_battle_pass_free(1)
	_check("the Battle Pass takes turns: coins on odd tiers, materials on even", TSProfile.battle_pass_free_reward(1).has("coins") and not TSProfile.battle_pass_free_reward(1).has("materials") and TSProfile.battle_pass_free_reward(2).has("materials") and not TSProfile.battle_pass_free_reward(2).has("coins") and TSProfile.battle_pass_paid_reward(2).has("materials") and (TSProfile.materials > before or not TSProfile.can_claim_battle_pass_free(1)))
	_check("chests pay materials", int(TSChests.MATERIAL_PAYOUT[TSChests.COMMON][0]) > 0)
	_check("wins pay materials", TSProfile.MATERIALS_PER_WIN > 0)
	_check("earned materials are 20% more by default", TSProfile.boost_earned_materials(100) == 120)
	TSTunables.apply({"materials_earned_percent": 150})
	_check("and the remote setting changes it (150%%: %d)" % TSProfile.boost_earned_materials(100), TSProfile.boost_earned_materials(100) == 150 and TSProfile.win_materials(false) >= 45)
	TSTunables.apply({"materials_earned_percent": 120})
	TSProfile.part_level[p] = 0
	TSProfile.part_builds = {}


func _test_collection() -> void:
	# Held in the autumn season (season 1), whatever today is: the planet,
	# its camp names and the pass rewards checked here are the autumn ones,
	# and the voyage below flies on to Christmas and New Year's.
	var was_season_clock := TSClock.offset
	TSClock.offset = Time.get_unix_time_from_datetime_string("2026-11-15T12:00:00") - Time.get_unix_time_from_system()
	TSProfile.planet_season = 0
	TSProfile.planet_theme = "autumn"
	TSProfile.coin_count = 1000000
	TSProfile.materials = 1000000
	var lvl := TSProfile.collection_level()
	_check("buying a critter", TSProfile.unlock_critter(5) and TSProfile.is_critter_unlocked(5))
	_check("levelling it", TSProfile.level_up_critter(5) and TSProfile.critter_level_of(5) == 2)
	# The camp and the ship: every spot starts broken; the camp comes first.
	var all_broken := true
	for p in TSProfile.PART_COUNT:
		all_broken = all_broken and not TSProfile.is_part_fixed(p)
	_check("every camp spot and ship part starts broken", all_broken and TSProfile.parts_fixed() == 0 and TSProfile.PART_COUNT == 30 and TSProfile.camp_spot_count() == 21)
	_check("the ship waits for the camp: no fixing the engine yet", not TSProfile.is_ship_open() and not TSProfile.improve_part(TSProfile.PART_ENGINE))
	# The camp opens in waves of five; each finished wave is a Camp level.
	var wave_sizes_ok := TSProfile.CAMP_WAVES.size() == 4
	for w in TSProfile.CAMP_WAVES:
		wave_sizes_ok = wave_sizes_ok and (w as Array).size() == (6 if (w as Array).has(TSProfile.CAMP_FUEL_TANK) else 5)
	_check("the camp is four waves of five spots (the first has the Fuel Tank too)", wave_sizes_ok)
	_check("it starts at Camp Lv 1 with only the first wave open", TSProfile.camp_level() == 1 and TSProfile.is_part_available(TSProfile.CAMP_WELL) and not TSProfile.is_part_available(TSProfile.CAMP_LOOKOUT) and not TSProfile.improve_part(TSProfile.CAMP_HAMMOCK))
	var coins := TSProfile.coin_count
	var points_before_camp := TSProfile.collection_points()
	var build_cost := TSProfile.part_next_cost(TSProfile.CAMP_FIRE)
	_check("building the campfire costs %s" % TSProfile.fmt_coins(build_cost), TSProfile.improve_part(TSProfile.CAMP_FIRE) and TSProfile.part_stage(TSProfile.CAMP_FIRE, 1) == "Little Fire" and TSProfile.coin_count == coins - build_cost)
	_check("and doesn't count toward the collection level", TSProfile.collection_points() == points_before_camp)
	_check("each upgrade costs one more multiple of the first step (to the nearest 10)", absi(TSProfile.part_next_cost(TSProfile.CAMP_FIRE) - build_cost * 2) <= 10)
	for p in TSProfile.CAMP_WAVES[0]:
		while TSProfile.improve_part(p):
			pass
	_check("finishing the first wave makes Camp Lv 2 and opens the second", TSProfile.camp_level() == 2 and TSProfile.is_part_available(TSProfile.CAMP_LOOKOUT) and not TSProfile.is_part_available(TSProfile.CAMP_WINDMILL) and not TSProfile.is_ship_open())
	for w in range(1, TSProfile.CAMP_WAVES.size()):
		for p in TSProfile.CAMP_WAVES[w]:
			while TSProfile.improve_part(p):
				pass
	# The Fuel Tank opens with expeditions (next season) and never holds back a level.
	var tank_locked := not TSProfile.expeditions_open()
	_check("finishing all four waves (Camp Lv %d) opens the ship" % TSProfile.CAMP_MAX_LEVEL, TSProfile.camp_level() == TSProfile.CAMP_MAX_LEVEL and TSProfile.camp_spots_done() == (20 if tank_locked else 21) and TSProfile.is_ship_open())
	if tank_locked:
		_check("the Fuel Tank waits for expeditions' season", not TSProfile.improve_part(TSProfile.CAMP_FUEL_TANK) and TSProfile.part_build_block(TSProfile.CAMP_FUEL_TANK) == "season")
		TSProfile.expeditions_season = 1
		_check("and builds once they open", TSProfile.improve_part(TSProfile.CAMP_FUEL_TANK) and TSProfile.camp_spots_done() == 21)
		TSProfile.expeditions_season = 3
	var fix_cost := TSProfile.part_next_cost(TSProfile.PART_ENGINE)
	_check("then the engine can be fixed, for %s" % TSProfile.fmt_coins(fix_cost), TSProfile.improve_part(TSProfile.PART_ENGINE) and TSProfile.part_stage(TSProfile.PART_ENGINE, 1) == "Running")
	while TSProfile.improve_part(TSProfile.PART_ENGINE):
		pass
	_check("neither does the camp or the ship, all the way up", TSProfile.collection_points() == points_before_camp)
	_check("a part tops out at level %d (%s)" % [TSProfile.PART_MAX_LEVEL, TSProfile.part_stage(TSProfile.PART_ENGINE, TSProfile.PART_MAX_LEVEL)], TSProfile.part_level_of(TSProfile.PART_ENGINE) == TSProfile.PART_MAX_LEVEL and TSProfile.is_part_max_level(TSProfile.PART_ENGINE))
	var pass_part := TSProfile.battle_pass_paid_reward(25)
	_check("the Battle Pass's tier 25 is a free ship-part fix or upgrade", pass_part.has("part") and TSProfile.grant_part_level(TSProfile.PART_HULL) and TSProfile.part_level_of(TSProfile.PART_HULL) == 1)
	# The voyage: each new season the ship flies on to a planet dressed for it.
	for p in TSProfile.PART_COUNT:
		if not TSProfile.is_camp(p) and not TSProfile.is_part_fixed(p):
			TSProfile.improve_part(p)
	var was_clock := TSClock.offset
	TSProfile.planet_season = 0
	TSProfile.planet_theme = "autumn"
	_check("a planet with no season yet takes this one: no voyage straight away", not TSProfile.voyage_due() and TSProfile.planet_season == TSProfile.battle_pass_season_number())
	_check("no voyage within the season", TSProfile.take_voyage() == 0)
	# A player back after a break, with an old save (no season yet) and a camp
	# built on the autumn planet: that camp is autumn's, so the voyage to
	# Christmas is due, not held off until the season after.
	var was_built_clock := TSClock.offset
	TSClock.offset = Time.get_unix_time_from_datetime_string("2026-12-05T10:00:00") - Time.get_unix_time_from_system()
	TSProfile.planet_season = 0
	TSProfile.planet_theme = "autumn"
	_check("an old save's built autumn camp belongs to autumn's season", TSProfile.voyage_due() and TSProfile.planet_season == 1)
	# A save already marked with the wrong season (an autumn camp as Christmas's)
	# is put right as it loads.
	TSProfile.planet_season = 2
	TSProfile.planet_theme = "autumn"
	TSProfile._repair_planet_season()
	_check("a save with an autumn camp marked as Christmas's is put back in autumn's season", TSProfile.planet_season == 1 and TSProfile.voyage_due())
	TSProfile.planet_season = 2
	TSProfile.planet_theme = "christmas"
	TSProfile._repair_planet_season()
	_check("a planet whose theme matches its season is left alone", TSProfile.planet_season == 2 and not TSProfile.voyage_due())
	_check("a theme's season: autumn before Christmas, New Year at its own", TSProfile.season_of_theme("autumn", 2) == 1 and TSProfile.season_of_theme("newyear", 3) == 3 and TSProfile.season_of_theme("valentine", 2) == 2)
	TSClock.offset = was_built_clock
	TSProfile.planet_season = 1
	TSProfile.planet_theme = "autumn"
	TSProfile.part_level[TSProfile.PART_NOSE] = 1
	TSProfile.part_builds[TSProfile.PART_NOSE] = {"end": int(Time.get_unix_time_from_system()) + 999999, "critter": 0}   # mid-build at the turn of the season
	TSClock.offset = Time.get_unix_time_from_datetime_string("2026-12-02T10:00:00") - Time.get_unix_time_from_system()
	var points := TSProfile.collection_points()
	var planet := TSProfile.planet_number
	var reward := TSProfile.launch_reward() + TSProfile.LAUNCH_REWARD_PER_LEVEL   # the running build counts
	_check("a new season: the voyage is due", TSProfile.voyage_due())
	var paid := TSProfile.take_voyage()
	_check("the voyage pays %s (more for the ship's upgrades)" % TSProfile.fmt_coins(reward), paid >= reward and reward > TSProfile.LAUNCH_REWARD_BASE and TSProfile.last_voyage_reward == paid)
	_check("and lands the critters on a new planet, dressed for Christmas, with a fresh camp and ship", TSProfile.planet_number == planet + 1 and TSProfile.planet_theme == "christmas" and TSShipScene.theme_name() == "christmas" and TSProfile.parts_fixed() == 0 and not TSProfile.is_ship_open())
	# (The season turning collects the old pass's unclaimed rewards, which can add a critter.)
	_check("without the collection level dropping", TSProfile.collection_points() >= points)
	_check("once a season", not TSProfile.voyage_due() and TSProfile.take_voyage() == 0)
	TSClock.offset = Time.get_unix_time_from_datetime_string("2027-01-03T10:00:00") - Time.get_unix_time_from_system()
	_check("the next season, the next planet: New Year's", TSProfile.take_voyage() > 0 and TSProfile.planet_theme == "newyear" and TSProfile.planet_number == planet + 2)
	# Weekly quests stay in their season: a new season drops the last one's sets.
	var quests_was := TSProfile.quest_weekly.duplicate(true)
	var clock_was := TSClock.offset
	TSClock.offset = Time.get_unix_time_from_datetime_string("2026-12-20T12:00:00") - Time.get_unix_time_from_system()   # Christmas, season 2
	TSProfile.quest_weekly = {}
	TSProfile.record_quest_event("win", 3)
	TSClock.offset = Time.get_unix_time_from_datetime_string("2026-12-24T12:00:00") - Time.get_unix_time_from_system()   # the next week, still Christmas
	TSProfile.record_quest_event("win", 1)
	var xmas_weeks := TSProfile.weekly_quest_groups().size()
	TSClock.offset = Time.get_unix_time_from_datetime_string("2026-12-30T12:00:00") - Time.get_unix_time_from_system()   # New Year, season 3
	var ny: Array = TSProfile.weekly_quest_groups()
	var fresh := ny.size() == 1 and int(TSProfile.quest_weekly.values()[0]["season"]) == 3 and (ny[0]["rows"] as Array).all(func(q: Dictionary) -> bool: return int(q["progress"]) == 0)
	_check("weekly quests: two Christmas weeks listed, then New Year keeps none of them (%d, %d)" % [xmas_weeks, ny.size()], xmas_weeks == 2 and fresh)
	TSClock.offset = Time.get_unix_time_from_datetime_string("2027-01-06T12:00:00") - Time.get_unix_time_from_system()   # New Year's second week (from Mon 4 Jan; the one before began Mon 28 Dec, in Christmas)
	TSProfile.quest_weekly = {"W%d" % TSProfile._local_week_index(): {"progress": {"win": 5}, "done": [], "claimed": []}, "W%d" % (TSProfile._local_week_index() - 1): {"progress": {"win": 9}, "done": [], "claimed": []}}
	TSProfile.weekly_quest_groups()
	_check("an unmarked set from last season's week is dropped, this season's kept", TSProfile.quest_weekly.size() == 1 and int(TSProfile.quest_weekly.values()[0]["progress"]["win"]) == 5)
	TSClock.offset = clock_was
	TSProfile.quest_weekly = quests_was
	# Still in the opening with nothing built when a season turns: no cutscene,
	# they just wake up on the new season's planet.
	var was_intro := TSProfile.intro_seen
	var was_tut := TSProfile.tutorial_seen
	var was_levels := TSProfile.part_level.duplicate()
	var was_number := TSProfile.planet_number
	var was_level := TSProfile.last_level
	TSProfile.last_level = 1
	TSProfile.tutorial_seen = false
	for i in TSProfile.PART_COUNT:
		TSProfile.part_level[i] = 0
	TSProfile.planet_season = 2
	TSProfile.planet_theme = "christmas"
	_check("a new season mid-opening, nothing built: moved quietly to the new planet", not TSProfile.voyage_due() and TSProfile.planet_theme == "newyear" and TSProfile.planet_season == 3 and TSProfile.planet_number == was_number)
	TSProfile.planet_season = 2
	TSProfile.planet_theme = "christmas"
	TSProfile.part_level[0] = 1
	_check("with a camp built it waits for the opening to finish", not TSProfile.voyage_due() and TSProfile.planet_theme == "christmas")
	TSProfile.tutorial_seen = was_tut
	TSProfile.intro_seen = true
	_check("and flies on once it has", TSProfile.voyage_due())
	TSProfile.tutorial_seen = false
	_check("not while still on level 1's walkthrough", not TSProfile.voyage_due())
	TSProfile.last_level = 2
	_check("but past level 1 it flies on, even if the walkthrough was never marked seen", TSProfile.voyage_due())
	TSProfile.tutorial_seen = true
	TSProfile.last_level = was_level
	# A planet reached with the clock set ahead (season 5 is autumn again).
	var was_synced := TSClock.synced
	TSProfile.planet_season = 5
	TSProfile.planet_theme = "autumn"
	TSClock.synced = false
	_check("a planet from a season to come is left alone without the network's time", not TSProfile.voyage_due() and TSProfile.planet_season == 5)
	TSClock.synced = true
	_check("with it, the ship flies on to this season's", TSProfile.voyage_due() and TSProfile.take_voyage() > 0 and TSProfile.planet_theme == "newyear" and TSProfile.planet_season == 3 and not TSProfile.voyage_due())
	TSProfile.planet_season = 7
	_check("already dressed for this season: it stays, camp and all", not TSProfile.voyage_due() and TSProfile.planet_season == 3)
	TSClock.synced = was_synced
	TSProfile.planet_number = was_number
	TSProfile.tutorial_seen = was_tut
	TSProfile.intro_seen = was_intro
	TSProfile.part_level = was_levels
	TSClock.offset = was_clock
	TSProfile.planet_season = 0
	TSProfile.planet_theme = "autumn"
	for i in 8:
		TSProfile.level_up_critter(5)
	_check("the collection level rises with it (%d -> %d)" % [lvl, TSProfile.collection_level()], TSProfile.collection_level() > lvl)
	_check("a critter tops out at level %d" % TSProfile.CRITTER_MAX_LEVEL, not TSProfile.level_up_critter(5) and TSProfile.is_critter_max_level(5))
	_check("pass-only critters are marked", TSProfile.is_critter_pass_exclusive(52) and TSProfile.critter_key(52) == "Camper" and int(TSProfile.season_rewards()["paid_critters"][1]) == 52)
	_check("the Turkey is premium tier 30, pass-only", int(TSProfile.battle_pass_paid_reward(30).get("critter", -1)) == 82 and TSProfile.critter_key(82) == "Turkey" and TSProfile.is_critter_pass_exclusive(82))
	_check("the Autumn critter is free tier 15", TSProfile.critter_key(int(TSProfile.battle_pass_free_reward(15).get("critter", 0))) == "Autumn")
	var santa := -1
	for i in TSProfile.CRITTER_COUNT:
		if TSProfile.critter_key(i) == "Santa":
			santa = i
	TSProfile.coin_count = 1000000
	_check("a held-back critter isn't listed or for sale", santa >= 0 and TSProfile.is_critter_hidden(santa) and not TSProfile.is_critter_listed(santa) and not TSProfile.unlock_critter(santa))
	var npc_hidden := false
	for s in 300:
		npc_hidden = npc_hidden or TSProfile.is_critter_hidden(TSProfile.npc_critter(s))
	_check("club mates and rivals are never held-back critters", not npc_hidden)
	TSProfile.set_avatar_critter(5)
	_check("an owned critter becomes the avatar", TSProfile.avatar() == 5)
	TSClock.offset = was_season_clock


func _test_clubs() -> void:
	TSProfile.leave_club()
	TSProfile.coin_count = 50000
	_check("a crude club name is refused", not TSProfile.is_valid_club_name("sh1t club"))
	_check("joining a club", TSProfile.join_club("Cozy Nest") and TSProfile.has_club and not TSProfile.club_is_owner)
	_check("its chat is seeded", TSProfile.club_chat.size() == 3)
	_check("its roster has the player as a Member", TSProfile.club_roster().any(func(m): return m["is_player"] and m["rank"] == TSProfile.RANK_MEMBER))
	_check("posting to chat", TSProfile.post_club_chat("hello friends") and TSProfile.club_chat.back()["is_player"])
	TSProfile.leave_club()
	var before := TSProfile.coin_count
	_check("founding a club costs %s coins" % TSProfile.fmt_coins(TSProfile.CLUB_CREATE_COST), TSProfile.create_club("Egg Friends", 3) and TSProfile.coin_count == before - TSProfile.CLUB_CREATE_COST and TSProfile.club_is_owner)
	_check("the club board lists the player's club", TSProfile.club_standings().any(func(e): return e["is_player"]))
	TSProfile.leave_club()


func _test_hunt() -> void:
	TSProfile.last_level = TSNav.FEATURES_UNLOCK_LEVEL
	TSHunt.start_day = 0
	TSHunt.roll()
	_check("the Eggsperience starts on day 1", TSHunt.start_day > 0 and TSHunt.today_day() == 1 and TSHunt.day_unlocked(1) and not TSHunt.day_unlocked(2))
	var before := TSProfile.coin_count
	TSProfile.coin_notices.clear()
	TSHunt.note_level_reached(TSHunt.goal_level(1, 0))
	TSProfile.record_quest_event("clear", 60)
	TSProfile.record_quest_event("booster", 1)
	_check("finishing day 1's quests readies its coins, unpaid", TSHunt.claimable(1) and not TSHunt.day_claimed(1) and TSProfile.coin_count == before)
	_check("and lights the event's dot", TSHunt.has_alert())
	_check("collecting pays them, once", TSHunt.claim(1) > 0 and TSHunt.day_claimed(1) and TSProfile.coin_count > before and TSHunt.claim(1) == 0)
	_check("nothing listed for the win card", TSProfile.coin_notices.is_empty())
	# Day 2 finished but never collected: a new hunt pays it rather than lose it.
	TSHunt.start_day -= 1
	TSHunt.note_level_reached(TSHunt.goal_level(2, 0))
	TSHunt.progress[1]["sticker"] = 1
	var left_unclaimed := TSHunt.claimable(2) or TSProfile.collection_level() < 2
	before = TSProfile.coin_count
	TSHunt.start_day -= TSHunt.HUNT_LENGTH_DAYS
	TSHunt.roll()
	_check("a new hunt pays a finished day left uncollected", not TSHunt.claimable(2) and (TSProfile.coin_count > before or TSProfile.collection_level() < 2) and left_unclaimed)


func _test_purchases() -> void:
	var billing := preload("res://scripts/meta/billing.gd").new()
	add_child(billing)   # under this node: the root is still setting up its children
	var before := TSProfile.coin_count
	var bombs := TSProfile.bomb_count
	billing.purchase("egg_bundle_value")
	_check("a bundle grants its coins and bombs (simulated store)", TSProfile.coin_count == before + 50000 and TSProfile.bomb_count == bombs + 11)
	_check("any purchase makes the player a payer", TSProfile.is_payer)
	before = TSProfile.coin_count
	billing.purchase(billing.NO_ADS)
	_check("the No Ads pass comes with %s coins" % TSProfile.fmt_coins(TSProfile.NO_ADS_PASS_COINS), TSProfile.no_ads and TSProfile.coin_count == before + TSProfile.NO_ADS_PASS_COINS)
	before = TSProfile.coin_count
	TSProfile.no_ads = false
	TSProfile.battle_pass_purchased = false
	var boosted := TSProfile.boost_earned_coins(1000)
	_check("earned coins are not boosted without a pass", boosted == 1000)
	TSProfile.no_ads = true
	_check("the No Ads pass boosts earned coins by %d%%" % TSProfile.no_ads_coin_bonus_percent(), TSProfile.boost_earned_coins(1000) == 1000 + 10 * TSProfile.no_ads_coin_bonus_percent())
	_test_holiday_sales()
	# The dated sales are marked as had, so one running today doesn't go first.
	TSSales.fired = {"hatch_day_2026": true, "christmas_2026": true}
	TSSales.active_id = ""
	TSProfile.unlock_floor = 0
	TSProfile.last_level = int(TSSales.offer("starter_sprinkle")["level"])
	_check("the starter sale starts on its own level", TSSales.roll() and TSSales.current()["id"] == "starter_sprinkle")
	billing.purchase("egg_popup_starter_sprinkle")
	_check("buying it ends it", TSSales.current().is_empty())
	_test_unlisted_sale()
	billing.queue_free()


## No sale starts while the store hasn't listed its product, and it isn't used
## up: it starts once the store has it.
func _test_unlisted_sale() -> void:
	var store: Node = Engine.get_main_loop().root.get_node("Billing")
	TSSales.fired = {"hatch_day_2026": true, "christmas_2026": true}
	TSSales.active_id = ""
	store.simulated = false
	_check("no sale until the store lists its product", not TSSales.roll() and TSSales.current().is_empty()
		and not TSSales.fired.has("starter_sprinkle"))
	store._on_product_details({"response_code": 0, "product_details": [{"product_id": "egg_popup_flash_sale"}]})
	_check("another product listed doesn't start it", not TSSales.roll())
	store._on_product_details({"response_code": 0, "product_details": [{"product_id": "egg_popup_starter_sprinkle"}]})
	_check("it starts once Google Play lists it", TSSales.roll() and TSSales.current()["id"] == "starter_sprinkle")
	store._on_store_event({"type": "product_info", "result": "ok", "ids": ["egg_popup_christmas_2026"], "localized_prices": ["$4.99"]})
	_check("as does one the App Store lists", store.listed("egg_popup_christmas_2026") and not store.listed("egg_popup_hatch_day_2026"))
	store.simulated = true
	store._listed = {}
	store._prices = {}
	store._details_known = false
	TSSales.active_id = ""


## The Christmas Feast: Christmas week, for what the Hatch Day Feast was.
func _test_holiday_sales() -> void:
	var xmas := TSSales.offer("christmas_2026")
	var hatch := TSSales.offer("hatch_day_2026")
	TSSales.fired = {}
	for day: Array in [["2026-12-20", false], ["2026-12-21", true], ["2026-12-25", true], ["2026-12-27", true], ["2026-12-28", false]]:
		var noon := TSSales._local_unix(day[0], false) + 12 * 3600
		_check("the Christmas Feast is %s on %s" % ["on" if day[1] else "off", day[0]], TSSales.is_due(xmas, noon, 7) == day[1])
	_check("from level 7", not TSSales.is_due(xmas, TSSales._local_unix("2026-12-25", false), 6))
	_check("it sells what the Hatch Day Feast did, at its price", TSSales.contents(xmas) == TSSales.contents(hatch)
		and xmas["price"] == hatch["price"] and xmas["orig_price"] == hatch["orig_price"] and xmas["min_level"] == hatch["min_level"])


## The No Ads pass is $4.99 until 6 Dec 2026 00:00 UTC, then $7.99. The pin is
## the unix clock, not TSClock: the collection checks hold that on 15 Nov.
func _test_no_ads_price() -> void:
	var at := Time.get_unix_time_from_datetime_dict({
		"year": 2026, "month": 12, "day": 6, "hour": 0, "minute": 0, "second": 0,
	})
	_check("6 Dec 2026 00:00 UTC is the day the price rises", int(float(at) / 86400.0) == TSProfile.NO_ADS_PRICE_UP_DAY)
	var was := TSProfile.no_ads_price_unix
	var store: Node = Engine.get_main_loop().root.get_node("Billing")
	var had_price: bool = bool(store._prices.has(Billing.NO_ADS))
	var saved_price: String = str(store._prices.get(Billing.NO_ADS, ""))
	store._prices.erase(Billing.NO_ADS)
	var shop: Node = load("res://scripts/screens/shop.gd").new()
	TSProfile.no_ads_price_unix = float(at) - 1.0
	_check("before that UTC day the pass is $4.99, in analytics and on the Shop",
		TSProfile.no_ads_price_cents() == 499 and TSProfile.no_ads_price_label() == "$4.99"
		and GA.price_cents(Billing.NO_ADS) == 499
		and shop._price({"product_id": Billing.NO_ADS, "price": "$4.99"}) == "$4.99")
	TSProfile.no_ads_price_unix = float(at)
	_check("from 6 Dec 2026 00:00 UTC it is $7.99",
		TSProfile.no_ads_price_cents() == 799 and TSProfile.no_ads_price_label() == "$7.99"
		and GA.price_cents(Billing.NO_ADS) == 799
		and shop._price({"product_id": Billing.NO_ADS, "price": "$4.99"}) == "$7.99")
	store._prices[Billing.NO_ADS] = "7,99 €"
	_check("a live store price wins over the fallback", shop._price({"product_id": Billing.NO_ADS, "price": "$4.99"}) == "7,99 €")
	store._prices.erase(Billing.NO_ADS)
	if had_price:
		store._prices[Billing.NO_ADS] = saved_price
	_check("another pack keeps its catalog price",
		shop._price({"product_id": "egg_coins_5000", "price": "$0.99"}) == "$0.99" and GA.price_cents("egg_coins_5000") == 99)
	TSProfile.no_ads_price_unix = -1.0
	var today := 799 if int(Time.get_unix_time_from_system() / 86400.0) >= TSProfile.NO_ADS_PRICE_UP_DAY else 499
	_check("with no pin, the price follows the device's UTC day", TSProfile.no_ads_price_cents() == today)
	TSProfile.no_ads_price_unix = was
	shop.free()


func _test_levels() -> void:
	# Duckdoku's curve, spot-checked against its level design sheet -- but for
	# the loop's Extremes at 56 and 61, which play as Expert (one Extreme a loop).
	var sheet := {1: 0, 6: 0, 7: 1, 9: 0, 15: 2, 22: 3, 25: 4, 30: 3, 37: 4, 46: 4, 50: 0, 51: 1, 54: 3, 56: 3, 61: 3, 70: 4}
	var wrong: Array = []
	for lvl in sheet:
		if TSLevels._planned_tier(lvl) != sheet[lvl]:
			wrong.append(lvl)
	_check("softened levels play a tier easier: no Expert or Extreme before level 30", TSLevels.difficulty_for_level(46) == 3 and TSLevels.difficulty_for_level(23) == 1 and TSLevels.difficulty_for_level(101) == 2 and range(1, 30).all(func(l): return TSLevels.difficulty_for_level(l) <= 2))
	_check("the tiers follow Duckdoku's curve (wrong at %s)" % [wrong], wrong.is_empty())
	var loops := true
	for lvl in range(71, 131):   # (as planned: a few levels play easier, below)
		loops = loops and TSLevels._planned_tier(lvl) == TSLevels._planned_tier(lvl - 20)
	_check("after level 70 the 51-70 stretch repeats", loops)
	_check("a new blocker's first egg is a breather: Intermediate at most", TSLevels.difficulty_for_level(TSLevels.LOCK_FROM_LEVEL) <= 1 and TSLevels.difficulty_for_level(TSLevels.VINE_FROM_LEVEL) <= 1)
	var baked := true
	var sigs := {}
	var baked_count := 0
	for lvl in range(1, 51):
		if TSLevels.is_explosive(lvl) or TSLevels.is_boss(lvl):
			baked = baked and TSLevels.baked_board(lvl).is_empty()   # explosives levels and the Keeper's are generated
			continue
		baked_count += 1
		var data := TSLevels.baked_board(lvl)
		baked = baked and not data.is_empty()
		var ball := TSBoard.new()
		ball.load_dict(data)
		sigs[ball.surface_signature()] = true
	_check("levels 1-50 are baked but the explosives levels and the boss, and no two look alike, however turned (%d different)" % sigs.size(), baked and sigs.size() == baked_count and baked_count == 43)
	_check("51 on are generated", TSLevels.baked_board(51).is_empty())
	var b := TSBoard.new()
	b.load_dict(TSLevels.baked_board(12))
	var round_trip := b.to_dict()
	var src := TSLevels.baked_board(12)
	var same: bool = round_trip["kinds"].size() == src["kinds"].size()
	for c in TSBoard.COLS:
		for r in TSBoard.ROWS:
			var a: Array = round_trip["cells"][c][r]
			var s: Array = src["cells"][c][r]
			same = same and a.size() == s.size()
			for k in mini(a.size(), s.size()):
				same = same and int(a[k]) == int(s[k])
	_check("a baked ball loads back exactly", same)
	var whole := true
	for id in b.plate_kind:
		var kind := int(b.plate_kind[id])
		whole = whole and (b.plate_cols[id] as Array).size() == (TSBoard.SHAPES[kind]["offsets"] as Array).size()
	_check("its pieces are whole", whole and b.initial_blocks > 0)
	_check("Beginner deals the two lines", TSLevels.rules_for_tier(0)["pieces"] == [TSBoard.I_FLAT, TSBoard.I_UPRIGHT])
	_check("Intermediate and Hard add the O square", TSLevels.rules_for_tier(1)["pieces"] == [TSBoard.I_FLAT, TSBoard.I_UPRIGHT, TSBoard.O] and TSLevels.rules_for_tier(2)["pieces"] == TSLevels.rules_for_tier(1)["pieces"])
	_check("Expert and Extreme add the plus on top", TSLevels.rules_for_tier(3)["pieces"] == [TSBoard.I_FLAT, TSBoard.I_UPRIGHT, TSBoard.O, TSBoard.PLUS] and TSLevels.rules_for_tier(4)["pieces"] == TSLevels.rules_for_tier(3)["pieces"])
	var own_pieces := true
	for lvl in range(1, TSLevels.LEVEL_PLAN.size() + 1):
		if TSLevels.is_explosive(lvl) or TSLevels.is_boss(lvl):
			continue   # generated
		var ball := TSBoard.new()
		ball.load_dict(TSLevels.baked_board(lvl))
		var want: Array = TSLevels.rules_for_level(lvl)["pieces"]
		var found := {}
		for id in ball.plate_kind:
			found[int(ball.plate_kind[id])] = true
		for kind in found.keys():
			own_pieces = own_pieces and (want.has(kind) or TSBoard.is_obstacle(kind))
		for kind in want:
			own_pieces = own_pieces and found.has(int(kind))
	_check("every baked ball is built from exactly its level's pieces", own_pieces)
	_check("level 3 is only squares and upright lines, level 4 flat lines and pluses, level 6 upright lines and pluses", TSLevels.rules_for_level(3)["pieces"] == [TSBoard.O, TSBoard.I_UPRIGHT] and TSLevels.rules_for_level(4)["pieces"] == [TSBoard.I_FLAT, TSBoard.PLUS] and TSLevels.rules_for_level(5)["pieces"] == TSLevels.LINES and TSLevels.rules_for_level(6)["pieces"] == [TSBoard.I_UPRIGHT, TSBoard.PLUS])
	var pairs_ok := true
	var last_pair: Array = []
	for lvl in range(TSLevels.BEGINNER_MIX_FROM, TSLevels.LEVEL_PLAN.size() + 1):
		if TSLevels.difficulty_for_level(lvl) != 0 or TSLevels.is_boss(lvl):
			continue   # (the Keeper's lesson is no ordinary egg)
		var pair: Array = TSLevels.rules_for_level(lvl)["pieces"]
		pairs_ok = pairs_ok and pair.size() == 2 and pair != last_pair
		last_pair = pair
	_check("Beginner levels from %d are two pieces each, never the same pair twice running" % TSLevels.BEGINNER_MIX_FROM, pairs_ok and TSLevels.rules_for_level(9)["pieces"] != TSLevels.LINES)
	var l_cells: Array = TSBoard.SHAPES[TSBoard.L]["offsets"]
	_check("the L is a capital L: a stem of three with a foot of three along the bottom", l_cells.size() == 5 and l_cells.has(Vector2i(0, 0)) and l_cells.has(Vector2i(1, 0)) and l_cells.has(Vector2i(2, 0)) and l_cells.has(Vector2i(0, 1)) and l_cells.has(Vector2i(0, 2)))
	var t_cells: Array = TSBoard.SHAPES[TSBoard.T]["offsets"]
	_check("the T is a capital T: a bar of three on top of a stem of two", t_cells.size() == 5 and t_cells.has(Vector2i(0, 2)) and t_cells.has(Vector2i(1, 2)) and t_cells.has(Vector2i(2, 2)) and t_cells.has(Vector2i(1, 1)) and t_cells.has(Vector2i(1, 0)))
	var mixes_ok := true
	var last_mix := {}
	var seen_l := false
	var seen_t := false
	for lvl in range(1, 71):
		var tier := TSLevels.difficulty_for_level(lvl)
		if not TSLevels.TIER_MIX.has(tier) or TSLevels.is_explosive(lvl):
			continue
		var mix: Array = TSLevels.rules_for_level(lvl)["pieces"]
		var distinct := {}
		for k in mix:
			distinct[k] = true
			mixes_ok = mixes_ok and (TSLevels.PIECE_POOL.has(k) or int(k) == TSBoard.Z and TSLevels.has_z(lvl))
		mixes_ok = mixes_ok and distinct.size() == int(TSLevels.TIER_MIX[tier]) and mix != last_mix.get(tier, [])
		last_mix[tier] = mix
		seen_l = seen_l or mix.has(TSBoard.L)
		seen_t = seen_t or mix.has(TSBoard.T)
	var z_cells: Array = TSBoard.SHAPES[TSBoard.Z]["offsets"]
	_check("the Z is two on top, one under the second, two along the bottom", z_cells.size() == 5 and z_cells.has(Vector2i(0, 2)) and z_cells.has(Vector2i(1, 2)) and z_cells.has(Vector2i(1, 1)) and z_cells.has(Vector2i(1, 0)) and z_cells.has(Vector2i(2, 0)))
	var with_z := range(1, 661).filter(func(n: int) -> bool: return TSLevels.has_z(n))
	_check("it comes in at level %d and on plenty after (%d of 660)" % [TSLevels.Z_FROM_LEVEL, with_z.size()], int(with_z[0]) == TSLevels.Z_FROM_LEVEL and with_z.size() > 120)
	_check("Hard levels mix 3 of the %d pieces, Expert and Extreme 4 (explosives levels 3), never the same mix twice running" % TSLevels.PIECE_POOL.size(), mixes_ok and seen_l and seen_t)
	var first := TSBoard.new()
	first.load_dict(TSLevels.baked_board(1))
	var two_deep := first.shell_depth == 2 and first.largest_group() <= 2
	for column in first.cells:
		for stack in column:
			two_deep = two_deep and (stack as Array).size() == 2 and not (stack as Array).has(TSBoard.HOLE)
	var second := TSBoard.new()
	second.load_dict(TSLevels.baked_board(2))
	_check("level 1's egg is two full layers everywhere, with no ready-made match; level 2's is %d deep" % TSBoard.SHELL_DEPTH, two_deep and second.shell_depth == TSBoard.SHELL_DEPTH and second.clone().shell_depth == TSBoard.SHELL_DEPTH)
	var seeds := {}
	for lvl in range(1, 201):
		seeds[TSLevels.seed_for_level(lvl)] = true
	_check("a generated level is always the same ball, and no two levels share one", TSLevels.seed_for_level(57) == TSLevels.seed_for_level(57) and seeds.size() == 200)
	var d := TSLevels.daily_level()
	_check("the Daily Egg is never Beginner or Extreme (level %d)" % d, TSLevels.difficulty_for_level(d) > 0 and TSLevels.difficulty_for_level(d) != TSLevels.DIFF_EXTREME)


# The three boosters: each arrives at its level with a starting stock, and the
# mid-game buy is the Shop's five-pack pro rata.
func _test_boosters() -> void:
	TSProfile.bombs_unlocked = false
	TSProfile.bomb_count = 0
	TSProfile.note_level_started(2)
	var none_yet := not TSProfile.bombs_unlocked
	TSProfile.note_level_started(TSProfile.BOMB_UNLOCK_LEVEL)
	_check("bombs arrive at level %d (where they are taught), not level 2" % TSProfile.BOMB_UNLOCK_LEVEL, none_yet and TSProfile.BOMB_UNLOCK_LEVEL == 3 and TSProfile.bombs_unlocked and TSProfile.bomb_count == TSProfile.BOMB_UNLOCK_GRANT)
	TSProfile.swaps_unlocked = false
	TSProfile.swap_count = 0
	TSProfile.rocks_unlocked = false
	TSProfile.rock_count = 0
	TSProfile.note_level_started(TSProfile.SWAP_UNLOCK_LEVEL - 1)
	_check("no Swap before level %d" % TSProfile.SWAP_UNLOCK_LEVEL, not TSProfile.swaps_unlocked and TSProfile.swap_count == 0)
	TSProfile.note_level_started(TSProfile.SWAP_UNLOCK_LEVEL)
	_check("the Swap arrives at level %d with %d" % [TSProfile.SWAP_UNLOCK_LEVEL, TSProfile.SWAP_UNLOCK_GRANT], TSProfile.swaps_unlocked and TSProfile.swap_count == TSProfile.SWAP_UNLOCK_GRANT and not TSProfile.rocks_unlocked)
	TSProfile.note_level_started(TSProfile.ROCKS_UNLOCK_LEVEL)
	_check("Rocks arrive at level %d with %d shots" % [TSProfile.ROCKS_UNLOCK_LEVEL, TSProfile.ROCKS_UNLOCK_GRANT], TSProfile.rocks_unlocked and TSProfile.rock_count == TSProfile.ROCKS_UNLOCK_GRANT)
	TSProfile.note_level_started(TSProfile.ROCKS_UNLOCK_LEVEL + 1)
	_check("and only once", TSProfile.rock_count == TSProfile.ROCKS_UNLOCK_GRANT and TSProfile.swap_count == TSProfile.SWAP_UNLOCK_GRANT)
	var fair := true
	for id in TSProfile.BOOSTERS:
		fair = fair and TSProfile.booster_buy_cost(id) * TSProfile.BOMB_PACK_AMOUNT == TSProfile.booster_pack_cost(id) * TSProfile.booster_buy_count(id)
	_check("every booster's mid-game buy is its pack pro rata", fair)
	_test_cadence()


## New players meet one thing at a time, and a save that already passed an old
## gate keeps it.
func _test_cadence() -> void:
	TSProfile.unlock_floor = 0
	TSProfile.piece_counter_legacy = false
	TSProfile.last_level = 8
	_check("a new player at 8 has the collection, but no features or daily egg", TSNav.collection_unlocked() and not TSNav.features_unlocked() and not TSNav.daily_unlocked())
	_check("and no piece counter yet", TSLevels.piece_budget(8) == 0 and TSLevels.piece_budget(9) > 0)
	var l2 := TSLevels.rules_for_level(2)
	_check("level 2 is a thin shell, a small hole and a helpful deal", int(l2["shell_depth"]) == 2 and int(l2["escape_size"]) == 2 and float(l2["common_bias"]) >= 0.9)
	_check("the early gates are spaced out", TSProfile.SWAP_UNLOCK_LEVEL >= TSProfile.BOMB_UNLOCK_LEVEL + 2 and TSProfile.ROCKS_UNLOCK_LEVEL >= TSProfile.SWAP_UNLOCK_LEVEL + 2 and TSNav.FEATURES_UNLOCK_LEVEL > 10 and TSNav.COLLECTION_UNLOCK_LEVEL < TSProfile.SWAP_UNLOCK_LEVEL and TSNav.DAILY_UNLOCK_LEVEL >= TSNav.FEATURES_UNLOCK_LEVEL + 2 and int(TSSales.offer("starter_sprinkle")["level"]) > TSProfile.ROCKS_UNLOCK_LEVEL)
	TSProfile.unlock_floor = 9
	_check("an older save past 5 keeps the collection", TSNav.collection_unlocked())
	_check("and past 7 keeps home features", TSNav.features_unlocked())
	_check("but not the daily egg, which was level 10", not TSNav.daily_unlocked())
	TSProfile.piece_counter_legacy = true
	_check("and keeps the piece counter from level 6", TSLevels.piece_budget(6) > 0)
	TSProfile.unlock_floor = 12
	_check("an older save past 10 keeps the daily egg", TSNav.daily_unlocked())
	TSSales.fired = {}
	TSSales.active_id = ""
	_check("and can still be offered the starter sale from level 8", TSSales.is_due(TSSales.offer("starter_sprinkle"), TSSales._now(), 8))
	TSProfile.unlock_floor = 0
	TSProfile.piece_counter_legacy = false
	TSProfile.last_level = 12
	TSSales.fired = {}
	TSSales.active_id = ""
	_check("a new player is not offered that sale at level 8", not TSSales.is_due(TSSales.offer("starter_sprinkle"), TSSales._now(), 8))
	TSProfile.add_boosters("rocks", -99)
	_check("spending can't go below zero", TSProfile.rock_count == 0)


# The level songs play shuffled, every song once per round before any repeats,
# and never the same song twice in a row, even across rounds.
func _test_level_music() -> void:
	var rounds_ok := true
	var no_repeat := true
	var last := ""
	var orders := {}
	for round_i in 30:
		var seen := {}
		for i in TSSfx.level_songs().size():
			var song := TSSfx.next_level_song()
			seen[song] = true
			no_repeat = no_repeat and song != last
			last = song
			orders[round_i] = str(orders.get(round_i, "")) + song
		rounds_ok = rounds_ok and seen.size() == TSSfx.level_songs().size()
	var distinct := {}
	for k in orders:
		distinct[orders[k]] = true
	_check("each round of level songs plays all %d once" % TSSfx.level_songs().size(), rounds_ok)
	var xmas := TSSfx.level_songs("christmas")
	_check("Christmas plays Christmas Puzzle on Home, the usual level songs in levels", xmas == TSSfx.LEVEL_MUSIC and TSSfx.menu_song("christmas") == "res://audio/christmas_puzzle.mp3" and ResourceLoader.exists("res://audio/christmas_puzzle.mp3") and TSSfx.menu_song("autumn") == TSSfx.MENU_MUSIC and not ResourceLoader.exists("res://audio/christmas_puzzle_jingle.mp3"))
	_check("the boss song is there, looping on its own, and not in the level rotation", ResourceLoader.exists(TSSfx.BOSS_MUSIC) and not TSSfx.level_songs().has(TSSfx.BOSS_MUSIC) and TSSfx.MUSIC_VOLUME_DB.has("boss"))
	_check("no level song plays twice in a row", no_repeat)
	_check("the order is shuffled round to round", distinct.size() > 1)


# The sky behind the egg moves on every five levels: morning, day, sunset,
# night, dawn, then round again.
func _test_skies() -> void:
	var names: Array = []
	for level in [1, 5, 6, 10, 11, 16, 21, 25, 26, 31]:
		names.append(TSToon.sky_for_level(level)["name"])
	_check("every five levels the sky moves on a time of day, and cycles (%s)" % ", ".join(names),
		names == ["Day", "Day", "Sunset", "Sunset", "Night", "Dawn", "Morning", "Morning", "Day", "Sunset"])
	var at_night: bool = TSToon.sky_for_level(11)["name"] == "Night"
	for n in range(1, 700):
		if TSLevels.is_boss_fight_slot(n):
			at_night = at_night and TSToon.sky_for_level(n)["name"] == "Night"
	_check("every boss comes at night: level 11 and all the boss fights", at_night)


# A ball in play written to disk comes back whole at the next launch -- the
# same cells, pieces, hearts and aim -- and is dropped once forgotten.
func _test_parked_ball() -> void:
	var b := TSBoard.new()
	b.generate(1234, TSLevels.rules_for_level(12))
	b.cleared_blocks = 7
	var s := {"board": b, "daily": false, "level": 12, "difficulty": 1, "cur_type": 2, "next_type": 3,
		"cursor": Vector2i(5, 4), "lives": 2, "first_attempt": false, "lose_ad_used": true, "continues_bought": 1}
	var was_persist := TSProfile.persist
	TSProfile.persist = true
	TSSession.forget()
	TSSession.write(s)
	TSSession.has_saved_game = false
	TSSession.state = {}
	TSSession.restore()
	var back: Dictionary = TSSession.state
	var same: bool = TSSession.has_saved_game and back.has("board") \
		and JSON.stringify((back["board"] as TSBoard).to_dict()) == JSON.stringify(b.to_dict()) \
		and back["cursor"] == Vector2i(5, 4) and int(back["lives"]) == 2 and int(back["level"]) == 12 \
		and (back["board"] as TSBoard).shell_depth == b.shell_depth and (back["board"] as TSBoard).cleared_blocks == 7 \
		and int(back.get("continues_bought", 0)) == 1   # or a relaunch would put the first continue back on sale
	TSSession.clear()
	_check("a ball in play survives the app being closed (written, read back whole, then dropped)", same and not FileAccess.file_exists(TSSession.PATH))
	TSProfile.persist = was_persist


# The clock: an HTTP date reads back exactly, a device clock off by hours is
# corrected (and everything reading TSClock moves with it), a close one isn't.
func _test_clock() -> void:
	_check("an HTTP date reads", TSClock.parse_http_date("Mon, 05 Oct 2026 10:00:00 GMT") == int(Time.get_unix_time_from_datetime_string("2026-10-05T10:00:00")) and TSClock.parse_http_date("garbage") == 0)
	var device := Time.get_unix_time_from_system()
	TSClock.apply_network_time(device + 3 * 3600)
	var corrected := absf(TSClock.now() - (device + 3 * 3600)) < 5.0
	TSClock.apply_network_time(Time.get_unix_time_from_system() + 30)
	_check("a clock hours off is corrected by the network's; one a few seconds off is left alone", corrected and TSClock.offset == 0.0)


# Leaderboards and the win streak open on their dates (the editor has them on
# regardless); Clubs have no date yet and stay "coming soon", in the editor too.
func _test_soon() -> void:
	_check("leaderboards stay shut the day before November 11 and open on it",
		not TSNav.leaderboards_open_on("2026-11-10") and TSNav.leaderboards_open_on("2026-11-11") and TSNav.leaderboards_open_on("2027-01-02"))
	_check("Clubs stay shut, with no date", not TSNav.clubs_open() and not TSNav.clubs_open_on("2027-01-07") and not TSNav.clubs_open_on("2030-01-01"))
	_check("the win streak stays off the day before November 4 and starts on it",
		not TSNav.win_streak_open_on("2026-11-03") and TSNav.win_streak_open_on("2026-11-04") and TSNav.win_streak_open_on("2027-01-02"))
	var released := TSNav.as_released
	var was := TSClock.offset
	TSNav.as_released = true
	TSClock.offset = Time.get_unix_time_from_datetime_string("2026-11-03T12:00:00") - Time.get_unix_time_from_system()
	var before := TSProfile.win_streak_counts(20)
	TSClock.offset = Time.get_unix_time_from_datetime_string("2026-11-04T12:00:00") - Time.get_unix_time_from_system()
	_check("as players see it, no level counts toward a streak until November 4", not before and TSProfile.win_streak_counts(20) and not TSProfile.win_streak_counts(6))
	TSClock.offset = was
	TSNav.as_released = released
	# The season board runs with the Battle Pass season: same key change, same end.
	var keep := TSClock.offset
	var at := func(when: String) -> void:
		TSClock.offset = Time.get_unix_time_from_datetime_string(when) - Time.get_unix_time_from_system()
	at.call("2026-11-30T12:00:00")
	var late_s1 := TSProfile._period_key("season")
	var left := TSProfile.seconds_until_season_reset()
	var pass_left := TSProfile.battle_pass_seconds_remaining()
	var length := TSProfile.period_length_days("season")
	at.call("2026-12-01T12:00:00")
	var early_s2 := TSProfile._period_key("season")
	TSClock.offset = keep
	_check("the season board ends when the Battle Pass season does (Dec 1), not on the 1st of a month",
		late_s1 == "S1" and early_s2 == "S2" and absi(left - 12 * 3600) < 120 and left == pass_left)
	_check("its first season counts from the leaderboards' opening (Nov 11 to Dec 1: 20 days)", length == 20)


func _test_meta_events() -> void:
	var t := TSAnalytics.meta_event_for("tutorial_complete", {})
	_check("meta: the first lesson is Meta's tutorial completion", t.size() == 2 and t[0] == "fb_mobile_tutorial_completion")
	for lv in [5, 10, 20]:
		var m := TSAnalytics.meta_event_for("level_%d_won" % lv, {})
		_check("meta: level %d is a level achieved with its number" % lv, m.size() == 2 and m[0] == "fb_mobile_level_achieved" and m[1]["fb_level"] == lv)
	var v := TSAnalytics.meta_event_for("valuable_player", {"why": "level_10"})
	_check("meta: valuable_player goes with only its reason", v.size() == 2 and v[0] == "valuable_player" and v[1] == {"why": "level_10"})
	_check("meta: nothing else (ads, level starts, GameAnalytics-only events) goes to Meta", TSAnalytics.meta_event_for("level_start", {"level": "3"}).is_empty() and TSAnalytics.meta_event_for("ad_rewarded_earned", {"count": "1"}).is_empty() and TSAnalytics.meta_event_for("level_end", {}).is_empty())
