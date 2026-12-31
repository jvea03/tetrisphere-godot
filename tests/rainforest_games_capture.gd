# Pictures of Rainforest Retreat's two games: Home, Frog Hop and Butterfly Loop.
# OUT=<folder>, optional `-- es` (or fr):
#   OUT=C:/tmp Godot.exe --path . --resolution 720x1280 res://tests/rainforest_games_capture.tscn
extends Node


func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/forest_%s_%s.png" % [OS.get_environment("OUT"), TSLang.current, name_])


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _may() -> void:
	TSClock.offset = float(Time.get_unix_time_from_datetime_string("2027-05-04T20:00:00")) - Time.get_unix_time_from_system()


func _ready() -> void:
	TSProfile.use_test_profile(46)
	TSProfile.planet_theme = "rainforest_retreat"
	TSProfile._mark_all_seen()
	for c in 8:
		TSProfile.critter_unlocked[c] = true
	_may()
	for l in ["es", "fr"]:
		if OS.get_cmdline_user_args().has(l):
			TSLang.apply(l)
	TSBonusGame.records = {"butterfly_loop": {"done": 0, "first": true, "best": 0}}   # on PLAY
	var home: Control = load("res://scenes/home.tscn").instantiate()
	add_child(home)
	await _wait(1.2)
	for c in home.get_children():   # the sale's pop-up out of the picture
		if c is Control and c.z_index >= 50:
			c.visible = false
	await _shot("home")
	home.queue_free()
	_may()   # the network has set it right by now
	var s: Control = load("res://scenes/frog_hop.tscn").instantiate()
	add_child(s)
	await _wait(0.9)
	await _shot("hop_card")
	s._on_start()
	await _wait(0.4)
	s.game.hold()
	while s.game.leap < s.game.gap():
		await get_tree().process_frame
	await _shot("hop_wind")
	s.game.let_go()
	await _wait(0.25)
	await _shot("hop_leap")
	await _wait(1.1)
	s.game.hold()
	await _wait(0.1)
	s.game.let_go()
	await _wait(0.62)
	await _shot("hop_splash")
	s.game.rounds = 8
	s.game.playing = false
	s.game.finished.emit(8)
	await _wait(1.9)
	await _shot("hop_result")
	s.queue_free()
	s = load("res://scenes/butterfly_loop.tscn").instantiate()
	add_child(s)
	await _wait(1.0)
	await _shot("loop_card")
	s._on_start()
	s.game.time = 13.0
	for f: Dictionary in s.game.flies:
		if float(f["go"]) < 9.0:
			f["state"] = "caught"
			s.game.popped += 0 if f["bee"] else 1
	await _wait(0.8)
	var f: Dictionary = {}
	for x: Dictionary in s.game.flies:
		if str(x["state"]) == "up" and not x["bee"]:
			f = x
			break
	var wide: Vector2 = s.game.room() + Vector2(24, 20)
	s.game.start_line(f["mid"] + Vector2(wide.x, 0))
	for i in 27:
		s.game.draw_on(f["mid"] + Vector2.from_angle(TAU * i / 32.0) * wide)
	await _wait(0.05)
	await _shot("loop_draw")
	for i in range(27, 35):
		s.game.draw_on(f["mid"] + Vector2.from_angle(TAU * i / 32.0) * wide)
	s.game.end_line()
	await _wait(0.12)
	await _shot("loop_catch")
	s.game.popped = s.game.total
	s.game.time = 29.98
	await _wait(0.9)
	await _shot("loop_fanfare")
	get_tree().quit()
