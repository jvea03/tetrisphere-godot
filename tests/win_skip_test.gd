# Tap to skip the escape: a tap during the escape and the catch brings the win
# card up at once, the win's coins are the same, the gang and the egg are gone,
# a tap on the winning drop's own touch does nothing, and a skipped win leaves
# nothing behind for the next level. Also a boss win. Run with:
#   Godot.exe --path . res://tests/win_skip_test.tscn
extends "res://scripts/game.gd"

var _frames := 0
var _failures := 0


func _ready() -> void:
	TSProfile.use_test_profile(40)
	super()


func _process(delta: float) -> void:
	super(delta)
	_frames += 1
	if _frames == 10:
		_run()


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


## Waits till a tap counts as a skip. The game times that on the real clock
## (ESCAPE_SKIP_AFTER_MS), and a busy machine's frames can run game time
## ahead of it, so a game-time wait alone may land too early.
func _await_skippable() -> void:
	while state == State.WON and _escaping and Time.get_ticks_msec() - _escape_from < ESCAPE_SKIP_AFTER_MS + 20:
		await get_tree().process_frame


func _skip_tap() -> void:
	var t := InputEventScreenTouch.new()
	t.pressed = true
	t.position = get_viewport().get_visible_rect().size * Vector2(0.5, 0.4)
	_unhandled_input(t)


func _run() -> void:
	# A tap straight away (the winning drop's touch) is not a skip.
	var coins := TSProfile.coin_count
	_debug_win()
	var paid := TSProfile.coin_count - coins
	_skip_tap()
	_check("a tap on the win itself does not skip", _escaping and not _win_card["root"].visible)
	_check("no hint straight away", _skip_hint == null)
	# Into the catch, then a tap.
	await get_tree().create_timer(3.0).timeout
	_check("(the catch is playing)", _escaping and _catch_root != null)
	_check("the Tap to skip hint is up", _skip_hint != null and is_instance_valid(_skip_hint) and _skip_hint.text == "Tap to skip")
	_skip_tap()
	_check("a tap skips to the win card", _win_card["root"].visible and not _escaping)
	_check("the hint goes with the skip", _skip_hint == null)
	_check("the gang is gone", _catch_root == null or not is_instance_valid(_catch_root) or _catch_root.is_queued_for_deletion())
	_check("the critter is hidden", not _creature.visible)
	_check("the win paid once (%d)" % paid, paid > 0 and TSProfile.coin_count == coins + paid)
	var box_kids := (_win_card["box"] as Node).get_child_count()
	await get_tree().create_timer(6.0).timeout
	_check("nothing from the escape fires after (the card is built once)", (_win_card["box"] as Node).get_child_count() == box_kids and _win_card["root"].visible)
	_skip_tap()
	_check("another tap on the card does nothing", _win_card["root"].visible and (_win_card["box"] as Node).get_child_count() == box_kids)

	# Skipped early, before the catch: the egg goes at once.
	_close_cards()
	_start_level(current_level)
	_debug_win()
	await get_tree().create_timer(0.5).timeout
	await _await_skippable()
	_skip_tap()
	_check("skipped before the catch: the win card is up", _win_card["root"].visible and not _escaping)
	_check("and the egg is gone", _egg_gone)
	await get_tree().create_timer(3.0).timeout
	_check("and nothing of the catch appears later", _catch_root == null or not is_instance_valid(_catch_root))

	# Not skipped: the hint goes when the card comes up.
	_close_cards()
	_start_level(current_level)
	_debug_win()
	while not _win_card["root"].visible:
		await get_tree().process_frame
	_check("unskipped, the hint goes as the card comes up", _skip_hint == null)

	# The next level starts clean.
	_close_cards()
	_start_level(current_level)
	_check("the next egg starts clean", state == State.PLAYING and not _escaping and not _escape_skipped and not _egg_gone and _creature.visible)

	# A boss win, skipped during the knock-out.
	_close_cards()
	_start_level(11)
	_check("(level 11 is a boss egg)", board.boss_max > 0)
	_debug_win()
	await get_tree().create_timer(0.6).timeout
	await _await_skippable()
	_skip_tap()
	_check("a boss win skips to its card", _win_card["root"].visible and not _escaping)
	await get_tree().create_timer(BOSS_KO_SECONDS + 2.0).timeout
	_check("and the Keeper's poof doesn't play after", _win_card["root"].visible and _catch_root == null)

	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)
