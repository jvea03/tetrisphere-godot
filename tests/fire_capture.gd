# Pictures of the first visit to Home (after level 4): the ship story, the
# campfire's tap, and what follows, with real taps. LIVE=1 uses the save.
#   OUT=<folder> Godot --path . res://tests/fire_capture.tscn
extends Node

var _n := 0


func _ready() -> void:
	if OS.get_environment("LIVE") == "":
		TSProfile.use_test_profile(5)
		TSProfile.collection_gift_claimed = false
		TSProfile.collection_tutorial_seen = false
		TSProfile.ship_story_seen = false
		TSProfile.camp_callout_seen = false
		TSProfile.home_tutorial_seen = false
		TSProfile.unlock_floor = 0
		TSProfile.first_play_date = TSClock.date_string()
		TSProfile.coin_count = 2020
		TSProfile.materials = 144
		for i in TSProfile.CRITTER_COUNT:
			TSProfile.critter_unlocked[i] = i == 0
			TSProfile.critter_level[i] = 1 if i == 0 else 0
		for i in TSProfile.part_level.size():
			TSProfile.part_level[i] = 0
		TSProfile.part_builds = {}
	else:
		TSProfile.ensure_loaded()
		TSProfile.persist = false
	_say("start")
	var home: Control = load("res://scenes/home.tscn").instantiate()
	add_child(home)
	await _shot("home", 2.0)
	var tut: TSTutorial = home.tutorial
	if tut.visible and not tut.steps[tut.step_index].get("gate", false):
		await _tap(tut._next.get_global_rect().get_center())
		await _shot("after_story", 2.5)
	if tut.visible:
		await _tap(tut._hole.get_center())
		await _shot("tapped_early", 0.3)
	await _shot("tapped", 1.5)
	_say("after")
	await _shot("later", 2.5)
	get_tree().quit()


func _say(what: String) -> void:
	print("FIRE %s: level %d, due %s, fire Lv %d, block '%s', coins %d, materials %d, callout %s, builds %s" % [what, TSProfile.last_level, TSNav.first_visit_due(), TSProfile.part_level_of(TSProfile.CAMP_FIRE), TSProfile.part_build_block(TSProfile.CAMP_FIRE), TSProfile.coin_count, TSProfile.materials, TSProfile.camp_callout_seen, TSProfile.part_builds])


func _tap(at: Vector2) -> void:
	var on_window := get_viewport().get_screen_transform() * at
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = on_window
		e.global_position = on_window
		Input.parse_input_event(e)
		await get_tree().create_timer(0.08).timeout


func _shot(file: String, wait: float) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	_n += 1
	get_viewport().get_texture().get_image().save_png("%s/%d_%s.png" % [OS.get_environment("OUT"), _n, file])
