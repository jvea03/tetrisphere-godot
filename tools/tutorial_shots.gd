extends Node

## Every tutorial as a new player meets it: a throwaway profile with nothing
## seen goes through the levels (and Home, the Collection and Clubs as each
## opens), and each step that comes up is photographed and printed with where
## its spotlight and card sit. Lines starting BAD are worth a look: a spotlight
## or card off the screen, or the card over its own spotlight.
##   Godot --path . --resolution 720x1280 res://tools/tutorial_shots.tscn -- --out=<folder> [--levels=1,2,3] [--insets=0,0,110,20]

var _out := ""
var _n := 0


func _ready() -> void:
	var levels: Array = range(1, 27) + [40, 41, 45, 46, 50, 60, 70, 90, 110, 130]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--insets="):   # a camera's safe area: left,top,right,bottom
			TSUI.fake_insets = Array(a.substr(9).split_floats(","))
		elif a.begins_with("--levels="):
			levels = Array(a.substr(9).split(",")).map(func(s: String) -> int: return int(s))
	TSProfile.use_test_profile(1)
	TSNav.as_released = true
	TSProfile.replay_tips()
	TSProfile.starter_chest_given = false
	TSProfile.tutorial_seen = false
	TSProfile.goal_tutorial_seen = false
	TSProfile.slide_tutorial_seen = false
	TSProfile.bomb_tutorial_seen = false
	TSProfile.swap_tutorial_seen = false
	TSProfile.rocks_tutorial_seen = false
	TSProfile.bombs_unlocked = false
	TSProfile.swaps_unlocked = false
	TSProfile.rocks_unlocked = false
	TSProfile.bomb_count = 0
	TSProfile.swap_count = 0
	TSProfile.rock_count = 0
	TSProfile.collection_gift_claimed = false
	TSProfile.unlock_floor = 0
	TSProfile.coin_count = 1500
	TSProfile.challenge_done_through = 0
	TSProfile.boss_done_through = 0
	TSChests.slots = [{}, {}, {}, {}]
	for i in TSProfile.CRITTER_COUNT:
		TSProfile.critter_unlocked[i] = i == 0
		TSProfile.critter_level[i] = 1 if i == 0 else 0
	for i in TSProfile.part_level.size():
		TSProfile.part_level[i] = 0
	for n: int in levels:
		TSProfile.last_level = n
		if n == TSNav.FEATURES_UNLOCK_LEVEL or n == TSNav.DAILY_UNLOCK_LEVEL or n == TSNav.COLLECTION_UNLOCK_LEVEL:
			TSProfile.collection_gift_claimed = true   # or Home would leave for the Collection, and this tool with it
			await _show("res://scenes/home.tscn", "home_%d" % n, 5)
			TSProfile.collection_gift_claimed = n != TSNav.COLLECTION_UNLOCK_LEVEL
		if n == TSNav.COLLECTION_UNLOCK_LEVEL:
			await _show("res://scenes/collection.tscn", "collection_%d" % n, 1)
		for _extra in 3:   # a challenge or a boss fight may wait before the level
			if TSProfile.challenge_due() >= 0:
				await _show(SceneFlow.GAME, "challenge_%d" % TSProfile.challenge_due(), 1)
			elif TSProfile.boss_due() >= 0:
				var at := TSProfile.boss_due()
				await _show(SceneFlow.GAME, "bossfight_%d" % at, 1)
				TSProfile.mark_boss_beaten(at)
		await _show(SceneFlow.GAME, "level_%d" % n, 1)
	print("TUTORIALS DONE")
	get_tree().quit()


## Opens a screen and steps through each walkthrough it starts (up to `most`).
func _show(path: String, name: String, most: int) -> void:
	TSSession.forget()
	var inst: Node = (load(path) as PackedScene).instantiate()
	add_child(inst)
	var found := false
	for _w in most:
		var tut: TSTutorial = null
		for _i in 100:
			await get_tree().create_timer(0.05).timeout
			tut = inst.get("tutorial") if inst.get("tutorial") != null else inst.get("_tutorial")
			if tut != null and tut.visible:
				break
			if tut != null and path == SceneFlow.GAME and _i > 20:
				break
		if tut == null or not tut.visible:
			break
		found = true
		while tut.visible:
			await get_tree().create_timer(0.7).timeout
			var index := tut.step_index
			var hole := tut._hole
			var card := tut._caption.get_global_rect()
			var screen := Rect2(Vector2.ZERO, tut.size)
			var bad := ""
			if not screen.encloses(hole.grow(-13.0)):
				bad += " spotlight-off-screen"
			if not screen.encloses(card):
				bad += " card-off-screen"
			if hole.intersects(card):
				bad += " card-over-spotlight(%d%%)" % roundi(100.0 * hole.intersection(card).get_area() / hole.get_area())
			_n += 1
			print("%s%02d %s step %d %s | %s | hole %s card %s" % ["BAD%s " % bad if bad != "" else "", _n, name, index, "(gate)" if tut.steps[index].get("gate", false) else "", tut._text.text, Rect2i(hole), Rect2i(card)])
			if _out != "":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(_out.path_join("t%02d_%s_%d.png" % [_n, name, index]))
			if tut.on_step("spin"):   # level 1: swipe the match round to the front
				for _k in 40:
					if tut.on_step("spin"):
						inst._turn(Vector2(-12.0, 0.0))
						await get_tree().create_timer(0.03).timeout
				print("   a swipe left brings the match round: %s" % ("yes" if not tut.on_step("spin") else "BAD no"))
				inst._cam_target_theta = inst._lesson_theta
			elif tut.on_step("aim"):   # level 1: a real tap where the arrow points
				inst._tap(inst._pointer.position + Vector2(0.0, 50.0))
				print("   a tap on the glow aims there: %s" % ("yes" if not tut.on_step("aim") else "BAD no"))
			elif tut.steps[index].has("action"):
				tut._finish()
			else:
				tut._advance()
			await get_tree().create_timer(0.2).timeout
	if name == "level_1":   # the goal card comes after the first pop
		inst._point_to_match()
		inst._drop()
		await get_tree().create_timer(1.8).timeout
		_n += 1
		print("%02d level_1 goal card: %s | %s" % [_n, inst._tutorial.visible, inst._tutorial._text.text])
		if _out != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_out.path_join("t%02d_level_1_goal.png" % _n))
		inst._tutorial._finish()
	if not found:
		print("-- %s: none" % name)
	inst.queue_free()
	await get_tree().create_timer(0.15).timeout
