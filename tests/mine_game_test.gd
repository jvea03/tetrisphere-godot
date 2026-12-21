# The mine's bonus round (TSMineGame): logs chopped with a tap in the middle,
# rocks pressed in the middle and let go in the middle as the marker comes
# back, +1 material each, a random log or rock next, harder each time, and
# one miss ends it. What it gives comes out of the mine (its cap), not on
# top of it. There are three rounds every four hours.
# Run with:
#   Godot.exe --path . res://tests/mine_game_test.tscn
extends Node

var _failures := 0
var _game: TSMineGame
var _broke := 0
var _over := -1


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _ready() -> void:
	TSProfile.use_test_profile(20)
	TSProfile.expeditions_season = TSProfile.battle_pass_season_number() + 1
	_check("before their season, the mine has no bonus rounds", TSProfile.mine_bonus_left() == 0 and not TSProfile.start_mine_bonus() and TSExpeditions.trail_left() == 0)
	TSProfile.expeditions_season = 1   # open, for the rest
	_test_offer()
	_game = TSMineGame.new()
	add_child(_game)
	_game.broke.connect(func(_t: int) -> void:
		_broke += 1
		TSProfile.take_mine_piece())
	_game.finished.connect(func(t: int) -> void: _over = t)
	_test_log()
	_test_rock()
	_test_harder()
	_test_next()
	_test_pile()
	print("ALL PASSED" if _failures == 0 else "%d failure(s)" % _failures)
	get_tree().quit(_failures)


func _test_offer() -> void:
	TSProfile.mine_bonus_no_wait = true
	var free := 0
	while free < 10 and TSProfile.start_mine_bonus():
		free += 1
	_check("playtesting (debug builds), the rounds never run out", free == 10)
	TSProfile.mine_bonus_no_wait = false   # the real limit from here
	var now := TSProfile._now_unix()
	TSProfile.mine_bonus_at = 0
	TSProfile.mine_bonus_played = 0
	TSProfile.mine_since = now - 2 * 3600
	TSProfile.collect_mine()
	var cap := TSProfile.mine_cap()
	_check("after emptying the mine, the round has the whole cap to give (%d)" % cap, TSProfile.mine_room() == cap)
	var started := 0
	while started < 10 and TSProfile.start_mine_bonus():
		started += 1
	_check("three rounds can be played one after another, then none till the recharge", started == 3 and TSProfile.mine_bonus_left() == 0 and TSProfile.mine_bonus_wait() > 0 and TSProfile.mine_bonus_wait() <= 4 * 3600)
	var offset := TSClock.offset
	var midnight := TSClock.now() - TSClock.local_unix() % 86400 + 86400   # the next daily reset
	var set_now := func(hours: float) -> void: TSClock.offset += midnight + hours * 3600.0 - TSClock.now()
	set_now.call(-0.01)
	TSProfile.mine_bonus_at = TSProfile._now_unix()
	TSProfile.mine_bonus_played = 3
	_check("just before the daily reset: none, and under a minute to go (%d s)" % TSProfile.mine_bonus_wait(), TSProfile.mine_bonus_left() == 0 and TSProfile.mine_bonus_wait() <= 60)
	var back := true
	for h in range(0, 24, 4):   # midnight, 4, 8, noon, 4, 8
		set_now.call(h + 0.01)
		back = back and TSProfile.mine_bonus_left() == 3 and TSProfile.mine_bonus_wait() == 0
		TSProfile.mine_bonus_at = TSProfile._now_unix()
		TSProfile.mine_bonus_played = 3
		set_now.call(h + 3.99)
		back = back and TSProfile.mine_bonus_left() == 0 and TSProfile.mine_bonus_wait() <= 60
	_check("all three are back at the reset and every 4 hours from it, and not before", back)
	TSClock.offset = offset
	TSProfile.mine_bonus_at = 0
	TSProfile.start_mine_bonus()
	_check("a round used leaves two", TSProfile.mine_bonus_left() == 2)
	now = TSProfile._now_unix()
	TSProfile.mine_bonus_at = now + 99999
	_check("a clock that went back doesn't lock it out", TSProfile.mine_bonus_left() == 3)
	# Pieces taken count against the cap: the mine then has that much less.
	var before := TSProfile.materials
	for i in 10:
		TSProfile.take_mine_piece()
	_check("each piece is +1 material and comes off the mine's room", TSProfile.materials == before + 10 and TSProfile.mine_room() == cap - 10)
	TSProfile.mine_since = now - 3600
	var made := TSProfile.mine_per_hour()
	_check("an hour later the mine holds an hour's haul less the 10 taken (%d)" % TSProfile.mine_stored(), TSProfile.mine_stored() == made - 10)
	TSProfile.mine_since = now - 7 * 3600
	_check("full, it holds its cap less the 10, never more", TSProfile.mine_stored() == cap - 10 and TSProfile.mine_room() == 0 and not TSProfile.take_mine_piece())
	_check("and with no room no round starts", not TSProfile.mine_bonus_open())
	TSProfile.collect_mine()
	_check("emptied, it starts over with the whole cap", TSProfile.mine_ahead == 0 and TSProfile.mine_room() == cap)
	# Everything it can hold dug out early: six hours on it is square, not stuck.
	while TSProfile.take_mine_piece():
		pass
	TSProfile.mine_since = now - 7 * 3600
	_check("all dug out, the full mine has nothing to give", TSProfile.mine_stored() == 0 and TSProfile.mine_room() == 0)
	TSProfile.collect_mine()
	_check("and tapped, it starts again rather than stay stuck", TSProfile.mine_room() == cap and TSProfile.mine_ahead == 0)


func _fresh(kind: String) -> void:
	_game.start()
	_game.kind = kind
	_game.pos = 0.5
	_over = -1


func _test_log() -> void:
	var before := TSProfile.materials
	_fresh("log")
	_game._press()
	_check("a log tapped in the middle is chopped: +1 material", _game.total == 1 and TSProfile.materials == before + 1 and _game.playing)
	_fresh("log")
	_game.pos = 0.1
	_game._press()
	_check("a log tapped off the middle is a miss and the round ends", not _game.playing and _over == 0)


## Runs the marker on in small steps until `until` says stop (or it gives up).
func _run(until: Callable) -> void:
	for i in 2000:
		_game._move(0.005)
		if until.call() or not _game.playing:
			return


func _test_rock() -> void:
	_fresh("rock")
	_game._press()
	_check("a rock pressed in the middle cracks and is held", _game._held and _game.total == 0)
	_game._release()
	_check("let go before the marker comes back: a miss", not _game.playing)

	_fresh("rock")
	_game._press()
	_run(func() -> bool: return _game._turned and _game.in_zone())
	_game._release()
	_check("held to the end and let go in the middle on the way back: broken (+1)", _game.total == 1 and _game.playing)

	_fresh("rock")
	_game._press()
	_run(func() -> bool: return _game._turned and _game.in_zone())
	_run(func() -> bool: return not _game.in_zone())
	_check("held right through the middle on the way back: a miss", not _game.playing and _game.total == 0)

	_fresh("rock")
	_game.pos = 0.05
	_game._press()
	_check("a rock pressed off the middle is a miss", not _game.playing)


func _test_harder() -> void:
	_game.start()
	var wide := _game.zone()
	_game.total = 5
	_check("the green shrinks with each one broken (%.2f -> %.2f)" % [wide, _game.zone()], _game.zone() < wide)
	_game.total = 100
	_check("from wide to its smallest (%.2f)" % _game.zone(), is_equal_approx(wide, TSMineGame.ZONE) and is_equal_approx(_game.zone(), TSMineGame.MIN_ZONE))
	var steps := {}
	for n in [0, 5, 10, 100]:
		for k in ["log", "rock"]:
			_game.total = n
			_game.kind = k
			for from in [0.1, 0.5, 0.8]:
				_game.pos = from
				_game._dir = 1.0
				_game._move(0.01)
				steps[snappedf(_game.pos - from, 0.0001)] = true
	_check("the marker keeps one speed throughout, logs and rocks alike (%s)" % str(steps.keys()), steps.size() == 1)
	_game.stop()


func _test_next() -> void:
	var kinds := {}
	for i in 30:
		_fresh("log")
		_game.total = TSMineGame.MOSTLY_LOGS
		_game._press()
		_game._process(TSMineGame.BREAK_SECONDS + 0.05)
		kinds[_game.kind] = true
	_check("once going, the next is a log or a rock at random", kinds.has("log") and kinds.has("rock") and _game.pos <= 0.1)
	_game.total = 0
	_check("a round starts with logs only", _game.rock_chance() == 0.0)
	_game.total = TSMineGame.ONLY_LOGS
	var some := _game.rock_chance()
	_game.total = TSMineGame.MOSTLY_LOGS
	_check("then mostly logs, then as many rocks", some > 0.0 and some < 0.5 and _game.rock_chance() == 0.5)
	_game.stop()


## What's broken goes onto a pile that grows over the haul's rounds.
func _test_pile() -> void:
	_game.clear_pile()
	_fresh("log")
	_game._press()
	_check("a broken log flies to the pile", _game.pile.size() == 1 and _game._pile_flying())
	_game._process(TSMineGame.FLY_SECONDS + 0.01)
	_check("and lands on it", not _game._pile_flying())
	_fresh("log")
	_check("the next round keeps the pile", _game.pile.size() == 1)
	_game._press()
	_game.take_back()
	_check("one the mine had nothing for comes off again", _game.pile.size() == 1 and _game.total == 0)
	var slots: Array = _game._slots
	var spots := {}
	for s: Vector2 in slots:
		spots[s] = true
	_check("every place in the pile is its own (%d)" % slots.size(), spots.size() == slots.size() and slots[0].y == 0.0)
	var inside := true
	for i in 200:
		var at := _game._pile_at(i)
		inside = inside and at.x > 304.0 and at.x < TSMineGame.W - 8.0 and at.y - 16.0 > TSMineGame.SIGN.end.y and at.y + 16.0 < TSMineGame.SCENE.end.y
	_check("however big, it stays clear of the rock, the sign and the edges", inside)
	_game.clear_pile()
	_check("a new haul starts with no pile", _game.pile.is_empty())
