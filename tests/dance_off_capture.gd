# Pictures of the Dance-Off: Home's tile, the start card, a move, the player's
# turn, the result. OUT=<folder>, optional `-- es` (or fr):
#   OUT=C:/tmp Godot.exe --path . --resolution 720x1280 res://tests/dance_off_capture.tscn
extends Node


func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/dance_%s_%s.png" % [OS.get_environment("OUT"), TSLang.current, name_])


func _ready() -> void:
	TSProfile.use_test_profile(40)
	TSProfile.planet_theme = "newyear"
	TSProfile._mark_all_seen()
	for c in 8:
		TSProfile.critter_unlocked[c] = true
	TSClock.offset = float(Time.get_unix_time_from_datetime_string("2027-01-09T20:00:00")) - Time.get_unix_time_from_system()
	for l in ["es", "fr"]:
		if OS.get_cmdline_user_args().has(l):
			TSLang.apply(l)
	var home: Control = load("res://scenes/home.tscn").instantiate()
	add_child(home)
	await get_tree().create_timer(1.5).timeout
	await _shot("home")
	home.queue_free()
	var s: Control = load("res://scenes/dance_off.tscn").instantiate()
	add_child(s)
	await get_tree().create_timer(0.9).timeout
	await _shot("card")
	s._on_start()
	for n in 3:
		while s.game.state != TSDanceGame.TURN:
			await get_tree().process_frame
			if n == 2 and s.game.at == 2 and s.game._move_t > 0.4 and s.game._move_t < 0.6:
				await _shot("watch")
		if n == 2:
			await get_tree().create_timer(0.5).timeout
			await _shot("turn")
		for m: int in s.game.pattern.duplicate():
			s.game.press(m)
	await get_tree().create_timer(0.35).timeout
	await _shot("cheer")
	s.game._end()
	await get_tree().create_timer(1.9).timeout
	await _shot("result")
	get_tree().quit()
