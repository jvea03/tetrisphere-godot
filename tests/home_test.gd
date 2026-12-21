# Checks Home's camp and ship build nodes on a throwaway profile: only the
# first wave's camp nodes show, a node's card starts a build that a critter
# works on for a while (coins and materials paid up front), the finished
# build is collected from its node, Finish Now pays to skip the wait, none of
# it moves the collection level, each finished wave raises the Camp level
# and opens the next, Camp Lv 5 brings out the ship's nodes, and the card
# says why a build can't start -- short of coins, materials or a free critter.
# Run with:
#   Godot.exe --path . res://tests/home_test.tscn
extends "res://scripts/screens/home.gd"

var _frames := 0
var _failures := 0


func _ready() -> void:
	TSProfile.use_test_profile(12)
	TSProfile.home_tutorial_seen = true
	TSProfile.daily_callout_seen = true
	TSProfile.camp_callout_seen = true
	TSProfile.coin_count = 100000
	TSProfile.materials = 10000
	TSProfile.part_builds = {}
	TSProfile.part_level = []
	for i in TSProfile.PART_COUNT:
		TSProfile.part_level.append(0)
	super()


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 10:
		_run()


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


## Lets a build's time run out.
func _time_up(i: int) -> void:
	TSProfile.part_builds[i]["end"] = TSProfile._now_unix() - 1


## Starts a step through its card, lets it finish and collects it from its node.
func _build_through(i: int) -> void:
	_open_part(i)
	_on_part_pressed()
	_time_up(i)
	_open_part(i)


func _run() -> void:
	var parts: Array = _world._node_parts()
	var only_camp := not parts.is_empty()
	for p in parts:
		only_camp = only_camp and TSProfile.is_camp(p)
	_check("the first wave's six camp nodes show (the Fuel Tank with its five), and no ship part's (%d nodes)" % parts.size(), _world.nodes_enabled and only_camp and parts.size() == 6)
	_check("the Camp level and materials show on Home", camp_badge.visible and camp_label.text == "Camp Lv 1" and materials_pill.visible and materials_label.text == "10,000")
	var dialogs_before := get_child_count()
	_on_camp_badge_pressed()
	var camp_card: Node = get_child(get_child_count() - 1)
	var card_text := ""
	for l in camp_card.find_children("*", "Label", true, false):
		card_text += (l as Label).text + " "
	_check("tapping the Camp badge opens its checklist, with its level and coin bonus", get_child_count() == dialogs_before + 1 and card_text.contains("Camp Lv 1") and card_text.contains("+%d%%" % TSProfile.camp_coin_bonus_percent()))
	for b in camp_card.find_children("*", "Button", true, false):
		if (b as Button).flat and b.get_child_count() > 0 and b.get_child(0) is TSIcon and (b.get_child(0) as TSIcon).icon == "close":
			(b as Button).pressed.emit()
	await get_tree().create_timer(0.6).timeout
	_check("and its X closes it for good", not is_instance_valid(camp_card) or camp_card.is_queued_for_deletion())

	var points := TSProfile.collection_points()
	var coins := TSProfile.coin_count
	var mats := TSProfile.materials
	var cost := TSProfile.part_next_cost(TSProfile.CAMP_FIRE)
	var need := TSProfile.part_next_materials(TSProfile.CAMP_FIRE)
	_open_part(TSProfile.CAMP_FIRE)
	_check("a node opens its card, offering to build", _part["root"].visible and (_part["go"] as Button).text.begins_with("Build"))
	_on_part_pressed()
	_check("Build pays %d coins and %d materials and starts the timer" % [cost, need], TSProfile.is_part_building(TSProfile.CAMP_FIRE) and TSProfile.coin_count == coins - cost and TSProfile.materials == mats - need and TSProfile.part_level_of(TSProfile.CAMP_FIRE) == 0)
	_check("a critter goes to work on it", TSProfile.part_builder(TSProfile.CAMP_FIRE) == TSProfile.avatar())
	_open_part(TSProfile.CAMP_FIRE)
	_check("its card counts down and offers Finish Now", (_part["go"] as Button).text.begins_with("Finish Now"))
	TSProfile.time_skips = 3
	_fill_part_card()
	_check("its card offers time skips", (_part["skips"] as Control).visible and not (_part["skip_one"] as Button).disabled)
	_use_skips(1)   # its 30 seconds gone with one
	_check("a time skip finishes it, collected at once: Lv 1", TSProfile.part_level_of(TSProfile.CAMP_FIRE) == 1 and not TSProfile.is_part_building(TSProfile.CAMP_FIRE) and TSProfile.time_skips == 2)
	_open_part(TSProfile.CAMP_FIRE)
	_on_part_pressed()
	TSUI.conceal(_part["root"])
	_time_up(TSProfile.CAMP_FIRE)
	_open_part(TSProfile.CAMP_FIRE)
	_check("once done, tapping its node collects it: Lv 2", TSProfile.part_level_of(TSProfile.CAMP_FIRE) == 2 and not TSProfile.is_part_building(TSProfile.CAMP_FIRE))
	_open_part(TSProfile.CAMP_FIRE)
	_on_part_pressed()
	coins = TSProfile.coin_count
	_open_part(TSProfile.CAMP_FIRE)
	_on_part_pressed()   # Finish Now
	_check("Finish Now pays coins and finishes the upgrade at once", TSProfile.part_level_of(TSProfile.CAMP_FIRE) == 3 and TSProfile.coin_count < coins)
	_check("none of it counts toward the collection level", TSProfile.collection_points() == points)

	# The mine under the ship: a node of its own; tapping it empties it.
	# Before next season it has no game: just the haul, and nothing at all when empty.
	TSProfile.expeditions_season = TSProfile.battle_pass_season_number() + 1
	TSProfile.mine_since = TSProfile._now_unix() - 7200
	_collect_mine()
	_check("before next season the mine has its haul and no game", _mine["root"].visible and not (_mine["game"] as TSMineGame).visible and not (_mine["bonus"] as Label).visible)
	_mine["open"] = false
	(_mine["root"] as Control).visible = false
	_collect_mine()
	_check("and nothing opens when it is empty", not _mine["root"].visible)
	TSProfile.expeditions_season = 1
	TSProfile.mine_since = TSProfile._now_unix() - 7200
	var held := TSProfile.mine_stored()
	mats = TSProfile.materials
	_collect_mine()
	_check("the mine's node empties it into materials (+%d)" % held, held > 0 and TSProfile.materials == mats + held and materials_label.text == TSProfile.fmt_wallet(TSProfile.materials))
	# The bonus rounds in its popup: no button, the game is right there; three,
	# one after another, the total adding up.
	TSProfile.mine_bonus_no_wait = false
	TSProfile.mine_bonus_played = 0
	_refresh_mine_bonus()
	var bonus: Label = _mine["bonus"]
	var game: TSMineGame = _mine["game"]
	_check("the mine opens with the game ready to play (%s)" % bonus.text, game.visible and game.playing and game.waiting and bonus.text.ends_with("3/3"))
	_check("and looking uses no round", TSProfile.mine_bonus_left() == 3)
	for i in 3:
		_mine["again"] = 0
		_next_mine_round()
		_check("a round waits, starting with a log", game.waiting and game.kind == "log")
		game.pos = 0.5
		game._press()
		_check("its first tap counts, and uses the round", game.total == 1 and TSProfile.mine_bonus_left() == 2 - i)
		game._miss()
	_mine["again"] = 0
	_next_mine_round()
	_check("after three rounds it says when to come back (%s)" % bonus.text, not game.playing and bonus.text.begins_with("Come back in") and TSProfile.mine_bonus_left() == 0)
	_check("and the popup counts the haul and all three rounds", TSProfile.materials == mats + held + 3 and (_mine["body"] as Label).text == "+%d materials collected!" % (held + 3))
	_collect_mine()
	_check("opened with none left, no game, just when to come back", not game.visible and (_mine["art"] as Control).visible and bonus.text.begins_with("Come back in"))
	TSProfile.mine_bonus_at -= TSProfile.RECHARGE_SECONDS
	_tick()
	_check("the rounds come back while it's open: the game appears", game.visible and game.waiting)
	game.stop()
	# Nothing in the mine yet: the popup still opens, and the rounds left can be played.
	TSProfile.mine_bonus_at = TSProfile._now_unix()
	TSProfile.mine_bonus_played = 1
	_collect_mine()
	_check("an empty mine still offers the rounds left (%s)" % bonus.text, TSProfile.mine_stored() == 0 and (_mine["root"] as CanvasItem).visible and game.waiting and bonus.text.ends_with("2/3") and not (_mine["ad"] as Button).visible)
	mats = TSProfile.materials
	game.pos = 0.5
	game._press()
	game._miss()
	_check("and they pay", TSProfile.materials == mats + 1 and (_mine["body"] as Label).text == "+1 materials collected!")
	(_mine["done"] as Button).pressed.emit()
	_mine["again"] = 0
	_next_mine_round()
	_check("closed, no new round starts", not game.playing)

	# The reasons a build can't start.
	TSProfile.materials = 0
	_open_part(TSProfile.CAMP_TENT)
	_check("short of materials, the card says so", (_part["go"] as Button).disabled and (_part["go"] as Button).text.begins_with("Need"))
	TSProfile.materials = 10000
	var busy := {}
	for c in TSProfile.free_builders():
		busy[c] = true
	for c in busy:
		TSProfile.part_builds[100 + int(c)] = {"end": TSProfile._now_unix() + 999, "critter": int(c)}
	_fill_part_card()
	_check("with every critter busy, the card says so", (_part["go"] as Button).disabled and (_part["go"] as Button).text == "Every critter is busy")
	for c in busy:
		TSProfile.part_builds.erase(100 + int(c))
	TSUI.conceal(_part["root"])

	# Finish the first wave but its last step, and take that through a build.
	for p in TSProfile.CAMP_WAVES[0]:
		TSProfile.part_level[p] = TSProfile.PART_MAX_LEVEL
	TSProfile.part_level[TSProfile.CAMP_WELL] = TSProfile.PART_MAX_LEVEL - 1
	_world.refresh_parts()
	_build_through(TSProfile.CAMP_WELL)
	parts = _world._node_parts()
	_check("finishing a wave makes Camp Lv 2 and brings out the next five (%d)" % parts.size(), camp_label.text == "Camp Lv 2" and parts.size() == 5 and parts.has(TSProfile.CAMP_LOOKOUT) and parts.has(TSProfile.CAMP_MAILBOX))

	var keep_owned := TSProfile.critter_unlocked.duplicate()
	var keep_builds := TSProfile.part_builds.duplicate(true)
	_check_crew_jobs()
	TSProfile.critter_unlocked = keep_owned
	TSProfile.part_builds = keep_builds
	_world._sync_builders()

	# Finish the camp but the last step, then take that through a build.
	for p in TSProfile.PART_COUNT:
		if TSProfile.is_camp(p):
			TSProfile.part_level[p] = TSProfile.PART_MAX_LEVEL
	TSProfile.part_level[TSProfile.CAMP_STATUE] = TSProfile.PART_MAX_LEVEL - 1
	_world.refresh_parts()
	_build_through(TSProfile.CAMP_STATUE)
	_check("the last camp step opens the ship, and the badge follows it: Ship Lv 1", TSProfile.is_ship_open() and camp_label.text == "Ship Lv 1" and (camp_badge.get_node("ShipIcon") as Control).visible and not (camp_badge.get_node("CampIcon") as Control).visible)
	parts = _world._node_parts()
	var only_ship := not parts.is_empty()
	for p in parts:
		only_ship = only_ship and not TSProfile.is_camp(p)
	_check("finishing the camp brings out a node for every ship part, and leaves none on the camp (%d)" % parts.size(), only_ship and parts.size() == TSProfile.PART_COUNT - TSProfile.camp_spot_count())

	TSProfile.coin_count = 10
	_open_part(TSProfile.PART_ENGINE)
	_check("short of coins, the button offers Get Coins", (_part["go"] as Button).text.begins_with("Get Coins"))
	var level := TSProfile.part_level_of(TSProfile.PART_ENGINE)
	TSProfile.coin_count = 100000
	TSUI.conceal(_part["root"])
	_build_through(TSProfile.PART_ENGINE)
	_check("with coins again, the engine is fixed", TSProfile.part_level_of(TSProfile.PART_ENGINE) == level + 1)
	_check("a node's screen spot is somewhere real", _world.node_screen_position(TSProfile.PART_ENGINE).is_finite())
	var keep_ship := TSProfile.part_level.duplicate()
	for p in TSProfile.PART_COUNT:
		if not TSProfile.is_camp(p):
			TSProfile.part_level[p] = 1
	_refresh_camp_badge()
	_check("every ship part fixed makes Ship Lv 2", camp_label.text == "Ship Lv 2" and TSProfile.ship_level_progress() == 0.0)
	for p in TSProfile.PART_COUNT:
		if not TSProfile.is_camp(p):
			TSProfile.part_level[p] = TSProfile.PART_MAX_LEVEL
	_refresh_camp_badge()
	_check("every ship part at the top: the badge says Complete!", camp_label.text == "Complete!" and camp_bar.value == 1.0)
	TSProfile.part_level = keep_ship
	_refresh_camp_badge()

	# Every camp node, at every level, can be scrolled into the open part of
	# Home (clear of the top bar and the side tiles) at the opening zoom.
	var sw = _world
	var open: Rect2 = sw._area().grow(-sw.NODE_R - 6.0)
	var view: Vector2 = sw._view_size()
	var levels_were: Array = sw._levels.duplicate()
	var stuck: Array = []
	for i in sw.GROUND_NODES:
		for lvl in TSProfile.PART_MAX_LEVEL:
			sw._levels[i] = lvl
			var p: Vector2 = sw._node_world(i) * sw.ZOOM - sw._node_lift(i)
			var x_ok: bool = maxf(open.position.x - p.x, view.x - sw.W * sw.ZOOM) <= minf(open.end.x - p.x, 0.0)
			var y_ok: bool = maxf(open.position.y - p.y, view.y - sw.H * sw.ZOOM) <= minf(open.end.y - p.y, 0.0)
			if not (x_ok and y_ok):
				stuck.append("%s at level %d" % [TSProfile.PARTS[i]["name"], lvl])
	sw._levels = levels_were
	_check("every camp node can be scrolled into the open area, at every level %s" % [stuck], stuck.is_empty())

	# Pinch to zoom: two fingers spreading apart zoom in about their middle,
	# which stays over the same spot of the camp.
	var w = _world
	var origin: Vector2 = w.get_global_rect().position
	var mid: Vector2 = origin + w.size * 0.5
	var spot_before: Vector2 = (mid - origin - w._world.position) / w._zoom   # the world point under the middle
	var zoom_before: float = w._zoom
	var card_before: bool = _part["root"].visible
	var pinch := func(i: int, at: Vector2, pressed: bool, drag := false) -> void:
		var ev: InputEvent
		if drag:
			ev = InputEventScreenDrag.new()
		else:
			ev = InputEventScreenTouch.new()
			ev.pressed = pressed
		ev.index = i
		ev.position = at
		w._unhandled_input(ev)
	pinch.call(0, mid + Vector2(-60, 0), true)
	pinch.call(1, mid + Vector2(60, 0), true)
	pinch.call(0, mid + Vector2(-90, 0), false, true)
	pinch.call(1, mid + Vector2(90, 0), false, true)
	var spot_after: Vector2 = (mid - origin - w._world.position) / w._zoom
	_check("spreading two fingers zooms in (%.2f -> %.2f)" % [zoom_before, w._zoom], w._zoom > zoom_before * 1.3)
	_check("...about the point between them", spot_after.distance_to(spot_before) < 3.0)
	pinch.call(0, mid + Vector2(-400, 0), false, true)
	pinch.call(1, mid + Vector2(400, 0), false, true)
	_check("zooming in stops at %.1fx" % w.ZOOM_MAX, is_equal_approx(w._zoom, w.ZOOM_MAX))
	pinch.call(0, mid + Vector2(-2, 0), false, true)
	pinch.call(1, mid + Vector2(2, 0), false, true)
	_check("and zooming out stops before the ground runs short of the screen", w._zoom >= w.ZOOM_MIN and w._world.position.y >= w.size.y - w.H * w._zoom - 1.0)
	pinch.call(0, mid, false)
	pinch.call(1, mid, false)
	_check("lifting the fingers ends the pinch, and no part was tapped", w._touches.is_empty() and _part["root"].visible == card_before)

	# Left alone, Home drops to IDLE_FPS; a touch anywhere brings back the full rate.
	w._velocity = Vector2.ZERO
	w._glide_to = null
	w._awake_until = w._t + 0.2
	await get_tree().create_timer(0.6).timeout
	_check("idle, Home runs at %d fps" % w.IDLE_FPS, Engine.max_fps == w.IDLE_FPS)
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	tap.position = Vector2(10, 10)
	Input.parse_input_event(tap)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("a touch brings back the full rate", Engine.max_fps == 0)
	w.queue_free()
	await get_tree().process_frame
	_check("and leaving Home lifts the cap", Engine.max_fps == 0)

	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)



## Building comes first: with a few critters at camp jobs, the one that starts a
## build leaves its job for the build, and takes a job again once it's done.
func _check_crew_jobs() -> void:
	for c in 8:
		TSProfile.critter_unlocked[c] = true
	TSProfile.part_builds.clear()
	_world._sync_builders()
	var at_jobs := func() -> Array:
		var out: Array = []
		for entry: Dictionary in _world._crew:
			if str(entry["job"]) != "stage":
				out.append(int(entry.get("who", -1)))
		return out
	var before: Array = at_jobs.call()
	var who := int(TSProfile.free_builders()[0])
	TSProfile.part_builds[TSProfile.CAMP_TENT] = {"end": TSProfile._now_unix() + 600, "critter": who}
	_world._sync_builders()
	var during: Array = at_jobs.call()
	_check("a critter that starts a build leaves its camp job for it (%d at jobs, then %d)" % [before.size(), during.size()], before.has(who) and before.size() >= 3 and not during.has(who) and during.size() == before.size() - 1)
	TSProfile.part_builds.clear()
	_world._sync_builders()
	_check("and takes a camp job again once the build is done", (at_jobs.call() as Array).has(who))
	# Finished buildings are camp jobs of their own, handed out first.
	var spots := func() -> Array:
		var out: Array = []
		for entry: Dictionary in _world._crew:
			if str(entry["job"]).begins_with("spot") and entry.has("kind"):
				out.append(int(str(entry["job"]).substr(4)))
		return out
	var worked: Array = spots.call()
	var first_wave := TSProfile.CAMP_WAVES[0].filter(func(p: int) -> bool: return _world.SPOT_JOBS.has(p))
	_check("every finished camp building has a critter at work there (%s)" % str(worked), first_wave.all(func(p: int) -> bool: return worked.has(p)) and not worked.has(TSProfile.CAMP_LOOKOUT))
	_check("each building's job suits it (the tent's critter naps, the garden's waters)", _world._spot_kind("spot%d" % TSProfile.CAMP_TENT) != _world._spot_kind("spot%d" % TSProfile.CAMP_GARDEN))
	var crew_size: int = (at_jobs.call() as Array).size()
	var keep_lookout := int(TSProfile.part_level[TSProfile.CAMP_LOOKOUT])
	TSProfile.part_level[TSProfile.CAMP_LOOKOUT] = TSProfile.PART_MAX_LEVEL
	_world.refresh_parts()
	_world._sync_builders()
	_check("a building just finished takes a critter from an everyday job", (spots.call() as Array).has(TSProfile.CAMP_LOOKOUT) and (at_jobs.call() as Array).size() == crew_size)
	TSProfile.part_level[TSProfile.CAMP_LOOKOUT] = keep_lookout
	_world.refresh_parts()
