extends Node

## A foldable (the iPhone Duo): its camera and status bar run down one side,
## and which side, and how far in, changes as it folds, opens and turns with a
## screen up. Buttons keep clear of it, and come back when it has gone.
##   Godot --headless --path . res://tests/foldable_test.tscn

var _failures := 0


func _check(what: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures += 1


func _ready() -> void:
	TSProfile.use_test_profile(24)
	_run.call_deferred()


## The phone turned or folded: a new safe area, then the screen says so.
func _pose(insets: Array) -> void:
	TSUI.fake_insets = insets
	get_viewport().size_changed.emit()
	for _i in 3:
		await get_tree().process_frame


func _run() -> void:
	var w := get_viewport().get_visible_rect().size.x
	await _pose([0.0, 0.0, 0.0, 0.0])
	var game: Node = load(SceneFlow.GAME).instantiate()
	add_child(game)
	for _i in 5:
		await get_tree().process_frame
	var pause: Control = game._pause_btn
	var tray: Control = game._hold_tray
	var pause_x := pause.global_position.x
	var tray_x := tray.global_position.x
	await _pose([0.0, 0.0, 110.0, 20.0])
	_check("camera on the right: the pause button moves in from it", is_equal_approx(pause.global_position.x, pause_x - 110.0) and pause.global_position.x + pause.size.x <= w - 110.0)
	_check("and the trays stay put", is_equal_approx(tray.global_position.x, tray_x))
	await _pose([110.0, 0.0, 0.0, 20.0])
	_check("turned round, camera on the left: the trays move in, the pause button is back", is_equal_approx(tray.global_position.x, tray_x + 110.0) and is_equal_approx(pause.global_position.x, pause_x))
	await _pose([0.0, 0.0, 0.0, 0.0])
	_check("opened, no camera: everything is back where it was", is_equal_approx(tray.global_position.x, tray_x) and is_equal_approx(pause.global_position.x, pause_x))
	# A lesson's spotlight follows its target, and its card keeps clear of the camera.
	var lesson: TSTutorial = game._tutorial
	lesson.start([{"rect": pause.get_global_rect, "text": "Pause"}])
	await get_tree().process_frame
	await _pose([0.0, 0.0, 110.0, 20.0])
	lesson.resized.emit()
	await get_tree().create_timer(0.7).timeout
	_check("a lesson showing as it folds: the spotlight follows the button", lesson._hole.has_point(pause.get_global_rect().get_center()) and absf(lesson._hole.get_center().x - pause.get_global_rect().get_center().x) < 2.0)
	_check("and its card is clear of the camera", lesson._caption.get_global_rect().end.x <= w - 110.0)
	await _pose([0.0, 0.0, 0.0, 0.0])
	game.queue_free()
	await get_tree().process_frame
	for path: String in ["res://scenes/home.tscn", "res://scenes/shop.tscn"]:
		var screen: TSScreen = load(path).instantiate()
		add_child(screen)
		for _i in 3:
			await get_tree().process_frame
		var was := screen.nav.get_global_rect()
		await _pose([0.0, 0.0, 110.0, 20.0])
		var nav := screen.nav.get_global_rect()
		_check("%s: the nav bar and the column keep clear of a camera on the right" % path.get_file(), nav.end.x <= w - 110.0 and screen.content.get_global_rect().end.x <= w - 110.0)
		await _pose([0.0, 0.0, 0.0, 0.0])
		_check("%s: and are back where they were without one" % path.get_file(), screen.nav.get_global_rect().is_equal_approx(was))
		screen.queue_free()
		await get_tree().process_frame
	TSUI.fake_insets = []
	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)
