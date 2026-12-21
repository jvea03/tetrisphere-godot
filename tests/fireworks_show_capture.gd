# Pictures of the Fireworks Show: the start card, a line being drawn, a burst,
# the result. OUT=<folder>, optional `-- es` (or fr):
#   OUT=C:/tmp Godot.exe --path . --resolution 720x1280 res://tests/fireworks_show_capture.tscn
extends Node

var _out := OS.get_environment("OUT")


func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/show_%s.png" % [_out, name_])


func _ready() -> void:
	TSProfile.use_test_profile(40)
	TSProfile.planet_theme = "newyear"
	TSProfile._mark_all_seen()
	for c in 8:
		TSProfile.critter_unlocked[c] = true
	TSClock.offset = float(Time.get_unix_time_from_datetime_string("2027-01-03T12:00:00")) - Time.get_unix_time_from_system()
	for l in ["es", "fr"]:
		if OS.get_cmdline_user_args().has(l):
			TSLang.apply(l)
	var home: Control = load("res://scenes/home.tscn").instantiate()
	add_child(home)
	await get_tree().create_timer(1.5).timeout
	await _shot("home")
	home.queue_free()
	TSClock.offset = float(Time.get_unix_time_from_datetime_string("2027-01-03T12:00:00")) - Time.get_unix_time_from_system()   # the network has set it right by now
	var screen: Control = load("res://scenes/fireworks_show.tscn").instantiate()
	add_child(screen)
	await get_tree().create_timer(1.2).timeout
	await _shot("card")
	screen._on_start()
	var g: TSFireworksGame = screen.game
	await _line(g, 8.7, 3)
	await _shot("line")
	g.release()
	await get_tree().create_timer(0.65).timeout
	await _shot("burst")
	while g.time < 23.55:
		await get_tree().process_frame
	await _shot("rise")
	await _line(g, 25.2, 2)
	await _shot("finale")
	var all := TSLang.current == "en"
	for s in g.shells:   # the rest go off: an Ace (in Spanish and French, two stars)
		if (all or g.shells.find(s) % 4 > 0) and str(s["state"]) != "popped":
			s["state"] = "lit"
			s["pop_at"] = g.time + randf() * 0.5
	g.linked = []
	await get_tree().create_timer(1.6).timeout
	await _shot("fanfare")
	await get_tree().create_timer(0.8).timeout
	await _shot("ace")
	await get_tree().create_timer(2.6).timeout
	await _shot("result")
	get_tree().quit()


func _line(g: TSFireworksGame, at: float, n: int) -> void:
	while g.time < at:
		await get_tree().process_frame
	var up := g.shells.filter(func(s: Dictionary) -> bool: return str(s["state"]) == "hang")
	if up.is_empty():
		return
	up = up.filter(func(s: Dictionary) -> bool: return s["colour"] == up[0]["colour"]).slice(0, n)
	g.press(up[0]["pos"])
	for s in up:
		g.drag(s["pos"])
	g.drag((up[-1]["pos"] as Vector2) + Vector2(60, 70))
	await get_tree().process_frame
