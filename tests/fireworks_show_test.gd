# The Fireworks Show (TSFireworksShow, TSFireworksGame): swipes link one
# colour, three or more go off when let go, the show always ends by itself, the
# Ace can always be won, stars pay 1,000 coins each, a show after level 25 and every 20 after.
# Run with:
#   Godot.exe --path . res://tests/fireworks_show_test.tscn
# `-- bot` prints how three bots of different skill do.
extends Node

const STEP := 1.0 / 60.0
var _failures := 0
var _done := []


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _new_game(seed_value: int) -> TSFireworksGame:
	var g := TSFireworksGame.new()
	g.sound = false
	g.set_process(false)
	g.finished.connect(func(p: int, t: int) -> void: _done.append([p, t]))
	add_child(g)
	g.set_process(false)
	g.begin(seed_value)
	return g


func _ready() -> void:
	TSProfile.use_test_profile(20)
	if OS.get_cmdline_user_args().has("bot"):
		for who: Array in [["slow", 420.0, 0.9], ["casual", 750.0, 0.5], ["good", 1200.0, 0.3], ["expert", 1900.0, 0.12]]:
			var stars := [0, 0, 0, 0, 0, 0]
			var share := 0.0
			for k in 60:
				var r := _bot(k, who[1], who[2])
				stars[TSFireworksShow.stars_for(r[0], r[1])] += 1
				share += float(r[0]) / r[1] / 60.0
			print("BOT %s: %d%% set off, stars 0/1/2/3/ace: %d %d %d %d %d" % [who[0], roundi(share * 100.0), stars[0], stars[1], stars[2], stars[3], stars[5]])
	_test_waves()
	_test_swipe()
	_test_end()
	_test_stars()
	_test_day()
	print("ALL PASSED" if _failures == 0 else "%d failure(s)" % _failures)
	get_tree().quit(_failures)


func _test_waves() -> void:
	var fair := true
	var clear := true
	var inside := true
	for k in 40:
		var g := _new_game(k)
		var groups := {}
		for s in g.shells:
			inside = inside and g.sky.has_point(s["at"]) or g.sky.end.x == (s["at"] as Vector2).x
			for o in g.shells:
				if o != s and absf(float(o["go"]) - float(s["go"])) < 3.0 and (s["at"] as Vector2).distance_to(o["at"]) < TSFireworksGame.R * 2.0:
					clear = false
		for w: Array in TSFireworksGame.WAVES:
			fair = fair and (w[1] as Array).all(func(n: int) -> bool: return n >= TSFireworksGame.MIN_LINK)
			fair = fair and float(w[0]) + TSFireworksGame.RISE + TSFireworksGame.HANG <= TSFireworksGame.SECONDS
		g.free()
	_check("every group can be linked, and has its whole time before the end", fair)
	_check("they hang inside the sky", inside)
	_check("none hangs on top of another", clear)


func _until(g: TSFireworksGame, t: float) -> void:
	while g.time < t and g.playing:
		g.step(STEP)


func _up(g: TSFireworksGame) -> Array:
	return g.shells.filter(func(s: Dictionary) -> bool: return str(s["state"]) == "hang")


func _test_swipe() -> void:
	var g := _new_game(3)
	_until(g, 2.4)
	var up := _up(g)
	_check("the first wave is three of one colour", up.size() == 3 and up.all(func(s: Dictionary) -> bool: return s["colour"] == up[0]["colour"]))
	g.press(up[0]["pos"])
	g.drag(up[1]["pos"])
	_check("a swipe links them", g.linked.size() >= 2)
	var two := g.linked.duplicate()
	if two.size() == 2:
		g.release()
		_check("two don't go off", g.popped == 0 and two.all(func(s: Dictionary) -> bool: return str(s["state"]) == "hang"))
	g.press(up[0]["pos"])
	g.drag(up[1]["pos"])
	g.drag(up[2]["pos"])
	# Another colour on the way doesn't join, and doesn't break the line.
	g.shells[5]["state"] = "hang"
	g.shells[5]["colour"] = (int(up[0]["colour"]) + 1) % 5
	g.shells[5]["pos"] = Vector2(5000, 5000)
	g.drag(Vector2(5000, 5000))
	_check("another colour is passed over", g.linked.size() == 3 and str(g.shells[5]["state"]) == "hang")
	g.release()
	_until(g, g.time + 0.5)
	_check("three go off", g.popped == 3)
	g.free()


func _test_end() -> void:
	_done.clear()
	var g := _new_game(5)
	_until(g, 60.0)
	_check("left alone, it ends by itself with nothing set off", _done == [[0, g.total]] and g.time <= TSFireworksGame.SECONDS + 0.1)
	g.free()
	# Every group linked as soon as it hangs: the Ace.
	var aces := 0
	for k in 20:
		var r := _bot(k, 1.0e9, 0.0)
		if r[0] == r[1]:
			aces += 1
	_check("the Ace can be won every time (%d of 20)" % aces, aces == 20)
	# Still holding a line as the time runs out: it counts.
	_done.clear()
	g = _new_game(7)
	_until(g, 27.0)
	var of: Array = _up(g).filter(func(s: Dictionary) -> bool: return s["colour"] == _up(g)[0]["colour"])
	g.press(of[0]["pos"])
	for s in of:
		g.drag(s["pos"])
	_until(g, 60.0)
	_check("a line held at the end goes off", _done.size() == 1 and _done[0][0] >= 3)
	g.free()


## Plays a show: waits `react` before each line, then moves at `speed` pixels a
## second through every one of the colour with the most up.
func _bot(seed_value: int, speed: float, react: float) -> Array:
	var g := _new_game(seed_value)
	_done.clear()
	var finger := g.sky.get_center()
	while g.playing:
		var by := {}
		for s in _up(g):
			by[s["colour"]] = by.get(s["colour"], []) + [s]
		var pick: Array = []
		for c in by:
			var coming := g.shells.any(func(s: Dictionary) -> bool: return s["colour"] == c and (str(s["state"]) == "rise" or str(s["state"]) == "wait" and float(s["go"]) < g.time + 0.5))
			if by[c].size() >= 3 and not coming and by[c].size() > pick.size():
				pick = by[c]
		if pick.is_empty():
			g.step(STEP)
			continue
		_until(g, g.time + react)
		var left := pick.duplicate()
		var first := true
		while not left.is_empty() and g.playing:
			left.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return finger.distance_to(a["pos"]) < finger.distance_to(b["pos"]))
			var s: Dictionary = left.pop_front()
			if str(s["state"]) != "hang":
				continue
			while finger.distance_to(s["pos"]) > 4.0 and g.playing and speed < 1.0e8:
				finger = finger.move_toward(s["pos"], speed * STEP)
				g.step(STEP)
				if not first:
					g.drag(finger)
			finger = s["pos"]
			if first:
				g.press(finger)
				first = false
			else:
				g.drag(finger)
		g.release()
		g.step(STEP)
	var out: Array = _done[0] if not _done.is_empty() else [0, 1]
	g.free()
	return out


func _test_stars() -> void:
	var n := 56
	_check("stars at their thresholds", TSFireworksShow.stars_for(0, n) == 0 and TSFireworksShow.stars_for(TSFireworksShow.needed(1, n), n) == 1
		and TSFireworksShow.stars_for(TSFireworksShow.needed(2, n), n) == 2 and TSFireworksShow.stars_for(TSFireworksShow.needed(3, n), n) == 3
		and TSFireworksShow.stars_for(TSFireworksShow.needed(3, n) - 1, n) == 2 and TSFireworksShow.stars_for(n - 1, n) == 3)
	_check("the Ace is two more", TSFireworksShow.stars_for(n, n) == 5)
	var before: int = TSProfile.coin_count
	TSFireworksShow.pay(3)
	_check("three stars pay 3,000 coins", TSProfile.coin_count == before + 3000)
	TSFireworksShow.pay(5)
	_check("an Ace pays 5,000", TSProfile.coin_count == before + 8000 and TSFireworksShow.best == 5)


func _test_day() -> void:
	TSFireworksShow.done_through = 0
	TSFireworksShow.first_done = false
	TSProfile.last_level = 25   # 24 levels behind: none yet
	TSClock.offset = float(Time.get_unix_time_from_datetime_string("2027-01-03T12:00:00")) - Time.get_unix_time_from_system()
	_check("none before level 25", TSFireworksShow.due() < 0)
	TSProfile.last_level = 44
	TSClock.offset = float(Time.get_unix_time_from_datetime_string("2026-12-12T12:00:00")) - Time.get_unix_time_from_system()
	_check("not in the Christmas season", not TSFireworksShow.is_live() and not TSFireworksShow.start())
	TSClock.offset = float(Time.get_unix_time_from_datetime_string("2027-01-03T12:00:00")) - Time.get_unix_time_from_system()
	_check("after level 25 in the New Year season", TSFireworksShow.is_live() and TSFireworksShow.due() == 25)
	_check("the first on the Home tile, not on PLAY", TSFireworksShow.tile_due() and TSFireworksShow.due_on_play() < 0)
	_check("played once", TSFireworksShow.start() and not TSFireworksShow.start() and TSFireworksShow.due() < 0 and not TSFireworksShow.tile_due())
	TSProfile.last_level = 46
	_check("left unfinished, the next one is a tile again", TSFireworksShow.due() == 45 and TSFireworksShow.tile_due())
	TSFireworksShow.start()
	TSFireworksShow.first_done = true   # finished (the screen sets it)
	var saved := TSFireworksShow.to_save()
	TSFireworksShow.from_save({})
	TSFireworksShow.from_save(saved)
	_check("kept in the save", TSFireworksShow.due() < 0 and TSFireworksShow.first_done)
	TSProfile.last_level = 65
	_check("not before the next twenty levels", TSFireworksShow.due() < 0)
	TSProfile.last_level = 66
	_check("the rest on PLAY, never the tile", TSFireworksShow.due_on_play() == 65 and not TSFireworksShow.tile_due())
	TSProfile.last_level = 120
	_check("skipped ones don't pile up", TSFireworksShow.start() and TSFireworksShow.due() < 0 and TSFireworksShow.done_through == 105)
	_check("slots after 25, 45, 65", TSFireworksShow.is_slot(25) and TSFireworksShow.is_slot(45) and TSFireworksShow.is_slot(165) and not TSFireworksShow.is_slot(40) and not TSFireworksShow.is_slot(5))


