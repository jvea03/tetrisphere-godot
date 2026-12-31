# Visual QA for the Piggy Bank: starts a level with it (default 27), saves
# pig_card.png (its lesson), pig_sit.png, pig_hit.png (coins flying),
# pig_cracked.png (two hits in, about to leave), pig_leaving.png.
#   OUT=<folder> Godot.exe --path . res://tests/pig_capture.tscn -- 27 es
extends "res://scripts/game.gd"

var _frames := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	TSProfile.use_test_profile(int(args[0]) if args.size() > 0 else 27)
	TSProfile.pig_tutorial_seen = false
	TSLevels.pigs_from = ""
	if args.size() > 1:
		TSLang.apply(args[1])
	super()


func _hit() -> void:
	var fx: Array = []
	board._destroy({int(board.pigs.keys()[0]): true}, 1, fx)
	view.spawn_clear_fx(fx)
	view.rebuild()


func _process(delta: float) -> void:
	super(delta)
	_frames += 1
	match _frames:
		60:
			_shot("pig_card")
		64:
			_tutorial._finish()
			_face(Vector2(board.plate_cols[board.pigs.keys()[0]][0]))
		130:
			_shot("pig_sit")
		134:
			_hit()
		150:
			_shot("pig_hit")
			board.pig_clock = 2
		200:
			_hit()
		260:
			_shot("pig_cracked")
		264:
			board.pig_clock = 1
			view.pig_trots_off(board._pig_tick())
			view.rebuild()
		292:
			_shot("pig_leaving")
		300:
			get_tree().quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT").path_join(name + ".png"))
