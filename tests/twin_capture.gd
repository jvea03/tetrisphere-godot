# Visual QA for the Sleepy Twins: starts a level with them (default 56), faces
# one, saves twin_card.png (the lesson), twin_asleep.png, twin_awake.png (hit),
# twin_far.png (the other one) and twin_burst.png (both hit).
#   OUT=<folder> Godot.exe --path . res://tests/twin_capture.tscn -- 56 es
extends "res://scripts/game.gd"

var _frames := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	TSProfile.use_test_profile(int(args[0]) if args.size() > 0 else 56)
	TSProfile.twin_tutorial_seen = false
	TSLevels.twins_from = ""
	if args.size() > 1:
		TSLang.apply(args[1])
	super()


func _hit(k: int) -> void:
	var fx: Array = []
	board._twins_hit.clear()
	board._destroy({int(board.twins.keys()[k]): true}, 1, fx)
	board._chain(board._settle(), fx, 2)
	view.spawn_clear_fx(fx)
	view.rebuild()


func _look(k: int) -> void:
	_face(Vector2(board.plate_cols[board.twins.keys()[k]][0]))


func _process(delta: float) -> void:
	super(delta)
	_frames += 1
	match _frames:
		60:
			_shot("twin_card")
		64:
			_tutorial._finish()
			_look(0)
		130:
			_shot("twin_asleep")
		134:
			_hit(0)
		154:
			_shot("twin_awake")
			_look(1)
		230:
			_shot("twin_far")
		234:
			_hit(1)
		254:
			_shot("twin_burst")
		330:
			_shot("twin_after")
		340:
			get_tree().quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT").path_join(name + ".png"))
