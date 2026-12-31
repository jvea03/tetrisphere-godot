# Every season's daily and bonus game played by finger, as a phone sends it: the
# start button tapped, the game's own taps, holds and drags, its result card.
# On a usual phone, a tall one and a tablet, in the three languages; everything
# has to fit. With OUT=<folder> it saves pictures too (one size: --resolution,
# and `-- shots es`).
#   Godot --headless --path . res://tests/season_touch_test.tscn
extends Node

const SIZES := [Vector2i(720, 1280), Vector2i(540, 1200), Vector2i(960, 1280)]
const DATES := ["2027-01-10", "2027-02-10", "2027-03-01", "2027-03-30", "2027-04-27"]
var _failures := 0
var _shots := false
var _at_size := ""


func _check(what: String, ok: bool) -> void:
	if not ok or not what.begins_with("  "):
		print("%s  %s" % ["PASS" if ok else "FAIL", what if ok else "%s (%s)" % [what.strip_edges(), _at_size]])
	if not ok:
		_failures += 1


func _date(d: String) -> void:
	TSClock.offset = float(Time.get_unix_time_from_datetime_string(d + "T18:00:00")) - Time.get_unix_time_from_system()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


## A finger down (or up) at `p`, in the viewport's pixels.
func _touch(p: Vector2, down: bool, finger := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.pressed = down
	e.position = get_viewport().get_screen_transform() * p
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _drag(p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.position = get_viewport().get_screen_transform() * p
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _tap(p: Vector2) -> void:
	_touch(p, true)
	_touch(p, false)


func _on(c: Control, p: Vector2) -> Vector2:
	return c.get_global_transform_with_canvas() * p


func _shot(name_: String) -> void:
	if _shots:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/qa_%s_%s_%s.png" % [OS.get_environment("OUT"), _at_size.get_slice(" ", 0), TSLang.current, name_])


## Everything written or pressed under `n` is on the screen and has the room it needs.
func _fits(n: Node, what: String) -> void:
	var view := get_viewport().get_visible_rect().grow(1.0)
	for c in n.find_children("*", "Control", true, false):
		if not (c is Label or c is Button) or not (c as Control).is_visible_in_tree():
			continue
		var r: Rect2 = (c as Control).get_global_rect()
		_check("  %s: '%s' is on the screen %s" % [what, c.text, r], c.text == "" or view.encloses(r))
		var need: Vector2 = (c as Control).get_combined_minimum_size()
		_check("  %s: '%s' has its room" % [what, c.text], need.x <= c.size.x + 1.0 and need.y <= c.size.y + 1.0)


func _ready() -> void:
	TSProfile.use_test_profile(50)
	_shots = OS.get_environment("OUT") != "" and OS.get_cmdline_user_args().has("shots")
	if not _shots:
		Engine.time_scale = 2.0    # twice as quick, still by the clock
	var langs := ["en", "es", "fr"]
	var sizes := SIZES
	if _shots:
		sizes = [get_window().size]
		langs = langs.filter(func(l: String) -> bool: return OS.get_cmdline_user_args().has(l))
	for k in sizes.size():
		get_window().size = sizes[k]
		var lang: String = langs[k % langs.size()]
		TSLang.apply(lang)
		await get_tree().process_frame
		_at_size = "%dx%d %s" % [sizes[k].x, sizes[k].y, lang]
		print("-- %s, view %s" % [_at_size, get_viewport().get_visible_rect().size])
		for d: String in DATES:
			await _daily(d)
			await _bonus(d)
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(1 if _failures else 0)


func _daily(d: String) -> void:
	_date(d)
	TSDailyGame.from_save({})
	var k := TSDailyGame.kind()
	var s: Control = load(TSDailyGame.scene()).instantiate()
	add_child(s)
	await _wait(0.6)
	_date(d)                       # the network has set the clock right by now
	_fits(s, k)
	await _shot(k + "_1card")
	var go: Button = null
	for b in (s._start_card["box"] as Node).find_children("*", "Button", true, false):
		if go == null:
			go = b
	_tap(_on(go, go.size * 0.5))
	await _wait(0.1)
	_check("%s starts with a tap" % k, s._running and TSDailyGame.left() == 1)
	if not s._running:
		s.queue_free()
		return
	var g: Control = s.game
	await _wait(0.35)              # the card out of the way
	var before: int = g.rounds
	match k:
		"dance_off":
			g.pattern = [0, 3] as Array[int]
			g.at = 0
			g.state = TSDanceGame.TURN
			_touch(_on(g, g.tile_rect(0).get_center()), true, 0)
			_touch(_on(g, g.tile_rect(3).get_center()), true, 1)
			_touch(_on(g, g.tile_rect(0).get_center()), false, 0)
			_touch(_on(g, g.tile_rect(3).get_center()), false, 1)
		"cupids_arrow":
			for h: Dictionary in g.hearts:
				h["v"] = 0.0
				h["p"] = Vector2(g.size.x * 0.5, g._lane(h["lane"]))
			_touch(_on(g, g.bow() + Vector2(120, -200)), true)
			_drag(_on(g, g.bow() + Vector2(0, -300)))
			_check("  %s aims" % k, g.aiming and absf(g.aim.x) < 0.02)
			_touch(_on(g, g.bow() + Vector2(0, -300)), false)
		"hat_trick":
			while g.state != TSHatTrickGame.PICK:
				await get_tree().process_frame
			await _shot(k + "_2play")
			_tap(_on(g, g.place_at(g.spot[g.under]) + Vector2(0, -50)))
		"egg_stack":
			while absf(g.drop_x - g.top_x()) > 14.0:
				await get_tree().process_frame
			_tap(_on(g, Vector2(40, g.size.y - 40)))   # anywhere
		"frog_hop":
			_touch(_on(g, g.size * 0.5), true)
			while g.leap < g.gap() - 6.0:
				await get_tree().process_frame
			_touch(Vector2(4, 4), false)   # the finger has slid off the game
	await _wait(0.75)
	_check("%s answers to the finger" % k, g.rounds == before + 1)
	await _shot(k + "_3play")
	var coins := TSProfile.coin_count
	g.rounds = 10
	g.set_process(false)       # it ends here
	g.finished.emit(10)
	_check("  %s pays" % k, TSProfile.coin_count == coins + 1500)
	await _wait(1.7)
	_fits(s._result["root"], k + " result")
	await _shot(k + "_4result")
	# The second go, from the result card, left in the middle.
	var again: Button = (s._result["box"] as Node).find_children("*", "Button", true, false)[0]
	_tap(_on(again, again.size * 0.5))
	g.set_process(true)
	await _wait(1.3)
	_check("%s goes again" % k, s._running and g.rounds == 0 and TSDailyGame.left() == 0)
	g.rounds = 3
	coins = TSProfile.coin_count
	s.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("  %s pays what was won on leaving" % k, TSProfile.coin_count == coins + 300)


func _bonus(d: String) -> void:
	_date(d)
	TSBonusGame.records = {}
	var k := TSBonusGame.kind()
	var s: Control = load(TSBonusGame.scene()).instantiate()
	add_child(s)
	await _wait(0.6)
	_date(d)
	s._refresh_card()
	_fits(s, k)
	await _shot(k + "_1card")
	_tap(_on(s._start_btn, s._start_btn.size * 0.5))
	await _wait(0.1)
	_check("%s starts with a tap" % k, s._running)
	if not s._running:
		s.queue_free()
		return
	var g: Control = s.game
	match k:
		"fireworks":
			_check("  fireworks takes the finger", g.mouse_filter == Control.MOUSE_FILTER_STOP)
			g.popped = 1           # its swipes have their own test
		"candy_catch":
			while g.time < float(g.candies[0]["land"]) - 0.3:
				await get_tree().process_frame
			_touch(_on(g, Vector2(g.basket + 200.0, 700)), true)
			_drag(_on(g, Vector2(g.candies[0]["x"], 700)))
			await _wait(0.4)
			_touch(_on(g, Vector2(g.candies[0]["x"], 700)), false)
		"four_leaf":
			for c: Dictionary in g.clovers:
				if c["four"]:
					while str(c["state"]) == "wait" or g.time < float(c["go"]) + 0.3:
						await get_tree().process_frame
					_tap(_on(g, c["at"]))
					break
		"basket_rush":
			while g.front().is_empty() or g._along(g.front()) < 0.4:
				await get_tree().process_frame
			_tap(_on(g, Vector2(g.size.x * (0.25 + 0.5 * g.side_of(g.front()["c"])), g.size.y * 0.5)))
			for c in 2:
				var at: Vector2 = g.basket_at(c)
				_check("  its baskets are on the screen", at.x > 60.0 and at.x < g.size.x - 60.0 and at.y + 90.0 < g.size.y)
		"butterfly_loop":
			var f: Dictionary = g.flies[0]
			while g.time < float(f["go"]) + 0.6:
				await get_tree().process_frame
			var wide: Vector2 = g.room() + Vector2(20, 20)
			_touch(_on(g, f["mid"] + Vector2(wide.x, 0)), true)
			for i in 33:
				_drag(_on(g, f["mid"] + Vector2.from_angle(TAU * i / 32.0) * wide))
			_touch(_on(g, f["mid"] + Vector2(wide.x, 0)), false)
	await _wait(0.1)
	_check("%s answers to the finger" % k, g.popped >= 1)
	if _shots:
		g.time = maxf(g.time, 12.0)
		await _wait(2.0)
		await _shot(k + "_2play")
	var coins := TSProfile.coin_count
	g.playing = false
	g.finished.emit(g.total, g.total)
	_check("  %s pays the Ace" % k, TSProfile.coin_count == coins + 5000 and TSBonusGame.first_done())
	await _wait(0.4)
	await _shot(k + "_3fanfare")
	_tap(get_viewport().get_visible_rect().get_center())   # skips the fanfare
	await _wait(1.2)
	_check("%s shows its result" % k, s._result.has("root"))
	if s._result.has("root"):
		_fits(s._result["root"], k + " result")
	await _shot(k + "_4result")
	s.queue_free()
	await get_tree().process_frame
