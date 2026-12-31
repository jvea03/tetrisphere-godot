# Pictures of Valentine's two games: Home, Cupid's Arrow and Candy Heart Catch.
# OUT=<folder>, optional `-- es` (or fr):
#   OUT=C:/tmp Godot.exe --path . --resolution 720x1280 res://tests/season_games_capture.tscn
extends Node


func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/love_%s_%s.png" % [OS.get_environment("OUT"), TSLang.current, name_])


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _ready() -> void:
	TSProfile.use_test_profile(46)
	TSProfile.planet_theme = "valentine"
	TSProfile._mark_all_seen()
	for c in 8:
		TSProfile.critter_unlocked[c] = true
	TSClock.offset = float(Time.get_unix_time_from_datetime_string("2027-02-09T20:00:00")) - Time.get_unix_time_from_system()
	for l in ["es", "fr"]:
		if OS.get_cmdline_user_args().has(l):
			TSLang.apply(l)
	TSBonusGame.records = {"candy_catch": {"done": 0, "first": true, "best": 0}}   # on PLAY
	var home: Control = load("res://scenes/home.tscn").instantiate()
	add_child(home)
	await _wait(1.2)
	for c in home.get_children():   # the sale's pop-up out of the picture
		if c is Control and c.z_index >= 50:
			c.visible = false
	await _shot("home")
	home.queue_free()
	TSClock.offset = float(Time.get_unix_time_from_datetime_string("2027-02-09T20:00:00")) - Time.get_unix_time_from_system()
	var s: Control = load("res://scenes/cupids_arrow.tscn").instantiate()
	add_child(s)
	await _wait(0.9)
	await _shot("arrow_card")
	s._on_start()
	s.game.spent = 7
	s.game._land(false)
	s.game._land(false)
	await _wait(1.0)
	s.game.aiming = true
	s.game.aim_at(s.game.hearts[1]["p"])
	await _wait(0.2)
	await _shot("arrow_aim")
	s.game.aiming = false
	s.game.clouds.clear()
	var h: Dictionary = s.game.hearts[2]
	h["v"] = 0.0
	h["p"] = Vector2(s.game.size.x * 0.4, 0)
	s.game.aim_at(Vector2(s.game.size.x * 0.4, s.game._lane(2)))
	s.game.loose()
	await _wait(0.12)
	await _shot("arrow_fly")
	await _wait(0.35)
	await _shot("arrow_hit")
	s.game.rounds = 6
	s.game.playing = false
	s.game.finished.emit(6)
	await _wait(1.9)
	await _shot("arrow_result")
	s.queue_free()
	s = load("res://scenes/candy_catch.tscn").instantiate()
	add_child(s)
	await _wait(1.0)
	await _shot("candy_card")
	s._on_start()
	s.game.time = 14.0
	for c: Dictionary in s.game.candies:
		if float(c["land"]) < 14.0:
			c["state"] = "caught"
			s.game.popped += 0 if c["bad"] else 1
	var end := Time.get_ticks_msec() + 2200
	while Time.get_ticks_msec() < end:
		for c: Dictionary in s.game.candies:
			if not c["bad"] and float(c["land"]) > s.game.time:
				s.game.move_to(c["x"])
				break
		await get_tree().process_frame
	await _shot("candy_play")
	for c: Dictionary in s.game.candies:
		c["state"] = "caught"
	s.game.popped = s.game.total
	s.game.time = 29.95
	await _wait(0.9)
	await _shot("candy_fanfare")
	await _wait(4.0)
	await _shot("candy_result")
	get_tree().quit()
