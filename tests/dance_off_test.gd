# The Dance-Off: two dances a day, back at midnight, its tile on Home only
# while one is left; the rows, a forgiven stumble, the pay, and leaving early.
#   Godot --headless --path . res://tests/dance_off_test.tscn
extends Node

var _failures := 0


func _check(what: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures += 1


func _at(date: String, hour := "12") -> void:
	TSClock.offset = Time.get_unix_time_from_datetime_string("%sT%s:00:00" % [date, hour]) - Time.get_unix_time_from_system() - int(Time.get_time_zone_from_system().get("bias", 0)) * 60


func _ready() -> void:
	TSProfile.use_test_profile(20)
	_days()
	await _dance()
	await _song()
	await _screens()
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(1 if _failures else 0)


func _days() -> void:
	TSDailyGame.from_save({})
	for d: Array in [["2026-12-27", false], ["2026-12-30", true], ["2027-01-05", true], ["2027-01-25", true], ["2027-01-28", true], ["2027-02-25", false]]:
		_at(d[0])
		_check("%s: %s" % [d[0], "on" if d[1] else "off"], TSDailyGame.tile_due() == d[1])
	_at("2027-01-05", "09")
	var quests := int(TSProfile.quest_daily_progress.get("mini_game", 0))
	_check("two dances a day, not three", TSDailyGame.start("dance_off") and TSDailyGame.left() == 1 and TSDailyGame.start("dance_off") and TSDailyGame.left() == 0 and not TSDailyGame.start("dance_off") and not TSDailyGame.tile_due())
	_check("each counts for the mini-game quests", int(TSProfile.quest_daily_progress.get("mini_game", 0)) == quests + 2)
	_at("2027-01-05", "23")
	_check("none more that night", TSDailyGame.left() == 0)
	_at("2027-01-06", "00")
	_check("both back at midnight", TSDailyGame.left() == 2)
	_at("2027-01-04")
	_check("a clock put back brings none", TSDailyGame.left() == 0)
	TSDailyGame.mend("2027-01-04")
	_at("2027-01-05")
	_check("a clock that was ahead costs only that day", TSDailyGame.left() == 2)
	TSDailyGame.start("dance_off")
	var kept := TSDailyGame.to_save()
	TSDailyGame.from_save({})
	TSDailyGame.from_save(kept)
	_check("the save keeps it", TSDailyGame.left() == 1)
	_check("the pay", TSDailyGame.coins_for(0) == 0 and TSDailyGame.coins_for(6) == 600 and TSDailyGame.coins_for(TSDailyGame.TRIES) == 1500)


func _game() -> TSDanceGame:
	var g := TSDanceGame.new()
	g.size = Vector2(672, 1000)
	add_child(g)
	g.set_process(false)
	return g


## Lets the row play out, till it's the player's turn.
func _watch(g: TSDanceGame) -> void:
	for i in 4000:
		if g.state == TSDanceGame.TURN or g.state == TSDanceGame.OVER:
			return
		g.press(0)   # tapping along while it's shown does nothing
		g.step(0.02)


func _dance() -> void:
	var g := _game()
	var ended: Array = []
	var forgiven := [0]
	g.finished.connect(func(n: int) -> void: ended.append(n))
	g.stumbled.connect(func() -> void: forgiven[0] += 1)
	g.begin()
	var grew := true
	var before: Array = []
	for n in TSDailyGame.TRIES:
		_watch(g)
		grew = grew and g.pattern.size() == TSDanceGame.FIRST_MOVES + n and g.pattern.slice(0, before.size()) == before
		before = g.pattern.duplicate()
		for m: int in before:
			g.press(m)
	_check("each round is the last one and one more move", grew)
	_check("all %d rounds end the dance" % TSDailyGame.TRIES, ended == [TSDailyGame.TRIES] and forgiven[0] == 0)
	ended.clear()
	g.begin()
	_watch(g)
	for m: int in g.pattern.duplicate():
		g.press(m)
	_watch(g)
	var row := g.pattern.duplicate()
	g.press((row[0] + 1) % 4)
	_check("a first wrong tap is forgiven", forgiven[0] == 1 and ended.is_empty())
	_watch(g)
	_check("and the same row plays again", g.pattern == row and g.at == 0)
	g.press((row[0] + 1) % 4)
	_check("the second ends it, the round before kept", ended == [1])
	var threes := false
	for i in 30:
		g.pattern.clear()
		for k in 40:
			g._add_move()
		for k in range(2, 40):
			threes = threes or (g.pattern[k] == g.pattern[k - 1] and g.pattern[k] == g.pattern[k - 2])
	_check("never the same tile three times running", not threes)
	var hit := true
	for i in 4:
		hit = hit and g._tile_at(g.tile_rect(i).get_center()) == i and Rect2(Vector2.ZERO, g.size).encloses(g.tile_rect(i))
	_check("the tiles are on the screen, where the taps are", hit)
	await _thumbs(g)
	g.queue_free()


## Real touches: a second thumb down before the first is up counts, and each once.
func _thumbs(g: TSDanceGame) -> void:
	await get_tree().process_frame
	g.begin()
	var row: Array[int] = [0, 3, 1]
	g.pattern = row
	g.at = 0
	g.state = TSDanceGame.TURN
	for i in 3:
		var e := InputEventScreenTouch.new()
		e.index = i
		e.pressed = true
		e.position = get_viewport().get_screen_transform() * g.get_global_transform_with_canvas() * g.tile_rect(row[i]).get_center()
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	_check("overlapping thumbs all count, once each", g.rounds == 1 and g.stumbles == 0)


## The song: whole bars, looping, and the moves on its beats at every speed.
func _song() -> void:
	var song: AudioStreamOggVorbis = load(TSSfx.DANCE_MUSIC)
	var beats := song.get_length() / TSDanceGame.BEAT_SECONDS
	_check("the song is sixteen whole bars", absf(beats - 64.0) < 0.02)
	var g := _game()
	g.begin()
	var on_beat := true
	for n in TSDailyGame.TRIES:
		var shown := 0
		while g.state != TSDanceGame.TURN:
			g.step(0.01)
			if g.at != shown and g.state == TSDanceGame.SHOW:
				shown = g.at
				on_beat = on_beat and fposmod(g.clock, 1.0) < 0.03
		on_beat = on_beat and shown == g.pattern.size()
		for m: int in g.pattern.duplicate():
			g.press(m)
	_check("every move is on a beat", on_beat)
	g.rounds = 0
	var slow := g.speed()
	g.rounds = 9
	_check("it speeds up from 1 to 1.26", slow == 1.0 and absf(g.speed() - 1.26) < 0.01)
	for i in 3:   # SceneFlow gives the test its menu song first
		await get_tree().process_frame
	TSSfx.music("dance")
	await get_tree().create_timer(0.3).timeout
	var place := TSSfx.music_place("dance")
	_check("it plays and loops", place >= 0.0 and TSSfx._music_players["dance"].stream.loop)
	g.clock = place / TSDanceGame.BEAT_SECONDS + 7.4
	for i in 60:
		g._follow_song(0.05)
	var off := fposmod(TSSfx.music_place("dance") / TSDanceGame.BEAT_SECONDS - g.clock + 0.5, 1.0) - 0.5
	_check("the clock falls in with it", absf(off) < 0.1)
	TSSfx.music("menu")
	_check("other screens have their own", TSSfx.music_place("dance") < 0.0)
	g.queue_free()


func _screens() -> void:
	_at("2027-01-07")
	TSDailyGame.from_save({})
	for used in [0, 2]:
		TSDailyGame.day = TSClock.date_string()
		TSDailyGame.played = used
		var home: Control = load("res://scenes/home.tscn").instantiate()
		add_child(home)
		await get_tree().process_frame
		_check("Home's tile %s with %d danced" % ["shows" if used == 0 else "is gone", used], home.daily_game_btn.visible == (used == 0))
		home.queue_free()
		await get_tree().process_frame
	TSDailyGame.played = 0
	_at("2027-01-07")   # the network has set the clock right by now
	var s: Control = load("res://scenes/dance_off.tscn").instantiate()
	add_child(s)
	await get_tree().process_frame
	_check("opening it spends nothing", TSDailyGame.left() == 2)
	var coins := TSProfile.coin_count
	s._on_start()
	s._on_start()
	_check("starting spends one, however often it's tapped", TSDailyGame.left() == 1)
	s.game.set_process(false)
	for n in 3:
		_watch(s.game)
		for m: int in s.game.pattern.duplicate():
			s.game.press(m)
	s.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("leaving in the middle pays the rounds danced, once", TSProfile.coin_count == coins + 300)
	_at("2027-01-07")
	s = load("res://scenes/dance_off.tscn").instantiate()
	add_child(s)
	await get_tree().process_frame
	coins = TSProfile.coin_count
	s._on_start()
	s.game.rounds = 6
	s.game._end()
	s._on_finished(6)
	_check("a finished dance pays once", TSProfile.coin_count == coins + 600 and int(TSDailyGame.best["dance_off"]) == 6)
	await get_tree().create_timer(1.5).timeout
	_check("then its result", s._result.has("root") and s._result["root"].visible)
	s.queue_free()
	await get_tree().process_frame
	_check("and leaving pays no more", TSProfile.coin_count == coins + 600)
