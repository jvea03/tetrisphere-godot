# Level 1 cannot be lost: a drop that matches nothing there leaves the
# hearts alone, and one that would overload the shell is turned away. Level 2's
# first miss in an egg is free. Otherwise, and on a Daily Egg even at level 1, a
# miss costs a heart and the third loses. On level 1 an arrow points the held
# piece at a match: before the first drop (once the walkthrough is done) and
# after every drop. On level 2 it does so only after a miss.
# Run with:
#   Godot.exe --headless --path . res://tests/forgiving_test.tscn
extends "res://scripts/game.gd"

var _frames := 0
var _failures := 0


func _ready() -> void:
	TSProfile.use_test_profile(1)
	TSProfile.tutorial_seen = true
	super()


func _process(delta: float) -> void:
	super(delta)
	_frames += 1
	if _frames == 10:
		_run()


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _last_analytics(name: String) -> Dictionary:
	for i in range(TSAnalytics.recent.size() - 1, -1, -1):
		if TSAnalytics.recent[i][0] == name:
			return TSAnalytics.recent[i][1]
	return {}


## How many pieces a drop at the aim would pop (the drop included).
func _aimed() -> int:
	return board.combo_preview(current_offsets(), cursor, cur_type, board.landing_depth(current_offsets(), cursor))


## Aims the held piece where a drop would match nothing (and not overload).
func _aim_at_miss() -> void:
	var offs := current_offsets()
	for c in TSBoard.COLS:
		for r in TSBoard.ROWS:
			var at := Vector2i(c, r)
			var depth := board.landing_depth(offs, at)
			if board.footprint_valid(offs, at) and depth < TSBoard.MAX_STACK and board.combo_preview(offs, at, cur_type, depth) < TSBoard.MIN_MATCH:
				cursor = at


func _run() -> void:
	_check("the game starts on level 1", current_level == 1 and state == State.PLAYING)
	_check("the arrow is up before the first drop, over a match", _pointer != null and _pointer.visible and _aimed() >= TSBoard.MIN_MATCH)
	TSProfile.tutorial_seen = false
	TSAnalytics.recent.clear()
	_start_level(1)
	for _i in 4:
		await get_tree().process_frame
	var started := 0
	var aim_step := {}
	for e in TSAnalytics.recent:
		if e[0] == "level_start" and e[1].get("level") == "1":
			started += 1
		if e[0] == "tutorial_step" and e[1].get("name") == "spin":
			aim_step = e[1]
	_check("level 1 still sends level_start once", started == 1 and _last_analytics("level_start").get("level") == "1")
	_check("the lesson is hands-on: spin first, arrow up over the glow", _tutorial.on_step("spin") and _pointer != null and _pointer.visible and _lesson_aim.x >= 0)
	_check("and reports tutorial_step (spin, level 1)", aim_step.get("name") == "spin" and aim_step.get("step") == 0 and aim_step.get("level") == "1")
	var cells: Array = board.footprint_cells(current_offsets(), _lesson_aim)
	# The match starts round the side: a tap does nothing, a real swipe brings it to the front.
	_tap(_screen_of_cell(cells[0]))
	_check("a tap doesn't skip the spin", _tutorial.on_step("spin"))
	var press := InputEventScreenTouch.new()
	press.pressed = true
	press.position = _ball_rect().get_center() + Vector2(150.0, 0.0)
	_touch_input(press)
	var finger := press.position
	for _i in 80:
		if not _tutorial.on_step("spin"):
			break
		var drag := InputEventScreenDrag.new()
		drag.relative = Vector2(-10.0, 0.0)
		finger += drag.relative
		drag.position = finger
		_touch_input(drag)
		await get_tree().process_frame
	_check("swiping the egg round moves on to the aim", _tutorial.on_step("aim"))
	var lift := InputEventScreenTouch.new()
	lift.position = finger
	_touch_input(lift)
	for _i in 60:
		await get_tree().process_frame
	_check("and it settles with the match in the middle", absf(wrapf(_lesson_theta - _cam_theta, -PI, PI)) < 0.1)
	var at: Vector2 = _screen_of_cell(cells[cells.size() / 2])
	_tap(at)
	for _i in 3:
		await get_tree().process_frame
	_check("tapping the glow moves on to the drop", _tutorial.on_step("drop") and _covers_lesson())
	_last_tap_ms = -100000
	_tap(at)
	_tap(at)
	for _i in 4:
		await get_tree().process_frame
	_check("a double-tap pop ends the lesson", not _tutorial.visible and TSProfile.tutorial_seen and _popped)
	_check("tutorial_complete still fires only when level 1 is won", (state == State.WON) == (not _last_analytics("tutorial_complete").is_empty()))
	# Then the goal: one card, once, pointing at the hole to dig.
	TSProfile.goal_tutorial_seen = false
	_start_goal_card()
	await get_tree().create_timer(GOAL_CARD_AFTER + 0.2).timeout
	_check("then a card says what the goal is", _tutorial.on_step("goal") and str(_tutorial._text.text).contains("dig a %dx%d hole" % [_escape_size(), _escape_size()]))
	var stray := InputEventMouseButton.new()
	stray.button_index = MOUSE_BUTTON_LEFT
	stray.pressed = true
	_tutorial._shown_ms = Time.get_ticks_msec()
	_tutorial.gui_input.emit(stray)
	await get_tree().process_frame
	_check("a stray tap just after it opens doesn't close it", _tutorial.visible)
	_tutorial._on_next()
	await get_tree().process_frame
	_check("Got it! closes it for good, the arrow back on a match", not _tutorial.visible and TSProfile.goal_tutorial_seen and _pointer.visible and _aimed() >= TSBoard.MIN_MATCH)
	# Skip, on a fresh egg: the walkthrough's own Skip, reported, and the lesson counts as seen.
	TSAnalytics.recent.clear()
	TSProfile.tutorial_seen = false
	_close_cards()
	_start_level(1)
	for _i in 4:
		await get_tree().process_frame
	_tutorial._finish(true)
	for _i in 3:
		await get_tree().process_frame
	var skipped := _last_analytics("tutorial_skip")
	_check("skip reports tutorial_skip and marks the lesson seen", skipped.get("name") == "spin" and skipped.get("level") == "1" and TSProfile.tutorial_seen)
	_check("and the arrow is up once the lesson is skipped", _pointer.visible and _aimed() >= TSBoard.MIN_MATCH)
	for _i in 5:
		_missed()
	_check("five misses on level 1 cost no heart", lives == LIVES and lose_reason == "")
	await get_tree().process_frame
	var notes := _hud.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text.begins_with("No match!"))
	_check("and no note on the board (%d)" % notes.size(), notes.is_empty())

	# Mashing drops onto one spot, matching or not, never loses it either: a
	# drop that would overload the shell is turned away.
	var lost := false
	for spot in [Vector2(0.5, 0.5), Vector2(0.3, 0.45), Vector2(0.7, 0.55)]:
		_close_cards()
		_start_level(1)
		for _i in 60:
			if state != State.PLAYING:
				break
			_tap_aim(get_viewport().get_visible_rect().size * spot)
			_drop()
			await get_tree().process_frame
		lost = lost or state == State.LOST
	_check("mashing one spot on level 1 never loses it", not lost)
	_close_cards()
	_start_level(1)

	# A real miss: the next piece is aimed at a match, with the arrow over it,
	# and the arrow goes once the aim moves.
	_aim_at_miss()
	_drop()
	await get_tree().process_frame
	var aimed := _aimed()
	_check("a miss aims the next piece at a match (%d pieces), arrow up" % aimed, _pointer != null and _pointer.visible and aimed >= TSBoard.MIN_MATCH)
	cursor.x = (cursor.x + 5) % TSBoard.COLS
	await get_tree().process_frame
	_check("and the arrow goes once the aim moves", not _pointer.visible)
	# A drop that matches: the arrow is up again, over the next piece's match.
	_point_to_match()
	_drop()
	await get_tree().process_frame
	_check("after a match too, the next piece is aimed and pointed", state != State.PLAYING or (_pointer.visible and _aimed() >= TSBoard.MIN_MATCH))

	# Doing nothing but drop where the arrow points wins level 1.
	_close_cards()
	_start_level(1)
	for _i in 3:
		await get_tree().process_frame
	var followed := 0
	while state == State.PLAYING and followed < 80:
		_drop()
		followed += 1
		await get_tree().process_frame
	_check("following the arrow wins level 1 (%d drops)" % followed, state == State.WON)

	# Level 2: no arrow until a miss. The first miss is free, every miss brings
	# the arrow, and a drop that matches leaves the aiming to the player.
	_close_cards()
	TSProfile.last_level = 2
	TSProfile.slide_tutorial_seen = true
	_start_level(2)
	for _i in 3:
		await get_tree().process_frame
	_check("level 2 plays a two-layer egg", board.shell_depth == 2)
	_check("level 2 has no arrow before a miss", not _pointer.visible)
	_aim_at_miss()
	_refresh_piece()
	_check("aiming at a miss says nothing about a free miss", not is_instance_valid(_free_miss) and not _aim_bubble_on)
	_drop()
	_check("a missed piece landing does", is_instance_valid(_free_miss))
	await get_tree().process_frame
	_check("level 2's first miss is free", lives == LIVES and state == State.PLAYING)
	aimed = _aimed()
	_check("and aims the next piece at a match (%d pieces), arrow up" % aimed, _pointer.visible and aimed >= TSBoard.MIN_MATCH)
	_free_miss.free()
	_drop()   # where the arrow points
	_check("a match says nothing of a free miss", not is_instance_valid(_free_miss))
	await get_tree().process_frame
	_check("a match on level 2 brings no arrow", state != State.PLAYING or not _pointer.visible)
	_close_cards()
	_start_level(2)
	for _i in 3:
		await get_tree().process_frame
	for _i in 5:
		_missed()
	_check("every miss on level 2 is free", lives == LIVES and lose_reason == "")
	_close_cards()
	TSProfile.last_level = 6
	_start_level(5)
	for _i in 5:
		_missed()
	_check("and on level 5", lives == LIVES and lose_reason == "")
	_close_cards()
	_start_level(6)
	for _i in FREE_MISSES[6]:
		_missed()
	_check("level 6's first misses are free (FREE_MISSES)", lives == LIVES)
	_missed()
	_check("then a miss costs a heart", lives == LIVES - 1)
	_missed()
	_missed()
	_check("and three use up the hearts", lives == 0 and lose_reason == "OUT OF LIVES")
	_close_cards()
	_start_level(2)
	is_daily = true
	_missed()
	_check("a Daily Egg's first miss costs a heart at level 2", lives == LIVES - 1)
	is_daily = false
	_close_cards()
	_start_level(1)

	# Next Level: the HUD springs back as the pieces card opens, its spotlight with it.
	_close_cards()
	TSProfile.last_level = 9
	TSProfile.pieces_intro_seen = true
	_start_level(9)
	await get_tree().process_frame
	for n: Control in _tray_nodes + _top_nodes + [_under_hearts]:
		_hud_slid[n] = n.position
	_slide_hud_back()
	TSProfile.pieces_intro_seen = false
	await _start_pieces_intro()
	_check("the pieces card opens as the HUD springs back", _tutorial.visible)
	await get_tree().create_timer(0.9).timeout
	var want := _pieces_pill.get_global_rect()
	_check("its spotlight sits on the counter (%s on %s)" % [_tutorial._hole, want], _tutorial._hole.encloses(want) and _tutorial._hole.get_center().distance_to(want.get_center()) < 2.0 and _tutorial._hole.size.x < want.size.x + 28.0)
	_close_cards()
	_start_level(1)

	is_daily = true
	_missed()
	_check("a Daily Egg's miss costs one, even at level 1", lives == LIVES - 1)
	is_daily = false

	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)
