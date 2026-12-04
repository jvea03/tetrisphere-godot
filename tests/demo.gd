# Visual QA harness: boots the real game, then plays a greedy opening so a
# capture shows an excavated shell rather than an untouched one. Run with:
#   Godot.exe --path . res://tests/demo.tscn
extends "res://scripts/game.gd"

const DEMO_DROPS := 6


func _ready() -> void:
	seed(1234)
	var level := 12
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level="):   # tools/store_shot.gd: which level to show
			level = int(a.substr(8))
	TSProfile.use_test_profile(level)
	if OS.get_cmdline_user_args().has("--scene=win"):   # tools/store_shot.gd: no Double Coins button in the store art
		TSProfile.ad_rewards_date = TSClock.date_string()
		TSProfile.ad_rewards_used = {"win_coins": 1000000000}   # past any limit (a test profile's is huge)
	if OS.get_cmdline_user_args().has("--challenge"):   # tools/store_shot.gd: the challenge behind --level
		TSProfile.challenge_done_through = 0
	super()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var drops := DEMO_DROPS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--drops="):   # tools/store_shot.gd: a part-dug egg for a screenshot
			drops = int(a.substr(8))
	for _i in drops:
		if state != State.PLAYING:
			break
		_aim_best(rng)
		_drop()
	if OS.get_cmdline_user_args().has("--scene=catch"):
		catch_variant = "catch"   # the gang catching it, not the miss or the bounce
	if OS.get_cmdline_user_args().has("--scene=catch") and state == State.PLAYING:   # tools/store_shot.gd: the escape and the catch
		_win()
		_refresh_piece()   # no aim ghost left hanging where the egg was
		_btn_bomb.visible = false   # the gang alone along the bottom
		for b in _booster_badges.values():
			(b as Control).get_parent().visible = false
	# The camera no longer follows the aim by itself; turn to the last drop.
	if state == State.PLAYING:
		_face(_piece_centre())
	for a in OS.get_cmdline_user_args():
		if a == "--face=prism" and not board.prisms.is_empty():   # store_shot: show a prism
			_face(Vector2(board.plate_cols[board.prisms.keys()[0]][0]))
		elif a == "--face=fog" and not board.fog.is_empty():
			_face(Vector2(board.fog.keys()[0]))


## No "Tap to skip" in the store art (--scene=catch).
func _show_skip_hint() -> void:
	if not OS.get_cmdline_user_args().has("--scene=catch"):
		super()


func _aim_best(rng: RandomNumberGenerator) -> void:
	var offsets: Array = TSBoard.SHAPES[cur_type]["offsets"]
	var best_score := -999999
	for _i in 40:
		var at := Vector2i(
			rng.randi_range(0, TSBoard.COLS - 1), rng.randi_range(0, TSBoard.ROWS - 1)
		)
		if not board.footprint_valid(offsets, at):
			continue
		var probe := board.clone()
		var res := probe.place_and_resolve(offsets, at, cur_type)
		var s := int(res["removed"]) * 10 + int(res["pieces"]) * 25
		if s > best_score:
			best_score = s
			cursor = at
	_clamp_cursor()
