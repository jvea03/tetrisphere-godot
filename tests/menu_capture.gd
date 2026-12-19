# Visual QA for the menus: sets up a throwaway profile far enough along that
# every feature is unlocked, with coins, chests, a club and some progress,
# then opens the screen named on the command line. Never touches the real
# save. Run with:
#   Godot.exe --path . res://tests/menu_capture.tscn -- home
# or `-- game 22` for the game screen on a given level (`-- game 10 ties` or
# `-- game 13 geodes` to see that lesson), or `-- home all` for
# Home with every critter owned (add `max` or `broken` for the ship's parts),
# or `-- settings` for Home's Settings pop-up. `-- home camp` glides Home to
# the camp's build nodes, `-- home ship` finishes the camp and glides to the
# ship's, and `-- home camp card` opens the tent's build card.
extends Node


static func args_has(a: String) -> bool:
	return OS.get_cmdline_user_args().has(a)


func _ready() -> void:
	if OS.get_environment("OUT") != "":
		# OUT=folder: saves shot.png there after a few seconds (or SHOT=name.png) and quits.
		var t0 := get_tree()
		var delay := float(OS.get_environment("SHOT_DELAY")) if OS.get_environment("SHOT_DELAY") != "" else 3.0
		t0.create_timer(delay).timeout.connect(func():
			await RenderingServer.frame_post_draw
			t0.root.get_texture().get_image().save_png(OS.get_environment("OUT").path_join(OS.get_environment("SHOT") if OS.get_environment("SHOT") != "" else "shot.png"))
			t0.quit())
	if OS.get_environment("RESIZE") != "":
		# RESIZE=1413x1000: the window changes to that size after 1.5 s, like a foldable opened mid-session.
		var wh := OS.get_environment("RESIZE").split("x")
		get_tree().create_timer(1.5).timeout.connect(func(): DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1]))))
	TSProfile.use_test_profile(30)
	if args_has("double"):
		TSTunables.apply({"weekend_star_multiplier": 2})   # `double`: on a Saturday or Sunday, the 2x stars badges
	if args_has("released"):
		TSNav.as_released = true   # `released`: what players see, not the editor's everything-open view
	if args_has("newbie"):
		TSProfile.last_level = 3   # `newbie`: a level-3 player, before the level-7 features
	if args_has("xmas"):
		TSProfile.planet_theme = "christmas"   # `xmas`: Home dressed for Christmas (snow on PLAY)
	if args_has("newyear"):
		TSProfile.planet_theme = "newyear"   # `newyear`: Home dressed for New Year (fireworks in the sky)
	if args_has("night"):
		TSProfile.last_level = 18   # `night`: a night-sky level next, Home at night (wolf eyes)
	if args_has("extreme"):
		TSProfile.last_level = 150   # `extreme`: an Extreme level next, PLAY's EXTREME tag
	TSProfile.home_tutorial_seen = true
	TSProfile.daily_callout_seen = true
	TSProfile.camp_callout_seen = not args_has("callout")   # `-- home broken callout`: the first-visit camp pointer
	TSProfile.collection_tutorial_seen = true
	TSProfile.club_intro_seen = true
	TSProfile.coin_count = 48250
	TSProfile.bomb_count = 7
	for i in [1, 2, 4, 8, 11, 15]:
		TSProfile.critter_unlocked[i] = true
		TSProfile.critter_level[i] = 1 + i % 6
	TSProfile.avatar_critter = 8
	# The camp and the ship, spot by spot -- `-- home all max` (or
	# `broken`) as the last argument sets every part to its best (or worst).
	# (The first wave part way up; the later waves not open yet.)
	TSProfile.part_level = [4, 3, 2, 1, 1, 0, 2, 1, 0, 3, 0, 1, 1, 2, 1]
	TSProfile._fill_parts()
	var args_all := OS.get_cmdline_user_args()
	var last_arg: String = args_all[-1] if args_all.size() > 0 else ""
	if args_all.has("lv"):
		# `-- home lv 2 at 19`: every camp spot at level 2, gliding to spot 19.
		var lv := int(args_all[args_all.find("lv") + 1])
		for i in TSProfile.PART_COUNT:
			TSProfile.part_level[i] = lv if TSProfile.is_camp(i) else 0
	TSProfile.materials = 1200
	TSProfile.time_skips = 12
	TSProfile.mine_since = int(Time.get_unix_time_from_system()) - (7200 if args_has("full") else 4000)   # the mine under the ship part full (`full`: full)
	if args_all.has("building"):
		# `-- home building camp`: a build counting down, and one done to collect.
		var now := int(Time.get_unix_time_from_system())
		TSProfile.part_builds = {TSProfile.CAMP_TENT: {"end": now + 95, "critter": 8}, TSProfile.CAMP_GARDEN: {"end": now - 5, "critter": 2}}
	if args_all.has("stage"):
		# `-- game 11 stage panic`: that critter-stage event at once (after 2 s).
		var ev := str(args_all[args_all.find("stage") + 1])
		var t2 := get_tree()
		t2.create_timer(2.0).timeout.connect(func(): t2.current_scene._stage.start(ev))
	# `-- home exp`: this week's set owned at Lv 1-4 and some fuel; `exp KIND`
	# opens the Expeditions pop-up on that tab (`out` with one out, `back` with
	# one back, `fullfuel` with the tank full).
	TSProfile.fuel = TSExpeditions.FUEL_GOAL if args_has("fullfuel") else 180
	TSProfile.part_level[TSProfile.CAMP_FUEL_TANK] = 0 if args_has("notank") else 1   # `notank`: the Fuel Tank not built yet
	if args_has("tankcard"):
		var tt := get_tree()   # `tankcard`: the Fuel Tank's build card
		tt.create_timer(1.0).timeout.connect(func(): tt.current_scene._open_part(TSProfile.CAMP_FUEL_TANK))
	if args_all.has("exp"):
		var crew: Array = TSExpeditions.week_set()["critters"]
		for k in crew.size():
			TSProfile.critter_unlocked[crew[k]] = k < crew.size() - 1
			TSProfile.critter_level[crew[k]] = 1 + k % 4 if k < crew.size() - 1 else 0
		var now := int(Time.get_unix_time_from_system())
		if args_has("out") or args_has("back"):
			TSProfile.expedition_runs = {"coins": {"level": 2, "critters": crew.slice(1, 3), "start": now - 1000, "end": now + (2600 if args_has("out") else -5), "week": TSExpeditions.week_index()}}
			TSProfile.expedition_done = {"coins": 1, "fuel": 2}
		var ek := str(args_all[args_all.find("exp") + 1]) if args_all.find("exp") + 1 < args_all.size() else ""
		if ek in ["coins", "materials", "fuel", "flag"]:
			var te := get_tree()
			te.create_timer(1.0).timeout.connect(func(): te.current_scene._expeditions.open("" if ek == "flag" else ek))
	if args_all.has("at"):
		var spot := int(args_all[args_all.find("at") + 1])
		var t := get_tree()
		t.create_timer(0.8).timeout.connect(func(): t.current_scene._world.glide_to_part(spot))
	if last_arg == "max" or args_all.has("max"):
		TSProfile.part_level = []
		for i in TSProfile.PART_COUNT:
			TSProfile.part_level.append(TSProfile.PART_MAX_LEVEL)
	elif last_arg == "broken" or args_all.has("broken"):
		TSProfile.part_level = []
		for i in TSProfile.PART_COUNT:
			TSProfile.part_level.append(0)
	elif last_arg == "ship":
		# The camp finished, so the ship's build nodes show; a few parts done.
		TSProfile.part_level = [4, 4, 4, 4, 4, 4, 2, 1, 0, 3, 0, 1, 0, 0, 1]
		TSProfile._fill_parts()
		for i in TSProfile.PART_COUNT:
			if TSProfile.is_camp(i):
				TSProfile.part_level[i] = TSProfile.PART_MAX_LEVEL
	if args_has("camp") or args_has("ship") or args_has("card"):
		# `-- home camp` glides to the camp's nodes (`ship`, the ship's);
		# `card` opens the tent's build card too.
		var tree := get_tree()
		var part := TSProfile.CAMP_TENT if not args_has("ship") else TSProfile.PART_HULL
		tree.create_timer(0.8).timeout.connect(func():
			tree.current_scene._world.glide_to_part(part)
			if args_has("card"):
				tree.current_scene._open_part(part))
	if args_has("levelup"):
		# `-- home levelup`: the Camp Lv 1 -> 2 celebration.
		for i: int in TSProfile.CAMP_WAVES[0]:
			TSProfile.part_level[i] = TSProfile.part_max_level(i)
		var t3 := get_tree()
		t3.create_timer(0.8).timeout.connect(func(): t3.current_scene._camp_level_up(1, 2))
	if args_has("checklist"):
		# `-- home checklist`: the Camp badge's checklist, a few spots along.
		TSProfile.part_level[TSProfile.CAMP_FIRE] = TSProfile.PART_MAX_LEVEL
		TSProfile.part_level[TSProfile.CAMP_FUEL_TANK] = TSProfile.part_max_level(TSProfile.CAMP_FUEL_TANK)
		TSProfile.part_level[TSProfile.CAMP_TENT] = 2
		TSProfile.part_level[TSProfile.CAMP_BENCH] = 1
		var t2 := get_tree()
		t2.create_timer(0.8).timeout.connect(func(): t2.current_scene._on_camp_badge_pressed())
	TSProfile.record_login()
	TSProfile.battle_pass_xp = 140
	TSProfile.add_stars(3, 2, 1)
	TSProfile.record_quest_event("win", 2)
	TSProfile.record_quest_event("clear", 45)
	TSChests.slots = [{"rarity": "rare", "unlock_end": int(Time.get_unix_time_from_system()) + 2400}, {"rarity": "common", "unlock_end": 0}, {}, {}]
	TSChests.win_progress = 2
	TSSales.roll()
	TSSales.mark_popup_shown()
	if args_has("midweek"):
		# `-- hunt midweek`: the Eggsperience on Day 3, Days 1 and 2 claimed.
		TSHunt.roll()
		TSHunt.start_day -= 2
		TSHunt.claimed[0] = true
		TSHunt.claimed[1] = true
	if args_has("ready") or args_has("collect"):
		# `-- hunt ready`: Day 1's quests done, its coins waiting to be collected.
		TSHunt.roll()
		TSHunt.note_level_reached(TSHunt.goal_level(1, 0))
		TSHunt.progress[0]["clear"] = 60
		TSHunt.progress[0]["booster"] = 1
	if args_has("claimed"):
		# `-- shop claimed`: today's free coins taken, so the pack offers its ads.
		TSProfile.roll_starter_claims()
		TSProfile.starter_coin_claims = 1
	var args := OS.get_cmdline_user_args()
	var screen: String = args[0] if args.size() > 0 else "home"
	if screen == "home" and args.size() > 1 and args[1] == "all":
		# `-- home all`: every critter owned, so the whole crash-site crew shows.
		for i in TSProfile.CRITTER_COUNT:
			TSProfile.critter_unlocked[i] = true
	if screen == "clubs_in":
		TSProfile.join_club("Sunny Side Up")
		screen = "clubs"
	if screen == "slide":
		get_tree().change_scene_to_file.call_deferred("res://scenes/home.tscn")
		get_tree().create_timer(0.6).timeout.connect(func(): SceneFlow.slide("res://scenes/shop.tscn", -1))
		return
	if screen == "settings":
		# `-- settings`: Home with its Settings pop-up open.
		var tree := get_tree()   # this node is gone by the time the timer fires
		tree.change_scene_to_file.call_deferred("res://scenes/home.tscn")
		tree.create_timer(1.0).timeout.connect(func(): tree.current_scene._open_settings())
		return
	if screen == "game":
		# An optional level after it: `-- game 22` opens level 22's ball.
		if args.size() > 1:
			TSProfile.last_level = int(args[1])
		if args.size() > 2 and args[2] == "geodes":
			TSProfile.geode_tutorial_seen = false
		if args.size() > 2 and args[2] == "ties":
			TSProfile.tie_tutorial_seen = false
		get_tree().change_scene_to_file.call_deferred(SceneFlow.GAME)
		return
	if args_all.has("scroll"):
		# `-- shop scroll 1400`: the screen's list scrolled that far down.
		var px := int(args_all[args_all.find("scroll") + 1])
		var ts := get_tree()
		ts.create_timer(0.6).timeout.connect(func():
			for s in ts.current_scene.find_children("*", "ScrollContainer", true, false):
				(s as ScrollContainer).scroll_vertical = px)
	if args_has("players") or args_has("sticker") or args_has("got"):
		# `-- leaderboard players`: sample players on the boards (as if fetched);
		# `sticker` opens the second one's card, `got` shows stickers received.
		TSProfile.stickers_owned = ["jolly", "snowman", "gift", "cocoa"]
		var names := ["Sunny", "Pip", "Marshmallow", "Bean", "Clover", "Waffles", "Juniper", "Tofu"]
		for period in ["daily", "weekly", "season"]:
			var rows: Array = []
			for k in names.size():
				rows.append({"uid": "u%d" % k, "name": names[k], "avatar": [3, 11, 15, 22, 31, 40, 52, 8][k], "stars": (40 - k * 5) * (1 if period == "daily" else 4), "is_player": false})
			Online.boards[TSProfile.current_board(period)] = {"entries": rows, "at": Time.get_unix_time_from_system() + 9999}
		if args_has("moved"):
			# `moved`: as if last seen with the player 8th on 2 stars, and the rows
			# in another order (Bean was 1st, Waffles new) -- to see the changes.
			var daily := TSProfile.current_board("daily")
			TSProfile.daily_star_total = 33
			TSProfile.board_seen[daily] = [8, 2]
			var lb_script: GDScript = load("res://scripts/screens/leaderboard.gd")
			lb_script.set("_seen", {daily: {"u0": [2, 35], "u1": [3, 30], "u2": [4, 25], "u3": [1, 38], "u4": [5, 20], "u6": [6, 10], "u7": [7, 5]}})
		if args_has("got"):
			Online.received = [{"from": "u1", "name": "Pip", "avatar": 11, "sticker": "congrats"}, {"from": "u4", "name": "Clover", "avatar": 31, "sticker": "angry"}]
		if args_has("sticker"):
			var ts2 := get_tree()
			ts2.create_timer(0.8).timeout.connect(func():
				# The sticker bubble over the third row; `send` then sends the first sticker.
				var lb = ts2.current_scene
				var card: Control = lb._list.get_child(2).get_child(0)
				var entry: Dictionary = TSProfile.standings_for("daily")[2]
				lb._open_sticker_picker(card, entry)
				if args_has("send"):
					ts2.create_timer(0.5).timeout.connect(func():
						lb._send_sticker("congrats", card, card, entry)))
	if args_has("profile"):
		# `-- home profile`: the Profile card, with some lifetime stats.
		TSProfile.lifetime = {"win": 42, "loss": 9, "flawless": 17, "stars": 186, "clear": 5230, "booster": 34, "daily_puzzle": 6, "chest": 12}
		TSProfile.lifetime_seconds = 3.0 * 3600.0 + 25.0 * 60.0
		TSProfile.win_streak_best = 8
		var tp := get_tree()
		tp.create_timer(0.8).timeout.connect(func(): tp.current_scene._open_profile())
	if args_has("inbox"):
		# `-- home inbox`: the inbox opened (empty on a test profile).
		var ti := get_tree()
		ti.create_timer(0.8).timeout.connect(func(): ti.current_scene._open_inbox())
	if args_has("fake"):
		# `-- leaderboard fake`: the editor's fake leaderboard, on this throwaway profile.
		Online.force_fake = true
	if args_has("bubble"):
		# `-- collection bubble`: the featured critter's speech bubble, as its picture is tapped.
		var tb := get_tree()
		tb.create_timer(1.0).timeout.connect(func(): tb.current_scene._say(tb.current_scene._sel_critter))
	if args_has("sets"):
		# `-- collection sets`: the Sets tab, with Snack Time finished and one set claimed.
		for i in [18, 27, 36, 37, 38, 68, 6, 7, 16, 45, 25, 34, 33]:
			TSProfile.critter_unlocked[i] = true
			TSProfile.critter_level[i] = 1
		TSProfile.sets_claimed = ["family"]
		var tq := get_tree()
		tq.create_timer(0.8).timeout.connect(func():
			var sc = tq.current_scene
			sc._tab = 1
			TSUI.style_tabs(sc._tabs, 1)
			sc._show_tab())
	if args_has("passleft"):
		# `-- home passleft`: last season's unclaimed Battle Pass rewards, collected.
		TSProfile.battle_pass_auto_claimed = {"coins": 22700, "materials": 2340, "skips": 15, "bomb": 9, "critters": [31], "stickers": ["jolly"]}
	if args_has("gifts"):
		# `-- battle_pass gifts`: some Tier Skips and a full set of Pass Tickets.
		TSProfile.tier_skips = 3
		TSProfile.pass_tickets = 10
		TSProfile.battle_pass_xp = TSProfile.battle_pass_stars_for_tier(4)   # a few tiers to collect
	if args_has("collected"):
		# `-- battle_pass collected`: everything collected, so the button is Buy Tier.
		TSProfile.claim_all_quests()
		TSProfile.claim_all_battle_pass()
	if args_has("shake"):
		# `-- home shake`: the planet dressed for Christmas, a present shaking.
		TSProfile.planet_theme = "christmas"
		var tk := get_tree()
		tk.create_timer(2.7).timeout.connect(func():
			var w = tk.current_scene._world
			for n in w._presents:
				var b: Control = w._presents[n]
				if b.get_global_rect().intersects(Rect2(140, 300, 500, 600)):
					w._shake(b)
					b.modulate = Color(1, 0.5, 0.5)   # marked for the capture
					break)
	if args_has("update"):
		# `-- home update`: the Update Required card.
		var tu := get_tree()
		tu.create_timer(0.8).timeout.connect(func(): tu.current_scene._show_update_card())
	if args_has("bottom"):
		# `-- shop bottom`: the screen's list scrolled to its end.
		var t := get_tree()
		t.create_timer(0.6).timeout.connect(func():
			for s in t.current_scene.find_children("*", "ScrollContainer", true, false):
				(s as ScrollContainer).scroll_vertical = 100000)
	get_tree().change_scene_to_file.call_deferred("res://scenes/%s.tscn" % screen)
