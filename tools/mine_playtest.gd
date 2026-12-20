# Playtest for the mine's bonus round (TSMineGame). Open
# tools/mine_playtest.tscn in Godot and press F6 (Run Current Scene): Home
# opens on a throwaway profile (your real save is not touched) with the mine
# full and the bonus round ready, and the Mine popup opens by itself. The
# game is right there: the first tap starts a round.
#
# After a round, press R to get the three rounds back (no 6-hour wait) and reopen
# the popup with a full mine. Press Esc to quit.
extends Node

var _home: Node


func _ready() -> void:
	TSProfile.use_test_profile(12)
	TSProfile.home_tutorial_seen = true
	TSProfile.starter_chest_given = true
	TSProfile.camp_callout_seen = true
	TSProfile.daily_callout_seen = true
	TSProfile.collection_tutorial_seen = true
	_home = load("res://scenes/home.tscn").instantiate()
	add_child(_home)
	await get_tree().create_timer(1.5).timeout
	_reopen()


## A full mine, the bonus round ready, and the popup open.
func _reopen() -> void:
	TSProfile.mine_ahead = 0
	TSProfile.mine_bonus_at = 0
	TSProfile.mine_bonus_played = 0
	TSProfile.mine_since = TSProfile._now_unix() - TSProfile.MINE_CAP_SECONDS
	_home._collect_mine()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_R:
		(_home._mine["game"] as TSMineGame).stop()
		_reopen()
	elif key.keycode == KEY_ESCAPE:
		get_tree().quit()
