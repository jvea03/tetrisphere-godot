# Each season's own daily and bonus game (TSDailyGame, TSBonusGame): New Year
# has the Dance-Off and the Fireworks Show, Valentine's has Cupid's Arrow and
# Candy Heart Catch; what a player has done is kept game by game; and both of
# Valentine's games can be played, finished and won outright.
#   Godot --headless --path . res://tests/season_games_test.tscn
extends Node

const STEP := 1.0 / 60.0
var _failures := 0


func _check(what: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures += 1


func _at(date: String) -> void:
	TSClock.offset = float(Time.get_unix_time_from_datetime_string(date + "T18:00:00")) - Time.get_unix_time_from_system()


func _ready() -> void:
	TSProfile.use_test_profile(50)
	_seasons()
	_kept()
	_arrows()
	_catch()
	_hats()
	_clovers()
	_stack()
	_sort()
	_hops()
	_loops()
	await _screens()
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(1 if _failures else 0)


func _seasons() -> void:
	for row: Array in [["2026-12-10", "", ""], ["2027-01-10", "dance_off", "fireworks"], ["2027-02-10", "cupids_arrow", "candy_catch"], ["2027-03-01", "hat_trick", "four_leaf"], ["2027-03-30", "egg_stack", "basket_rush"], ["2027-04-27", "frog_hop", "butterfly_loop"], ["2027-05-25", "", ""], ["2028-01-05", "dance_off", "fireworks"]]:
		_at(row[0])
		_check("%s: %s / %s" % row, TSDailyGame.kind() == row[1] and TSBonusGame.kind() == row[2])
		_check("  and Home's tiles go with it", TSDailyGame.tile_due() == (row[1] != "") and TSBonusGame.is_live() == (row[2] != ""))
	for games in [TSDailyGame.GAMES, TSBonusGame.GAMES]:
		for k: String in games:
			_check("%s has its scene" % k, ResourceLoader.exists(str(games[k]["scene"])))


func _kept() -> void:
	TSBonusGame.from_save({}, {"done": 45, "first": true, "best": 5})   # a 1.4.3 save
	_at("2027-01-10")
	_check("a save from before keeps its Fireworks Shows", TSBonusGame.first_done() and TSBonusGame.due() < 0)
	_at("2027-02-10")
	_check("the new season's game starts fresh, on Home's tile", TSBonusGame.due() == 45 and TSBonusGame.tile_due() and TSBonusGame.due_on_play() < 0)
	TSBonusGame.start("candy_catch")
	TSBonusGame.finish()
	TSBonusGame.pay(3)
	var saved := TSBonusGame.to_save().duplicate(true)
	TSBonusGame.from_save({})
	TSBonusGame.from_save(saved, {"done": 5, "first": false, "best": 0})
	_check("both are kept, and the old entry doesn't come back", TSBonusGame.due() < 0 and int(TSBonusGame.record("candy_catch")["best"]) == 3 and int(TSBonusGame.record("fireworks")["done"]) == 45)
	# A game still going as its season ends is paid as what it was.
	TSProfile.last_level = 66
	TSDailyGame.from_save({})
	TSBonusGame.start("candy_catch")
	TSDailyGame.start("cupids_arrow")
	_at("2027-03-01")
	_check("the old season's can no longer be started", not TSBonusGame.start("candy_catch") and not TSDailyGame.start("cupids_arrow"))
	var coins := TSProfile.coin_count
	TSBonusGame.finish()
	TSBonusGame.pay(4)
	TSDailyGame.pay(7)
	_check("one still going as the season ends is paid, to its own record", TSProfile.coin_count == coins + 4700 and int(TSBonusGame.record("candy_catch")["best"]) == 4 and int(TSDailyGame.best["cupids_arrow"]) == 7)
	TSProfile.last_level = 50


# -- Cupid's Arrow ------------------------------------------------------------------

func _field() -> TSCupidsArrowGame:
	var g := TSCupidsArrowGame.new()
	g.size = Vector2(672, 1000)
	add_child(g)
	g.set_process(false)
	return g


## Where an arrow loosed now would meet heart `h`, or ZERO if a cloud is in the way.
func _lead(g: TSCupidsArrowGame, h: Dictionary) -> Vector2:
	var p: Vector2 = h["p"]
	var at := p
	for i in 6:
		at = Vector2(p.x + float(h["v"]) * (at.distance_to(g.bow()) - 30.0) / TSCupidsArrowGame.SPEED, p.y)
	if at.x < 20.0 or at.x > g.size.x - 20.0:
		return Vector2.ZERO
	for c: Dictionary in g.clouds:
		if Geometry2D.get_closest_point_to_segment(c["p"], g.bow(), at).distance_to(c["p"]) < float(c["r"]) + 24.0:
			return Vector2.ZERO
	return at


func _arrows() -> void:
	var perfect := 0
	for k in 20:
		var g := _field()
		var ended: Array = []
		g.finished.connect(func(n: int) -> void: ended.append(n))
		g.begin(k)
		for i in 60 * 120:
			if not g.playing:
				break
			if g.can_shoot():
				for h: Dictionary in g.hearts:
					var at := _lead(g, h)
					if at != Vector2.ZERO:
						g.aim_at(at)
						g.loose()
						break
			g.step(STEP)
		if ended == [TSDailyGame.TRIES]:
			perfect += 1
		g.free()
	_check("a good archer can hit with every arrow (%d of 20)" % perfect, perfect == 20)
	var g := _field()
	var ended: Array = []
	var shots: Array = []
	g.finished.connect(func(n: int) -> void: ended.append(n))
	g.shot.connect(func(n: int, hit: bool) -> void: shots.append([n, hit]))
	g.begin(1)
	for i in 600:
		g.step(STEP)
	_check("it waits for the player: no clock", g.playing and g.spent == 0)
	g.aim_at(Vector2(0, 5000))
	_check("the bow never points at the ground", g.aim.y < -0.2)
	g.loose()
	g.loose()
	_check("one arrow at a time", g.spent == 1)
	for i in 60 * 60:
		if g.can_shoot():
			g.aim_at(Vector2(-3000, g.bow().y - 10))
			g.loose()
		g.step(STEP)
	_check("ten arrows end it, hit or not, each told once", ended.size() == 1 and shots.size() == TSDailyGame.TRIES and ended[0] == shots.filter(func(s: Array) -> bool: return s[1]).size())
	g.free()


# -- Candy Heart Catch ----------------------------------------------------------------

func _rain(seed_value: int) -> TSCandyCatchGame:
	var g := TSCandyCatchGame.new()
	g.sound = false
	add_child(g)
	g.set_process(false)
	g.begin(seed_value)
	return g


func _catch() -> void:
	var aces := 0
	var least := 1000
	var most := 0
	var inside := true
	var cracked := 0
	for k in 40:
		var g := _rain(k)
		var ended: Array = []
		g.finished.connect(func(n: int, t: int) -> void: ended.append([n, t]))
		least = mini(least, g.total)
		most = maxi(most, g.total)
		for c: Dictionary in g.candies:
			inside = inside and float(c["x"]) > g.sky.position.x and float(c["x"]) < g.sky.end.x
			cracked += 1 if c["bad"] else 0
		while g.playing:   # always on the way to the next sweet one, no faster than a finger easily goes
			var next := {}
			for c: Dictionary in g.candies:
				if not c["bad"] and float(c["land"]) > g.time and (next.is_empty() or float(c["land"]) < float(next["land"])):
					next = c
			if not next.is_empty():
				g.move_to(move_toward(g.basket, next["x"], 900.0 * STEP))
			g.step(STEP)
		if ended.size() == 1 and ended[0][0] == ended[0][1]:
			aces += 1
		g.free()
	print("      %d to %d candies, %.1f cracked a game" % [least, most, cracked / 40.0])
	_check("the Ace can be won every time (%d of 40)" % aces, aces == 40)
	_check("every candy falls on the screen, some of them cracked", inside and cracked > 40)
	var g := _rain(3)
	g.move_to(-1000.0)
	while g.playing:
		g.step(STEP)
	_check("left alone it ends by itself in 30 seconds, for no Ace", g.time < TSCandyCatchGame.SECONDS + 0.1 and g.popped < g.total)
	g.free()
	g = _rain(4)
	for c: Dictionary in g.candies:
		c["bad"] = false
	g.candies[0]["bad"] = true
	g.move_to(g.candies[0]["x"])
	while g.time < float(g.candies[0]["land"]) + 0.05:
		g.step(STEP)
	_check("a cracked one makes the basket wobble and counts for nothing", g._wobble > 0.0 and g.popped == 0)
	g.free()


# -- Hat Trick -----------------------------------------------------------------------

func _table() -> TSHatTrickGame:
	var g := TSHatTrickGame.new()
	g.size = Vector2(672, 1000)
	add_child(g)
	g.set_process(false)
	return g


func _hats() -> void:
	var perfect := 0
	var fair := true
	var moved := 0
	for k in 20:
		var g := _table()
		var ended: Array = []
		g.finished.connect(func(n: int) -> void: ended.append(n))
		g.begin(k)
		var going := Vector2.ZERO      # how far it moved last frame, as an eye expects it to go on
		var eye := Vector2.ZERO        # follows the hat it saw the clover under, by where hats are and nothing else
		for i in 60 * 120:
			if not g.playing:
				break
			if g.state == TSHatTrickGame.SHOW:
				eye = g.hat_at(g.under)
				going = Vector2.ZERO
				g.pick(0)              # a tap too soon does nothing
			else:
				var guess := eye + going
				var near := guess + Vector2(9999, 0)
				for h in g.hats:
					if g.hat_at(h).distance_to(guess) < near.distance_to(guess):
						near = g.hat_at(h)
				going = near - eye
				eye = near
			if g.state == TSHatTrickGame.PICK:
				var places := g.spot.duplicate()
				places.sort()
				fair = fair and places == range(g.hats)
				moved += 1 if g.spot[g.under] != g.under else 0
				g.pick(g._place_near(eye - Vector2(0, 50)))
			g.step(STEP)
		if ended == [TSDailyGame.TRIES]:
			perfect += 1
		g.free()
	_check("a sharp eye finds it every time (%d of 20)" % perfect, perfect == 20)
	_check("every hat keeps a place of its own", fair)
	_check("and the clover does move about (%d of 200)" % moved, moved > 100)
	var g := _table()
	var shots: Array = []
	g.shot.connect(func(n: int, hit: bool) -> void: shots.append([n, hit]))
	g.begin(2)
	while g.playing:
		if g.state == TSHatTrickGame.PICK:
			g.pick((g.spot[g.under] + 1) % g.hats)
			g.pick(g.spot[g.under])   # no second go
		g.step(STEP)
	_check("ten wrong picks end it with none, no second go", shots.size() == TSDailyGame.TRIES and g.rounds == 0)
	g.free()


# -- Four-Leaf Frenzy --------------------------------------------------------------------

func _meadow(seed_value: int) -> TSFourLeafGame:
	var g := TSFourLeafGame.new()
	g.sound = false
	add_child(g)
	g.set_process(false)
	g.begin(seed_value)
	return g


func _clovers() -> void:
	var aces := 0
	var least := 1000
	var most := 0
	var apart := true
	var whole := true
	for k in 40:
		var g := _meadow(k)
		least = mini(least, g.total)
		most = maxi(most, g.total)
		for c: Dictionary in g.clovers:
			whole = whole and (not c["four"] or float(c["end"]) < TSFourLeafGame.SECONDS) and g.sky.has_point(c["at"])
			for o: Dictionary in g.clovers:
				if not is_same(o, c) and float(o["go"]) < float(c["end"]) and float(c["go"]) < float(o["end"]):
					apart = apart and (o["at"] as Vector2).distance_to(c["at"]) > g.radius() * 1.9
		var wait := 0.0
		while g.playing:               # one tap every 0.45 s, on the one that has been up longest
			wait -= STEP
			if wait <= 0.0:
				for c: Dictionary in g.clovers:
					if c["four"] and str(c["state"]) == "up" and g.time > float(c["go"]) + 0.4:
						g.press(c["at"])
						wait = 0.45
						break
			g.step(STEP)
		if g.popped == g.total:
			aces += 1
		g.free()
	print("      %d to %d four-leaf clovers" % [least, most])
	_check("the Ace can be won every time (%d of 40)" % aces, aces == 40)
	_check("each four-leaf has its whole time, in the meadow", whole)
	_check("no two overlap", apart)
	var g := _meadow(1)
	while g.time < 5.0:
		g.step(STEP)
	for c: Dictionary in g.clovers:
		if str(c["state"]) == "up":
			c["four"] = false
			g.press(c["at"])
			break
	_check("a three-leaf counts for nothing, and holds the next pick up", g.popped == 0 and g._oops > 0.0)
	g.free()


# -- Egg Stack -----------------------------------------------------------------------

func _stump() -> TSEggStackGame:
	var g := TSEggStackGame.new()
	g.size = Vector2(672, 1000)
	add_child(g)
	g.set_process(false)
	return g


func _stack() -> void:
	var perfect := 0
	var upright := true
	for k in 20:
		var g := _stump()
		var ended: Array = []
		g.finished.connect(func(n: int) -> void: ended.append(n))
		g.begin(k)
		for i in 60 * 120:
			if not g.playing:
				break
			# A good player, not a perfect one: up to 0.05 s early or late.
			if g.state == TSEggStackGame.SWING and absf(g.drop_x - g.top_x()) < TSEggStackGame.pace(g.spent) * 0.05:
				g.let_go()
			g.step(STEP)
		for x in g.tower:
			upright = upright and absf(x) <= TSEggStackGame.LEAN
		if ended == [TSDailyGame.TRIES]:
			perfect += 1
		g.free()
	_check("good timing stacks all ten (%d of 20)" % perfect, perfect == 20)
	_check("the tower never leans out of reach", upright and TSEggStackGame.LEAN < _reach_of(540.0))
	var g := _stump()
	var shots: Array = []
	g.shot.connect(func(n: int, hit: bool) -> void: shots.append([n, hit]))
	g.begin(1)
	for i in 1200:
		g.step(STEP)
	_check("it waits for the player: no clock", g.playing and g.spent == 0)
	while g.playing:
		if g.state == TSEggStackGame.SWING and absf(g.drop_x - g.top_x()) > 120.0:
			g.let_go()
			g.let_go()                 # one egg at a time
		g.step(STEP)
	_check("ten misses end it with none", shots.size() == TSDailyGame.TRIES and g.rounds == 0 and g.tower.is_empty())
	g.free()


func _reach_of(wide: float) -> float:
	var g := TSEggStackGame.new()
	g.size = Vector2(wide, 1000)
	var r := g.reach()
	g.free()
	return r


# -- Basket Rush ------------------------------------------------------------------------

func _road(seed_value: int) -> TSBasketRushGame:
	var g := TSBasketRushGame.new()
	g.sound = false
	add_child(g)
	g.set_process(false)
	g.begin(seed_value)
	return g


func _sort() -> void:
	var aces := 0
	var least := 1000
	var most := 0
	var hushed := true
	var close := 10.0
	for k in 40:
		var g := _road(k)
		least = mini(least, g.total)
		most = maxi(most, g.total)
		for i in g.eggs.size():
			var land := float(g.eggs[i]["land"])
			hushed = hushed and land < TSBasketRushGame.SECONDS - 0.2
			for s: float in TSBasketRushGame.SWAPS:
				hushed = hushed and (land <= s - 0.1 or land >= s + TSBasketRushGame.HUSH - 0.01)
			if i > 0:
				close = minf(close, land - float(g.eggs[i - 1]["land"]))
		var wait := 0.0
		while g.playing:               # a tap every 0.42 s at the quickest, once an egg is halfway down
			wait -= STEP
			var e := g.front()
			if wait <= 0.0 and g._slide <= 0.0 and not e.is_empty() and g._along(e) > 0.5:
				g.send(g.side_of(e["c"]))
				wait = 0.42
			g.step(STEP)
		if g.popped == g.total:
			aces += 1
		g.free()
	print("      %d to %d eggs, never closer than %.2f s" % [least, most, close])
	_check("the Ace can be won every time (%d of 40)" % aces, aces == 40)
	_check("no egg is due while the baskets change sides, or too late to sort", hushed)
	_check("and none come too close together", close > 0.4)
	var g := _road(5)
	while g.playing:                   # always the wrong basket
		var e := g.front()
		if not e.is_empty():
			g.send(1 - g.side_of(e["c"]))
		g.step(STEP)
	_check("the wrong basket counts for nothing", g.popped == 0)
	g.free()
	g = _road(6)
	while g.time < float(TSBasketRushGame.SWAPS[0]) - 0.02:
		g.step(STEP)
	var before := g.side_of(0)
	_check("the baskets shake first", g.warning())
	g.step(STEP * 3)
	_check("then change sides", g.side_of(0) == 1 - before)
	g.free()
	g = _road(7)
	while g.time < float(TSBasketRushGame.SWAPS[0]) - 0.03:
		g.step(STEP)
	for e: Dictionary in g.eggs:       # one sent as they start to change over
		if str(e["state"]) == "roll":
			g.send(g.side_of(e["c"]))
			g.step(0.1)
			_check("an egg sent just before still goes to its own basket", e["to"] == e["c"] and g.popped == 1)
			break
	g.free()


# -- Frog Hop ------------------------------------------------------------------------

func _river(wide: float) -> TSFrogHopGame:
	var g := TSFrogHopGame.new()
	g.size = Vector2(wide, 1000)
	add_child(g)
	g.set_process(false)
	return g


func _hops() -> void:
	var perfect := 0
	var seen := true
	for k in 20:
		var g := _river(672.0 if k % 2 == 0 else 492.0)
		var ended: Array = []
		g.finished.connect(func(n: int) -> void: ended.append(n))
		g.begin(k)
		for i in 60 * 120:
			if not g.playing:
				break
			if g.state == TSFrogHopGame.READY:
				seen = seen and g.size.x * 0.2 + g.gap() + TSFrogHopGame.pad_half(g.spent) < g.size.x
				g.hold()
			# A good player, not a perfect one: lets go up to 0.06 s early.
			elif g.state == TSFrogHopGame.WINDING and g.leap > g.gap() - TSFrogHopGame.wind(g.spent) * 0.06:
				g.let_go()
			g.step(STEP)
		if ended == [TSDailyGame.TRIES]:
			perfect += 1
		g.free()
	_check("good timing lands all ten (%d of 20)" % perfect, perfect == 20)
	_check("the next pad is always on the screen", seen)
	var g := _river(672.0)
	var shots: Array = []
	g.shot.connect(func(n: int, hit: bool) -> void: shots.append([n, hit]))
	g.begin(1)
	g.hold()
	var low := 9999.0
	for i in 1200:
		g.step(STEP)
		if i > 200:
			low = minf(low, g.leap)
	_check("held on, it winds down and up again, and waits", g.playing and g.spent == 0 and low < 80.0)
	while g.playing:
		g.hold()
		g.let_go()                     # far too short
		g.step(STEP)
	_check("ten splashes end it with none, on the last pad", shots.size() == TSDailyGame.TRIES and g.rounds == 0 and g.here == TSDailyGame.TRIES)
	g.free()


# -- Butterfly Loop ----------------------------------------------------------------------

func _clearing(seed_value: int) -> TSButterflyLoopGame:
	var g := TSButterflyLoopGame.new()
	g.sound = false
	add_child(g)
	g.set_process(false)
	g.begin(seed_value)
	return g


func _loops() -> void:
	var aces := 0
	var least := 1000
	var most := 0
	var bees := 0
	for k in 40:
		var g := _clearing(k)
		least = mini(least, g.total)
		most = maxi(most, g.total)
		bees += g.flies.filter(func(f: Dictionary) -> bool: return f["bee"]).size()
		var rest := 0.0
		var mid := Vector2.ZERO
		var a := -1.0
		while g.playing:               # a ring takes 0.7 s to draw, and 0.4 s to get to the next bunch
			if a >= 0.0:
				a += STEP / 0.7
				g.draw_on(mid + Vector2.from_angle(TAU * a) * (g.room() + Vector2(30, 26)))
				if a >= 1.04:
					g.end_line()
					a = -1.0
					rest = 0.4
			else:
				rest -= STEP
				if rest <= 0.0:
					for f: Dictionary in g.flies:
						if not f["bee"] and str(f["state"]) == "up" and g.time > float(f["go"]) + TSButterflyLoopGame.FLY_IN:
							mid = f["mid"]
							a = 0.0
							g.start_line(mid + Vector2(g.room().x + 30.0, 0))
							break
			g.step(STEP)
		if g.popped == g.total:
			aces += 1
		g.free()
	print("      %d to %d butterflies, %.1f bees a game" % [least, most, bees / 40.0])
	_check("the Ace can be won every time (%d of 40)" % aces, aces == 40)
	_check("there are bees to mind", bees > 80)
	var g := _clearing(1)
	while g.time < 1.5:
		g.step(STEP)
	var f: Dictionary = g.flies[0]
	_circle_round(g, f["mid"], 12.0)
	_check("a scribble is no ring", g.popped == 0)
	g.start_line(Vector2(50, 70))
	g.draw_on(Vector2(600, 90))
	g.end_line()
	_check("nor is a line", g.popped == 0)
	f["bee"] = true
	_circle_round(g, f["mid"], 150.0)
	_check("a ring with a bee in it catches none", g.popped == 0 and not g._ring_good)
	f["bee"] = false
	_circle_round(g, f["mid"], 150.0)
	_check("without, it catches the whole bunch", g.popped >= 2)
	g.free()


func _circle_round(g: TSButterflyLoopGame, mid: Vector2, r: float) -> void:
	g.start_line(mid + Vector2(r, 0))
	for i in 33:
		g.draw_on(mid + Vector2.from_angle(TAU * i / 32.0) * r)
	g.end_line()


# -- the screens ------------------------------------------------------------------------

func _screens() -> void:
	_at("2027-02-12")
	TSBonusGame.records = {}
	TSDailyGame.from_save({})
	var home: Control = load("res://scenes/home.tscn").instantiate()
	add_child(home)
	await get_tree().process_frame
	_check("both are on Home", home.bonus_btn.visible and home.daily_game_btn.visible)
	home.queue_free()
	await get_tree().process_frame
	_at("2027-02-12")
	var s: Control = load("res://scenes/cupids_arrow.tscn").instantiate()
	add_child(s)
	await get_tree().process_frame
	var coins := TSProfile.coin_count
	s._on_start()
	_check("a round starts, one spent", s.game.playing and TSDailyGame.left() == 1)
	s.game.set_process(false)
	s.game.rounds = 10
	s.game.playing = false
	s.game.finished.emit(10)
	_check("all ten pay 1,500", TSProfile.coin_count == coins + 1500)
	await get_tree().create_timer(1.6).timeout
	_check("then the result", s._result.has("root") and s._result["root"].visible)
	s.queue_free()
	await get_tree().process_frame
	_at("2027-02-12")   # the network has set the clock right by now
	s = load("res://scenes/candy_catch.tscn").instantiate()
	add_child(s)
	await get_tree().process_frame
	await get_tree().process_frame
	coins = TSProfile.coin_count
	s._on_start()
	_check("the candy rain starts", s.game.playing and TSBonusGame.due() < 0)
	s.game.popped = s.game.total
	s.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("leaving in the middle pays the stars so far, once", TSProfile.coin_count == coins + 5000)
