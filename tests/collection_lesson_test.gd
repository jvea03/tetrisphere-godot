# Plays the Collection walkthrough as a brand-new player: two cards. The first
# gives the coins, with Doc already on the stage and only that card lit, and
# waits for Buy; the second's Play goes on to the next level. A replay is one
# card that buys nothing. Run with:
#   Godot.exe --path . res://tests/collection_lesson_test.tscn
extends "res://scripts/screens/collection.gd"

var _frames := 0
var _failures := 0
var _played := 0


func _ready() -> void:
	TSProfile.use_test_profile(5)
	TSProfile.collection_tutorial_seen = false
	TSProfile.collection_gift_claimed = false
	for i in TSProfile.CRITTER_COUNT:   # only the starter critter, as in a new game
		TSProfile.critter_unlocked[i] = i == 0
		TSProfile.critter_level[i] = 1 if i == 0 else 0
	TSProfile.avatar_critter = 0
	TSProfile.coin_count = 600
	super()


# Counted instead of leaving for the level.
func _play() -> void:
	_played += 1


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 20:
		_run()


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _run() -> void:
	_check("a new player gets the walkthrough: two cards", _tutorial.visible and _tutorial.steps.size() == 2)
	_check("with the coins, and Doc already on the stage", TSProfile.coin_count == 600 + TSProfile.COLLECTION_GIFT_COINS and _sel_critter == TUTORIAL_CRITTER)
	var doc_art: TSIcon = null
	if _feature_tile != null:
		for c in _feature_tile.get_children():
			if c is TSIcon and (c as TSIcon).icon == "critter":
				doc_art = c
	_check("Doc Hart is shown in full colour on the gift card", doc_art != null and not doc_art.silhouette)
	_check("the first asks for Buy", _tutorial.steps[0].get("gate", false) and str(_tutorial._text.text).ends_with("Tap Buy to adopt %s." % TSProfile.critter_name(TUTORIAL_CRITTER)))
	await get_tree().create_timer(0.8).timeout
	var rect := _feature_btn.get_global_rect()
	var covered := false
	for m in _tutorial._masks:
		if (m as Control).get_global_rect().intersects(rect.grow(-2.0)):
			covered = true
	_check("Buy is on screen with no dark panel over it", get_viewport().get_visible_rect().encloses(rect) and not covered and not _feature_btn.disabled)
	_feature_btn.pressed.emit()
	await get_tree().create_timer(0.8).timeout
	_check("buying Doc moves on to the last card", TSProfile.is_critter_unlocked(TUTORIAL_CRITTER) and _tutorial.visible and str(_tutorial._text.text).begins_with("%s is yours!" % TSProfile.critter_name(TUTORIAL_CRITTER)))
	_check("whose one button says Play", _tutorial._next.visible and _tutorial._next.text == "Play" and not _tutorial._skip.visible)
	_tutorial._next.pressed.emit()
	_check("Play ends the walkthrough and goes on to play", _played == 1 and not _tutorial.visible and TSProfile.collection_tutorial_seen)
	# A tap on the dark closes the last card and stays on the Collection.
	TSProfile.critter_unlocked[TUTORIAL_CRITTER] = false
	TSProfile.collection_tutorial_seen = false
	TSProfile.collection_gift_claimed = false
	_maybe_start_tutorial()
	await get_tree().create_timer(0.8).timeout
	_feature_btn.pressed.emit()
	await get_tree().create_timer(0.8).timeout
	_tutorial._advance()
	_check("a tap elsewhere closes it without leaving", _played == 1 and not _tutorial.visible and TSProfile.collection_tutorial_seen)
	# Replayed (Settings' Replay Tips): the gift's long gone and Doc unbought,
	# with coins to spare -- no walking them into spending their own.
	TSProfile.critter_unlocked[TUTORIAL_CRITTER] = false
	TSProfile.coin_count = 100000
	TSProfile.replay_tips()
	_maybe_start_tutorial()
	await get_tree().create_timer(0.8).timeout
	_check("a replay is one card, with no gift and no buying", _tutorial.visible and _tutorial.steps.size() == 1 and TSProfile.coin_count == 100000 \
		and not _tutorial.steps[0].get("gate", false) and not str(_tutorial._text.text).contains("Tap Buy") and _tutorial._next.text == "Got it!")
	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)
