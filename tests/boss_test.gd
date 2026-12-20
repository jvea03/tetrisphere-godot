# Boss levels and fights through the game: with a challenge and a fight both
# waiting, the challenge first and then the fight behind the player; a fight
# parked and resumed keeps its health; lost, its card names the real next
# level, offers the ad heart and no way past; Try Again replays it; won, the
# player goes on to their own next level. Level 11 loses to the boss card and
# retries; no background critters on a boss egg; the Daily Egg never picks
# the boss level. Run with:
#   Godot.exe --headless --path . res://tests/boss_test.tscn
extends "res://scripts/game.gd"
var _frames := 0
var _f := 0
func _ready() -> void:
	TSProfile.use_test_profile(2)
	TSProfile._mark_all_seen()
	TSProfile.boss_tutorial_seen = true
	TSProfile.boss_fight_intro_seen = true
	TSProfile.challenge_intro_seen = true
	TSProfile.last_level = 69
	TSProfile.challenge_done_through = 40
	TSProfile.boss_done_through = 38
	TSProfile.is_payer = false
	TSProfile.no_ads = false
	super()
func _check(l: String, c: bool) -> void:
	print(("PASS  " if c else "FAIL  ") + l)
	if not c: _f += 1
func _buttons(card: Dictionary) -> Array:
	return (card["box"] as Node).find_children("*", "Button", true, false).filter(func(b): return (b as Button).is_visible_in_tree())
func _texts(card: Dictionary) -> String:
	var t := ""
	for l in (card["box"] as Node).find_children("*", "Label", true, false):
		t += (l as Label).text + " | "
	for b in (card["box"] as Node).find_children("*", "Button", true, false):
		t += (b as Button).text + " | "
	return t
func _process(delta: float) -> void:
	super(delta)
	_frames += 1
	if _frames == 30:
		_run()
func _run() -> void:
	_check("both due: the challenge first", is_challenge and not is_boss_fight and current_level == 60)
	_tutorial.visible = false
	_debug_win()
	await get_tree().create_timer(7.0).timeout
	_on_next_pressed()
	await get_tree().create_timer(0.5).timeout
	_check("then the boss fight behind them (63), not level 69", is_boss_fight and current_level == 63)
	_check("its stage has only scared critters", _stage.boss and TSCritterStage.BOSS.has(_stage.event if _stage.playing else "panic"))
	# park mid-fight and come back
	board.boss_hp -= 3
	var hp := board.boss_hp
	_park()
	_check("parked", TSSession.has_saved_game and bool(TSSession.state.get("boss_fight", false)))
	_resume()
	await get_tree().create_timer(0.3).timeout
	_check("resumed: still the fight, its health kept", is_boss_fight and is_challenge and current_level == 63 and board.boss_hp == hp and _lbl_level.text == "BOSS FIGHT")
	TSSession.forget()
	lose_reason = "OUT OF HEARTS"
	_lose()
	await get_tree().create_timer(2.0).timeout
	var t := _texts(_lose_card)
	_check("lose card says the real next level (69)", t.contains("Level 69"))
	_check("lose card offers the ad heart", (_lose_card["box"] as Node).find_child("WatchAd", true, false) != null)
	_check("and no way past", not t.contains("On to Level"))
	var again: Button = null
	for b in _buttons(_lose_card):
		if b.text == "Try Again": again = b
	again.pressed.emit()
	await get_tree().create_timer(0.4).timeout
	_check("Try Again: the fight afresh", is_boss_fight and current_level == 63 and board.boss_hp == board.boss_max)
	_debug_win()
	await get_tree().create_timer(7.0).timeout
	_on_next_pressed()
	await get_tree().create_timer(0.5).timeout
	_check("won: on to level 61", current_level == 69 and not is_challenge and not is_boss_fight)
	# level 11's boss card
	_start_level(11)
	await get_tree().create_timer(0.3).timeout
	_tutorial.visible = false
	_check("level 11: the Keeper, scared critters only", board.boss_max > 0 and _stage.boss)
	var picks := {}
	for i in 30:
		_stage.start()
		picks[_stage.event] = true
	_check("a boss egg's critters are always panicking, cowering or fleeing", picks.keys().all(func(e): return TSCritterStage.BOSS.has(e)) and picks.size() >= 2)
	_stage._end()
	lose_reason = "OUT OF HEARTS"
	_lose()
	await get_tree().create_timer(2.0).timeout
	_check("level 11 lose: boss card with the ad heart", _texts(_lose_card).contains("The Big Bad Woof won!") and (_lose_card["box"] as Node).find_child("WatchAd", true, false) != null)
	for b in _buttons(_lose_card):
		if b.text == "Try Again": b.pressed.emit()
	await get_tree().create_timer(0.4).timeout
	_check("Try Again: level 11 again", current_level == 11 and state == State.PLAYING and not is_boss_fight)
	# a level win goes on normally, and the daily never lands on the Keeper
	var daily_ok := true
	for d in 400:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("daily_%d" % d)
		var lvl := rng.randi_range(11, 70)
		while TSLevels.difficulty_for_level(lvl) == 0 or TSLevels.difficulty_for_level(lvl) == TSLevels.DIFF_EXTREME:
			lvl += 1
		daily_ok = daily_ok and not TSLevels.is_boss(lvl)
	_check("the Daily Egg never picks the boss level", daily_ok)
	print("boss_test: %d failure(s)" % _f)
	get_tree().quit()
