# The critters behind the egg (TSCritterStage): who comes out for what, the
# cheer for a big combo, and New Year's shooting star. With OUT set (and a
# window), saves a sheet of moments of the star and the cheer there instead.
#   Godot --headless --path . res://tests/critter_stage_test.tscn
extends Control

var _failures := 0


func _check(what: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	_failures += int(not ok)


func _ready() -> void:
	TSProfile.use_test_profile(40)
	TSProfile.planet_theme = "newyear"
	TSProfile.planet_season = 3
	if OS.get_environment("OUT") != "":
		await _sheet()
		get_tree().quit()
		return
	var names := {}
	for c: Dictionary in TSProfile.CRITTERS:
		names[c["name"]] = true
	var bad: Array = []
	for what: String in TSCritterStage.FANS:
		if not TSCritterStage.EVENTS.has(what):
			bad.append(what)
		for n: String in TSCritterStage.FANS[what]:
			if not names.has(n):
				bad.append(n)
	_check("everyone a scene suits is a critter %s" % [bad], bad.is_empty())
	bad = []
	for n in range(1, 17):
		for what in TSSeasons.events_for(str(TSSeasons.pack(n).get("theme", ""))):
			if not TSCritterStage.EVENTS.has(what):
				bad.append(what)
	_check("every season's scenes exist %s" % [bad], bad.is_empty())
	var stage := TSCritterStage.new()
	add_child(stage)
	var fresh := TSProfile.season_new_critters(3)
	var held := {}
	var fits := true
	var full := true
	var season_leads := 0
	for i in 40:
		for what: String in TSCritterStage.EVENTS:
			var cast: Array = stage._cast(what, int(TSCritterStage.EVENTS[what][1]))
			full = full and cast.size() == int(TSCritterStage.EVENTS[what][1])
			for c: int in cast:
				if not fresh.has(c) and not TSProfile.is_critter_listed(c):
					held[c] = true
			var able: bool = (TSCritterStage.FANS.get(what, []) as Array).any(func(n: String) -> bool:
				var c := TSSeasons._critter_index(n)
				return fresh.has(c) or TSProfile.is_critter_listed(c))
			if able and not (TSCritterStage.FANS[what] as Array).has(TSProfile.CRITTERS[cast[0]]["name"]):
				fits = false
			if what == "shootingstar" and fresh.has(cast[0]):
				season_leads += 1
	_check("every part is filled", full)
	_check("the lead suits the scene", fits)
	_check("no critter held back for a later season", held.is_empty())
	_check("the season's new critters lead the shooting star most often (%d of 40)" % season_leads, season_leads >= 20)
	TSProfile.planet_theme = "pirate_cove"
	TSProfile.planet_season = 12
	var pirates := range(20).map(func(_i: int) -> String: return str(TSProfile.CRITTERS[stage._cast("treasure", 1)[0]]["name"]))
	_check("in Pirate Cove its pirates dig up the treasure", pirates.all(func(n: String) -> bool: return n in ["Matey", "Admiral", "Deckhand", "Krakie", "Pirate"]))
	TSProfile.planet_theme = "newyear"
	TSProfile.planet_season = 3
	_check("the shooting star is one of New Year's scenes", TSCritterStage.seasonal_now().has("shootingstar"))
	# Every scene plays through.
	stage.set_process(false)
	for what: String in TSCritterStage.EVENTS:
		stage.start(what)
		while stage.playing:
			stage._process(0.05)
	_check("every scene plays through", true)
	# The cheer.
	stage._wait = 9.0
	stage.cheer()
	_check("a big combo with no one out: three run in to cheer", stage.playing and stage.event == "cheer" and stage._actors.size() == 3)
	while stage.playing:
		stage._process(0.05)
	_check("and it doesn't put off the next scene", stage._wait == 9.0)
	stage.start("rain")
	stage._process(2.0)
	stage.cheer()
	_check("with someone out, they do the cheering", stage.event == "rain" and stage._cheer_at == stage._t)
	stage._end()
	stage.boss = true
	stage.cheer()
	_check("no cheering at the Shell Keeper", not stage.playing)
	stage.boss = false
	stage.allowed = false
	stage.cheer()
	_check("nor under a card", not stage.playing)
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _sheet() -> void:
	for what: String in ["shootingstar", "cheer", "rain"]:
		var times: Array = {"shootingstar": [1.3, 1.95, 2.2, 2.4, 2.8, 3.6, 4.7, 5.5, 7.3], "cheer": [0.3, 0.8, 1.2, 1.7, 2.4, 3.2], "rain": [2.0, 2.3, 2.6, 3.4]}[what]
		var sheet := Image.create(1440, 260 * ceili(times.size() / 2.0), false, Image.FORMAT_RGBA8)
		var bg := ColorRect.new()
		bg.color = Color(0.42, 0.4, 0.66)
		bg.size = TSCritterStage.SIZE
		add_child(bg)
		var stage := TSCritterStage.new()
		stage.clip_contents = true
		add_child(stage)
		stage.set_process(false)
		stage.start(what)
		stage._dir = 1.0
		var n := 0
		for t: float in times:
			while stage._t < t:
				if what == "rain" and stage._t > 1.9:
					stage.cheer()
				stage._process(1.0 / 60.0)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var k := img.get_width() / get_viewport_rect().size.x
			img = img.get_region(Rect2i(Vector2i.ZERO, Vector2i(TSCritterStage.SIZE * k)))
			img.resize(720, 260)
			img.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(img, Rect2i(0, 0, 720, 260), Vector2i((n % 2) * 720, (n / 2) * 260))
			n += 1
		sheet.save_png(OS.get_environment("OUT") + "/" + what + ".png")
		stage.queue_free()
		bg.queue_free()
