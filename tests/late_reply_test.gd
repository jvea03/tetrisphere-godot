# Nothing the engine reports as an error when something late (a timer, a server's
# reply, an ad) comes back to a card or a screen that is gone, and no shape too
# small to fill. These were GameAnalytics' "Lambda capture at index 0 was freed"
# and "Invalid polygon data" in 1.4.3.
#   Godot --headless --path . res://tests/late_reply_test.tscn
extends Node


class Ears extends Logger:
	var heard: Array[String] = []
	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _notify: bool, _type: int, _traces: Array[ScriptBacktrace]) -> void:
		if (code + rationale).contains("Lambda capture"):
			heard.append(code + rationale)


var _ears := Ears.new()
var _failures := 0


func _check(what: String, ok: bool) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failures += 1


func _quiet(what: String) -> void:
	_check(what, _ears.heard.is_empty())
	_ears.heard.clear()


func _ready() -> void:
	OS.add_logger(_ears)
	TSProfile.use_test_profile(30)
	var gone := Control.new()
	add_child(gone)
	(func() -> void: if is_instance_valid(gone): gone.show()).call()
	var late := func() -> void: is_instance_valid(gone)
	gone.free()
	late.call()
	_check("(this test hears the error)", _ears.heard.size() == 1)
	_ears.heard.clear()

	# The Out of Hearts card's cover, its card gone before it lifts.
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	var card := Control.new()
	add_child(card)
	game._shield(card, 0.15)
	card.free()
	var kept := Control.new()
	add_child(kept)
	game._shield(kept, 0.15)
	await get_tree().create_timer(0.4).timeout
	_quiet("the lose card's cover, its card gone")
	_check("and one still up lifts", kept.get_child_count() == 0)
	game.queue_free()
	await get_tree().process_frame

	# Copy Invite, then the card filled again before the button's words go back.
	TSProfile.invite_code = "ABC234"
	var home: Control = load("res://scenes/home.tscn").instantiate()
	add_child(home)
	for _i in 6:
		await get_tree().process_frame
	home._fill_invite()
	for b: Button in home._invite["box"].find_children("*", "Button", true, false):
		if b.text == "Copy Invite":
			b.pressed.emit()
	home._fill_invite()
	await get_tree().create_timer(2.3).timeout
	_quiet("Copy Invite, its card filled again")

	# An ad that comes back to a button that is gone still pays.
	var paid := [0]
	var watch := Button.new()
	add_child(watch)
	TSAdReward.watch(home, watch, func() -> void: paid[0] += 1, Callable(), "test")
	watch.free()
	for _i in 60:
		if paid[0] > 0:
			break
		await get_tree().create_timer(0.1).timeout
	_quiet("an ad's reward, its button gone")
	_check("and the reward is paid", paid[0] == 1)
	home.queue_free()
	await get_tree().process_frame
	_quiet("Home gone")

	# A lambda that captures a screen itself gets a freed one when the reply is late.
	var holds: Array = []
	for path in ["res://scripts/screens", "res://scripts/ui"]:
		for file in DirAccess.get_files_at(path):
			if file.ends_with(".gd"):
				var n := 0
				for line in FileAccess.get_file_as_string(path + "/" + file).split("\n"):
					n += 1
					if line.strip_edges().begins_with("var ") and not line.contains("var ci") and line.strip_edges().ends_with(" := self"):
						holds.append("%s:%d" % [file, n])
	_check("no screen keeps itself for a late reply but by weakref %s" % [holds], holds.is_empty())

	# The smallest shooting star drawn can always be filled, anywhere on the map.
	seed(7)
	var bad := 0
	for i in 60000:
		var pts := TSShipScene._star_shape(Vector2(randf() * TSShipScene.W, randf() * TSShipScene.H), TSShipScene.SHOOT_SMALLEST, randf() * 10.0)
		bad += int(Geometry2D.triangulate_polygon(pts).is_empty())
	_check("the smallest shooting star can be drawn anywhere (%d couldn't)" % bad, bad == 0)
	OS.remove_logger(_ears)
	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)
