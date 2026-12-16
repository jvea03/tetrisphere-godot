# A phone's clock set wrong, as in a real game (TSClock.strict): offline it
# can't go back past a confirmed time, and set ahead it can't end the season,
# a bought pass, a Snowball Fight or a streak. Once the network confirms the
# time, boards and fights pick up where they were, and timers are mended.
# Run with:
#   Godot.exe --path . res://tests/clock_test.tscn
extends Node

var _failures := 0


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _unix(at: String) -> float:
	return float(Time.get_unix_time_from_datetime_string(at))


## The network says it is `at`.
func _network(at: String) -> void:
	TSClock.apply_network_time(_unix(at))


## The game comes back, offline, with the phone's clock at `at`.
func _phone(at: String) -> void:
	TSClock.resumed()
	TSClock.offset = _unix(at) - Time.get_unix_time_from_system()


func _ready() -> void:
	TSProfile.use_test_profile(20)
	TSClock.strict = true
	TSSnowball.count_players = func(_b: String, done: Callable) -> void: done.call(-1)
	TSSnowball.sum_players = func(_b: String, done: Callable) -> void: done.call(-1)
	_test_floor()
	_test_season()
	_test_streak()
	_test_boards()
	_test_snowball()
	_test_timers()
	TSClock.strict = false
	print("ALL PASSED" if _failures == 0 else "%d failure(s)" % _failures)
	get_tree().quit(_failures)


func _test_floor() -> void:
	_network("2026-12-16T12:00:00")
	_phone("2026-12-10T12:00:00")
	_check("a clock set back, offline, stays at the confirmed time", absf(TSClock.now() - _unix("2026-12-16T12:00:00")) < 5.0 and not TSClock.sure())
	_phone("2026-12-17T12:00:00")
	_check("one that moved on is followed", TSClock.date_string() == "2026-12-17")
	TSClock.restore_floor(_unix("2026-12-20T12:00:00"))
	_phone("2026-12-16T12:00:00")
	_check("the save's confirmed time holds it after a relaunch", TSClock.now() >= _unix("2026-12-20T12:00:00"))
	_network("2026-12-16T12:00:00")
	_check("the network has the last word", absf(TSClock.now() - _unix("2026-12-16T12:00:00")) < 5.0 and TSClock.sure())
	var now := Time.get_unix_time_from_system()
	var h := PackedStringArray(["Date: Mon, 05 Oct 2026 10:00:00 GMT"])
	_check("a reply from before the phone slept isn't believed", not TSClock.read_headers(h, now - 3600.0) and absf(TSClock.now() - _unix("2026-12-16T12:00:00")) < 5.0)


func _test_season() -> void:
	_network("2026-12-16T12:00:00")
	TSProfile.battle_pass_tier()
	TSProfile.purchase_battle_pass()
	TSProfile.battle_pass_xp = 120
	TSProfile.planet_season = 2
	TSProfile.planet_theme = "christmas"
	_phone("2027-01-05T12:00:00")
	TSProfile.battle_pass_tier()
	_check("a clock set into January, offline, keeps the season, the bought pass and the camp",
		TSProfile.battle_pass_season_number() == 2 and TSProfile.battle_pass_purchased and TSProfile.battle_pass_xp == 120 and not TSProfile.voyage_due())
	TSProfile.battle_pass_key = "S3"   # an older version let it through
	_network("2026-12-16T12:00:00")
	TSProfile.battle_pass_tier()
	_check("a pass already sent ahead comes back whole", TSProfile.battle_pass_key == "S2" and TSProfile.battle_pass_purchased and TSProfile.battle_pass_xp == 120)
	_network("2026-12-30T12:00:00")
	TSProfile.battle_pass_tier()
	_check("the real new season starts on the network's word", TSProfile.battle_pass_season_number() == 3 and not TSProfile.battle_pass_purchased and TSProfile.voyage_due())


func _test_streak() -> void:
	_network("2026-12-16T12:00:00")
	TSProfile.login_streak_count = 12
	TSProfile.login_streak_last_date = "2026-12-15"
	TSProfile.record_login()
	TSProfile.claim_login_reward()
	_phone("2026-12-25T12:00:00")
	TSProfile.record_login()
	_check("a clock set ahead doesn't break the streak", TSProfile.login_streak_count == 13)
	TSProfile.claim_login_reward()
	_network("2026-12-16T13:00:00")
	TSProfile.record_login()
	_check("nor does putting it right, and the day doesn't pay again", TSProfile.login_streak_count == 13 and not TSProfile.can_claim_login_reward())
	_network("2026-12-17T12:00:00")
	TSProfile.record_login()
	_check("the next day counts on", TSProfile.login_streak_count == 14 and TSProfile.can_claim_login_reward())
	_network("2026-12-20T12:00:00")
	TSProfile.record_login()
	_check("days really missed still end it", TSProfile.login_streak_count == 1)


func _test_boards() -> void:
	_network("2026-12-16T12:00:00")
	TSProfile.settle_boards()
	TSProfile.pending_board_results = []
	TSProfile.daily_star_total = 10
	TSProfile.period_star_total["weekly"] = 40
	TSProfile.period_star_total["season"] = 90
	_phone("2026-12-24T12:00:00")
	TSProfile.settle_boards()
	TSProfile.daily_star_total += 5
	TSProfile.period_star_total["weekly"] += 5
	_check("ahead: the day and week closed, not the season", TSProfile.pending_board_results.size() == 2 and int(TSProfile.period_star_total["season"]) == 90)
	_network("2026-12-16T13:00:00")
	TSProfile.settle_boards()
	_check("put right: both open again with every star, no prize waiting", TSProfile.daily_star_total == 15
		and int(TSProfile.period_star_total["weekly"]) == 45 and TSProfile.pending_board_results.is_empty())


func _fight(week_of: String, thrown: int) -> void:
	_network(week_of)
	TSSnowball.week = -1
	TSSnowball.held = 0
	TSSnowball.held_week = -1
	TSSnowball.result = {}
	TSSnowball.roll()
	TSSnowball.team = "red"
	TSSnowball.thrown = thrown
	TSSnowball.claimed = [0]


func _test_snowball() -> void:
	_fight("2026-12-16T12:00:00", 300)
	var week := TSSnowball.week
	for at: String in ["2026-12-19T12:00:00", "2026-12-23T12:00:00"]:
		_phone(at)
		TSSnowball.roll()
		_check("a clock set to %s doesn't end the fight" % at.left(10), TSSnowball.week == week and TSSnowball.thrown == 300 and TSSnowball.result.is_empty())
	TSSnowball.note_pieces(20)
	_check("next week's throws are held", TSSnowball.thrown == 300 and TSSnowball.held == 20)
	var kept := TSSnowball.to_save()
	TSSnowball.held = 0
	TSSnowball.from_save(kept)
	_network("2026-12-23T13:00:00")
	TSSnowball.roll()
	_check("and join next week's fight once it is really on, the last one settled", TSSnowball.week == week + 1 and TSSnowball.thrown == 20
		and int(TSSnowball.result.get("thrown", 0)) == 300)
	# Joined with the clock a week ahead, then put right.
	_fight("2026-12-23T12:00:00", 80)
	_network("2026-12-16T12:00:00")
	TSSnowball.note_pieces(5)
	_check("a fight joined ahead becomes this week's: same team, throws and prizes", TSSnowball.week == week and TSSnowball.team == "red"
		and TSSnowball.thrown == 85 and TSSnowball.claimed == [0] and TSSnowball.result.is_empty())
	# A flight west, from Monday morning back into Sunday.
	_fight("2026-12-14T12:00:00", 30)
	week = TSSnowball.week
	_network("2026-12-13T12:00:00")
	TSSnowball.roll()
	_check("back into Sunday, Monday's fight waits", TSSnowball.week == week and TSSnowball.thrown == 30 and TSSnowball.result.is_empty())


func _test_timers() -> void:
	_phone("2026-12-25T12:00:00")
	TSChests.slots[0] = {"rarity": TSChests.COMMON, "unlock_end": 0}
	TSChests.start_unlock(0)
	TSProfile.part_builds[1] = {"end": TSProfile._now_unix() + TSProfile.part_build_seconds(1), "critter": 0}
	TSProfile.expedition_runs["coins"] = {"level": 1, "critters": [0], "start": TSProfile._now_unix(), "end": TSProfile._now_unix() + 3600, "week": TSExpeditions.week_index()}
	TSSnowball.blast_at = TSClock.now()
	_network("2026-12-16T12:00:00")
	_check("a chest, a build, an expedition and the Giant Snowball started ahead have no more than their own time left",
		TSChests.seconds_left(0) <= TSChests.unlock_seconds(TSChests.COMMON) and TSChests.seconds_left(0) > 0
		and TSProfile.part_build_seconds_left(1) <= TSProfile.part_build_seconds(1)
		and TSExpeditions.seconds_left("coins") <= 3600 and TSExpeditions.seconds_left("coins") > 3500
		and TSSnowball.blast_wait() <= TSSnowball.BLAST_COOLDOWN)
