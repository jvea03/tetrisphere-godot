# Visual QA for ladybugs: starts a level with them (default 34), faces one,
# saves bug_card.png (its lesson), bug_sit.png, bug_crawl.png (part way to its
# next piece), bug_there.png and bug_fly.png (shooed off).
#   OUT=<folder> Godot.exe --path . res://tests/bug_capture.tscn -- 34 es
extends "res://scripts/game.gd"

var _frames := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	TSProfile.use_test_profile(int(args[0]) if args.size() > 0 else 34)
	TSProfile.bug_tutorial_seen = false
	if args.size() > 1:
		TSLang.apply(args[1])
	super()


func _look() -> void:
	_face(Vector2(board.plate_cols[board.bugs.values()[0]][0]))


func _process(delta: float) -> void:
	super(delta)
	_frames += 1
	match _frames:
		60:
			_shot("bug_card")
		64:
			_tutorial._finish()
			_look()
		130:
			_shot("bug_sit")
			board._crawl_bugs()
			view.rebuild()
		158:   # half way there (BUG_WAIT + BUG_CRAWL / 2 at 60 a second)
			_shot("bug_crawl")
		200:
			_look()
		250:
			_shot("bug_there")
			var fx: Array = []
			board._destroy({int(board.bugs.values()[0]): true}, 1, fx)
			view.spawn_clear_fx(fx)
			view.rebuild()
		275:
			_shot("bug_fly")
		290:
			get_tree().quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT").path_join(name + ".png"))
