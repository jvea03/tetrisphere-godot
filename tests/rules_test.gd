# Hand-built positions that pin down the rules the sim bots never exercise
# directly: sliding, matches spreading through connected pieces, gravity, and
# chain reactions. A scene (not a --script SceneTree) so the autoloads, Online
# among them, are loaded. Run with:
#   Godot.exe --headless --path . res://tests/rules_test.tscn
extends Node

const FLAT := TSBoard.I_FLAT
const UP := TSBoard.I_UPRIGHT

var _failures := 0


func _ready() -> void:
	_test_slide()
	_test_slide_match_and_gravity()
	_test_slide_from_surface()
	_test_match()
	_test_no_match()
	_test_match_spreads()
	_test_gravity_and_chain()
	_test_pattern_generator()
	_test_square_and_plus()
	_test_search_generator()
	_test_escape()
	_test_deal()
	_test_bomb()
	_test_swap_and_rocks()
	_test_armor()
	_test_ties()
	_test_geodes()
	_test_vines()
	_test_bugs()
	_test_twins()
	_test_pig()
	_test_locks()
	_test_prisms()
	_test_fog()
	_test_covered()
	_test_blast()
	_test_boss()
	_test_pieces_stay_whole()
	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _empty_board() -> TSBoard:
	var b := TSBoard.new()
	for c in TSBoard.COLS:
		var column: Array = []
		for r in TSBoard.ROWS:
			column.append([])
		b.cells.append(column)
	return b


func _flat(b: TSBoard, x: int, row: int, depth := 0) -> int:
	return b._add_plate(FLAT, [Vector2i(x, row), Vector2i(x + 1, row), Vector2i(x + 2, row), Vector2i(x + 3, row)], depth)


func _upright(b: TSBoard, col: int, row: int, depth := 0) -> int:
	return b._add_plate(UP, [Vector2i(col, row), Vector2i(col, row + 1), Vector2i(col, row + 2), Vector2i(col, row + 3)], depth)


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


# Sliding moves a piece already on the ball: blockers in its way are smashed,
# another Tetris piece stops it, and blockers themselves cannot be slid.
func _test_slide() -> void:
	var b := _empty_board()
	var mover := _flat(b, 0, 2)
	var blocker := b._add_plate(TSBoard.BLOCKER, [Vector2i(4, 2)])
	var wall := _flat(b, 6, 2)
	var far := b._add_plate(TSBoard.BLOCKER, [Vector2i(15, 6)])

	_check("slide preview: pushing into the blocker smashes 1", b.slide_preview(mover, Vector2i(1, 0)) == 1)
	var res := b.slide(mover, Vector2i(1, 0))
	_check("the piece on the ball moves one cell", bool(res["moved"]) and b.plate_cols[mover][0] == Vector2i(1, 2))
	_check("the blocker in its way is smashed", int(res["smashed"]) == 1 and not b.plate_kind.has(blocker))

	res = b.slide(mover, Vector2i(1, 0))
	_check("sliding into open space moves without smashing", bool(res["moved"]) and int(res["smashed"]) == 0)

	var before := b.count_blocks()
	res = b.slide(mover, Vector2i(1, 0))
	_check("sliding into another Tetris piece is blocked", not bool(res["moved"]))
	_check("a blocked slide changes nothing",
		b.plate_kind.has(wall) and b.count_blocks() == before and b.plate_cols[mover][0] == Vector2i(2, 2))
	_check("blockers themselves cannot be slid", not bool(b.slide(far, Vector2i(1, 0))["moved"]))


# A slide only moves pieces: bringing three same-type pieces together does not
# destroy them -- a drop does. And only pieces of the type you hold can slide.
func _test_slide_match_and_gravity() -> void:
	var b := _empty_board()
	var a := _flat(b, 0, 5)
	var c := _flat(b, 4, 5)        # A and C: a flat pair, end to end
	var mover := _flat(b, 0, 3)    # two rows below A
	var up := _upright(b, 12, 0)
	_check("holding a flat line, a flat line on the ball can slide", b.can_slide(mover, FLAT))
	_check("holding a flat line, an upright on the ball cannot", not b.can_slide(up, FLAT))
	_check("holding an upright, a flat line on the ball cannot", not b.can_slide(mover, UP))

	var res := b.slide(mover, Vector2i(0, 1))
	_check("sliding a line up against a flat pair moves it", bool(res["moved"]) and b.plate_cols[mover][0] == Vector2i(0, 4))
	_check("...but never triggers a match: all three are still there",
		b.plate_kind.has(a) and b.plate_kind.has(c) and b.plate_kind.has(mover) and not res.has("pieces"))

	# The drop is what matches: a flat line dropped onto the slid one joins the
	# group of three it now touches.
	var drop := b.place_and_resolve(TSBoard.SHAPES[FLAT]["offsets"], Vector2i(0, 4), FLAT)
	_check("a drop onto the slid group destroys it", int(drop["pieces"]) == 4 and not b.plate_kind.has(mover))

	var g := _empty_board()
	_flat(g, 0, 2)                   # a floor under columns 0-3
	var rider := _upright(g, 0, 0, 1)  # upright on the floor's left end, one layer up
	g.slide(rider, Vector2i(-1, 0))  # off the floor's edge, over nothing
	_check("a piece slid out over a hole falls to the layer below", g.depth_of(rider) == 0)


# On real Level 1 balls: holding a flat line, some flat line on the surface can
# always be slid into the grey row beside it, smashing the grey.
func _test_slide_from_surface() -> void:
	var always := true
	for seed_value in 20:
		var ball := TSBoard.new()
		ball.generate(seed_value, TSLevels.LEVELS[0])
		var found := false
		for c in TSBoard.COLS:
			for r in TSBoard.ROWS:
				var id := ball.top_piece(c, r)
				if found or not ball.can_slide(id, FLAT):
					continue
				for dir in TSBoard.DIRS:
					if ball.slide_preview(id, dir) > 0:
						found = true
		if not found:
			always = false
	_check("20 Level 1 balls: a flat line on the surface can always slide through grey", always)


func _test_match() -> void:
	var b := _empty_board()
	var a := _flat(b, 0, 5)
	var c := _flat(b, 4, 5)
	var touching_blocker := b._add_plate(TSBoard.BLOCKER, [Vector2i(8, 5)])
	var far_blocker := b._add_plate(TSBoard.BLOCKER, [Vector2i(15, 5)])
	var shape: Array = TSBoard.SHAPES[FLAT]["offsets"]
	var at := Vector2i(2, 5)

	var preview := b.combo_preview(shape, at, FLAT, b.landing_depth(shape, at))
	var res := b.place_and_resolve(shape, at, FLAT)
	_check("drop onto two touching flat lines destroys all three", int(res["pieces"]) == 3)
	_check("aim preview agrees with the drop", preview == int(res["pieces"]))
	_check("both lines are gone", not b.plate_kind.has(a) and not b.plate_kind.has(c))
	_check("a blocker touching a destroyed piece shatters", not b.plate_kind.has(touching_blocker))
	_check("a blocker not touching anything destroyed stays", b.plate_kind.has(far_blocker))


func _test_no_match() -> void:
	var b := _empty_board()
	var a := _flat(b, 0, 5)
	var shape: Array = TSBoard.SHAPES[FLAT]["offsets"]
	var at := Vector2i(0, 5)

	var preview := b.combo_preview(shape, at, FLAT, b.landing_depth(shape, at))
	var res := b.place_and_resolve(shape, at, FLAT)
	_check("drop onto a single line is no match", int(res["chain"]) == 0)
	_check("aim preview warns of the miss", preview == 0)
	_check("the missed piece stays on the ball", b.plate_kind.has(a) and b.count_blocks() == 8)


# The drop touches only A, but A is connected to B, and B to C: the whole
# connected group goes, including C, which the dropped piece never touched.
func _test_match_spreads() -> void:
	var b := _empty_board()
	var a := _flat(b, 0, 2)
	var bb := _flat(b, 0, 3)
	var c := _flat(b, 4, 3)
	var shape: Array = TSBoard.SHAPES[FLAT]["offsets"]
	var at := Vector2i(0, 2)   # lands on A only

	var preview := b.combo_preview(shape, at, FLAT, b.landing_depth(shape, at))
	var res := b.place_and_resolve(shape, at, FLAT)
	_check("the whole connected group is destroyed (4 pieces)", int(res["pieces"]) == 4)
	_check("a piece the drop never touched goes with its group", not b.plate_kind.has(c))
	_check("aim preview counts the whole group", preview == 4)
	_check("group pieces A and B are gone", not b.plate_kind.has(a) and not b.plate_kind.has(bb))


# F1 and F2 are a flat pair holding up U. Dropping a third flat destroys the
# pair; U loses its support, falls a layer, lands beside the upright pair V1
# and V2 -- three connected uprights -- and those explode too.
func _test_gravity_and_chain() -> void:
	var b := _empty_board()
	_flat(b, 3, 2)                 # F1, depth 0
	_flat(b, 7, 2)                 # F2, touches F1 end to end
	var u := _upright(b, 3, 0, 1)  # U, depth 1, held up only by F1 at (3, 2)
	var v1 := _upright(b, 2, 0)    # V1 and V2: an upright pair, depth 0
	var v2 := _upright(b, 1, 0)
	var keep := b._add_plate(TSBoard.BLOCKER, [Vector2i(15, 6)])
	_check("setup: U starts in layer 1", b.depth_of(u) == 1)

	var shape: Array = TSBoard.SHAPES[FLAT]["offsets"]
	var res := b.place_and_resolve(shape, Vector2i(4, 2), FLAT)
	_check("the drop sets off a chain of 2", int(res["chain"]) == 2)
	_check("the chain destroys 6 pieces (3 flats, then 3 uprights)", int(res["pieces"]) == 6)
	_check("the falling piece and the pair it landed by are gone",
		not b.plate_kind.has(u) and not b.plate_kind.has(v1) and not b.plate_kind.has(v2))
	_check("pieces away from the chain are untouched", b.plate_kind.has(keep))

	# Gravity on its own: a piece that loses its only support drops a layer.
	_gravity_only()


# Level 1's generator, over many seeds: never a ready-made match, a surface at
# most 27.5% grey (two or three varied units a layer), and a whole, gap-free ball
# every time.
func _test_pattern_generator() -> void:
	var level: Dictionary = TSLevels.LEVELS[0]
	var worst_group := 0
	var worst_surface := 0.0
	var least_surface := 1.0
	var all_full := true
	for seed_value in 50:
		var b := TSBoard.new()
		b.generate(seed_value, level)
		worst_group = maxi(worst_group, b.largest_group())
		worst_surface = maxf(worst_surface, b.grey_share(true))
		least_surface = minf(least_surface, b.grey_share(true))
		for c in TSBoard.COLS:
			for r in TSBoard.ROWS:
				var stack: Array = b.cells[c][r]
				if stack.size() != TSBoard.SHELL_DEPTH or stack.has(TSBoard.HOLE):
					all_full = false
	_check("50 balls: no same-type group bigger than a pair (worst %d)" % worst_group, worst_group <= 2)
	_check("50 balls: surface at most 27.5%% grey (worst %.1f%%)" % (worst_surface * 100.0), worst_surface <= 0.2751)
	_check("50 balls: every cell filled to full depth, no gaps", all_full)
	_check("50 balls: every surface is varied, none all plain units (least %.1f%% grey)" % (least_surface * 100.0), least_surface >= 0.2499)

	# Both lines must have somewhere to match on a fresh ball, or the fair deal
	# only ever hands out one of them.
	var both := true
	for seed_value in 20:
		var b := TSBoard.new()
		b.generate(seed_value, level)
		if not (b.has_combo_spot(FLAT) and b.has_combo_spot(UP)):
			both = false
	_check("20 balls: flat and upright lines both have a match spot at the start", both)


# The win: a hole 3 cells square, dug right down to the core.
func _test_escape() -> void:
	var b := _empty_board()
	var at := {}
	for c in TSBoard.COLS:
		for r in TSBoard.ROWS:
			at[Vector2i(c, r)] = b._add_plate(TSBoard.BLOCKER, [Vector2i(c, r)])

	# A trench 3 wide but only 2 deep: not wide enough, however open it is.
	for c in [5, 6, 7]:
		for r in [2, 3]:
			b._remove_plate(at[Vector2i(c, r)])
	_check("a 3x2 opening is not an escape", not b.has_escape(3))
	_check("...and the best 3x3 patch counts its 6 open cells", int(b.best_escape_patch(3)["open"]) == 6)

	for c in [5, 6, 7]:
		b._remove_plate(at[Vector2i(c, 4)])
	_check("a 3x3 hole to the core lets the creature escape", b.has_escape(3))

	# A piece lying across the top of the pit still blocks the way out.
	var lid := b._add_plate(FLAT, [Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3), Vector2i(8, 3)], 1)
	_check("a piece bridging over the hole blocks the escape", not b.has_escape(3))
	b._remove_plate(lid)

	# The ball wraps: a hole straddling the seam between column 19 and 0 counts.
	var w := _empty_board()
	var cells := {}
	for c in TSBoard.COLS:
		for r in TSBoard.ROWS:
			cells[Vector2i(c, r)] = w._add_plate(TSBoard.BLOCKER, [Vector2i(c, r)])
	for c in [19, 0, 1]:
		for r in [5, 6, 7]:
			w._remove_plate(cells[Vector2i(c, r)])
	_check("a hole across the ball's seam counts", w.has_escape(3))


func _gravity_only() -> void:
	var g := _empty_board()
	var floor_piece := _flat(g, 0, 4)
	var rider := _upright(g, 0, 1, 1)
	g._remove_plate(floor_piece)
	var moved := g._settle()
	_check("an unsupported piece falls to the next layer", moved.has(rider) and g.depth_of(rider) == 0)


# The dealer favours the piece most common on the board by `common_bias`,
# counting every piece, buried or showing.
func _test_deal() -> void:
	var b := _empty_board()
	_flat(b, 0, 0)
	_flat(b, 4, 0)
	_flat(b, 8, 0)
	_upright(b, 0, 4)
	_upright(b, 1, 4)
	# Two more uprights, buried under grey all along. Only three flats show
	# against two uprights, but the buried pair count too.
	_upright(b, 12, 1)
	_upright(b, 16, 1)
	for col in [12, 16]:
		for r in range(1, 5):
			b._add_plate(TSBoard.BLOCKER, [Vector2i(col, r)], 1)
	var counts := b.piece_counts([FLAT, UP])
	_check("counts every piece, buried ones too (3 flat, 4 upright): %s" % counts,
		counts[FLAT] == 3 and counts[UP] == 4)
	_check("most common on the board is the upright, though fewer show", b.most_common([FLAT, UP]) == UP)

	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for bias in [0.8, 0.5, 0.2, 0.0, 1.0]:
		var common := 0
		for _i in 2000:
			if b.deal_piece([FLAT, UP], bias, rng) == UP:
				common += 1
		var share := float(common) / 2000.0
		_check("bias %.1f deals the common piece %.1f%% of the time" % [bias, share * 100.0], absf(share - bias) < 0.04)

	var tie := _empty_board()
	_flat(tie, 0, 0)
	_upright(tie, 0, 2)
	_check("a tie has no most common piece", tie.most_common([FLAT, UP]) == TSBoard.HOLE)
	var flats := 0
	for _i in 2000:
		if tie.deal_piece([FLAT, UP], 0.9, rng) == FLAT:
			flats += 1
	_check("a tie deals evenly whatever the bias (%.1f%% flat)" % (flats / 20.0), absf(flats / 2000.0 - 0.5) < 0.04)

	# Never one piece more than MAX_DEAL_RUN times running, even at bias 1.0.
	_check("no run yet, nothing avoided", TSBoard.deal_avoid([UP, UP]) == TSBoard.HOLE)
	_check("a mixed run avoids nothing", TSBoard.deal_avoid([UP, FLAT, UP]) == TSBoard.HOLE)
	_check("a full run avoids that piece", TSBoard.deal_avoid([UP, UP, UP]) == UP)
	_check("an avoided piece is never dealt", b.deal_piece([FLAT, UP], 1.0, rng, UP) == FLAT)
	_check("a lone kind is dealt even if avoided", b.deal_piece([UP], 1.0, rng, UP) == UP)
	var dealt: Array = []
	var longest := 0
	var run := 0
	for _i in 500:
		var kind := b.deal_piece([FLAT, UP], 1.0, rng, TSBoard.deal_avoid(dealt))
		run = run + 1 if not dealt.is_empty() and int(dealt[dealt.size() - 1]) == kind else 1
		longest = maxi(longest, run)
		dealt.append(kind)
	_check("at bias 1.0 the longest run is %d (max %d)" % [longest, TSBoard.MAX_DEAL_RUN], longest == TSBoard.MAX_DEAL_RUN)


# A bomb destroys whole pieces: any piece showing in the blast goes entirely,
# even the blocks outside the circle, and grey touching them shatters.
func _test_bomb() -> void:
	var b := _empty_board()
	var hit := _flat(b, 0, 3)          # cols 0-3; the blast at (0, 3) reaches cols 18-2
	var grey := b._add_plate(TSBoard.BLOCKER, [Vector2i(4, 3)])   # touches `hit`, outside the blast
	var far := _flat(b, 10, 3)
	var res := b.detonate(Vector2i(0, 3), 2)
	_check("bomb destroys a piece whole, blocks outside the blast too", not b.plate_kind.has(hit))
	_check("bomb shatters grey touching a destroyed piece", not b.plate_kind.has(grey))
	_check("bomb leaves pieces outside the blast alone", b.plate_kind.has(far))
	_check("bomb counts the pieces it destroys (%d)" % int(res["pieces"]), int(res["pieces"]) >= 1)
	_check("no stubs left after a bomb", _all_whole(b))


# Every piece on the board is always whole: the right number of blocks, all in
# one layer. Plays random drops, slides and bombs over many balls.
# Intermediate's O square and Expert's plus match like the lines do: a drop
# onto a touching pair of its own kind destroys all three.
func _test_square_and_plus() -> void:
	var b := _empty_board()
	var o_shape: Array = TSBoard.SHAPES[TSBoard.O]["offsets"]
	var o1 := b._add_plate(TSBoard.O, [Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 3), Vector2i(1, 3)])
	var o2 := b._add_plate(TSBoard.O, [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 3)])
	var res := b.place_and_resolve(o_shape, Vector2i(1, 2), TSBoard.O)
	_check("an O dropped across two touching O's destroys all three", int(res["pieces"]) == 3 and not b.plate_kind.has(o1) and not b.plate_kind.has(o2))

	var p := _empty_board()
	var plus_shape: Array = TSBoard.SHAPES[TSBoard.PLUS]["offsets"]
	var a := p._add_plate(TSBoard.PLUS, [Vector2i(1, 2), Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(1, 4)])
	var c := p._add_plate(TSBoard.PLUS, [Vector2i(4, 2), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(4, 4)])
	var flat := _flat(p, 10, 5)
	var at := Vector2i(1, 1)   # onto the first plus's left and bottom arms
	var preview := p.combo_preview(plus_shape, at, TSBoard.PLUS, p.landing_depth(plus_shape, at))
	res = p.place_and_resolve(plus_shape, at, TSBoard.PLUS)
	_check("a plus dropped onto a touching pair of pluses destroys all three", int(res["pieces"]) == 3 and not p.plate_kind.has(a) and not p.plate_kind.has(c))
	_check("aim preview agrees for the plus", preview == 3)
	_check("the plus leaves other kinds alone", p.plate_kind.has(flat))

	var miss := _empty_board()
	_flat(miss, 0, 3)
	_flat(miss, 4, 3)
	res = miss.place_and_resolve(o_shape, Vector2i(3, 3), TSBoard.O)
	_check("an O dropped onto two flat lines matches nothing", int(res["pieces"]) == 0)


# The tiers with the O and the plus tile every layer by search. Their balls
# keep the same promises as Level 1's: no ready-made match, no gaps, every
# piece whole, a surface mostly free of grey -- and every piece the tier deals
# is on the ball.
func _test_search_generator() -> void:
	for tier in [1, 3]:
		var rules := TSLevels.rules_for_tier(tier)
		var pieces: Array = rules["pieces"]
		var worst_group := 0
		var worst_surface := 0.0
		var all_full := true
		var all_whole := true
		var all_present := true
		var spots := 0
		for seed_value in 30:
			var b := TSBoard.new()
			b.generate(900 + seed_value, rules)
			worst_group = maxi(worst_group, b.largest_group())
			worst_surface = maxf(worst_surface, b.grey_share(true))
			all_whole = all_whole and _all_whole(b)
			for c in TSBoard.COLS:
				for r in TSBoard.ROWS:
					var stack: Array = b.cells[c][r]
					if stack.size() != TSBoard.SHELL_DEPTH or stack.has(TSBoard.HOLE):
						all_full = false
			var counts := b.piece_counts(pieces)
			for kind in pieces:
				all_present = all_present and int(counts[int(kind)]) > 0
				if b.has_combo_spot(int(kind)):
					spots += 1
		var tag := str(TSLevels.DIFFICULTIES[tier]["name"]).capitalize()
		_check("%s, 30 balls: no same-type group bigger than a pair (worst %d)" % [tag, worst_group], worst_group <= 2)
		_check("%s, 30 balls: surface at most 35%% grey (worst %.1f%%)" % [tag, worst_surface * 100.0], worst_surface <= 0.35)
		_check("%s, 30 balls: every cell filled to full depth, pieces whole" % tag, all_full and all_whole)
		_check("%s, 30 balls: every piece it deals is in the shell" % tag, all_present)
		_check("%s, 30 balls: %d of %d dealt pieces have a match spot at the start" % [tag, spots, 30 * pieces.size()], spots >= 30 * pieces.size() * 0.8)


# The Swap picks the piece with the biggest match and where; Rocks hit the
# biggest groups showing and finish them like a matching drop would.
func _test_swap_and_rocks() -> void:
	var b := _empty_board()
	var f1 := _flat(b, 0, 5)
	var f2 := _flat(b, 4, 5)           # a flat pair: a flat drop onto it makes 3
	var o1 := b._add_plate(TSBoard.O, [Vector2i(12, 1), Vector2i(13, 1), Vector2i(12, 2), Vector2i(13, 2)])
	var o2 := b._add_plate(TSBoard.O, [Vector2i(14, 1), Vector2i(15, 1), Vector2i(14, 2), Vector2i(15, 2)])
	var lone := _upright(b, 18, 2)     # alone: an upright can match nowhere
	var grey := b._add_plate(TSBoard.BLOCKER, [Vector2i(8, 5)])   # touches the flat pair

	var pick := b.best_piece([UP, FLAT])
	_check("the Swap passes over a piece that can't match and picks the flat line", int(pick["kind"]) == FLAT and int(pick["pieces"]) >= 3)
	var flat_offsets: Array = TSBoard.SHAPES[FLAT]["offsets"]
	var at: Vector2i = pick["at"]
	_check("and a spot where the flat line really makes that match", b.combo_preview(flat_offsets, at, FLAT, b.landing_depth(flat_offsets, at)) == int(pick["pieces"]))
	_check("with nothing that can match, the Swap has no pick", int(b.best_piece([UP])["kind"]) == TSBoard.HOLE)

	# The Any Piece's wild block: dropped between the two Os it becomes an O
	# and makes a match of three; it also finds that spot by itself.
	var one: Array = TSBoard.SHAPES[TSBoard.WILD]["offsets"]
	_check("a wild block next to a pair of Os becomes an O", b.wild_kind(one, Vector2i(12, 3), 0) == TSBoard.O)
	_check("and previews a 3-piece match there", b.combo_preview(one, Vector2i(12, 3), TSBoard.WILD, 0) == 3)
	_check("next to the lone upright it takes that kind but makes no match", b.wild_kind(one, Vector2i(17, 3), 0) == UP and b.combo_preview(one, Vector2i(17, 3), TSBoard.WILD, 0) == 0)
	var wild_pick := b.best_piece([TSBoard.WILD])
	_check("the wild block finds a match to aim at", int(wild_pick["pieces"]) >= 3)
	var trial := b.clone()
	var wild_res := trial.place_and_resolve(one, Vector2i(12, 3), TSBoard.WILD, 0)
	_check("dropped, it clears the pair with it", int(wild_res["pieces"]) == 3 and not trial.plate_kind.has(o1) and not trial.plate_kind.has(o2))
	_check("and never stays wild", not trial.plate_kind.values().has(TSBoard.WILD))

	var targets := b.rock_targets(2, Vector2i(2, 5))
	var hit := {}
	for g in targets:
		for id in g:
			hit[id] = true
	_check("the two rocks go for the two pairs, not the lone upright", targets.size() == 2 and hit.has(f1) and hit.has(f2) and hit.has(o1) and hit.has(o2) and not hit.has(lone))
	var res := b.rock_strike(targets)
	_check("the rocks finish both matches: 4 pieces gone", int(res["pieces"]) == 4 and not b.plate_kind.has(f1) and not b.plate_kind.has(o2))
	_check("grey touching a struck group shatters; the rest stays", not b.plate_kind.has(grey) and b.plate_kind.has(lone))
	_check("with fewer groups than rocks, the rocks take what there is", b.rock_targets(2, Vector2i(0, 0)).size() == 1)


# Armoured blockers: a hit knocks the armour off, a second hit breaks the
# blocker, and a slide can't get through armour at all.
func _test_armor() -> void:
	var b := _empty_board()
	var a := _flat(b, 0, 5)
	var c := _flat(b, 4, 5)
	var armour := b._add_plate(TSBoard.BLOCKER, [Vector2i(8, 5)])
	b.armored[armour] = true
	var shape: Array = TSBoard.SHAPES[FLAT]["offsets"]
	b.place_and_resolve(shape, Vector2i(2, 5), FLAT)
	_check("a match beside an armoured blocker knocks the armour off but leaves the blocker", not b.plate_kind.has(a) and not b.plate_kind.has(c) and b.plate_kind.has(armour) and not b.armored.has(armour))
	var d := _flat(b, 9, 5)
	var e := _flat(b, 13, 5)
	b.place_and_resolve(shape, Vector2i(11, 5), FLAT)
	_check("a second hit breaks it", not b.plate_kind.has(armour) and not b.plate_kind.has(d) and not b.plate_kind.has(e))

	var s := _empty_board()
	var mover := _flat(s, 0, 3)
	var steel := s._add_plate(TSBoard.BLOCKER, [Vector2i(4, 3)])
	s.armored[steel] = true
	_check("sliding into an armoured blocker is blocked", s.slide_preview(mover, Vector2i(1, 0)) < 0 and not bool(s.slide(mover, Vector2i(1, 0))["moved"]) and s.plate_kind.has(steel))
	s.armored.erase(steel)
	_check("once its armour is off, a slide smashes it like any blocker", s.slide_preview(mover, Vector2i(1, 0)) == 1 and bool(s.slide(mover, Vector2i(1, 0))["moved"]) and not s.plate_kind.has(steel))

	var bomb := _empty_board()
	var shell := bomb._add_plate(TSBoard.BLOCKER, [Vector2i(5, 4)])
	bomb.armored[shell] = true
	bomb.detonate(Vector2i(5, 4), 2)
	_check("a bomb counts as a hit: armour off, blocker still there", bomb.plate_kind.has(shell) and not bomb.armored.has(shell))

	var ball := TSBoard.new()
	ball.generate(4242, TSLevels.rules_for_tier(2))
	var blockers := 0
	for id in ball.plate_kind:
		if int(ball.plate_kind[id]) == TSBoard.BLOCKER:
			blockers += 1
	var share := float(ball.armored.size()) / maxf(blockers, 1.0)
	var back := TSBoard.new()
	back.load_dict(ball.to_dict())
	var want: float = TSLevels.ARMOR_SHARE[2]
	_check("a Hard ball armours about %d%% of its blockers (%d%%)" % [roundi(want * 100.0), roundi(share * 100.0)], share > want * 0.4 and share < want * 2.0)
	_check("armour survives saving and copying", back.armored.size() == ball.armored.size() and ball.clone().armored.size() == ball.armored.size())
	var easy := TSBoard.new()
	easy.generate(4242, TSLevels.rules_for_tier(0))
	_check("Beginner balls have no armour", easy.armored.is_empty())


func _test_pieces_stay_whole() -> void:
	for tier in [0, 3]:
		_pieces_stay_whole(tier)


func _pieces_stay_whole(tier: int) -> void:
	var rules := TSLevels.rules_for_tier(tier)
	var pieces: Array = rules["pieces"]
	var rng := RandomNumberGenerator.new()
	var broken := {}
	for s in 12:
		var b := TSBoard.new()
		b.generate(500 + s, rules)
		rng.seed = s
		if not _all_whole(b):
			broken["generate"] = true
		for _t in 40:
			var roll := rng.randf()
			var what := ""
			if roll < 0.6:
				var k: int = pieces[rng.randi() % pieces.size()]
				var at := Vector2i(rng.randi_range(0, TSBoard.COLS - 1), rng.randi_range(0, TSBoard.ROWS - 1))
				if b.footprint_valid(TSBoard.SHAPES[k]["offsets"], at):
					b.place_and_resolve(TSBoard.SHAPES[k]["offsets"], at, k)
					what = "drop"
			elif roll < 0.9:
				var id := b.top_piece(rng.randi_range(0, TSBoard.COLS - 1), rng.randi_range(0, TSBoard.ROWS - 1))
				if b.plate_kind.has(id) and int(b.plate_kind[id]) != TSBoard.BLOCKER:
					b.slide(id, TSBoard.DIRS[rng.randi() % 4])
					what = "slide"
			else:
				b.detonate(Vector2i(rng.randi_range(0, TSBoard.COLS - 1), rng.randi_range(0, TSBoard.ROWS - 1)), 2)
				what = "bomb"
			if what != "" and not _all_whole(b):
				broken[what] = true
	_check("%s pieces stay whole through drops, slides and bombs (broken by: %s)" % [str(TSLevels.DIFFICULTIES[tier]["name"]).capitalize(), broken.keys()], broken.is_empty())


func _all_whole(b: TSBoard) -> bool:
	for id in b.plate_kind:
		var kind := int(b.plate_kind[id])
		var cols: Array = b.plate_cols[id]
		var want := 1 if kind == TSBoard.BLOCKER else (TSBoard.SHAPES[kind]["offsets"] as Array).size()
		if cols.size() != want:
			return false
		var depth := -2
		for col in cols:
			var v: Vector2i = col
			var d := (b.cells[v.x][v.y] as Array).find(id)
			if d < 0 or (depth != -2 and d != depth):
				return false
			depth = d
	return true


# Tie-downs: a match beside one knocks off a layer, the last layer breaks it,
# a slide never does, and the critter can't escape while any stand.
func _test_ties() -> void:
	var b := _empty_board()
	var shape: Array = TSBoard.SHAPES[FLAT]["offsets"]
	var a := _flat(b, 0, 5)
	var c := _flat(b, 4, 5)
	var tie := b._add_plate(TSBoard.TIE, [Vector2i(8, 5)])
	b.ties[tie] = 2
	b.place_and_resolve(shape, Vector2i(2, 5), FLAT)
	_check("a match beside a tie-down knocks off one layer", not b.plate_kind.has(a) and not b.plate_kind.has(c) and b.plate_kind.has(tie) and int(b.ties[tie]) == 1)
	var d := _flat(b, 9, 5)
	var e := _flat(b, 13, 5)
	b.place_and_resolve(shape, Vector2i(11, 5), FLAT)
	_check("the last layer's hit breaks it", not b.plate_kind.has(tie) and not b.ties.has(tie) and not b.plate_kind.has(d))

	var s := _empty_board()
	var mover := _flat(s, 0, 3)
	var stake := s._add_plate(TSBoard.TIE, [Vector2i(4, 3)])
	s.ties[stake] = 1
	_check("sliding into a tie-down is blocked and doesn't hurt it", s.slide_preview(mover, Vector2i(1, 0)) < 0 and not bool(s.slide(mover, Vector2i(1, 0))["moved"]) and int(s.ties[stake]) == 1)
	_check("a tie-down can't be slid, dealt a match or joined by the wild block", not s.can_slide(stake, TSBoard.TIE) and s.slide_preview(stake, Vector2i(1, 0)) < 0 and s.wild_kind(TSBoard.SHAPES[TSBoard.WILD]["offsets"], Vector2i(5, 3), 0) == FLAT)

	var bomb := _empty_board()
	var three := bomb._add_plate(TSBoard.TIE, [Vector2i(5, 4)])
	bomb.ties[three] = 3
	bomb.detonate(Vector2i(5, 4), 2)
	_check("a bomb is one hit: 3 layers become 2", bomb.plate_kind.has(three) and int(bomb.ties[three]) == 2)

	# The escape waits for the tie-downs, however big the hole.
	var open := _empty_board()
	var held := open._add_plate(TSBoard.TIE, [Vector2i(15, 0)])
	open.ties[held] = 1
	_check("with a tie-down standing, a dug-out hole is not an escape", open.has_escape_hole(2) and not open.has_escape(2))
	open.ties.clear()
	open._remove_plate(held)
	_check("with none left, it is", open.has_escape(2))

	# Generated eggs: the level's count, each 1 to its tier's layers, on the
	# surface, and kept through saving and copying.
	var lvl := TSLevels.TIE_FROM_LEVEL
	var rules := TSLevels.rules_for_level(lvl)
	var ball := TSBoard.new()
	ball.generate(TSLevels.seed_for_level(lvl), rules)
	var on_top := true
	var layers_ok := true
	for id in ball.ties:
		var v: Vector2i = ball.plate_cols[id][0]
		on_top = on_top and ball.top_piece(v.x, v.y) == id
		layers_ok = layers_ok and int(ball.ties[id]) >= 1 and int(ball.ties[id]) <= int(rules["tie_layers"])
	_check("level %d's egg has %d tie-downs on its surface, 1-%d layers each" % [lvl, int(rules["ties"]), int(rules["tie_layers"])], ball.ties_left() == int(rules["ties"]) and on_top and layers_ok)
	var back := TSBoard.new()
	back.load_dict(ball.to_dict())
	_check("tie-downs survive saving and copying", back.ties == ball.ties and ball.clone().ties == ball.ties and not back.has_escape(2))
	_check("none before level %d, and none on odd levels" % lvl, not TSLevels.rules_for_level(lvl - 1).has("ties") and not TSLevels.rules_for_level(lvl + 1).has("ties") and TSLevels.rules_for_level(lvl + 2).has("ties"))


# Geodes: 1x2 stones that take three hits -- pieces broken beside them, a
# bomb, a rock -- and on the last crack open and fire a rock at a pair.
func _test_geodes() -> void:
	var b := _empty_board()
	var shape: Array = TSBoard.SHAPES[FLAT]["offsets"]
	var geode := b._add_plate(TSBoard.GEODE, [Vector2i(8, 5), Vector2i(9, 5)])
	b.geodes[geode] = TSBoard.GEODE_HITS
	_flat(b, 0, 5)
	_flat(b, 4, 5)
	var first := b.place_and_resolve(shape, Vector2i(2, 5), FLAT)
	_check("a match beside a geode is one hit: 3 become 2", b.plate_kind.has(geode) and int(b.geodes[geode]) == 2 and (first["geode_shots"] as Array).is_empty())
	var bomb := b.clone()
	bomb.detonate(Vector2i(9, 5), 2)
	_check("a bomb is one hit too", bomb.plate_kind.has(geode) and int(bomb.geodes[geode]) == 1)

	# The last hit: it cracks open, and its rock finishes the O pair far away.
	b.geodes[geode] = 1
	var o1 := b._add_plate(TSBoard.O, [Vector2i(14, 1), Vector2i(15, 1), Vector2i(14, 2), Vector2i(15, 2)])
	var o2 := b._add_plate(TSBoard.O, [Vector2i(16, 1), Vector2i(17, 1), Vector2i(16, 2), Vector2i(17, 2)])
	_flat(b, 10, 5)
	_flat(b, 10, 6)
	var last := b.place_and_resolve(shape, Vector2i(10, 4), FLAT)
	var shots: Array = last["geode_shots"]
	_check("the last hit cracks it open and fires a rock", not b.plate_kind.has(geode) and not b.geodes.has(geode) and shots.size() == 1)
	var targets := b.geode_targets(shots)
	_check("the rock aims at a pair showing", targets.size() == 1 and (targets[0] as Array).has(o1) and (targets[0] as Array).has(o2))
	var cleared := b.resolve_geode_shots(last)
	_check("and it lands, finishing that match", cleared >= 2 and not b.plate_kind.has(o1) and not b.plate_kind.has(o2))

	var s := _empty_board()
	var mover := _flat(s, 0, 3)
	var stone := s._add_plate(TSBoard.GEODE, [Vector2i(4, 3), Vector2i(4, 4)])
	s.geodes[stone] = 3
	_check("a slide can't move, smash or hurt a geode", s.slide_preview(mover, Vector2i(1, 0)) < 0 and s.slide_preview(stone, Vector2i(1, 0)) < 0 and int(s.geodes[stone]) == 3)

	# Generated eggs: the level's count, 1x2 on the surface, three hits each,
	# kept through saving and copying.
	var lvl := TSLevels.GEODE_FROM_LEVEL
	var rules := TSLevels.rules_for_level(lvl)
	var ball := TSBoard.new()
	ball.generate(TSLevels.seed_for_level(lvl), rules)
	var ok := ball.geodes.size() == int(rules["geodes"])
	for id in ball.geodes:
		var cols: Array = ball.plate_cols[id]
		ok = ok and cols.size() == 2 and int(ball.geodes[id]) == TSBoard.GEODE_HITS
		for v in cols:
			var vv: Vector2i = v
			ok = ok and ball.top_piece(vv.x, vv.y) == id
	_check("level %d's egg has %d geode(s): 1x2, on top, %d hits each" % [lvl, int(rules["geodes"]), TSBoard.GEODE_HITS], ok)
	var back := TSBoard.new()
	back.load_dict(ball.to_dict())
	_check("geodes survive saving and copying", back.geodes == ball.geodes and ball.clone().geodes == ball.geodes)
	_check("none before level %d, and none on even levels" % lvl, not TSLevels.rules_for_level(lvl - 2).has("geodes") and not TSLevels.rules_for_level(lvl + 1).has("geodes") and TSLevels.rules_for_level(lvl + 2).has("geodes"))


# Creeping vines: a wrapped piece can't slide but still counts in a match (and
# pops with it); a pop beside it, or
# a bomb, cuts the vine and leaves the piece; left alone, vines spread.
func _test_vines() -> void:
	var shape: Array = TSBoard.SHAPES[FLAT]["offsets"]
	var b := _empty_board()
	_flat(b, 0, 5)
	var wrapped := _flat(b, 4, 5)
	b.vined[wrapped] = true
	var res := b.place_and_resolve(shape, Vector2i(2, 5), FLAT)
	var vine_fx := false
	for e in res["fx"]:
		if (e as Array).size() > 5 and str(e[5]) == "vine":
			vine_fx = true
	_check("a wrapped piece counts in a match, and pops with it, vine and all", int(res["chain"]) == 1 and int(res["pieces"]) == 3 and not b.plate_kind.has(wrapped) and not b.vined.has(wrapped) and vine_fx)
	var aim := _empty_board()
	_flat(aim, 0, 5)
	aim.vined[_flat(aim, 4, 5)] = true
	_check("and the aim cue counts it too", aim.combo_preview(shape, Vector2i(2, 5), FLAT, 0) == 3)

	var c := _empty_board()
	_flat(c, 0, 5)
	_flat(c, 4, 5)
	var beside := _upright(c, 8, 2)
	c.vined[beside] = true
	var cut := c.place_and_resolve(shape, Vector2i(2, 5), FLAT)
	var tagged := false
	for e in cut["fx"]:
		if (e as Array).size() > 5 and str(e[5]) == "vine":
			tagged = true
	_check("a pop beside a vine cuts it, and the piece stays", int(cut["chain"]) == 1 and c.plate_kind.has(beside) and not c.vined.has(beside) and tagged)

	var bomb := _empty_board()
	var target := _flat(bomb, 8, 4)
	bomb.vined[target] = true
	bomb.detonate(Vector2i(9, 4), 1)
	_check("a bomb cuts a vine without breaking what it wraps", bomb.plate_kind.has(target) and not bomb.vined.has(target))

	var s := _empty_board()
	var mover := _flat(s, 0, 3)
	var held := _flat(s, 8, 3)
	var stop := s._add_plate(TSBoard.BLOCKER, [Vector2i(4, 3)])
	s.vined[held] = true
	s.vined[stop] = true
	_check("a wrapped piece can't be slid, and a wrapped blocker stops a slide", not s.can_slide(held, FLAT) and s.slide_preview(held, Vector2i(1, 0)) < 0 and s.slide_preview(mover, Vector2i(1, 0)) < 0)

	# Spreading: every VINE_GROW_EVERY drops that cut nothing, one neighbour.
	var g := _empty_board()
	var root := _flat(g, 0, 3)
	var next := _flat(g, 0, 4)
	g.vined[root] = true
	var grew := TSBoard.HOLE
	for i in TSBoard.VINE_GROW_EVERY:
		grew = int(g.place_and_resolve(shape, Vector2i(10, 0 if i % 2 == 0 else 7), FLAT)["vine_grew"])
		if i < TSBoard.VINE_GROW_EVERY - 1:
			_check("drop %d: no spread yet" % (i + 1), grew == TSBoard.HOLE)
	_check("after %d drops that cut nothing, the vine spreads to the piece beside it" % TSBoard.VINE_GROW_EVERY, grew == next and g.vined.has(next))
	var back := TSBoard.new()
	back.load_dict(g.to_dict())
	_check("vines and their clock survive saving and copying", back.vined == g.vined and back.vine_clock == g.vine_clock and g.clone().vined == g.vined)

	# The schedule, and a generated egg.
	var lvl := TSLevels.VINE_FROM_LEVEL
	var rules := TSLevels.rules_for_level(lvl)
	_check("vines arrive at level %d and come every 5th level" % lvl, rules.has("vines") and not TSLevels.rules_for_level(lvl - 1).has("vines") and not TSLevels.rules_for_level(lvl + 2).has("vines") and TSLevels.rules_for_level(lvl + 1).has("vines") and TSLevels.rules_for_level(lvl + 6).has("vines"))
	_check("...in place of tie-downs", not rules.has("ties"))
	var ball := TSBoard.new()
	var baked := TSLevels.baked_board(lvl)
	if baked.is_empty():
		ball.generate(TSLevels.seed_for_level(lvl), rules)
	else:
		ball.load_dict(baked)
	var ok := ball.vined.size() == int(rules["vines"])
	for id in ball.vined:
		var v: Vector2i = ball.plate_cols[id][0]
		ok = ok and not TSBoard.is_obstacle(int(ball.plate_kind[id])) and ball.top_piece(v.x, v.y) == id
	_check("level %d's egg has %d vines, on coloured pieces showing on top" % [lvl, int(rules["vines"])], ok)


# Ladybugs: a guarded piece never slides or breaks -- the hit shoos the bug off
# instead -- and after every drop a bug crawls on to a piece beside its own.
func _test_bugs() -> void:
	var shape: Array = TSBoard.SHAPES[FLAT]["offsets"]
	var b := _empty_board()
	_flat(b, 0, 5)
	var guarded := _flat(b, 4, 5)
	b.bugs[0] = guarded
	var res := b.place_and_resolve(shape, Vector2i(2, 5), FLAT)
	var tag := (res["fx"] as Array).filter(func(e: Array) -> bool: return e.size() > 5 and str(e[5]) == "bug")
	_check("a guarded piece counts in a match, but stays as its ladybug flies off", int(res["chain"]) == 1 and int(res["pieces"]) == 2 and b.plate_kind.has(guarded) and b.bugs.is_empty() and tag.size() == 1 and int(tag[0][6]) == 0)

	var c := _empty_board()
	_flat(c, 0, 5)
	_flat(c, 4, 5)
	var beside := _upright(c, 8, 2)
	c.bugs[0] = beside
	c.place_and_resolve(shape, Vector2i(2, 5), FLAT)
	_check("a pop beside a ladybug shoos it off, and its piece stays", c.plate_kind.has(beside) and c.bugs.is_empty())

	var bomb := _empty_board()
	var target := _flat(bomb, 8, 4)
	bomb.bugs[0] = target
	bomb.detonate(Vector2i(9, 4), 1)
	_check("so does a bomb", bomb.plate_kind.has(target) and bomb.bugs.is_empty())
	bomb.detonate(Vector2i(9, 4), 1)
	_check("and the next one breaks the piece", not bomb.plate_kind.has(target))
	var rock := _empty_board()
	var hit := _flat(rock, 8, 4)
	rock.bugs[0] = hit
	rock.rock_strike([[hit]])
	_check("a rock shoos it too", rock.plate_kind.has(hit) and rock.bugs.is_empty())

	var s := _empty_board()
	var held := _flat(s, 8, 3)
	s.bugs[0] = held
	_check("a guarded piece can't be slid", not s.can_slide(held, FLAT) and s.slide_preview(held, Vector2i(1, 0)) < 0)

	# Crawling: to a coloured neighbour, on every drop, and not straight back.
	var g := _empty_board()
	var one := _flat(g, 0, 3)
	var two := _flat(g, 0, 4)
	var three := _flat(g, 0, 5)
	g._add_plate(TSBoard.BLOCKER, [Vector2i(0, 2)])
	g.bugs[0] = one
	var moved: Array = g.place_and_resolve(shape, Vector2i(10, 0), FLAT)["bugs_moved"]
	_check("after a drop it crawls to the coloured piece beside it, never a grey block", moved == [0] and int(g.bugs[0]) == two)
	g.place_and_resolve(shape, Vector2i(10, 7), FLAT)
	_check("and on, not back", int(g.bugs[0]) == three)
	g.place_and_resolve(shape, Vector2i(14, 7), FLAT)
	_check("turning round where there is nowhere else", int(g.bugs[0]) == two)
	var back := TSBoard.new()
	back.load_dict(JSON.parse_string(JSON.stringify(g.to_dict())))
	_check("ladybugs survive saving and copying", back.bugs == g.bugs and g.clone().bugs == g.bugs)
	var alone := _empty_board()
	var island := _flat(alone, 0, 3)
	alone.bugs[0] = island
	alone.place_and_resolve(shape, Vector2i(10, 0), FLAT)
	_check("with nowhere to go it stays put", int(alone.bugs[0]) == island)

	# The schedule, and every egg with them: on coloured pieces on top, apart,
	# and still there (each on a piece of its own, showing) after many drops.
	var lvl := TSLevels.BUG_FROM_LEVEL
	_check("ladybugs arrive at level %d, one of them, and come every %d levels" % [lvl, TSLevels.BUG_EVERY], int(TSLevels.rules_for_level(lvl).get("bugs", 0)) == 1 and not TSLevels.rules_for_level(lvl - TSLevels.BUG_EVERY).has("bugs") and not TSLevels.rules_for_level(lvl + 1).has("bugs") and TSLevels.rules_for_level(lvl + TSLevels.BUG_EVERY).has("bugs"))
	var alone_ok := true
	for n in range(1, 700):
		if TSLevels.rules_for_level(n).has("bugs") and (TSLevels.is_explosive(n) or TSLevels.is_boss(n) or TSLevels.is_debut(n) or TSLevels.is_fog_level(n) or TSLevels.is_vine_level(n) or TSLevels.has_fog(n)):
			alone_ok = false
	_check("never on an explosives, boss, fog or vine level, or a blocker's first egg", alone_ok)
	var placed := true
	var kept := true
	for n in [34, 38, 42, 46, 58, 62, 66, 74, 82, 98, 106]:
		var rules := TSLevels.rules_for_level(n)
		if not rules.has("bugs"):
			continue
		var egg := TSBoard.new()
		var baked := TSLevels.baked_board(n)
		if baked.is_empty():
			egg.generate(TSLevels.seed_for_level(n), rules)
		else:
			egg.load_dict(baked)
			egg.place_bugs(int(rules["bugs"]), TSLevels.seed_for_level(n))
		egg.shape_terrain(str(rules.get("terrain", "")), TSLevels.seed_for_level(n))
		placed = placed and egg.bugs.size() == int(rules["bugs"])
		for id in egg.bugs.values():
			placed = placed and egg.shows(id) and not TSBoard.is_obstacle(int(egg.plate_kind[id])) and not egg.vined.has(id) and id != egg.key_piece
		var rng := RandomNumberGenerator.new()
		rng.seed = n
		for _i in 25:
			var kind := int(rules["pieces"][rng.randi() % (rules["pieces"] as Array).size()])
			var at := Vector2i(rng.randi_range(0, TSBoard.COLS - 1), rng.randi_range(0, TSBoard.ROWS - 1))
			if egg.footprint_valid(TSBoard.SHAPES[kind]["offsets"], at):
				egg.place_and_resolve(TSBoard.SHAPES[kind]["offsets"], at, kind)
			var on := {}
			for id in egg.bugs.values():
				kept = kept and egg.plate_kind.has(id) and not on.has(id)
				on[id] = true
	_check("each egg gets its ladybugs, on coloured pieces showing on top", placed)
	_check("and through 25 drops each keeps to a piece of its own", kept)


# The Sleepy Twins: a hit wakes one for three drops; both awake, both burst.
func _twin_board() -> TSBoard:
	var b := _empty_board()
	for at: Vector2i in [Vector2i(4, 4), Vector2i(14, 4)]:
		b.twins[b._add_plate(TSBoard.TWIN, TSBoard.SHAPES[TSBoard.TWIN]["offsets"].map(func(o: Vector2i) -> Vector2i: return at + o))] = 0
	return b


func _test_twins() -> void:
	var shape: Array = TSBoard.SHAPES[FLAT]["offsets"]
	var b := _twin_board()
	var one: int = b.twins.keys()[0]
	var two: int = b.twins.keys()[1]
	_flat(b, 4, 1)
	_flat(b, 4, 2)
	var res := b.place_and_resolve(shape, Vector2i(4, 3), FLAT)
	_check("a match beside a sleeping twin wakes it for 3 drops, and breaks nothing of it", int(res["chain"]) == 1 and b.plate_kind.has(one) and int(b.twins[one]) == 3 and int(b.twins[two]) == 0)
	var c := b.clone()
	var left: Array = []
	for k in 3:
		c.place_and_resolve(shape, Vector2i(9, k), FLAT) if k != 2 else c.place_and_resolve([Vector2i(0, 0)], Vector2i(0, 7), TSBoard.O)
		left.append(int(c.twins[one]))
	_check("each drop after that it has one fewer, then it dozes off (%s)" % str(left), left == [2, 1, 0] and c.plate_kind.has(one))
	# The other one hit on the last of the three drops.
	var d := b.clone()
	d.place_and_resolve([Vector2i(0, 0)], Vector2i(0, 7), TSBoard.O)
	d.place_and_resolve([Vector2i(0, 0)], Vector2i(0, 0), TSBoard.O)
	var near := _upright(d, 6, 4)
	_flat(d, 14, 1)
	_flat(d, 14, 2)
	res = d.place_and_resolve(shape, Vector2i(14, 3), FLAT)
	var bangs := (res["fx"] as Array).filter(func(e: Array) -> bool: return e.size() > 5 and str(e[5]) == "blast").size()
	_check("the other hit on the third drop: both burst, and take what is beside them", d.twins.is_empty() and not d.plate_kind.has(one) and not d.plate_kind.has(two) and not d.plate_kind.has(near) and bangs == 2 and int(res["chain"]) == 2)
	var bomb := _twin_board()
	bomb.detonate(Vector2i(4, 4), 1)
	_check("a bomb wakes one, but can't break it", bomb.plate_kind.has(bomb.twins.keys()[0]) and int(bomb.twins.values()[0]) == 3)
	bomb.detonate(Vector2i(14, 4), 1)
	_check("and a second bomb on the other bursts both", bomb.twins.is_empty() and bomb.plate_kind.is_empty())
	var s := _twin_board()
	var mover := _flat(s, 0, 4)
	_check("a slide can't smash one", s.slide_preview(mover, Vector2i(1, 0)) < 0)
	var back := TSBoard.new()
	back.load_dict(JSON.parse_string(JSON.stringify(b.to_dict())))
	_check("the twins survive saving and copying", back.twins == b.twins and b.clone().twins == b.twins)

	# The schedule: from their season on, never where they would clash.
	var lvl := TSLevels.TWIN_FROM_LEVEL
	TSLevels.twins_from = "9999-01-01"
	_check("no twins before their season starts", not TSLevels.has_twins(lvl))
	TSLevels.twins_from = ""
	var apart := true
	var placed := 0
	var wrong := 0
	for n in range(1, 700):
		if not TSLevels.has_twins(n):
			continue
		var rules := TSLevels.rules_for_level(n)
		apart = apart and n >= lvl and not (rules.has("bugs") or rules.has("fog") or rules.has("boss_hp") or TSLevels.is_explosive(n) or TSLevels.is_debut(n) or TSLevels.is_vine_level(n) or TSLevels.is_fog_level(n))
		if n > 260:
			continue
		var egg := TSBoard.new()
		egg.generate(TSLevels.seed_for_level(n), rules)
		egg.shape_terrain(str(rules.get("terrain", "")), TSLevels.seed_for_level(n))
		placed += 1
		var good := egg.twins.size() == 2
		if good:
			var ids := egg.twins.keys()
			var gap := absi(posmod(egg.plate_cols[ids[0]][0].x - egg.plate_cols[ids[1]][0].x + 10, 20) - 10)
			good = gap >= 8 and egg.shows(ids[0]) and egg.shows(ids[1]) and (egg.plate_cols[ids[0]] as Array).size() == 4
			for col in TSBoard.COLS:
				for row in TSBoard.ROWS:
					good = good and not (egg.cells[col][row] as Array).slice(0, 2).has(TSBoard.HOLE)   # nothing left hollow
		if not good:
			wrong += 1
			print("  twins missing or wrong on level ", n)
	_check("twins arrive at level %d and keep clear of the other special eggs" % lvl, apart and TSLevels.has_twins(lvl))
	_check("every one of %d eggs gets its pair, 2x2, on top and on opposite sides" % placed, wrong == 0 and placed > 20)
	TSLevels.twins_from = TSLevels.TWINS_FROM


# The Piggy Bank: three hits spill its coins; after ten drops it leaves.
func _pig_board() -> TSBoard:
	var b := _empty_board()
	b.pigs[b._add_plate(TSBoard.PIG, TSBoard.SHAPES[TSBoard.PIG]["offsets"].map(func(o: Vector2i) -> Vector2i: return Vector2i(4, 4) + o))] = TSBoard.PIG_COINS.size()
	b.pig_clock = TSBoard.PIG_STAYS
	return b


func _test_pig() -> void:
	var shape: Array = TSBoard.SHAPES[FLAT]["offsets"]
	var b := _pig_board()
	var id: int = b.pigs.keys()[0]
	_flat(b, 4, 1)
	_flat(b, 4, 2)
	var res := b.place_and_resolve(shape, Vector2i(4, 3), FLAT)
	_check("a match beside the pig takes one hit and spills its first coins", int(res["chain"]) == 1 and b.plate_kind.has(id) and int(b.pigs[id]) == 2 and b.pig_coins == TSBoard.PIG_COINS[0] and b.pig_clock == TSBoard.PIG_STAYS - 1)
	var back := TSBoard.new()
	back.load_dict(JSON.parse_string(JSON.stringify(b.to_dict())))
	var copy := b.clone()
	_check("the pig survives saving and copying", back.pigs == b.pigs and back.pig_clock == b.pig_clock and back.pig_coins == b.pig_coins and copy.pigs == b.pigs and copy.pig_clock == b.pig_clock and copy.pig_coins == b.pig_coins)
	b.detonate(Vector2i(4, 4), 1)
	b.detonate(Vector2i(4, 4), 1)
	var all := 0
	for c in TSBoard.PIG_COINS:
		all += int(c)
	_check("the third hit breaks it, and every coin (%d) is out" % all, not b.plate_kind.has(id) and b.pigs.is_empty() and b.pig_coins == all)
	var l := _pig_board()
	var pig: int = l.pigs.keys()[0]
	var rider := l._add_plate(TSBoard.O, [Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5), Vector2i(5, 5)], 1)
	for k in TSBoard.PIG_STAYS - 1:
		res = l.place_and_resolve([Vector2i(0, 0)], Vector2i(k + 8, 0), k % 2)
	var stayed := l.pigs.has(pig) and l.pig_clock == 1
	res = l.place_and_resolve([Vector2i(0, 0)], Vector2i(19, 7), TSBoard.O)
	_check("after %d drops it trots off with its coins, and what lay on it falls" % TSBoard.PIG_STAYS, stayed and int(res["pig_left"]) == pig and l.pigs.is_empty() and not l.plate_kind.has(pig) and l.pig_coins == 0 and l.depth_of(rider) == 0)
	var s := _pig_board()
	var mover := _flat(s, 0, 4)
	_check("a slide can't smash it", s.slide_preview(mover, Vector2i(1, 0)) < 0)

	var lvl := TSLevels.PIG_FROM_LEVEL
	TSLevels.pigs_from = "9999-01-01"
	_check("no pig before its season starts", not TSLevels.has_pig(lvl))
	TSLevels.pigs_from = ""
	TSLevels.twins_from = ""
	var apart := true
	var placed := 0
	var wrong := 0
	for n in range(1, 700):
		if not TSLevels.has_pig(n):
			continue
		var rules := TSLevels.rules_for_level(n)
		apart = apart and n >= lvl and not (rules.has("bugs") or rules.has("twins") or rules.has("fog") or rules.has("boss_hp") or TSLevels.is_explosive(n) or TSLevels.is_debut(n) or TSLevels.is_vine_level(n))
		if n > 260:
			continue
		var egg := TSBoard.new()
		var baked := TSLevels.baked_board(n)
		if baked.is_empty():
			egg.generate(TSLevels.seed_for_level(n), rules)
		else:
			egg.load_dict(baked)
			egg.place_pig(true, TSLevels.seed_for_level(n) + int(rules["pig_shift"]))
		egg.shape_terrain(str(rules.get("terrain", "")), TSLevels.seed_for_level(n))
		placed += 1
		if egg.pigs.size() != 1 or not egg.shows(egg.pigs.keys()[0]) or egg.pig_clock != TSBoard.PIG_STAYS:
			wrong += 1
			print("  pig missing on level ", n)
	_check("the pig arrives at level %d and keeps clear of the other special eggs" % lvl, apart and TSLevels.has_pig(lvl))
	_check("every one of %d eggs, baked or not, gets its pig on top" % placed, wrong == 0 and placed > 20)
	TSLevels.pigs_from = TSLevels.PIGS_FROM
	TSLevels.twins_from = TSLevels.TWINS_FROM


# Lock & key: padlocked blockers shrug off every hit until the key piece is
# popped, which opens them all.
func _test_locks() -> void:
	var shape: Array = TSBoard.SHAPES[FLAT]["offsets"]
	var b := _empty_board()
	_flat(b, 0, 5)
	_flat(b, 4, 5)
	var lock := b._add_plate(TSBoard.BLOCKER, [Vector2i(8, 5)])
	var far_lock := b._add_plate(TSBoard.BLOCKER, [Vector2i(15, 2)])
	b.locked[lock] = true
	b.locked[far_lock] = true
	var key := _upright(b, 12, 0)
	b.key_piece = key
	var hit := b.place_and_resolve(shape, Vector2i(2, 5), FLAT)
	var clink := false
	for e in hit["fx"]:
		if (e as Array).size() > 5 and str(e[5]) == "locked":
			clink = true
	_check("a pop beside a padlock can't break it (it clinks)", int(hit["chain"]) == 1 and b.plate_kind.has(lock) and b.locked.has(lock) and clink)
	var bomb := b.clone()
	bomb.detonate(Vector2i(8, 5), 1)
	_check("nor can a bomb", bomb.plate_kind.has(lock) and bomb.locked.has(lock))
	var s := _empty_board()
	var mover := _flat(s, 0, 3)
	var bolt := s._add_plate(TSBoard.BLOCKER, [Vector2i(4, 3)])
	s.locked[bolt] = true
	_check("a padlock stops a slide", s.slide_preview(mover, Vector2i(1, 0)) < 0)

	# Pop the key (an upright, matched by two more): every padlock opens.
	_upright(b, 13, 0)
	var up_shape: Array = TSBoard.SHAPES[UP]["offsets"]
	var opened := b.place_and_resolve(up_shape, Vector2i(12, 0), UP)
	var unlocks := 0
	for e in opened["fx"]:
		if (e as Array).size() > 5 and str(e[5]) == "unlock":
			unlocks += 1
	_check("popping the key opens every padlock on the egg", not b.plate_kind.has(key) and b.locked.is_empty() and b.key_piece == TSBoard.HOLE and unlocks == 2)
	var plain := b.clone()
	plain.detonate(Vector2i(8, 5), 1)
	_check("...and an opened padlock breaks like a plain blocker", b.plate_kind.has(lock) and not plain.plate_kind.has(lock))

	# The schedule, and a generated egg: the key a layer down, no padlock above it.
	var lvl := TSLevels.LOCK_FROM_LEVEL
	var rules := TSLevels.rules_for_level(lvl)
	_check("padlocks arrive at level %d and come every 5th level, never with vines" % lvl, rules.has("locks") and not rules.has("vines") and not TSLevels.rules_for_level(lvl - 3).has("locks") and not TSLevels.rules_for_level(lvl + 1).has("locks") and TSLevels.rules_for_level(lvl + 2).has("locks") and TSLevels.rules_for_level(lvl + 7).has("locks"))
	var fair := 0
	for l in [lvl, lvl + 2, lvl + 7, lvl + 12, lvl + 17]:
		var ball := TSBoard.new()
		var r := TSLevels.rules_for_level(l)
		ball.generate(TSLevels.seed_for_level(l), r)
		var ok := ball.locked.size() == int(r["locks"]) and ball.key_piece != TSBoard.HOLE and not TSBoard.is_obstacle(int(ball.plate_kind[ball.key_piece]))
		if ok:
			for col in ball.plate_cols[ball.key_piece]:
				var v: Vector2i = col
				var stack: Array = ball.cells[v.x][v.y]
				var d := stack.find(ball.key_piece)
				ok = ok and stack.size() - 1 - d == 1
				for above in range(d + 1, stack.size()):
					ok = ok and not ball.locked.has(int(stack[above]))
		for id in ball.locked:
			ok = ok and int(ball.plate_kind[id]) == TSBoard.BLOCKER and not ball.armored.has(id)
		var back := TSBoard.new()
		back.load_dict(ball.to_dict())
		ok = ok and back.locked == ball.locked and back.key_piece == ball.key_piece and ball.clone().key_piece == ball.key_piece
		if ok:
			fair += 1
	_check("five lock eggs: the level's padlocks, a key one layer down with none above it, kept through saving", fair == 5)


# Prism stones: only a match of their own colour popping beside them breaks
# them (the Any Piece counts as every colour); anything else just chimes.
func _test_prisms() -> void:
	var flat_shape: Array = TSBoard.SHAPES[FLAT]["offsets"]
	var b := _empty_board()
	_flat(b, 0, 5)
	_flat(b, 4, 5)
	var blue := b._add_plate(TSBoard.BLOCKER, [Vector2i(8, 5)])
	b.prisms[blue] = TSBoard.O
	var wrong := b.clone()
	var res := wrong.place_and_resolve(flat_shape, Vector2i(2, 5), FLAT)
	var chimed := false
	for e in res["fx"]:
		if (e as Array).size() > 5 and str(e[5]) == "prism":
			chimed = true
	_check("another colour's match beside a prism doesn't break it (it chimes)", int(res["chain"]) == 1 and wrong.prisms.has(blue) and chimed)
	var bomb := b.clone()
	bomb.detonate(Vector2i(8, 5), 1)
	_check("nor does a bomb", bomb.prisms.has(blue))

	var o := _empty_board()
	var prism := o._add_plate(TSBoard.BLOCKER, [Vector2i(6, 3)])
	o.prisms[prism] = TSBoard.O
	o._add_plate(TSBoard.O, [Vector2i(2, 3), Vector2i(3, 3), Vector2i(2, 4), Vector2i(3, 4)])
	o._add_plate(TSBoard.O, [Vector2i(4, 3), Vector2i(5, 3), Vector2i(4, 4), Vector2i(5, 4)])
	var wild_board := o.clone()
	var o_shape: Array = TSBoard.SHAPES[TSBoard.O]["offsets"]
	var hit := o.place_and_resolve(o_shape, Vector2i(2, 5), TSBoard.O)
	var shattered := false
	for e in hit["fx"]:
		if (e as Array).size() > 5 and str(e[5]) == "prism_break":
			shattered = true
	_check("its own colour's match beside it breaks it", not o.plate_kind.has(prism) and shattered)
	var w := wild_board.place_and_resolve(TSBoard.SHAPES[TSBoard.WILD]["offsets"], Vector2i(4, 5), TSBoard.WILD)
	_check("and so does the Any Piece's match", int(w["chain"]) >= 1 and not wild_board.plate_kind.has(prism))

	var s := _empty_board()
	var mover := _flat(s, 0, 3)
	var p := s._add_plate(TSBoard.BLOCKER, [Vector2i(4, 3)])
	s.prisms[p] = FLAT
	_check("a slide can't smash a prism", s.slide_preview(mover, Vector2i(1, 0)) < 0)
	var back := TSBoard.new()
	back.load_dict(b.to_dict())
	_check("prisms survive saving and copying", back.prisms == b.prisms and b.clone().prisms == b.prisms)

	var lvl := TSLevels.PRISM_FROM_LEVEL
	_check("prisms arrive at level %d and come every 5th level, a breather first" % lvl, TSLevels.rules_for_level(lvl).has("prisms") and not TSLevels.rules_for_level(lvl - 2).has("prisms") and not TSLevels.rules_for_level(lvl + 1).has("prisms") and TSLevels.rules_for_level(lvl + 3).has("prisms") and TSLevels.rules_for_level(lvl + 8).has("prisms") and TSLevels.difficulty_for_level(lvl) <= 1)
	var ok := 0
	for l in [lvl, lvl + 3, lvl + 8]:
		var r := TSLevels.rules_for_level(l)
		var ball := TSBoard.new()
		ball.generate(TSLevels.seed_for_level(l), r)
		var good := ball.prisms.size() == int(r["prisms"])
		for id in ball.prisms:
			good = good and (r["pieces"] as Array).has(int(ball.prisms[id])) and int(ball.plate_kind[id]) == TSBoard.BLOCKER
			for n in ball._neighbors(id):
				good = good and not (ball.prisms.has(n) and int(ball.prisms[n]) == int(ball.prisms[id]))
		if good:
			ok += 1
	_check("generated prisms: the level's count, in colours it deals, no two alike touching", ok == 3)


# The aim near fog: a drop that can't match whatever the clouds hide is known to
# be a miss (the game shows its X); one the hidden colours might decide is not,
# whichever way it would really go.
func _test_fog_aim() -> void:
	var flat_shape: Array = TSBoard.SHAPES[FLAT]["offsets"]
	var b := _empty_board()
	var near := _flat(b, 0, 2)
	var far := _upright(b, 8, 2)
	for r in range(2, 6):
		b.fog[Vector2i(8, r)] = 0
	var at := Vector2i(0, 3)   # on layer 0, against the flat below it only
	_check("a piece wholly under fog is hidden, one in view is not", b.hidden_by_fog(far) and not b.hidden_by_fog(near))
	_check("one piece to touch and nothing hidden within reach: a certain miss", not b.could_match(flat_shape, at, FLAT, 0))
	_check("of another colour too, and for the Any Piece", not b.could_match(flat_shape, at, UP, 0) and not b.could_match(flat_shape, at, TSBoard.WILD, 0))
	var beside := Vector2i(0, 2)
	b = _empty_board()
	_flat(b, 4, 2)
	var cloaked := _upright(b, 8, 2)
	for r in range(2, 6):
		b.fog[Vector2i(8, r)] = 0
	_check("a hidden piece in the group might be the colour: unsure, though it is a miss", b.could_match(flat_shape, beside, FLAT, 0) and b.combo_preview(flat_shape, beside, FLAT, 0) == 0)
	b.fog.erase(Vector2i(8, 2))
	_check("with a cell of it in view its colour counts: a certain miss", not b.hidden_by_fog(cloaked) and not b.could_match(flat_shape, beside, FLAT, 0))
	b = _empty_board()
	_flat(b, 0, 2)
	_flat(b, 4, 2)
	b.fog[Vector2i(4, 2)] = 0
	_check("a real match is never called a certain miss", b.combo_preview(flat_shape, Vector2i(0, 3), FLAT, 0) > 0 and b.could_match(flat_shape, Vector2i(0, 3), FLAT, 0))
	var sound := true
	var ruled_out := 0
	for level in [200, 203, 206, 209, 212]:
		var egg := TSBoard.new()
		egg.generate(TSLevels.seed_for_level(level), TSLevels.rules_for_level(level))
		for c in TSBoard.COLS:
			for r in TSBoard.ROWS:
				for kind in [0, 1, 2, TSBoard.WILD]:
					var shape: Array = TSBoard.SHAPES[kind]["offsets"]
					if not egg.footprint_valid(shape, Vector2i(c, r)):
						continue
					var d := egg.landing_depth(shape, Vector2i(c, r))
					if not egg.could_match(shape, Vector2i(c, r), kind, d):
						ruled_out += 1
						sound = sound and egg.combo_preview(shape, Vector2i(c, r), kind, d) == 0
	_check("on generated fog eggs, no spot ruled out ever matches (%d ruled out)" % ruled_out, sound and ruled_out > 0)


# Bombs (a blocker) and explosives levels: a bomb piece that breaks goes off on the next beat, breaking
# what is round it (the layer below too); one caught in a blast goes off in
# turn; each wave is a step of the chain.
func _test_blast() -> void:
	var flat_shape: Array = TSBoard.SHAPES[FLAT]["offsets"]
	var b := _empty_board()
	_flat(b, 0, 2)
	var fuse := _flat(b, 4, 2)
	var near := _upright(b, 8, 3)        # one cell from the fuse's end, not in the match
	var far := _upright(b, 14, 2)        # out of reach
	b.charged[fuse] = true
	var single := b.clone()
	var res := b.place_and_resolve(flat_shape, Vector2i(0, 3), FLAT)
	var bangs := (res["fx"] as Array).filter(func(e: Array) -> bool: return e.size() > 5 and str(e[5]) == "blast")
	_check("a blast piece in a match goes off on the next beat: chain 2", int(res["chain"]) == 2 and not b.plate_kind.has(near) and b.plate_kind.has(far) and bangs.size() == 1 and int(bangs[0][4]) == 2)
	_check("copies and saves keep the fuses", single.charged.has(fuse) and single.clone().charged.has(fuse))
	var back := TSBoard.new()
	back.load_dict(single.to_dict())
	_check("...through to_dict and back", back.charged.has(fuse) and back.charged.size() == 1)
	single.charged[near] = true
	var next := _flat(single, 9, 6)      # within a cell of the second fuse only
	res = single.place_and_resolve(flat_shape, Vector2i(0, 3), FLAT)
	_check("a blast that catches another blast piece sets it off: chain 3", int(res["chain"]) == 3 and not single.plate_kind.has(next) and single.plate_kind.has(far))
	var deep := _empty_board()
	var under := _flat(deep, 4, 2)
	var top := _flat(deep, 4, 2, 1)
	deep.charged[top] = true
	deep.detonate(Vector2i(5, 2), 0)
	_check("a bomb sets one off too, and it breaks the layer below", not deep.plate_kind.has(top) and not deep.plate_kind.has(under))

	var lvl := TSLevels.BLAST_FROM_LEVEL
	_check("bombs arrive at level %d and come every third level, its first a breather" % lvl, TSLevels.rules_for_level(lvl).has("charges") and TSLevels.rules_for_level(lvl + 3).has("charges") and not TSLevels.rules_for_level(lvl - 3).has("charges") and TSLevels.difficulty_for_level(lvl) <= 1)
	var bombed := TSBoard.new()
	bombed.generate(TSLevels.seed_for_level(lvl + 3), TSLevels.rules_for_level(lvl + 3))
	var share := float(bombed.charged.size()) / float(bombed.plate_kind.keys().filter(func(id: int) -> bool: return not TSBoard.is_obstacle(int(bombed.plate_kind[id]))).size())
	var buried := true
	for n in [lvl, lvl + 3, lvl + 6, lvl + 9, lvl + 12]:
		var e := TSBoard.new()
		e.generate(TSLevels.seed_for_level(n), TSLevels.rules_for_level(n))
		e.shape_terrain("spiral", 5)
		buried = buried and not e.charged.is_empty() and not e.charged.keys().any(func(id: int) -> bool: return e.shows(id))
	_check("no bomb is on the top layer at the start, landscape or not", buried)
	_check("an egg with bombs has them on about one coloured piece in ten (%.2f)" % share, share > 0.04 and share < 0.16)

	var ex := TSLevels.EXPLOSIVE_FROM_LEVEL
	var ex_share := 0
	for n in range(251, 701):
		if TSLevels.is_explosive(n):
			ex_share += 1
	_check("explosives levels on every 5th level from %d (%d of levels 251-700)" % [ex, ex_share], TSLevels.is_explosive(ex) and TSLevels.is_explosive(25) and TSLevels.is_explosive(30) and not TSLevels.is_explosive(21) and not TSLevels.is_explosive(10) and ex_share >= 85 and ex_share <= 95)
	var moved := true
	var ties_kept := true
	for n in range(50, 701, TSLevels.BLOCKER_EVERY):
		if TSLevels.difficulty_for_level(n) == TSLevels.DIFF_EXTREME and not TSLevels.is_debut(n):
			moved = moved and TSLevels.is_explosive(n - 1) and TSLevels.rules_for_level(n).has("ties")
	for n in range(50, 701):
		var main := 0
		for k in ["ties", "vines", "locks", "prisms"]:
			if TSLevels.rules_for_level(n).has(k):
				main += 1
		if TSLevels.is_explosive(n) or TSLevels.is_debut(n) or TSLevels.is_boss(n) or TSLevels.is_fog_level(n) or TSLevels.is_vine_level(n):
			ties_kept = ties_kept and main <= 1
		else:
			ties_kept = ties_kept and main == 1
	_check("an Extreme level's turn moves to the level before, and it plays tie-downs", moved)
	_check("from level 50 every other level (not explosives, a debut or a boss) has one of tie-downs, vines, padlocks or prisms", ties_kept)
	var counts := {}
	for n in range(50, 400):
		var tr := TSLevels.rules_for_level(n)
		var tier := TSLevels.difficulty_for_level(n)
		if not tr.has("ties") or counts.has(tier):
			continue
		var tied := TSBoard.new()
		tied.generate(TSLevels.seed_for_level(n), tr)
		counts[tier] = tied.ties.size() == int(TSLevels.TIE_COUNT_MAIN[tier])
	_check("from level 50 the eggs get their tie-downs, up to five on Extreme (%s)" % [counts], counts.size() == 4 and not counts.values().has(false) and int(TSLevels.TIE_COUNT_MAIN.max()) == 5)
	var never := true
	for n in range(1, 700):
		if TSLevels.is_explosive(n) and (TSLevels.difficulty_for_level(n) == TSLevels.DIFF_EXTREME or TSLevels.is_debut(n)):
			never = false
	_check("never an Extreme level or a blocker's first egg", never and not TSLevels.is_explosive(70) and not TSLevels.is_explosive(50) and not TSLevels.is_explosive(250))
	_check("never a challenge", int(TSLevels.challenge_rules(40)["seed_group_max"]) != TSLevels.EXPLOSIVE_GROUP and TSLevels.challenge_rules(40).get("shell_depth", 3) == 3)
	var r := TSLevels.rules_for_level(30)
	var egg := TSBoard.new()
	egg.generate(TSLevels.seed_for_level(30), r)
	var kinds := {}
	for id in egg.plate_kind:
		if not TSBoard.is_obstacle(int(egg.plate_kind[id])):
			kinds[int(egg.plate_kind[id])] = true
	_check("an explosives level is %d deep in %d colours, with no other blockers or landscape" % [TSLevels.EXPLOSIVE_DEPTH, TSLevels.EXPLOSIVE_COLOURS], egg.shell_depth == TSLevels.EXPLOSIVE_DEPTH and kinds.size() == TSLevels.EXPLOSIVE_COLOURS and r["pieces"].size() == TSLevels.EXPLOSIVE_COLOURS \
		and egg.ties.is_empty() and egg.charged.is_empty() and not r.has("terrain") and TSLevels.baked_board(20).is_empty())
	_check("the next explosives level has other colours", TSLevels.explosive_colours(30) != TSLevels.explosive_colours(40))
	var both := -1
	for n in range(TSLevels.BLAST_FROM_LEVEL, 700):
		if TSLevels.is_explosive(n) and TSLevels.has_blasts(n):
			both = n
			break
	_check("one that falls on a bombs level has bombs too (level %d)" % both, both > 0 and TSLevels.rules_for_level(both).has("charges"))
	var plain := TSBoard.new()
	plain.generate(TSLevels.seed_for_level(31), TSLevels.rules_for_level(31))
	_check("other eggs have no bombs and three layers", plain.charged.is_empty() and plain.shell_depth == 3)


# Fog levels and vine levels: most of the egg under fog with a clearing in
# front, or half of it wrapped in vines, and no other blocker.
func _test_covered() -> void:
	var ok := {"fog": true, "clearing": true, "vines": true, "alone": true, "tracks": true}
	for k in 8:
		var n := TSLevels.FOG_LEVEL_FROM + TSLevels.COVER_EVERY * k
		var e := TSBoard.new()
		e.generate(TSLevels.seed_for_level(n), TSLevels.rules_for_level(n))
		ok["fog"] = ok["fog"] and e.fog.size() == roundi(TSLevels.FOG_LEVEL_COVER * TSBoard.COLS * TSBoard.ROWS)
		ok["clearing"] = ok["clearing"] and not e.fog.has(Vector2i(0, TSBoard.ROWS / 2)) and not e.fog.has(Vector2i(TSBoard.COLS - 1, TSBoard.ROWS / 2 - 1))
		ok["alone"] = ok["alone"] and e.vined.is_empty() and e.ties.is_empty() and e.geodes.is_empty() and e.locked.is_empty() and e.prisms.is_empty() and e.charged.is_empty()
		var m := TSLevels.VINE_LEVEL_FROM + TSLevels.COVER_EVERY * k
		var v := TSBoard.new()
		v.generate(TSLevels.seed_for_level(m), TSLevels.rules_for_level(m))
		var wrapped := 0
		for c in TSBoard.COLS:
			for r in TSBoard.ROWS:
				if v.vined.has(v.top_piece(c, r)):
					wrapped += 1
		var share := float(wrapped) / (TSBoard.COLS * TSBoard.ROWS)
		ok["vines"] = ok["vines"] and share >= 0.5 and share < 0.54
		ok["alone"] = ok["alone"] and v.fog.is_empty() and v.ties.is_empty() and v.geodes.is_empty() and v.locked.is_empty() and v.prisms.is_empty() and v.charged.is_empty()
		ok["tracks"] = ok["tracks"] and not TSLevels.is_explosive(n) and not TSLevels.is_explosive(m) and not TSLevels.is_debut(n) and not TSLevels.is_debut(m)
	_check("a fog level starts with 80% of the egg under fog", ok["fog"])
	_check("with a clearing in front", ok["clearing"])
	_check("a vine level starts with half the egg in vines", ok["vines"])
	_check("and neither has another blocker", ok["alone"] and ok["tracks"])
	var b := _empty_board()
	_flat(b, 4, 5)
	b.fog[Vector2i(4, 5)] = 0
	_check("a drop beside the fog that might match is blind, one away from it isn't", b.blind(TSBoard.SHAPES[FLAT]["offsets"], Vector2i(2, 5), FLAT, 0) == b.could_match(TSBoard.SHAPES[FLAT]["offsets"], Vector2i(2, 5), FLAT, 0) and not b.blind(TSBoard.SHAPES[FLAT]["offsets"], Vector2i(12, 1), FLAT, 0))


# Fog: hides colours; a pop beside a fogged cell clears it, a bomb clears the
# whole cloud.
func _test_fog() -> void:
	var flat_shape: Array = TSBoard.SHAPES[FLAT]["offsets"]
	var b := _empty_board()
	_flat(b, 0, 5)
	_flat(b, 4, 5)
	_upright(b, 9, 2)
	for c in [Vector2i(8, 5), Vector2i(9, 5), Vector2i(8, 6), Vector2i(9, 6)]:
		b.fog[c] = 0
	var bombed := b.clone()
	var res := b.place_and_resolve(flat_shape, Vector2i(2, 5), FLAT)
	var cleared := 0
	for e in res["fx"]:
		if (e as Array).size() > 5 and str(e[5]) == "fog":
			cleared += 1
	_check("a pop beside fog blows away only the cells next to it", int(res["chain"]) == 1 and not b.fog.has(Vector2i(8, 5)) and b.fog.has(Vector2i(9, 6)) and cleared >= 1)
	bombed.detonate(Vector2i(9, 5), 0)   # the upright under the cloud
	_check("a bomb that touches a cloud clears all of it", bombed.fog.is_empty())
	var back := TSBoard.new()
	back.load_dict(b.to_dict())
	_check("fog survives saving and copying", back.fog == b.fog and b.clone().fog == b.fog)

	_test_fog_aim()

	# A drop onto a cloud: that part blows away and the piece stays in view.
	b = _empty_board()
	_flat(b, 0, 2)
	for c in [Vector2i(0, 3), Vector2i(1, 3), Vector2i(0, 4), Vector2i(1, 4)]:
		b.fog[c] = 0
	var onto := b.place_and_resolve(TSBoard.SHAPES[UP]["offsets"], Vector2i(0, 3), UP)
	var dropped := b.top_piece(0, 3)
	var wisps := (onto["fx"] as Array).filter(func(e: Array) -> bool: return e.size() > 5 and str(e[5]) == "fog")
	_check("a piece dropped onto fog blows away the cells it covers, and only those", int(onto["chain"]) == 0 and not b.fog.has(Vector2i(0, 3)) and not b.fog.has(Vector2i(0, 4)) and b.fog.has(Vector2i(1, 3)) and b.fog.has(Vector2i(1, 4)))
	_check("with a wisp from each, and the piece in plain view", wisps.size() == 2 and dropped != TSBoard.HOLE and not b.hidden_by_fog(dropped))

	var lvl := TSLevels.FOG_FROM_LEVEL
	_check("fog arrives at level %d and comes every third level, a breather first" % lvl, TSLevels.rules_for_level(lvl).has("fog") and not TSLevels.rules_for_level(lvl - 3).has("fog") and TSLevels.rules_for_level(lvl + 3).has("fog") and TSLevels.difficulty_for_level(lvl) <= 1)
	var ball := TSBoard.new()
	var r := TSLevels.rules_for_level(lvl + 3)
	ball.generate(TSLevels.seed_for_level(lvl + 3), r)
	var key_ok := ball.key_piece == TSBoard.HOLE or not (ball.plate_cols[ball.key_piece] as Array).any(func(c) -> bool: return ball.fog.has(c))
	_check("a generated egg gets its clouds (2x2 each), never over the key", ball.fog.size() == int(r["fog"]) * 4 and key_ok)


## The Shell Keeper (TSLevels.is_boss, TSBoard.boss_turn): level 11 is its
## lesson, the one boss level on the track (easy: less health, more pieces);
## after it the Keeper comes back in boss fights between levels -- after 38,
## then every 25, always at night and never on a challenge's slot -- an Extreme egg, tougher
## every fourth fight, which must be beaten to go on. Its egg has its weak spots showing and its health; a pop beside
## a spot hits it (a bomb twice as hard) and the spot stays; it acts every
## BOSS_EVERY drops, rubble then a hop, and angry every BOSS_RAGE_EVERY with a
## vine; it saves, loads and clones; beaten, the egg is won and it acts no
## more; a slide stops at a spot.
func _test_boss() -> void:
	var on_track := []
	for n in range(1, 401):
		if TSLevels.is_boss(n):
			on_track.append(n)
	_check("level 11 is the one boss level on the track, and nothing else", on_track == [11] and not TSLevels.is_explosive(11) and not TSLevels.has_ties(11) and not TSLevels.has_geodes(11))
	_check("the lesson is easy: a Beginner egg, less health, more pieces, and not the baked ball", TSLevels.difficulty_for_level(11) == 0 and int(TSLevels.rules_for_level(11)["boss_hp"]) == TSLevels.BOSS_LESSON_HP and TSLevels.BOSS_LESSON_HP < TSLevels.BOSS_FIGHT_HP + 1 and TSLevels.piece_budget(11) == TSLevels.BOSS_LESSON_PIECES and TSLevels.baked_board(11).is_empty())
	var slots := []
	var clash := false
	for n in range(1, 200):
		if TSLevels.is_boss_fight_slot(n):
			slots.append(n)
			clash = clash or TSLevels.is_challenge_slot(n)
	_check("boss fights come after levels 38, 63, 88... never where a challenge is", slots.slice(0, 5) == [38, 63, 88, 113, 138] and not clash and TSLevels.boss_fight_slot_at(37) == -1 and TSLevels.boss_fight_slot_at(70) == 63)
	var fight := TSLevels.boss_fight_rules(38)
	_check("a boss fight is a plain Extreme egg with the Keeper, tougher every fourth fight up to a cap", TSLevels.BOSS_FIGHT_TIER == TSLevels.DIFF_EXTREME and int(fight["boss_hp"]) == TSLevels.BOSS_FIGHT_HP and int(TSLevels.boss_fight_rules(113)["boss_hp"]) == TSLevels.BOSS_FIGHT_HP and int(TSLevels.boss_fight_rules(138)["boss_hp"]) == TSLevels.BOSS_FIGHT_HP + 1 and int(TSLevels.boss_fight_rules(2000)["boss_hp"]) == TSLevels.BOSS_FIGHT_HP_MAX and not fight.has("ties") and not fight.has("geodes") and not fight.has("vines"))
	var saved_last := TSProfile.last_level
	var saved_done := TSProfile.boss_done_through
	TSProfile.last_level = 39
	TSProfile.boss_done_through = 0
	var due := TSProfile.boss_due()
	TSProfile.boss_done_through = 38
	_check("one is due once its level is beaten, and stays due till it's won", due == 38 and TSProfile.boss_due() == -1)
	TSProfile.last_level = saved_last
	TSProfile.boss_done_through = saved_done
	var b := TSBoard.new()
	b.generate(TSLevels.seed_for_level(11), TSLevels.rules_for_level(11))
	var showing: bool = b.boss_spots.size() == TSLevels.BOSS_SPOTS
	for id in b.boss_spots:
		var v: Vector2i = b.plate_cols[id][0]
		showing = showing and b.top_piece(v.x, v.y) == id
	_check("the Keeper's weak spots all show on the shell", showing)
	var hp := TSLevels.BOSS_LESSON_HP
	_check("it starts at full health, the egg not won and no match ready-made", b.boss_hp == hp and b.boss_max == hp and not b.has_escape(3) and b.largest_group() < TSBoard.MIN_MATCH)
	var spot: int = b.boss_spots.keys()[0]
	var fx: Array = []
	b._destroy({spot: true}, 1, fx)
	var one: bool = b.boss_hp == hp - 1 and b.plate_kind.has(spot) and fx.size() == 1 and fx[0][5] == "boss"
	b._blast = true
	b._destroy({spot: true}, 1, fx)
	b._blast = false
	_check("a hit on a weak spot costs the Keeper 1 health (a bomb 2), and the spot stays", one and b.boss_hp == hp - 3)
	var acts := []
	for k in TSBoard.BOSS_EVERY * 2:
		var a := b.boss_turn()
		if not a.is_empty():
			acts.append(a["act"])
	_check("it acts every %d drops, rubble then a hop, keeping its weak spots" % TSBoard.BOSS_EVERY, acts == ["rubble", "hop"] and b.boss_spots.size() == TSLevels.BOSS_SPOTS)
	b.boss_hp = hp / 2
	b.boss_clock = 0
	var angry := {}
	for k in TSBoard.BOSS_RAGE_EVERY:
		angry = b.boss_turn()
	_check("angry (half health), it acts every %d drops and wraps a piece in a vine" % TSBoard.BOSS_RAGE_EVERY, angry.has("vine") and b.vined.has(int(angry["vine"])))
	var c := TSBoard.new()
	c.load_dict(b.to_dict())
	var k2 := b.clone()
	_check("the Keeper saves, loads and clones", c.boss_hp == b.boss_hp and c.boss_max == b.boss_max and c.boss_spots == b.boss_spots and k2.boss_hp == b.boss_hp and k2.boss_spots == b.boss_spots)
	# A slide into a weak spot is stopped, as by armour.
	var stops := true
	for id in b.boss_spots:
		var v: Vector2i = b.plate_cols[id][0]
		for dir in TSBoard.DIRS:
			var dv: Vector2i = dir
			var n := b.top_piece(v.x - dv.x, v.y - dv.y)
			if n != TSBoard.HOLE and b.depth_of(n) == b.depth_of(id) and b.slide_preview(n, dv) > 0:
				stops = false
	_check("a slide can't smash a weak spot", stops)
	b.boss_hp = 0
	_check("beaten, the egg is won (hole or no hole) and the Keeper acts no more", b.has_escape(3) and b.boss_turn().is_empty())
	var blocks := b.count_blocks()
	var burst := b.shatter()
	_check("beaten, its whole shell bursts apart (every block in the fx) and the egg is empty", burst.size() == blocks and b.count_blocks() == 0 and b.plate_kind.is_empty() and b.boss_spots.is_empty())
	var hole := TSBoard.new()
	hole.generate(TSLevels.boss_fight_seed(38), TSLevels.boss_fight_rules(38))
	for col in TSBoard.COLS:
		for row in TSBoard.ROWS:
			(hole.cells[col][row] as Array).clear()
	_check("on a boss level a hole alone never wins: only beating the Keeper", hole.has_escape_hole(3) and not hole.has_escape(3))
