# Builds the whole scene in code and drives the game loop. Keeping the scene
# graph out of the .tscn means the whole prototype stays readable in one place.
extends Node3D

enum State { PLAYING, WON, LOST }

# Framing distance tracks the shell radius. A fixed close distance blows up
# near-side blocks under perspective until the board is unreadable.
const CAM_DIST_MIN := 17.0
const CAM_DIST_MAX := 28.0
const CAM_LAG := 5.0
const BOARD_ZOOM := 0.93   # camera distance scale: under 1 draws the egg bigger
const NEXT_TRAY_H := 80.0        # the following piece's tray, small: room for any piece at NEXT_PX
const NEXT_TRAY_W := 92.0
# Bombs aren't earned in play: chains only score. (Any chain of 2 or a clear of
# 5 used to earn one -- some four a level; a test device sat on 172.)
const HOLD_PX := 24.0      # cell size of the held-piece preview
const NEXT_PX := 19.0
const PIECE_COLUMN_X := 20.0   # the next piece and the holding tray, down the left
const TRAY_SIZE := 124.0       # the holding tray: room for any piece at HOLD_PX
const GOAL_PILL_COLOR := Color(1.0, 0.94, 0.78)     # the goal pill: a butter cream, under its gold GOAL tag
const PIECES_PILL_COLOR := Color(0.84, 0.95, 0.87)   # the piece counter: a soft mint
const PIECES_WARN_COLOR := Color(1.0, 0.78, 0.78)   # the piece counter under PIECES_WARN left: a warning coral
const PIECES_WARN := 5
const PAUSE_COLOR := Color(0.87, 0.80, 1.0)          # the pause button: a soft lilac, clear on the sky
const CAMERA_MARGIN := 48.0    # the least room left at the top for a phone's camera
const NEXT_MID_Y := 112.0       # below the top margin: the next piece, centred here over the tray
const TRAY_TOP := 184.0         # below the top margin: the holding tray
const BOOSTER_SPACING := 150.0  # the Any Piece and Rocks buttons, either side of the bomb
const ROCKS_PER_SHOT := 2       # rocks fired per use of the Rocks booster
const FREE_BOOSTERS := 99      # what a booster counts as on its lesson level (_free_booster): never runs out
const FREE_BADGE := "∞"        # its button's badge there
const STREAK_ROCK_DELAY := 1.2  # a level's start on a win streak: its banner, then the rocks
# A drop that makes no combo costs a life. The reference HUD shows three slots.
const LIVES := 3
const UNLIMITED_LIVES_THROUGH := 5   # levels 1-5: a miss never costs a heart (_unlimited_lives)
## Levels 6 and 7, the first where a miss costs a heart (6) and the first
## Intermediate egg (7), were the funnel's walls (GameAnalytics, Nov 2026: 43
## and 28 fails, most of any level): their first misses are free, as on levels
## 1-5, before the hearts start to go. The sim never misses, so it never saw it.
## Levels 12 (the first tie-downs; the bot wins 97%, people failed it 13
## times) and 15 (the first Hard egg) get the same, Dec 2026.
const FREE_MISSES := {6: 3, 7: 3, 12: 3, 15: 3}
const HEART_ALIVE := Color(1.0, 0.42, 0.55)
const HEART_LOST := Color(0.88, 0.84, 0.84)
const TITLE_PINK := Color(1.0, 0.55, 0.70)

# Touch gestures -- there are no on-screen buttons:
#   swipe                 turn the ball
#   tap                   aim your piece there
#   double-tap            drop it
#   hold, then drag       slide a piece like yours (if legal)
# A touch that moves before HOLD_TIME is a swipe; one that stays put that long
# is a hold. Distances are in the 720-wide logical pixels of the viewport.
enum Gesture { NONE, PENDING, TURNING, SLIDING, IGNORE }
const HOLD_TIME := 0.35         # seconds held still before a touch grabs a piece
const MOVE_TOL := 16.0          # movement that turns a touch into a swipe
const DOUBLE_TAP_TIME := 0.45   # most time between the two taps of a double-tap
const DOUBLE_TAP_DIST := 72.0   # and how close together they must land (or anywhere on the aimed piece)
const SECOND_TAP_TOL := 30.0    # movement a double-tap's second touch may wobble by before it is a swipe
const TURN_RATE := 0.008        # radians of turn per pixel swiped
const TILT_LIMIT := 0.9         # how far up or down the ball can be tilted
const SLIDE_STEP := 56.0        # pixels of drag per cell a held piece slides


var board: TSBoard
var level: Dictionary = TSLevels.rules_for_tier(TSLevels.DEFAULT_DIFFICULTY)   # the level's pieces and shell rules
var difficulty := TSLevels.DEFAULT_DIFFICULTY   # index into TSLevels.DIFFICULTIES
var view: TSBoardView
var state: State = State.PLAYING

var cursor := Vector2i(0, TSBoard.ROWS / 2)
var cur_type := 0
var next_type := 0

var best_clear := 0        # most pieces cleared by a single drop
var best_chain := 0
var bomb_armed := false     # bombs themselves are kept in TSProfile.bomb_count
var _streak_lost := 0       # the run a loss just ended, given back if a continue saves the level
var _ball_seq := 0          # bumped for each ball started or resumed: a late timer can tell it is stale
var _streak_rocks_due := false   # the win streak's rocks still to fly this ball (kept if it is parked first)
var _streak_pill: PanelContainer   # hidden: the win streak's count (the rocks and +pieces still fly from the HUD)
var _streak_label: Label
var lives := LIVES
var lose_reason := ""
var pieces_left := 0   # the piece counter (TSLevels.piece_budget): drops left, the piece in hand included
var drops := 0              # pieces dropped this ball (boosters aside), for TSAnalytics
var play_seconds := 0.0     # time spent playing this ball, cards and pauses aside, for TSAnalytics
var current_level := 1
var is_daily := false       # a Daily Egg: never touches level progress
var is_challenge := false   # a challenge level (TSLevels.CHALLENGE_*): between two levels, against the clock, played once
var challenge_left := 0.0   # seconds left on a challenge's clock
var _boss_lesson := false   # this boss fight is the player's first Keeper: level 11's easy lesson egg and walkthrough
var is_boss_fight := false   # a boss fight (TSLevels.BOSS_FIGHT_*): between two levels, to be won before the next -- a kind of challenge (is_challenge too: no level number), with no clock
var _timer_pill: PanelContainer   # under the hearts on a challenge: its clock
var _timer_label: Label
var _pieces_pill: PanelContainer   # the piece counter, over the hearts on the right
var _pieces_label: Label
var _pieces_word: Label   # "pieces left", or "piece left" on the last one
var _pieces_inf: Control   # an infinity sign in the counter's place on a level with no piece limit
var _pieces_pending := 0   # the streak's bonus pieces, counted but not yet flown in (_fly_streak_pieces)
var is_first_attempt := true # won without a lost ball or a paid rescue: +2 stars
var lose_ad_used := false   # the lose card's ad life, once per ball
var continues_bought := 0   # hearts refills bought for this ball: the first is at FIRST_CONTINUE_COST
var _win_ad_due := false    # this win falls on an interstitial
var _left_sent := {}       # this attempt's level_quit already sent, by how ("home", "background")
var _time_marks := 0       # this attempt's play-time marks already sent (TIME_MARKS)
var _win_stars := 0
var _win_coins := 0
var _win_count: Tween   # the win card's coins counting up (a doubling takes over from it)
var _win_materials := 0       # building materials the win paid
var _win_chest := ""
var _win_features := false  # stars and chests were open as this win was paid (level 6's win opens them: its card shows neither)
var _win_first := false   # a level won on the first try (no loss, no restart): its own card
var _win_prize := 0       # a challenge's bonus coins, shown on the challenge card's trophy plate
var _win_time_left := 0   # a challenge: whole seconds still on the clock at the win
var _prize_label: Label   # the challenge card's bonus amount (Double Coins doubles it too)
var _prize_count: Tween   # its count-up, which a doubling takes over from
var _prize_doubled := false
const FIRST_ATTEMPT_STAR_BONUS := 2
const LIVES_REFILL_COST := 2500
const FIRST_CONTINUE_COST := 1000   # the first refill on a ball, at 60% off, to make the first buy an easy yes
const CONTINUE_PIECES := 5   # out of pieces, a rescue (continue or heart ad) brings this many
const SHOP := preload("res://scripts/screens/shop.gd")   # its coin packs, sold from the lose card too
var aim_combo := 0          # pieces the current aim would clear; 0 = no combo
# Per-block depths once the piece has been slid into the shell; empty while it
# is simply aimed at the surface.
var selected := -1          # the piece on the ball picked for sliding (TSBoard.HOLE for none)

var _camera: Camera3D
var _ghost_root: Node3D
var _creature: TSCreature # core + face: the character you are digging out
var _env: Environment
var _key_light: DirectionalLight3D
var _sky_mat: ShaderMaterial   # the background: a sky for the time of day (TSToon.SKIES)
var _sleigh: TSSleigh          # at Christmas: Santa's sleigh, now and then, across the sky behind the egg
var _sleigh_quad: MeshInstance3D
var _fireworks: TSFireworks    # at New Year: fireworks now and then in the sky behind the egg
var _fireworks_quad: MeshInstance3D
var _stage: TSCritterStage     # now and then, critters up to something on the ground behind the egg
var _stage_quad: MeshInstance3D
const STAGE_DEPTH := 84.0      # behind the egg, in front of the paper (90)
const BIG_CHAIN := 3             # a combo the critters back there cheer: this many waves...
const BIG_CLEAR := 10            # ...or this many pieces
const STAGE_FEET := 0.86       # their ground, down the screen at most: on the snow or grass between the egg and the booster buttons
const CAMERA_FOV := 48.0      # across the width, on a portrait phone
const WIDE_ASPECT := 0.75     # wider than this (width / height), the camera fits the height
const SLEIGH_DEPTH := 80.0     # in front of the paper (90), well behind the egg
const LOSE_CARD_DELAY := 0.9   # the loss sinks in before its card shows...
const LOSE_CARD_LOCK := 0.6    # ...and the card's buttons wait a moment more
var _lose_seq := 0          # each loss; a card due from an earlier one stays away
var _escaping := false    # true while it flies out, before the win banner shows
var _escape_skipped := false   # the escape and the catch cut short by a tap (skip_escape)
var _escape_from := 0          # Time.get_ticks_msec() as it began
var _egg_gone := false         # the egg burst (_vanish_egg) this win
var _catch_tween: Tween        # the catch's own sequence, which ends in the win card
var _skip_hint: Label          # "Tap to skip", while the escape plays
const SKIP_HINT_AFTER := 0.35  # seconds into the escape before the hint shows: as soon as a tap counts as a skip (ESCAPE_SKIP_AFTER_MS)
const ESCAPE_SKIP_AFTER_MS := 350   # a tap counts as a skip only this long after the win (not the winning drop's own touch)
var _escape_tween: Tween
var _catch_root: Control   # the catch escape's flat critters, while it plays
const CATCH_CREW := 5       # critters in the gang that catches it
const CATCH_PX := 112.0     # ...their size
const CATCH_HERO_PX := 150.0   # the escaped critter's flat self
var _cam_theta := 0.0
var _cam_phi := 0.0
var _cam_dist := 21.0
# Where the camera is heading; swipes move these and the camera eases after.
var _cam_target_theta := 0.0
var _cam_target_phi := 0.0

var _gesture := Gesture.NONE
var _touch_start := Vector2.ZERO
var _touch_ms := 0
var _slide_drag := Vector2.ZERO      # drag not yet turned into a slide step
var _last_tap_ms := -100000
var _last_tap_pos := Vector2.ZERO
var _drop_cell := Vector2i(-1, -1)   # the cell under a double-tap, where an armed bomb falls

var _lbl_level: Label
var _btn_bomb: Button       # the bomb booster, bottom centre
var _bomb_badge: Label      # how many bombs you have, on the button's corner
var _btn_swap: Button       # the Any Piece booster, left of the bomb
var _btn_rocks: Button      # the Rocks booster, right of the bomb
var _booster_badges := {}   # "swap" / "rocks" -> its count badge
var _rocks_flying := false  # rocks in the air: no drops until they land
var _rocks_shot := 0        # counts shots, so rocks from a restarted ball never land
var _hold_box: Control
var _next_box: Control
var _hold_tray: Panel      # the tray the held piece sits in
var _top := 0.0             # the top margin, clear of a phone camera (see the HUD)
var _inset_left := 0.0        # the trays and the right column, in from a camera at the side (_fit_insets)
var _inset_right := 0.0
var _right_pins: Array = []   # the pause button, hearts and piece counter
var _next_mid_y := 0.0      # NEXT_MID_Y and TRAY_TOP below that margin
var _tray_top := 0.0
var _drawn_hold := -1       # the piece kinds last drawn in the tray and the next slot
var _drawn_next := -1
var _deal_tweens: Array = [] # the deal animation (see _animate_deal)
var _dealt: Array = []       # the latest deals, for TSBoard.deal_avoid
var _hearts: Array[Polygon2D] = []
var _pointer: Node2D   # levels 1 and 2: the arrow over the held piece's best match
var _pointer_at := Vector2i(-1, -1)   # the aim it points at; it goes once the aim moves
var _lesson_aim := Vector2i(-1, -1)   # level 1's glowing match, while that lesson is up
var _lesson_glow: Array = []   # the pieces that glow for it
var _popped := false   # level 1 has made a match
var _free_misses := 0   # misses left on this egg that cost no heart (FREE_MISSES)
var _point_next := false   # a miss on level 1 or 2: the arrow points the next piece at a match
var _tie_pill: PanelContainer   # tie-downs left, in the goal pill, on levels with them
var _tie_label: Label
var _goal_pill: PanelContainer   # the goal under the level: the hole to make, filling in as it opens
var _goal_box: VBoxContainer   # the GOAL tag on top of the goal pill
var _goal_row_box: PanelContainer   # the hole's row (icon and words), struck out when done
var _goal_icon_box: CenterContainer   # the icon column: as wide as the widest icon
var _tie_icon_box: CenterContainer
var _goal_grid: Control
var _goal_rows: VBoxContainer   # the goal's rows (hidden while the streak has the pill)
var _under_hearts: VBoxContainer   # the goal pill (and a challenge's clock) under LEVEL N
var _tray_nodes: Array = []   # the piece trays and their arrow: slid away for a win
var _top_nodes: Array = []   # the hearts, LEVEL N, the pause button and the piece counter: flown off the top for a win
var _hud_slid := {}   # node -> its position before _slide_hud_away
var _hud_slide: Tween
var _goal_streak: HBoxContainer   # the win streak's face in the goal pill
var _goal_tag: PanelContainer   # GOAL (STREAK while the streak has the pill)
var _goal_label: Label
var _goal_open := -1   # cells open in the best spot for the hole, as last shown (-1: a fresh egg)
var _boss_bar: Control           # the Shell Keeper's health and its next turn, on a boss level
var _ties_seen := -1            # tie-downs standing at the last HUD refresh (-1: a new ball)
var _level_ties := 0            # how many this ball started with
var _hud: Control
const FUSE_SPARKS := [Color(1.0, 0.85, 0.3), Color(1.0, 0.55, 0.2), Color(1.0, 1.0, 0.9)]
const ROCK_DUST := Color(0.82, 0.78, 0.72)
const BOMB_DROP_PX := 96.0
const BOMB_DROP_SECONDS := 0.32
var _fx: TSFxLayer          # the boosters' sparks, puffs, rings and flashes
var _pop_clock := 0         # when the last pop's ring and camera nudge happened (msec): once per beat
var _sound_clocks := {}     # block sound -> when it last played (msec): each once per beat
var _lose_pack := ""         # a coin pack bought from the lose card, until its purchase answers
var _lesson_line := TSBoard.HOLE   # the sliding lesson's line (a piece id), while it runs
var _shimmer_clock := 0     # when the last big clear's shimmer played (msec)
const POP_SCALE := [0, 2, 4, 7, 9, 12, 14, 16]   # semitones up for chain waves 1, 2, 3...: major pentatonic
const SHIMMER_CLEAR := 12   # blocks in one clear for the sparkle on top of the pops
const GOAL_CARD_AFTER := 0.9   # level 1's goal card waits this long after the first pop, for the pieces to clear
const COUNT_TICKS := 8    # coin ticks while the win card's coins count up
var _shake := 0.0           # how hard the camera shakes, in world units, fading out
var _egg_wobble: Tween      # the egg rocking after the critter bonks into its shell
var _wobble_step := 0       # the chain wave that last rocked the egg (one rock per wave)
var _sparkle_clock := 0.0   # paces the armed bomb's fuse sparks and the Any Piece's shimmer
var _swap_flyer: Control    # the Any Piece's icon while it flies to the tray
var _pause_btn: Button
var _pause: Dictionary
var _win_card: Dictionary
var _lose_card: Dictionary
var _ad_card: Dictionary
var _notify_card: Dictionary   # the one-time reminders ask, after the Level 5 win
var _ad_reward := ""        # a booster id ("bomb", "swap", "rocks"), "life" or "next_level"
var _ad_watching := false
var _tutorial: TSTutorial


func _ready() -> void:
	TSProfile.ensure_loaded()
	TSSfx.ensure_buses()
	_build_environment()
	_build_hud()
	board = TSBoard.new()
	view = TSBoardView.new()
	add_child(view)
	view.setup(board)
	view.tile_popped.connect(_on_tile_popped)
	_ghost_root = Node3D.new()
	add_child(_ghost_root)
	if TSSession.daily_requested:
		TSSession.daily_requested = false
		_start_daily()
	elif TSSession.has_saved_game:
		_resume()
	elif TSProfile.challenge_due() >= 0:   # a challenge waits between two levels
		_start_challenge(TSProfile.challenge_due())
	elif TSProfile.boss_due() >= 0:   # or a boss fight
		_start_boss_fight(TSProfile.boss_due())
	else:
		_start_level(TSProfile.last_level)
	TSAnalytics.level_loaded()   # straight after the cutscene: how long the wait was


func _build_environment() -> void:
	# Hand-drawn look: a paper background, and one warm light that the cel
	# shader turns into flat tones (see TSToon). No shadows or reflections --
	# a drawing does not have them -- and just a little ambient, so the shadow
	# side keeps its lilac tone instead of washing out.
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = TSToon.PAPER
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.92, 0.95)
	env.ambient_light_energy = 0.22
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var key := DirectionalLight3D.new()
	_key_light = key
	key.light_energy = 0.9
	key.light_color = Color(1.0, 0.97, 0.92)
	key.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	key.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(key)

	_camera = Camera3D.new()
	add_child(_camera)
	_fit_camera()
	get_viewport().size_changed.connect(_fit_camera)   # a foldable opened or closed mid-level
	get_viewport().size_changed.connect(_on_screen_changed)
	# The paper: a quad far behind the ball that rides with the camera and is
	# big enough to fill the tallest phone screen.
	var paper := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(200.0, 400.0)
	paper.mesh = quad
	_sky_mat = TSToon.paper()
	paper.material_override = _sky_mat
	paper.position = Vector3(0.0, 0.0, -90.0)
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_camera.add_child(paper)
	if TSSleigh.in_season():
		_make_sleigh()
	if TSFireworks.in_season():
		_make_fireworks()
	_make_stage()

	# The prize buried under the shell: a wide-eyed creature sealed inside, with
	# moods of its own (TSCreature); each size has its own colour and look.
	_creature = TSCreature.new(TSCreature.KINDS[1]["body"])
	add_child(_creature)
	_creature.bumped.connect(_on_creature_bumped)


# Portrait phone layout, in 720-wide logical pixels. The top block hangs from
# the top edge and the readouts from the bottom edge, so a taller phone just
# gives the ball more room in between. Nothing on screen takes touches (except
# the end-of-game banner), so every touch reaches _unhandled_input as a gesture.
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Every label is handwritten, in ink on the paper (see TSToon).
	var theme := Theme.new()
	theme.default_font = TSToon.hand_font()
	root.theme = theme
	layer.add_child(root)
	_hud = root

	# --- top ---
	# Everything up here sits below _top: the phone's safe area, and never
	# less than CAMERA_MARGIN, so a notch or punch-hole camera never covers
	# it. LEVEL N and the goal in the middle, the piece trays top left, and the
	# pause button top right with the hearts and piece counter under it.
	_top = maxf(TSUI.safe_top(), CAMERA_MARGIN)
	_next_mid_y = _top + NEXT_MID_Y
	_tray_top = _top + TRAY_TOP
	_lbl_level = _make_label(root, Vector2(24.0, _top - 6.0), LEVEL_TITLE_PX)
	_lbl_level.add_theme_color_override("font_color", TITLE_PINK)
	_lbl_level.add_theme_color_override("font_outline_color", TSToon.INK)
	_lbl_level.add_theme_constant_override("outline_size", 10)
	# LEVEL N centred at the top.
	_lbl_level.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_lbl_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_level.offset_left = -LEVEL_LABEL_WIDTH * 0.5 - 20.0
	_lbl_level.offset_right = LEVEL_LABEL_WIDTH * 0.5 + 20.0
	_lbl_level.offset_top = _top - 6.0
	# Three hearts 46 px apart, down the right under the piece counter,
	# itself right under the pause button: what this egg has left, all in one place.
	# (The hearts' middle is 70 px in; centred over the counter.)
	var hearts_at := _pin(root, Control.PRESET_TOP_RIGHT, Vector2(-20.0 - TRAY_SIZE * 0.5 - 70.0, _top + 188.0))
	_top_nodes = [hearts_at, _lbl_level]
	for i in LIVES:
		# The filled heart, then its ink rim on top as a smooth (antialiased) line.
		var heart := Polygon2D.new()
		heart.polygon = _heart_shape(1.12)
		heart.position = Vector2(24.0 + i * 46.0, 0.0)
		hearts_at.add_child(heart)
		var rim := Node2D.new()
		rim.draw.connect(func():
			# Two halves, top dip to bottom point, so neither point grows a mitred spike.
			var pts := _heart_shape(1.12)
			var right := pts.slice(16)
			right.append(pts[0])
			rim.draw_polyline(pts.slice(0, 17), TSToon.INK, 4.5, true)
			rim.draw_polyline(right, TSToon.INK, 4.5, true)
			for tip in [pts[0], pts[16]]:
				rim.draw_circle(tip, 2.25, TSToon.INK, true, -1.0, true))
		heart.add_child(rim)
		# A glint on the upper left lobe.
		var glint := Polygon2D.new()
		var g := PackedVector2Array()
		for k in 12:
			g.append(Vector2(cos(TAU * k / 12.0) * 4.0, sin(TAU * k / 12.0) * 2.6).rotated(-0.6) + Vector2(-7.5, -7.0))
		glint.polygon = g
		glint.color = Color(1, 1, 1, 0.55)
		glint.antialiased = true
		heart.add_child(glint)
		_hearts.append(heart)
	# Tie-downs left, inside the goal pill (below), on levels that have them.
	_tie_pill = PanelContainer.new()
	_tie_pill.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_tie_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tie_pill.visible = false
	var tie_row := TSUI.hbox(10)
	tie_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tie_pill.add_child(tie_row)
	_tie_icon_box = CenterContainer.new()
	_tie_icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tie_icon_box.add_child(TSIcon.make("tie", 34))
	tie_row.add_child(_tie_icon_box)
	_tie_label = TSUI.label("", 26, TSUI.INK)
	tie_row.add_child(_tie_label)
	# Under LEVEL N, centred: the goal, then a challenge's clock.
	var under_hearts := TSUI.vbox(6)
	_under_hearts = under_hearts
	under_hearts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under_hearts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	under_hearts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	under_hearts.offset_top = _top + 48.0
	root.add_child(under_hearts)
	var streak_at := under_hearts
	_streak_pill = PanelContainer.new()
	_streak_pill.add_theme_stylebox_override("panel", TSUI.sb(TSUI.CARD, 20, 3, 2, 6))
	_streak_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_streak_pill.visible = false
	var streak_row := TSUI.hbox(4)
	streak_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_streak_pill.add_child(streak_row)
	streak_row.add_child(TSIcon.make("flame", 32))
	_streak_label = TSUI.label("", 24, TSUI.INK)
	streak_row.add_child(_streak_label)
	_streak_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	streak_at.add_child(_streak_pill)
	# A challenge's clock, in the same spot (a challenge has no streak).
	_timer_pill = PanelContainer.new()
	_timer_pill.add_theme_stylebox_override("panel", TSUI.sb(TSUI.CARD, 20, 3, 2, 6))
	_timer_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_pill.visible = false
	var timer_row := TSUI.hbox(4)
	timer_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_pill.add_child(timer_row)
	timer_row.add_child(TSIcon.make("clock", 32))
	_timer_label = TSUI.label("", 24, TSUI.INK)
	timer_row.add_child(_timer_label)
	_timer_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	streak_at.add_child(_timer_pill)
	# The goal, under the hearts: a GOAL tag, the hole the critter needs as a
	# little grid that fills in as the best spot for it opens up, and in words.
	_goal_pill = PanelContainer.new()
	_goal_pill.add_theme_stylebox_override("panel", TSUI.sb(GOAL_PILL_COLOR, 20, 3, 4, 9))   # the HUD buttons' deeper lip
	(_goal_pill.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_right = 18.0
	(_goal_pill.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_left = 16.0
	_goal_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_goal_pill.visible = false
	# Two rows: the hole, then (on levels with them) the tie-downs left.
	var goal_rows := TSUI.vbox(2)
	goal_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_pill.add_child(goal_rows)
	_goal_rows = goal_rows
	# The win streak's face, shown in the pill for a moment at a level's start
	# (_streak_in_goal): a flame, the run, and what it brings.
	_goal_streak = TSUI.hbox(10)
	_goal_streak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_streak.visible = false
	_goal_pill.add_child(_goal_streak)
	# Each row: its icon centred in a column as wide as the widest icon, then
	# its words, so the words of both rows line up. A row sits in an empty
	# PanelContainer, which lays the pencil's strike over it (_strike_goal).
	_goal_row_box = PanelContainer.new()
	_goal_row_box.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_goal_row_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_rows.add_child(_goal_row_box)
	var goal_row := TSUI.hbox(10)
	goal_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_row_box.add_child(goal_row)
	_goal_icon_box = CenterContainer.new()
	_goal_icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_row.add_child(_goal_icon_box)
	_goal_grid = Control.new()
	_goal_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_grid.draw.connect(_draw_goal_grid)
	_goal_icon_box.add_child(_goal_grid)
	_goal_label = TSUI.label("", 26, TSUI.INK)
	goal_row.add_child(_goal_label)
	goal_rows.add_child(_tie_pill)
	# The gold GOAL tag sits on the pill's top edge.
	_goal_box = TSUI.vbox(-12)
	_goal_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_goal_box.visible = false
	var goal_tag := TSUI.pill("GOAL", TSUI.BUTTER, 16)
	_goal_tag = goal_tag
	goal_tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	goal_tag.z_index = 1
	_goal_box.add_child(goal_tag)
	_goal_box.add_child(_goal_pill)
	under_hearts.add_child(_goal_box)
	under_hearts.move_child(_goal_box, 0)
	# The Shell Keeper's bar on a boss level: its face, its health, its next turn.
	var boss_at := _pin(root, Control.PRESET_CENTER_TOP, Vector2(-BOSS_BAR.x * 0.5, _top + 104.0))
	_boss_bar = Control.new()
	_boss_bar.size = BOSS_BAR
	_boss_bar.pivot_offset = BOSS_BAR * 0.5
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.visible = false
	_boss_bar.draw.connect(_draw_boss_bar)
	boss_at.add_child(_boss_bar)
	# The same gold GOAL tag as the goal pill, on the bar's top edge: on a
	# Keeper fight, beating it is the goal.
	var boss_tag := TSUI.pill("GOAL", TSUI.BUTTER, 16)
	boss_tag.z_index = 1
	_boss_bar.add_child(boss_tag)
	boss_tag.size = boss_tag.get_combined_minimum_size()
	boss_tag.position = Vector2((BOSS_BAR.x - boss_tag.size.x) * 0.5, 4.0 - boss_tag.size.y)   # on the bar's top edge, clear of the name
	var pause_at := _pin(root, Control.PRESET_TOP_RIGHT, Vector2(-96.0, _top - 4.0))
	_top_nodes.append(pause_at)
	_pause_btn = TSUI.icon_button("pause", 76, PAUSE_COLOR)
	_pause_btn.pressed.connect(_open_pause)
	pause_at.add_child(_pause_btn)

	# Held and next pieces drawn flat, as in the footage, stacked down the left:
	# the next piece on top, and the piece you hold below it, sitting in its
	# tray. Pieces never rotate, so what you see is exactly what drops.
	# The piece after waits on a small tray of its own above, an arrow pointing
	# down into the big tray, whose NEXT tag marks the piece that drops next.
	var next_tray := Panel.new()
	next_tray.position = Vector2(PIECE_COLUMN_X + (TRAY_SIZE - NEXT_TRAY_W) * 0.5, _next_mid_y - NEXT_TRAY_H * 0.5)
	next_tray.size = Vector2(NEXT_TRAY_W, NEXT_TRAY_H)
	var next_style := _tray_style()
	# Clearer than the old pale tray, so the next piece reads at a glance on
	# the early boards; still a little quieter than the holding tray.
	next_style.bg_color = Color(1.0, 0.98, 0.94, 0.96)
	next_style.border_color = Color(TSToon.INK, 0.9)
	next_style.set_border_width_all(4)
	next_style.border_width_top = 7
	next_style.shadow_color = Color(TSToon.INK, 0.16)
	next_style.shadow_size = 4
	next_style.shadow_offset = Vector2(0.0, 2.0)
	next_tray.add_theme_stylebox_override("panel", next_style)
	next_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(next_tray)
	_tray_nodes = [next_tray]
	# The arrow: the small tray's piece slides down into the big one.
	var arrow := Control.new()
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.position = Vector2(PIECE_COLUMN_X + TRAY_SIZE * 0.5, (_next_mid_y + NEXT_TRAY_H * 0.5 + _tray_top) * 0.5)
	arrow.draw.connect(func():
		var pts := PackedVector2Array([Vector2(-14, -8), Vector2(14, -8), Vector2(0, 8)])
		arrow.draw_colored_polygon(pts, TSUI.BUTTER)
		pts.append(pts[0])
		arrow.draw_polyline(pts, TSToon.INK, 3.0, true))
	root.add_child(arrow)
	_tray_nodes.append(arrow)
	_next_box = Control.new()
	_next_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_next_box)
	_hold_tray = Panel.new()
	_hold_tray.position = Vector2(PIECE_COLUMN_X, _tray_top)
	_hold_tray.size = Vector2(TRAY_SIZE, TRAY_SIZE)
	_hold_tray.add_theme_stylebox_override("panel", _tray_style())
	_hold_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hold_tray)
	_hold_box = Control.new()
	_hold_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold_tray.add_child(_hold_box)
	# NEXT on the big tray's corner: the piece that drops next.
	var next_tag := TSUI.pill("NEXT", TSUI.BUTTER, 14)
	next_tag.position = Vector2(-16.0, -14.0)
	next_tag.rotation = -0.12
	_hold_tray.add_child(next_tag)
	# The piece counter on the right, over the hearts: pieces left, the one in
	# hand included. It balances the trays down the left.
	var pieces_at := _pin(root, Control.PRESET_TOP_RIGHT, Vector2(-20.0 - TRAY_SIZE, _top + 84.0))
	_pieces_pill = PanelContainer.new()
	_pieces_pill.add_theme_stylebox_override("panel", TSUI.sb(PIECES_PILL_COLOR, 20, 3, 2, 6))
	_pieces_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pieces_pill.custom_minimum_size = Vector2(TRAY_SIZE, 0.0)
	_pieces_pill.visible = false
	var pieces_col := TSUI.vbox(-8)
	pieces_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pieces_pill.add_child(pieces_col)
	_pieces_label = TSUI.label("", 34, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	pieces_col.add_child(_pieces_label)
	_pieces_inf = Control.new()
	_pieces_inf.custom_minimum_size = Vector2(0.0, 46.0)
	_pieces_inf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pieces_inf.visible = false
	_pieces_inf.draw.connect(_draw_infinity)
	pieces_col.add_child(_pieces_inf)
	_pieces_word = TSUI.label("pieces left", 19, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	pieces_col.add_child(_pieces_word)
	pieces_at.add_child(_pieces_pill)
	_tray_nodes.append_array([_next_box, _hold_tray])
	_top_nodes.append(pieces_at)   # flies off the top with the pause button for a win
	_right_pins = [pause_at, hearts_at, pieces_at]
	_fit_insets()

	var boosters_at := _pin(root, Control.PRESET_CENTER_BOTTOM, Vector2(0.0, 0.0))
	_build_bomb_button(boosters_at)
	_btn_swap = _build_booster_button(boosters_at, "swap", -BOOSTER_SPACING, _use_any_piece)
	_btn_rocks = _build_booster_button(boosters_at, "rocks", BOOSTER_SPACING, _fire_rocks)
	# The boosters' animations play on their own layer, over the HUD and
	# under the cards.
	_fx = TSFxLayer.new()
	root.add_child(_fx)
	_build_dialogs(root)
	_tutorial = TSTutorial.new()
	_tutorial.step_shown.connect(_on_tutorial_step)
	_tutorial.finished.connect(_on_tutorial_closed)
	root.add_child(_tutorial)
	TSUI.juice(root)


func _make_label(parent: Node, pos: Vector2, font_size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", TSToon.INK)
	l.add_theme_color_override("font_outline_color", TSToon.PAPER)
	l.add_theme_constant_override("outline_size", 8)
	parent.add_child(l)
	return l


## Keeps the trays and the right column clear of a camera or status bar down
## the side (the iPhone Duo). Read again when the phone folds or turns.
func _fit_insets() -> void:
	var left := TSUI.safe_left() - _inset_left
	var right := TSUI.safe_right() - _inset_right
	_inset_left += left
	_inset_right += right
	var moves := {}
	for n: Control in _tray_nodes:
		moves[n] = left
	moves[_next_box] = left
	for n: Control in _right_pins:
		moves[n] = -right
	for n: Control in moves:
		if is_zero_approx(moves[n]):
			continue
		n.position.x += moves[n]
		if _hud_slid.has(n):   # away for the win card: where it comes back to
			_hud_slid[n] = (_hud_slid[n] as Vector2) + Vector2(moves[n], 0.0)


func _on_screen_changed() -> void:
	if not is_inside_tree():
		return
	_fit_insets()
	await get_tree().create_timer(0.4).timeout   # the new safe area can come a little after the new size
	if is_inside_tree():
		_fit_insets()


# A zero-size anchor point pinned to a screen edge or corner, so children can
# be laid out in pixels relative to it.
func _pin(parent: Control, preset: Control.LayoutPreset, offset: Vector2) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(preset)
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x
	c.offset_bottom = offset.y
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


# The bomb booster: a round button with a bomb drawn on it and a count badge.
# Tapping it arms a bomb, so the next double-tap blasts instead of dropping;
# tapping again stows it. It is the one control on screen, and touches that
# land on it are kept out of the gestures (see _touch_input).
## The booster buttons' tops, up from the bottom of the screen (above the
## phone's safe area): low, leaving room between them and the egg.
const BOOSTER_TOP := 186.0


func _build_bomb_button(anchor: Control) -> void:
	const SIZE := 124.0
	_btn_bomb = Button.new()
	_btn_bomb.position = Vector2(-SIZE * 0.5, -BOOSTER_TOP - TSUI.safe_bottom())
	_btn_bomb.size = Vector2(SIZE, SIZE)
	_btn_bomb.pivot_offset = Vector2(SIZE, SIZE) * 0.5
	# No keyboard focus: a focused button would swallow Space on desktop.
	_btn_bomb.focus_mode = Control.FOCUS_NONE
	_btn_bomb.pressed.connect(func() -> void:
		if state == State.PLAYING:
			_toggle_bomb())
	anchor.add_child(_btn_bomb)

	var icon := Control.new()
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void: _draw_bomb(icon, Vector2(SIZE, SIZE) * 0.5 + Vector2(-4.0, 6.0)))
	_btn_bomb.add_child(icon)

	_bomb_badge = Label.new()
	_bomb_badge.position = Vector2(SIZE - 42.0, SIZE - 42.0)   # clear of the fuse
	_bomb_badge.size = Vector2(46.0, 46.0)
	_bomb_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bomb_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bomb_badge.add_theme_font_size_override("font_size", 26)
	_bomb_badge.add_theme_color_override("font_color", Color.WHITE)
	var badge_bg := _panel_style(HEART_ALIVE)
	badge_bg.set_corner_radius_all(23)
	badge_bg.border_color = TSToon.INK
	_bomb_badge.add_theme_stylebox_override("normal", badge_bg)
	_bomb_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_bomb.add_child(_bomb_badge)


# The Any Piece and Rocks boosters: round buttons like the bomb's, either side of
# it, each with its drawn icon and a count badge. Unlike the bomb they act at
# once when tapped -- nothing to arm.
func _build_booster_button(anchor: Control, id: String, x: float, action: Callable) -> Button:
	const SIZE := 124.0
	var btn := Button.new()
	btn.position = Vector2(x - SIZE * 0.5, -BOOSTER_TOP - TSUI.safe_bottom())
	btn.size = Vector2(SIZE, SIZE)
	btn.pivot_offset = Vector2(SIZE, SIZE) * 0.5
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(func() -> void:
		if state == State.PLAYING:
			action.call())
	anchor.add_child(btn)

	var icon := TSIcon.make(id, 92.0)
	icon.position = Vector2(16.0, 12.0)
	icon.size = Vector2(92.0, 92.0)
	btn.add_child(icon)

	var badge := Label.new()
	badge.position = Vector2(SIZE - 42.0, SIZE - 42.0)
	badge.size = Vector2(46.0, 46.0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 26)
	badge.add_theme_color_override("font_color", Color.WHITE)
	var badge_bg := _panel_style(HEART_ALIVE)
	badge_bg.set_corner_radius_all(23)
	badge_bg.border_color = TSToon.INK
	badge.add_theme_stylebox_override("normal", badge_bg)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(badge)
	_booster_badges[id] = badge
	return btn


# A cartoon bomb with a happy face: round body in ink outline with a shine,
# a cap, a curled fuse and a spark.
static func _draw_bomb(ci: Control, c: Vector2) -> void:
	var body := 33.0
	var ink := TSToon.INK
	ci.draw_circle(c, body + 4.0, ink, true, -1.0, true)
	ci.draw_circle(c, body, Color(0.36, 0.33, 0.52), true, -1.0, true)
	ci.draw_circle(c + Vector2(-12.0, -13.0), 7.0, Color(1.0, 1.0, 1.0, 0.8), true, -1.0, true)
	ci.draw_circle(c + Vector2(-19.0, -4.0), 3.0, Color(1.0, 1.0, 1.0, 0.6), true, -1.0, true)
	# Face: two dot eyes with a glint, pink cheeks and a small smile.
	for side in [-1.0, 1.0]:
		var eye: Vector2 = c + Vector2(side * 10.0, 2.0)
		ci.draw_circle(eye, 4.5, ink, true, -1.0, true)
		ci.draw_circle(eye + Vector2(-1.5, -1.5), 1.5, Color.WHITE, true, -1.0, true)
		ci.draw_circle(c + Vector2(side * 19.0, 10.0), 5.0, Color(1.0, 0.55, 0.68, 0.85), true, -1.0, true)
	ci.draw_arc(c + Vector2(0.0, 7.0), 5.0, 0.2, PI - 0.2, 12, ink, 2.5, true)
	# Cap, tilted up and to the right where the fuse comes out.
	var cap := c + Vector2(21.0, -24.0)
	var along := Vector2(1.0, -1.0).normalized()
	var across := Vector2(along.y, -along.x)
	var cap_pts := PackedVector2Array([
		cap - across * 9.0 - along * 5.0, cap + across * 9.0 - along * 5.0,
		cap + across * 9.0 + along * 7.0, cap - across * 9.0 + along * 7.0,
	])
	ci.draw_colored_polygon(cap_pts, Color(0.78, 0.76, 0.86))
	cap_pts.append(cap_pts[0])
	ci.draw_polyline(cap_pts, ink, 3.0, true)
	# Fuse.
	var tip := cap + along * 7.0
	var fuse := PackedVector2Array()
	for i in 9:
		var t := float(i) / 8.0
		fuse.append(tip + Vector2(t * 16.0, -t * 14.0 + sin(t * PI) * -6.0))
	ci.draw_polyline(fuse, ink, 4.0, true)
	# Spark: an eight-point star, orange round a yellow heart.
	var spark := fuse[fuse.size() - 1]
	for layer in [[13.0, 6.0, ink], [11.0, 5.0, Color(1.0, 0.55, 0.25)], [6.0, 3.0, Color(1.0, 0.92, 0.45)]]:
		var pts := PackedVector2Array()
		for i in 16:
			var rad: float = layer[0] if i % 2 == 0 else layer[1]
			var a := TAU * float(i) / 16.0
			pts.append(spark + Vector2(cos(a), sin(a)) * rad)
		ci.draw_colored_polygon(pts, layer[2])


static func _panel_style(bg: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(18)
	s.set_border_width_all(2)
	s.border_color = TSToon.INK
	return s


## Starts (or restarts) a level from the player's progression: its own ball
## and difficulty (TSLevels), and the bombs it brings.
func _start_level(level_number: int) -> void:
	TSProfile.coin_notices.clear()
	is_daily = false
	is_challenge = false
	is_boss_fight = false
	current_level = level_number
	TSProfile.last_level = maxi(TSProfile.last_level, level_number)
	TSProfile.note_level_started(level_number)
	difficulty = TSLevels.difficulty_for_level(level_number)
	_start(TSLevels.seed_for_level(level_number), TSLevels.baked_board(level_number))
	if TSSession.retried_level == level_number:
		is_first_attempt = false
		TSSession.retried_level = -1
	_refresh_hud()
	_peek_cell = Vector2i(-1, -1)
	if TSProfile.win_streak_counts(level_number) and TSProfile.win_streak_rocks() > 0:
		_streak_rocks_due = true
		_streak_rocks.call_deferred()
	_maybe_start_tutorials()
	Ads.begin_if_past_first_win()


## The Daily Egg: today's level, which never touches level progress.
func _start_daily() -> void:
	TSProfile.coin_notices.clear()
	is_daily = true
	is_challenge = false
	is_boss_fight = false
	current_level = TSLevels.daily_level()
	difficulty = TSLevels.difficulty_for_level(current_level)
	TSProfile.record_daily_play()
	_start(hash("daily_" + TSClock.date_string()))


## A challenge level (TSLevels.challenge_rules), between level `after` and the
## next: an Extreme egg against the clock, played once. It is marked played as
## it starts -- won or lost (or the app closed), the next level comes after.
func _start_challenge(after: int) -> void:
	TSProfile.coin_notices.clear()
	is_daily = false
	is_challenge = true
	is_boss_fight = false
	current_level = after
	difficulty = TSLevels.challenge_tier(after)
	TSProfile.mark_challenge_played(after)
	_start(TSLevels.challenge_seed(after))
	if not TSProfile.challenge_intro_seen:
		_start_challenge_intro.call_deferred()


## A boss fight (TSLevels.boss_fight_rules), between level `after` and the
## next: the Shell Keeper again, no clock -- and the next level waits till it
## is beaten (marked done on the win: TSProfile.mark_boss_beaten).
func _start_boss_fight(after: int) -> void:
	TSProfile.coin_notices.clear()
	is_daily = false
	is_challenge = true
	is_boss_fight = true
	current_level = after
	_boss_lesson = not TSProfile.boss_tutorial_seen   # never met the Keeper: its lesson first
	difficulty = TSLevels.difficulty_for_level(TSLevels.BOSS_LEVELS[0]) if _boss_lesson else TSLevels.BOSS_FIGHT_TIER
	_start(TSLevels.boss_fight_seed(after))
	if _boss_lesson:
		_start_boss_tutorial.call_deferred()
	elif not TSProfile.boss_fight_intro_seen:
		_start_boss_fight_intro.call_deferred()


## A fresh ball: the baked one when the level has one (levels 1-50), else
## generated from the seed.
func _start(seed_value: int, baked: Dictionary = {}) -> void:
	_peek_cell = Vector2i(-1, -1)
	if not TSSession.has_saved_game:
		TSSession.forget()   # a fresh ball: nothing to continue
	level = _rules_now()
	challenge_left = float(TSLevels.challenge_seconds(current_level))
	if baked.is_empty():
		board.generate(seed_value, level)
	else:
		board.load_dict(baked)
	var want_depth := int(level.get("shell_depth", board.shell_depth))
	if want_depth < board.shell_depth:
		board.trim_to_depth(want_depth)
	board.shape_terrain(str(level.get("terrain", "")), seed_value, float(level.get("terrain_low", TSBoard.TERRAIN_MAX_LOW)))   # the egg's landscape, baked or not
	view.reset_caps()   # whole again after a Keeper's poof
	view.hidden_plates.clear()   # no rubble left in the air from the last egg
	_set_level_text()
	_ties_seen = -1
	_goal_open = -1
	_goal_face(false)
	_slide_hud_back()
	_apply_sky()
	state = State.PLAYING
	if _escape_tween != null:
		_escape_tween.kill()
	_clear_catch()
	_clear_skip_hint()
	_escaping = false
	_escape_skipped = false
	_egg_gone = false
	_creature.position = Vector3.ZERO
	_restyle_creature()
	_creature.visible = true
	_creature.react(TSCreature.Mood.IDLE)
	cursor = Vector2i(0, TSBoard.ROWS / 2)
	best_clear = 0
	best_chain = 0
	bomb_armed = false
	_streak_lost = 0
	_streak_rocks_due = false
	_ball_seq += 1
	_rocks_flying = false
	_rocks_shot += 1
	_stop_deal_animation()
	lives = LIVES
	lose_reason = ""
	_clear_free_miss()
	_free_misses = 0 if is_daily or is_challenge else int(FREE_MISSES.get(current_level, 0))
	_point_next = false
	_popped = false
	_lesson_aim = Vector2i(-1, -1)
	_lesson_glow = []
	is_first_attempt = true
	lose_ad_used = false
	continues_bought = 0
	pieces_left = _piece_budget()
	drops = 0
	play_seconds = 0.0
	_left_sent = {}
	_time_marks = 0
	TSAnalytics.level_start(current_level, _analytics_kind())
	_pieces_pending = 0
	if _has_piece_limit() and _streak_level():
		_pieces_pending = TSProfile.win_streak_pieces()   # the streak's tier 2 on: shown flying in with its rocks
		pieces_left += _pieces_pending
		pieces_left = TSLevels.after_streak_cut(pieces_left, current_level, TSProfile.win_streak)   # a long run past level 50: some fewer
	selected = TSBoard.HOLE
	_dealt.clear()
	cur_type = _fair(_deal())
	next_type = _deal()
	_clamp_cursor()
	_gesture = Gesture.NONE
	_face(_piece_centre())
	_close_cards()
	view.rebuild()
	_update_creature()
	_refresh_piece()
	_refresh_hud()
	TSProfile.record_quest_event("match")


## This egg's rules: a boss fight's, a challenge's or the level's.
func _rules_now() -> Dictionary:
	if is_boss_fight:
		return TSLevels.boss_lesson_rules() if _boss_lesson else TSLevels.boss_fight_rules(current_level)
	return TSLevels.challenge_rules(current_level) if is_challenge else TSLevels.rules_for_level(current_level)


## Puts a ball parked by _park() back exactly as it was.
func _resume() -> void:
	var s: Dictionary = TSSession.state
	TSSession.clear()
	board = s["board"]
	view.board = board
	is_daily = bool(s["daily"])
	is_challenge = bool(s.get("challenge", false))
	is_boss_fight = bool(s.get("boss_fight", false))
	_boss_lesson = bool(s.get("boss_lesson", false))
	current_level = int(s["level"])
	difficulty = int(s["difficulty"])
	level = _rules_now()
	challenge_left = float(s.get("challenge_left", TSLevels.challenge_seconds(current_level)))
	cur_type = int(s["cur_type"])
	next_type = int(s["next_type"])
	cursor = s["cursor"]
	lives = int(s["lives"])
	_free_misses = int(s.get("free_misses", 0))
	is_first_attempt = bool(s["first_attempt"])
	lose_ad_used = bool(s["lose_ad_used"])
	continues_bought = int(s.get("continues_bought", 0))
	pieces_left = int(s.get("pieces_left", _piece_budget()))
	if _has_piece_limit() and pieces_left <= 0:   # parked with no counter (a challenge, before they had one): a full one
		pieces_left = _piece_budget()
	drops = int(s.get("drops", 0))
	play_seconds = float(s.get("play_seconds", 0.0))
	_pieces_pending = 0
	_ball_seq += 1
	state = State.PLAYING
	_clear_catch()
	_clear_skip_hint()
	_escaping = false
	_escape_skipped = false
	_egg_gone = false
	_creature.position = Vector3.ZERO
	_restyle_creature()
	_creature.visible = true
	_creature.react(TSCreature.Mood.IDLE)
	_update_creature()
	selected = TSBoard.HOLE
	bomb_armed = false
	_rocks_flying = false
	_rocks_shot += 1
	_stop_deal_animation()
	_set_level_text()
	_ties_seen = -1
	_goal_open = -1
	_goal_face(false)
	_slide_hud_back()
	_apply_sky()
	_face(_piece_centre())
	view.rebuild()
	_refresh_piece()
	_refresh_hud()
	_streak_rocks_due = bool(s.get("streak_rocks_due", false))
	if _streak_rocks_due:   # left before the win streak's rocks flew: they fly now
		_streak_rocks.call_deferred()


## Leaving mid-ball: park it so Home's PLAY (now CONTINUE) picks it back up.
func _park() -> void:
	if state != State.PLAYING:
		return
	TSSession.has_saved_game = true
	TSSession.state = _snapshot()
	TSSession.write(TSSession.state)


func _snapshot() -> Dictionary:
	return {
		"board": board, "daily": is_daily, "level": current_level, "difficulty": difficulty,
		"cur_type": cur_type, "next_type": next_type, "cursor": cursor, "lives": lives, "free_misses": _free_misses,
		"first_attempt": is_first_attempt, "lose_ad_used": lose_ad_used, "continues_bought": continues_bought,
		"pieces_left": pieces_left, "drops": drops, "play_seconds": play_seconds,
		"streak_rocks_due": _streak_rocks_due,
		"challenge": is_challenge, "boss_fight": is_boss_fight, "boss_lesson": _boss_lesson, "challenge_left": challenge_left,
	}


## Sent to the background mid-ball: put the ball on disk, so it can be
## continued even if Android ends the app (unless another ball is parked).
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST]:
		_report_left("background")
		# Autoloads see the pause first, so GameAnalytics may already have saved
		# its queue before this quit was recorded. Write it again now, then send.
		GA.persist_queue()
		GA.flush()
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST]:
		if state == State.PLAYING and not _escaping and not TSSession.has_saved_game:
			TSSession.write(_snapshot())


func current_offsets() -> Array:
	return TSBoard.SHAPES[cur_type]["offsets"]


func _clamp_cursor() -> void:
	var min_dy := 0
	var max_dy := 0
	for o in current_offsets():
		var v: Vector2i = o
		min_dy = mini(min_dy, v.y)
		max_dy = maxi(max_dy, v.y)
	cursor.y = clampi(cursor.y, -min_dy, TSBoard.ROWS - 1 - max_dy)
	cursor.x = board.wrap_col(cursor.x)


func _move(dc: int, dr: int) -> void:
	cursor.x = board.wrap_col(cursor.x + dc)
	cursor.y += dr
	_clamp_cursor()
	# The keyboard aims by cells rather than by what is on screen, so turn the
	# ball to keep the aim in view.
	_face(_piece_centre())
	_refresh_piece()
	_check_aim_lesson()


# The layer your piece lands in if dropped here.
## Editor runs only: a line in the log for each move, with the board after it
## (each piece standing out past the shell named), to replay a bug report.
func _trace(what: String) -> void:
	if not OS.has_feature("editor"):
		return
	var high: Array = []
	for c in TSBoard.COLS:
		for r in TSBoard.ROWS:
			if board.height(c, r) > board.shell_depth:
				high.append("%d,%d:%d" % [c, r, board.height(c, r)])
	print("[move] L%d %s | past the shell: %s" % [current_level, what, ", ".join(high) if not high.is_empty() else "none"])


func _current_depth() -> int:
	return board.landing_depth(current_offsets(), cursor)


# Picks the outermost piece at a cell of the ball as the one to slide. Only a
# piece of the same type as the one you are about to drop can be picked.
func _select_at(cell: Vector2i) -> void:
	var id := board.top_piece(cell.x, cell.y)
	selected = id if board.can_slide(id, cur_type) else TSBoard.HOLE


func _has_selection() -> bool:
	return board.can_slide(selected, cur_type)


# Push the picked piece one cell across the ball. Blockers in the way are
# smashed; any other Tetris piece stops it. A slide only moves pieces --
# anything left unsupported falls, but nothing is matched; matches come from
# drops. Sliding is not a drop, so it never costs a life.
func _slide(dir: Vector2i) -> void:
	if not _has_selection():
		return
	var slid := selected
	var res := board.slide(selected, dir)
	_trace("slide %d by %s: %s" % [slid, dir, "moved" if bool(res["moved"]) else "blocked"])
	if not bool(res["moved"]):
		return
	if int(res["smashed"]) > 0:
		view.spawn_clear_fx(res["fx"])
	view.rebuild()
	if _tutorial.on_step("slide"):
		_tutorial.gate_passed()
	if board.has_escape(_escape_size()):
		_win()
	_refresh_piece()
	_refresh_hud()


## The level a booster is taught on (TSProfile.booster_unlock_level), on the
## journey: there that booster is
## free and endless, retries too, so a lost lesson egg never runs it dry. What
## the player holds is left alone (and free uses count for no quest).
func _free_booster(id: String) -> bool:
	return not is_daily and not is_challenge and current_level == TSProfile.booster_unlock_level(id)


func _boosters_left(id: String) -> int:
	return FREE_BOOSTERS if _free_booster(id) else TSProfile.booster_count(id)


## Arms or stows a bomb. With none left, the empty button offers an ad (one
## bomb) or a coin buy, the way Duckdoku's empty boosters do.
func _toggle_bomb() -> void:
	if _boosters_left("bomb") <= 0:
		bomb_armed = false
		_open_ad("bomb")
	else:
		bomb_armed = not bomb_armed
		_kick_button(_btn_bomb)
		if bomb_armed:
			# Armed: the fuse catches with a puff of sparks and the bomb shivers.
			var r := _btn_bomb.get_global_rect()
			_fx.burst(r.position + Vector2(r.size.x * 0.78, r.size.y * 0.16), FUSE_SPARKS, 12, 300.0, 0.45, 5.0, 400.0)
			var shiver := _btn_bomb.create_tween()
			for k in 4:
				shiver.tween_property(_btn_bomb, "rotation", 0.14 * (1.0 if k % 2 == 0 else -1.0), 0.05)
			shiver.tween_property(_btn_bomb, "rotation", 0.0, 0.06)
		if bomb_armed and _tutorial.on_step("arm_bomb"):
			_tutorial.gate_passed()
	_refresh_piece()
	_refresh_hud()


## The Any Piece (saved under the booster's old id, "swap"): turns the piece
## you hold into a one-cell wild block (TSBoard.WILD) that becomes whichever
## piece makes the biggest match where it lands -- so any pair on the ball is
## a match waiting for it. It is aimed at the best spot to start. With nothing
## to match anywhere, or already in hand, nothing is spent. Empty, it offers
## an ad or a coin buy, like the bomb.
func _use_any_piece() -> void:
	if _rocks_flying:
		return
	if _boosters_left("swap") <= 0:
		_refresh_hud()
		_open_ad("swap")
		return
	if cur_type == TSBoard.WILD:
		return
	var pick := board.best_piece([TSBoard.WILD])
	if int(pick["kind"]) == TSBoard.HOLE:
		return
	if not _free_booster("swap"):
		TSProfile.add_boosters("swap", -1)
		TSProfile.record_quest_event("booster")
		TSProfile.save()
	cur_type = TSBoard.WILD
	cursor = pick["at"]
	selected = TSBoard.HOLE
	_gesture = Gesture.NONE
	_clamp_cursor()
	_face(_piece_centre())
	_animate_swap_in()
	TSSfx.play("magic")
	TSHaptics.light()
	_refresh_piece()
	_refresh_hud()


## Rocks: fires ROCKS_PER_SHOT rocks from the button at the biggest
## near-matches showing (TSBoard.rock_targets), and each finishes its match
## when it lands. Like the bomb, it never costs a life.
func _fire_rocks() -> void:
	if _rocks_flying:
		return
	if _boosters_left("rocks") <= 0:
		_refresh_hud()
		_open_ad("rocks")
		return
	var targets := board.rock_targets(ROCKS_PER_SHOT, cursor)
	if targets.is_empty():
		return
	if not _free_booster("rocks"):
		TSProfile.add_boosters("rocks", -1)
		TSProfile.record_quest_event("booster")
		TSProfile.save()
	# The launcher kicks back with a puff of dust as the rocks leave it.
	_kick_button(_btn_rocks)
	var muzzle := _btn_rocks.get_global_rect().get_center()
	for k in 5:
		_fx.puff(muzzle + Vector2(randf_range(-30.0, 30.0), randf_range(-20.0, 10.0)), ROCK_DUST, 16.0, 0.5, Vector2(randf_range(-50.0, 50.0), -60.0))
	_throw_rocks(muzzle, targets)
	TSSfx.play("rock_launch")
	_refresh_hud()


## Rocks in flight from `from` (a screen point) -- one to each group of
## `targets`, a block of it showing on top -- and when the last lands, the
## strike (_rocks_land). Drops wait while they fly.
func _throw_rocks(from: Vector2, targets: Array) -> void:
	_rocks_flying = true
	_rocks_shot += 1
	var shot := _rocks_shot
	var flights: Array = []
	var spots: Array = []    # where each lands on the egg (unit, from its middle), for the wobble
	for group in targets:
		var aim := from
		var spot := _camera.position.normalized()
		for id in group:
			var cols: Array = board.plate_cols[id]
			var v: Vector2i = cols[cols.size() / 2]
			if board.top_piece(v.x, v.y) == int(id):
				var top := TSBoardView.cell_transform(v.x, v.y, float(board.cells[v.x][v.y].size())).origin
				aim = _camera.unproject_position(top)
				spot = top.normalized()
				break
		flights.append(aim)
		spots.append(spot)
	var landed := [0]
	for i in flights.size():
		var rock := TSIcon.make("rocks", 64.0)
		rock.size = Vector2(64.0, 64.0)
		rock.pivot_offset = Vector2(32.0, 32.0)
		rock.position = from - Vector2(32.0, 32.0)
		_hud.add_child(rock)
		var tw := rock.create_tween()
		tw.tween_interval(0.08 * i)
		tw.tween_callback(func() -> void: TSSfx.play("rock_fly", randf_range(0.92, 1.1)))
		tw.set_parallel(true)
		tw.tween_property(rock, "position", (flights[i] as Vector2) - Vector2(32.0, 32.0), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(rock, "rotation", TAU * 1.5, 0.38)
		tw.tween_property(rock, "scale", Vector2.ONE * 0.7, 0.38)
		# A trail of dust behind it as it flies.
		var trail := func(_t: float) -> void:
			if randf() < 0.4:
				_fx.puff(rock.position + rock.size * 0.5, ROCK_DUST, 9.0, 0.4)
		tw.tween_method(trail, 0.0, 1.0, 0.38)
		tw.set_parallel(false)
		var hit: Vector2 = flights[i]
		var hit_dir: Vector3 = spots[i]
		tw.tween_callback(func() -> void:
			# It lands: a dusty impact, chips flying, and a small jolt.
			TSSfx.play("rock_hit", randf_range(0.9, 1.08))
			for k in 5:
				_fx.puff(hit + Vector2(randf_range(-24.0, 24.0), randf_range(-16.0, 16.0)), ROCK_DUST, 18.0, 0.55, Vector2(randf_range(-70.0, 70.0), -40.0))
			_fx.burst(hit, [Color(0.6, 0.58, 0.64), Color(0.74, 0.7, 0.78)], 10, 420.0, 0.5, 5.0, 900.0)
			_shake_screen(0.16)
			_wobble_egg(hit_dir, 0.8, true)
			rock.queue_free()
			landed[0] += 1
			if landed[0] == flights.size():
				if shot == _rocks_shot:
					_rocks_land(targets))


func _rocks_land(targets: Array) -> void:
	_rocks_flying = false
	if state != State.PLAYING or not is_inside_tree():
		return
	var res := board.rock_strike(targets)
	_trace("rocks land on %s: chain %d, pieces %d, geodes cracked %s" % [str(targets), int(res["chain"]), int(res["pieces"]), str(res.get("geode_shots", []))])
	TSSfx.play("chain" if int(res["chain"]) >= 2 else "match")
	TSHaptics.heavy()
	if int(res["pieces"]) > 0:
		TSProfile.record_quest_event("clear", int(res["pieces"]))
	var chain := int(res["chain"])
	best_clear = maxi(best_clear, int(res["pieces"]))
	best_chain = maxi(best_chain, chain)
	view.spawn_clear_fx(res["fx"])
	if chain >= 2:
		view.spawn_popup("CHAIN x%d" % chain, res["fx"])
	TSProfile.save()
	# The ball changed under the held piece: the fair deal still holds.
	cur_type = _fair(cur_type)
	if not _has_selection():
		selected = TSBoard.HOLE
	_clamp_cursor()
	if board.has_escape(_escape_size()):
		_win()
	elif bool(res["overload"]):
		lose_reason = "SHELL OVERLOADED"
		_lose()
	view.rebuild()
	_cheer_combo(res)
	_refresh_piece()
	_refresh_hud()
	_crack_geodes(res)
	if state == State.PLAYING and _blast_lesson_due():
		_blast_card_soon()


## Geodes that cracked open in `res` (TSBoard.geodes) each fire a rock from
## where they stood at the biggest near-matches showing, which land like the
## Rocks booster's -- and can crack more geodes in turn.
func _crack_geodes(res: Dictionary) -> void:
	var shots: Array = res.get("geode_shots", [])
	if shots.is_empty() or state != State.PLAYING:
		return
	var targets := board.geode_targets(shots)
	if targets.is_empty():
		return
	var at: Vector2i = shots[0]
	var from := _camera.unproject_position(TSBoardView.cell_transform(at.x, at.y, float(board.height(at.x, at.y))).origin)
	TSSfx.play("bomb", 1.6)
	TSHaptics.medium()
	_throw_rocks(from, targets)


func _drop() -> void:
	if state != State.PLAYING or _rocks_flying:
		return
	if _pointer != null:
		_pointer.visible = false
	var offsets := current_offsets()
	var landing := cursor
	var bomb_was_armed := bomb_armed and _boosters_left("bomb") > 0
	# A bomb falls exactly where the double-tap was, not on the aimed piece's
	# anchor (a wide piece is centred on the tap, and kept clear of the poles).
	if bomb_was_armed and _drop_cell.x >= 0:
		landing = _drop_cell
	var landing_at := _screen_of_cell(landing)   # before the drop changes the surface there

	var res: Dictionary
	if bomb_was_armed:
		# The bomb is spent now, but goes off only once it has fallen onto the
		# egg (_drop_bomb), and the drop finishes then.
		bomb_armed = false
		if not _free_booster("bomb"):
			TSProfile.bomb_count -= 1
			TSProfile.record_quest_event("booster")
		_drop_bomb(landing, landing_at)
		_refresh_hud()
		return
	else:
		# Level 1: a drop that would pile the shell past TSBoard.MAX_STACK, with
		# no match to bring it down, is turned away rather than losing the egg.
		var depth := board.landing_depth(offsets, landing)
		if _forgiving() and depth >= TSBoard.MAX_STACK and board.combo_preview(offsets, landing, cur_type, depth) == 0:
			TSSfx.play("miss")
			TSHaptics.light()
			_point_to_match()   # the arrow shows where it can go instead
			return
		var wild := cur_type == TSBoard.WILD
		var was_depth := _current_depth()
		if not view.hidden_plates.is_empty():
			# A drop while the Keeper's rubble is still falling: the rocks are
			# on the board already, so show them now rather than let the piece
			# land on one not drawn yet.
			view.hidden_plates.clear()
			view.rebuild()
		var spots := board.footprint_cells(offsets, landing).map(_screen_of_cell)   # before the drop changes the surface
		var blind := _in_thick_fog() and board.blind(offsets, landing, cur_type, was_depth)
		res = board.place_and_resolve(offsets, landing, cur_type, _current_depth())
		_trace("drop kind %d at %s depth %d: chain %d, pieces %d, geodes cracked %s" % [cur_type, landing, was_depth, int(res["chain"]), int(res["pieces"]), str(res.get("geode_shots", []))])
		drops += 1
		if _has_piece_limit():
			pieces_left -= 1   # a booster's bomb or rocks cost no piece
		var grew := int(res.get("vine_grew", TSBoard.HOLE))
		if grew != TSBoard.HOLE:
			_vines_spread(grew)
		var act: Dictionary = res.get("boss", {})
		if not act.is_empty():
			_boss_acted(act)
		if wild:
			# The Any Piece lands: a burst of every colour where it becomes one.
			_fx.burst(landing_at, TSFxLayer.RAINBOW, 24, 620.0, 0.7, 9.0, 0.0, true)
			_fx.ring(landing_at, Color.WHITE, 16.0, 150.0, 0.35)
			TSSfx.play("rainbow")
		if int(res["chain"]) == 0:
			var had := lives
			if blind:
				_free_misses += 1   # a guess the fog forced: no heart
			_missed()
			if lives == had:
				_show_free_miss(spots)
		else:
			# The clear speaks for itself: blocks fly off the ball, and a
			# chain is called out as it floats up.
			TSSfx.play("chain" if int(res["chain"]) >= 2 else "match")
			TSHaptics.light()
			if int(res["chain"]) >= 2:
				_creature.react(TSCreature.Mood.HAPPY)
	_finish_drop(res)


## A fog level (TSLevels.is_fog_level): most of the egg is hidden, so a drop
## beside the fog that may match for all the player can see never costs a heart.
func _in_thick_fog() -> bool:
	return TSLevels.is_fog_level(current_level) and not is_daily and not is_challenge and not is_boss_fight


## A drop that matched nothing costs a heart, and the last one loses the egg
## (once the drop has finished) -- except on levels 1 to UNLIMITED_LIVES_THROUGH
## (_unlimited_lives), where misses are free. Levels 1 (_forgiving) and 2
## (_second_egg) also point the next piece at a match.
func _missed() -> void:
	if _forgiving():
		TSSfx.play("miss")
		TSHaptics.light()
		_point_next = true   # the arrow points the next piece at a match (_finish_drop)
		return
	if _unlimited_lives():
		TSSfx.play("miss")
		TSHaptics.light()
		if _second_egg():
			_point_next = true
		return
	if _free_misses > 0:
		_free_misses -= 1
		TSSfx.play("miss")
		TSHaptics.light()
		return
	lives -= 1
	TSSfx.play("heartbreak" if lives <= 0 else "miss")   # the last heart breaks
	_creature.react(TSCreature.Mood.SCARED)
	TSHaptics.medium()
	_heart_wobble()
	_break_heart(lives)
	if lives <= 0:
		lose_reason = "OUT OF LIVES"


## Level 1, before the first drop (_point_first), after every drop and after a
## drop turned away, and level 2 after a miss: aims the held piece at its
## best match on the ball, turns the egg to face it and bounces an arrow over
## it (_track_pointer). False, and nothing changed, if it can match nowhere.
func _point_to_match() -> bool:
	var pick := board.best_piece([cur_type])
	if int(pick["pieces"]) < TSBoard.MIN_MATCH:
		return false
	cursor = pick["at"]
	selected = TSBoard.HOLE
	_clamp_cursor()
	_face(_piece_centre())
	_refresh_piece()
	if _pointer == null:
		_pointer = _make_pointer()
		_hud.add_child(_pointer)
	_pointer_at = cursor
	_pointer.visible = true
	if _in_first_lesson():
		_lesson_aim = cursor
		_lesson_glow = board.match_preview(current_offsets(), cursor, cur_type, _current_depth())
	return true


## Level 1, before the first drop: the arrow over a match for the held piece
## -- once the walkthrough is done, or at once when it was seen before.
func _point_first() -> void:
	await get_tree().process_frame   # the HUD laid out (the note sits under the hearts)
	await get_tree().process_frame
	if not is_inside_tree() or not _forgiving() or drops > 0 or state != State.PLAYING:
		return
	_point_to_match()


## A fat down arrow in pink and ink, bobbing; its tip is at the node's origin.
func _make_pointer() -> Node2D:
	var root := Node2D.new()
	var arrow := Node2D.new()
	root.add_child(arrow)
	var pts := PackedVector2Array([Vector2(-22, -120), Vector2(22, -120), Vector2(22, -54), Vector2(50, -54),
		Vector2(0, 0), Vector2(-50, -54), Vector2(-22, -54)])
	var fill := Polygon2D.new()
	fill.polygon = pts
	fill.color = HEART_ALIVE
	fill.antialiased = true
	arrow.add_child(fill)
	# A fingertip on the point, so the prompt reads as a finger as well as an arrow.
	var tip := Polygon2D.new()
	var tip_pts := PackedVector2Array()
	for i in 14:
		var a := TAU * float(i) / 14.0
		tip_pts.append(Vector2(cos(a), sin(a)) * 16.0 + Vector2(0, 6))
	tip.polygon = tip_pts
	tip.color = HEART_ALIVE
	tip.antialiased = true
	arrow.add_child(tip)
	var line := Line2D.new()
	line.points = pts
	line.closed = true
	line.width = 7.0
	line.default_color = TSToon.INK
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.antialiased = true
	arrow.add_child(line)
	var bob := arrow.create_tween().set_loops()
	bob.tween_property(arrow, "position:y", -24.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	bob.tween_property(arrow, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	return root


## Every frame: the arrow stays over the aimed piece as the egg turns, and
## goes once the aim moves, a piece drops or the egg is over.
func _track_pointer() -> void:
	if _pointer == null or not _pointer.visible:
		return
	var lesson := _in_first_lesson()
	if lesson:
		if state != State.PLAYING or _any_card_open() or _lesson_aim.x < 0:
			_pointer.visible = false
			return
	elif cursor != _pointer_at or state != State.PLAYING or _any_card_open() or _tutorial.visible:
		_pointer.visible = false
		return
	var at := _lesson_aim if lesson else cursor
	var cells := board.footprint_cells(current_offsets(), at)
	var x := 0.0
	var top := INF
	for c in cells:
		var p := _screen_of_cell(c)
		x += p.x
		top = minf(top, p.y)
	_pointer.position = Vector2(x / float(cells.size()), top - 24.0)


## Level 1 cannot be lost: a miss costs no heart, and a drop that would
## overload the shell is turned away. A new player is still finding out what a
## drop does, and in 1.3.1 most who started it lost it within seconds, three
## careless drops in, and never came back. Not the Daily Egg or a challenge.
func _forgiving() -> bool:
	return current_level == 1 and not is_daily and not is_challenge


## Level 2 keeps teaching: its first miss in an egg is free, and every miss
## points the next piece at a match, though the player aims the rest alone. In
## 1.3.2, with level 1 won by following the arrow, 31 of the 45 who started level
## 2 lost it at least once and only 18 won it. Not the Daily Egg or a challenge.
func _second_egg() -> bool:
	return current_level == 2 and not is_daily and not is_challenge


## The first levels never take a heart: a miss is free, so a new player can't
## run out of lives while learning. Not the Daily Egg or a challenge.
func _unlimited_lives() -> bool:
	return current_level <= UNLIMITED_LIVES_THROUGH and not is_daily and not is_challenge


## A bomb falls from the top of the screen onto `cell` (`at` on screen),
## spinning and trailing fuse sparks, and blows up as it lands. While it falls
## it counts as a rock in flight: drops and boosters wait, and a restart or a
## resumed ball cancels it.
func _drop_bomb(cell: Vector2i, at: Vector2) -> void:
	_rocks_flying = true
	_rocks_shot += 1
	var shot := _rocks_shot
	var bomb := TSIcon.make("bomb", BOMB_DROP_PX)
	bomb.size = Vector2.ONE * BOMB_DROP_PX
	bomb.pivot_offset = bomb.size * 0.5
	bomb.position = Vector2(at.x, -BOMB_DROP_PX) - bomb.size * 0.5
	_hud.add_child(bomb)
	_hud.move_child(bomb, _fx.get_index())
	var trail := func(_t: float) -> void:
		_fx.burst(bomb.position + bomb.size * Vector2(0.78, 0.16), FUSE_SPARKS, 1, 120.0, 0.3, 4.0, 200.0)
	var fall := bomb.create_tween()
	fall.set_parallel(true)
	fall.tween_property(bomb, "position", at - bomb.size * 0.5, BOMB_DROP_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(bomb, "rotation", 0.6, BOMB_DROP_SECONDS)
	fall.tween_method(trail, 0.0, 1.0, BOMB_DROP_SECONDS)
	fall.set_parallel(false)
	# A squash as it hits, then it goes off.
	fall.tween_property(bomb, "scale", Vector2(1.3, 0.7), 0.05)
	fall.tween_callback(func() -> void:
		bomb.queue_free()
		if shot == _rocks_shot:
			_bomb_lands(cell, at))


func _bomb_lands(cell: Vector2i, at: Vector2) -> void:
	_rocks_flying = false
	if state != State.PLAYING or not is_inside_tree():
		return
	var res := board.detonate(cell, 2)
	_bomb_blast(at)
	_wobble_egg(TSBoardView.cell_transform(cell.x, cell.y, 0.0).origin.normalized(), 1.7, true)
	_creature.react(TSCreature.Mood.SCARED, 1.0)   # startled
	TSSfx.play("bomb")
	TSHaptics.heavy()
	if _tutorial.on_step("blast"):
		_tutorial.gate_passed()
	_finish_drop(res)


## Everything after a drop's (or a bomb's) clear: the quests, the chain
## call-out, a bomb earned, the next piece dealt, and a win or a loss.
func _finish_drop(res: Dictionary) -> void:
	_update_creature()
	if int(res["pieces"]) > 0:
		TSProfile.record_quest_event("clear", int(res["pieces"]))

	# A chain reaction gets its call-out.
	var pieces := int(res["pieces"])
	var chain := int(res["chain"])
	best_clear = maxi(best_clear, pieces)
	best_chain = maxi(best_chain, chain)
	view.spawn_clear_fx(res["fx"])
	if chain >= 2:
		view.spawn_popup("CHAIN x%d" % chain, res["fx"])
	TSProfile.save()


	cur_type = _fair(next_type)
	next_type = _deal()
	_animate_deal()
	if not _has_selection():
		selected = TSBoard.HOLE   # the drop may have destroyed the picked piece
	_clamp_cursor()

	if board.has_escape(_escape_size()):
		_win()
	elif lose_reason != "":
		_lose()
	elif bool(res["overload"]):
		lose_reason = "SHELL OVERLOADED"
		_lose()
	elif _has_piece_limit() and pieces_left <= 0:
		_buy_piece_with_heart()

	# Level 1 guides every move: the next piece aimed at a match, the arrow over it.
	# Level 2 only after a miss (and never over its sliding lesson).
	var point := _point_next
	_point_next = false
	_on_first_pop(chain)
	if state == State.PLAYING and (_forgiving() or (point and _second_egg() and not _tutorial.visible)):
		_point_to_match()

	view.rebuild()
	_cheer_combo(res)
	_refresh_piece()
	_refresh_hud()
	_crack_geodes(res)


## A combo big enough (BIG_CHAIN waves, or BIG_CLEAR pieces) has the critters
## behind the egg cheer (TSCritterStage.cheer).
func _cheer_combo(res: Dictionary) -> void:
	if state == State.PLAYING and _stage != null and (int(res["chain"]) >= BIG_CHAIN or int(res["pieces"]) >= BIG_CLEAR):
		_stage.cheer()


## Whether this egg counts its pieces: all but the first few levels
## (TSLevels.piece_budget is 0 there: unlimited). Challenges count theirs too.
func _has_piece_limit() -> bool:
	return _piece_budget() > 0


## The pieces this egg starts with: a challenge's TSLevels.CHALLENGE_PIECES, else
## the level's own budget (0: no counter).
func _piece_budget() -> int:
	if is_boss_fight:
		return (TSLevels.BOSS_LESSON_PIECES if _boss_lesson else TSLevels.BOSS_PIECES) + TSTunables.get_int("piece_budget_extra")
	return TSLevels.CHALLENGE_PIECES if is_challenge else TSLevels.piece_budget(current_level, is_daily)


## Out of pieces with the egg still shut: a heart buys one more piece, dealt
## at random (no fair deal, no lean to the common piece). With no heart left
## to spend, the egg is lost.
func _buy_piece_with_heart() -> void:
	lives -= 1
	TSSfx.play("heartbreak" if lives <= 0 else "miss")
	_creature.react(TSCreature.Mood.SCARED)
	TSHaptics.medium()
	_heart_wobble()
	_break_heart(lives)
	if lives <= 0:
		lose_reason = "OUT OF PIECES"
		_lose()
		return
	pieces_left = 1
	var kinds: Array = level["pieces"]
	cur_type = int(kinds[randi() % kinds.size()])
	_animate_deal()   # the bought piece drops into the tray
	if not TSProfile.pieces_intro_seen:
		_start_pieces_intro.call_deferred()


## The piece counter, "12 pieces left": the one in hand included, coral under PIECES_WARN.
## With no piece limit it shows an infinity sign over "pieces".
func _refresh_pieces() -> void:
	if _pieces_pill == null:
		return
	_pieces_pill.visible = state == State.PLAYING
	var limited := _has_piece_limit()
	_pieces_label.visible = limited
	_pieces_inf.visible = not limited
	if not limited:
		_pieces_word.text = "pieces"
		(_pieces_pill.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = PIECES_PILL_COLOR
		_pieces_word.add_theme_color_override("font_color", TSUI.MUTED)
		return
	var shown := maxi(pieces_left - _pieces_pending, 0)
	_pieces_label.text = str(shown)
	_pieces_word.text = "piece left" if shown == 1 else "pieces left"
	# Under PIECES_WARN left, the counter turns coral to warn (with a pop as it turns).
	var warn := shown < PIECES_WARN
	var pill_sb := _pieces_pill.get_theme_stylebox("panel") as StyleBoxFlat
	var was_warn := pill_sb.bg_color == PIECES_WARN_COLOR
	pill_sb.bg_color = PIECES_WARN_COLOR if warn else PIECES_PILL_COLOR
	_pieces_label.add_theme_color_override("font_color", Color(0.75, 0.16, 0.24) if warn else TSUI.INK)
	_pieces_word.add_theme_color_override("font_color", Color(0.6, 0.25, 0.3) if warn else TSUI.MUTED)
	if warn and not was_warn and _pieces_pill.visible:
		_pieces_pill.pivot_offset = _pieces_pill.size * 0.5
		var pop := _pieces_pill.create_tween()
		pop.tween_property(_pieces_pill, "scale", Vector2.ONE * 1.2, 0.1)
		pop.tween_property(_pieces_pill, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## The counter's infinity sign: a lemniscate, thick ink, centred in its box.
func _draw_infinity() -> void:
	var c := _pieces_inf.size * 0.5
	var pts := PackedVector2Array()
	for i in 65:
		var t := TAU * i / 64.0
		var d := 1.0 + sin(t) * sin(t)
		pts.append(c + Vector2(cos(t) / d * 26.0, sin(t) * cos(t) / d * 30.0))
	_pieces_inf.draw_polyline(pts, TSUI.INK, 6.0, true)


func _refresh_piece() -> void:
	for child in _ghost_root.get_children():
		child.queue_free()
	_hide_aim_bubble()
	_miss_x_on = false
	if _miss_x != null:
		_miss_x.visible = false
	if state != State.PLAYING:
		return

	if _gesture == Gesture.SLIDING and _has_selection():
		_show_slide_target()
	else:
		_show_aim()
	_draw_piece_boxes()


# The held piece in the middle of its tray, and the next piece centred over
# the tray. A piece is redrawn only when it changes, and left where it is
# while a deal animation is moving it.
func _draw_piece_boxes() -> void:
	# On the last piece there is no next one: another costs a heart, and comes at random.
	_next_box.visible = not _has_piece_limit() or pieces_left > 1
	if _drawn_hold != cur_type:
		_drawn_hold = cur_type
		_hold_box.size = _draw_piece(_hold_box, cur_type, current_offsets(), HOLD_PX)
		_hold_box.pivot_offset = _hold_box.size * 0.5
	if _drawn_next != next_type:
		_drawn_next = next_type
		_next_box.size = _draw_piece(_next_box, next_type, TSBoard.SHAPES[next_type]["offsets"], NEXT_PX)
		_next_box.pivot_offset = _next_box.size * 0.5
	if _dealing():
		return
	_hold_box.position = _hold_rest()
	_hold_box.scale = Vector2.ONE
	_next_box.position = _next_rest()
	_next_box.modulate.a = 1.0


func _hold_rest() -> Vector2:
	return (Vector2(TRAY_SIZE, TRAY_SIZE) - _hold_box.size) * 0.5


func _next_rest() -> Vector2:
	return Vector2(_inset_left + PIECE_COLUMN_X + (TRAY_SIZE - _next_box.size.x) * 0.5, _next_mid_y - _next_box.size.y * 0.5)


func _dealing() -> bool:
	for tw in _deal_tweens:
		if (tw as Tween).is_valid() and (tw as Tween).is_running():
			return true
	return false


func _stop_deal_animation() -> void:
	for tw in _deal_tweens:
		if (tw as Tween).is_valid():
			(tw as Tween).kill()
	_deal_tweens.clear()
	_hold_tray.position.y = _tray_top
	# An Any Piece cut off mid-flight: the tray it was flying to shows again.
	_hold_box.modulate.a = 1.0
	if is_instance_valid(_swap_flyer):
		_swap_flyer.queue_free()


# After a drop: the next piece falls from its slot into the tray, growing to
# full size on the way, lands with a squash, hops once and settles, and the
# tray dips under it. Then the new next piece drops into the empty slot from
# above with a small bounce.
func _animate_deal() -> void:
	_stop_deal_animation()
	_draw_piece_boxes()
	var slot_centre := Vector2(_inset_left + PIECE_COLUMN_X + TRAY_SIZE * 0.5, _next_mid_y) - _hold_tray.position
	var rest := _hold_rest()
	_hold_box.scale = Vector2.ONE * (NEXT_PX / HOLD_PX)
	_hold_box.position = slot_centre - _hold_box.size * 0.5

	var fall := create_tween()
	fall.set_parallel(true)
	fall.tween_property(_hold_box, "position", rest, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(_hold_box, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fall.set_parallel(false)
	fall.tween_property(_hold_box, "scale", Vector2(1.18, 0.8), 0.06)
	fall.set_parallel(true)
	fall.tween_property(_hold_box, "scale", Vector2(0.92, 1.1), 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fall.tween_property(_hold_box, "position", rest - Vector2(0.0, 12.0), 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fall.set_parallel(false)
	fall.set_parallel(true)
	fall.tween_property(_hold_box, "position", rest, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(_hold_box, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_deal_tweens.append(fall)

	var dip := create_tween()
	dip.tween_interval(0.2)
	dip.tween_property(_hold_tray, "position:y", _tray_top + 5.0, 0.06).set_ease(Tween.EASE_OUT)
	dip.tween_property(_hold_tray, "position:y", _tray_top, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_deal_tweens.append(dip)

	var coming := _next_rest()
	_next_box.position = coming - Vector2(0.0, 56.0)
	_next_box.modulate.a = 0.0
	var drop_in := create_tween()
	drop_in.tween_interval(0.14)
	drop_in.set_parallel(true)
	drop_in.tween_property(_next_box, "position", coming, 0.38).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	drop_in.tween_property(_next_box, "modulate:a", 1.0, 0.14)
	_deal_tweens.append(drop_in)


# The Any Piece: its icon leaves the button and swoops up and over to the
# hold tray, spinning and trailing colourful sparkles, then lands in the tray
# with a pop, a burst and a ring.
func _animate_swap_in() -> void:
	_stop_deal_animation()
	_draw_piece_boxes()
	_kick_button(_btn_swap)
	var from := _btn_swap.get_global_rect().get_center()
	var to := _hold_box.get_global_rect().get_center()
	var peak := (from + to) * 0.5 + Vector2(140.0, -180.0)   # an arc up and over the egg's edge
	_swap_flyer = TSIcon.make("swap", 92.0)
	_swap_flyer.size = Vector2(92.0, 92.0)
	_swap_flyer.pivot_offset = Vector2(46.0, 46.0)
	_swap_flyer.position = from - _swap_flyer.size * 0.5
	_hud.add_child(_swap_flyer)
	_hud.move_child(_swap_flyer, _fx.get_index())   # just under the sparkles it trails
	_hold_box.modulate.a = 0.0
	var flyer := _swap_flyer
	var step := func(t: float) -> void:
		var p: Vector2 = from.lerp(peak, t).lerp(peak.lerp(to, t), t)
		flyer.position = p - flyer.size * 0.5
		flyer.rotation = t * TAU
		flyer.scale = Vector2.ONE * lerpf(1.0, 0.75, t)
		if randf() < 0.6:
			_fx.sparkle(p, TSFxLayer.RAINBOW[randi() % TSFxLayer.RAINBOW.size()], 10.0, 0.45)
	var fly := create_tween()
	fly.tween_method(step, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fly.tween_callback(func() -> void:
		flyer.queue_free()
		_hold_box.modulate.a = 1.0
		_hold_box.scale = Vector2.ONE * 0.5
		_fx.burst(to, TSFxLayer.RAINBOW, 18, 420.0, 0.6, 9.0, 0.0, true)
		_fx.ring(to, Color.WHITE, 20.0, 110.0, 0.35))
	fly.tween_property(_hold_box, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_deal_tweens.append(fly)


# Your piece, aimed as a translucent footprint lying on the shell exactly where
# it will drop in -- the reference footage shows an outline on the surface,
# not a piece hanging in the air. Bright when the drop will match, dim when it
# will not: a miss costs a life, so the player should never have to guess.
func _show_aim() -> void:
	var cols := board.footprint_cells(current_offsets(), cursor)
	var depths: Array = []
	for _c in cols:
		depths.append(float(_current_depth()))
	aim_combo = board.combo_preview(current_offsets(), cursor, cur_type, _current_depth())
	# The Any Piece's footprint wears the colour it will turn into there.
	var shown := board.wild_kind(current_offsets(), cursor, _current_depth()) if cur_type == TSBoard.WILD else cur_type
	if cur_type == TSBoard.WILD and _near_fog(cols):
		shown = TSBoard.WILD   # it would give away the colours hidden under the fog
	# Fog hides what is under it, the aim's glow included: near a cloud the
	# footprint is plain unless it is a miss whatever the hidden colours are.
	if aim_combo > 0 and not _near_fog(cols):
		_ghost_root.add_child(view.make_plate(shown, cols, depths, 0.85, 0.45))
		if _aim_help():
			_light_match(board.match_preview(current_offsets(), cursor, cur_type, _current_depth()))
			_show_aim_bubble(cols, "match")
	elif _near_fog(cols) and board.could_match(current_offsets(), cursor, cur_type, _current_depth()):
		_ghost_root.add_child(view.make_plate(shown, cols, depths, 0.45, 0.0))
	else:
		# A miss: the footprint goes grey, an X across it.
		_ghost_root.add_child(view.make_plate(shown, cols, depths, 0.45, 0.0, MISS_GREY))
		_show_miss_x(cols)
		if _aim_help() and not _miss_is_free():   # the X says enough when it costs nothing
			_show_aim_bubble(cols, "miss")
	# Level 1's lesson keeps the target glowing until the first pop, even while
	# the piece is aimed somewhere else.
	if _in_first_lesson() and not _lesson_glow.is_empty():
		_light_match(_lesson_glow)


# -- a miss's X ------------------------------------------------------------------------
# A drop that won't match shows its footprint grey, with an X over it.
const MISS_GREY := Color(0.62, 0.6, 0.64)
var _miss_x: Control
var _miss_x_cols: Array = []
var _miss_x_on := false   # the aim is a miss: the X shows whenever nothing covers it
var _peek: Control
var _peek_cell := Vector2i(-1, -1)   # the shell cell the Level 1-3 Milky peeks from


func _show_miss_x(cols: Array) -> void:
	if bomb_armed or state != State.PLAYING:
		return
	if _miss_x == null:
		_miss_x = Control.new()
		_miss_x.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_miss_x.draw.connect(func() -> void:
			var r := _miss_x.size.x * 0.5
			var c := _miss_x.size * 0.5
			# A free miss (levels 1-5, and the first misses on 6/7/12/15) is a
			# soft dashed ring, not a white X that reads as "wrong" or "close".
			if _miss_is_free():
				var ring_r := r * 0.62
				_miss_x.draw_circle(c, ring_r, Color(1.0, 0.97, 0.92, 0.22), true, -1.0, true)
				for k in 8:
					var a0 := TAU * float(k) / 8.0 + 0.10
					var a1 := TAU * (float(k) + 0.62) / 8.0
					_miss_x.draw_arc(c, ring_r, a0, a1, 10, Color(TSToon.INK, 0.50), r * 0.16, true)
					_miss_x.draw_arc(c, ring_r, a0, a1, 10, Color(1.0, 0.96, 0.88, 0.92), r * 0.09, true)
				return
			# Two rounded strokes, white and inked, over a soft shadow.
			for layer in [[Vector2(0, r * 0.08), Color(TSToon.INK, 0.18), 0.4], [Vector2.ZERO, Color(TSToon.INK, 0.6), 0.36], [Vector2.ZERO, Color(1, 1, 1, 0.8), 0.22]]:
				var off: Vector2 = layer[0]
				var w: float = r * float(layer[2])
				for d in [Vector2(1, 1), Vector2(1, -1)]:
					var a: Vector2 = c + off - d * r * 0.6
					var b: Vector2 = c + off + d * r * 0.6
					_miss_x.draw_line(a, b, layer[1], w, true)
					_miss_x.draw_circle(a, w * 0.5, layer[1], true, -1.0, true)
					_miss_x.draw_circle(b, w * 0.5, layer[1], true, -1.0, true))
		_hud.add_child(_miss_x)
		_hud.move_child(_miss_x, 0)   # under the rest of the HUD
	_miss_x_cols = cols
	_miss_x_on = true
	_place_miss_x()


## Over the middle of the footprint, as big as its narrower side, following the egg.
func _place_miss_x() -> void:
	if _miss_x == null:
		return
	# Shown while the aim is a miss, but not over a card or a walkthrough.
	_miss_x.visible = _miss_x_on and not _miss_x_cols.is_empty() and state == State.PLAYING and not bomb_armed and not _any_card_open() and not _tutorial.visible
	if not _miss_x.visible:
		return
	var lo := Vector2(INF, INF)
	var hi := -lo
	var mid := Vector2.ZERO
	for col in _miss_x_cols:
		var at := _screen_of_cell(col)
		mid += at
		lo = Vector2(minf(lo.x, at.x), minf(lo.y, at.y))
		hi = Vector2(maxf(hi.x, at.x), maxf(hi.y, at.y))
	mid /= float(_miss_x_cols.size())
	# A cell's span is about a step between neighbours; a lone cell gets a fixed size.
	var side := clampf(minf(hi.x - lo.x, hi.y - lo.y) + 70.0, 70.0, 130.0)
	_miss_x.size = Vector2(side, side)
	_miss_x.position = mid - _miss_x.size * 0.5
	_miss_x.queue_redraw()


# -- the aim bubble -------------------------------------------------------------------
# Over where the piece would land (on the first AIM_HELP_THROUGH levels), a
# bubble says what the drop will do: a green tick on a match, a red cross and
# a heart on a miss that would cost one. Hidden under fog (it would give the
# colours away) and while a bomb is armed. A miss that costs nothing has only its
# X while aiming; "Free miss" pops up once the piece has landed (_show_free_miss).
var _aim_bubble: PanelContainer
var _aim_bubble_icon: TSIcon
var _free_miss: PanelContainer   # "Free miss", over a piece that just landed without a match
var _aim_bubble_heart: TSIcon
var _aim_bubble_kind := ""
var _aim_bubble_cols: Array = []
var _aim_tail: Control
var _aim_bubble_on := false   # there is an aim to judge: the bubble shows whenever nothing covers it
## The first levels' aiming help -- the bubble and the lit match -- through
## this level; after it, the plain bright-or-faint footprint alone.
const AIM_HELP_THROUGH := 10


func _aim_help() -> bool:
	return current_level <= AIM_HELP_THROUGH and not is_daily and not is_challenge


const AIM_BUBBLE_LIFT := 64.0   # how far over the landing spot it floats
const POINTER_CLEARANCE := 96.0   # more lift when the walkthrough's arrow is under it
const AIM_BUBBLE_COLOURS := {"match": Color(0.55, 0.86, 0.55), "miss": Color(1.0, 0.5, 0.5), "free": Color(0.62, 0.82, 1.0)}


func _show_aim_bubble(cols: Array, kind: String) -> void:
	if bomb_armed or state != State.PLAYING:
		return
	if _aim_bubble == null:
		_aim_bubble = PanelContainer.new()
		_aim_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var row := TSUI.hbox(6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_aim_bubble.add_child(row)
		_aim_bubble_icon = TSIcon.make("check", 46)
		_aim_bubble_heart = TSIcon.make("heart", 40)
		for c in [_aim_bubble_icon, _aim_bubble_heart]:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
			(c as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(c)
		_hud.add_child(_aim_bubble)
		_aim_tail = Control.new()
		_aim_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_aim_tail.size = Vector2(30, 18)
		_aim_tail.draw.connect(func() -> void:
			var fill: Color = AIM_BUBBLE_COLOURS.get(_aim_bubble_kind, Color.WHITE)
			var pts := PackedVector2Array([Vector2(0, 0), Vector2(30, 0), Vector2(15, 18)])
			_aim_tail.draw_colored_polygon(pts, fill)
			_aim_tail.draw_polyline(PackedVector2Array([Vector2(1, 2), Vector2(15, 17), Vector2(29, 2)]), TSToon.INK, 3.0, true))
		_hud.add_child(_aim_tail)
	_aim_bubble_cols = cols
	if kind != _aim_bubble_kind:
		_aim_bubble_kind = kind
		_aim_bubble.add_theme_stylebox_override("panel", TSUI.sb(AIM_BUBBLE_COLOURS[kind], 99, 3, 3, 10))
		_aim_tail.queue_redraw()
		_aim_bubble_icon.set_icon("check" if kind == "match" else "close")
		_aim_bubble_heart.visible = kind != "match"
		# A pop as it changes.
		_aim_bubble.pivot_offset = _aim_bubble.size * 0.5
		_aim_bubble.scale = Vector2.ONE * 0.6
		_aim_bubble.create_tween().tween_property(_aim_bubble, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_aim_bubble.reset_size()
	_aim_bubble_on = true
	_place_aim_bubble()


## Whether a miss now would cost no heart.
func _miss_is_free() -> bool:
	return _unlimited_lives() or _free_misses > 0


func _clear_free_miss() -> void:
	if is_instance_valid(_free_miss):
		_free_miss.free()


const FREE_MISS_SECONDS := 1.1   # how long it stays before it fades


## A piece landed without a match and cost nothing: "Free miss" pops up where
## it landed, then floats off. The next aim's bubble waits for it.
func _show_free_miss(spots: Array) -> void:
	_clear_free_miss()
	var mid := 0.0
	var top := INF
	for p: Vector2 in spots:
		mid += p.x / float(spots.size())
		top = minf(top, p.y)
	var note := PanelContainer.new()
	_free_miss = note
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill := TSUI.sb(AIM_BUBBLE_COLOURS["free"], 99, 3, 3, 10)
	pill.content_margin_left = 22.0
	pill.content_margin_right = 18.0
	note.add_theme_stylebox_override("panel", pill)
	var row := TSUI.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(row)
	for c: Control in [TSUI.label("Free miss", 36), TSIcon.make("heart", 40)]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(c)
	_hud.add_child(note)
	note.reset_size()
	note.pivot_offset = note.size * 0.5
	note.position = Vector2(mid - note.size.x * 0.5, top - AIM_BUBBLE_LIFT - note.size.y)
	note.scale = Vector2.ONE * 0.6
	var t := note.create_tween()
	t.tween_property(note, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(FREE_MISS_SECONDS)
	t.tween_property(note, "position:y", note.position.y - 40.0, 0.25)
	t.parallel().tween_property(note, "modulate:a", 0.0, 0.25)
	t.tween_callback(note.queue_free)


func _hide_aim_bubble() -> void:
	_aim_bubble_on = false
	if _aim_bubble != null:
		_aim_bubble.visible = false
		_aim_tail.visible = false


## Over the middle of the aimed footprint, following the egg as it turns.
func _place_aim_bubble() -> void:
	if _aim_bubble == null:
		return
	# Shown while there is an aim to judge, but not over a card or a walkthrough.
	_aim_bubble.visible = _aim_bubble_on and not is_instance_valid(_free_miss) and not _aim_bubble_cols.is_empty() and state == State.PLAYING and not bomb_armed and not _any_card_open() and not _tutorial.visible
	_aim_tail.visible = _aim_bubble.visible
	if not _aim_bubble.visible:
		return
	var mid := Vector2.ZERO
	var top := INF
	for col in _aim_bubble_cols:
		var at := _screen_of_cell(col)
		mid += at
		top = minf(top, at.y)
	mid /= float(_aim_bubble_cols.size())
	_aim_bubble.pivot_offset = _aim_bubble.size * 0.5
	# Over the walkthrough's arrow when it points here too (levels 1 and 2).
	var lift := AIM_BUBBLE_LIFT + (POINTER_CLEARANCE if _pointer != null and _pointer.visible else 0.0)
	_aim_bubble.position = Vector2(mid.x - _aim_bubble.size.x * 0.5, top - lift - _aim_bubble.size.y)
	_aim_tail.visible = true
	_aim_tail.position = Vector2(mid.x - 15.0, _aim_bubble.position.y + _aim_bubble.size.y - 3.0)


const MATCH_GLOW_BOB := 0.012   # how far the lit match rises off the egg at the top of its bob (a share of its size)

# A matching aim lights up the pieces already on the egg that would pop with
# it: a glowing skin over each, bobbing gently up off the shell and back, so
# the whole match shows before the drop. (Scaling the layer about the egg's
# centre lifts it straight out from the shell.)
func _light_match(ids: Array) -> void:
	if ids.is_empty():
		return
	var lit := Node3D.new()
	for id in ids:
		var pcols: Array = board.plate_cols[id]
		var pdepths: Array = []
		for _c in pcols:
			pdepths.append(float(board.depth_of(id)) + 0.3)   # just over its top face
		lit.add_child(view.make_plate(int(board.plate_kind[id]), pcols, pdepths, 0.55, 0.9))
	_ghost_root.add_child(lit)
	var bob := lit.create_tween().set_loops()
	bob.tween_property(lit, "scale", Vector3.ONE * (1.0 + MATCH_GLOW_BOB), 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bob.tween_property(lit, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# While a piece is held your own piece is put away, and the held piece glows
# instead.
func _show_slide_target() -> void:
	var cols: Array = board.plate_cols[selected]
	var depths: Array = []
	for _c in cols:
		depths.append(float(board.depth_of(selected)))
	_ghost_root.add_child(view.make_plate(int(board.plate_kind[selected]), cols, depths, 0.8, 0.6))


# The holding tray: a sunken paper dish with a soft ink rim, so the piece in
# it reads as held rather than just drawn.
func _tray_style() -> StyleBoxFlat:
	var s := TSUI.sb(Color(0.96, 0.89, 0.80), 24, TSUI.BORDER, 0, 0)
	s.border_width_top = TSUI.BORDER + 5   # the inner lip at the top: sunken
	s.shadow_color = Color(TSToon.INK, 0.18)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0.0, 3.0)
	return s


# The piece drawn flat, the way it looks on the ball: one rounded shape in
# its colour with an ink outline. Each block is a panel that is rounded and
# inked only on the sides where the piece ends, so the blocks join up.
# Returns the drawn piece's size, for centring it.
func _draw_piece(box: Control, kind: int, offsets: Array, px: float) -> Vector2:
	for child in box.get_children():
		child.queue_free()
	# The Any Piece is one cell; drawn at one cell it would be a speck, so the
	# tray shows its booster art, big enough to read as the wild block.
	if kind == TSBoard.WILD:
		var art := TSIcon.make("swap", px * 3.0)
		art.size = Vector2.ONE * px * 3.0
		box.add_child(art)
		return art.size
	var min_x := 99
	var max_x := -99
	var min_y := 99
	var max_y := -99
	for o in offsets:
		var v: Vector2i = o
		min_x = mini(min_x, v.x)
		max_x = maxi(max_x, v.x)
		min_y = mini(min_y, v.y)
		max_y = maxi(max_y, v.y)
	var ink := maxi(3, int(round(px * 0.15)))
	var round_px := int(round(px * 0.35))
	for o in offsets:
		var v: Vector2i = o
		# Board +y is up the ball; screen y runs down.
		var left := offsets.has(v + Vector2i(-1, 0))
		var right := offsets.has(v + Vector2i(1, 0))
		var up := offsets.has(v + Vector2i(0, 1))
		var down := offsets.has(v + Vector2i(0, -1))
		var style := StyleBoxFlat.new()
		style.bg_color = TSBoardView.TYPE_COLORS[kind]
		style.border_color = TSToon.INK
		style.border_width_left = 0 if left else ink
		style.border_width_right = 0 if right else ink
		style.border_width_top = 0 if up else ink
		style.border_width_bottom = 0 if down else ink
		style.corner_radius_top_left = 0 if left or up else round_px
		style.corner_radius_top_right = 0 if right or up else round_px
		style.corner_radius_bottom_left = 0 if left or down else round_px
		style.corner_radius_bottom_right = 0 if right or down else round_px
		style.anti_aliasing = true
		var block := Panel.new()
		block.add_theme_stylebox_override("panel", style)
		block.position = Vector2(float(v.x - min_x) * px, float(max_y - v.y) * px)
		block.size = Vector2(px, px)
		block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(block)
		# A little shine near the top-left of the piece, like the ones on the ball.
		if not left and not up:
			var shine := Panel.new()
			var s_style := StyleBoxFlat.new()
			s_style.bg_color = Color(1.0, 1.0, 1.0, 0.7)
			s_style.set_corner_radius_all(int(px * 0.15))
			shine.add_theme_stylebox_override("panel", s_style)
			shine.position = Vector2(px * 0.22, px * 0.22)
			shine.size = Vector2(px * 0.3, px * 0.18)
			shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
			block.add_child(shine)
	return Vector2(max_x - min_x + 1, max_y - min_y + 1) * px


func _refresh_hud() -> void:
	_note_ties()
	_refresh_goal()
	_refresh_boss()
	_refresh_bomb_button()
	for i in _hearts.size():
		_hearts[i].color = HEART_ALIVE if i < lives else HEART_LOST


# The booster buttons. The bomb is paper when idle, butter yellow while armed;
# every booster is faded and "+" with none left (a tap then offers more), and
# hidden until its unlock level (TSProfile).
func _refresh_bomb_button() -> void:
	var bg := TSBoardView.TYPE_COLORS[TSBoard.I_FLAT] if bomb_armed else TSToon.PAPER
	var normal := _panel_style(bg)
	normal.set_corner_radius_all(62)
	normal.set_border_width_all(4)
	normal.border_color = TSToon.INK
	for style in ["normal", "hover", "pressed", "disabled"]:
		_btn_bomb.add_theme_stylebox_override(style, normal)
	var have := _boosters_left("bomb")
	_btn_bomb.self_modulate.a = 1.0 if have > 0 else 0.55
	_bomb_badge.text = FREE_BADGE if _free_booster("bomb") else (str(have) if have > 0 else "+")
	_btn_bomb.visible = state == State.PLAYING and TSProfile.bombs_unlocked
	for pair in [[_btn_swap, "swap"], [_btn_rocks, "rocks"]]:
		var btn: Button = pair[0]
		var id: String = pair[1]
		var style := _panel_style(TSToon.PAPER)
		style.set_corner_radius_all(62)
		style.set_border_width_all(4)
		for s in ["normal", "hover", "pressed", "disabled"]:
			btn.add_theme_stylebox_override(s, style)
		var count := _boosters_left(id)
		btn.self_modulate.a = 1.0 if count > 0 else 0.55
		(_booster_badges[id] as Label).text = FREE_BADGE if _free_booster(id) else (str(count) if count > 0 else "+")
		btn.visible = state == State.PLAYING and TSProfile.booster_unlocked(id)
	_refresh_streak_pill()
	_refresh_timer()
	_refresh_pieces()


## A challenge's clock runs while the egg is in play -- not while paused, a
## card or a lesson is up, or the critter is escaping -- and at 0 the
## challenge is lost.
func _tick_challenge(delta: float) -> void:
	if not is_challenge or is_boss_fight or state != State.PLAYING or _escaping or _any_card_open() or _tutorial.visible:
		return
	var before := ceili(challenge_left)
	challenge_left -= delta
	if ceili(challenge_left) != before:
		_refresh_timer()
		if before <= 10 and before > 0:
			TSSfx.play("tick")
	if challenge_left <= 0.0:
		challenge_left = 0.0
		lose_reason = "TIME'S UP"
		_lose()


## A challenge's clock: m:ss, red in its last 30 seconds.
func _refresh_timer() -> void:
	if _timer_pill == null:
		return
	_timer_pill.visible = is_challenge and not is_boss_fight and state == State.PLAYING
	var secs := ceili(maxf(challenge_left, 0.0))
	_timer_label.text = "%d:%02d" % [secs / 60, secs % 60]
	_timer_label.add_theme_color_override("font_color", TSUI.CORAL if secs <= 30 else TSUI.INK)


## Whether this ball is on the win streak's path: a level from 7 on -- not
## the Daily Egg or a challenge, which neither count nor break it.
func _streak_level() -> bool:
	return not is_daily and not is_challenge and TSProfile.win_streak_counts(current_level)

func _refresh_streak_pill() -> void:
	if _streak_pill == null:
		return
	_streak_pill.visible = false   # no streak pill on the HUD any more: the level-start banner says the run
	_streak_label.text = str(TSProfile.win_streak)


## At a level's start on a win streak: a banner, then the tier's rocks
## (TSProfile.win_streak_rocks) thrown from the streak pill at the best
## near-matches (as the Rocks booster throws them), each finishing its match
## where it lands.
## They wait for any lesson the level opens with (rocks could break the very
## piece it points at), and are dropped if the ball is restarted meanwhile.
func _streak_rocks() -> void:
	var ball := _ball_seq
	await get_tree().create_timer(0.5).timeout
	if not await _streak_clear(ball):
		return
	var rocks := TSProfile.win_streak_rocks()
	if rocks <= 0 or state != State.PLAYING:
		return
	var in_pill := _goal_pill != null and _goal_pill.visible
	if in_pill:
		_goal_face(true, rocks)
	else:
		_streak_banner(rocks)
	_fly_streak_pieces()
	await get_tree().create_timer(STREAK_ROCK_DELAY - SLING_PULL_SECONDS).timeout
	if not await _streak_clear(ball) or state != State.PLAYING or _rocks_flying:
		if ball == _ball_seq:
			_goal_face(false)
		return
	# A slingshot springs up beside the egg and pulls back, then lets fly.
	var sling: Control = null
	if not board.rock_targets(rocks, cursor).is_empty():
		sling = _sling_make(rocks)
		await get_tree().create_timer(SLING_PULL_SECONDS).timeout
		if ball != _ball_seq or state != State.PLAYING or _rocks_flying or not is_inside_tree():
			if is_instance_valid(sling):
				sling.queue_free()
			if ball == _ball_seq:
				_goal_face(false)
			return
	_streak_rocks_due = false
	var targets := board.rock_targets(rocks, cursor)
	if not targets.is_empty():
		_throw_rocks(_sling_release(sling) if is_instance_valid(sling) else _streak_from(), targets)
		TSSfx.play("rock_launch")
	elif is_instance_valid(sling):
		sling.queue_free()
	# Its work done, the pill turns back to the goal.
	await get_tree().create_timer(STREAK_GOAL_HOLD).timeout
	if ball == _ball_seq and is_inside_tree():
		_goal_face(false, 0, true)




const HUD_SLIDE_AFTER := 0.55   # into a win: the pencil has struck the last goal
const HUD_SLIDE_SECONDS := 0.35

## A win clears the stage for the escape: once the pencil has struck the last
## goal, the goal pill, the hearts, LEVEL N, the pause button and the piece
## counter fly up off the top and the piece trays (with their arrow) off the
## left. They come back for the next egg
## (_slide_hud_back).
func _slide_hud_away() -> void:
	if _hud_slide != null and _hud_slide.is_valid():
		_hud_slide.kill()
	_hud_slide = create_tween()
	_hud_slide.tween_interval(HUD_SLIDE_AFTER)
	_hud_slide.tween_callback(func() -> void:
		if state != State.WON:
			return
		var off := _inset_left + PIECE_COLUMN_X + TRAY_SIZE + 60.0
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		for n: Control in _tray_nodes + _top_nodes + [_under_hearts]:
			if not _hud_slid.has(n):
				_hud_slid[n] = n.position
		for n: Control in _tray_nodes:
			tw.tween_property(n, "position:x", (_hud_slid[n] as Vector2).x - off, HUD_SLIDE_SECONDS)
		tw.tween_property(_under_hearts, "position:y", -_under_hearts.size.y - 40.0, HUD_SLIDE_SECONDS)
		for n: Control in _top_nodes:
			tw.tween_property(n, "position:y", (_hud_slid[n] as Vector2).y - _top - 260.0, HUD_SLIDE_SECONDS)
		_hud_slide = tw)


func _slide_hud_back() -> void:
	if _hud_slide != null and _hud_slide.is_valid():
		_hud_slide.kill()
	# Each piece is back in its own spot at once (lessons may point at it), and
	# pops in there: fading up and springing to size, one after another.
	var k := 0
	for n: Control in _hud_slid:
		if is_instance_valid(n):
			n.position = _hud_slid[n]
			var full := n.scale
			n.pivot_offset = n.size * 0.5
			n.scale = full * 0.8
			n.modulate.a = 0.0
			var tw := n.create_tween().set_parallel(true)
			tw.tween_property(n, "modulate:a", 1.0, 0.18).set_delay(0.05 * k)
			tw.tween_property(n, "scale", full, 0.32).set_delay(0.05 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			k += 1
	_hud_slid.clear()

const STREAK_GOAL_HOLD := 1.1   # the streak's face stays this long after its rocks fly

## The goal pill's face: the goal (the GOAL tag over its rows), or for a
## moment at a level's start the win streak (a coral STREAK tag, a flame,
## "Win streak 3!" and what it brings). `flip` turns it over like a card.
func _goal_face(streak: bool, rocks := 0, flip := false) -> void:
	if _goal_streak == null or _goal_streak.visible == streak:
		return
	var swap := func() -> void:
		if streak:
			for c in _goal_streak.get_children():
				c.queue_free()
			var flame := TSIcon.make("flame", 44)
			flame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_goal_streak.add_child(flame)
			var words := TSUI.vbox(0)
			words.add_child(TSUI.label("Win streak %d!" % TSProfile.win_streak, 26, TSUI.CORAL))
			var gift := "Here comes a rock!" if rocks == 1 else "Here come %d rocks!" % rocks
			if TSProfile.win_streak_pieces() > 0 and _has_piece_limit():
				gift += "  +%d pieces" % TSProfile.win_streak_pieces()
			words.add_child(TSUI.label(gift, 20, TSUI.INK))
			_goal_streak.add_child(words)
		_goal_streak.visible = streak
		_goal_rows.visible = not streak
		var tag_label: Label = _goal_tag.get_meta("label")
		tag_label.text = "STREAK" if streak else "GOAL"
		_goal_tag.add_theme_stylebox_override("panel", TSUI.sb(TSUI.CORAL if streak else TSUI.BUTTER, 99, 2, 0, 12))
		tag_label.add_theme_color_override("font_color", Color.WHITE if streak else TSUI.INK)
	if not flip and not streak:
		swap.call()
		return
	# Turned over: squashed flat, the other face, and back with a bounce.
	_goal_box.pivot_offset = _goal_box.size * 0.5
	var tw := _goal_box.create_tween()
	tw.tween_property(_goal_box, "scale:y", 0.0, 0.12).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		swap.call()
		_goal_box.reset_size()
		_goal_box.pivot_offset = _goal_box.size * 0.5
		TSSfx.play("shimmer" if streak else "tap"))
	tw.tween_property(_goal_box, "scale:y", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Where a win streak's rocks and bonus pieces fly from: the goal pill under
## the hearts, or the middle heart when it is hidden.
## The win streak's slingshot: a wooden Y with a red band springs up at the
## screen's right, aimed at the egg, and over SLING_PULL_SECONDS draws its
## band back with the rocks in its pouch. _sling_release lets fly.
const SLING_PULL_SECONDS := 0.6
const SLING_SCALE := 0.9
const SLING_WOOD := Color(0.76, 0.5, 0.28)
const SLING_BAND := Color(0.88, 0.3, 0.34)
func _sling_make(rocks: int) -> Control:
	var sling := Control.new()
	sling.name = "Slingshot"
	sling.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sling.size = Vector2(160.0, 230.0)
	sling.pivot_offset = Vector2(80.0, 130.0)   # the fork's joint
	sling.set_meta("pull", 0.0)
	var egg := _camera.unproject_position(view.global_position)
	var joint := Vector2(_hud.size.x - 140.0, egg.y - 380.0)   # up in the open sky, right of the egg
	sling.position = joint - sling.pivot_offset
	sling.rotation = 0.0   # standing upright
	# the band draws back straight away from the egg, so it aims at it
	sling.set_meta("back", (joint - egg).normalized())
	var stone := TSIcon.make("rocks", 76.0 if rocks <= 1 else 86.0)
	stone.size = stone.custom_minimum_size
	stone.name = "Stone"
	sling.add_child(stone)
	sling.draw.connect(func() -> void: _sling_draw(sling))
	_fx.add_sibling(sling)
	_sling_pull(sling, 0.0)
	sling.scale = Vector2.ZERO
	var tw := sling.create_tween()
	tw.tween_property(sling, "scale", Vector2.ONE * SLING_SCALE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: _sling_pull(sling, v), 0.0, 1.0, SLING_PULL_SECONDS - 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return sling


## Where the pouch sits (local): between the fork's tips at rest, drawn back
## straight away from the egg at full pull, so the band aims at it (negative
## overshoots toward the egg on the release).
func _sling_pouch(sling: Control, v: float) -> Vector2:
	return Vector2(80.0, 56.0) + (sling.get_meta("back", Vector2.DOWN) as Vector2) * v * 110.0


func _sling_pull(sling: Control, v: float) -> void:
	sling.set_meta("pull", v)
	var stone := sling.get_node_or_null("Stone") as Control
	if stone != null:
		stone.position = _sling_pouch(sling, v) - stone.size * 0.5
	sling.queue_redraw()


func _sling_draw(sling: Control) -> void:
	var tip_l := Vector2(34.0, 50.0)
	var tip_r := Vector2(126.0, 50.0)
	var joint := Vector2(80.0, 130.0)
	var foot := Vector2(80.0, 222.0)
	var pouch := _sling_pouch(sling, float(sling.get_meta("pull", 0.0)))
	# the frame: an outlined wooden Y
	for pass_ in 2:
		var w := 26.0 if pass_ == 0 else 16.0
		var col := TSUI.INK if pass_ == 0 else SLING_WOOD
		for seg in [[joint, foot], [joint, tip_l], [joint, tip_r]]:
			sling.draw_line(seg[0], seg[1], col, w, true)
		for p in [joint, foot, tip_l, tip_r]:
			sling.draw_circle(p, w * 0.5, col)
	# a grip wrapped round the handle
	for k in 3:
		var y := 168.0 + k * 14.0
		sling.draw_line(Vector2(70.0, y), Vector2(90.0, y + 5.0), Color(TSUI.INK, 0.55), 3.0, true)
	# the band, from each tip to the pouch
	for tip in [tip_l, tip_r]:
		sling.draw_line(tip, pouch, TSUI.INK, 9.0, true)
		sling.draw_line(tip, pouch, SLING_BAND, 5.0, true)
	sling.draw_style_box(TSUI.sb(Color(0.5, 0.3, 0.18), 8, 2, 0, 0), Rect2(pouch - Vector2(22.0, 10.0), Vector2(44.0, 20.0)))


## Lets fly: the band snaps forward past the fork and wobbles still, the stone
## leaves the pouch, and the slingshot shrinks away. Returns the screen point
## the rocks fly from (the fork's mouth).
func _sling_release(sling: Control) -> Vector2:
	var stone := sling.get_node_or_null("Stone") as Control
	if stone != null:
		stone.hide()
	var from := sling.get_global_transform() * _sling_pouch(sling, 0.0)
	var tw := sling.create_tween()
	tw.tween_method(func(v: float) -> void: _sling_pull(sling, v), 1.0, -0.3, 0.07)
	tw.tween_method(func(v: float) -> void: _sling_pull(sling, v), -0.3, 0.0, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(sling, "rotation", sling.rotation - 0.12, 0.08)
	tw.tween_property(sling, "rotation", sling.rotation, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.25)
	tw.tween_property(sling, "scale", Vector2.ZERO, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(sling.queue_free)
	_fx.burst(from, [SLING_BAND, Color.WHITE, ROCK_DUST], 8, 300.0, 0.3, 6.0, 0.0)
	return from


func _streak_from() -> Vector2:
	if _goal_pill != null and _goal_pill.visible:
		return _goal_pill.get_global_rect().get_center()
	return (_hearts[1] as Node2D).global_position


## The win streak's bonus pieces fly in as its banner shows: a "+2" pops out
## of the streak pill, arcs over to the piece counter, and the counter bounces
## as it counts them in.
func _fly_streak_pieces() -> void:
	var bonus := _pieces_pending
	if bonus <= 0 or not _pieces_pill.visible or not _has_piece_limit():
		_pieces_pending = 0
		_refresh_pieces()
		return
	var ball := _ball_seq
	var tag := TSUI.label("+%d" % bonus, 44, TSFX.COL_GAIN)
	tag.add_theme_color_override("font_outline_color", TSToon.PAPER)
	tag.add_theme_constant_override("outline_size", 12)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(tag)
	tag.size = tag.get_combined_minimum_size()
	tag.pivot_offset = tag.size * 0.5
	# Out of the streak's "+2 pieces" words at the goal pill's right end (once
	# the pill has turned to the streak), else the middle of the pill.
	var path := {}
	var aim := func() -> void:
		var from := _streak_from() - tag.size * 0.5
		if _goal_streak != null and _goal_streak.visible:
			var r := _goal_pill.get_global_rect()
			from = Vector2(r.end.x - 70.0, r.end.y - 22.0) - tag.size * 0.5
		var to := _pieces_pill.get_global_rect().get_center() - tag.size * 0.5
		path["from"] = from
		path["to"] = to
		path["lift"] = Vector2((from.x + to.x) * 0.5, minf(from.y, to.y) - 90.0)   # the arc's high point
		tag.position = from
	aim.call()
	tag.scale = Vector2.ZERO
	var tw := tag.create_tween()
	tw.tween_interval(0.5)
	tw.tween_callback(aim)
	tw.tween_property(tag, "scale", Vector2.ONE * 1.25, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(tag, "scale", Vector2.ONE, 0.1)
	tw.tween_method(func(t: float) -> void:
		var from: Vector2 = path["from"]
		var lift: Vector2 = path["lift"]
		tag.position = from.lerp(lift, t).lerp(lift.lerp(path["to"], t), t), 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(tag, "scale", Vector2.ONE * 0.6, 0.6).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		tag.queue_free()
		if ball != _ball_seq or not is_inside_tree():
			return
		_pieces_pending = 0
		_refresh_pieces()
		_pieces_pill.pivot_offset = _pieces_pill.size * 0.5
		var pop := _pieces_pill.create_tween()
		pop.tween_property(_pieces_pill, "scale", Vector2.ONE * 1.25, 0.08)
		pop.tween_property(_pieces_pill, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_fx.burst(_pieces_pill.get_global_rect().get_center(), [TSFX.COL_GAIN, TSUI.MINT, Color.WHITE], 14, 260.0, 0.5, 6.0, 0.0, true)
		TSSfx.play("ding"))


## Waits out a lesson or an open card (pause, an ad prompt); false if the
## ball has gone meanwhile.
func _streak_clear(ball: int) -> bool:
	while is_inside_tree() and ball == _ball_seq and (_tutorial.visible or _any_card_open()):
		if _tutorial.visible:
			await _tutorial.finished
		else:
			await get_tree().create_timer(0.2).timeout
	return is_inside_tree() and ball == _ball_seq


func _streak_banner(rocks: int) -> void:
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_TOP_WIDE)
	holder.offset_top = _top + 104.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := TSUI.card(TSUI.CARD, 22, 12, 2)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := TSUI.hbox(10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(TSIcon.make("flame", 52))
	var text := TSUI.vbox(0)
	text.add_child(TSUI.label("Win streak %d!" % TSProfile.win_streak, 28, TSUI.CORAL))
	text.add_child(TSUI.label("Here comes a rock!" if rocks == 1 else "Here come %d rocks!" % rocks, 22, TSUI.INK))
	if TSProfile.win_streak_pieces() > 0 and _has_piece_limit():
		text.add_child(TSUI.label("+%d pieces on the counter!" % TSProfile.win_streak_pieces(), 22, TSUI.INK))
	row.add_child(text)
	card.add_child(row)
	holder.add_child(card)
	_hud.add_child(holder)
	holder.modulate.a = 0.0
	var t := holder.create_tween()
	t.tween_property(holder, "modulate:a", 1.0, 0.25)
	t.tween_interval(2.6)
	t.tween_property(holder, "modulate:a", 0.0, 0.4)
	t.tween_callback(holder.queue_free)
	TSSfx.play("shimmer")


## The win card's streak line: the run so far, and the next tier's perk --
## "Win 2 more for +2 pieces!" (nothing more at the top tier).
func _streak_line() -> Control:
	var col := TSUI.vbox(0)
	var row := TSUI.hbox(6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(TSIcon.make("flame", 36))
	row.add_child(TSUI.label("Win streak: %d" % TSProfile.win_streak, 26, TSUI.CORAL))
	col.add_child(row)
	var tier := TSProfile.win_streak_tier()
	const PERK := ["", "a free rock", "+{n} pieces", "a 2nd rock"]
	if tier < TSProfile.WIN_STREAK_TIERS.size():
		var more := int(TSProfile.WIN_STREAK_TIERS[tier]) - TSProfile.win_streak
		var perk := str(PERK[tier + 1]).replace("{n}", str(TSProfile.WIN_STREAK_PIECES))
		col.add_child(TSUI.wrap(TSUI.label("Win %d more for %s!" % [more, perk], 20, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
	return col


# -- booster animations -------------------------------------------------------------

## A booster button used: squashed flat for a beat, then a springy bounce back.
func _kick_button(btn: Control) -> void:
	btn.pivot_offset = btn.size * 0.5
	var tw := btn.create_tween()
	tw.tween_property(btn, "scale", Vector2(1.18, 0.82), 0.07)
	tw.tween_property(btn, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## The critter made a run at the shell and bonked into it (TSCreature's
## Mood.BUMP): a hollow knock and the whole egg rocking on the spot, dying
## away. Only the drawing rocks (taps are read off the cells themselves), and
## it is over in a moment.
func _on_creature_bumped(dir: Vector3) -> void:
	if view == null or not _creature.visible:
		return
	TSSfx.play("knock", randf_range(0.7, 0.82))
	_wobble_egg(dir)
	# A puff of dust and a few stars where it hit, if that side is in view.
	var spot := dir * view.max_radius
	if dir.dot(_camera.position.normalized()) > -0.2 and not _camera.is_position_behind(spot):
		var at := _camera.unproject_position(spot)
		_fx.burst(at, [Color(0.95, 0.9, 0.8), Color(0.85, 0.78, 0.66)], 11, 190.0, 0.5, 9.0, 120.0)
		_fx.burst(at, [TSUI.GOLD, Color(1.0, 1.0, 0.85)], 5, 130.0, 0.65, 12.0, 0.0, true)


## A heart lost: the egg jolts, knocked from one side of the view or the
## other (a heart has no spot on the egg to hit from).
## A heart lost: it punches up and shivers, cracks down the middle along a
## jagged line, and its two halves tumble away and fade in a spray of pink
## bits, while the empty grey heart pops in behind them and the hearts left
## flinch. The last heart breaks bigger.
func _break_heart(i: int) -> void:
	if i < 0 or i >= _hearts.size():
		return
	var heart := _hearts[i]
	var holder := heart.get_parent()
	if heart.has_meta("break"):
		(heart.get_meta("break") as Tween).kill()
	var last := i == 0
	var s := 1.12
	var pts := _heart_shape(s)
	# The crack: a zigzag from the bottom point up to the dip, shared by both halves.
	var crack := PackedVector2Array()
	for k in 6:
		var t := float(k) / 5.0
		crack.append(Vector2(0.0 if k == 0 or k == 5 else (3.5 if k % 2 == 1 else -3.5) * s, lerpf(17.0, -5.0, t) * s))
	# Each half: the heart cut by the crack run on up and out to a big box on its side.
	var halves: Array[Node2D] = []
	for dir: float in [-1.0, 1.0]:
		var cutter := crack.duplicate()
		cutter.append_array([Vector2(0.0, -60.0), Vector2(dir * 60.0, -60.0), Vector2(dir * 60.0, 60.0), Vector2(0.0, 60.0)])
		var cut := Geometry2D.intersect_polygons(pts, cutter)
		if cut.is_empty():
			continue
		var poly: PackedVector2Array = cut[0]
		var half := Polygon2D.new()
		half.polygon = poly
		half.color = HEART_ALIVE
		half.antialiased = true
		var rim := Line2D.new()
		rim.points = poly
		rim.closed = true
		rim.width = 4.5
		rim.default_color = TSToon.INK
		rim.joint_mode = Line2D.LINE_JOINT_ROUND
		rim.antialiased = true
		half.add_child(rim)
		half.position = heart.position
		half.z_index = 3   # over the piece counter as they fall
		holder.add_child(half)
		halves.append(half)
	if halves.size() < 2:
		for h in halves:
			h.queue_free()
		return
	# The grey heart waits, shrunk away, to pop in once the halves part.
	heart.scale = Vector2.ZERO
	var tw := create_tween()
	heart.set_meta("break", tw)
	# Punch up and shiver as one heart.
	for h in halves:
		tw.parallel().tween_property(h, "scale", Vector2.ONE * (1.5 if last else 1.35), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for k in 4:
		var r := (0.22 if k % 2 == 0 else -0.22) * (1.0 - k * 0.2)
		tw.tween_property(halves[0], "rotation", r, 0.035)
		tw.parallel().tween_property(halves[1], "rotation", r, 0.035)
	# Crack: the halves fly apart, tumbling, falling and fading.
	tw.tween_callback(func() -> void:
		TSHaptics.light()
		var at := heart.get_global_transform_with_canvas().origin
		_fx.burst(at, [HEART_ALIVE, HEART_ALIVE.lightened(0.3), Color.WHITE], 22 if last else 12, 300.0 if last else 220.0, 0.55, 7.0, 500.0)
		if last:
			_fx.burst(at, [HEART_ALIVE, Color.WHITE], 8, 160.0, 0.5, 10.0, 0.0, true))
	var spread := 34.0 if last else 24.0
	for side in 2:
		var h := halves[side]
		var dir := -1.0 if side == 0 else 1.0
		var to := heart.position + Vector2(dir * spread, 0.0)
		tw.parallel().tween_property(h, "position:x", to.x, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(h, "position:y", heart.position.y + 70.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(h, "rotation", dir * 0.9, 0.5)
		tw.parallel().tween_property(h, "scale", Vector2.ONE * 0.8, 0.5)
		tw.parallel().tween_property(h, "modulate:a", 0.0, 0.3).set_delay(0.2)
	# The empty heart pops in where it was.
	tw.parallel().tween_property(heart, "scale", Vector2.ONE, 0.35).set_delay(0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		for h in halves:
			h.queue_free()
		heart.scale = Vector2.ONE
		heart.remove_meta("break"))
	# The hearts left flinch.
	for j in i:
		var other := _hearts[j]
		var fl := other.create_tween()
		fl.tween_property(other, "scale", Vector2.ONE * 0.8, 0.08)
		fl.tween_property(other, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _heart_wobble() -> void:
	var to_cam := _camera.position.normalized()
	var side := to_cam.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.1 else Vector3.RIGHT
	if randf() < 0.5:
		side = -side
	_wobble_egg((side + to_cam * 0.4).normalized(), 1.0, true)


## The egg rocks on the spot from a knock toward `dir` (unit, from its middle):
## it tips and rocks back and forth, dying away, and for an instant bulges
## toward the spot (a shove from inside: the critter) or, with `dent`, flattens
## there (a hit from outside: a bomb, a rock). `strength` 1 is the critter's
## bonk. A new knock takes over from one still rocking.
func _wobble_egg(dir: Vector3, strength := 1.0, dent := false) -> void:
	if view == null:
		return
	var axis := Vector3.UP.cross(dir)
	axis = axis.normalized() if axis.length() > 0.1 else Vector3.RIGHT
	if dent:
		axis = -axis   # pushed from outside: tips the other way
	if _egg_wobble and _egg_wobble.is_valid():
		_egg_wobble.kill()
	_egg_wobble = create_tween()
	var push := (-1.0 if dent else 1.0) * 0.05 * strength
	_egg_wobble.tween_method(func(t: float) -> void:
		var tip := Basis(axis, 0.13 * strength * sin(t * 26.0) * exp(-t * 5.0))
		var bulge := push * exp(-t * 14.0)
		var k := 1.0 - bulge * 0.4   # a little thinner across, longer toward the knock
		var stretch := Basis(Vector3(k, 0, 0) + dir * dir.x * bulge, Vector3(0, k, 0) + dir * dir.y * bulge, Vector3(0, 0, k) + dir * dir.z * bulge)
		view.basis = tip * stretch, 0.0, 0.8, 0.8)
	_egg_wobble.tween_callback(func() -> void: view.basis = Basis.IDENTITY)


func _shake_screen(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _screen_of_cell(cell: Vector2i) -> Vector2:
	return _camera.unproject_position(TSBoardView.cell_transform(cell.x, cell.y, float(board.height(cell.x, cell.y))).origin)


## Every frame: the camera shake dying away, and -- a few times a second --
## the armed bomb's fuse spitting sparks and the Any Piece shimmering in its tray.
func _animate_boosters(delta: float) -> void:
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 1.6)
		_camera.h_offset = randf_range(-1.0, 1.0) * _shake
		_camera.v_offset = randf_range(-1.0, 1.0) * _shake
	_sparkle_clock += delta
	if _sparkle_clock < 0.12:
		return
	_sparkle_clock = 0.0
	if bomb_armed and _btn_bomb.is_visible_in_tree():
		var r := _btn_bomb.get_global_rect()
		_fx.burst(r.position + Vector2(r.size.x * 0.78, r.size.y * 0.16), FUSE_SPARKS, 2, 140.0, 0.35, 4.0, 300.0)
	if cur_type == TSBoard.WILD and _hold_box.is_visible_in_tree():
		var h := _hold_box.get_global_rect()
		_fx.sparkle(h.position + Vector2(randf() * h.size.x, randf() * h.size.y), TSFxLayer.RAINBOW[randi() % TSFxLayer.RAINBOW.size()], 9.0, 0.5)


## The bomb goes off at `at` (a screen point): a white flash, two shockwaves,
## a spray of sparks falling away, a few puffs of smoke, and a hard shake.
func _bomb_blast(at: Vector2) -> void:
	_fx.flash(Color(1.0, 1.0, 0.92, 0.6), 0.3)
	_fx.ring(at, Color(1.0, 0.72, 0.3), 24.0, 320.0, 0.45)
	_fx.ring(at, Color.WHITE, 12.0, 200.0, 0.3)
	_fx.burst(at, FUSE_SPARKS + [Color(1.0, 0.35, 0.25)], 36, 900.0, 0.7, 7.0, 900.0)
	for i in 6:
		_fx.puff(at + Vector2(randf_range(-40.0, 40.0), randf_range(-30.0, 30.0)), Color(0.55, 0.5, 0.6), 30.0, 0.9, Vector2(randf_range(-60.0, 60.0), -80.0))
	_shake_screen(0.45)



# The classic parametric heart, centred on the origin, `s` pixels per unit.
static func _heart_shape(s: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 32:
		var t := TAU * float(i) / 32.0
		var x := 16.0 * sin(t) * sin(t) * sin(t)
		var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		pts.append(Vector2(x, -y) * s)
	return pts


func _process(delta: float) -> void:
	_animate_boosters(delta)
	_place_aim_bubble()
	_place_miss_x()
	_place_peeking_milky()
	_fly_sleigh()
	_fly_fireworks(delta)
	_place_stage()
	_tick_challenge(delta)
	_storm(delta)
	_track_pointer()
	if state == State.PLAYING and not _any_card_open():
		play_seconds += delta
		TSProfile.lifetime_seconds += delta
		_send_time_marks()
	# A touch held still long enough becomes a hold.
	if _gesture == Gesture.PENDING and Time.get_ticks_msec() - _touch_ms >= int(HOLD_TIME * 1000.0):
		_begin_hold()

	# The camera eases toward where swipes (or a keyboard move, or the win) have
	# pointed it -- quickly while a finger is turning the ball, so it tracks
	# the finger, and gently otherwise.
	var rate := 20.0 if _gesture == Gesture.TURNING else CAM_LAG
	var t := minf(1.0, delta * rate)
	_cam_theta += wrapf(_cam_target_theta - _cam_theta, -PI, PI) * t
	_cam_phi = lerpf(_cam_phi, _cam_target_phi, t)

	var dir := Vector3(
		cos(_cam_phi) * sin(_cam_theta), sin(_cam_phi), cos(_cam_phi) * cos(_cam_theta)
	)
	var want_dist := clampf((10.0 + view.max_radius * 1.6) * BOARD_ZOOM, CAM_DIST_MIN * BOARD_ZOOM, CAM_DIST_MAX)
	_cam_dist = lerpf(_cam_dist, want_dist, minf(1.0, delta * 2.0))
	_camera.position = dir * _cam_dist
	_camera.look_at(Vector3.ZERO, Vector3.UP)
	if view.boss_face != null:
		view.boss_face.rotation.y = _cam_theta   # the wolf glares at the player

	_creature.face_toward(dir, _camera.position)


# Turn the ball so a point on it (in columns and rows) faces the camera.
func _face(at: Vector2) -> void:
	_cam_target_theta = TAU * (at.x + 0.5) / float(TSBoard.COLS)
	_cam_target_phi = lerpf(
		-TSBoardView.LAT_SPAN, TSBoardView.LAT_SPAN, (at.y + 0.5) / float(TSBoard.ROWS)
	) * 0.55


func _unhandled_input(event: InputEvent) -> void:
	# A tap during the escape and the catch skips straight to the win card.
	if state == State.WON and _escaping and _is_tap_down(event) and Time.get_ticks_msec() - _escape_from >= ESCAPE_SKIP_AFTER_MS:
		skip_escape()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_touch_input(event)
		return

	# Keyboard, for playing on desktop. The mouse works too: a click is a tap,
	# since the project turns mouse input into touches.
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed:
		return

	if key.keycode == KEY_ESCAPE or key.keycode == KEY_P:
		if not key.echo:
			if _pause["root"].visible:
				TSUI.conceal(_pause["root"])
			elif state == State.PLAYING:
				_open_pause()
		return
	# Debug builds only: F2 wins the ball, F3 loses it, to try the cards.
	if OS.is_debug_build() and not key.echo and state == State.PLAYING:
		if key.keycode == KEY_F2:
			_debug_win()
			return
		if key.keycode == KEY_F3:
			lives = 0
			lose_reason = "OUT OF LIVES"
			_lose()
			_refresh_hud()
			return
	if key.keycode == KEY_R:
		_restart()
		return
	if state != State.PLAYING or _gesture == Gesture.SLIDING or _any_card_open():
		return

	match key.keycode:
		KEY_A, KEY_LEFT:
			_move(-1, 0)
		KEY_D, KEY_RIGHT:
			_move(1, 0)
		KEY_W, KEY_UP:
			_move(0, 1)
		KEY_S, KEY_DOWN:
			_move(0, -1)
		KEY_SPACE:
			if not key.echo:
				_drop()
		KEY_F:
			if not key.echo:
				_toggle_bomb()
		KEY_G:
			if not key.echo:
				_use_any_piece()
		KEY_T:
			if not key.echo:
				_fire_rocks()


# The whole touch control scheme. One finger at a time: a touch starts out
# PENDING, and becomes a swipe (TURNING) if it moves, a hold if it stays put
# for HOLD_TIME, or a tap if it lifts before either.
func _touch_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.index != 0:
			return
		if touch.pressed:
			if state != State.PLAYING or _any_card_open() or (_tutorial.visible and not _lesson_wants_board()):
				return
			# The on-screen buttons handle their own touches; they are not gestures.
			if _on_booster_button(touch.position) \
					or _pause_btn.get_global_rect().has_point(touch.position):
				return
			_gesture = Gesture.PENDING
			_touch_start = touch.position
			_touch_ms = Time.get_ticks_msec()
			# The sliding lesson grabs the line the moment it is touched: a real
			# finger rarely holds still for HOLD_TIME, and a touch that drifted
			# into a swipe would turn the ball out from under the fixed spotlight.
			if _tutorial.on_step("slide"):
				_grab_lesson_line(touch.position)
			return
		# Lifted.
		var was := _gesture
		_gesture = Gesture.NONE
		match was:
			Gesture.PENDING:
				_tap(touch.position)
			Gesture.SLIDING:
				# The lesson never strands anyone: a drag that let go without the
				# line moving slides it anyway, the nearest way it can go.
				if _tutorial.on_step("slide") and touch.position.distance_to(_touch_start) > MOVE_TOL:
					_slide_any(touch.position - _touch_start)
				selected = TSBoard.HOLE
				_refresh_piece()
				_refresh_hud()
		return

	var drag := event as InputEventScreenDrag
	if drag.index != 0:
		return
	match _gesture:
		Gesture.PENDING, Gesture.IGNORE:
			# While the sliding lesson waits, the ball must not move: its spotlight
			# stays where the line was, and a turned ball would strand the player.
			if _tutorial.on_step("slide"):
				return
			# A hold that grabbed nothing can still turn into a swipe. The second
			# touch of a double-tap may wobble a little more: a hurried tap does.
			var tol := SECOND_TAP_TOL if Time.get_ticks_msec() - _last_tap_ms <= int(DOUBLE_TAP_TIME * 1000.0) else MOVE_TOL
			if drag.position.distance_to(_touch_start) > tol:
				_gesture = Gesture.TURNING
				_turn(drag.position - _touch_start)
		Gesture.TURNING:
			_turn(drag.relative)
		Gesture.SLIDING:
			_slide_drag += drag.relative
			if _tutorial.on_step("slide"):
				# In the lesson half a step is enough, and a blocked way tries the next.
				if _slide_drag.length() >= SLIDE_STEP * 0.5:
					_slide_any(_slide_drag)
					_slide_drag = Vector2.ZERO
			elif _slide_drag.length() >= SLIDE_STEP:
				_slide(_slide_dir(_slide_drag))
				_slide_drag = Vector2.ZERO


# Swiping drags the ball's surface along under the finger: swipe right and
# the ball turns right, swipe down and it tips toward you.
func _turn(pixels: Vector2) -> void:
	_cam_target_theta = wrapf(_cam_target_theta - pixels.x * TURN_RATE, -PI, PI)
	_cam_target_phi = clampf(_cam_target_phi + pixels.y * TURN_RATE, -TILT_LIMIT, TILT_LIMIT)


# One tap aims; a second tap soon after -- near the first, or anywhere on the
# aimed piece -- drops. A tap on the piece where it is already aimed leaves it
# there (it would otherwise re-centre on the tapped cell and shift a cell or
# two, so the double-tap meant to drop it would drop it somewhere else).
func _tap(pos: Vector2) -> void:
	var now := Time.get_ticks_msec()
	var on_piece := _on_aimed_piece(_cell_at(pos))
	# (A bomb lands exactly where the second tap is, so it keeps to taps near the first.)
	var bomb := bomb_armed and _boosters_left("bomb") > 0
	if now - _last_tap_ms <= int(DOUBLE_TAP_TIME * 1000.0) and (pos.distance_to(_last_tap_pos) <= DOUBLE_TAP_DIST or (on_piece and not bomb)):
		_last_tap_ms = -100000   # a third tap starts over rather than dropping again
		_drop_cell = _cell_at(pos)
		_drop()
		_drop_cell = Vector2i(-1, -1)
		return
	_last_tap_ms = now
	_last_tap_pos = pos
	if on_piece and not bomb:
		_check_aim_lesson()   # already aimed here: the tap only readies the drop
		return
	_tap_aim(pos)


## Whether `cell` is one the held piece covers where it is aimed now.
func _on_aimed_piece(cell: Vector2i) -> bool:
	if cell.x < 0 or state != State.PLAYING:
		return false
	return board.footprint_cells(current_offsets(), cursor).has(cell)


# A touch held still: grab the piece under the finger to slide it, if it is
# one you are allowed to slide. Anything else just explains why not.
func _begin_hold() -> void:
	var cell := _cell_at(_touch_start)
	if cell.x < 0:
		_gesture = Gesture.IGNORE
		return
	_select_at(cell)
	_gesture = Gesture.SLIDING if _has_selection() else Gesture.IGNORE
	_slide_drag = Vector2.ZERO
	_last_tap_ms = -100000
	_refresh_piece()
	_refresh_hud()


# Which way across the ball a drag means. The ball is round and can be seen
# from any angle, so "up the screen" is not always "up the ball": project the
# held piece's neighbouring cells onto the screen and take the direction
# that best matches the drag.
func _slide_dir(drag: Vector2) -> Vector2i:
	var cell: Vector2i = board.plate_cols[selected][0]
	var depth := float(board.depth_of(selected))
	var from := _camera.unproject_position(TSBoardView.cell_transform(cell.x, cell.y, depth).origin)
	var best := Vector2i(1, 0)
	var best_dot := -INF
	for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var d: Vector2i = dir
		var to := _camera.unproject_position(
			TSBoardView.cell_transform(board.wrap_col(cell.x + d.x), cell.y + d.y, depth).origin
		)
		var dot := (to - from).normalized().dot(drag.normalized())
		if dot > best_dot:
			best_dot = dot
			best = d
	return best


# A tap on the ball aims your piece so it covers that spot.
func _tap_aim(screen_pos: Vector2) -> void:
	var cell := _cell_at(screen_pos)
	if cell.x < 0:
		return
	var centre := _piece_centre() - Vector2(cursor)
	var before := cursor
	cursor = Vector2i(cell.x - int(round(centre.x)), cell.y - int(round(centre.y)))
	_clamp_cursor()
	# The drop step keeps the glowing aim: a tap elsewhere must not walk the
	# piece off the match the player is about to drop.
	if _tutorial.on_step("drop") and not _covers_lesson():
		cursor = before
		_clamp_cursor()
	_refresh_piece()
	_check_aim_lesson()


# The ball cell under a screen point: cast the touch into the scene and find
# where it meets the ball's outer surface. (-1, -1) for taps off the ball, or on
# the capped poles where there are no cells.
func _cell_at(screen_pos: Vector2) -> Vector2i:
	var o := _camera.project_ray_origin(screen_pos)
	var d := _camera.project_ray_normal(screen_pos)
	var r := view.max_radius
	# The egg has no neat ray formula, so: skip to a sphere that surely holds
	# it, step along the ray until it first dips inside the outer shell
	# (measured back on the sphere the grid is laid out on), then pin the
	# crossing down by bisection.
	var bound := r * (maxf(TSBoardView.EGG_TALL, 1.0 + TSBoardView.EGG_TAPER) + 0.05)
	var b := o.dot(d)
	var disc := b * b - (o.dot(o) - bound * bound)
	if disc < 0.0:
		return Vector2i(-1, -1)
	var t := maxf(0.0, -b - sqrt(disc))
	var t_end := -b + sqrt(disc)
	var outside := t
	var inside := -1.0
	while t <= t_end:
		if TSBoardView.egg_inverse(o + d * t).length() <= r:
			inside = t
			break
		outside = t
		t += 0.05
	if inside < 0.0:
		return Vector2i(-1, -1)
	for _i in 16:
		var mid := (outside + inside) * 0.5
		if TSBoardView.egg_inverse(o + d * mid).length() <= r:
			inside = mid
		else:
			outside = mid
	var p := TSBoardView.egg_inverse(o + d * inside).normalized()
	var theta := atan2(p.x, p.z)
	var phi := asin(clampf(p.y, -1.0, 1.0))
	var col := posmod(int(floor(theta / TAU * TSBoard.COLS)), TSBoard.COLS)
	var row := int(floor((phi + TSBoardView.LAT_SPAN) / (2.0 * TSBoardView.LAT_SPAN) * TSBoard.ROWS))
	if row < 0 or row >= TSBoard.ROWS:
		return Vector2i(-1, -1)
	return Vector2i(col, row)


# The middle of your own piece (not the cursor cell, or a four-wide piece would
# sit off to one side of where you pointed).
func _piece_centre() -> Vector2:
	var offsets := current_offsets()
	var sum := Vector2.ZERO
	for o in offsets:
		var v: Vector2i = o
		sum += Vector2(float(v.x), float(v.y))
	return Vector2(float(cursor.x), float(cursor.y)) + sum / float(offsets.size())


# Only the level's own pieces are ever dealt; blockers are shell-only. How
# often you get the piece most common on the board is set by the difficulty,
# but never the same one more than TSBoard.MAX_DEAL_RUN times running.
func _deal() -> int:
	var kind := board.deal_piece(level["pieces"], float(level.get("common_bias", TSLevels.DIFFICULTIES[difficulty]["common_bias"])), null, TSBoard.deal_avoid(_dealt))
	_dealt.append(kind)
	if _dealt.size() > TSBoard.MAX_DEAL_RUN:
		_dealt.pop_front()
	return kind


# The fair deal: if the piece coming up has nowhere on the ball to make a
# combo but another of the level's pieces does, hand over that one instead.
# Otherwise a miss -- and a lost life -- would be forced, however well you play.
func _fair(kind: int) -> int:
	# A paid-for Any Piece is never dealt away.
	if kind == TSBoard.WILD or not level.get("fair_deal", false) or board.has_combo_spot(kind):
		return kind
	for other in level["pieces"]:
		var alt := int(other)
		if alt != kind and board.has_combo_spot(alt):
			return alt
	return kind


# Size of the square hole, in cells, the creature needs to get out -- set by
# the difficulty, which is the creature's size.
func _escape_size() -> int:
	return int(level.get("escape_size", TSLevels.DIFFICULTIES[difficulty]["escape_size"]))


func _creature_scale() -> float:
	return float(TSLevels.DIFFICULTIES[difficulty]["scale"])


## The critter in the egg: its size (by difficulty) and that size's look.
func _restyle_creature() -> void:
	var s := _creature_scale()
	_creature.scale = Vector3.ONE * s
	_creature.set_kind(TSCreature.kind_for_scale(s))
	if view != null and view.board != null:
		view.critter_scale = s   # the tie-down chains loop round it
		view.cap_style = TSBoardView.BOSS_CAPS if view.board.boss_max > 0 else difficulty   # the egg's top and bottom wear its difficulty (a boss, its fur)
		view.rebuild()


## After every drop: how near the most-dug way out is to open and which way
## it lies, and whether it is down to the last heart -- the creature's moods
## go by them (it pushes harder the nearer it is, and scares more easily).
func _update_creature() -> void:
	var k := _escape_size()
	var best := board.best_escape_patch(k)
	var at: Vector2i = best["at"]
	var open := int(best["open"])
	var mid := Vector2i(board.wrap_col(at.x + k / 2), at.y + k / 2)
	_creature.hope = clampf(float(open) / float(k * k), 0.0, 1.0)
	_creature.hole_dir = TSBoardView.cell_transform(mid.x, mid.y, 0.0).origin.normalized() if open > 0 else Vector3.ZERO
	_creature.nervous = lives <= 1


# The win: a hole big enough is open, so the creature shrinks to fit and flies
# out through it. The camera turns to face the hole, and the win card waits
# until the creature is clear. The rewards are paid at once, before the
# celebration, so leaving mid-animation cannot lose them (as in Duckdoku).
func _win() -> void:
	state = State.WON
	TSAnalytics.level_end(current_level, true, _analytics_kind(), play_seconds, drops, lives, maxi(pieces_left, 0) if _has_piece_limit() else -1)
	if not TSSession.has_saved_game:
		TSSession.forget()
	_creature.react(TSCreature.Mood.HAPPY, 9999.0)
	_escaping = true
	_escape_skipped = false
	_egg_gone = false
	_escape_from = Time.get_ticks_msec()
	get_tree().create_timer(SKIP_HINT_AFTER).timeout.connect(_show_skip_hint)
	_slide_hud_away()
	_pay_win()
	# A slide can open the hole; let go of the held piece.
	_gesture = Gesture.NONE
	selected = TSBoard.HOLE
	var k := _escape_size()
	var at: Vector2i = board.best_escape_patch(k)["at"]
	var mid := Vector2i(board.wrap_col(at.x + k / 2), at.y + k / 2)
	var out := TSBoardView.cell_transform(mid.x, mid.y, 0.0).origin.normalized()
	var boss := board.boss_max > 0
	if boss:
		# The Keeper beaten: it opens its jaws and lets the critter go, straight
		# out at the player between them -- no hole to face.
		_cam_target_phi = 0.0
		out = Vector3(sin(_cam_theta), 0.0, cos(_cam_theta))
		TSSfx.play("unlock")
		TSHaptics.medium()
		# Knocked out first: X eyes and a "!" over its head for a beat. Then all
		# at once its jaws swing open, the shell bursts apart and it goes in a
		# poof -- what's left of it shrinking away once the jaws are open, under
		# the cloud -- and the critter (out of sight till now) pops out.
		_creature.visible = false
		_refresh_boss()
		_refresh_piece()   # no aim during the knock-out
		view.knock_out()
		_boss_exclaim()
		get_tree().create_timer(BOSS_KO_SECONDS).timeout.connect(func() -> void:
			if not is_inside_tree() or _escape_skipped:
				return
			view.open_jaws(BOSS_JAWS_SECONDS)
			_clear_sky()   # the storm lifts with it
			var fx := board.shatter()
			view.rebuild()
			view.spawn_clear_fx(fx)
			TSSfx.play("shatter")
			_boss_poof())
	else:
		_face(Vector2(float(at.x) + float(k - 1) * 0.5, float(at.y) + float(k - 1) * 0.5))

	# The score: a fanfare over ducked music, a wind-up as the critter crouches,
	# a whoosh as it shoots out of the egg (and the popper as the card lands).
	_escape_tween = _creature.create_tween()
	_escape_tween.tween_interval(BOSS_KO_SECONDS + 0.3 if boss else 0.5)
	if boss:
		# The critter pops out of the poof.
		var full := _creature.scale
		_escape_tween.tween_callback(func() -> void:
			_creature.scale = full * 0.05
			_creature.visible = true)
		_escape_tween.tween_property(_creature, "scale", full * 1.3, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_escape_tween.tween_property(_creature, "scale", full, 0.15)
		_escape_tween.tween_interval(0.45)
	_escape_tween.tween_callback(func() -> void: TSSfx.play("windup"))
	_escape_tween.tween_property(_creature, "scale", Vector3.ONE * 0.25, 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_escape_tween.tween_callback(func() -> void: TSSfx.play("whoosh"))
	var clear := out * (view.max_radius + 3.0)   # just outside the shell
	# Out of the hole, then it turns from its 3D self into its flat 2D self,
	# drops, and a gang of critters catches it (one way or another) and runs
	# off with it.
	_escape_tween.tween_property(_creature, "position", clear, 0.45) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_escape_tween.tween_callback(_catch_to_middle)
	TSSfx.play("win")
	TSSfx.duck(3.2)


## Stars (hearts left, +2 for a first attempt), coins for them, chest progress,
## quests, the Eggsperience and level progress -- all banked at the moment of the win.
func _pay_win() -> void:
	TSProfile.settle_boards()
	_win_features = TSNav.features_unlocked()
	_win_first = not is_daily and not is_challenge and is_first_attempt
	_win_prize = 0
	_win_time_left = ceili(maxf(challenge_left, 0.0)) if is_challenge else 0
	var before := TSProfile.coin_count
	var bonus := FIRST_ATTEMPT_STAR_BONUS if is_first_attempt else 0
	_win_stars = TSProfile.add_stars(lives, bonus, difficulty)
	_win_coins = TSProfile.coin_count - before
	_win_materials = TSProfile.win_materials(is_daily)
	TSProfile.add_materials(_win_materials)
	TSAnalytics.earned("Level", "Win", 0, _win_materials)
	_win_chest = "" if is_daily else TSChests.record_win()
	_win_ad_due = false if is_daily or is_challenge else _take_interstitial_skip(_roll_interstitial())
	if _win_ad_due:
		TSAnalytics.event("ad_inter_due", {"level": current_level})   # shown / owed / bought_off should follow
	if is_daily:
		TSProfile.mark_daily_completed()
		TSProfile.record_quest_event("daily_puzzle")
	elif is_boss_fight:
		# The Keeper beaten: the way on is open, and the bonus on top. No level
		# progress, no streak.
		TSProfile.mark_boss_beaten(current_level)
		TSProfile.record_quest_event("win")
		TSProfile.won_since_home = true
		var prize := TSProfile.boost_earned_coins(TSLevels.BOSS_FIGHT_BONUS_COINS)
		TSProfile.coin_count += prize
		TSAnalytics.earned("Boss", "Bonus", prize)
		_win_prize = prize
	elif is_challenge:
		# Beaten against the clock: the bonus on top. No level progress, no streak.
		TSProfile.record_quest_event("win")
		TSProfile.record_quest_event("challenge")
		TSProfile.record_quest_event("challenge_played")
		TSProfile.won_since_home = true
		var prize := TSProfile.boost_earned_coins(TSLevels.CHALLENGE_BONUS_COINS)
		TSProfile.coin_count += prize
		TSAnalytics.earned("Challenge", "Bonus", prize)
		_win_prize = prize   # the challenge card shows it on its own trophy plate
	else:
		TSProfile.record_quest_event("win")
		TSProfile.won_since_home = true
		if _streak_level():
			TSProfile.add_win_streak()
		TSHunt.note_level_reached(current_level + 1)
		TSProfile.last_level = maxi(TSProfile.last_level, current_level + 1)
		Online.push_invite_level()   # an invited friend's climb, up to level 10
		if lives >= LIVES:
			TSProfile.record_quest_event("flawless")
	TSProfile.save()


## Rolled once per win (in _pay_win). A non-payer sees an ad every Nth win
## (interstitial_every_n_wins) from interstitial_from_level on; a payer without
## the No Ads pass every interstitial_payer_every_n_wins from
## interstitial_payer_from_level. The count persists so the rhythm survives a
## restart.
func _roll_interstitial() -> bool:
	# Level 1 never rolls one, even if remote config lowers interstitial_from_level.
	# The first win is not followed by an ad.
	if current_level <= 1:
		return false
	if TSProfile.no_ads:
		return false
	var who := "interstitial_payer_" if TSProfile.is_payer else "interstitial_"
	if current_level < TSTunables.get_int(who + "from_level"):
		return false
	TSProfile.interstitial_win_count += 1
	TSProfile.save()
	return TSProfile.interstitial_win_count % maxi(TSTunables.get_int(who + "every_n_wins"), 1) == 0


## An ad that comes due while the player holds a pass from an earlier
## double-coins ad is skipped, using the pass up.
func _take_interstitial_skip(due: bool) -> bool:
	if due and TSProfile.interstitial_skip:
		TSProfile.interstitial_skip = false
		TSProfile.save()
		TSAnalytics.event("ad_inter_skip_pass", {"level": current_level})
		return false
	return due


func _debug_win() -> void:
	for id in board.plate_kind.keys():
		board._remove_plate(id)
	view.rebuild()
	_win()
	_refresh_piece()
	_refresh_hud()


func _restart() -> void:
	if is_daily:
		_start_daily()
	elif is_boss_fight:
		_start_boss_fight(current_level)
	else:
		_start_level(current_level)


## What TSAnalytics calls this egg.
## Leaving a level mid-play, for Analytics (level_quit): "home" from the pause
## menu, "background" when the app is put away. Once per way per attempt;
## either can still be followed by a win or loss if the player comes back.
func _report_left(how: String) -> void:
	if state != State.PLAYING or _escaping or _left_sent.has(how):
		return
	_left_sent[how] = true
	TSAnalytics.level_quit(current_level, _analytics_kind(), how, play_seconds, drops, lives)


## Play-time marks on the early levels (GameAnalytics only), sent while playing,
## so a player who leaves and never opens the game again still shows how far
## into the level they got.
const TIME_MARKS := [10, 30, 60, 120]
const TIME_MARK_LEVELS := 15

func _send_time_marks() -> void:
	if _time_marks >= TIME_MARKS.size() or current_level > TIME_MARK_LEVELS or _analytics_kind() != "level":
		return
	if play_seconds >= float(TIME_MARKS[_time_marks]):
		TSAnalytics.level_time_mark(current_level, int(TIME_MARKS[_time_marks]))
		_time_marks += 1


func _analytics_kind() -> String:
	if is_boss_fight:
		return "boss"
	return "daily" if is_daily else ("challenge" if is_challenge else "level")


func _lose() -> void:
	state = State.LOST
	TSProfile.add_lifetime("loss")
	if is_challenge and not is_boss_fight:
		TSProfile.record_quest_event("challenge_played")   # played counts, won or lost (the 7-day event)
	TSAnalytics.level_end(current_level, false, _analytics_kind(), play_seconds, drops, lives)
	if not TSSession.has_saved_game:
		TSSession.forget()
	# The win streak ends here -- unless a continue saves the level (_revive).
	if TSProfile.win_streak > 0 and _streak_level():
		_streak_lost = TSProfile.win_streak
		TSProfile.win_streak = 0
		TSProfile.save()
	_refresh_streak_pill()
	_refresh_timer()
	_creature.react(TSCreature.Mood.SCARED, 9999.0)
	# An overloaded egg groans first; then, as the card settles, the sad horn
	# over the music pulled right down.
	var overload := lose_reason == "SHELL OVERLOADED"
	if overload:
		TSSfx.play("groan")
	TSSfx.duck(3.4, -20.0)
	get_tree().create_timer(0.55 if overload else 0.4).timeout.connect(func() -> void:
		if state == State.LOST:
			TSSfx.play("lose"))
	TSHaptics.heavy()
	_refresh_lose_card()
	# The card waits a beat, and its buttons a beat more: a player tapping
	# away at the egg as the last heart goes mustn't land a tap on Give Up
	# or a Continue they never saw.
	_lose_seq += 1
	var seq := _lose_seq
	get_tree().create_timer(LOSE_CARD_DELAY).timeout.connect(func() -> void:
		if state != State.LOST or seq != _lose_seq or not is_inside_tree():
			return
		TSUI.reveal(_lose_card["root"], _lose_card["panel"])
		_shield(_lose_card["root"], LOSE_CARD_LOCK))


## Blocks every tap on root for seconds: a clear cover over it.
func _shield(root: Control, seconds: float) -> void:
	var cover := Control.new()
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.name = "Shield"
	root.add_child(cover)
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if is_instance_valid(cover):
			cover.queue_free())


# -- cards: pause, win, lose, ads --------------------------------------------------

func _build_dialogs(root: Control) -> void:
	_pause = TSUI.dialog(root, 560)
	var pbox: VBoxContainer = _pause["box"]
	pbox.add_child(TSUI.ribbon("Paused", TSUI.SKY, 44, 360.0))
	var resume := TSUI.button("Resume", TSUI.GREEN, 30)
	resume.pressed.connect(func(): TSUI.conceal(_pause["root"]))
	pbox.add_child(resume)
	var restart := TSUI.button("Restart Level", TSUI.BUTTER, 26, Vector2(0, 64))
	_pause["restart"] = restart
	restart.pressed.connect(func():
		TSUI.conceal(_pause["root"])
		is_first_attempt = false
		if _streak_level() and TSProfile.win_streak > 0:
			TSProfile.win_streak = 0   # starting over counts as a loss
			TSProfile.save()
		_restart())
	pbox.add_child(restart)
	var help := TSUI.card(Color(1.0, 0.95, 0.86), 20, 14, 0)
	help.visible = false
	help.add_child(TSUI.wrap(TSUI.label(TSUI.HOW_TO_PLAY, 20), 480))
	# Help sits a step down from Resume and Restart: two quiet buttons side by
	# side, the rules opening under them.
	var help_row := TSUI.hbox(12)
	var help_btn := TSUI.expand(TSUI.button("How to Play", TSUI.CARD, 24, Vector2(0, 60), 4)) as Button
	help_btn.pressed.connect(func(): help.visible = not help.visible)
	help_row.add_child(help_btn)
	var replay := TSUI.expand(TSUI.button("Walkthrough", TSUI.CARD, 24, Vector2(0, 60), 4)) as Button
	replay.pressed.connect(func():
		TSUI.conceal(_pause["root"])
		_start_tutorial())
	help_row.add_child(replay)
	pbox.add_child(help_row)
	pbox.add_child(help)
	pbox.add_child(TSUI.volume_row("music", "Music", "music", 24, 44.0))
	pbox.add_child(TSUI.volume_row("sound", "Sound Effects", "sfx", 24, 44.0))
	pbox.add_child(_toggle_row("vibrate", "Haptics", "haptics_enabled"))
	var home := TSUI.button("Home", TSUI.PINK, 28)
	home.pressed.connect(_go_home)
	pbox.add_child(home)

	_win_card = TSUI.dialog(root, 600)
	_lose_card = TSUI.dialog(root, 580)
	Billing.purchase_result.connect(_on_lose_purchase)
	_ad_card = TSUI.dialog(root, 560)
	_notify_card = TSUI.dialog(root, 560)
	_notify_card["root"].z_index = 60


func _toggle_row(icon: String, text: String, prop: String) -> Control:
	var row := TSUI.hbox(12)
	row.add_child(TSIcon.make(icon, 44))
	row.add_child(TSUI.expand(TSUI.label(text, 24)))
	var on := TSProfile.get_toggle(prop)
	var b := TSUI.button("On" if on else "Off", TSUI.MINT if on else TSUI.GREY, 22, Vector2(110, 56), 4)
	b.pressed.connect(func():
		var now := not TSProfile.get_toggle(prop)
		TSProfile.set_toggle(prop, now)
		TSSfx.apply_settings()
		b.text = "On" if now else "Off"
		TSUI.restyle(b, TSUI.MINT if now else TSUI.GREY, 4)
		if prop == "haptics_enabled" and now:
			TSHaptics.light())
	row.add_child(b)
	return row


func _open_pause() -> void:
	if state != State.PLAYING or _any_card_open():
		return
	bomb_armed = false
	var streak_on := _streak_level() and TSProfile.win_streak > 0
	(_pause["restart"] as Button).text = "Restart (ends your streak)" if streak_on else "Restart Level"
	(_pause["restart"] as Button).visible = not is_challenge or is_boss_fight   # a challenge is played once (a boss fight, till it's won)
	if is_boss_fight:
		(_pause["restart"] as Button).text = "Restart Boss Fight"
	TSUI.reveal(_pause["root"], _pause["panel"])


func _any_card_open() -> bool:
	for d in [_pause, _win_card, _lose_card, _ad_card, _notify_card]:
		if not d.is_empty() and d["root"].visible:
			return true
	return false


func _close_cards() -> void:
	for d in [_pause, _win_card, _lose_card, _ad_card, _notify_card]:
		if not d.is_empty():
			d["root"].visible = false


## Home from the pause menu: the ball is parked for CONTINUE.
func _go_home() -> void:
	_report_left("home")
	_park()
	SceneFlow.go(SceneFlow.HOME)


func _show_win_card() -> void:
	if not is_inside_tree() or state != State.WON:
		return
	for n in get_tree().get_nodes_in_group("star_badge"):
		n.queue_free()
	var box: VBoxContainer = _win_card["box"]
	for c in box.get_children():
		c.queue_free()
	var top := TSUI.hbox(8)
	box.add_child(top)
	top.add_child(TSUI.spacer(60))
	var banner_text := "Rescued!" if is_daily else "Level %d Complete!" % current_level
	var banner_color := TSUI.PINK
	if board.boss_max > 0:
		banner_text = "Boss Defeated!"
		banner_color = TSUI.CORAL
	elif _win_first:
		banner_color = TSUI.GOLD   # still "Level N Complete!", in gold
	elif is_challenge:
		banner_text = "Challenge Beaten!"
		banner_color = TSUI.CORAL
	var banner := TSUI.ribbon(banner_text, banner_color, 40 if is_challenge or board.boss_max > 0 or not is_daily else 48, 420.0)
	banner.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	top.add_child(banner)
	var close := TSUI.close_button()
	close.pressed.connect(_on_win_close)
	top.add_child(close)
	# The early levels' card has no X and no ad: Next Level, and from level 5 a
	# Home button under it. Hidden, not removed, so the banner stays centred.
	var early := _early_win()
	close.modulate.a = 0.0 if early else 1.0
	close.disabled = early
	# The creature that was sealed in the egg: a Milky, safe and sound.
	if board.boss_max > 0:
		_fill_boss_win_top(box)
	elif _win_first:
		_fill_first_win_top(box)
	elif is_challenge:
		_fill_challenge_win_top(box)
	else:
		box.add_child(TSUI.halo(TSIcon.make("milky", 200, _creature.kind + 1, "rescued"), 280.0))
		box.add_child(TSUI.label("You saved a Milky!", 30, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	var rewards := TSUI.card(Color(1.0, 0.95, 0.84), 24, 16, 2)
	var row := TSUI.hbox(28)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	rewards.add_child(row)
	var coin_amount := TSUI.label("0", 34)
	row.add_child(_reward_stack("coin", coin_amount))
	row.add_child(_reward_stack("materials", TSUI.label("+%d" % _win_materials, 34)))
	if _win_features:
		# The stars show the plain count first; the first-try bonus and a Stars
		# Weekend's multiplier then land on it one after the other
		# (_animate_star_bonuses).
		var mult := maxi(TSProfile.star_multiplier(), 1)
		var bonus := FIRST_ATTEMPT_STAR_BONUS if is_first_attempt else 0
		var base := maxi(_win_stars / mult - bonus, 0)
		var star_amount := TSUI.label("+%d" % base, 34)
		var star_stack := _reward_stack("star", star_amount)
		row.add_child(star_stack)
		if bonus > 0 or mult > 1:
			var later := star_amount.create_tween()
			later.tween_interval(STAR_BONUS_DELAY)
			later.tween_callback(func(): _animate_star_bonuses(star_stack.get_child(0) as Control, star_amount, base, bonus, mult))
	if not is_daily and _win_features:
		var chest := TSIcon.make("chest", 64, 0, _win_chest if _win_chest != "" else "common")
		var chest_text := TSUI.label("+1" if _win_chest != "" else "%d/%d" % [TSChests.WINS_PER_CHEST - TSChests.wins_to_next(), TSChests.WINS_PER_CHEST], 30)
		if _win_chest == "":
			chest.modulate.a = 0.45
		var v := TSUI.vbox(2)
		chest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(chest)
		chest_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(chest_text)
		row.add_child(v)
	# The win streak, just above what was earned.
	if not is_daily and not is_challenge and current_level >= 1 and current_level <= 4:
		box.add_child(_early_progress_strip(current_level))
	if _streak_level() and TSProfile.win_streak > 0:
		box.add_child(_streak_line())
	box.add_child(rewards)
	if _welcome_back_tease_due():
		if current_level == 5:
			box.add_child(TSMysteryEgg.win_card_tease())
		else:
			var tease := TSUI.card(TSUI.BUTTER, 22, 12, 2)
			tease.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tease.add_child(TSUI.wrap(TSUI.label("A welcome-back gift is waiting tomorrow!", 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)))
			box.add_child(tease)
	if _win_coins + _win_prize > 0 and not early and TSProfile.ad_rewards_left("win_coins") > 0:
		var double := TSUI.button(TSAdReward.text("Double Coins (+%s)" % TSProfile.fmt_coins(_win_coins + _win_prize)), TSUI.SKY, 28, Vector2(0, 76))
		TSUI.ad_icon(double)
		double.pressed.connect(func(): _double_win_coins(double, coin_amount))
		box.add_child(double)
	var next_text := "Next Level"
	if is_daily:
		next_text = "Back to Home"
	elif is_challenge:
		next_text = "Continue"
	elif current_level == 4:
		next_text = "See Your Camp"
	var next := TSUI.button(next_text, TSUI.GREEN, 34, Vector2(0, 90))
	next.pressed.connect(_on_next_pressed)
	box.add_child(next)
	if not is_daily and current_level >= TSNav.COLLECTION_UNLOCK_LEVEL:   # back to the camp, once there is one
		var home := TSUI.button("Home", TSUI.GREY, 24, Vector2(0, 60))
		home.pressed.connect(_on_win_close)
		box.add_child(home)
	TSUI.juice(box)
	TSUI.reveal(_win_card["root"], _win_card["panel"])
	_maybe_notify_ask()
	TSFX.confetti(_hud)
	TSSfx.play("popper")
	if _win_first or is_challenge or board.boss_max > 0:
		# A bigger moment: a second burst of confetti as the card settles.
		get_tree().create_timer(0.45).timeout.connect(func():
			if is_inside_tree() and _win_card["root"].visible:
				TSFX.confetti(_hud)
				TSSfx.play("popper"))
	# The coins count up once the card has settled, ticking as they go -- each
	# tick a little higher -- and landing on a ding.
	var settle := coin_amount.create_tween()   # bound to the label: gone with the card, as its timers would not be
	settle.tween_interval(0.35)
	settle.tween_callback(func():
		if is_instance_valid(coin_amount):
			TSSfx.play("coin")
			TSFX.sparkle_burst(_hud, coin_amount)
			var count := coin_amount.create_tween()
			_win_count = count
			count.tween_method(func(v: float): coin_amount.text = "+%s" % TSProfile.fmt_coins(int(v)), 0.0, float(_win_coins), 0.6)
			for k in COUNT_TICKS:
				var tick := coin_amount.create_tween()
				tick.tween_interval(0.6 * float(k) / float(COUNT_TICKS))
				tick.tween_callback(func(): TSSfx.play("tick", pow(2.0, float(POP_SCALE[k]) / 12.0)))
			count.tween_callback(func(): TSSfx.play("ding")))



const STAR_BONUS_DELAY := 1.4   # after the coins have counted up

## The win card's star bonuses, played onto the star reward: a gold "+2" pops
## up over the star and drops into its count (the first-try bonus), then a
## coral "x2" stamps onto the star's corner and the count doubles (a Stars
## Weekend). Each lands with a bump, a sparkle and a ding.
func _animate_star_bonuses(star: Control, amount: Label, base: int, bonus: int, mult: int) -> void:
	if not is_instance_valid(amount) or not amount.is_visible_in_tree():
		return
	var shown := base
	var tw := amount.create_tween()
	if bonus > 0:
		var plus := _star_badge("+%d" % bonus, TSUI.BUTTER, amount)
		var over := star.get_global_rect().get_center() - Vector2(0.0, 70.0)
		var root_at := (_win_card["root"] as Control).global_position
		plus.position = over - root_at - plus.size * 0.5
		plus.scale = Vector2.ZERO
		_star_caption("Aced it!", over - Vector2(0.0, 48.0))
		tw.tween_property(plus, "scale", Vector2(1.25, 1.25), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(plus, "scale", Vector2.ONE, 0.1)
		tw.tween_interval(0.35)
		tw.tween_property(plus, "position", amount.get_global_rect().get_center() - root_at - plus.size * 0.5, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(plus, "scale", Vector2(0.5, 0.5), 0.28)
		shown += bonus
		var after_bonus := shown
		tw.tween_callback(func():
			plus.queue_free()
			amount.text = "+%d" % after_bonus
			_bump_star_count(amount))
		tw.tween_interval(0.35)
	if mult > 1:
		var times := _star_badge("x%d" % mult, TSUI.CORAL, amount, Color.WHITE)
		var corner := star.get_global_rect().position + Vector2(star.size.x - 6.0, -4.0)
		times.position = corner - (_win_card["root"] as Control).global_position - times.size * 0.5
		times.scale = Vector2(2.6, 2.6)
		times.rotation = -0.5
		times.modulate.a = 0.0
		tw.tween_callback(func(): _star_caption("Stars Weekend!", corner - Vector2(0.0, 52.0)))
		tw.tween_property(times, "modulate:a", 1.0, 0.08)
		tw.parallel().tween_property(times, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(times, "rotation", -0.18, 0.22)
		var total := shown * mult
		tw.tween_callback(func():
			TSHaptics.light()
			TSSfx.play("popper"))
		tw.tween_method(func(v: float): amount.text = "+%d" % int(v), float(shown), float(total), 0.35)
		tw.tween_callback(func(): _bump_star_count(amount))


## A little pill floating over the win card (on its root, outside its layout), for the
## star bonuses.
func _star_badge(text: String, bg: Color, _near: Control, fg := TSUI.INK) -> Control:
	var p := TSUI.pill(text, bg, 26, fg)
	p.add_to_group("star_badge")
	p.z_index = 5
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(_win_card["root"] as Control).add_child(p)   # over the card, outside its layout; freed with the card's next fill or the bonus
	p.size = p.get_combined_minimum_size()
	p.pivot_offset = p.size * 0.5
	return p


## Why a bonus came: a quick word ("Aced it!": won on the first try) over the star, rising a
## little and fading away.
func _star_caption(text: String, center: Vector2) -> void:
	var l := TSUI.pill(text, Color.WHITE, 22, TSUI.CORAL.darkened(0.2))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 6
	l.add_to_group("star_badge")
	(_win_card["root"] as Control).add_child(l)
	l.size = l.get_combined_minimum_size()
	var root_at := (_win_card["root"] as Control).global_position
	l.position = center - root_at - l.size * 0.5
	l.modulate.a = 0.0
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(l, "position:y", l.position.y - 18.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)


func _bump_star_count(amount: Label) -> void:
	TSSfx.play("ding")
	TSFX.sparkle_burst(_hud, amount)
	amount.pivot_offset = amount.size * 0.5
	var b := amount.create_tween()
	b.tween_property(amount, "scale", Vector2(1.35, 1.35), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	b.tween_property(amount, "scale", Vector2.ONE, 0.18)

## A level won on the first try: the critter bigger, in a gold halo with
## stars twinkling round it.
func _fill_first_win_top(box: VBoxContainer) -> void:
	if current_level <= 5 and not is_daily and not is_challenge:
		var hero := _hero_stage(Vector2(440, 240))
		_stage_center(hero, TSUI.halo(TSIcon.make("milky", 190, _creature.kind + 1, "rescued"), 250.0, TSUI.GOLD))
		for s in [[Vector2(66, 48), 28.0, 0.0], [Vector2(360, 186), 24.0, 0.6], [Vector2(82, 188), 20.0, 1.1]]:
			_twinkle_star(hero, s[0], s[1], s[2])
		_ace_corner_badge(hero, Vector2(382, 42))
		box.add_child(hero)
		box.add_child(TSUI.label("You saved a Milky!", 30, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
		return
	var hero := _hero_stage(Vector2(440, 320))
	_stage_center(hero, TSUI.halo(TSIcon.make("milky", 230, _creature.kind + 1, "rescued"), 320.0, TSUI.GOLD))
	for s in [[Vector2(58, 70), 34.0, 0.0], [Vector2(352, 230), 28.0, 0.6], [Vector2(78, 236), 24.0, 1.1]]:
		_twinkle_star(hero, s[0], s[1], s[2])
	_ace_stamp(hero, Vector2(388, 150))
	box.add_child(hero)



const ACE_STAMP_DELAY := 0.55   # once the card has popped up

## An ace (won on the first try): a rubber stamp swings in over the space
## beside the critter, lifts, slams down (a knock, a buzz, a shake of the
## stage, sparkles) and lifts away, leaving "Ace!" inked in red.
func _ace_stamp(stage: Control, center: Vector2) -> void:
	var stamp := PanelContainer.new()
	var face := StyleBoxFlat.new()
	face.bg_color = Color(1.0, 1.0, 1.0, 0.55)
	face.border_color = TSUI.CORAL.darkened(0.15)
	face.set_border_width_all(5)
	face.set_corner_radius_all(16)
	face.content_margin_left = 16.0
	face.content_margin_right = 16.0
	face.content_margin_top = 2.0
	face.content_margin_bottom = 2.0
	stamp.add_theme_stylebox_override("panel", face)
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var word := TSUI.label("Ace!", 48, TSUI.CORAL.darkened(0.15), HORIZONTAL_ALIGNMENT_CENTER)
	stamp.add_child(word)
	stamp.modulate.a = 0.0
	stage.add_child(stamp)
	# Measured once the card has laid it out (its font settles then).
	await get_tree().process_frame
	if not is_instance_valid(stamp) or not stamp.is_inside_tree():
		return
	stamp.size = stamp.get_combined_minimum_size()
	stamp.position = center - stamp.size * 0.5
	stamp.pivot_offset = stamp.size * 0.5
	stamp.rotation = -0.22
	# The rubber stamp itself: its pad (the icon's x 0.1-0.9, y 0.76-0.92) as
	# wide as the mark, its face on the mark's bottom edge so the stamp covers
	# the mark as it presses; both tilt alike about that point.
	var tool_px := stamp.size.x / 0.8
	var pad_mid := Vector2(0.5, 0.92) * tool_px
	center += Vector2(0.0, stamp.size.y * 0.5).rotated(-0.22)
	var tool := TSIcon.make("stamp", tool_px)
	stage.add_child(tool)
	tool.size = Vector2(tool_px, tool_px)
	var down := center - pad_mid
	var up := down - Vector2(0.0, 70.0)
	tool.position = up + Vector2(90.0, -60.0)
	tool.pivot_offset = pad_mid
	tool.rotation = 0.5
	tool.modulate.a = 0.0
	var tw := stamp.create_tween()
	tw.tween_interval(ACE_STAMP_DELAY)
	# In, over the spot, tilting upright.
	tw.tween_property(tool, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(tool, "position", up, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(tool, "rotation", -0.22, 0.3)
	# A wind-up, then down hard.
	tw.tween_property(tool, "position", up - Vector2(0.0, 16.0), 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_property(tool, "position", down, 0.09).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		stamp.modulate.a = 1.0
		stamp.scale = Vector2(1.06, 1.06)
		tool.scale = Vector2(1.08, 0.9)   # squashed against the card
		TSSfx.play("knock")
		TSHaptics.medium()
		TSFX.sparkle_burst(_hud, stamp)
		var shake := stage.create_tween()
		for k in 4:
			shake.tween_property(stage, "position:x", stage.position.x + (6.0 if k % 2 == 0 else -6.0) * (1.0 - k * 0.25), 0.035)
		shake.tween_property(stage, "position:x", stage.position.x, 0.04))
	tw.tween_property(stamp, "scale", Vector2.ONE, 0.12)
	tw.parallel().tween_property(tool, "scale", Vector2.ONE, 0.12)
	tw.tween_interval(0.12)
	# And away, up and off.
	tw.tween_property(tool, "position", up + Vector2(60.0, -90.0), 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(tool, "rotation", 0.4, 0.3)
	tw.parallel().tween_property(tool, "modulate:a", 0.0, 0.3)
	tw.tween_callback(tool.queue_free)

## A challenge's time left on the clock, on the win card.
func _fill_clock_left(box: VBoxContainer) -> void:
	box.add_child(TSUI.label("You beat the clock!", 30, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	var clock := TSUI.card(Color(1.0, 0.88, 0.86), 22, 10, 3)
	clock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var clock_row := TSUI.hbox(8)
	clock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	clock_row.add_child(TSIcon.make("clock", 42))
	clock_row.add_child(TSUI.label("%d:%02d" % [_win_time_left / 60, _win_time_left % 60], 28, TSUI.CORAL.darkened(0.25)))
	clock_row.add_child(TSUI.label("to spare", 24, TSUI.INK))
	clock.add_child(clock_row)
	box.add_child(clock)


## A challenge or boss fight beaten: the trophy with the rescued critter beside
## it, the time left on the clock (a challenge), and the bonus on a gold plate
## of its own, counting up.
func _fill_challenge_win_top(box: VBoxContainer) -> void:
	var hero := _hero_stage(Vector2(440, 250))
	_stage_center(hero, TSUI.halo(TSIcon.make("trophy", 170), 250.0, TSUI.GOLD))
	var critter := TSIcon.make("milky", 128, _creature.kind + 1, "rescued")
	critter.position = Vector2(290, 118)
	hero.add_child(critter)
	_pop_in(critter, 0.5)
	for s in [[Vector2(70, 60), 30.0, 0.0], [Vector2(96, 190), 22.0, 0.8], [Vector2(356, 40), 24.0, 0.4]]:
		_twinkle_star(hero, s[0], s[1], s[2])
	box.add_child(hero)
	_fill_clock_left(box)
	if _win_prize <= 0:
		return
	var plate := TSUI.card(Color(1.0, 0.88, 0.5), 24, 12, 4)
	var col := TSUI.vbox(0)
	col.add_child(TSUI.label("BOSS BONUS" if is_boss_fight else "CHALLENGE BONUS", 20, TSUI.GOLD_DARK.darkened(0.35), HORIZONTAL_ALIGNMENT_CENTER))
	var row := TSUI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(TSIcon.make("coin", 58))
	var amount := TSUI.outlined(TSUI.label("+0", 42, TSUI.INK), Color(1.0, 0.97, 0.86), 6)
	row.add_child(amount)
	col.add_child(row)
	plate.add_child(col)
	box.add_child(plate)
	_prize_label = amount
	_prize_doubled = false
	# After the win's own coins have counted, the bonus counts up too.
	var prize := _win_prize
	var wait := amount.create_tween()   # bound to the label, as the win's own count
	wait.tween_interval(1.1)
	wait.tween_callback(func():
		if not is_instance_valid(amount) or _prize_doubled:   # doubled first: that count shows it
			return
		TSSfx.play("coin")
		TSFX.sparkle_burst(_hud, amount)
		var count := amount.create_tween()
		_prize_count = count
		count.tween_method(func(v: float): amount.text = "+%s" % TSProfile.fmt_coins(int(v)), 0.0, float(prize), 0.7)
		for k in COUNT_TICKS:
			var tick := amount.create_tween()
			tick.tween_interval(0.7 * float(k) / float(COUNT_TICKS))
			tick.tween_callback(func(): TSSfx.play("tick", pow(2.0, float(POP_SCALE[k]) / 12.0)))
		count.tween_callback(func():
			TSSfx.play("ding")
			amount.pivot_offset = amount.size / 2.0
			var pop := amount.create_tween()
			pop.tween_property(amount, "scale", Vector2(1.18, 1.18), 0.12).set_trans(Tween.TRANS_BACK)
			pop.tween_property(amount, "scale", Vector2.ONE, 0.18)))


## A fixed-size stage for a win card's hero art, things placed on it by hand.
func _hero_stage(size: Vector2) -> Control:
	var stage := Control.new()
	stage.custom_minimum_size = size
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return stage


func _stage_center(stage: Control, child: Control) -> void:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(child)
	stage.add_child(c)


## A small gold star that twinkles: grows and fades in and out, offset in time.
func _twinkle_star(stage: Control, at: Vector2, px: float, delay: float) -> void:
	var star := TSIcon.make("star", px)
	star.position = at - Vector2(px, px) * 0.5
	star.pivot_offset = Vector2(px, px) * 0.5
	star.scale = Vector2(0.6, 0.6)
	star.modulate.a = 0.0
	stage.add_child(star)
	var tw := star.create_tween().set_loops()
	tw.tween_interval(delay)
	tw.tween_property(star, "modulate:a", 1.0, 0.35)
	tw.parallel().tween_property(star, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(star, "rotation", 0.35, 0.35)
	tw.tween_interval(0.9)
	tw.tween_property(star, "modulate:a", 0.0, 0.5)
	tw.parallel().tween_property(star, "scale", Vector2(0.6, 0.6), 0.5)
	tw.parallel().tween_property(star, "rotation", 0.0, 0.5)
	tw.tween_interval(1.4 - delay)


## Scales a piece of hero art in from nothing, with a bounce and a sparkle.
func _pop_in(c: Control, delay: float) -> void:
	c.pivot_offset = c.custom_minimum_size * 0.5
	c.scale = Vector2.ZERO
	var tw := c.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(c, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		TSSfx.play("ding")
		TSFX.sparkle_burst(_hud, c))


## On the early levels, the win card has no X and no ad: only Next Level, and
## from level 5 Home. A save
## that already had the Collection keeps the full card from the old level.
## In 1.3.1 two in three new players who won level 1 never won level 5.
func _early_win() -> bool:
	if is_daily or is_challenge:
		return false
	if TSProfile.unlock_floor >= TSNav.LEGACY_COLLECTION_UNLOCK_LEVEL:
		return current_level < TSNav.LEGACY_COLLECTION_UNLOCK_LEVEL
	return current_level < TSNav.FULL_WIN_CARD_LEVEL


## Day-1 players on levels 3-5: tomorrow's welcome-back gift, so they know a
## reward is waiting. Level 1's win is the crash story; level 2 is still the
## slide lesson's first win.
func _welcome_back_tease_due() -> bool:
	return not is_daily and not is_challenge and current_level >= 3 and current_level <= 5 and TSInbox.welcome_back_tease_due()


## After the Level 5 win (and later wins until asked): the reminders prompt,
## so iOS and Android 13+ can schedule tomorrow's 6 pm gift reminder.
func _maybe_notify_ask() -> void:
	if is_daily or is_challenge or not TSNav.notify_ask_due() or not Notify.available():
		return
	_open_notify_ask.call_deferred()


func _open_notify_ask() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or not TSNav.notify_ask_due() or _notify_card.is_empty():
		return
	TSProfile.notify_asked = true
	TSProfile.save()
	if Notify.has_permission():
		return
	var box: VBoxContainer = _notify_card["box"]
	for c in box.get_children():
		c.queue_free()
	box.add_child(TSUI.title(tr("NOTIFY_TITLE"), 38))
	var art := TSIcon.make("chest" if TSNav.features_unlocked() else "mail", 140, 0, "rare" if TSNav.features_unlocked() else "")
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(art)
	var body := "We can remind you tomorrow when your welcome-back gift is ready."
	if TSNav.features_unlocked():
		var when_en := "an expedition is back" if TSProfile.expeditions_open() else "a build is done"
		body = "We can let you know when a chest is ready, %s or a new Daily Egg hatches." % when_en
		var when_key := "NOTIFY_WHEN_EXPEDITION" if TSProfile.expeditions_open() else "NOTIFY_WHEN_BUILD"
		var when_tr := tr(when_key)
		var body_tr := tr("NOTIFY_BODY")
		if body_tr != "" and body_tr != "NOTIFY_BODY" and body_tr.find("%s") >= 0 and when_tr != "" and when_tr != when_key:
			body = body_tr % when_tr
	else:
		var early_tr := tr("NOTIFY_BODY_EARLY")
		if early_tr != "" and early_tr != "NOTIFY_BODY_EARLY":
			body = early_tr
	box.add_child(TSUI.wrap(TSUI.label(body, 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)))
	var yes_tr := tr("NOTIFY_YES")
	var yes := TSUI.button("Yes, remind me" if yes_tr == "" or yes_tr == "NOTIFY_YES" else yes_tr, TSUI.GREEN, 30, Vector2(0, 84))
	yes.pressed.connect(func():
		TSProfile.set_toggle("notifications_enabled", true)
		TSUI.conceal(_notify_card["root"])
		Notify.request_permission())
	box.add_child(yes)
	var no := TSUI.button(tr("NOTIFY_NO"), TSUI.GREY, 22, Vector2(0, 64))
	no.pressed.connect(func(): TSUI.conceal(_notify_card["root"]))
	box.add_child(no)
	TSUI.juice(box)
	TSUI.reveal(_notify_card["root"], _notify_card["panel"])


## The win card's rewarded ad: the win's coins again (ad_win_coins_per_day a
## day). Having sat through it, the player is spared an interstitial: this
## win's if one is due, otherwise the next one that comes due.
func _double_win_coins(button: Button, coin_amount: Label) -> void:
	if TSProfile.ad_rewards_left("win_coins") <= 0:
		return
	var coins := _win_coins
	var prize := _win_prize   # a challenge's bonus doubles too
	# The grant mustn't touch the game: it is paid even if the card has gone.
	TSAdReward.watch(_hud, button, func():
		TSProfile.coin_count += coins + prize
		TSAnalytics.earned("Ad", "DoubleWin", coins + prize)
		TSProfile.use_ad_reward("win_coins"),
	func():
		if not TSProfile.no_ads:   # a free double (No Ads) buys nothing off
			if _win_ad_due:
				_win_ad_due = false
				TSAnalytics.event("ad_inter_bought_off", {"level": current_level})
			else:
				TSProfile.interstitial_skip = true
				TSProfile.save()
		if _win_count != null and _win_count.is_valid():
			_win_count.kill()
		button.disabled = true
		button.text = "Coins doubled!"
		TSSfx.play("coin")
		TSFX.sparkle_burst(_hud, coin_amount)
		var count := coin_amount.create_tween()
		count.tween_method(func(v: float): coin_amount.text = "+%s" % TSProfile.fmt_coins(int(v)), float(coins), float(coins * 2), 0.5)
		count.tween_callback(func(): TSSfx.play("ding"))
		if prize > 0 and is_instance_valid(_prize_label):
			_prize_doubled = true
			if _prize_count != null and _prize_count.is_valid():
				_prize_count.kill()
			TSFX.sparkle_burst(_hud, _prize_label)
			var plate_count := _prize_label.create_tween()
			plate_count.tween_method(func(v: float): _prize_label.text = "+%s" % TSProfile.fmt_coins(int(v)), float(prize), float(prize * 2), 0.5)
		_refresh_hud(), "win_double")


func _reward_stack(icon: String, amount: Label) -> Control:
	var v := TSUI.vbox(2)
	var ic := TSIcon.make(icon, 64)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(amount)
	return v


func _on_win_close() -> void:
	if Ads.is_busy():
		return
	if not is_daily and _win_ad_due and not TSProfile.no_ads:
		TSProfile.interstitial_owed = true
		TSProfile.save()
		TSAnalytics.event("ad_inter_owed", {"level": current_level})
	SceneFlow.go(SceneFlow.HOME)


## Next Level -- through an interstitial when one is due, and past the first
## visits to features that have just unlocked (Duckdoku's detours).
func _on_next_pressed() -> void:
	if Ads.is_busy():   # the double-coins ad is still up
		return
	if is_daily:
		SceneFlow.go(SceneFlow.HOME)
		return
	if is_challenge:
		_play_after(current_level)
		return
	# The crash story, once, after this win. The game comes back on the next
	# egg: _pay_win has already moved last_level on, and the win events
	# (including tutorial_complete) have already been sent.
	if TSProfile.cutscene_due():
		SceneFlow.go("res://scenes/intro.tscn")
		return
	var next := current_level + 1
	if _win_ad_due and not TSProfile.no_ads:
		_open_ad("next_level")
		_on_ad_watch()
	elif TSProfile.challenge_due() == current_level or TSProfile.boss_due() >= 0:
		# A challenge or a boss fight waiting here comes before a feature detour.
		_play_after(current_level)
	elif TSNav.first_visit_due() \
			or (next == TSNav.FEATURES_UNLOCK_LEVEL and not TSProfile.home_tutorial_seen) \
			or (next == TSNav.DAILY_UNLOCK_LEVEL and not TSProfile.daily_callout_seen):
		SceneFlow.go(SceneFlow.HOME)
	else:
		_play_after(current_level)


## What follows level `n`: the challenge waiting there, if there is one;
## else a boss fight not yet beaten (wherever it sits: one must be won to go
## on); else a Fireworks Show waiting; else level n + 1 -- or, after a challenge or fight, the player's next
## level (one that waited behind them sits further back than that).
func _play_after(n: int) -> void:
	# A new season began during the level: Home first, where the ship flies on
	# to the new season's planet (a player going level to level never sees Home).
	if TSProfile.voyage_due():
		SceneFlow.go(SceneFlow.HOME)
		return
	if not is_challenge and TSProfile.challenge_due() == n:
		_start_challenge(n)
	elif not is_boss_fight and TSProfile.boss_due() >= 0:
		_start_boss_fight(TSProfile.boss_due())
	elif TSFireworksShow.due_on_play() >= 0:   # the New Year's Fireworks Show, between two levels
		SceneFlow.go(SceneFlow.FIREWORKS)
	else:
		_start_level(TSProfile.last_level if is_challenge else n + 1)


func _refresh_lose_card() -> void:
	var box: VBoxContainer = _lose_card["box"]
	for c in box.get_children():
		box.remove_child(c)   # gone at once, not at the end of the frame: the card is rebuilt in place
		c.queue_free()
	if board.boss_max > 0:   # a boss fight, or level 11's Keeper
		_fill_boss_lose(box)
		return
	if is_challenge:
		_fill_challenge_lose(box)
		return
	var overload := lose_reason == "SHELL OVERLOADED"
	# Along the top: the coins on the left (what a continue spends), and the X
	# (giving up) on the right.
	var top := TSUI.hbox(8)
	if not overload:
		top.add_child(TSCoinPill.new())
	top.add_child(TSUI.expand(Control.new()))
	var close := TSUI.close_button()
	close.pressed.connect(_lose_give_up)
	top.add_child(close)
	box.add_child(top)
	box.add_child(TSUI.ribbon("Egg overloaded!" if overload else ("Out of pieces!" if lose_reason == "OUT OF PIECES" else "Out of hearts!"), TSUI.LILAC, 40, 500.0))
	if overload:
		box.add_child(TSUI.halo(TSIcon.make("heart_empty", 140), 220.0, TSUI.LILAC, false))
		box.add_child(TSUI.wrap(TSUI.label("A stack grew too tall. Try the level again!", 24, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
		if _streak_lost > 0:
			box.add_child(TSUI.label("Your %d-win streak ended" % _streak_lost, 22, TSUI.CORAL, HORIZONTAL_ALIGNMENT_CENTER))
		var again := TSUI.button("Try Again", TSUI.GREEN, 30, Vector2(0, 84))
		again.pressed.connect(func():
			TSSession.retried_level = current_level
			_restart())
		box.add_child(again)
	else:
		# What's at stake: the egg's Milky (the one the win card says was
		# saved), and how close its way out really is.
		var k := _escape_size()
		var open := int(board.best_escape_patch(k)["open"])
		var pct := clampi(roundi(100.0 * float(open) / float(k * k)), 0, 99)
		box.add_child(_sad_stage())
		box.add_child(TSUI.wrap(TSUI.label("The Milky is %d%% of the way out!" % pct, 28, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)))
		box.add_child(_goal_checklist())
		if _streak_lost > 0:
			var keep := TSUI.hbox(6)
			keep.alignment = BoxContainer.ALIGNMENT_CENTER
			keep.add_child(TSIcon.make("flame", 34))
			keep.add_child(TSUI.label("Continue to keep your %d-win streak!" % _streak_lost, 22, TSUI.CORAL))
			box.add_child(keep)
		# Continue: the big button. Short of coins, it buys the smallest coin
		# pack that covers the gap and carries straight on once it lands.
		# The first continue on a ball is on sale (FIRST_CONTINUE_COST).
		var cost := _continue_cost()
		var deal := cost < LIVES_REFILL_COST
		var short := cost - TSProfile.coin_count
		var pack := _coin_pack_for(short) if short > 0 else {}
		# Its face: "Continue [heart] x5" over "[coin] 300 (was 900)", or the
		# coin pack it'd buy.
		var price_line := TSProfile.fmt_coins(cost)
		if deal:
			price_line += "  (was %s)" % TSProfile.fmt_coins(LIVES_REFILL_COST)
		if not pack.is_empty():
			price_line = "Get %s  ·  %s" % [TSProfile.fmt_coins(int(pack["coins"])), pack["price"]]
		var more := "+%d pieces" % CONTINUE_PIECES if _has_piece_limit() and pieces_left <= 0 else ""   # out of pieces: a few come too (_revive)
		var cont := TSUI.button("", TSUI.GREEN, 28, Vector2(0, 112))
		cont.name = "Continue"
		var lines := TSUI.vbox(0)
		var first := _icon_row([TSUI.label("Continue", 30), TSIcon.make("heart", 40), TSUI.label("x%d" % LIVES, 30)])
		if more != "":
			first.add_child(TSUI.label(more, 24))
		lines.add_child(first)
		lines.add_child(_icon_row([TSIcon.make("coin", 30), TSUI.label(price_line, 24)]))
		_fill_button(cont, lines)
		cont.disabled = short > 0 and pack.is_empty()
		if deal:
			# A tilted sale tag on the button's corner, as on the Shop's deals.
			var tag := TSUI.pill("%d%% OFF" % roundi(100.0 * (1.0 - float(cost) / float(LIVES_REFILL_COST))), TSUI.CORAL, 20, Color.WHITE)
			tag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			tag.position = Vector2(-96.0, -18.0)
			tag.rotation = 0.12
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cont.add_child(tag)
		cont.pressed.connect(func():
			if TSProfile.coin_count >= _continue_cost():
				_buy_continue()
			elif not pack.is_empty():   # Billing turns down a second buy while one is pending
				_lose_pack = str(pack["product_id"])
				Billing.purchase(_lose_pack))
		box.add_child(cont)
		TSUI.breathe(cont, 1.8)
		if not lose_ad_used and not TSProfile.is_payer and not TSProfile.no_ads:
			var ad := TSUI.button("", TSUI.SKY, 26, Vector2(0, 76))
			ad.name = "WatchAd"
			var ad_tag := TextureRect.new()
			ad_tag.texture = TSUI.AD_ICON
			ad_tag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ad_tag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ad_tag.custom_minimum_size = Vector2(64, 40)
			var ad_row := _icon_row([TSUI.label("Watch", 28), ad_tag, TSIcon.make("heart", 38), TSUI.label("x1", 28)])
			if more != "":
				ad_row.add_child(TSUI.label(more, 22))
			_fill_button(ad, ad_row)
			ad.pressed.connect(func(): _open_ad("life"))
			box.add_child(ad)
	var quit := TSUI.button("Quit" if overload else "Give Up", TSUI.GREY, 22 if not overload else 26, Vector2(0, 56 if not overload else 68))
	quit.pressed.connect(_lose_give_up)
	box.add_child(quit)
	TSUI.juice(box)


## The lose card's Milky: sad, swaying a little, on a soft grey-blue disc,
## under its own small rain cloud.
func _sad_stage() -> Control:
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(260, 220)
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backdrop := Control.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	var t0 := Time.get_ticks_msec()
	backdrop.draw.connect(func() -> void:
		var t := (Time.get_ticks_msec() - t0) / 1000.0
		var c := Vector2(130, 132)
		backdrop.draw_circle(c, 82.0, Color(0.8, 0.84, 0.94, 0.7), true, -1.0, true)
		backdrop.draw_circle(c, 64.0, Color(0.88, 0.91, 0.98, 0.8), true, -1.0, true)
		# Rain falling from the cloud, past the Milky.
		for k in 6:
			var age := fposmod(t * 0.9 + float(k) / 6.0, 1.0)
			var at := Vector2(92.0 + k * 15.0, 46.0 + age * 120.0)
			backdrop.draw_line(at, at + Vector2(-3, 12), Color(0.5, 0.7, 0.95, 0.8 * (1.0 - age)), 4.0, true)
		# The cloud: overlapping puffs, inked.
		var puffs := [[Vector2(108, 36), 22.0], [Vector2(132, 26), 28.0], [Vector2(158, 36), 22.0], [Vector2(130, 44), 24.0]]
		for p in puffs:
			backdrop.draw_circle(p[0], float(p[1]) + 3.0, TSToon.INK, true, -1.0, true)
		for p in puffs:
			backdrop.draw_circle(p[0], float(p[1]), Color(0.78, 0.8, 0.88), true, -1.0, true)
		backdrop.draw_circle(Vector2(124, 20), 9.0, Color(1, 1, 1, 0.5), true, -1.0, true))
	stage.add_child(backdrop)
	var tick := backdrop.create_tween().set_loops()
	tick.tween_callback(backdrop.queue_redraw).set_delay(1.0 / 30.0)
	var milky := TSIcon.make("milky", 130, _creature.kind + 1, "sad")
	milky.size = Vector2(130, 130)
	milky.position = Vector2(65, 70)
	milky.pivot_offset = Vector2(65, 120)
	milky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(milky)
	var sway := milky.create_tween().set_loops()
	sway.tween_property(milky, "rotation", 0.06, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sway.tween_property(milky, "rotation", -0.06, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return stage


## Give Up (or the card's X): back Home, this egg's progress let go.
func _lose_give_up() -> void:
	if not is_daily:
		TSSession.retried_level = current_level
	TSSession.clear()
	SceneFlow.go(SceneFlow.HOME)


## Pieces in a row, centred, letting taps through (a button's face).
func _icon_row(parts: Array) -> HBoxContainer:
	var row := TSUI.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for p in parts:
		(p as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(p)
	return row


## Lays `face` over a button, centred, ignoring the mouse so the button gets the taps.
func _fill_button(b: Button, face: Control) -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.add_child(face)
	b.add_child(center)
	for n in [center, face] + face.find_children("*", "Control", true, false):
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE


## A lost challenge's card: no continue and no retry -- the journey moves on
## to the level it sits before (or Home).
func _fill_challenge_lose(box: VBoxContainer) -> void:
	var timed_out := lose_reason == "TIME'S UP"
	box.add_child(TSUI.ribbon("Time's up!" if timed_out else "Challenge over!", TSUI.LILAC, 40, 500.0))
	box.add_child(TSUI.halo(TSIcon.make("clock" if timed_out else "heart_empty", 130), 210.0, TSUI.LILAC, false))
	if timed_out:
		# The buy-out: a minute more, and a heart back if one was lost. Short
		# of coins, it buys the smallest coin pack that covers it (as Continue).
		var cost := TSLevels.CHALLENGE_BUYOUT_COINS
		var short := cost - TSProfile.coin_count
		var pack := _coin_pack_for(short) if short > 0 else {}
		var gift := "+1 min" + ("  +1 heart" if lives < LIVES else "")
		var price := "%s coins" % TSProfile.fmt_coins(cost) if pack.is_empty() else "Get %s coins  ·  %s" % [TSProfile.fmt_coins(int(pack["coins"])), pack["price"]]
		var buy := TSUI.button("Keep going  %s\n%s" % [gift, price], TSUI.GREEN, 28, Vector2(0, 112))
		buy.disabled = short > 0 and pack.is_empty()
		buy.pressed.connect(func():
			if TSProfile.coin_count >= TSLevels.CHALLENGE_BUYOUT_COINS:
				_buy_challenge_time()
			elif not pack.is_empty():   # Billing turns down a second buy while one is pending
				_lose_pack = str(pack["product_id"])
				Billing.purchase(_lose_pack))
		box.add_child(buy)
		TSUI.breathe(buy, 1.8)
		var wallet := TSUI.hbox(6)
		wallet.alignment = BoxContainer.ALIGNMENT_CENTER
		wallet.add_child(TSIcon.make("coin", 26))
		wallet.add_child(TSUI.label("You have %s" % TSProfile.fmt_coins(TSProfile.coin_count), 20, TSUI.MUTED))
		box.add_child(wallet)
	else:
		box.add_child(TSUI.wrap(TSUI.label("So close! A challenge is played once -- on to the next level.", 24, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
	var next := TSUI.button("On to Level %d" % (current_level + 1), TSUI.GREY if timed_out else TSUI.GREEN, 24 if timed_out else 30, Vector2(0, 64 if timed_out else 84))
	next.pressed.connect(func():
		TSUI.conceal(_lose_card["root"])
		_play_after(current_level))
	box.add_child(next)
	var home := TSUI.button("Home", TSUI.GREY, 24, Vector2(0, 60))
	home.pressed.connect(func():
		TSSession.clear()
		SceneFlow.go(SceneFlow.HOME))
	box.add_child(home)
	TSUI.juice(box)


## A boss egg lost (a fight, or level 11's): the Keeper laughing, the health it
## had left, then a refill of hearts to keep fighting (coins, or the smallest
## coin pack that covers them), Try Again, or Home. A boss fight must be won,
## so there is no way past it.
func _fill_boss_lose(box: VBoxContainer) -> void:
	var overload := lose_reason == "SHELL OVERLOADED"
	box.add_child(TSUI.ribbon("The Big Bad Woof won!", TSUI.LILAC, 40, 500.0))
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(440, 230)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var born := Time.get_ticks_msec()
	stage.draw.connect(func() -> void:
		var t := float(Time.get_ticks_msec() - born) / 1000.0
		_draw_keeper_glow(stage, Vector2(220, 122), 112.0, Color(0.72, 0.6, 0.9, 0.35), t)
		_draw_keeper_face(stage, Vector2(220, 128) + Vector2(0.0, -absf(sin(t * 9.0)) * 6.0), 3.6, "smug", sin(t * 9.0) * 0.06)
		var font := TSToon.hand_font()
		for k in 2:   # "ha!" bubbling up either side
			var age := fposmod(t * 0.9 + float(k) * 0.5, 1.0)
			var side := -1.0 if k == 0 else 1.0
			var at := Vector2(220 + side * (120.0 + age * 20.0), 110.0 - age * 70.0)
			stage.draw_string_outline(font, at - Vector2(26, 0), TSLang.t("ha!"), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 8, Color(1, 1, 1, 1.0 - age))
			stage.draw_string(font, at - Vector2(26, 0), TSLang.t("ha!"), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(TSUI.INK, 1.0 - age)))
	var spin := stage.create_tween().set_loops()
	spin.tween_method(func(_v: float) -> void: stage.queue_redraw(), 0.0, 1.0, 1.0)
	box.add_child(stage)
	# How close it was: the health it had left.
	var hp_row := TSUI.hbox(10)
	hp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var meter := Control.new()
	meter.custom_minimum_size = Vector2(220, 24)
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frac := float(board.boss_hp) / float(maxi(board.boss_max, 1))
	meter.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, meter.size)
		meter.draw_style_box(TSUI.sb(Color(0.9, 0.87, 0.84), 12, 2, 0, 0), r)
		if frac > 0.0:
			meter.draw_style_box(TSUI.sb(TSBoardView.BOSS_SPOT, 12, 2, 0, 0), Rect2(r.position, Vector2(maxf(r.size.x * frac, 24.0), r.size.y))))
	hp_row.add_child(TSUI.label("Big Bad Woof's health", 22, TSUI.MUTED))
	hp_row.add_child(meter)
	hp_row.add_child(TSUI.label("%d/%d" % [board.boss_hp, board.boss_max], 22, TSUI.CORAL.darkened(0.2)))
	box.add_child(hp_row)
	if frac <= 0.34:
		box.add_child(TSUI.label("So close -- it's nearly beaten!", 22, TSUI.CORAL, HORIZONTAL_ALIGNMENT_CENTER))
	if not overload:
		var cost := _continue_cost()
		var short := cost - TSProfile.coin_count
		var pack := _coin_pack_for(short) if short > 0 else {}
		var price := "%s coins" % TSProfile.fmt_coins(cost) if pack.is_empty() else "Get %s coins  ·  %s" % [TSProfile.fmt_coins(int(pack["coins"])), pack["price"]]
		var buy := TSUI.button("Keep fighting  +%d hearts\n%s" % [LIVES, price], TSUI.GREEN, 28, Vector2(0, 112))
		buy.disabled = short > 0 and pack.is_empty()
		buy.pressed.connect(func():
			if TSProfile.coin_count >= _continue_cost():
				_buy_continue()
			elif not pack.is_empty():   # Billing turns down a second buy while one is pending
				_lose_pack = str(pack["product_id"])
				Billing.purchase(_lose_pack))
		box.add_child(buy)
		TSUI.breathe(buy, 1.8)
		var wallet := TSUI.hbox(6)
		wallet.alignment = BoxContainer.ALIGNMENT_CENTER
		wallet.add_child(TSIcon.make("coin", 26))
		wallet.add_child(TSUI.label("You have %s" % TSProfile.fmt_coins(TSProfile.coin_count), 20, TSUI.MUTED))
		box.add_child(wallet)
		if not lose_ad_used and not TSProfile.is_payer and not TSProfile.no_ads:
			var ad := TSUI.button("", TSUI.SKY, 26, Vector2(0, 76))
			ad.name = "WatchAd"
			var ad_tag := TextureRect.new()
			ad_tag.texture = TSUI.AD_ICON
			ad_tag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ad_tag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ad_tag.custom_minimum_size = Vector2(64, 40)
			_fill_button(ad, _icon_row([TSUI.label("Watch", 28), ad_tag, TSIcon.make("heart", 38), TSUI.label("x1", 28)]))
			ad.pressed.connect(func(): _open_ad("life"))
			box.add_child(ad)
	if _streak_lost > 0:
		box.add_child(TSUI.label("Your %d-win streak ended" % _streak_lost, 22, TSUI.CORAL, HORIZONTAL_ALIGNMENT_CENTER))
	if is_boss_fight:
		box.add_child(TSUI.wrap(TSUI.label("Beat the Big Bad Woof to go on to Level %d." % TSProfile.last_level, 22, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
	var again := TSUI.button("Try Again", TSUI.GREY if not overload else TSUI.GREEN, 26 if not overload else 30, Vector2(0, 70 if not overload else 84))
	again.pressed.connect(func():
		TSUI.conceal(_lose_card["root"])
		if not is_boss_fight:
			TSSession.retried_level = current_level
		_restart())
	box.add_child(again)
	var home := TSUI.button("Home", TSUI.GREY, 24, Vector2(0, 60))
	home.pressed.connect(func():
		TSSession.clear()
		SceneFlow.go(SceneFlow.HOME))
	box.add_child(home)
	TSUI.juice(box)


## A boss egg won: the Keeper knocked out -- X eyes, tongue out, stars round
## its head -- and the rescued critter cheering beside it; how many drops it
## took; and, for a boss fight, its bonus on a gold plate, counting up.
func _fill_boss_win_top(box: VBoxContainer) -> void:
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(440, 250)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var born := Time.get_ticks_msec()
	stage.draw.connect(func() -> void:
		var t := float(Time.get_ticks_msec() - born) / 1000.0
		_draw_keeper_glow(stage, Vector2(150, 130), 118.0, Color(1.0, 0.85, 0.45, 0.5), t)
		_draw_keeper_face(stage, Vector2(150, 140), 3.4, "ko", sin(t * 2.2) * 0.12)
		for k in 4:   # stars going round its head
			var a := t * 3.0 + float(k) * TAU / 4.0
			var p := Vector2(150, 62) + Vector2(cos(a) * 74.0, sin(a) * 16.0)
			_draw_little_star(stage, p, 11.0 + sin(a) * 3.0, TSUI.BUTTER))
	var spin := stage.create_tween().set_loops()
	spin.tween_method(func(_v: float) -> void: stage.queue_redraw(), 0.0, 1.0, 1.0)
	var critter := TSIcon.make("milky", 130, _creature.kind + 1, "rescued")
	critter.position = Vector2(290, 104)
	stage.add_child(critter)
	_pop_in(critter, 0.5)
	var hop := critter.create_tween().set_loops()
	hop.tween_property(critter, "position:y", 84.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_delay(0.6)
	hop.tween_property(critter, "position:y", 104.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	box.add_child(stage)
	box.add_child(TSUI.label("You beat the Big Bad Woof!", 30, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	if drops > 0:
		box.add_child(TSUI.label("in %d drops" % drops, 22, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	if not is_boss_fight or _win_prize <= 0:
		return
	var plate := TSUI.card(Color(1.0, 0.88, 0.5), 24, 12, 4)
	var col := TSUI.vbox(0)
	col.add_child(TSUI.label("BOSS BONUS", 20, TSUI.GOLD_DARK.darkened(0.35), HORIZONTAL_ALIGNMENT_CENTER))
	var row := TSUI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(TSIcon.make("coin", 58))
	var amount := TSUI.outlined(TSUI.label("+%s" % TSProfile.fmt_coins(_win_prize), 42, TSUI.INK), Color(1.0, 0.97, 0.86), 6)
	row.add_child(amount)
	col.add_child(row)
	plate.add_child(col)
	box.add_child(plate)
	_prize_label = amount
	_prize_doubled = false


## Soft rays turning behind a face on a card.
func _draw_keeper_glow(ci: CanvasItem, c: Vector2, r: float, colour: Color, t: float) -> void:
	ci.draw_circle(c, r * 0.62, Color(colour, colour.a * 0.8), true, -1.0, true)
	for k in 12:
		var a := float(k) * TAU / 12.0 + t * 0.3
		var w := 0.12
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(cos(a - w), sin(a - w)) * r * 0.4, c + Vector2(cos(a), sin(a)) * r * (1.0 if k % 2 == 0 else 0.8), c + Vector2(cos(a + w), sin(a + w)) * r * 0.4]), colour)


func _draw_little_star(ci: CanvasItem, at: Vector2, r: float, colour: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI * 0.5 + float(k) * PI / 5.0
		pts.append(at + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(pts, colour)
	pts.append(pts[0])
	ci.draw_polyline(pts, TSToon.INK, 2.0, true)


## The Keeper's wolf face (TSBoardView.draw_keeper_face).
func _draw_keeper_face(ci: CanvasItem, at: Vector2, k: float, mood: String, tilt := 0.0) -> void:
	TSBoardView.draw_keeper_face(ci, at, k, mood, tilt)


## The Shell Keeper's walkthrough, the first time a player meets it -- on level
## 11, or in their first boss fight (then on the lesson's easy egg). Two
## cards: a weak spot and how to hit it; its health, that it fights back, and
## (in a fight) that it must be beaten to go on.
func _start_boss_tutorial() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or board.boss_max <= 0 or board.boss_spots.is_empty() or state != State.PLAYING:
		return
	var spot: int = board.boss_spots.keys()[0]
	for id: int in board.boss_spots:   # one on the surface, if any
		var v: Vector2i = board.plate_cols[id][0]
		if board.top_piece(v.x, v.y) == id:
			spot = id
			break
	_face(Vector2(board.plate_cols[spot][0]))
	_snap_camera()
	_refresh_boss()
	_tutorial.finished.connect(func():
		TSProfile.boss_tutorial_seen = true
		if is_boss_fight:
			TSProfile.boss_fight_intro_seen = true
		TSProfile.save(), CONNECT_ONE_SHOT)
	var steps: Array = [
		{"rect": func() -> Rect2: return _piece_rect(spot),
			"text": "A boss! Match right next to a glowing weak spot to hit it. Bombs and rocks hit twice as hard!"},
		{"rect": _boss_bar_rect,
			"text": ("Knock its health to zero to win -- you must beat it to go on. It fights back every few drops!" if is_boss_fight
				else "Knock its health to zero to free the Milky. It fights back every few drops!")},
	]
	_tutorial.start(steps)


## The first boss fight after the Keeper's lesson: one card -- it must be beaten.
func _start_boss_fight_intro() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or not is_boss_fight or state != State.PLAYING:
		return
	_tutorial.finished.connect(func():
		TSProfile.boss_fight_intro_seen = true
		TSProfile.save(), CONNECT_ONE_SHOT)
	_tutorial.start([
		{"rect": _boss_bar_rect,
			"text": "A boss fight! The Big Bad Woof is back, and tougher. Beat it to go on to the next level -- try as often as you like. Win for a big coin bonus!"},
	])


## The first challenge (the tutorial one, after level 17): the clock, then the
## rules -- the bonus, the buy-out, played once. The clock waits for it.
func _start_challenge_intro() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or not is_challenge:
		return
	_tutorial.finished.connect(func():
		TSProfile.challenge_intro_seen = true
		TSProfile.save(), CONNECT_ONE_SHOT)
	_tutorial.start([
		{"rect": _timer_pill.get_global_rect,
			"text": "A challenge level! Free the Milky before the clock runs out -- you have %d minutes and %d pieces." % [TSLevels.challenge_seconds(current_level) / 60, pieces_left]},
		{"rect": _ball_rect,
			"text": "Win for a big coin bonus. Out of time? You can buy a minute more. A challenge is played once -- win or lose, the next level follows."},
	])


## The piece counter, once: on the first counted level with no other lesson,
## or the first time the pieces run out if that comes sooner.
func _start_pieces_intro() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or not _has_piece_limit() or TSProfile.pieces_intro_seen or _tutorial.visible or state != State.PLAYING:
		return
	_tutorial.finished.connect(func():
		TSProfile.pieces_intro_seen = true
		TSProfile.save(), CONNECT_ONE_SHOT)
	_tutorial.start([
		{"rect": _pieces_pill.get_global_rect,
			"text": "Your pieces for this egg! Run out and each extra piece costs a heart -- and comes at random. Free the Milky before then!"},
	])


## What the next refill of hearts costs: the first on a ball is on sale.
func _continue_cost() -> int:
	return FIRST_CONTINUE_COST if continues_bought == 0 else LIVES_REFILL_COST


## Spends the coins for a refill of hearts and carries on.
func _buy_continue() -> void:
	var cost := _continue_cost()
	if TSProfile.coin_count < cost or state != State.LOST:
		return
	TSProfile.coin_count -= cost
	TSAnalytics.spent("Level", "Continue", cost)
	continues_bought += 1
	TSProfile.save()
	_revive(LIVES)


## The smallest coin pack (the Shop's, sold through Billing) that covers `short` coins, with its
## price -- the store's own when it has answered -- or {} if none will do.
func _coin_pack_for(short: int) -> Dictionary:
	if not Billing.available():
		return {}
	for p in SHOP.COIN_PACKS:
		if p.has("product_id") and int(p["coins"]) >= short:
			var live := Billing.price_of(str(p["product_id"]))
			return {"product_id": p["product_id"], "coins": p["coins"], "price": live if live != "" else p["price"]}
	return {}


## A coin pack bought from the lose card: the coins are in -- spend them and
## carry on. A purchase that fell through just leaves the card as it was.
func _on_lose_purchase(product_id: String, success: bool) -> void:
	if product_id != _lose_pack:
		return
	_lose_pack = ""
	if not is_inside_tree() or state != State.LOST:
		return
	if is_challenge and not is_boss_fight and success and TSProfile.coin_count >= TSLevels.CHALLENGE_BUYOUT_COINS:
		TSSfx.play("coin")
		_buy_challenge_time()
	elif (not is_challenge or is_boss_fight) and success and TSProfile.coin_count >= _continue_cost():
		TSSfx.play("coin")
		_buy_continue()
	else:
		_refresh_lose_card()


## A challenge's buy-out, out of time: coins for a minute more on the clock,
## and a heart back if one was lost along the way.
func _buy_challenge_time() -> void:
	if not is_challenge or state != State.LOST or lose_reason != "TIME'S UP" \
			or TSProfile.coin_count < TSLevels.CHALLENGE_BUYOUT_COINS:
		return
	TSProfile.coin_count -= TSLevels.CHALLENGE_BUYOUT_COINS
	TSAnalytics.spent("Level", "ChallengeTime", TSLevels.CHALLENGE_BUYOUT_COINS)
	TSProfile.save()
	challenge_left = float(TSLevels.CHALLENGE_BUYOUT_SECONDS)
	_revive(mini(lives + 1, LIVES))


## Back into the same egg with `count` hearts. Either rescue ends the first-try bonus.
func _revive(count: int) -> void:
	if _streak_lost > 0:   # saved: the win streak carries on
		TSProfile.win_streak = _streak_lost
		_streak_lost = 0
		TSProfile.save()
	lives = count
	if _has_piece_limit() and pieces_left <= 0:
		pieces_left = CONTINUE_PIECES   # out of pieces too: a few more come with the hearts
	lose_reason = ""
	state = State.PLAYING
	_creature.react(TSCreature.Mood.HAPPY)   # saved!
	TSSfx.unduck()
	TSSfx.play("revive")
	TSSfx.play("shimmer")
	_update_creature()
	is_first_attempt = false
	TSUI.conceal(_lose_card["root"])
	_refresh_piece()
	_refresh_hud()


## The ad prompt: a booster id -- "bomb", "swap" or "rocks" (out of it: watch
## for one, or buy some) -- "life" (the lose card's extra heart) or
## "next_level" (an interstitial between levels).
func _open_ad(reward: String) -> void:
	_ad_reward = reward
	_ad_watching = false
	var booster := TSProfile.BOOSTERS.has(reward)
	var box: VBoxContainer = _ad_card["box"]
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	var titles := {"life": "One More Heart", "next_level": "Next Level"}
	var title: String = ("Out of " + str(TSProfile.BOOSTER_NAMES[reward][2]).capitalize()) if booster else titles[reward]
	box.add_child(TSUI.ribbon(title, TSUI.SKY, 40, 470.0))
	box.add_child(TSUI.halo(TSIcon.make(reward if booster else ("heart" if reward == "life" else "ad"), 120), 200.0, TSUI.SKY, false))
	var status := TSUI.wrap(TSUI.label("", 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(status)
	_ad_card["status"] = status
	var progress := TSUI.bar(TSUI.SKY, 26)
	progress.visible = false
	box.add_child(progress)
	_ad_card["progress"] = progress
	var buttons := TSUI.vbox(10)
	box.add_child(buttons)
	_ad_card["buttons"] = buttons
	var can_watch := not TSProfile.no_ads and (not booster or not TSProfile.is_payer)
	if TSProfile.no_ads and not booster:
		# the No Ads pass grants the reward outright
		_on_ad_finished()
		return
	if booster:
		var n := TSProfile.booster_buy_count(reward)
		var cost := TSProfile.booster_buy_cost(reward)
		var one: String = TSProfile.BOOSTER_NAMES[reward][1]
		var many: String = TSProfile.BOOSTER_NAMES[reward][2]
		status.text = ("Watch a short ad for 1 %s, or buy %d." % [one, n]) if can_watch else ("Buy %d more %s to keep going." % [n, many])
		var buy := TSUI.button("Buy x%d  ·  %s coins" % [n, TSProfile.fmt_coins(cost)], TSUI.GREEN, 26, Vector2(0, 72))
		buy.disabled = TSProfile.coin_count < cost
		buy.pressed.connect(_on_ad_buy)
		buttons.add_child(buy)
	elif reward == "life":
		status.text = "Watch a short ad to get 1 heart back and keep going."
	else:
		status.text = "Watch a short ad to continue to Level %d." % (current_level + 1)
	if can_watch:
		var watch := TSUI.button("Watch Ad", TSUI.SKY, 28, Vector2(0, 72))
		TSUI.ad_icon(watch)
		watch.pressed.connect(_on_ad_watch)
		buttons.add_child(watch)
		var shown := Billing.price_of(Billing.NO_ADS)
		if shown == "":
			shown = TSProfile.no_ads_price_label()
		var noads := TSUI.button("Remove Ads  ·  %s" % shown, TSUI.LILAC, 22, Vector2(0, 60))
		noads.pressed.connect(_on_no_ads)
		buttons.add_child(noads)
	var cancel := TSUI.button("Not now", TSUI.GREY, 24, Vector2(0, 60))
	cancel.pressed.connect(_close_ad)
	buttons.add_child(cancel)
	_ad_card["cancel"] = cancel
	TSUI.juice(box)
	TSUI.reveal(_ad_card["root"], _ad_card["panel"])


func _on_ad_watch() -> void:
	if _ad_watching or Ads.is_busy():
		return
	_ad_watching = true
	(_ad_card["buttons"] as Control).visible = false
	var progress: ProgressBar = _ad_card["progress"]
	progress.visible = Ads.simulated
	progress.value = 0.0
	(_ad_card["status"] as Label).text = "Ad playing..." if Ads.simulated else "Loading ad..."
	if Ads.simulated:
		create_tween().tween_property(progress, "value", 100.0, Ads.SIMULATED_SECONDS)
	if _ad_reward == "next_level":
		Ads.interstitial_closed.connect(func(): _on_ad_result(true), CONNECT_ONE_SHOT)
		Ads.show_interstitial()
	else:
		Ads.rewarded_result.connect(_on_ad_result, CONNECT_ONE_SHOT)
		Ads.show_rewarded("extra_heart" if _ad_reward == "life" else "booster_" + _ad_reward)


func _on_ad_result(earned: bool) -> void:
	if not is_inside_tree():
		return
	_ad_watching = false
	if earned:
		_on_ad_finished()
		return
	(_ad_card["progress"] as Control).visible = false
	(_ad_card["buttons"] as Control).visible = true
	(_ad_card["status"] as Label).text = "The ad didn't finish -- no reward this time."


func _on_ad_finished() -> void:
	match _ad_reward:
		"next_level":
			_ad_card["root"].visible = false
			_play_after(current_level)
		"life":
			_ad_card["root"].visible = false
			lose_ad_used = true
			_revive(1)
		_:
			TSProfile.add_boosters(_ad_reward, 1)
			TSProfile.save()
			(_ad_card["progress"] as Control).visible = false
			(_ad_card["status"] as Label).text = "You earned 1 %s!" % TSProfile.BOOSTER_NAMES[_ad_reward][1]
			var buttons: VBoxContainer = _ad_card["buttons"]
			for c in buttons.get_children():
				c.visible = c == _ad_card["cancel"]
			(_ad_card["cancel"] as Button).text = "Done"
			buttons.visible = true
			_refresh_hud()


func _on_ad_buy() -> void:
	var cost := TSProfile.booster_buy_cost(_ad_reward)
	if _ad_watching or TSProfile.coin_count < cost:
		return
	TSProfile.coin_count -= cost
	TSAnalytics.spent("Booster", str(_ad_reward).capitalize(), cost)
	TSProfile.add_boosters(_ad_reward, TSProfile.booster_buy_count(_ad_reward))
	TSProfile.save()
	TSSfx.play("upgrade")
	_close_ad()
	_refresh_hud()


func _on_no_ads() -> void:
	if _ad_watching:
		return
	Billing.purchase_result.connect(func(id: String, ok: bool):
		if is_inside_tree() and id == Billing.NO_ADS and ok:
			if TSProfile.BOOSTERS.has(_ad_reward):
				_open_ad(_ad_reward)
			else:
				_on_ad_finished(), CONNECT_ONE_SHOT)
	Billing.purchase(Billing.NO_ADS)


func _close_ad() -> void:
	if _ad_watching:
		return
	TSUI.conceal(_ad_card["root"])


# -- walkthroughs --------------------------------------------------------------------

func _maybe_start_tutorials() -> void:
	if _forgiving() and TSProfile.tutorial_seen:
		_point_first()   # level 1 again (a retry, or back after leaving): the arrow at once
	if not TSProfile.tutorial_seen and current_level == 1:
		_start_tutorial()
	elif current_level == 2 and not TSProfile.slide_tutorial_seen:
		_start_slide_tutorial()
	elif board.boss_max > 0 and not TSProfile.boss_tutorial_seen:
		_start_boss_tutorial()
	elif TSProfile.bombs_unlocked and not TSProfile.bomb_tutorial_seen and current_level >= TSProfile.BOMB_UNLOCK_LEVEL:
		_start_bomb_tutorial()
	elif board.ties_left() > 0 and not TSProfile.tie_tutorial_seen:
		# (the Daily Egg too: it can bring tie-downs before level 10 does)
		_start_tie_tutorial()
	elif not board.geodes.is_empty() and not TSProfile.geode_tutorial_seen:
		_start_geode_tutorial()
	elif not board.vined.is_empty() and not TSProfile.vine_tutorial_seen:
		_start_vine_tutorial()
	elif not board.locked.is_empty() and not TSProfile.lock_tutorial_seen:
		_start_lock_tutorial()
	elif not board.prisms.is_empty() and not TSProfile.prism_tutorial_seen:
		_start_blocker_card(board.prisms.keys()[0], func() -> void: TSProfile.prism_tutorial_seen = true, "Prism stones! Only a match of the prism's own colour, popped right next to it, breaks it -- bombs and rocks just bounce off. The Any Piece counts as every colour.")
	elif _blast_lesson_due():
		_start_blast_card()
	elif not board.fog.is_empty() and not TSProfile.fog_tutorial_seen:
		_start_blocker_card(board.top_piece(board.fog.keys()[0].x, board.fog.keys()[0].y), func() -> void: TSProfile.fog_tutorial_seen = true, "Fog! You can't see the colours under a cloud. Pop a piece right next to it to blow that part clear -- a bomb or a rock clears the whole cloud.")
	elif _in_thick_fog() and not board.fog.is_empty() and not TSProfile.thick_fog_seen:
		_start_thick_fog_card()
	elif TSProfile.swaps_unlocked and not TSProfile.swap_tutorial_seen:
		_start_booster_tutorial(_btn_swap, "swap", "The Any Piece! Tap it to turn your piece into a wild block that becomes whatever it touches -- drop it by any pair to make a match. " + _booster_offer("swap", "%d to keep" % TSProfile.SWAP_UNLOCK_GRANT))
	elif TSProfile.rocks_unlocked and not TSProfile.rocks_tutorial_seen:
		_start_rocks_tutorial()
	elif not TSProfile.pieces_intro_seen and _has_piece_limit():
		# Last in line: the first counted level with no other lesson.
		_start_pieces_intro()


## The first egg with tie-downs: the camera turns to one, the spotlight shows
## it and how it breaks, then the counter by the hearts.
func _start_tie_tutorial() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or board.ties_left() == 0:
		return
	var id: int = board.ties.keys()[0]
	_face(Vector2(board.plate_cols[id][0]))
	_snap_camera()
	_tutorial.finished.connect(func():
		TSProfile.tie_tutorial_seen = true
		TSProfile.save(), CONNECT_ONE_SHOT)
	_tutorial.start([
		{"rect": func() -> Rect2: return _piece_rect(id),
			"text": "A tie-down! These stakes hold the Milky in. Break pieces right next to one -- a match, a bomb or a rock -- to knock off a layer. The dots show how many hits it needs."},
		{"rect": func() -> Rect2: return _tie_pill.get_global_rect().grow_individual(0.0, -9.0, 0.0, -4.0),   # its own line, not the goal's over it
			"text": "This counts the tie-downs left. Break every one AND dig the hole to free the Milky!"},
	])


## The first egg with geodes: the camera turns to one and the spotlight shows
## how it breaks, and what it gives back.
func _start_geode_tutorial() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or board.geodes.is_empty():
		return
	var id: int = board.geodes.keys()[0]
	_face(Vector2(board.plate_cols[id][0]))
	_snap_camera()
	_tutorial.finished.connect(func():
		TSProfile.geode_tutorial_seen = true
		TSProfile.save()
		# Level 13 brings the Rocks too, free there only: their card right after.
		if _free_booster("rocks") and not TSProfile.rocks_tutorial_seen:
			_start_rocks_tutorial.call_deferred(), CONNECT_ONE_SHOT)
	_tutorial.start([
		{"rect": func() -> Rect2: return _piece_rect(id),
			"text": "A geode! It takes three hits -- break pieces right next to it (the dots count down). On the last one it cracks open and fires a rock that finishes a match for you."},
	])


## The first egg with creeping vines: the camera turns to one, and a card says
## how a vine holds a piece, how to cut it, and that it spreads if left.
func _start_vine_tutorial() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or board.vined.is_empty():
		return
	var id: int = board.vined.keys()[0]
	_face(Vector2(board.plate_cols[id][0]))
	_snap_camera()
	_tutorial.finished.connect(func():
		TSProfile.vine_tutorial_seen = true
		TSProfile.save(), CONNECT_ONE_SHOT)
	_tutorial.start([
		{"rect": func() -> Rect2: return _piece_rect(id),
			"text": "Creeping vines! A wrapped piece can't slide, but it still counts in a match of its colour, and pops with it. Pop a piece right next to it to cut the vine -- but leave it for %d drops and it spreads to the next piece!" % TSBoard.VINE_GROW_EVERY},
	])


## The first egg with padlocks: the camera turns to one, and a card says that
## nothing breaks a padlock -- but the key, buried under the gold glint, opens them all.
func _start_lock_tutorial() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or board.locked.is_empty():
		return
	var id: int = board.locked.keys()[0]
	_face(Vector2(board.plate_cols[id][0]))
	_snap_camera()
	var key := board.key_piece
	_tutorial.finished.connect(func():
		TSProfile.lock_tutorial_seen = true
		TSProfile.save(), CONNECT_ONE_SHOT)
	var steps: Array = [
		{"rect": func() -> Rect2: return _piece_rect(id),
			"text": "Padlocks! Nothing can break a locked stone -- not a match, a bomb or a rock."},
	]
	if key != TSBoard.HOLE:
		steps.append({"rect": func() -> Rect2:
			if board.plate_cols.has(key):
				_face(Vector2(board.plate_cols[key][0]))
				_snap_camera()
			return _piece_rect(key),
			"text": "The key is buried under the gold glint. Dig down to it and pop it, and every padlock on the egg snaps open!"})
	_tutorial.start(steps)


## The first fog level: what it is, over the whole egg.
func _start_thick_fog_card() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_face(Vector2(0, TSBoard.ROWS / 2))
	_snap_camera()
	_tutorial.finished.connect(func():
		TSProfile.thick_fog_seen = true
		TSProfile.save(), CONNECT_ONE_SHOT)
	_tutorial.start([{"rect": func() -> Rect2: return _piece_rect(board.top_piece(0, TSBoard.ROWS / 2)),
		"text": "Thick fog! Most of this egg is hidden. Start in the clearing and blow the fog away as you go. A guess in the fog never costs a heart."}])


## A new blocker's first egg: the camera turns to piece `id` and one card
## explains it; `seen` marks it seen.
func _start_blocker_card(id: int, seen: Callable, text: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or not board.plate_cols.has(id):
		return
	_face(Vector2(board.plate_cols[id][0]))
	_snap_camera()
	_tutorial.finished.connect(func():
		seen.call()
		TSProfile.save(), CONNECT_ONE_SHOT)
	_tutorial.start([{"rect": func() -> Rect2: return _piece_rect(id), "text": text}])


## The bombs card: bombs start out buried, so it waits for the first one dug up
## (_finish_drop), or comes at once on an egg resumed with one showing.
func _blast_lesson_due() -> bool:
	return not TSProfile.blast_tutorial_seen and _shown_blast_piece() != TSBoard.HOLE


func _start_blast_card() -> void:
	_start_blocker_card(_shown_blast_piece(), func() -> void: TSProfile.blast_tutorial_seen = true, "Bombs! Pieces with a little bomb on them explode when they pop and blow up everything around them -- even the layer below. Set one off to start a big chain!")


## A drop has just dug up the first bomb: the card, once the pieces have flown.
const BLAST_CARD_WAIT := 0.9
func _blast_card_soon() -> void:
	await get_tree().create_timer(BLAST_CARD_WAIT).timeout
	if is_inside_tree() and state == State.PLAYING and not _tutorial.visible and not _any_card_open() and not _escaping and _blast_lesson_due():
		_start_blast_card()


## A bomb piece on the surface for the bombs card to point at (HOLE if none shows).
func _shown_blast_piece() -> int:
	var ids: Array = board.charged.keys()
	ids.sort()
	for id in ids:
		if board.shows(id):
			return id
	return TSBoard.HOLE


## Level 1's walkthrough, hands-on: the egg is already turned to a match, the
## arrow and the glow stay on it, and the player has to aim there and then
## double-tap a pop. The next piece and the hearts wait for a later hint.
## Skip is the walkthrough's own (a gated step offers it after a few seconds).
func _start_tutorial() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if not _point_to_match():
		TSProfile.tutorial_seen = true
		TSProfile.save()
		return
	_lesson_aim = cursor
	_lesson_glow = board.match_preview(current_offsets(), cursor, cur_type, _current_depth())
	# The match in the middle of the view, and the held piece round the back of
	# the egg till the first tap: beside the match it glows too, like a second target.
	_face(_piece_centre())
	cursor.x = board.wrap_col(cursor.x + TSBoard.COLS / 2)
	_clamp_cursor()
	var guard := 0
	while _covers_lesson() and guard < 10:
		cursor.x = board.wrap_col(cursor.x + 2)
		_clamp_cursor()
		guard += 1
	_snap_camera()
	_refresh_piece()
	_tutorial.finished.connect(func():
		var skipped: bool = _tutorial.ended_by_skip
		TSProfile.tutorial_seen = true
		TSProfile.save()
		if not skipped:
			_cheer_first_move()
		_point_first(), CONNECT_ONE_SHOT)
	# A tapping hand and one short line. The glow and the arrow mark the target; the
	# player has to tap it, then double-tap. A cheer follows the pop and does
	# not hold the egg.
	_tutorial.start([
		{"id": "aim", "gate": true, "rect": _ball_rect, "icon": "tap", "key": "TUT_AIM", "text": "Tap the glowing spot"},
		{"id": "drop", "gate": true, "rect": _ball_rect, "icon": "double", "key": "TUT_DROP", "text": "Double-tap to drop it!"},
	])
	_refresh_piece()
	# _snap_camera runs _process, which hides the arrow while the lesson is not
	# up yet. Put it back now that the step is showing; it stays until the pop.
	if _pointer != null:
		_pointer.visible = true


## A short "Nice!" after the first guided pop. It does not block the next drop.
func _cheer_first_move() -> void:
	if not is_inside_tree():
		return
	var cheer := TSUI.outlined(TSUI.label(tr("TUT_NICE"), 48, TSUI.PINK, HORIZONTAL_ALIGNMENT_CENTER), TSUI.INK, 12)
	cheer.set_anchors_preset(Control.PRESET_CENTER)
	cheer.offset_left = -160.0
	cheer.offset_right = 160.0
	cheer.offset_top = -80.0
	cheer.offset_bottom = -20.0
	cheer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cheer.modulate.a = 0.0
	_hud.add_child(cheer)
	var tw := cheer.create_tween()
	tw.tween_property(cheer, "modulate:a", 1.0, 0.12)
	tw.tween_interval(0.65)
	tw.tween_property(cheer, "modulate:a", 0.0, 0.25)
	tw.tween_callback(cheer.queue_free)


## Level 1's lesson is showing, so the arrow stays on the glowing match.
func _in_first_lesson() -> bool:
	return _tutorial != null and (_tutorial.on_step("aim") or _tutorial.on_step("drop"))


## The held piece covers the lesson's glowing match, and a drop there would pop.
func _covers_lesson() -> bool:
	if _lesson_aim.x < 0 or state != State.PLAYING:
		return false
	var cells := board.footprint_cells(current_offsets(), cursor)
	var target := board.footprint_cells(current_offsets(), _lesson_aim)
	var on_it := false
	for c in cells:
		if target.has(c):
			on_it = true
			break
	if not on_it:
		return false
	return board.combo_preview(current_offsets(), cursor, cur_type, _current_depth()) >= TSBoard.MIN_MATCH


## The aim step advances once the piece sits on the glow.
func _check_aim_lesson() -> void:
	if _tutorial.on_step("aim") and _covers_lesson():
		_tutorial.gate_passed()


## The first pop on level 1 ends the lesson (aim and drop, if either is still
## up) and, if the egg is still going, points out the next piece.
func _on_first_pop(chain: int) -> void:
	if not _forgiving() or chain <= 0:
		return
	var first := not _popped
	_popped = true
	if _in_first_lesson():
		_tutorial.gate_passed()
		if _in_first_lesson():
			_tutorial.gate_passed()
	if not TSProfile.goal_tutorial_seen:
		_start_goal_card()


## Level 1, once the first pop has played out: what all this is for. The goal's
## squares have just begun to fill, so the card points at them; the arrow is
## back on the next match after it. With a card open it waits for the next pop.
func _start_goal_card() -> void:
	var at_drop := drops
	await get_tree().create_timer(GOAL_CARD_AFTER).timeout
	if not is_inside_tree() or TSProfile.goal_tutorial_seen or not _forgiving() or state != State.PLAYING or drops < at_drop or _any_card_open() or _tutorial.visible:
		return
	var n := _escape_size()
	_tutorial.finished.connect(func():
		TSProfile.goal_tutorial_seen = true
		TSProfile.save()
		if state == State.PLAYING:
			_point_to_match(), CONNECT_ONE_SHOT)
	_tutorial.start([{"id": "goal", "rect": _goal_box.get_global_rect,
		"text": "Nice pop! Now dig a %dx%d hole to free the Milky inside. These squares fill in as your hole grows." % [n, n]}])


func _on_tutorial_step(index: int, id: String) -> void:
	TSAnalytics.tutorial_step(index, id if id != "" else "card", current_level)


## Skip is the walkthrough's own button. A normal finish is not a skip.
func _on_tutorial_closed() -> void:
	if _tutorial == null or not _tutorial.ended_by_skip or _tutorial.steps.is_empty():
		return
	var index := clampi(_tutorial.step_index, 0, _tutorial.steps.size() - 1)
	var id := str(_tutorial.steps[index].get("id", ""))
	TSAnalytics.tutorial_skip(index, id if id != "" else "card", current_level)


## Level 2's lesson, hands-on: the egg turns to a flat line that can slide
## (smashing grey if it can), the spotlight waits until the player holds it
## and drags it, and then a card says what sliding does and does not do.
## The player is handed a flat line for it, since only pieces like the one
## you hold will slide.
func _start_slide_tutorial() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var id := _slide_example(TSBoard.I_FLAT)
	if id == TSBoard.HOLE:
		return   # nothing can slide on this ball; the lesson waits for another
	_lesson_line = id
	cur_type = TSBoard.I_FLAT
	_face(_cells_middle(board.plate_cols[id]))
	_snap_camera()
	_refresh_piece()
	_refresh_hud()
	_tutorial.finished.connect(func():
		TSProfile.slide_tutorial_seen = true
		TSProfile.save(), CONNECT_ONE_SHOT)
	_tutorial.start([
		{"id": "slide", "gate": true, "rect": func() -> Rect2: return _piece_rect(id),
			"text": "Sliding! Press this line and drag it. You can slide any piece like the one you're holding."},
		{"rect": _ball_rect, "text": "A slide smashes grey blocks in its way, but never makes a match by itself -- slide pieces together, then drop one on them. Slides never cost a heart."},
	])


## The middle of some cells (in columns and rows, for _face), each counted
## from the first the short way round: a line across the seam (columns 18, 19,
## 0, 1) has its middle at 19.5, not at 9.5 -- the far side of the egg.
static func _cells_middle(cells: Array) -> Vector2:
	var first: Vector2i = cells[0]
	var sum := Vector2.ZERO
	for cell in cells:
		var v: Vector2i = cell
		sum += Vector2(first.x + posmod(v.x - first.x + TSBoard.COLS / 2, TSBoard.COLS) - TSBoard.COLS / 2, v.y)
	return sum / float(cells.size())


## The sliding lesson's press: anywhere in its spotlight grabs the lesson's
## line (not just its exact cells -- a finger near the edge used to grab a
## neighbour that cannot slide). Elsewhere, an ordinary hold.
func _grab_lesson_line(at: Vector2) -> void:
	if _lesson_line != TSBoard.HOLE and board.plate_cols.has(_lesson_line) and _piece_rect(_lesson_line).has_point(at):
		selected = _lesson_line
		_gesture = Gesture.SLIDING
		_slide_drag = Vector2.ZERO
		_last_tap_ms = -100000
		_refresh_piece()
		_refresh_hud()
	else:
		_begin_hold()


## Slides the held piece the way that best matches `drag` that is open --
## trying the others, nearest first, when that one is blocked. For the lesson,
## where any honest drag has to work.
func _slide_any(drag: Vector2) -> void:
	if not _has_selection():
		return
	var cell: Vector2i = board.plate_cols[selected][0]
	var depth := float(board.depth_of(selected))
	var from := _camera.unproject_position(TSBoardView.cell_transform(cell.x, cell.y, depth).origin)
	var ways: Array = []
	for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var d: Vector2i = dir
		if board.slide_preview(selected, d) < 0:
			continue
		var to := _camera.unproject_position(TSBoardView.cell_transform(board.wrap_col(cell.x + d.x), cell.y + d.y, depth).origin)
		ways.append([(to - from).normalized().dot(drag.normalized()), d])
	if ways.is_empty():
		return
	ways.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	_slide(ways[0][1])


## Whether the walkthrough is waiting for something done on the egg itself --
## the slide lesson's hold-and-drag, Level 1's aim and drop -- so
## touches must reach the board. Its dark panels still block everything
## outside the spotlight.
func _lesson_wants_board() -> bool:
	return _tutorial.on_step("slide") or _tutorial.on_step("aim") or _tutorial.on_step("drop")


## A piece of `kind` showing on the surface that can slide, preferring one
## that smashes grey on the way, near the middle rows -- or HOLE if none can.
func _slide_example(kind: int) -> int:
	var best := TSBoard.HOLE
	var best_score := -1
	for c in TSBoard.COLS:
		for r in TSBoard.ROWS:
			var id := board.top_piece(c, r)
			if not board.can_slide(id, kind):
				continue
			for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var smash := board.slide_preview(id, dir)
				if smash < 0:
					continue
				var score := smash * 10 + 8 - absi(r * 2 + 1 - TSBoard.ROWS)
				if score > best_score:
					best_score = score
					best = id
	return best


## Where a piece is on screen: round its showing blocks, with some margin.
func _piece_rect(id: int) -> Rect2:
	if not board.plate_cols.has(id):
		return _ball_rect()
	var rect := Rect2()
	var first := true
	for col in board.plate_cols[id]:
		var v: Vector2i = col
		var at := _camera.unproject_position(TSBoardView.cell_transform(v.x, v.y, float((board.cells[v.x][v.y] as Array).size())).origin)
		rect = Rect2(at, Vector2.ZERO) if first else rect.expand(at)
		first = false
	return rect.grow(34.0)


## Portrait: the field of view is fixed across the narrow width, so the egg
## fills the screen side to side whatever the phone's height. On a screen
## wider than WIDE_ASPECT (a foldable opened up, an iPad) it is fixed by the
## height instead, so the egg looks as it does on the widest portrait screen
## rather than spilling off the top and bottom.
func _fit_camera() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= vp.y * WIDE_ASPECT:
		_camera.keep_aspect = Camera3D.KEEP_WIDTH
		_camera.fov = CAMERA_FOV
	else:
		_camera.keep_aspect = Camera3D.KEEP_HEIGHT
		_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(CAMERA_FOV * 0.5)) / WIDE_ASPECT))


## Half the width and height the camera sees at this depth.
func _view_half(depth: float) -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	var t := depth * tan(deg_to_rad(_camera.fov * 0.5))
	if _camera.keep_aspect == Camera3D.KEEP_WIDTH:
		return Vector2(t, t * vp.y / vp.x)
	return Vector2(t * vp.x / vp.y, t)


func _ball_rect() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	var wide := minf(vp.x - 120.0, vp.y * 0.55)   # on an opened foldable the egg is far narrower than the screen
	return Rect2(Vector2((vp.x - wide) * 0.5, vp.y * 0.28), Vector2(wide, vp.y * 0.42))


# Put the camera where it is heading at once, so the walkthrough can point at
# something on the egg straight away.
func _snap_camera() -> void:
	_cam_theta = _cam_target_theta
	_cam_phi = _cam_target_phi
	_process(0.0)


## Level 3's lesson: bombs arrive here. One card, no gated steps -- tap the
## bomb, then double-tap the egg -- so the player can try it without sitting
## through a three-step lock.
func _start_bomb_tutorial() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or not _btn_bomb.visible:
		return
	_tutorial.finished.connect(func():
		TSProfile.bomb_tutorial_seen = true
		TSProfile.save(), CONNECT_ONE_SHOT)
	_tutorial.start([
		{"rect": _btn_bomb.get_global_rect,
			"text": ("Bombs! Tap the bomb, then double-tap the egg to blast a hole. They're free on this level -- keep %d for later." % TSProfile.BOMB_UNLOCK_GRANT) if _free_booster("bomb") else "Bombs! Tap the bomb, then double-tap the egg to blast a hole."},
	])


## The boss's health bar with the GOAL tag on its top edge.
func _boss_bar_rect() -> Rect2:
	return _boss_bar.get_global_rect().grow_individual(8.0, 18.0, 8.0, 8.0)


func _hearts_rect() -> Rect2:
	var r := _hearts[0].get_global_transform() * Rect2(-24, -24, 48, 48)
	for h in _hearts:
		r = r.merge(h.get_global_transform() * Rect2(-24, -24, 48, 48))
	return r


## Android back: close a card, or pause; from the pause menu, park and go Home.
func on_back_requested() -> bool:
	if _ad_card["root"].visible:
		_close_ad()
		return true
	if not _notify_card.is_empty() and _notify_card["root"].visible:
		TSUI.conceal(_notify_card["root"])
		return true
	if _tutorial.visible or _win_card["root"].visible or _lose_card["root"].visible:
		return true
	if _pause["root"].visible:
		TSUI.conceal(_pause["root"])
		return true
	if state == State.PLAYING:
		_open_pause()
		return true
	# Won or lost with its card still to come (the critter flying out, the
	# loss sinking in): back waits for the card rather than skipping it.
	return state == State.WON or state == State.LOST


## The next piece and the holding tray, for the walkthrough to point at.
func _piece_column_rect() -> Rect2:
	var r := _hold_tray.get_global_rect()
	r.position.y -= _tray_top - _next_mid_y + 40.0   # up over the next piece
	r.size.y += _tray_top - _next_mid_y + 40.0
	return r.grow(16.0)


func _on_booster_button(at: Vector2) -> bool:
	for btn in [_btn_bomb, _btn_swap, _btn_rocks]:
		if (btn as Control).visible and (btn as Control).get_global_rect().has_point(at):
			return true
	return false


func _start_rocks_tutorial() -> void:
	_start_booster_tutorial(_btn_rocks, "rocks", "Rocks! Tap to fire two rocks: each one lands on a pair and finishes the match. " + _booster_offer("rocks", "%d shots to keep" % TSProfile.ROCKS_UNLOCK_GRANT))


## A booster's card ends with what the player gets: free on its lesson level,
## else (the lesson came late) how many they hold.
func _booster_offer(id: String, keep: String) -> String:
	return "Free on this level, and %s." % keep if _free_booster(id) else "You have %d -- save them for a tricky egg!" % TSProfile.booster_count(id)


## The Any Piece's or Rocks' walkthrough, once, the first level it is there.
func _start_booster_tutorial(btn: Button, id: String, text: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or not btn.visible:
		return
	_tutorial.finished.connect(func():
		if id == "swap":
			TSProfile.swap_tutorial_seen = true
		else:
			TSProfile.rocks_tutorial_seen = true
		TSProfile.save(), CONNECT_ONE_SHOT)
	_tutorial.start([{"rect": btn.get_global_rect, "text": text}])


## Tie-downs (TSBoard.TIE): keeps the counter by the hearts up to date (each
## one's break is heard as it snaps: _on_tile_popped). A new ball (_ties_seen
## -1) just takes its count.
func _note_ties() -> void:
	var left := board.ties_left()
	if _ties_seen < 0:
		_level_ties = left
	_ties_seen = left
	_tie_pill.visible = _level_ties > 0
	_tie_label.text = "%d tie-down%s left" % [left, "" if left == 1 else "s"]
	_strike_goal(_tie_pill, _level_ties > 0 and left == 0)


## A done goal row struck out: a pencil slides along it drawing a wobbly ink
## line through its icon and words, then lifts away. The line goes again when the row
## is not done (a new egg).
const STRIKE_PENCIL := 40.0
const GOAL_TIE_ICON := 34.0

func _strike_goal(row: Control, done: bool, animate := true) -> void:
	var old := row.get_node_or_null("Strike")
	if not done:
		if old != null:
			row.remove_child(old)
			old.queue_free()
		return
	if old != null:
		return
	var strike := Control.new()
	strike.name = "Strike"
	strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strike.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strike.set_meta("t", 0.0)
	row.add_child(strike)
	var at := func(f: float) -> Vector2:
		return Vector2(-4.0 + (strike.size.x + 8.0) * f, strike.size.y * 0.56 + sin(f * 9.0) * 1.6 - f * 3.0)
	strike.draw.connect(func():
		var t: float = strike.get_meta("t")
		if t <= 0.0:
			return
		var pts := PackedVector2Array()
		for i in 17:
			pts.append(at.call(t * i / 16.0))
		strike.draw_polyline(pts, TSToon.INK, 4.0, true))
	if not animate:
		strike.set_meta("t", 1.0)
		return
	var pencil := TSIcon.make("pencil", STRIKE_PENCIL)
	pencil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pencil.position = at.call(0.0) - Vector2(0.12, 0.88) * STRIKE_PENCIL
	strike.add_child(pencil)
	var tw := strike.create_tween()
	tw.tween_method(func(t: float):
		strike.set_meta("t", t)
		strike.queue_redraw()
		pencil.position = at.call(t) - Vector2(0.12, 0.88) * STRIKE_PENCIL, 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(pencil, "modulate:a", 0.0, 0.25)
	tw.tween_callback(pencil.queue_free)


const GOAL_CELL := 16.0
const GOAL_GAP := 3.0

## The goal pill: "Make a 3x3 hole", and a 3x3 grid with one square filled per
## cell already open in the best spot for it -- the level's progress. Not on a
## Keeper fight (its bar is the goal). A square more lights up with a pop.
func _refresh_goal() -> void:
	if _goal_pill == null:
		return
	# Kept up through the win, so the last goal can be struck out as the critter escapes.
	var show := (state == State.PLAYING or state == State.WON) and board.boss_max <= 0
	_goal_pill.visible = show
	_goal_box.visible = show
	if not show:
		return
	var k := _escape_size()
	var open := mini(int(board.best_escape_patch(k)["open"]), k * k)
	# The hole dug but tie-downs still holding the critter: say what is left.
	_goal_label.text = "Make a %dx%d hole" % [k, k]
	_strike_goal(_goal_row_box, open >= k * k)
	var side := k * (GOAL_CELL + GOAL_GAP) - GOAL_GAP
	_goal_grid.custom_minimum_size = Vector2(side, side)
	var icon_col := maxf(side, GOAL_TIE_ICON)
	_goal_icon_box.custom_minimum_size.x = icon_col
	_tie_icon_box.custom_minimum_size.x = icon_col
	if _goal_open >= 0 and open > _goal_open:
		_goal_pill.pivot_offset = _goal_pill.size * 0.5
		var pop := _goal_pill.create_tween()
		pop.tween_property(_goal_pill, "scale", Vector2.ONE * 1.12, 0.08)
		pop.tween_property(_goal_pill, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_goal_open = open
	_goal_grid.queue_redraw()


func _draw_goal_grid() -> void:
	_draw_hole_grid(_goal_grid, _escape_size(), _goal_open)


## A k x k grid of squares on c, the first `open` of them filled in.
static func _draw_hole_grid(c: Control, k: int, open: int) -> void:
	for i in k * k:
		var r := Rect2(Vector2(i % k, i / k) * (GOAL_CELL + GOAL_GAP), Vector2(GOAL_CELL, GOAL_CELL))
		c.draw_rect(r, TSUI.MINT if i < open else Color(TSToon.INK, 0.12))
		c.draw_rect(r, TSToon.INK, false, 2.0)


## The out-of-hearts card's goal list: the same GOAL tag and rows as the goal
## pill -- the hole (its grid showing how much is dug) and, on levels with
## them, the tie-downs left -- with what is already done struck out and faded,
## so what is still to do stands out.
func _goal_checklist() -> Control:
	var k := _escape_size()
	var open := mini(int(board.best_escape_patch(k)["open"]), k * k)
	var ties := board.ties_left()
	var side := k * (GOAL_CELL + GOAL_GAP) - GOAL_GAP
	var icon_col := maxf(side, GOAL_TIE_ICON)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", TSUI.sb(TSUI.CARD, 20, 3, 2, 9))
	(pill.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_left = 16.0
	(pill.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_right = 18.0
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var rows := TSUI.vbox(2)
	pill.add_child(rows)
	var grid := Control.new()
	grid.custom_minimum_size = Vector2(side, side)
	grid.draw.connect(func(): _draw_hole_grid(grid, k, open))
	rows.add_child(_checklist_row(grid, icon_col, "Make a %dx%d hole" % [k, k], open >= k * k))
	if _level_ties > 0:
		rows.add_child(_checklist_row(TSIcon.make("tie", GOAL_TIE_ICON), icon_col,
			"%d tie-down%s left" % [ties, "" if ties == 1 else "s"], ties == 0))
	var out := TSUI.vbox(-12)
	out.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var tag := TSUI.pill("GOAL", TSUI.BUTTER, 16)
	tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tag.z_index = 1
	out.add_child(tag)
	out.add_child(pill)
	return out


func _checklist_row(icon: Control, icon_col: float, text: String, done: bool) -> Control:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var h := TSUI.hbox(10)
	row.add_child(h)
	var cell := CenterContainer.new()
	cell.custom_minimum_size.x = icon_col
	cell.add_child(icon)
	h.add_child(cell)
	h.add_child(TSUI.label(text, 26, TSUI.INK))
	if done:
		h.modulate.a = 0.45
		_strike_goal(row, true, false)
	return row


## The sky for this level's time of day -- every five levels the day moves on,
## morning to day to sunset to night to dawn (TSToon.sky_for_level) -- and the
## light on the egg tinted to match.
## The sleigh is drawn (TSSleigh) into a small transparent texture, worn by a
## quad that rides with the camera between the paper and the egg -- so the
## egg hides it as it passes behind.
func _make_sleigh() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(TSSleigh.SIZE)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	_sleigh = TSSleigh.new()
	_sleigh.steer = false
	vp.add_child(_sleigh)
	_sleigh_quad = MeshInstance3D.new()
	_sleigh_quad.mesh = QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = vp.get_texture()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_sleigh_quad.material_override = mat
	_sleigh_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sleigh_quad.visible = false
	_camera.add_child(_sleigh_quad)


## Places the sleigh on its pass across the top of the sky, the texture
## redrawn only while it is up.
func _fly_sleigh() -> void:
	if _sleigh == null:
		return
	var vp := _sleigh.get_parent() as SubViewport
	_sleigh_quad.visible = _sleigh.flying
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _sleigh.flying else SubViewport.UPDATE_DISABLED
	if not _sleigh.flying:
		return
	var half := _view_half(SLEIGH_DEPTH)
	var half_w := half.x
	var half_h := half.y
	var w := minf(half_w, half_h * WIDE_ASPECT) * 2.0 * 0.42
	var h := w * TSSleigh.SIZE.y / TSSleigh.SIZE.x
	var u := 1.0 - _sleigh.progress if _sleigh.flip else _sleigh.progress
	var x := lerpf(-half_w - w * 0.6, half_w + w * 0.6, u)
	var y := half_h * (0.62 + 0.12 * _sleigh.progress) + sin(_sleigh.progress * TAU * 1.5) * h * 0.08
	_sleigh_quad.position = Vector3(x, y, -SLEIGH_DEPTH)
	_sleigh_quad.scale = Vector3(-w if _sleigh.flip else w, h, 1.0)


## New Year's fireworks behind the egg (TSFireworks), drawn like the sleigh: in
## a see-through texture on a quad between the paper and the egg. They climb
## from the far hill and burst in the clear sky between the goal and the egg.
func _make_fireworks() -> void:
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	_fireworks = TSFireworks.new()
	_fireworks.gap = Vector2(4.5, 8.0)   # rarer than on Home: the egg is what matters here
	_fireworks.area = func() -> Rect2:
		var view := get_viewport().get_visible_rect().size
		return Rect2(view.x * 0.18, view.y * 0.17, view.x * 0.78, view.y * 0.18)
	_fireworks.ground = func(_x: float) -> float: return get_viewport().get_visible_rect().size.y * 0.71
	vp.add_child(_fireworks)
	_fireworks_quad = MeshInstance3D.new()
	_fireworks_quad.mesh = QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA   # as the texture comes out
	mat.albedo_texture = vp.get_texture()
	_fireworks_quad.material_override = mat
	_fireworks_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fireworks_quad.visible = false
	_camera.add_child(_fireworks_quad)


## Moves the fireworks on, the texture filling the screen and redrawn only
## while something is in the air. None over a boss's storm.
func _fly_fireworks(delta: float) -> void:
	if _fireworks == null:
		return
	var vp := _fireworks.get_parent() as SubViewport
	if board == null or board.boss_max <= 0 or _fireworks.busy():
		_fireworks.step(minf(delta, 0.1))
	var busy := _fireworks.busy()
	_fireworks_quad.visible = busy
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if busy else SubViewport.UPDATE_DISABLED
	if not busy:
		return
	var view := get_viewport().get_visible_rect().size
	var shown := Vector2i(view)
	if vp.size_2d_override != shown:
		vp.size_2d_override = shown
		vp.size = shown
	_fireworks.queue_redraw()
	var half := _view_half(SLEIGH_DEPTH)
	_fireworks_quad.position = Vector3(0.0, 0.0, -SLEIGH_DEPTH)
	_fireworks_quad.scale = Vector3(half.x * 2.0, half.y * 2.0, 1.0)


## A boss egg's sky flickers with lightning now and then while it's played:
## the sky flashes pale, twice, and fades back.
var _storm_next := 4.0
var _storm_tween: Tween
func _storm(delta: float) -> void:
	if board == null or board.boss_max <= 0 or state != State.PLAYING:
		return
	_storm_next -= delta
	if _storm_next > 0.0:
		return
	_storm_next = randf_range(6.0, 13.0)
	var top: Color = TSToon.BOSS_SKY["top"]
	var flash := Color(0.95, 0.85, 0.95)
	if _storm_tween != null:
		_storm_tween.kill()
	var tw := create_tween()
	_storm_tween = tw
	for k in 2:
		tw.tween_method(func(c: Color) -> void: _sky_mat.set_shader_parameter("paper", c), flash, top, 0.12 if k == 0 else 0.45)
		if k == 0:
			tw.tween_interval(0.06)


## The music for the egg in play: the boss's song on a boss egg (level 11 and
## the boss fights), the level songs otherwise (SceneFlow asks as the game
## screen opens; _apply_sky as each egg starts).
func music_mode() -> String:
	return "boss" if board != null and board.boss_max > 0 else "level"


func _apply_sky() -> void:
	if SceneFlow._music_scene == self:
		(func() -> void: TSSfx.music(music_mode())).call_deferred()   # deferred: not while the scene is still setting up
	if _storm_tween != null:
		_storm_tween.kill()   # a flash mid-fade would leave its colour on the next sky
	var sky := TSToon.sky_for_level(current_level)
	if board.boss_max > 0:
		sky = TSToon.BOSS_SKY   # a stormy red night, with lightning (_storm)
	elif is_challenge:
		sky = TSToon.CHALLENGE_SKY   # a violet arena dusk, gold sparks
	TSToon.apply_sky(_sky_mat, sky)
	if _fireworks != null:
		_fireworks.night = float(sky["stars"]) > 0.5
	_key_light.light_color = sky["light"]
	_env.ambient_light_color = sky["ambient"]


## The Keeper beaten: its stormy red sky fades back to the one the level had
## before it (the time of day of the level just won, or level 11's own).
const SKY_CLEAR_SECONDS := 1.6
func _clear_sky() -> void:
	if _storm_tween != null:
		_storm_tween.kill()
	var calm := TSToon.sky_for_level(current_level)
	_storm_tween = create_tween()
	_storm_tween.tween_method(func(t: float) -> void:
		var sky := TSToon.mix_sky(TSToon.BOSS_SKY, calm, t)
		TSToon.apply_sky(_sky_mat, sky)
		_key_light.light_color = sky["light"]
		_env.ambient_light_color = sky["ambient"], 0.0, 1.0, SKY_CLEAR_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## A block cracking on the ball (TSBoardView.tile_popped): sparks in its
## colour -- for stone, a pale puff of dust and a few chips -- with a pop that
## climbs in pitch with each wave of a chain, a little shockwave and a nudge of
## the camera once per beat (and, in a chain, the egg rocking: _wobble_egg).
## A clear shares one budget of sparks between its
## blocks, so a big one sparkles instead of turning to fog. Blocks round the
## back of the egg pop unseen, so they throw nothing over the front.
func _on_tile_popped(at: Vector3, outward: Vector3, kind: int, step: int, total: int, event: String) -> void:
	if not is_inside_tree() or _fx == null:
		return
	var stone := kind == TSBoard.BLOCKER or kind == TSBoard.GEODE
	var seen := outward.dot((_camera.global_position - at).normalized()) > 0.05
	var p := _camera.unproject_position(at)
	var colour: Color = TSBoardView.ARMOR_COLOR if event == "armor" else TSBoardView.TYPE_COLORS[kind]
	var now := Time.get_ticks_msec()
	# Each blocker has a voice of its own: a vine is snipped, a padlock clinks
	# (and the key springs them all open), armour clangs off, a tie-down knocks
	# as it loses a layer and snaps when it breaks, a geode tinks as it chips
	# and shatters into crystal when it opens, a stone cracks; pieces pop. Each
	# sound plays once a beat, so a clear of mixed blocks is heard as all of them.
	var sound := "pop"
	if event == "prism":
		sound = "prism"
		colour = (TSBoardView.TYPE_COLORS[kind] as Color).lerp(Color.WHITE, 0.3)
	elif event == "prism_break":
		sound = "shatter"
	elif event == "fog":
		sound = "puff"
	elif event == "blast":
		sound = "bomb"
		colour = TSBoardView.BLAST_SPARK
		colour = TSBoardView.FOG_PUFF
	elif event == "vine":
		sound = "snip"
		colour = TSBoardView.VINE_LEAF
	elif event == "boss":
		sound = "clang"
		colour = TSBoardView.BOSS_SPOT
		_boss_bump()
		_boss_hit(at, outward, seen)
	elif event == "locked":
		sound = "clink"
		colour = TSBoardView.LOCK_GOLD
	elif event == "unlock":
		sound = "unlock"
		colour = TSBoardView.LOCK_GOLD
	elif event == "armor":
		sound = "clang"
	elif kind == TSBoard.TIE:
		sound = "knock" if event == "hit" else "snap"
	elif kind == TSBoard.GEODE:
		sound = "tink" if event == "hit" else "shatter"
	elif kind == TSBoard.BLOCKER:
		sound = "crack"
	# Each wave of a chain a step up the major pentatonic scale, so a long
	# chain climbs like a tune; a hair of detune keeps repeats alive.
	var note: int = POP_SCALE[mini(step - 1, POP_SCALE.size() - 1)]
	var pitch := pow(2.0, float(note) / 12.0) * randf_range(0.985, 1.015)
	if now - int(_sound_clocks.get(sound, 0)) > 45:
		_sound_clocks[sound] = now
		if sound == "pop":
			TSSfx.play("pop%d" % (randi() % 3), pitch)
		elif sound == "crack":
			TSSfx.play(sound, pitch)
		else:   # the blockers' own sounds keep their note, give or take
			TSSfx.play(sound, randf_range(0.95, 1.05))
	if seen:
		match sound:
			"clang":   # sparks off the steel
				_fx.burst(p, [Color(1.0, 0.86, 0.42), Color.WHITE], 5, 360.0, 0.35, 6.0, 500.0, true)
			"snap":    # splinters of the stake
				_fx.burst(p, [colour, colour.lightened(0.3)], 6, 420.0, 0.5, 5.0, 900.0)
			"shatter" when event == "prism_break":   # a rainbow of crystal
				_fx.burst(p, TSFxLayer.RAINBOW, 10, 420.0, 0.6, 8.0, 300.0, true)
			"shatter": # crystal glinting out of the geode
				_fx.burst(p, [Color(0.82, 1.0, 0.98), Color(0.55, 0.92, 0.9), Color.WHITE], 7, 380.0, 0.6, 8.0, 300.0, true)
			"snip":    # leaves fluttering down
				_fx.burst(p, [TSBoardView.VINE_LEAF, TSBoardView.VINE_GREEN], 6, 300.0, 0.7, 7.0, 500.0)
			"clink":   # a glint off the padlock
				_fx.burst(p, [TSBoardView.LOCK_GOLD, Color.WHITE], 3, 220.0, 0.3, 6.0, 0.0, true)
			"prism":   # a glint off the crystal
				_fx.burst(p, [colour, Color.WHITE], 3, 200.0, 0.3, 6.0, 0.0, true)
			"puff":    # wisps of cloud drifting off
				for k in 3:
					_fx.puff(p + Vector2(randf_range(-20.0, 20.0), randf_range(-12.0, 12.0)), Color(1, 1, 1, 0.8), 18.0, 0.6, Vector2(randf_range(-40.0, 40.0), -50.0))
			"bomb":    # a blast piece going off
				_fx.ring(p, Color(1.0, 0.72, 0.3), 16.0, 200.0, 0.4)
				_fx.burst(p, FUSE_SPARKS + [Color(1.0, 0.35, 0.25)], 16, 620.0, 0.55, 6.0, 700.0)
				_fx.puff(p, Color(0.55, 0.5, 0.6), 24.0, 0.7, Vector2(0.0, -60.0))
				_shake_screen(0.22)
			"unlock":  # the padlock springing open
				_fx.burst(p, [TSBoardView.LOCK_GOLD, Color(1.0, 0.95, 0.7), Color.WHITE], 9, 420.0, 0.6, 9.0, 300.0, true)
				_fx.ring(p, Color(TSBoardView.LOCK_GOLD, 0.9), 10.0, 80.0, 0.35)
	if now - _pop_clock > 45:   # one ring and camera nudge per beat, not per block
		_pop_clock = now
		if total >= SHIMMER_CLEAR and step == 1 and now - _shimmer_clock > 400:   # a big clear sparkles on top, once
			_shimmer_clock = now
			TSSfx.play("shimmer", pitch)
		_shake_screen(0.05 + 0.02 * float(mini(step, 4)))
		# A chain: from its second wave on, each wave bounces the egg out where
		# it pops, a little harder each time.
		if step <= 1:
			_wobble_step = 0
		elif step != _wobble_step:
			_wobble_step = step
			_wobble_egg(outward, 0.45 + 0.15 * float(mini(step, 5)))
		if seen:
			_fx.ring(p, Color(colour.lightened(0.5), 0.9), 10.0, 70.0 + 10.0 * float(mini(step, 4)), 0.3)
	if not seen:
		return
	var sparks := clampi(int(72.0 / float(maxi(total, 1))), 2, 8)
	if stone:
		_fx.puff(p, Color(1.0, 0.98, 0.95, 0.45), 16.0, 0.4, Vector2(0.0, -24.0))
		_fx.burst(p, [colour.lightened(0.2), Color(0.9, 0.88, 0.92)], mini(sparks, 4), 340.0, 0.5, 6.0, 900.0)
	else:
		_fx.burst(p, [colour, colour.lightened(0.35), Color.WHITE], sparks, 420.0, 0.45, 7.5, 700.0)
		if step >= 2:
			_fx.burst(p, [Color.WHITE, Color(1.0, 0.9, 0.5)], 2, 200.0, 0.5, 9.0, 0.0, true)


## The level readout at the top, its font shrunk as the number
## grows so it never runs into the hearts (LEVEL 10000 and on).
const LEVEL_LABEL_WIDTH := 250.0
const LEVEL_TITLE_PX := 34   # LEVEL N: big enough to read, small enough that the goal leads
func _set_level_text() -> void:
	_lbl_level.text = "DAILY EGG" if is_daily else ("BOSS FIGHT" if is_boss_fight else ("CHALLENGE" if is_challenge else "LEVEL %d" % current_level))
	var font := _lbl_level.get_theme_font("font")
	var px := LEVEL_TITLE_PX
	while px > 24 and font.get_string_size(TSLang.t(_lbl_level.text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > LEVEL_LABEL_WIDTH:
		px -= 2
	_lbl_level.add_theme_font_size_override("font_size", px)


## The vines crept onto piece `id` after a drop that cut none: once the drop's
## pops have played, leaves burst off it with a rustling "sprout".
func _vines_spread(id: int) -> void:
	get_tree().create_timer(0.3).timeout.connect(func() -> void:
		if not is_inside_tree() or not board.plate_cols.has(id):
			return
		view.spawn_vine_growth(id)
		TSSfx.play("sprout")
		var v: Vector2i = board.plate_cols[id][0]
		var at := _camera.unproject_position(view.to_global(TSBoardView.cell_transform(v.x, v.y, float(board.depth_of(id))).origin))
		_fx.burst(at, [TSBoardView.VINE_LEAF, TSBoardView.VINE_GREEN], 8, 260.0, 0.7, 8.0, 200.0))


## Whether any of `cols` -- or a cell beside one -- is under fog (TSBoard.fog).
func _near_fog(cols: Array) -> bool:
	return board.near_fog(cols)


# -- the Shell Keeper (TSLevels.is_boss) ----------------------------------------

const BOSS_BAR := Vector2(380.0, 92.0)
const BOSS_SHELL := Color(0.93, 0.47, 0.4)
const BOSS_KO_SECONDS := 0.6    # knocked out, X eyes and a "!", before the jaws open and it poofs
const BOSS_JAWS_SECONDS := 0.4   # the beaten Keeper's jaws swinging open, under its poof


## Shows the Keeper's bar on a boss level, and says so once it turns angry.
func _refresh_boss() -> void:
	if _boss_bar == null:
		return
	_boss_bar.visible = board.boss_max > 0 and state == State.PLAYING
	_boss_bar.queue_redraw()
	if board.boss_max > 0 and board.boss_hp > 0:
		view.set_boss_angry(board.boss_raging())
	# Its power coming: the face on the egg acts out the drops left (set_boss_charge).
	view.set_boss_charge(board.boss_due() if board.boss_max > 0 and board.boss_hp > 0 and state == State.PLAYING else 0)


## A weak spot hit: the spot flashes and throws coral sparks and a ring, the
## Keeper's face on the egg winces, and an "Ow!" pops off its head.
var _ouch_at := 0
func _boss_hit(at: Vector3, outward: Vector3, seen: bool) -> void:
	view.spot_hit(at, outward)
	view.boss_hurt()
	if seen:
		var p := _camera.unproject_position(at)
		_fx.ring(p, TSBoardView.BOSS_SPOT, 16.0, 120.0, 0.3)
		_fx.burst(p, [TSBoardView.BOSS_SPOT, Color.WHITE, TSUI.BUTTER], 12, 420.0, 0.45, 9.0, 0.0, true)
	var now := Time.get_ticks_msec()
	if now - _ouch_at < 500 or board.boss_hp <= 0:
		return   # one "Ow!" for a burst of hits, none for the knockout blow
	_ouch_at = now
	var head := _camera.unproject_position(view.global_position + _camera.global_transform.basis.y * view.max_radius * 1.35)   # over its head
	var words := ["Ow!", "Ouch!", "Yowl!", "Grr!"]
	var ow := TSUI.label(words[randi() % words.size()], 46, TSBoardView.BOSS_SPOT, HORIZONTAL_ALIGNMENT_CENTER)
	ow.add_theme_color_override("font_outline_color", TSToon.INK)
	ow.add_theme_constant_override("outline_size", 12)
	ow.size = Vector2(220.0, 70.0)
	ow.pivot_offset = ow.size * 0.5
	var side := -1.0 if randf() < 0.5 else 1.0
	ow.position = head - ow.pivot_offset + Vector2(side * randf_range(130.0, 170.0), 30.0)
	ow.rotation = side * randf_range(0.1, 0.25)
	ow.scale = Vector2.ONE * 0.3
	ow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(ow)
	var tw := ow.create_tween()
	tw.tween_property(ow, "scale", Vector2.ONE * 1.15, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ow, "scale", Vector2.ONE, 0.08)
	tw.parallel().tween_property(ow, "position:y", ow.position.y - 50.0, 0.6)
	tw.tween_property(ow, "modulate:a", 0.0, 0.25)
	tw.tween_callback(ow.queue_free)


## The bar jolts: a weak spot was hit, or the Keeper acted.
func _boss_bump() -> void:
	if _boss_bar == null or not _boss_bar.visible:
		return
	_boss_bar.queue_redraw()
	var tw := _boss_bar.create_tween()
	tw.tween_property(_boss_bar, "scale", Vector2.ONE * 1.08, 0.06)
	tw.tween_property(_boss_bar, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The Keeper's turn (TSBoard.boss_turn), played a beat after the drop: a
## thud, a puff of grey where its rubble landed (or where a weak spot went),
## and a note of what it did.
func _boss_acted(act: Dictionary) -> void:
	# Its rubble stays out of sight till it lands (the drop's own redraw comes
	# after this).
	var rubble: Array = act.get("rubble", [])
	for r: Array in rubble:
		view.hidden_plates[int(r[1])] = true
	get_tree().create_timer(0.45).timeout.connect(func() -> void:
		if not is_inside_tree() or state != State.PLAYING:
			for r: Array in rubble:
				view.hidden_plates.erase(int(r[1]))
			if is_inside_tree():
				view.rebuild()
			return
		if not rubble.is_empty():
			_boss_rubble_attack(act, rubble)
			return
		TSSfx.play("knock" if act["act"] == "rubble" else "tink")
		TSHaptics.medium()
		for cell_v in act["cells"]:
			var cell: Vector2i = cell_v
			var top := float(maxi(board.height(cell.x, cell.y) - 1, 0))
			var at := _camera.unproject_position(view.to_global(TSBoardView.cell_transform(cell.x, cell.y, top).origin))
			_fx.burst(at, [TSBoardView.ARMOR_COLOR, TSBoardView.BOSS_SPOT], 10, 300.0, 0.6, 8.0, 300.0)
		if act.has("vine"):
			_vines_spread(int(act["vine"]))
		_boss_bump())


## The Keeper's rubble attack, played out: it rears up and roars ("RAAWR!"
## over its head, the screen rumbling), then its rocks rain down one after
## another, each landing on the shell with a thud, a puff of grit and a jolt.
const RUBBLE_GAP := 0.13   # between one rock and the next
func _boss_rubble_attack(act: Dictionary, rubble: Array) -> void:
	view.boss_roar()
	if _stage != null and _stage.allowed and not _stage.playing:
		_stage.start("panic")   # the roar sends critters running
	_boss_shout(["RAAWR!", "GRRAAH!", "ROAR!"][randi() % 3])
	TSSfx.play("clang")
	TSHaptics.heavy()
	_shake_screen(0.18)
	_boss_bump()
	var order := rubble.duplicate()
	order.shuffle()
	for k in order.size():
		var id := int(order[k][1])
		if not board.plate_kind.has(id):
			view.hidden_plates.erase(id)
			continue
		var cell: Vector2i = board.plate_cols[id][0]
		view.drop_rubble(id, cell, board.depth_of(id), TSBoardView.ROAR_SECONDS + RUBBLE_GAP * float(k), func(at: Vector3) -> void:
			if not is_inside_tree():
				return
			var p := _camera.unproject_position(at)
			TSSfx.play("knock")
			TSHaptics.medium()
			_shake_screen(0.12)
			_fx.burst(p, [TSBoardView.ARMOR_COLOR, Color(0.78, 0.74, 0.7), TSBoardView.BOSS_SPOT], 14, 360.0, 0.6, 9.0, 420.0)
			_fx.puff(p, Color(0.92, 0.9, 0.88, 0.9), 34.0, 0.5, Vector2(0.0, -30.0)))
	get_tree().create_timer(TSBoardView.ROAR_SECONDS).timeout.connect(func() -> void:
		if not is_inside_tree() or state != State.PLAYING:
			return
		if act.has("vine"):
			_vines_spread(int(act["vine"])))


## A shout popping up over the Keeper's head, as its "Ow!" does, bigger.
func _boss_shout(word: String) -> void:
	var head := _camera.unproject_position(view.global_position + _camera.global_transform.basis.y * view.max_radius * 1.35)
	var shout := TSUI.label(word, 64, TSBoardView.BOSS_SPOT, HORIZONTAL_ALIGNMENT_CENTER)
	shout.add_theme_color_override("font_outline_color", TSToon.INK)
	shout.add_theme_constant_override("outline_size", 14)
	shout.size = Vector2(360.0, 90.0)
	shout.pivot_offset = shout.size * 0.5
	shout.position = head - shout.pivot_offset + Vector2(0.0, 20.0)
	shout.scale = Vector2.ONE * 0.3
	shout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(shout)
	var tw := shout.create_tween()
	tw.tween_property(shout, "scale", Vector2.ONE * 1.2, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for k in 4:
		tw.tween_property(shout, "rotation", 0.08 if k % 2 == 0 else -0.08, 0.05)
	tw.tween_property(shout, "rotation", 0.0, 0.05)
	tw.parallel().tween_property(shout, "scale", Vector2.ONE, 0.1)
	tw.tween_property(shout, "position:y", shout.position.y - 40.0, 0.4)
	tw.parallel().tween_property(shout, "modulate:a", 0.0, 0.4)
	tw.tween_callback(shout.queue_free)


## The Keeper's bar: its face on the left (scowling once it's angry), its
## name over its health, and how many drops until its next turn.
func _draw_boss_bar() -> void:
	var c := _boss_bar
	var font := TSToon.hand_font()
	c.draw_style_box(TSUI.sb(TSUI.CARD, 20, 3, 2, 6), Rect2(Vector2.ZERO, BOSS_BAR))
	# The face: a wolf's grey head, pointed ears, yellow eyes (red when angry).
	_draw_keeper_face(c, Vector2(40.0, BOSS_BAR.y * 0.5 + 4.0), 1.0, "angry" if board.boss_raging() else "calm")
	# The name and its health bar; under it a weak spot pictured (a grey stone
	# block with the glowing red stud the egg shows) and how many hits on them
	# are left.
	var bar := Rect2(76.0, 34.0, BOSS_BAR.x - 96.0, 18.0)   # to the right edge: no turn counter (the face on the egg shows it coming)
	c.draw_string(font, Vector2(76.0, 26.0), TSLang.t("BIG BAD WOOF"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, TSUI.INK)
	var spot := Rect2(76.0, 59.0, 24.0, 24.0)
	c.draw_style_box(TSUI.sb(Color(0.72, 0.7, 0.78), 6, 2, 2, 0), spot)
	var stud := Rect2(spot.position + Vector2(6.0, 5.0), Vector2(12.0, 12.0))
	c.draw_rect(stud.grow(2.5), Color(TSBoardView.BOSS_SPOT, 0.35))   # its glow
	c.draw_rect(stud, TSBoardView.BOSS_SPOT)
	c.draw_rect(Rect2(stud.position + Vector2(2.0, 2.0), Vector2(5.0, 4.0)), Color(1, 1, 1, 0.85))   # a glint
	var hits := TSLang.t("%d weak spot hit%s left" % [board.boss_hp, "" if board.boss_hp == 1 else "s"])
	c.draw_string(font, Vector2(spot.end.x + 8.0, 77.0), hits, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, TSUI.INK)
	var hp_text := "%d/%d" % [board.boss_hp, board.boss_max]
	c.draw_string(font, Vector2(bar.end.x - font.get_string_size(hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x, 26.0), hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TSUI.MUTED)
	c.draw_style_box(TSUI.sb(Color(0.9, 0.87, 0.84), 9, 2, 0, 0), bar)
	var frac := float(board.boss_hp) / float(maxi(board.boss_max, 1))
	if frac > 0.0:
		c.draw_style_box(TSUI.sb(TSBoardView.BOSS_SPOT, 9, 2, 0, 0), Rect2(bar.position, Vector2(maxf(bar.size.x * frac, 18.0), bar.size.y)))
		# a shine along its top
		c.draw_line(bar.position + Vector2(8.0, 5.0), bar.position + Vector2(maxf(bar.size.x * frac, 18.0) - 8.0, 5.0), Color(1.0, 1.0, 1.0, 0.45), 3.0, true)
	# a notch for each point of health, so a hit reads as one step down
	for n in range(1, board.boss_max):
		var x := bar.position.x + bar.size.x * float(n) / float(board.boss_max)
		c.draw_line(Vector2(x, bar.position.y + 3.0), Vector2(x, bar.end.y - 3.0), Color(TSUI.INK, 0.28), 2.0, true)


## The beaten Keeper goes in a poof: its caps and face shrink away under a
## big white cloud, with a ring and a puff of sound.
func _boss_poof() -> void:
	view.poof_egg(0.18, BOSS_JAWS_SECONDS)   # once the jaws are open
	var at := _camera.unproject_position(view.global_position)
	_fx.burst(at, [Color.WHITE, TSBoardView.FOG_PUFF, Color(0.9, 0.9, 0.96)], 70, 900.0, 1.6, 60.0, 0.0)
	_fx.ring(at, Color.WHITE, 60.0, 620.0, 0.7)
	# A soft cloud that lingers over where it was, swelling as it fades.
	var rng := RandomNumberGenerator.new()
	for k in 14:
		var off := Vector2(rng.randf_range(-160.0, 160.0), rng.randf_range(-200.0, 200.0))
		_fx.puff(at + off, Color(1.0, 1.0, 1.0, 0.95), rng.randf_range(70.0, 120.0), rng.randf_range(1.4, 2.0), off * 0.25)
	TSSfx.play("puff")
	TSHaptics.medium()


## A big "!" popping up over the knocked-out wolf's head, gone with the poof.
func _boss_exclaim() -> void:
	var head := view.to_global(Vector3(0.0, view._cap_radius() * TSBoardView.EGG_TALL + 2.2, 0.0))
	var at := _camera.unproject_position(head)
	var mark := TSUI.label("!", 120, TSUI.CORAL, HORIZONTAL_ALIGNMENT_CENTER)
	mark.add_theme_color_override("font_outline_color", TSToon.INK)
	mark.add_theme_constant_override("outline_size", 18)
	mark.size = Vector2(120.0, 150.0)
	mark.position = at - Vector2(60.0, 140.0)
	mark.pivot_offset = Vector2(60.0, 140.0)
	mark.scale = Vector2.ONE * 0.1
	_hud.add_child(mark)
	TSSfx.play("clang")
	TSHaptics.medium()
	var tw := mark.create_tween()
	tw.tween_property(mark, "scale", Vector2.ONE * 1.25, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mark, "scale", Vector2.ONE, 0.1)
	tw.tween_property(mark, "rotation", 0.12, 0.08)
	tw.tween_property(mark, "rotation", -0.12, 0.08)
	tw.tween_property(mark, "rotation", 0.0, 0.08)
	tw.tween_interval(BOSS_KO_SECONDS - 0.4)
	tw.tween_property(mark, "modulate:a", 0.0, 0.25)
	tw.tween_callback(mark.queue_free)


# -- the catch escape --------------------------------------------------------------

## "Tap to skip" where the goal pill sat (it has slid off by then), as soon as a tap would skip: it
## fades in and breathes till the win card comes up (or the tap).
func _show_skip_hint() -> void:
	if not is_inside_tree() or state != State.WON or not _escaping or _escape_skipped or _skip_hint != null:
		return
	var hint := TSUI.label("Tap to skip", 34, TSUI.INK)
	hint.add_theme_color_override("font_outline_color", TSToon.PAPER)
	hint.add_theme_constant_override("outline_size", 10)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var area := _hud.size
	hint.size = Vector2(area.x, 52.0)
	var mid_y := area.y * 0.14
	if _goal_pill != null and _under_hearts != null:
		# the pill's own spot, undoing the slide up that took it off screen
		var shift := _under_hearts.position.y - (_hud_slid.get(_under_hearts, _under_hearts.position) as Vector2).y
		mid_y = _goal_pill.get_global_rect().get_center().y - shift
	hint.position = Vector2(0.0, mid_y - hint.size.y * 0.5)
	hint.modulate.a = 0.0
	_fx.add_sibling(hint)   # over the HUD, under the cards, as the catch is
	_skip_hint = hint
	var tw := hint.create_tween()
	tw.tween_property(hint, "modulate:a", 0.85, 0.2)
	tw.tween_callback(func() -> void:
		var breathe := hint.create_tween().set_loops()
		breathe.tween_property(hint, "modulate:a", 0.45, 0.8).set_trans(Tween.TRANS_SINE)
		breathe.tween_property(hint, "modulate:a", 0.85, 0.8).set_trans(Tween.TRANS_SINE))


func _clear_skip_hint() -> void:
	if _skip_hint != null and is_instance_valid(_skip_hint):
		_skip_hint.queue_free()
	_skip_hint = null


## A finger (or the mouse) coming down.
static func _is_tap_down(event: InputEvent) -> bool:
	return (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed) or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)


## Cuts the escape and the catch short: the egg gone at once, no gang, and
## the win card up now. The win was already paid (_pay_win), so nothing else
## changes. Each step of the escape checks _escape_skipped and stops.
func skip_escape() -> void:
	if state != State.WON or not _escaping or _escape_skipped:
		return
	_escape_skipped = true
	if _escape_tween != null:
		_escape_tween.kill()
	if _catch_tween != null:
		_catch_tween.kill()
	_clear_catch()
	_clear_skip_hint()
	if not _egg_gone:
		_egg_gone = true
		board.shatter()
		view.rebuild()
		view.poof_egg(0.05)
	_creature.visible = false
	_escaping = false
	_refresh_hud()
	_show_win_card()
	TSAnalytics.event("win_skip")

## How the catch goes, at random: "catch" (caught clean), "miss" (it
## bonks off them, lands in a heap, and they pick it up) or "bounce" (they
## bounce it up like a trampoline, then catch it). Set to force one.
var catch_variant := ""
const CATCH_VARIANTS := ["catch", "miss", "bounce"]


func _clear_catch() -> void:
	if _catch_root != null and is_instance_valid(_catch_root):
		_catch_root.queue_free()
	_catch_root = null


## Out of the hole: it flies to the middle of the screen (straight in front
## of the camera, nearer than the egg), and turns flat there.
func _catch_to_middle() -> void:
	if not is_inside_tree() or state != State.WON or _escape_skipped:
		return
	var depth := _camera.global_position.distance_to(view.global_position) * 0.55
	var mid := to_local(_camera.project_position(get_viewport().get_visible_rect().size * 0.5, depth))
	_escape_tween = _creature.create_tween()
	_escape_tween.tween_property(_creature, "position", mid, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_escape_tween.parallel().tween_property(_creature, "scale", Vector3.ONE * 0.3, 0.4)
	# Down there it crouches, springs up, and turns flat at the top of the jump.
	var view_size := get_viewport().get_visible_rect().size
	var top := to_local(_camera.project_position(view_size * 0.5 - Vector2(0.0, view_size.y * 0.16), depth))
	_escape_tween.tween_property(_creature, "scale", Vector3(0.36, 0.21, 0.36), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_escape_tween.tween_callback(func() -> void: TSSfx.play("whoosh"))
	_escape_tween.tween_property(_creature, "position", top, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_escape_tween.parallel().tween_property(_creature, "scale", Vector3(0.25, 0.37, 0.25), 0.12)
	_escape_tween.parallel().tween_property(_creature, "scale", Vector3.ONE * 0.3, 0.2).set_delay(0.14)
	_escape_tween.parallel().tween_property(_creature, "rotation:y", _creature.rotation.y + TAU, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_escape_tween.tween_callback(_catch_critter)


## The gang that catches it, all different: shown critters only, never a
## hidden one.
func _catch_picks() -> Array:
	var pool: Array = []
	for i in TSProfile.CRITTERS.size():
		if not TSProfile.CRITTERS[i].get("hidden", false):
			pool.append(i)
	pool.shuffle()
	return pool.slice(0, CATCH_CREW)


## Just out of the egg: the 3D critter squashes away as its flat self (the
## rescued critter on the win card) unfolds
## in its place, in a sparkle. The gang runs in from both sides along the
## bottom, it drops onto them, they squish, cheer, and run off with it held
## high -- then the win card.
func _catch_critter() -> void:
	if not is_inside_tree() or state != State.WON or _escape_skipped:
		return
	_clear_catch()
	var area := _hud.size
	var at := _camera.unproject_position(_creature.global_position)
	var edge := _camera.unproject_position(_creature.global_position + _camera.global_transform.basis.x * TSCreature.R * _creature.scale.x)
	var from_px := maxf(at.distance_to(edge) * 2.4, 30.0)
	var picks := _catch_picks()
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.add_sibling(root)   # over the HUD, under the cards
	_catch_root = root
	get_tree().create_timer(0.2).timeout.connect(_vanish_egg)   # out: the egg goes

	# Flat: 3D away, 2D unfolds.
	var squash := _creature.create_tween()
	squash.tween_property(_creature, "scale", Vector3(0.01, _creature.scale.y * 1.2, 0.01), 0.12)
	squash.tween_callback(func() -> void: _creature.visible = false)
	var hero := TSIcon.make("milky", CATCH_HERO_PX, _creature.kind + 1, "rescued")   # its flat self: the one the win card shows
	hero.size = Vector2.ONE * CATCH_HERO_PX
	hero.pivot_offset = hero.size * 0.5
	hero.position = at - hero.pivot_offset
	hero.scale = Vector2(0.0, from_px / CATCH_HERO_PX)
	root.add_child(hero)
	# A sunny glow of rays turning behind it, till it is caught.
	var glow := Control.new()
	glow.show_behind_parent = true
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.size = hero.size
	glow.pivot_offset = hero.pivot_offset
	glow.draw.connect(func() -> void: _draw_catch_glow(glow, CATCH_HERO_PX * 0.95))
	hero.add_child(glow)
	var turn := glow.create_tween().set_loops()
	turn.tween_property(glow, "rotation", TAU, 6.0).from(0.0)
	_fx.burst(at, [Color.WHITE, TSUI.BUTTER, TSUI.PINK], 26, 520.0, 0.6, 14.0, 0.0, true)
	_fx.ring(at, Color.WHITE, 20.0, 170.0, 0.35)
	TSSfx.play("magic")
	var unfold := hero.create_tween()
	unfold.tween_property(hero, "scale", Vector2.ONE * 1.15, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	unfold.tween_property(hero, "scale", Vector2.ONE, 0.12)

	# The gang runs in, hopping, huddled under where it will land.
	var feet := area.y - TSUI.safe_bottom() - 26.0
	var mid_x := area.x * 0.5   # caught in the middle
	var gap := CATCH_PX * 0.62
	var crew: Array = []
	for k in CATCH_CREW:
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.size = Vector2.ONE * CATCH_PX
		holder.pivot_offset = Vector2(CATCH_PX * 0.5, CATCH_PX)   # squish at the feet
		var x := mid_x + (float(k) - float(CATCH_CREW - 1) * 0.5) * gap - CATCH_PX * 0.5
		var from_left := k < CATCH_CREW / 2 or (k == CATCH_CREW / 2 and randf() < 0.5)
		holder.position = Vector2(-CATCH_PX - 60.0 * float(k) if from_left else area.x + 60.0 * float(CATCH_CREW - k), feet - CATCH_PX)
		root.add_child(holder)
		var shadow := Control.new()
		shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shadow.draw.connect(func() -> void:
			shadow.draw_set_transform(Vector2(CATCH_PX * 0.5, CATCH_PX - 4.0), 0.0, Vector2(1.0, 0.26))
			shadow.draw_circle(Vector2.ZERO, CATCH_PX * 0.4, Color(0.25, 0.15, 0.3, 0.2), true, -1.0, true))
		holder.add_child(shadow)
		var icon := TSIcon.make("critter", CATCH_PX, picks[k])
		icon.size = Vector2.ONE * CATCH_PX
		icon.pivot_offset = icon.size * 0.5
		icon.scale.x = 1.0 if from_left else -1.0   # facing the way it runs
		holder.add_child(icon)
		var hop := icon.create_tween().set_loops()
		hop.tween_property(icon, "position:y", -16.0, 0.14 + 0.01 * float(k)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		hop.tween_property(icon, "position:y", 0.0, 0.14 + 0.01 * float(k)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		var run := holder.create_tween()
		run.tween_property(holder, "position:x", x, 0.8 + 0.06 * float(k % 2)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		run.parallel().tween_method(func(_v: float) -> void: _catch_dust(holder), 0.0, 1.0, 0.7)
		# there: it turns to face the middle and looks up, arms out (a lean back)
		run.tween_callback(func() -> void: icon.scale.x = 1.0 if x + CATCH_PX * 0.5 < mid_x else -1.0)
		run.tween_property(icon, "rotation", (-0.18 if x + CATCH_PX * 0.5 < mid_x else 0.18), 0.15)
		crew.append(holder)

	# ...caught: everyone squishes, hearts fly.
	var squish := func(crew_too: bool) -> void:
		var hs := hero.create_tween()
		hs.tween_property(hero, "scale", Vector2(1.22, 0.8), 0.07)
		hs.tween_property(hero, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if crew_too:
			for h: Control in crew:
				(h.get_child(1) as Control).rotation = 0.0
				var cs := h.create_tween()
				cs.tween_property(h, "scale", Vector2(1.12, 0.8), 0.07)
				cs.tween_property(h, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var caught := func(at: Vector2) -> void:
		hero.rotation = 0.0
		var fade := glow.create_tween()
		fade.tween_property(glow, "modulate:a", 0.0, 0.3)
		_catch_cheer(at + Vector2(0.0, -CATCH_HERO_PX * 0.75))
		TSSfx.play("popper")
		TSHaptics.light()
		_fx.burst(at, [TSUI.PINK, TSUI.CORAL, TSUI.BUTTER], 18, 420.0, 0.7, 12.0, 600.0, true)
		squish.call(true)

	# It drops onto them, spinning...
	var land := Vector2(mid_x, feet - CATCH_PX * 0.8 - CATCH_HERO_PX * 0.35)
	var dir := 1.0 if randf() < 0.5 else -1.0
	var variant: String = catch_variant if catch_variant != "" else CATCH_VARIANTS[randi() % CATCH_VARIANTS.size()]
	var tw := root.create_tween()
	_catch_tween = tw
	tw.tween_interval(0.5)
	tw.tween_property(hero, "position", land - hero.pivot_offset, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(hero, "rotation", TAU, 0.6)
	tw.parallel().tween_method(func(_v: float) -> void:
		if randf() < 0.6:
			_fx.sparkle(hero.position + hero.pivot_offset + Vector2(randf_range(-40.0, 40.0), randf_range(-60.0, 0.0)), [TSUI.BUTTER, Color.WHITE, TSUI.PINK][randi() % 3], randf_range(10.0, 18.0), 0.5), 0.0, 1.0, 0.6)
	match variant:
		"bounce":
			# Boing! They squish and spring it high, flipping, then catch it.
			tw.tween_callback(func() -> void:
				hero.rotation = 0.0
				squish.call(true)
				TSSfx.play("snap")
				TSHaptics.light()
				_catch_cheer(land + Vector2(0.0, -CATCH_HERO_PX * 0.75), ["Wheee!", "Boing!"]))
			var high := land.y - hero.pivot_offset.y - area.y * 0.3
			tw.tween_property(hero, "position:y", high, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(hero, "rotation", -PI, 0.45)
			tw.tween_property(hero, "position:y", land.y - hero.pivot_offset.y, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(hero, "rotation", -TAU, 0.45)
		"miss":
			# Bonk! It bounces off their heads and lands in a heap beside them...
			var side := 1.0 if randf() < 0.5 else -1.0
			var ground := Vector2(mid_x + side * area.x * 0.3, feet - CATCH_HERO_PX * 0.42)
			var edge_room := float(CATCH_CREW - 1) * 0.5 * gap + CATCH_PX * 0.5 + 8.0
			var huddle := clampf(ground.x, edge_room, area.x - edge_room)   # where the gang gathers, all on screen
			tw.tween_callback(func() -> void:
				hero.rotation = 0.0
				squish.call(true)
				TSSfx.play("miss")
				_catch_cheer(land + Vector2(0.0, -CATCH_HERO_PX * 0.75), ["Oops!", "Whoops!", "Uh-oh!"]))
			tw.tween_method(func(u: float) -> void:
				hero.position = land.lerp(ground, u) + Vector2(0.0, -160.0 * 4.0 * u * (1.0 - u)) - hero.pivot_offset, 0.0, 1.0, 0.55)
			tw.parallel().tween_property(hero, "rotation", side * (TAU + 0.7), 0.55)
			tw.tween_callback(func() -> void:
				root.move_child(hero, -1)   # in front of the gang
				TSSfx.play("puff")
				TSHaptics.medium()
				squish.call(false)
				for k in 4:
					_fx.puff(ground + Vector2(randf_range(-50.0, 50.0), CATCH_HERO_PX * 0.4), Color(1.0, 0.98, 0.94, 0.9), randf_range(18.0, 30.0), 0.5, Vector2(randf_range(-60.0, 60.0), -30.0))
				for k in 3:   # seeing stars
					_fx.sparkle(ground + Vector2(randf_range(-40.0, 40.0), -CATCH_HERO_PX * 0.5 + randf_range(-10.0, 10.0)), TSUI.BUTTER, 16.0, 0.8)
				# ...the gang scrambles over to it, a little sheepish...
				for k in crew.size():
					var h: Control = crew[k]
					var icon := h.get_child(1) as Control
					icon.rotation = 0.0
					var to := huddle + (float(k) - float(CATCH_CREW - 1) * 0.5) * gap - CATCH_PX * 0.5
					icon.scale.x = signf(to - h.position.x) if absf(to - h.position.x) > 1.0 else icon.scale.x
					var go := h.create_tween()
					go.tween_property(h, "position:x", to, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
					go.parallel().tween_method(func(_v: float) -> void: _catch_dust(h), 0.0, 1.0, 0.45)
					go.tween_callback(func() -> void: icon.scale.x = 1.0 if to + CATCH_PX * 0.5 < huddle else -1.0))
			tw.tween_interval(0.75)
			# ...and they pick it up, high over their heads.
			land = Vector2(huddle, land.y)
			tw.tween_property(hero, "position", land - hero.pivot_offset, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(hero, "rotation", side * TAU, 0.3)
	tw.tween_callback(caught.bind(land))
	tw.tween_interval(0.4)
	# Off they run with it, held up and wiggling with joy.
	tw.tween_callback(func() -> void:
		var dx := dir * (area.x + CATCH_PX * 4.0)
		var wig := hero.create_tween().set_loops()
		wig.tween_property(hero, "rotation", 0.16, 0.14)
		wig.tween_property(hero, "rotation", -0.16, 0.14)
		var off := root.create_tween().set_parallel()
		off.tween_property(hero, "position:x", hero.position.x + dx, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		for h: Control in crew:
			(h.get_child(1) as Control).scale.x = dir
			off.tween_property(h, "position:x", h.position.x + dx, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			off.tween_method(func(_v: float) -> void: _catch_dust(h), 0.0, 1.0, 0.8))
	tw.tween_interval(0.8)   # the card comes up as the last of them leave
	tw.tween_callback(func() -> void:
		_escaping = false
		_clear_skip_hint()
		_refresh_hud()
		_show_win_card())
	tw.tween_interval(0.5)
	tw.tween_callback(_clear_catch)


# -- critters behind the egg ---------------------------------------------------------

## The background's goings-on (TSCritterStage), drawn into a strip texture
## worn by a quad that rides with the camera behind the egg, as the sleigh is.
func _make_stage() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(TSCritterStage.SIZE)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	_stage = TSCritterStage.new()
	vp.add_child(_stage)
	_stage_quad = MeshInstance3D.new()
	_stage_quad.mesh = QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA   # as a viewport on clear holds it: glows and fades keep their colour
	mat.albedo_texture = vp.get_texture()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_stage_quad.material_override = mat
	_stage_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage_quad.visible = false
	_camera.add_child(_stage_quad)


## Lets the critters out only while the egg is in play (not under a card or
## a lesson), and spans the strip across the screen, its ground at STAGE_FEET.
## The texture is redrawn only while something is on.
func _place_stage() -> void:
	if _stage == null:
		return
	_stage.allowed = state == State.PLAYING and not _escaping and not _any_card_open() and not _tutorial.visible
	_stage.boss = board.boss_max > 0   # a boss egg: only scared critters
	var vp := _stage.get_parent() as SubViewport
	_stage_quad.visible = _stage.playing
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _stage.playing else SubViewport.UPDATE_DISABLED
	if not _stage.playing:
		return
	var view := get_viewport().get_visible_rect().size
	var half := _view_half(STAGE_DEPTH)
	var half_h := half.y
	var w := minf(half.x, half_h * WIDE_ASPECT) * 2.0
	var h := w * TSCritterStage.SIZE.y / TSCritterStage.SIZE.x
	var feet_at := minf(STAGE_FEET, (_btn_bomb.get_global_rect().position.y + 4.0) / view.y) if _btn_bomb != null else STAGE_FEET
	var feet := half_h - 2.0 * half_h * feet_at
	_stage_quad.position = Vector3(0.0, feet - h * (0.5 - TSCritterStage.FEET / TSCritterStage.SIZE.y), -STAGE_DEPTH)
	_stage_quad.scale = Vector3(w, h, 1.0)


## The critter out, the whole egg bursts: every block on it flies apart, the
## shell's top and bottom go in a poof, and a cloud swells where it was.
func _vanish_egg() -> void:
	if not is_inside_tree() or state != State.WON or _escape_skipped or _egg_gone:
		return
	_egg_gone = true
	var at := _camera.unproject_position(view.global_position)
	var fx := board.shatter()
	view.rebuild()
	view.spawn_clear_fx(fx)
	view.poof_egg(0.22)
	_fx.burst(at, [Color.WHITE, TSBoardView.FOG_PUFF, Color(0.9, 0.9, 0.96)], 50, 800.0, 1.2, 50.0, 0.0)
	_fx.ring(at, Color.WHITE, 60.0, 560.0, 0.5)
	var rng := RandomNumberGenerator.new()
	for k in 10:
		var off := Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-220.0, 220.0))
		_fx.puff(at + off, Color(1.0, 1.0, 1.0, 0.95), rng.randf_range(60.0, 110.0), rng.randf_range(1.0, 1.5), off * 0.25)
	_fx.burst(at, TSBoardView.TYPE_COLORS.slice(0, 5), 34, 950.0, 1.1, 16.0, 900.0, true)
	TSSfx.play("shatter")
	TSHaptics.medium()


## The catch's sunny rays, round the middle of `ci`.
func _draw_catch_glow(ci: Control, r: float) -> void:
	var c := ci.size * 0.5
	ci.draw_circle(c, r * 0.55, Color(1.0, 0.95, 0.7, 0.45), true, -1.0, true)
	for k in 12:
		var a := float(k) * TAU / 12.0
		var w := 0.11
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(cos(a - w), sin(a - w)) * r * 0.3, c + Vector2(cos(a), sin(a)) * r * (0.95 if k % 2 == 0 else 0.75), c + Vector2(cos(a + w), sin(a + w)) * r * 0.3]),
			Color(1.0, 0.9, 0.5, 0.55))


## Now and then a puff of dust at a running catcher's feet.
func _catch_dust(holder: Control) -> void:
	if randf() < 0.3:
		var at := holder.position + Vector2(CATCH_PX * 0.5 + randf_range(-20.0, 20.0), CATCH_PX - 6.0)
		_fx.puff(at, Color(1.0, 0.98, 0.94, 0.85), randf_range(14.0, 24.0), 0.45, Vector2(randf_range(-30.0, 30.0), -30.0))


## A cheer (by default the rescued critter's "Yay!", "I'm free!" or "Thanks!") popping up over the catch, wobbling, floating off.
func _catch_cheer(at: Vector2, words: Array = ["Yay!", "I'm free!", "Thanks!"]) -> void:
	if _catch_root == null:
		return
	var cheer := TSUI.label(words[randi() % words.size()], 54, TSUI.PINK, HORIZONTAL_ALIGNMENT_CENTER)
	cheer.add_theme_color_override("font_outline_color", TSToon.INK)
	cheer.add_theme_constant_override("outline_size", 14)
	cheer.size = Vector2(320.0, 80.0)
	cheer.position = at - Vector2(160.0, 40.0)
	cheer.pivot_offset = Vector2(160.0, 40.0)
	cheer.scale = Vector2.ONE * 0.2
	_catch_root.add_child(cheer)
	var tw := cheer.create_tween()
	tw.tween_property(cheer, "scale", Vector2.ONE * 1.15, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(cheer, "scale", Vector2.ONE, 0.08)
	tw.tween_property(cheer, "rotation", 0.08, 0.1)
	tw.tween_property(cheer, "rotation", -0.08, 0.1)
	tw.tween_property(cheer, "rotation", 0.0, 0.1)
	tw.parallel().tween_property(cheer, "position:y", cheer.position.y - 40.0, 0.7)
	tw.tween_property(cheer, "modulate:a", 0.0, 0.3)


func _ace_corner_badge(stage: Control, center: Vector2) -> void:
	var stamp := PanelContainer.new()
	var face := StyleBoxFlat.new()
	face.bg_color = Color(1.0, 0.98, 0.96, 0.92)
	face.border_color = TSUI.CORAL.darkened(0.15)
	face.set_border_width_all(3)
	face.set_corner_radius_all(12)
	face.content_margin_left = 10.0
	face.content_margin_right = 10.0
	face.content_margin_top = 2.0
	face.content_margin_bottom = 2.0
	stamp.add_theme_stylebox_override("panel", face)
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.add_child(TSUI.label("Ace!", 24, TSUI.CORAL.darkened(0.15), HORIZONTAL_ALIGNMENT_CENTER))
	stage.add_child(stamp)
	await get_tree().process_frame
	if not is_instance_valid(stamp) or not stamp.is_inside_tree():
		return
	stamp.size = stamp.get_combined_minimum_size()
	stamp.position = center - stamp.size * 0.5
	stamp.pivot_offset = stamp.size * 0.5
	stamp.rotation = -0.18


func _early_progress_strip(lv: int) -> Control:
	var strip := TSUI.card(Color(1.0, 0.97, 0.88), 18, 10, 0)
	var row := TSUI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_child(row)
	var icon_kind := "bomb" if lv <= 2 else "home"
	var text := ""
	var frac := 0.5
	match lv:
		1:
			text = "Next unlock: Bombs at Level 3"
			frac = 0.5
		2:
			text = "Next up: Bombs on Level 3!"
			frac = 1.0
		3:
			text = "Next up: Your Camp at Level 4!"
			frac = 0.75
		4:
			text = "Your Camp is ready! Meet a friend inside"
			frac = 1.0
	var ic := TSIcon.make(icon_kind, 34)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var col := TSUI.vbox(4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_child(TSUI.label(text, 20, TSUI.INK))
	if lv <= 3:
		var track := Panel.new()
		track.custom_minimum_size = Vector2(0, 12)
		track.add_theme_stylebox_override("panel", TSUI.sb(Color(0.92, 0.86, 0.76), 6, 2, 0, 0))
		var fill := Panel.new()
		fill.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		fill.anchor_right = frac
		fill.add_theme_stylebox_override("panel", TSUI.sb(TSUI.GREEN if frac >= 1.0 else TSUI.GOLD, 6, 2, 0, 0))
		track.add_child(fill)
		col.add_child(track)
	row.add_child(col)
	return strip


## Levels 1-3: a Milky peeking from a cracked window on one shell cell, so the
## rescue is visible while the egg turns. Hidden once that cell is dug through
## or faces away from the camera.
func _place_peeking_milky() -> void:
	var show := current_level >= 1 and current_level <= 3 and not is_daily and not is_challenge \
		and state == State.PLAYING and not _any_card_open() and not _tutorial.visible
	if not show:
		if _peek != null:
			_peek.visible = false
		return
	if _hud == null:
		return
	if _peek == null:
		_peek = Control.new()
		_peek.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_peek.size = Vector2(168, 124)
		_peek.draw.connect(_draw_peeking_milky)
		_hud.add_child(_peek)
		_hud.move_child(_peek, 0)
	if _peek_cell.x < 0:
		_peek_cell = _front_peek_cell()
	if board.height(_peek_cell.x, _peek_cell.y) <= 0:
		_peek.visible = false
		return
	var local := TSBoardView.cell_transform(_peek_cell.x, _peek_cell.y, float(board.height(_peek_cell.x, _peek_cell.y))).origin
	var world: Vector3 = view.to_global(local)
	var facing := world.normalized().dot(_camera.position.normalized())
	if facing < 0.18 or _camera.is_position_behind(world):
		_peek.visible = false
		return
	var at := _camera.unproject_position(world)
	var scale := clampf(facing, 0.45, 1.0)
	_peek.visible = true
	_peek.modulate.a = clampf((facing - 0.18) / 0.35, 0.0, 1.0)
	_peek.scale = Vector2.ONE * scale
	_peek.pivot_offset = _peek.size * 0.5
	_peek.position = at - _peek.size * 0.5
	_peek.queue_redraw()


func _front_peek_cell() -> Vector2i:
	var cam := _camera.position.normalized()
	var best := Vector2i(0, TSBoard.ROWS / 2)
	var best_dot := -2.0
	for c in TSBoard.COLS:
		for r in range(2, 6):
			var local := TSBoardView.cell_transform(c, r, float(board.height(c, r))).origin
			var d := view.to_global(local).normalized().dot(cam)
			if d > best_dot:
				best_dot = d
				best = Vector2i(c, r)
	return best


func _draw_peeking_milky() -> void:
	var c := _peek.size * 0.5
	var ink := TSToon.INK
	var k := 1.32
	var crack := PackedVector2Array([
		c + Vector2(-46, -10) * k,
		c + Vector2(-30, -28) * k,
		c + Vector2(-8, -22) * k,
		c + Vector2(12, -32) * k,
		c + Vector2(36, -20) * k,
		c + Vector2(46, 2) * k,
		c + Vector2(32, 22) * k,
		c + Vector2(4, 28) * k,
		c + Vector2(-28, 22) * k,
		c + Vector2(-42, 8) * k,
	])
	_peek.draw_colored_polygon(crack, Color(0.24, 0.16, 0.22, 0.94))
	var mc := c + Vector2(0, 6) * k
	var mpts := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0
		mpts.append(mc + Vector2(cos(a) * 30.0, sin(a) * 24.0) * k)
	_peek.draw_colored_polygon(mpts, Color(1.0, 0.87, 0.34))
	var mout := mpts.duplicate()
	mout.append(mpts[0])
	_peek.draw_polyline(mout, ink, 3.2, true)
	for side in [-1.0, 1.0]:
		var leaf := PackedVector2Array([
			mc + Vector2(0, -23) * k,
			mc + Vector2(side * 12, -33) * k,
			mc + Vector2(side * 16, -26) * k,
			mc + Vector2(side * 5, -21) * k,
		])
		_peek.draw_colored_polygon(leaf, Color(0.42, 0.82, 0.42))
		var lo := leaf.duplicate()
		lo.append(leaf[0])
		_peek.draw_polyline(lo, ink, 2.4, true)
	for side in [-1.0, 1.0]:
		var eye := mc + Vector2(side * 10.5, -2.0) * k
		_peek.draw_circle(eye, 5.2 * k, ink, true, -1.0, true)
		_peek.draw_circle(eye + Vector2(-1.6, -1.8) * k, 2.0 * k, Color.WHITE, true, -1.0, true)
		_peek.draw_circle(mc + Vector2(side * 18.0, 4.5) * k, 4.0 * k, Color(1.0, 0.56, 0.64, 0.8), true, -1.0, true)
	_peek.draw_arc(mc + Vector2(0, 2.5) * k, 4.2 * k, 0.15, PI - 0.15, 8, ink, 2.6, true)
	var cout := crack.duplicate()
	cout.append(crack[0])
	_peek.draw_polyline(cout, ink, 4.0, true)
	_peek.draw_line(crack[1], crack[1] + Vector2(-12, -10) * k, ink, 2.6, true)
	_peek.draw_line(crack[4], crack[4] + Vector2(14, -8) * k, ink, 2.6, true)
	_peek.draw_line(crack[7], crack[7] + Vector2(6, 12) * k, ink, 2.6, true)
