# The mine's bonus round (TSMineGame): logs chopped with a tap in the middle,
# rocks pressed in the middle and let go in the middle as the marker comes
# back, +1 material each, a random log or rock next, harder each time, and
# one miss ends it. What it gives comes out of the mine (its cap), not on
# top of it. There are three rounds every six hours.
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
	_check("three rounds can be played one after another, then none for six hours", started == 3 and TSProfile.mine_bonus_left() == 0 and TSProfile.mine_bonus_wait() > 6 * 3600 - 5)
	TSProfile.mine_bonus_at = now - 6 * 3600 + 60
	_check("a minute short of six hours: still none", not TSProfile.mine_bonus_open())
	TSProfile.mine_bonus_at = now - 6 * 3600 - 1
	_check("six hours after the first, all three are back", TSProfile.mine_bonus_open() and TSProfile.mine_bonus_left() == 3 and TSProfile.mine_bonus_wait() == 0)
	TSProfile.start_mine_bonus()
	var first := TSProfile.mine_bonus_at - 3600
	TSProfile.mine_bonus_at = first
	_check("the second round doesn't restart the six hours", TSProfile.start_mine_bonus() and TSProfile.mine_bonus_at == first and TSProfile.mine_bonus_left() == 1)
	TSProfile.mine_bonus_at = now + 9999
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
	_game.kind = "log"
	var log_speed := _game.speed()
	_game.kind = "rock"
	_check("the marker runs a little faster for a rock than a log", is_equal_approx(_game.speed(), log_speed * TSMineGame.ROCK_SPEED))
	var slow := _game.speed()
	var wide := _game.zone()
	_game.total = 100
	_check("the green starts wide and shrinks to its smallest (%.2f -> %.2f)" % [wide, _game.zone()], is_equal_approx(wide, TSMineGame.ZONE) and is_equal_approx(_game.zone(), TSMineGame.MIN_ZONE))
	_game.total = TSMineGame.TIMING_AT
	_check("faster and narrower with every one broken (%.2f -> %.2f)" % [slow, _game.speed()], _game.speed() > slow and _game.zone() < wide)
	# Eased: the marker covers more ground through the middle than at the ends.
	_game._phase = 0.02
	_game._dir = 1.0
	var a := _game.pos
	_game._move(0.01)
	_game._move(0.01)
	var near_end := absf(_game.pos - _game.pos)
	var p0 := 0.5 - 0.5 * cos(_game._phase)
	_game._move(0.01)
	near_end = absf((0.5 - 0.5 * cos(_game._phase)) - p0)
	_game._phase = PI * 0.5
	var m0 := 0.5 - 0.5 * cos(_game._phase)
	_game._move(0.01)
	var mid := absf((0.5 - 0.5 * cos(_game._phase)) - m0)
	_check("then the timing changes: fast through the middle, slow at the ends", mid > near_end * 3.0 and a >= 0.0)
	_game.total = TSMineGame.RANDOM_AT
	var speeds := {}
	for i in 20:
		_game._turn()
		speeds[snappedf(_game._sweep_speed, 0.01)] = true
	_check("then each sweep has a speed of its own (%d different)" % speeds.size(), speeds.size() > 3)


func _test_next() -> void:
	var kinds := {}
	for i in 30:
		_fresh("log")
		_game._press()
		_game._process(TSMineGame.BREAK_SECONDS + 0.05)
		kinds[_game.kind] = true
	_check("after each one, the next is a log or a rock at random", kinds.has("log") and kinds.has("rock") and _game.pos <= 0.1)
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
		inside = inside and at.x > 320.0 and at.x < TSMineGame.W - 8.0 and at.y > 80.0 and at.y < 245.0
	_check("however big, it stays clear of the count and the edges", inside)
	_game.clear_pile()
	_check("a new haul starts with no pile", _game.pile.is_empty())
