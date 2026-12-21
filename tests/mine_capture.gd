# Pictures of the Mine popup, its bonus round at several moments:
#   OUT=<folder> Godot --path . res://tests/mine_capture.tscn [-- es]
extends Node

var _home: Node
var _game: TSMineGame


func _ready() -> void:
	TSProfile.use_test_profile(12)
	TSProfile.expeditions_season = 1   # the mine's game, before its season too
	if OS.get_cmdline_user_args().has("es"):
		TSLang.apply("es")
	TSProfile.home_tutorial_seen = true
	TSProfile.starter_chest_given = true
	TSProfile.camp_callout_seen = true
	TSProfile.daily_callout_seen = true
	TSProfile.collection_tutorial_seen = true
	TSProfile.mine_bonus_no_wait = false
	TSProfile.mine_since = TSProfile._now_unix() - 7200
	_home = load("res://scenes/home.tscn").instantiate()
	add_child(_home)
	await get_tree().create_timer(1.5).timeout
	_home._collect_mine()
	_game = _home._mine["game"]
	await get_tree().create_timer(0.6).timeout
	_game.set_process(false)
	await _shot("log", "log", 0, 0.2)
	await _shot("rock", "rock", 8, 0.45)
	_game._held = true
	await _shot("held", "rock", 8, 0.8)
	_game._held = false
	_game._break_left = TSMineGame.BREAK_SECONDS * 0.8
	_game._swing_left = TSMineGame.SWING_SECONDS * 0.5
	await _shot("chop", "log", 20, 0.5)
	_game._swing_left = 0.0
	_game._break_left = TSMineGame.BREAK_SECONDS * 0.5
	await _shot("break", "rock", 60, 0.5)
	_game._break_left = 0.0
	TSProfile.mine_bonus_at = TSProfile._now_unix()
	TSProfile.mine_bonus_played = 3
	_home._collect_mine()
	await _save("wait")
	get_tree().quit()


func _shot(file: String, kind: String, pieces: int, pos: float) -> void:
	_game.kind = kind
	_game.total = pieces
	_game.pos = pos
	while _game.pile.size() < pieces:
		_game.pile.append({"kind": "log" if _game._rng.randf() < 0.6 else "rock", "left": 0.0, "turn": _game._rng.randf_range(-0.35, 0.35)})
	_game._pose_critter()
	_game.queue_redraw()
	await _save(file)


func _save(file: String) -> void:
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/mine_%s.png" % [OS.get_environment("OUT"), file])
