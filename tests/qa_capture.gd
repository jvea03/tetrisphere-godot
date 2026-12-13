# Visual QA: plays a level with a throwaway profile, sets up the moment named
# on the command line and saves the screen as a PNG in OUT (a folder):
#   match      level 1's walkthrough, on its card about matching
#   hearts     level 1's walkthrough, on its hearts card
#   miss       a miss on level 1 (no heart lost: the note under the hearts)
#   first      level 1 before the first drop: the arrow over a match
#   arrow      a real miss on level 1: the next piece aimed, the arrow over it
#   miss2      level 2's free miss
#   arrow2     a real miss on level 2: the next piece aimed, the arrow over it
#   win2       level 2's win card (Next Level only)
#   win6       level 6's win card (close and Double Coins back)
#   win7       level 7's win card (stars and the chest count from here)
#   toohigh    level 1's note for a drop turned away
#   wink0, wink1, wink2   the win card for a small, middle and big critter
#   critter0, critter1, critter2   the critter in the egg with its shell
#              cleared, at difficulty 0 (small), 1 (medium) and 2 (large)
#   boss       a Shell Keeper fight: its bar, with the GOAL tag
#   lesson3, lesson4, lesson8   the bomb, Any Piece and rocks lessons (each
#              booster free there, an infinity badge on its button), none owned
# Run (not headless, so there is a screen to save) with:
#   OUT=C:/somewhere Godot.exe --path . res://tests/qa_capture.tscn -- miss
extends "res://scripts/game.gd"

var _frames := 0
var _shot := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_shot = args[0] if args.size() > 0 else "miss"
	var at := {"match": 1, "hearts": 1, "miss": 1, "arrow": 1, "first": 1, "miss2": 2, "arrow2": 2, "win2": 2, "win6": 6, "win7": 7, "toohigh": 1, "lesson3": 3, "lesson4": TSProfile.SWAP_UNLOCK_LEVEL, "lesson8": TSProfile.ROCKS_UNLOCK_LEVEL, "critter0": 3, "critter1": 3, "critter2": 3, "wink0": 8, "wink1": 8, "wink2": 8}
	TSProfile.use_test_profile(int(at.get(_shot, 1)))
	TSProfile.tutorial_seen = not _shot in ["match", "hearts"]
	TSProfile.slide_tutorial_seen = true
	TSProfile.ad_rewards_used = {}
	if _shot.begins_with("lesson"):
		var id: String = {"lesson3": "bomb", "lesson4": "swap", "lesson8": "rocks"}[_shot]
		TSProfile.bomb_tutorial_seen = id != "bomb"
		TSProfile.swap_tutorial_seen = id != "swap"
		TSProfile.rocks_tutorial_seen = id != "rocks"
		for b in ["bomb", "swap", "rocks"]:
			TSProfile.add_boosters(b, -99)
	super()


func _process(delta: float) -> void:
	super(delta)
	_frames += 1
	if _frames == 20:
		_set_up()


func _set_up() -> void:
	var wait := 0.3
	match _shot:
		"boss":
			TSProfile.boss_tutorial_seen = true
			TSProfile.boss_fight_intro_seen = true
			_start_boss_fight(25)
			wait = 0.8
		"match":
			wait = 1.0   # the aim step, arrow over the glow
		"hearts":
			_tutorial._finish()
			_missed()
			wait = 1.0   # the hearts hint, after a miss
		"miss", "miss2":
			_missed()
			_refresh_hud()
		"arrow", "arrow2":
			for kind in level["pieces"]:
				var offs: Array = TSBoard.SHAPES[int(kind)]["offsets"]
				for c in TSBoard.COLS:
					for r in TSBoard.ROWS:
						var at := Vector2i(c, r)
						var depth := board.landing_depth(offs, at)
						if board.footprint_valid(offs, at) and depth < TSBoard.MAX_STACK and board.combo_preview(offs, at, int(kind), depth) < TSBoard.MIN_MATCH:
							cur_type = int(kind)
							cursor = at
			_drop()
			wait = 1.2
		"first", "lesson3", "lesson4", "lesson8":
			wait = 1.5
		"wink0", "wink1", "wink2":
			difficulty = int(_shot.right(1))
			_restyle_creature()
			_debug_win()
			wait = 4.5
		"critter0", "critter1", "critter2":
			difficulty = int(_shot.right(1))
			_restyle_creature()
			for id in board.plate_kind.keys():
				board._remove_plate(id)
			cursor = Vector2i((cursor.x + TSBoard.COLS / 2) % TSBoard.COLS, cursor.y)   # the aim round the back, off the face
			_refresh_piece()
			view.rebuild()
			wait = 1.5
		"toohigh":
			pass   # notes on the board are gone
		"win2", "win6", "win7":
			_debug_win()
			wait = 7.5   # the escape, the card, then the coins counting up
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("OUT").path_join(_shot + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("SAVED ", path)
	get_tree().quit()
