# The first few levels keep a new player playing: on levels 1-4 the win card
# has one way on (Next Level: no close, no ad), and Next Level starts the next
# egg; from level 19 the close and the ad are back. And opening the game while
# still on levels 1-4 goes straight into the next egg, not Home. Run with:
#   Godot.exe --headless --path . res://tests/early_test.tscn
extends "res://scripts/game.gd"

const OPENING := preload("res://scripts/screens/opening.gd")

var _frames := 0
var _failures := 0


func _ready() -> void:
	TSProfile.use_test_profile(2)
	TSProfile.tutorial_seen = true
	TSProfile.slide_tutorial_seen = true
	TSProfile.ad_rewards_used = {}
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


## The win card's buttons a player can see and press.
func _live_buttons() -> Array:
	return (_win_card["box"] as Node).find_children("*", "Button", true, false).filter(
		func(b: Button) -> bool: return not b.disabled and b.modulate.a > 0.0 and b.is_visible_in_tree())


func _run() -> void:
	_check("opening on level 2 goes straight into the egg", OPENING._straight_in())
	TSProfile.unlock_floor = 0
	TSProfile.collection_tutorial_seen = false
	TSProfile.collection_gift_claimed = false
	_check("no stop on Home due before level 5", not TSNav.first_visit_due())
	TSProfile.last_level = TSNav.COLLECTION_UNLOCK_LEVEL
	_check("level 4 won but Home not yet seen: opening goes Home", TSNav.first_visit_due() and not OPENING._straight_in())
	TSProfile.collection_gift_claimed = true
	_check("once the Collection's gift is taken, straight in again", not TSNav.first_visit_due() and OPENING._straight_in())
	TSProfile.last_level = 10
	_check("and still at level 10, so Play Next is the whole early run", OPENING._straight_in())
	TSProfile.last_level = TSNav.FEATURES_UNLOCK_LEVEL
	_check("from level %d, Home" % TSNav.FEATURES_UNLOCK_LEVEL, not OPENING._straight_in())
	TSProfile.unlock_floor = TSNav.LEGACY_COLLECTION_UNLOCK_LEVEL
	TSProfile.last_level = TSNav.LEGACY_COLLECTION_UNLOCK_LEVEL
	_check("an older save still opens on Home from the old collection level", not OPENING._straight_in())
	TSProfile.unlock_floor = 0
	TSProfile.last_level = 8
	TSProfile.inbox_done = {}
	TSProfile.first_play_date = Time.get_date_string_from_unix_time(TSClock.local_unix() - 86400)
	_check("day 2 with the welcome-back gift waiting: opening goes Home before level 15", TSInbox.welcome_back_waiting() and not OPENING._straight_in())
	TSProfile.inbox_done["welcome-back"] = true
	_check("once that gift is claimed, Play Next is the early run again", not TSInbox.welcome_back_waiting() and OPENING._straight_in())
	TSProfile.inbox_done = {}
	TSProfile.first_play_date = TSClock.date_string()
	_check("day 1 still goes straight into the next egg", not TSInbox.welcome_back_waiting() and OPENING._straight_in())
	TSProfile.notify_asked = false
	TSProfile.last_level = 5
	_check("the reminders ask waits until level 5 is won", not TSNav.notify_ask_due())
	TSProfile.last_level = 6
	_check("after the level 5 win, the reminders ask is due", TSNav.notify_ask_due())
	TSProfile.notify_asked = true
	TSProfile.first_play_date = ""
	TSProfile.last_level = 2

	_debug_win()
	await get_tree().create_timer(7.0).timeout   # past the catch escape, the longest
	var live := _live_buttons()
	_check("level 2's win card has one way on: Next Level", live.size() == 1 and (live[0] as Button).text == "Next Level")
	var saved := false
	var strip := false
	for l: Label in (_win_card["box"] as Node).find_children("*", "Label", true, false):
		if l.text == "You saved a Milky!":
			saved = true
		if l.text.contains("Bombs"):
			strip = true
	_check("level 2's first-try card leads with the rescue", saved)
	_check("and points on to the bombs unlock", strip)
	_on_next_pressed()
	await get_tree().create_timer(0.5).timeout
	_check("which starts level 3", current_level == 3 and state == State.PLAYING)

	_close_cards()
	TSProfile.first_play_date = TSClock.date_string()
	TSProfile.inbox_done = {}
	_debug_win()
	await get_tree().create_timer(7.0).timeout
	var tease := false
	for l: Label in (_win_card["box"] as Node).find_children("*", "Label", true, false):
		if l.text.contains("welcome-back gift"):
			tease = true
	_check("level 3's day-1 win card teases tomorrow's welcome-back gift", tease)
	_close_cards()
	TSProfile.first_play_date = ""
	for n: int in [4, 5]:
		TSProfile.last_level = n
		if n == 5:
			TSProfile.first_play_date = TSClock.date_string()
			TSProfile.inbox_done = {}
		_start_level(n)
		_debug_win()
		await get_tree().create_timer(7.0).timeout
		var words := _live_buttons().map(func(b: Button) -> String: return b.text)
		_check("level %d's win card: %s" % [n, words], words == (["See Your Camp"] if n == 4 else ["Next Level", "Home"]))
		if n == 4:
			var camp := false
			for l: Label in (_win_card["box"] as Node).find_children("*", "Label", true, false):
				if l.text.contains("Your Camp is ready"):
					camp = true
			_check("level 4's card says the camp is ready", camp)
		if n == 5:
			var egg := false
			var old_tease := false
			var saved5 := false
			for l: Label in (_win_card["box"] as Node).find_children("*", "Label", true, false):
				if l.text.contains("Mystery Egg"):
					egg = true
				if l.text.contains("welcome-back gift"):
					old_tease = true
				if l.text == "You saved a Milky!":
					saved5 = true
			_check("level 5's day-1 win card shows Tomorrow's Mystery Egg", egg and not old_tease)
			_check("and still leads with the rescue on a first-try win", saved5)
		_close_cards()
	TSProfile.first_play_date = ""
	TSProfile.last_level = TSNav.FULL_WIN_CARD_LEVEL
	_start_level(TSNav.FULL_WIN_CARD_LEVEL)
	_debug_win()
	await get_tree().create_timer(7.0).timeout   # past the catch escape, the longest
	_check("from level 19, the close and the coins ad are back", _live_buttons().size() >= 4)

	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)
