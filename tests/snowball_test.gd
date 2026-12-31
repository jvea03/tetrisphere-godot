# The Snowball Fight's Giant Snowball: 5-15 snowballs by how fast it's
# mashed, added to the player's throws, then a six-hour wait (kept in the
# save); and on the event screen, mashing it launches it, the other squad
# is knocked out of its fort when it lands, and is back a few seconds later.
# Top Throwers keeps a board per team per week, with the player on their
# own team's; fights run Monday to Friday, and weekend stars count double.
# Run with:
#   Godot.exe --path . res://tests/snowball_test.tscn
extends Node

var _failures := 0


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


const WEDNESDAY := "2026-12-09T20:00:00"


func _process(_delta: float) -> void:
	_hold(WEDNESDAY)


func _hold(at: String) -> void:
	TSClock.offset = Time.get_unix_time_from_datetime_string(at) - Time.get_unix_time_from_system()


## Puts the clock at noon, local time, on `date`.
func _noon(date: String) -> void:
	_hold(date + "T12:00:00")
	TSClock.offset -= int(Time.get_time_zone_from_system().get("bias", 0)) * 60


## Fights run Monday to Friday while the season lasts to that Friday, settle
## at the weekend, and weekend stars count double.
func _test_looks() -> void:
	var clock := TSClock.offset
	TSSnowball.week = -1
	TSSnowball.result = {}
	_noon("2026-12-09")
	_check("Christmas has the Snowball Fight", TSSnowball.look() == "snow" and TSSnowball.words("title") == "Snowball Fight" and TSSnowball.team_name("red") == "Team Gingerbread")
	_noon("2027-01-26")
	_check("no next one after New Year's", not TSSnowball.another_next_week())
	_noon("2027-01-06")
	_check("New Year has the Confetti Clash", TSSnowball.look() == "party" and TSSnowball.words("title") == "Confetti Clash" and TSSnowball.team_name("green") == "Team Party")
	for l: String in TSSnowball.LOOKS:
		_check("%s has every word, and its own critters" % l, TSSnowball.LOOKS[l].keys() == TSSnowball.LOOKS["snow"].keys()
			and TSProfile.critter_key(TSSnowball.team_critter("red", l)) == TSSnowball.LOOKS[l]["critters"]["red"] and TSProfile.critter_key(TSSnowball.team_critter("green", l)) == TSSnowball.LOOKS[l]["critters"]["green"])
	# A Confetti Clash settles as one, and a Christmas fight still open settles as a Snowball Fight.
	TSSnowball.roll()
	TSSnowball.thrown = 200
	_noon("2027-01-09")
	TSSnowball.roll()
	_check("a New Year fight's result says so", str(TSSnowball.result.get("look", "")) == "party")
	TSSnowball.result = {}
	_noon("2026-12-23")
	TSSnowball.roll()
	TSSnowball.thrown = 200
	_noon("2027-01-06")
	TSSnowball.roll()
	_check("Christmas's last fight, settled in January, is still the Snowball Fight", str(TSSnowball.result.get("look", "")) == "snow")
	_check("and the new week's is joined", TSSnowball.week == TSSnowball._week_now() and TSSnowball.thrown == 0)
	TSSnowball.week = -1
	TSSnowball.result = {}
	TSClock.offset = clock


func _test_week() -> void:
	for day: Array in [["2026-12-09", true, "Wednesday"], ["2026-12-11", true, "Friday"], ["2026-12-12", false, "Saturday"],
			["2026-12-13", false, "Sunday"], ["2026-12-14", true, "Monday"], ["2026-12-25", true, "Christmas Friday"],
			["2026-12-28", false, "Monday of the week the season ends"],
			["2026-12-02", true, "Christmas's first Wednesday"], ["2026-12-29", false, "New Year's first Tuesday"], ["2026-12-30", false, "New Year's first Wednesday"],
			["2027-01-01", false, "New Year's first Friday"], ["2027-01-04", true, "New Year Monday"], ["2027-01-09", false, "New Year Saturday"], ["2027-01-22", true, "the last New Year Friday"],
			["2027-01-25", false, "Monday of the week New Year's season ends"], ["2027-02-03", false, "a season without one"]]:
		_noon(day[0])
		_check("%s %s: fight %s" % [day[2], day[0], "on" if day[1] else "off"], TSSnowball.is_live() == day[1])
	_noon("2026-12-12")
	_check("another fight follows 12 Dec", TSSnowball.another_next_week())
	_noon("2026-12-26")
	_check("none follows 26 Dec", not TSSnowball.another_next_week())
	_noon("2026-12-07")
	_check("it starts at Monday's midnight", TSSnowball.elapsed() == 12 * 3600 and TSSnowball.seconds_left() == 5 * 86400 - 12 * 3600)
	TSSnowball.roll()
	TSSnowball.thrown = 200
	_noon("2026-12-11")
	TSSnowball.roll()
	_check("the same fight on Friday", TSSnowball.thrown == 200 and TSSnowball.result.is_empty())
	_noon("2026-12-12")
	TSSnowball.roll()
	_check("settled on Saturday, with the team prize", TSSnowball.week == -1 and int(TSSnowball.result.get("coins", 0)) >= TSSnowball.LOSE_COINS)
	TSSnowball.result = {}
	TSSnowball.roll()
	_check("and not joined again at the weekend", TSSnowball.week == -1 and TSSnowball.result.is_empty())

	TSTunables.apply({"weekend_star_multiplier": 2})
	for day: Array in [["2026-12-11", 1], ["2026-12-12", 2], ["2026-12-13", 2], ["2026-12-14", 1]]:
		_noon(day[0])
		TSProfile.add_battle_pass_xp(0)   # rolls the season first
		var pass_before := TSProfile.battle_pass_xp
		var life_before := TSProfile.lifetime_of("stars")
		TSProfile.settle_boards()
		var daily := TSProfile.my_board_stars("daily")
		var got := TSProfile.add_stars(3, 2)
		_check("%s: 5 stars count %d on the pass and boards, 5 in the stats" % [day[0], 5 * day[1]],
			got == 5 * day[1] and TSProfile.battle_pass_xp - pass_before == 5 * day[1]
			and TSProfile.my_board_stars("daily") - daily == 5 * day[1] and TSProfile.lifetime_of("stars") - life_before == 5)
	# A quest's stars count as on the day it was finished, not the day collected.
	TSProfile.quest_weekly = {}
	_noon("2026-12-11")
	TSProfile.record_quest_event("win", 30)
	var week := TSProfile._period_key("weekly")
	_noon("2026-12-12")
	_check("a Friday quest collected on Saturday counts once", TSProfile.claim_quest(week, 2) == int(TSProfile.WEEKLY_QUESTS[2]["points"]))
	TSProfile.record_quest_event("booster", 10)
	var row: Dictionary = TSProfile.weekly_quest_groups()[0]["rows"][3]
	_noon("2026-12-14")
	var twice := int(TSProfile.WEEKLY_QUESTS[3]["points"]) * 2
	_check("a Saturday quest shows and pays double on Monday", int(row["stars"]) == twice and TSProfile.claim_quest(week, 3) == twice)

	_noon("2026-12-12")
	TSTunables.apply({"weekend_star_multiplier": 1})
	_check("the setting turns it off", TSProfile.star_multiplier() == 1)
	_hold(WEDNESDAY)


## Joining balances the teams: the smaller board wins, a tie or no answer
## keeps the coin flip, and a player who has thrown already stays put.
func _test_balance() -> void:
	var clock := TSClock.offset
	_noon("2026-12-14")
	var sizes := {}   # filled in place: the counter below holds this one dictionary
	TSSnowball.count_players = func(b: String, done: Callable) -> void:
		done.call(int(sizes.get(b.right(b.length() - b.rfind("_") - 1), -1)))
	for case: Array in [[{"red": 9, "green": 4}, "green", "joins the smaller team (Snowman)"], [{"red": 2, "green": 7}, "red", "joins the smaller team (Gingerbread)"]]:
		sizes.clear()
		sizes.merge(case[0])
		TSSnowball.week = -1
		TSSnowball.result = {}
		TSSnowball.roll()
		_check("a new player %s" % case[2], TSSnowball.team == case[1] and TSSnowball.thrown == 0)
	var kept := 0
	for i in 20:
		sizes.clear()
		if i % 2 == 0:
			sizes.merge({"red": 5, "green": 5})
		TSSnowball.week = -1
		TSSnowball.result = {}
		TSSnowball.roll()
		kept += 1 if TSSnowball.team == "red" else 0
	_check("a tie or no answer keeps the coin flip (%d of 20 red)" % kept, kept > 2 and kept < 18)
	sizes = {"red": 1, "green": 50}
	TSSnowball.team = "green"
	TSSnowball.thrown = 3
	TSSnowball._join_smaller(TSSnowball.week, sizes)
	_check("but never once they've thrown", TSSnowball.team == "green")
	TSSnowball._join_smaller(TSSnowball.week - 1, sizes)
	TSSnowball.thrown = 0
	TSSnowball._join_smaller(TSSnowball.week - 1, sizes)
	_check("nor from last week's count", TSSnowball.team == "green")
	TSSnowball.count_players = Callable()
	TSSnowball.week = -1
	TSSnowball.result = {}
	TSSnowball.thrown = 0
	TSClock.offset = clock


## The score is the real players': each team's board summed, the player's
## own throws counted as they are now; the last known score settles the
## fight when no answer comes.
func _test_totals() -> void:
	var clock := TSClock.offset
	_noon("2026-12-14")
	var sums := {}   # filled in place: the counter below holds this one dictionary
	TSSnowball.sum_players = func(b: String, done: Callable) -> void:
		done.call(int(sums.get(b.right(b.length() - b.rfind("_") - 1), -1)))
	TSSnowball.week = -1
	TSSnowball.result = {}
	TSSnowball.roll()
	TSSnowball.team = "red"
	sums.merge({"red": 900, "green": 1200})
	TSSnowball.refresh_totals(true)
	_check("each team's score is its board's sum (%d v %d)" % [TSSnowball.team_total("red"), TSSnowball.team_total("green")], TSSnowball.team_total("red") == 900 and TSSnowball.team_total("green") == 1200 and not TSSnowball.winning())
	TSSnowball.row = 300
	TSSnowball.thrown = 450
	_check("the player's throws count as they are now, not as their row last said", TSSnowball.team_total("red") == 1050)
	sums.clear()
	TSSnowball.refresh_totals(true)
	_check("no answer keeps the last score", TSSnowball.team_total("green") == 1200)
	var saved := TSSnowball.to_save()
	TSSnowball.totals = {}
	TSSnowball.from_save(saved)
	_check("and the save keeps it", TSSnowball.team_total("green") == 1200 and TSSnowball.row == 300)
	sums.merge({"red": 2000, "green": 1500})
	_noon("2026-12-19")
	TSSnowball.roll()
	_check("the fight settles on the final scores (%s)" % TSSnowball.result, bool(TSSnowball.result.get("won", false)) and int(TSSnowball.result.get("mine", 0)) == 2150 and int(TSSnowball.result.get("theirs", 0)) == 1500)
	TSSnowball.sum_players = Callable()
	TSSnowball.count_players = Callable()
	TSSnowball.week = -1
	TSSnowball.result = {}
	TSSnowball.thrown = 0
	TSSnowball.row = 0
	TSSnowball.totals = {}
	TSClock.offset = clock


func _ready() -> void:
	TSProfile.use_test_profile(20)
	set_process(false)
	_hold(WEDNESDAY)
	_test_week()
	_test_looks()
	_test_balance()
	_test_totals()
	set_process(true)
	TSProfile.planet_season = TSProfile.battle_pass_season_number()
	TSSnowball.blast_at = 0.0
	TSSnowball.roll()
	_check("the fight is on on a Christmas Wednesday", TSSnowball.is_live())
	TSSnowball.team = "red"
	TSSnowball.thrown = 0
	_check("a Giant Snowball is ready to start with", TSSnowball.blast_ready())
	_check("no taps throw 5 (%d), one 6 (%d)" % [TSSnowball.blast_amount(0), TSSnowball.blast_amount(1)], TSSnowball.blast_amount(0) == 5 and TSSnowball.blast_amount(1) == 6)
	_check("9 taps throw 10 (%d), 18 the most (%d)" % [TSSnowball.blast_amount(9), TSSnowball.blast_amount(18)], TSSnowball.blast_amount(9) == 10 and TSSnowball.blast_amount(18) == TSSnowball.BLAST_MAX)
	_check("30 taps or more throw 15", TSSnowball.blast_amount(30) == 15 and TSSnowball.blast_amount(80) == 15)
	var mine_before := TSSnowball.team_total("red")
	var n := TSSnowball.blast(30)
	_check("it throws 15 for the team", n == 15 and TSSnowball.thrown == 15 and TSSnowball.team_total("red") == mine_before + 15)
	_check("then it isn't ready again", not TSSnowball.blast_ready() and TSSnowball.blast(30) == 0 and TSSnowball.thrown == 15)
	_check("for six hours (%d s)" % TSSnowball.blast_wait(), absi(TSSnowball.blast_wait() - 6 * 3600) <= 2)
	var saved := TSSnowball.to_save()
	TSSnowball.blast_at = 0.0
	TSSnowball.from_save(saved)
	_check("the wait is kept in the save", not TSSnowball.blast_ready())
	_hold("2026-12-10T02:01:00")
	_check("ready again after six hours", TSSnowball.blast_ready())
	_check("Home's tile shows a dot while it's ready", TSSnowball.has_alert())
	_hold(WEDNESDAY)
	TSSnowball.blast_at = 0.0

	# Top Throwers: a board per team per week, the player on their own.
	_check("each team has its own board this week (%s)" % TSSnowball.board("red"), TSSnowball.board("red") == "snowball_M%d_red" % TSSnowball.week and TSSnowball.board("green") != TSSnowball.board("red"))
	var mine_rows := TSSnowball.standings("red")
	_check("the player is on their team's Top Throwers with what they threw", mine_rows.size() == 1 and mine_rows[0]["is_player"] and int(mine_rows[0]["stars"]) == TSSnowball.thrown)
	_check("and not on the other team's", TSSnowball.standings("green").is_empty())
	# A finished fight: a top-3 thrower's place is queued with the other boards,
	# and pays TOP_COINS once placed.
	var saved_week := TSSnowball.week
	TSProfile.boards_joined.append(TSSnowball.board("red"))
	var board_red := TSSnowball.board("red")
	TSSnowball._settle()
	var queued := TSProfile.pending_board_results.filter(func(r: Dictionary) -> bool: return r["board"] == board_red)
	_check("the fight's board is queued to be placed", queued.size() == 1 and queued[0]["period"] == "snowball" and int(queued[0]["stars"]) == 15)
	var coins_before := TSProfile.pending_board_prizes.size()
	TSProfile._settle_board_result(queued[0], 1)
	_check("first place queues %s coins" % TSSnowball.TOP_COINS[0], TSProfile.pending_board_prizes.size() == coins_before + 1 and int(TSProfile.pending_board_prizes[-1]["coins"]) == TSProfile.boost_earned_coins(TSSnowball.TOP_COINS[0]))
	var q2 := {"period": "snowball", "board": board_red, "stars": 15, "team": "red"}
	TSProfile.pending_board_results.append(q2)
	TSProfile._settle_board_result(q2, 4)
	_check("fourth place pays nothing", TSProfile.pending_board_prizes.size() == coins_before + 1)
	TSSnowball.result = {}
	TSSnowball.week = saved_week
	TSSnowball.team = "red"
	TSSnowball.thrown = 15

	# On the screen: mash, it flies, the other squad is knocked out, back later.
	var screen: Node = (load("res://scenes/snowball.tscn") as PackedScene).instantiate()
	add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("the screen says how to earn snowballs", not screen.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text == "How to earn snowballs").is_empty())
	var btn: Button = screen._blast_btn
	_check("its button is ready (%s)" % screen._blast_label.text, not btn.disabled and screen._blast_label.text == "THROW IT!")
	var thrown_before := TSSnowball.thrown
	for i in 20:
		screen._mash()
	var field = screen._field
	_check("mashing charges the Giant Snowball (%.2f)" % field.charge, field.charge > 0.6)
	await get_tree().process_frame
	_check("the snowball in the button grows (%.2f) and it counts down MASH! (%s)" % [screen._blast_ball.grow, screen._blast_label.text], screen._blast_ball.grow > 0.6 and screen._blast_label.text.begins_with("MASH!"))
	await get_tree().create_timer(TSSnowball.BLAST_SECONDS + 0.2).timeout
	_check("after the mashing it's in the air", not field._giant.is_empty())
	_check("and threw what 20 taps throw (%d)" % (TSSnowball.thrown - thrown_before), TSSnowball.thrown - thrown_before == TSSnowball.blast_amount(20))
	await get_tree().create_timer(field.GIANT_FLIGHT).timeout
	var out := (field._squads[false] as Array).filter(func(m: Dictionary) -> bool: return m.has("out")).size()
	_check("it knocks all three snowmen out of their fort (%d)" % out, out == 3)
	_check("and says what it threw", screen._toast.visible and screen._toast_text.text.contains("+%d" % TSSnowball.blast_amount(20)))
	_check("the button waits six hours (%s)" % screen._blast_label.text, btn.disabled and screen._blast_label.text.begins_with("Ready in"))
	await get_tree().create_timer(field.KNOCKED + field.SPAWN + 0.3).timeout
	out = (field._squads[false] as Array).filter(func(m: Dictionary) -> bool: return m.has("out") or m.has("spawn")).size()
	_check("they're back a few seconds later", out == 0)

	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)
