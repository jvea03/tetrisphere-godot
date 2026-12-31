# Pictures of Lucky Clover's two games: Home, Hat Trick and Four-Leaf Frenzy.
# OUT=<folder>, optional `-- es` (or fr):
#   OUT=C:/tmp Godot.exe --path . --resolution 720x1280 res://tests/clover_games_capture.tscn
extends Node


func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/clover_%s_%s.png" % [OS.get_environment("OUT"), TSLang.current, name_])


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _march() -> void:
	TSClock.offset = float(Time.get_unix_time_from_datetime_string("2027-03-09T20:00:00")) - Time.get_unix_time_from_system()


func _until(g: TSHatTrickGame, state: int) -> void:
	while g.state != state:
		await get_tree().process_frame


func _ready() -> void:
	TSProfile.use_test_profile(46)
	TSProfile.planet_theme = "lucky_clover"
	TSProfile._mark_all_seen()
	for c in 8:
		TSProfile.critter_unlocked[c] = true
	_march()
	for l in ["es", "fr"]:
		if OS.get_cmdline_user_args().has(l):
			TSLang.apply(l)
	TSBonusGame.records = {"four_leaf": {"done": 0, "first": true, "best": 0}}   # on PLAY
	var home: Control = load("res://scenes/home.tscn").instantiate()
	add_child(home)
	await _wait(1.2)
	for c in home.get_children():   # the sale's pop-up out of the picture
		if c is Control and c.z_index >= 50:
			c.visible = false
	await _shot("home")
	home.queue_free()
	_march()   # the network has set it right by now
	var s: Control = load("res://scenes/hat_trick.tscn").instantiate()
	add_child(s)
	await _wait(0.9)
	await _shot("hat_card")
	s._on_start()
	await _wait(0.6)
	await _shot("hat_show")
	s.game.spent = 5
	s.game._next_round()
	await _until(s.game, TSHatTrickGame.SWAP)
	await _wait(0.2)
	await _shot("hat_swap")
	await _until(s.game, TSHatTrickGame.PICK)
	s.game.pick(s.game.spot[s.game.under])
	await _wait(0.3)
	await _shot("hat_found")
	s.game.rounds = 7
	s.game.playing = false
	s.game.finished.emit(7)
	await _wait(1.9)
	await _shot("hat_result")
	s.queue_free()
	s = load("res://scenes/four_leaf.tscn").instantiate()
	add_child(s)
	await _wait(0.9)
	await _shot("leaf_card")
	s._on_start()
	s.game.time = 19.0
	s.game.popped = 14
	await _wait(1.6)
	for c: Dictionary in s.game.clovers:
		if c["four"] and str(c["state"]) == "up":
			s.game.press(c["at"])
			break
	await _wait(0.12)
	await _shot("leaf_play")
	s.game.popped = s.game.total
	s.game.time = 29.98
	await _wait(0.9)
	await _shot("leaf_fanfare")
	get_tree().quit()
