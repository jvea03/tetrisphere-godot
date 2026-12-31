# Pictures of Egg Hunt Meadow's two games: Home, Egg Stack and Basket Rush.
# OUT=<folder>, optional `-- es` (or fr):
#   OUT=C:/tmp Godot.exe --path . --resolution 720x1280 res://tests/meadow_games_capture.tscn
extends Node


func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/meadow_%s_%s.png" % [OS.get_environment("OUT"), TSLang.current, name_])


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _april() -> void:
	TSClock.offset = float(Time.get_unix_time_from_datetime_string("2027-04-06T20:00:00")) - Time.get_unix_time_from_system()


func _ready() -> void:
	TSProfile.use_test_profile(46)
	TSProfile.planet_theme = "egg_hunt_meadow"
	TSProfile._mark_all_seen()
	for c in 8:
		TSProfile.critter_unlocked[c] = true
	_april()
	for l in ["es", "fr"]:
		if OS.get_cmdline_user_args().has(l):
			TSLang.apply(l)
	TSBonusGame.records = {"basket_rush": {"done": 0, "first": true, "best": 0}}   # on PLAY
	var home: Control = load("res://scenes/home.tscn").instantiate()
	add_child(home)
	await _wait(1.2)
	for c in home.get_children():   # the sale's pop-up out of the picture
		if c is Control and c.z_index >= 50:
			c.visible = false
	await _shot("home")
	home.queue_free()
	_april()   # the network has set it right by now
	var s: Control = load("res://scenes/egg_stack.tscn").instantiate()
	add_child(s)
	await _wait(0.9)
	await _shot("stack_card")
	s._on_start()
	await _wait(0.8)
	await _shot("stack_first")
	for k in 6:
		s.game.tower.append([4.0, 20.0, -6.0, 12.0, 30.0, 18.0][k])
		s.game.paints.append(k % 5)
	s.game.spent = 6
	s.game.rounds = 6
	await _wait(1.3)
	await _shot("stack_high")
	s.game.drop_x = 150.0
	s.game.let_go()
	await _wait(0.5)
	await _shot("stack_miss")
	s.game.rounds = 8
	s.game.playing = false
	s.game.finished.emit(8)
	await _wait(1.9)
	await _shot("stack_result")
	s.queue_free()
	s = load("res://scenes/basket_rush.tscn").instantiate()
	add_child(s)
	await _wait(1.0)
	await _shot("sort_card")
	s._on_start()
	s.game.time = 11.0
	for e: Dictionary in s.game.eggs:
		if float(e["land"]) < 12.0:
			e["state"] = "in"
			s.game.popped += 1
	await _wait(1.3)
	s.game.send(s.game.side_of(s.game.front()["c"]))
	await _wait(0.1)
	await _shot("sort_play")
	await _wait(3.75)
	await _shot("sort_swap")
	s.game.popped = s.game.total
	s.game.time = 29.98
	await _wait(0.9)
	await _shot("sort_fanfare")
	get_tree().quit()
