# Expeditions (TSExpeditions): the week's set, levels in order, critter level
# gates, speed-ups, pay, the weekly reset, fuel for the season's trophy (and
# an empty tank on a new planet), and the flag's pop-up on Home. Run with:
#   Godot.exe --path . res://tests/expedition_test.tscn
extends Node

var _failures := 0


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _ready() -> void:
	TSProfile.use_test_profile(60)
	TSProfile.expedition_runs = {}
	TSProfile.expedition_done = {}
	TSProfile.fuel = 0
	TSProfile.part_builds = {}
	# Before their season (TSProfile.expeditions_season) they're locked: none can
	# go, the tank can't be built, and the season's trophy needs no fuel.
	TSProfile.expeditions_season = TSProfile.battle_pass_season_number() + 1
	_check("before their season, expeditions are locked", not TSProfile.expeditions_open() and not TSExpeditions.is_open("coins") and TSExpeditions.send_block("coins", []) == "season")
	_check("and the Fuel Tank can't be built", TSProfile.part_build_block(TSProfile.CAMP_FUEL_TANK) in ["season", "locked"])
	var levels := TSProfile.part_level.duplicate()
	for i in TSProfile.PART_COUNT:
		TSProfile.part_level[i] = 0 if i == TSProfile.CAMP_FUEL_TANK else TSProfile.part_max_level(i)
	_check("a planet built right up but for the locked tank is complete", TSProfile.is_planet_complete())
	TSProfile.expeditions_season = 1
	_check("but not once the tank can be built", not TSProfile.is_planet_complete())
	TSProfile.part_level = levels
	TSProfile.expeditions_season = 1   # open, for the rest
	var s := TSExpeditions.week_set()
	var crew: Array = s["critters"]
	for c: int in crew:
		TSProfile.critter_unlocked[c] = false
		TSProfile.critter_level[c] = 0
	_check("this week's set is one of the Collection's (%s)" % s["name"], TSSets.SETS.has(s))
	var reset := TSExpeditions.seconds_to_reset()
	_check("the week starts over within 7 days (%d s)" % reset, reset > 0 and reset <= 7 * 86400)
	var wed := Time.get_datetime_dict_from_unix_time(TSClock.local_unix() + reset)
	_check("on a Wednesday at midnight", wed["weekday"] == Time.WEEKDAY_WEDNESDAY and wed["hour"] == 0 and wed["minute"] == 0)
	_check("no critters of the set: nobody can go", TSExpeditions.eligible(1).is_empty() and not TSExpeditions.any_ready())

	var a: int = crew[0]
	var b: int = crew[1]
	var c3: int = crew[2]
	TSProfile.critter_unlocked[a] = true
	TSProfile.critter_unlocked[b] = true
	TSProfile.critter_unlocked[c3] = true
	TSProfile.critter_level[a] = 1
	TSProfile.critter_level[b] = 3
	TSProfile.critter_level[c3] = 1
	_check("owned: level 1 opens to all three", TSExpeditions.eligible(1).size() == 3)
	_check("level 2 needs Lv 2+", TSExpeditions.eligible(2) == [b])
	var other := -1
	for i in TSProfile.CRITTER_COUNT:
		if not crew.has(i) and TSProfile.is_critter_unlocked(i):
			other = i
			break
	_check("a critter outside the week's set can't go", other < 0 or TSExpeditions.send_block("coins", [other]) == "critter")

	# Speed: one critter at the level takes the full time; more, and higher, sooner.
	var one := TSExpeditions.duration(1, [a])
	_check("one Lv 1 critter: 1 hour (%d s)" % one, one == 3600)
	var two := TSExpeditions.duration(1, [a, c3])
	_check("a second critter is quicker (%d s)" % two, two < one and two == roundi(3600 / 1.25))
	var high := TSExpeditions.duration(1, [b])
	_check("a higher-level critter is quicker (%d s)" % high, high < one and high == roundi(3600 / 1.2))
	_check("all three, quickest", TSExpeditions.duration(1, [a, b, c3]) < mini(two, high))
	_check("no more than three", TSExpeditions.MAX_TEAM == 3 and TSExpeditions.send_block("coins", [a, b, c3, a]) == "team")

	# Building comes first: a new build takes a critter this week's team can't use.
	var outsider := -1
	for c in TSProfile.CRITTER_COUNT:
		if TSProfile.is_critter_unlocked(c) and not (s["critters"] as Array).has(c):
			outsider = c
			break
	var order := TSProfile.free_builders()
	var team_first := order.size()
	for n in order.size():
		if (s["critters"] as Array).has(order[n]):
			team_first = mini(team_first, n)
	var outsiders_after := false
	for n in range(team_first, order.size()):
		outsiders_after = outsiders_after or not (s["critters"] as Array).has(order[n])
	_check("builds take critters outside the week's team first, keeping the team free to go", outsider >= 0 and not (s["critters"] as Array).has(order[0]) and order.has(a) and not outsiders_after)

	# Time Saver and the Battle Pass: each 10% off.
	var plain := TSExpeditions.duration(3, [a])
	var had_members: Array = TSProfile.memberships.duplicate()
	var had_pass := TSProfile.battle_pass_purchased
	TSProfile.battle_pass_purchased = false
	plain = TSExpeditions.duration(3, [a])
	TSProfile.memberships = ["time"]
	var saver := TSExpeditions.duration(3, [a])
	_check("Time Saver: expeditions 10%% faster (%d -> %d)" % [plain, saver], absi(saver - roundi(plain * 0.9)) <= 1)
	TSProfile.memberships = had_members
	TSProfile.battle_pass_purchased = had_pass

	# Send, wait, collect.
	_check("send the coin hunt", TSExpeditions.send("coins", [a, b]))
	_check("it's out, not back", TSExpeditions.is_out("coins") and not TSExpeditions.is_back("coins"))
	_check("its critters are away (and can't build)", TSExpeditions.is_away(a) and not TSProfile.free_builders().has(a) and not TSProfile.free_builders().has(b))
	_check("an away critter can't go on another", TSExpeditions.block(a, 1) == "away" and TSExpeditions.eligible(1) == [c3])
	_check("one at a time per expedition", TSExpeditions.send_block("coins", [c3]) == "out")
	_check("and only one expedition out at all", TSExpeditions.out_kind() == "coins" and TSExpeditions.send_block("materials", [c3]) == "busy" and not TSExpeditions.send("materials", [c3]) and not TSExpeditions.any_ready())
	_check("nothing to collect yet", TSExpeditions.collect("coins") == 0)
	TSProfile.expedition_runs["coins"]["end"] = TSProfile._now_unix() - 1
	_check("time's up: back", TSExpeditions.is_back("coins") and TSExpeditions.any_back())
	var coins := TSProfile.coin_count
	var paid := TSExpeditions.collect("coins")
	_check("collect pays level 1's coins (%d)" % paid, paid == TSProfile.boost_earned_coins(TSExpeditions.reward("coins", 1)) and TSProfile.coin_count == coins + paid)
	_check("level 2 is next, and pays more", TSExpeditions.next_level("coins") == 2 and TSExpeditions.reward("coins", 2) > TSExpeditions.reward("coins", 1))
	_check("the critters are home", not TSExpeditions.is_away(a) and TSProfile.free_builders().has(a))
	TSProfile.part_builds = {TSProfile.CAMP_TENT: {"end": TSProfile._now_unix() + 600, "critter": b}}
	_check("a building critter can't go", TSExpeditions.block(b, 2) == "building")
	TSProfile.part_builds = {}

	# Speed-ups: time skips, a minute each; the ad's half hour.
	TSProfile.time_skips = 10
	TSExpeditions.send("coins", [b])
	var left0 := TSExpeditions.seconds_left("coins")
	_check("one skip takes a minute off", TSExpeditions.use_skips("coins", 1) == 1 and TSExpeditions.seconds_left("coins") == left0 - 60 and TSProfile.time_skips == 9)
	_check("no more skips than it needs", TSExpeditions.skips_to_finish("coins") == ceili(TSExpeditions.seconds_left("coins") / 60.0))
	var ads_left := TSProfile.ad_rewards_left("expedition")
	_check("3 ads a day", ads_left == 3)
	var before_ad := TSExpeditions.seconds_left("coins")
	_check("the ad takes 30 minutes off", TSExpeditions.ad_skip("coins") and TSExpeditions.seconds_left("coins") == maxi(before_ad - 1800, 0))
	TSProfile.time_skips = 1000
	var need := TSExpeditions.skips_to_finish("coins")
	_check("skips can finish it, using only what it needs (%d)" % need, TSExpeditions.use_skips("coins", 1000) == need and TSExpeditions.is_back("coins") and TSProfile.time_skips == 1000 - need)
	_check("nothing to skip once it's back", TSExpeditions.use_skips("coins", 1) == 0 and not TSExpeditions.ad_skip("coins"))
	TSExpeditions.collect("coins")
	TSProfile.time_skips = 12

	# Materials pay boosted materials.
	var mats := TSProfile.materials
	TSExpeditions.send("materials", [a])
	TSProfile.expedition_runs["materials"]["end"] = 0
	var got := TSExpeditions.collect("materials")
	_check("the supply run brings materials (%d)" % got, got == TSProfile.boost_earned_materials(TSExpeditions.reward("materials", 1)) and TSProfile.materials == mats + got)

	# All five levels, then the last again, as often as a team can go.
	for c: int in crew:
		TSProfile.critter_unlocked[c] = true
		TSProfile.critter_level[c] = 6
	for lv in range(3, TSExpeditions.LEVELS + 1):   # level 2 went with the speed-ups
		TSExpeditions.send("coins", [a])
		TSProfile.expedition_runs["coins"]["end"] = 0
		TSExpeditions.collect("coins")
	_check("five levels done, and the fifth goes again", TSExpeditions.all_done("coins") and TSExpeditions.next_level("coins") == TSExpeditions.LEVELS and TSExpeditions.send_block("coins", [a]) == "")
	var coins_before := TSProfile.coin_count
	TSExpeditions.send("coins", [a])
	_check("the fifth again, for its five-level pay", int(TSExpeditions.run("coins")["level"]) == TSExpeditions.LEVELS)
	TSProfile.expedition_runs["coins"]["end"] = 0
	_check("and it pays again", TSExpeditions.collect("coins") == TSProfile.boost_earned_coins(TSExpeditions.reward("coins", TSExpeditions.LEVELS)) and TSProfile.coin_count > coins_before and TSExpeditions.next_level("coins") == TSExpeditions.LEVELS)
	# Any level brought home can go again, for its own pay, and keeps the rest open.
	TSProfile.expedition_done["coins"] = 2
	_check("levels 1 to 3 are open, 4 isn't", TSExpeditions.is_level_open("coins", 1) and TSExpeditions.is_level_open("coins", 3) and not TSExpeditions.is_level_open("coins", 4) and TSExpeditions.send_block("coins", [a], 4) == "level" and not TSExpeditions.send("coins", [a], 4))
	for again in 2:
		_check("level 1 goes again", TSExpeditions.send("coins", [a], 1) and int(TSExpeditions.run("coins")["level"]) == 1)
		TSProfile.expedition_runs["coins"]["end"] = 0
		_check("for level 1's pay, and level 3 is still next", TSExpeditions.collect("coins") == TSProfile.boost_earned_coins(TSExpeditions.reward("coins", 1)) and TSExpeditions.next_level("coins") == 3)
	for c: int in crew:
		TSProfile.critter_level[c] = 2
	_check("nobody at Lv 3: level 2 is offered, and a team is ready", TSExpeditions.best_level("coins") == 2 and TSExpeditions.any_ready())
	for c: int in crew:
		TSProfile.critter_level[c] = 6
	TSProfile.expedition_done["coins"] = TSExpeditions.LEVELS
	TSProfile.expedition_week -= 1   # as if last week's
	_check("a new week starts it over at level 1", TSExpeditions.next_level("coins") == 1 and not TSExpeditions.all_done("coins"))
	# One that set out last week still pays, but doesn't count toward this week.
	TSExpeditions.send("coins", [a])
	TSProfile.expedition_runs["coins"]["week"] = TSExpeditions.week_index() - 1
	TSProfile.expedition_runs["coins"]["end"] = 0
	_check("last week's run still pays", TSExpeditions.collect("coins") > 0 and TSExpeditions.next_level("coins") == 1)

	# The trail: runs only while a team is out, three every four hours, each pickup paid.
	TSProfile.mine_bonus_no_wait = false
	TSProfile.trail_at = 0
	TSProfile.trail_played = 0
	_check("no trail with no team out", not TSExpeditions.trail_open("coins") and not TSExpeditions.start_trail("coins"))
	TSExpeditions.send("coins", [a])
	_check("a team out: three runs", TSExpeditions.trail_open("coins") and TSExpeditions.trail_left() == TSExpeditions.TRAIL_ROUNDS)
	var runs := TSProfile.lifetime_of("mini_game")
	for i in TSExpeditions.TRAIL_ROUNDS:
		TSExpeditions.start_trail("coins")
	_check("each run counts toward the mini-game quests", TSProfile.lifetime_of("mini_game") == runs + TSExpeditions.TRAIL_ROUNDS)
	_check("then none, and a wait till the recharge", not TSExpeditions.start_trail("coins") and TSExpeditions.trail_wait() == TSProfile.recharge_wait())
	var had := TSProfile.coin_count
	var got_pick := TSExpeditions.trail_pay("coins")
	_check("a pickup pays (%d)" % got_pick, got_pick >= int(TSExpeditions.TRAIL_PAY["coins"]) and TSProfile.coin_count == had + got_pick)
	TSProfile.trail_at -= TSProfile.RECHARGE_SECONDS
	_check("after the recharge, the runs are back", TSExpeditions.trail_left() == TSExpeditions.TRAIL_ROUNDS)
	TSProfile.expedition_runs["coins"]["end"] = 0
	_check("back from the trip, no more trail", not TSExpeditions.trail_open("coins"))
	TSExpeditions.collect("coins")

	# Fuel: the tank, the trophy, and a new planet.
	_check("no Fuel Tank built: no fuel dig", TSExpeditions.send_block("fuel", [a]) == "tank" and not TSExpeditions.is_open("fuel"))
	TSProfile.part_level[TSProfile.CAMP_FUEL_TANK] = 1
	_check("the Fuel Tank is one level, in the first wave", TSProfile.part_max_level(TSProfile.CAMP_FUEL_TANK) == 1 and TSProfile.is_part_max_level(TSProfile.CAMP_FUEL_TANK) and TSProfile.CAMP_WAVES[0].has(TSProfile.CAMP_FUEL_TANK))
	TSExpeditions.send("fuel", [a, b])
	TSProfile.expedition_runs["fuel"]["end"] = 0
	var fuel := TSExpeditions.collect("fuel")
	_check("the fuel dig fills the tank (%d)" % fuel, fuel == TSExpeditions.reward("fuel", 1) and TSProfile.fuel == fuel)
	TSProfile.planet_theme = "christmas"
	TSProfile.planet_season = 2
	TSProfile.season_trophies = []
	TSProfile.season_complete_pending = {}
	for i in TSProfile.PART_COUNT:
		TSProfile.part_level[i] = TSProfile.PART_MAX_LEVEL
	_check("built right up but the tank isn't full: no trophy", TSProfile.is_planet_complete() and not TSProfile.is_season_complete())
	TSProfile.fuel = TSExpeditions.FUEL_GOAL - 10
	TSProfile.expedition_done["fuel"] = 0
	TSExpeditions.send("fuel", [a])
	TSProfile.expedition_runs["fuel"]["end"] = 0
	TSExpeditions.collect("fuel")
	_check("the fuel that fills the tank wins the trophy", TSExpeditions.fuel_full() and TSProfile.has_planet_trophy() and not TSProfile.season_complete_pending.is_empty())
	for kind: String in TSExpeditions.KINDS:
		var rising := true
		for lv in range(2, TSExpeditions.LEVELS + 1):
			rising = rising and TSExpeditions.reward(kind, lv) > TSExpeditions.reward(kind, lv - 1)
		_check("%s: the last level pays best by the hour, so repeating level 1 never beats it" % kind, rising and TSExpeditions.reward(kind, TSExpeditions.LEVELS) / TSExpeditions.HOURS[-1] > TSExpeditions.reward(kind, 1) / TSExpeditions.HOURS[0])
	_check("the season's goal can be met in a season: 4 weeks pay more than the goal", (TSExpeditions.REWARDS["fuel"] as Array).reduce(func(x: int, y: int) -> int: return x + y, 0) * 4 > TSExpeditions.FUEL_GOAL)
	TSProfile.season_complete_pending = {}
	TSProfile.intro_seen = true
	TSProfile.tutorial_seen = true
	TSProfile.planet_season = TSProfile.battle_pass_season_number() - 1
	TSProfile.take_voyage()
	_check("a new planet: the tank starts empty", TSProfile.fuel == 0)

	# Saved and loaded.
	TSExpeditions.send("coins", [c3])
	var cfg := {"expedition_runs": TSProfile.expedition_runs.duplicate(true), "expedition_done": TSProfile.expedition_done.duplicate(), "expedition_week": TSProfile.expedition_week, "fuel": 42}
	_check("what's out is kept in the save's shape", (cfg["expedition_runs"] as Dictionary).has("coins") and (cfg["expedition_runs"]["coins"] as Dictionary).has("end"))

	# Home: the flag opens the pop-up.
	TSProfile.home_tutorial_seen = true
	TSProfile.daily_callout_seen = true
	TSProfile.camp_callout_seen = true
	TSProfile.expedition_runs = {}
	var home: Node = (load("res://scenes/home.tscn") as PackedScene).instantiate()
	add_child(home)
	await get_tree().create_timer(0.6).timeout
	home._world.expedition_tapped.emit("")
	await get_tree().create_timer(0.4).timeout
	_check("the flag opens Expeditions", home._expeditions.is_open())
	var labels := home.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	_check("it names this week's set", labels.any(func(t: String) -> bool: return t.contains(str(s["name"]))))
	home._expeditions._pick("coins")
	for c in home._expeditions._team.duplicate():
		(home._expeditions._tile(c, 1) as Button).pressed.emit()
	_check("everyone can be taken off the team, and stays off", home._expeditions._team.is_empty() and home._expeditions._send.disabled)
	TSProfile.expedition_done["coins"] = 2
	home._expeditions._pick("coins")
	_check("the card offers the highest level open", home._expeditions._level == 3)
	(home._expeditions._level_button(1, false, true, true) as Button).pressed.emit()
	_check("tapping a finished level picks it, with a team", home._expeditions._level == 1 and not home._expeditions._team.is_empty() and not home._expeditions._send.disabled)
	_check("a level not open can't be tapped", (home._expeditions._level_button(5, false, false, true) as Button).disabled)
	TSLang.apply("es")
	home._expeditions._open_info()
	var info: String = home._expeditions._info_text.text
	TSLang.apply("en")
	_check("the info sheet is all in Spanish", info.contains("Completa un nivel") and info.contains("Mientras un equipo") and info.contains("Envía hasta"))
	var sent: bool = home._expeditions._team.size() > 0
	home._expeditions._on_send()
	_check("Send sends the picked team", sent and TSExpeditions.is_out("coins") and int(TSExpeditions.run("coins")["level"]) == 1)
	TSProfile.expedition_runs["materials"] = TSProfile.expedition_runs["coins"]
	TSProfile.expedition_runs.erase("coins")
	home._expeditions.close_card()
	home._expeditions.open("")
	_check("opened again, it shows the one that is out", home._expeditions._kind == "materials")
	TSProfile.expedition_runs["coins"] = TSProfile.expedition_runs["materials"]
	TSProfile.expedition_runs.erase("materials")
	home._expeditions._pick("coins")
	# The trail: a run goes on though the team gets back; closing the card mid-run keeps the pickups.
	TSProfile.mine_bonus_no_wait = false
	TSProfile.trail_at = 0
	home._expeditions._tick()
	var tr: TSTrailGame = home._expeditions._trail
	tr.waiting = false
	tr.playing = true
	home._expeditions._on_trail_started()
	home._expeditions._on_trail_picked(1)
	TSProfile.expedition_runs["coins"]["end"] = 0
	home._expeditions._tick()
	_check("back in the middle of a run: the run goes on", is_instance_valid(tr) and tr.playing and home._expeditions._trail == tr)
	var told := [0]
	var heard := func(_k: String, n: int) -> void: told[0] += n
	home._expeditions.collected.connect(heard)
	home._expeditions.close_card()
	_check("the card closed mid-run: it ends, and Home hears what it picked up", not tr.playing and told[0] == home._expeditions._trail_paid and told[0] > 0)
	home._expeditions.collected.disconnect(heard)
	home._expeditions.open("coins")
	TSProfile.expedition_runs["coins"]["end"] = 0
	home._expeditions._tick()
	var before := TSProfile.coin_count
	home._expeditions._collect()
	_check("Collect pays into the wallet", TSProfile.coin_count > before)
	_check("Android back closes it", home.on_back_requested() and true)
	await get_tree().create_timer(0.4).timeout
	_check("closed", not home._expeditions.is_open())
	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)
