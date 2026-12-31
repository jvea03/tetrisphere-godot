# Headless balance check. Part 1 plays generated balls at each of the five
# difficulty tiers; part 2 plays the level journey itself -- levels 1-70, the
# baked 1-50 and the generated loop after -- to show the win rate climbing
# and dipping the way Duckdoku's difficulty curve does. Two bots: a careful
# one that looks at 40 spots a drop, and a casual one that looks at 8 (a
# player who does not study the aim readout). A loss is running out of the
# three hearts, with no paid rescue. Run with:
#   Godot.exe --headless --path . --script res://tests/sim.gd
extends SceneTree

const TIER_TRIALS := 40
const JOURNEY_TRIALS := 12
const JOURNEY_LEVELS := 70
const TURN_CAP := 250
const CAREFUL := 40
const CASUAL := 8
const LIVES := 3
## The share of a level's wins its piece budget may cost (`-- budget`): the
## counter adds a little pressure without moving a level's difficulty.
const BUDGET_GIVE := 0.03


func _initialize() -> void:
	# `-- probe 16,23 8 24`: for each level, the casual bot's win rate, drops a
	# win takes and hearts lost a play on its
	# egg from each of the next 8 seeds (shift 0 is its own), over 24 plays --
	# to pick TSLevels.SEED_SHIFT for a level that plays as a wall.
	var args := OS.get_cmdline_user_args()
	if args.size() >= 3 and args[0] == "probe":
		var levels: Array = []
		for s in args[1].split(","):
			levels.append(int(s))
		_probe(levels, int(args[2]), int(args[3]) if args.size() > 3 else 24)
		quit()
		return
	# `-- bossprobe 38,63 6 40`: those fights on each of their first 6 eggs, to pick TSLevels.BOSS_FIGHT_SHIFT.
	if args.size() >= 4 and args[0] == "bossprobe":
		for after_s in args[1].split(",", false):
			var after := int(after_s)
			var rules := TSLevels.boss_fight_rules(after)
			for shift in int(args[2]):
				var wins := 0
				for t in int(args[3]):
					var egg := TSBoard.new()
					egg.generate(TSLevels.boss_fight_seed(after, shift), rules)
					var rng := RandomNumberGenerator.new()
					rng.seed = after * 7919 + t
					if bool(_play(egg, TSLevels.BOSS_FIGHT_TIER, rules, rng, CASUAL, TSLevels.BOSS_PIECES)["win"]):
						wins += 1
				print("BOSSPROBE %d egg %d: %d%%" % [after, shift, roundi(100.0 * wins / int(args[3]))])
		quit()
		return
	# `-- boss 100 8,10,12 4 40 0`: the Shell Keeper's level with each health
	# (and that many weak spots), played 40 times by the casual bot with a
	# piece budget (0: none) -- win rate, drops a win takes, and the health it
	# had left when the bot lost.
	# `-- bossfight 25,45,65 40 [pieces] [health]`: the boss fights after those
	# levels as they ship (TSLevels.boss_fight_rules, BOSS_PIECES), each played
	# 40 times by the casual bot -- or with that piece budget and health.
	if args.size() >= 2 and args[0] == "bossfight":
		for after_s in args[1].split(","):
			var after := int(after_s)
			var rules := TSLevels.boss_fight_rules(after)
			if args.size() > 4:
				rules["boss_hp"] = int(args[4])
			var trials := int(args[2]) if args.size() > 2 else 40
			var wins := 0
			var drops := 0
			for t in trials:
				var egg := TSBoard.new()
				egg.generate(TSLevels.boss_fight_seed(after), rules)
				var rng := RandomNumberGenerator.new()
				rng.seed = after * 7919 + t
				var r := _play(egg, TSLevels.BOSS_FIGHT_TIER, rules, rng, CASUAL, int(args[3]) if args.size() > 3 else TSLevels.BOSS_PIECES)
				if bool(r["win"]):
					wins += 1
					drops += int(r["drops"])
			print("BOSS FIGHT after %d (hp %d): won %d%%, %.1f drops a win" % [after, int(rules["boss_hp"]), roundi(100.0 * wins / trials), float(drops) / maxi(wins, 1)])
		quit()
		return
	if args.size() >= 4 and args[0] == "boss":
		var lvl := int(args[1])
		for hp_s in args[2].split(","):
			var rules := TSLevels.rules_for_level(lvl)
			rules["boss_hp"] = int(hp_s)
			rules["boss_spots"] = int(args[3])
			var trials := int(args[4]) if args.size() > 4 else 40
			var budget := int(args[5]) if args.size() > 5 else 0
			var wins := 0
			var drops := 0
			var hp_left := 0
			for t in trials:
				var egg := TSBoard.new()
				egg.generate(TSLevels.seed_for_level(lvl), rules)
				var rng := RandomNumberGenerator.new()
				rng.seed = lvl * 7919 + t
				var r := _play(egg, TSLevels.difficulty_for_level(lvl), rules, rng, CASUAL, budget)
				if bool(r["win"]):
					wins += 1
					drops += int(r["drops"])
				else:
					hp_left += egg.boss_hp
			print("BOSS hp %s spots %s budget %d: won %d%%, %.1f drops a win, %.1f health left on a loss" % [hp_s, args[3], budget, roundi(100.0 * wins / trials), float(drops) / maxi(wins, 1), float(hp_left) / maxi(trials - wins, 1)])
		quit()
		return
	# `-- journey 1 30 40`: levels 1-30 as shipped (their baked or seeded
	# eggs), each played 40 times by the casual bot -- the early curve, with
	# less noise than the full run's 12 plays a level.
	if args.size() >= 3 and args[0] == "journey":
		var line := ""
		for lvl in range(int(args[1]), int(args[2]) + 1):
			line += "%2d %s %3d%%    " % [lvl, "BIHXE"[TSLevels.difficulty_for_level(lvl)], roundi(100.0 * _level(lvl, CASUAL, int(args[3]) if args.size() > 3 else 40))]
			if lvl % 5 == 0:
				print(line)
				line = ""
		if line != "":
			print(line)
		quit()
		return
	# `-- early 1 10 40`: levels A to B in detail, for both bots -- win rate,
	# drops a win takes, hearts lost -- the first-session view.
	if args.size() >= 3 and args[0] == "early":
		print("lvl tier | careful: won drops hearts | casual: won drops hearts")
		for lvl in range(int(args[1]), int(args[2]) + 1):
			var row := "%3d  %s   |" % [lvl, "BIHXE"[TSLevels.difficulty_for_level(lvl)]]
			for bot in [CAREFUL, CASUAL]:
				var wins := 0
				var drops := 0
				var lost := 0
				var n := int(args[3]) if args.size() > 3 else 40
				for i in n:
					var board := TSBoard.new()
					var baked := TSLevels.baked_board(lvl)
					if baked.is_empty():
						board.generate(TSLevels.seed_for_level(lvl), TSLevels.rules_for_level(lvl))
					else:
						board.load_dict(baked)
						board.place_bugs(int(TSLevels.rules_for_level(lvl).get("bugs", 0)), TSLevels.seed_for_level(lvl))
						board.place_pig(TSLevels.has_pig(lvl), TSLevels.seed_for_level(lvl) + int(TSLevels.rules_for_level(lvl).get("pig_shift", 0)))
					board.shape_terrain(str(TSLevels.rules_for_level(lvl).get("terrain", "")), TSLevels.seed_for_level(lvl), float(TSLevels.rules_for_level(lvl).get("terrain_low", TSBoard.TERRAIN_MAX_LOW)))
					var rng := RandomNumberGenerator.new()
					rng.seed = lvl * 7919 + i
					var r := _play(board, TSLevels.difficulty_for_level(lvl), TSLevels.rules_for_level(lvl), rng, bot)
					if bool(r["win"]):
						wins += 1
						drops += int(r["drops"])
					lost += int(r["lost"])
				row += "  %4d%%  %5.1f  %4.2f      |" % [roundi(100.0 * wins / n), float(drops) / maxi(wins, 1), float(lost) / n]
			print(row)
		quit()
		return
	# `-- budget 1 70 100`: the piece budget for each of levels 1-70 that keeps
	# its difficulty -- the casual bot plays it 100 times without one, and the
	# budget is the fewest pieces that still win all but BUDGET_GIVE of those
	# wins (see _budget_outcome) -- with the drops its wins take (median, 90th
	# percentile, most). For TSLevels.PIECE_BUDGET.
	if args.size() >= 3 and args[0] == "budget":
		# `-- budget 44,53,66 - 100`: just those levels.
		var wanted: Array = range(int(args[1]), int(args[2]) + 1)
		if args[1].contains(","):
			wanted = Array(args[1].split(",", false)).map(func(s: String) -> int: return int(s))
		for lvl: int in wanted:
			var n := int(args[3]) if args.size() > 3 else 100
			var plays: Array = []
			var win_drops: Array = []
			for i in n:
				var board := TSBoard.new()
				var baked := TSLevels.baked_board(lvl)
				if baked.is_empty():
					board.generate(TSLevels.seed_for_level(lvl), TSLevels.rules_for_level(lvl))
				else:
					board.load_dict(baked)
					board.place_bugs(int(TSLevels.rules_for_level(lvl).get("bugs", 0)), TSLevels.seed_for_level(lvl))
					board.place_pig(TSLevels.has_pig(lvl), TSLevels.seed_for_level(lvl) + int(TSLevels.rules_for_level(lvl).get("pig_shift", 0)))
				board.shape_terrain(str(TSLevels.rules_for_level(lvl).get("terrain", "")), TSLevels.seed_for_level(lvl), float(TSLevels.rules_for_level(lvl).get("terrain_low", TSBoard.TERRAIN_MAX_LOW)))
				var rng := RandomNumberGenerator.new()
				rng.seed = lvl * 7919 + i
				var r := _play(board, TSLevels.difficulty_for_level(lvl), TSLevels.rules_for_level(lvl), rng, CASUAL)
				plays.append(r)
				if bool(r["win"]):
					win_drops.append(int(r["drops"]))
			win_drops.sort()
			var base := win_drops.size()
			var give := floori(BUDGET_GIVE * base)   # a level with few wins keeps them all
			var budget := TURN_CAP
			var kept := base
			for b in range(1, TURN_CAP + 1):
				var w := 0
				for r in plays:
					if _budget_outcome(r, b):
						w += 1
				if w >= base - give:
					budget = b
					kept = w
					break
			var at := func(q: float) -> int:
				return int(win_drops[mini(int(q * win_drops.size()), win_drops.size() - 1)]) if not win_drops.is_empty() else 0
			print("BUDGET %3d %s  base %3d%%  budget %3d  kept %3d%%  drops med %3d p90 %3d max %3d" % [lvl, "BIHXE"[TSLevels.difficulty_for_level(lvl)],
				roundi(100.0 * base / n), budget, roundi(100.0 * kept / n), at.call(0.5), at.call(0.9), at.call(0.999)])
		quit()
		return
	# `-- budgetcheck 1 70 100`: each level played 100 times by the casual bot
	# without a piece budget and with its own (TSLevels.piece_budget), on the
	# same eggs and deals -- the win rate the counter costs, played for real.
	if args.size() >= 3 and args[0] == "budgetcheck":
		var n := int(args[3]) if args.size() > 3 else 100
		var sum_free := 0
		var sum_kept := 0
		for lvl in range(int(args[1]), int(args[2]) + 1):
			var wins := [0, 0]
			for with_budget in [false, true]:
				for i in n:
					var board := TSBoard.new()
					var baked := TSLevels.baked_board(lvl)
					if baked.is_empty():
						board.generate(TSLevels.seed_for_level(lvl), TSLevels.rules_for_level(lvl))
					else:
						board.load_dict(baked)
						board.place_bugs(int(TSLevels.rules_for_level(lvl).get("bugs", 0)), TSLevels.seed_for_level(lvl))
						board.place_pig(TSLevels.has_pig(lvl), TSLevels.seed_for_level(lvl) + int(TSLevels.rules_for_level(lvl).get("pig_shift", 0)))
					board.shape_terrain(str(TSLevels.rules_for_level(lvl).get("terrain", "")), TSLevels.seed_for_level(lvl), float(TSLevels.rules_for_level(lvl).get("terrain_low", TSBoard.TERRAIN_MAX_LOW)))
					var rng := RandomNumberGenerator.new()
					rng.seed = lvl * 7919 + i
					var r := _play(board, TSLevels.difficulty_for_level(lvl), TSLevels.rules_for_level(lvl), rng, CASUAL,
						TSLevels.piece_budget(lvl) if with_budget else 0)
					if bool(r["win"]):
						wins[1 if with_budget else 0] += 1
			sum_free += wins[0]
			sum_kept += wins[1]
			print("CHECK %3d %s  budget %3d  without %3d%%  with %3d%%" % [lvl, "BIHXE"[TSLevels.difficulty_for_level(lvl)], TSLevels.piece_budget(lvl),
				roundi(100.0 * wins[0] / n), roundi(100.0 * wins[1] / n)])
		print("CHECK all  without %d wins  with %d wins" % [sum_free, sum_kept])
		quit()
		return
	# `-- stars 7 70 20`: Battle Pass stars a level's win pays (hearts left, +2
	# for a first try) when it is played until won, as a player would -- for
	# both bots, with the attempts it takes. The pass's pace (TSProfile
	# BATTLE_PASS_*) follows from stars per win and wins per day.
	if args.size() >= 3 and args[0] == "stars":
		var n := int(args[3]) if args.size() > 3 else 20
		for bot in [CAREFUL, CASUAL]:
			var stars := 0
			var attempts := 0
			var levels := 0
			for lvl in range(int(args[1]), int(args[2]) + 1):
				for i in n:
					for attempt in range(1, 11):
						var board := TSBoard.new()
						var baked := TSLevels.baked_board(lvl)
						if baked.is_empty():
							board.generate(TSLevels.seed_for_level(lvl), TSLevels.rules_for_level(lvl))
						else:
							board.load_dict(baked)
							board.place_bugs(int(TSLevels.rules_for_level(lvl).get("bugs", 0)), TSLevels.seed_for_level(lvl))
							board.place_pig(TSLevels.has_pig(lvl), TSLevels.seed_for_level(lvl) + int(TSLevels.rules_for_level(lvl).get("pig_shift", 0)))
						board.shape_terrain(str(TSLevels.rules_for_level(lvl).get("terrain", "")), TSLevels.seed_for_level(lvl), float(TSLevels.rules_for_level(lvl).get("terrain_low", TSBoard.TERRAIN_MAX_LOW)))
						var rng := RandomNumberGenerator.new()
						rng.seed = lvl * 7919 + i * 31 + attempt
						var r := _play(board, TSLevels.difficulty_for_level(lvl), TSLevels.rules_for_level(lvl), rng, bot, TSLevels.piece_budget(lvl))
						attempts += 1
						if bool(r["win"]):
							stars += maxi(LIVES - int(r["lost"]), 0) + (2 if attempt == 1 else 0)
							break
					levels += 1
			print("STARS %s bot, levels %s-%s: %.2f stars a level won, %.2f attempts a level" % ["careful" if bot == CAREFUL else "casual", args[1], args[2], float(stars) / levels, float(attempts) / levels])
		quit()
		return
	# `-- challenge 6 40`: the first 6 challenge levels (TSLevels.challenge_rules),
	# each played 40 times by both bots -- win rate and the drops a win takes
	# (against the clock: a player drops every few seconds).
	if args.size() >= 2 and args[0] == "challenge":
		print("after | careful: won drops hearts | casual: won drops hearts")
		var slots := [TSLevels.CHALLENGE_TUTORIAL_AFTER]
		for k in int(args[1]):
			slots.append(TSLevels.CHALLENGE_FIRST_AFTER + k * TSLevels.CHALLENGE_EVERY)
		for after in slots:
			var rules := TSLevels.challenge_rules(after)
			var row := "%5d |" % after
			for bot in [CAREFUL, CASUAL]:
				var wins := 0
				var drops := 0
				var lost := 0
				var n := int(args[2]) if args.size() > 2 else 40
				var egg := TSBoard.new()
				egg.generate(TSLevels.challenge_seed(after), rules)
				egg.shape_terrain(str(rules.get("terrain", "")), TSLevels.challenge_seed(after), float(rules.get("terrain_low", TSBoard.TERRAIN_MAX_LOW)))
				for i in n:
					var rng := RandomNumberGenerator.new()
					rng.seed = after * 7919 + i
					var r := _play(egg.clone(), TSLevels.challenge_tier(after), rules, rng, bot)
					lost += int(r["lost"])
					if bool(r["win"]):
						wins += 1
						drops += int(r["drops"])
				row += "  %4d%%  %5.1f  %4.2f      |" % [roundi(100.0 * wins / n), float(drops) / maxi(wins, 1), float(lost) / n]
			print(row)
		quit()
		return
	# `-- challengebudget 12 100`: the piece budget (as `-- budget`) for the
	# tutorial challenge and the first 12 others, from the casual bot's plays
	# without a clock. For TSLevels.CHALLENGE_PIECES.
	if args.size() >= 2 and args[0] == "challengebudget":
		var slots := [TSLevels.CHALLENGE_TUTORIAL_AFTER]
		for k in int(args[1]):
			slots.append(TSLevels.CHALLENGE_FIRST_AFTER + k * TSLevels.CHALLENGE_EVERY)
		var n := int(args[2]) if args.size() > 2 else 100
		for after in slots:
			var rules := TSLevels.challenge_rules(after)
			var egg := TSBoard.new()
			egg.generate(TSLevels.challenge_seed(after), rules)
			egg.shape_terrain(str(rules.get("terrain", "")), TSLevels.challenge_seed(after), float(rules.get("terrain_low", TSBoard.TERRAIN_MAX_LOW)))
			var plays: Array = []
			var win_drops: Array = []
			for i in n:
				var rng := RandomNumberGenerator.new()
				rng.seed = after * 7919 + i
				var r := _play(egg.clone(), TSLevels.challenge_tier(after), rules, rng, CASUAL)
				plays.append(r)
				if bool(r["win"]):
					win_drops.append(int(r["drops"]))
			win_drops.sort()
			var base := win_drops.size()
			var give := floori(BUDGET_GIVE * base)
			var budget := TURN_CAP
			for b in range(1, TURN_CAP + 1):
				var w := 0
				for r in plays:
					if _budget_outcome(r, b):
						w += 1
				if w >= base - give:
					budget = b
					break
			var med := int(win_drops[win_drops.size() / 2]) if base > 0 else 0
			var p90 := int(win_drops[mini(int(0.9 * base), base - 1)]) if base > 0 else 0
			print("CBUDGET %4d  base %3d%%  budget %3d  drops med %3d p90 %3d  pieces %s" % [after, roundi(100.0 * base / n), budget, med, p90, rules["pieces"]])
		quit()
		return
	# `-- terrain 130,190 120,200 30 0.1`: the casual bot's win rate on these
	# levels and the challenges after these, smooth and with their landscape
	# (TSLevels.terrain_for_level / challenge_terrain), over 30 plays; the last
	# sets TSLevels.TERRAIN_GENTLE_LOW, the ramped ones' cap.
	if args.size() >= 3 and args[0] == "terrain":
		var n := int(args[3]) if args.size() > 3 else 30
		if args.size() > 4:
			TSLevels.TERRAIN_GENTLE_LOW = float(args[4])
		for lvl in _ints(args[1]):
			var rates: Array = []
			for smooth in [true, false]:
				TSLevels.smooth_only = smooth
				rates.append(_level(lvl, CASUAL, n))
			TSLevels.smooth_only = false
			print("TERRAIN level %3d %-9s smooth %3d%%  terrain %3d%%" % [lvl, TSLevels.terrain_for_level(lvl), roundi(100.0 * rates[0]), roundi(100.0 * rates[1])])
		for after in _ints(args[2]):
			var rates: Array = []
			for smooth in [true, false]:
				TSLevels.smooth_only = smooth
				var rules := TSLevels.challenge_rules(after)
				var egg := TSBoard.new()
				egg.generate(TSLevels.challenge_seed(after), rules)
				egg.shape_terrain(str(rules.get("terrain", "")), TSLevels.challenge_seed(after), float(rules.get("terrain_low", TSBoard.TERRAIN_MAX_LOW)))
				var wins := 0
				for i in n:
					var rng := RandomNumberGenerator.new()
					rng.seed = after * 7919 + i
					if bool(_play(egg.clone(), TSLevels.challenge_tier(after), rules, rng, CASUAL)["win"]):
						wins += 1
				rates.append(float(wins) / n)
			TSLevels.smooth_only = false
			print("TERRAIN challenge after %3d %-9s smooth %3d%%  terrain %3d%%" % [after, TSLevels.challenge_terrain(after), roundi(100.0 * rates[0]), roundi(100.0 * rates[1])])
		quit()
		return
	# `-- bugs 34,38,42 100`: the casual bot's win rate on these levels without
	# their ladybugs and with them (TSLevels.has_bugs), on the same eggs and
	# deals, each with the level's piece budget.
	if args.size() >= 2 and args[0] == "bugs":
		var n := int(args[2]) if args.size() > 2 else 60
		for lvl in _ints(args[1]):
			if not TSLevels.has_bugs(lvl):
				continue
			TSLevels.bugs_off = true
			var without := _level(lvl, CASUAL, n, TSLevels.piece_budget(lvl))
			TSLevels.bugs_off = false
			print("BUGS %3d %s  without %3d%%  with %3d%%" % [lvl, "BIHXE"[TSLevels.difficulty_for_level(lvl)], roundi(100.0 * without), roundi(100.0 * _level(lvl, CASUAL, n, TSLevels.piece_budget(lvl)))])
		quit()
		return
	# `-- twins 56,64 100`: the same for the Sleepy Twins (TSLevels.has_twins).
	if args.size() >= 2 and args[0] == "twins":
		var n := int(args[2]) if args.size() > 2 else 60
		TSLevels.twins_from = ""
		for lvl in _ints(args[1]):
			TSLevels.twins_from = ""
			if not TSLevels.has_twins(lvl):
				continue
			var with := _level(lvl, CASUAL, n, TSLevels.piece_budget(lvl))
			TSLevels.twins_from = "never"
			print("TWINS %3d %s  without %3d%%  with %3d%%" % [lvl, "BIHXE"[TSLevels.difficulty_for_level(lvl)], roundi(100.0 * _level(lvl, CASUAL, n, TSLevels.piece_budget(lvl))), roundi(100.0 * with)])
		quit()
		return
	# `-- twinpick 56,64 40`: the win rate without the twins, then with them in
	# each of five places, for picking TSLevels.TWIN_SHIFT.
	if args.size() >= 2 and args[0] == "twinpick":
		var n := int(args[2]) if args.size() > 2 else 40
		for lvl in _ints(args[1]):
			TSLevels.twins_from = ""
			if not TSLevels.has_twins(lvl):
				continue
			var rates: Array = []
			for k in 5:
				TSLevels.twin_try = k
				rates.append(roundi(100.0 * _level(lvl, CASUAL, n, TSLevels.piece_budget(lvl))))
			TSLevels.twin_try = -1
			TSLevels.twins_from = "never"
			print("PICK %d %d %s" % [lvl, roundi(100.0 * _level(lvl, CASUAL, n, TSLevels.piece_budget(lvl))), " ".join(rates)])
		quit()
		return
	# `-- pigpick 27,33 40`: the same for the Piggy Bank (TSLevels.PIG_SHIFT).
	if args.size() >= 2 and args[0] == "pigpick":
		var n := int(args[2]) if args.size() > 2 else 40
		TSLevels.twins_from = ""
		for lvl in _ints(args[1]):
			TSLevels.pigs_from = ""
			if not TSLevels.has_pig(lvl):
				continue
			var rates: Array = []
			for k in 5:
				TSLevels.pig_try = k
				rates.append(roundi(100.0 * _level(lvl, CASUAL, n, TSLevels.piece_budget(lvl))))
			TSLevels.pig_try = -1
			TSLevels.pigs_from = "never"
			print("PICK %d %d %s" % [lvl, roundi(100.0 * _level(lvl, CASUAL, n, TSLevels.piece_budget(lvl))), " ".join(rates)])
		quit()
		return
	# `-- ramp 8`: the slow ramp past level 50 (TSLevels.ramp_step) -- for every
	# other step, one full loop of tiers at that step, each level played 8 times
	# by both bots, as average win rates per tier.
	if args.size() >= 1 and args[0] == "ramp":
		_ramp(int(args[1]) if args.size() > 1 else 8)
		quit()
		return
	print("==== tiers: win rate over %d generated balls each ====" % TIER_TRIALS)
	print("%-13s %-8s %-6s %-5s | %-26s | %-26s" % ["tier", "pieces", "hole", "deal", "careful: won  drops  hearts", "casual: won  drops  hearts"])
	for t in TSLevels.DIFFICULTIES.size():
		var d: Dictionary = TSLevels.DIFFICULTIES[t]
		var careful := _batch(t, CAREFUL, TIER_TRIALS, 1000)
		var casual := _batch(t, CASUAL, TIER_TRIALS, 1000)
		print("%-13s %-8s %dx%d   %3d%%  | %4d%%  %5.1f  %5.2f        | %4d%%  %5.1f  %5.2f" % [
			d["name"], "I I" + (" O" if (d["pieces"] as Array).has(TSBoard.O) else "") + (" +" if (d["pieces"] as Array).has(TSBoard.PLUS) else ""), d["escape_size"], d["escape_size"], roundi(d["common_bias"] * 100.0),
			roundi(careful["win"] * 100.0), careful["drops"], careful["lost"],
			roundi(casual["win"] * 100.0), casual["drops"], casual["lost"]])

	print("")
	print("==== the journey: casual bot, %d plays per level ====" % JOURNEY_TRIALS)
	var by_tier := {}
	var line := ""
	for lvl in range(1, JOURNEY_LEVELS + 1):
		var r := _level(lvl, CASUAL, JOURNEY_TRIALS)
		var t := TSLevels.difficulty_for_level(lvl)
		if not by_tier.has(t):
			by_tier[t] = []
		by_tier[t].append(r)
		line += "%2d %s %3d%%   " % [lvl, "BIHXE"[t], roundi(r * 100.0)]
		if lvl % 5 == 0:
			print(line)
			line = ""
	print("")
	for t in by_tier.keys():
		var rates: Array = by_tier[t]
		var total := 0.0
		for x in rates:
			total += x
		print("%-13s %2d levels, average win rate %3d%%" % [TSLevels.DIFFICULTIES[t]["name"], rates.size(), roundi(total / rates.size() * 100.0)])
	quit()


func _ints(csv: String) -> Array:
	var out: Array = []
	for x in csv.split(",", false):
		out.append(int(x))
	return out


func _probe(levels: Array, shifts: int, trials: int) -> void:
	for lvl in levels:
		var rules := TSLevels.rules_for_level(lvl)
		var line := "%2d %s" % [lvl, "BIHXE"[TSLevels.difficulty_for_level(lvl)]]
		for shift in range(0, shifts + 1):
			var egg := TSBoard.new()
			egg.generate(TSLevels.shifted_seed(lvl, shift), rules)
			var wins := 0
			var drops := 0
			var lost := 0
			for i in trials:
				var rng := RandomNumberGenerator.new()
				rng.seed = lvl * 7919 + i
				var r := _play(egg.clone(), TSLevels.difficulty_for_level(lvl), rules, rng, CASUAL)
				lost += int(r["lost"])
				if bool(r["win"]):
					wins += 1
					drops += int(r["drops"])
			# win rate / drops a win takes / hearts lost a play
			line += "  +%d:%3d%%/%.1f/%.2f" % [shift, roundi(100.0 * wins / trials), float(drops) / maxi(wins, 1), float(lost) / trials]
		print(line)


## Win rate on one level of the journey: its own ball (baked or seeded),
## played with different deals.
func _level(lvl: int, candidates: int, trials: int, budget := 0) -> float:
	var wins := 0
	for i in trials:
		var board := TSBoard.new()
		var baked := TSLevels.baked_board(lvl)
		if baked.is_empty():
			board.generate(TSLevels.seed_for_level(lvl), TSLevels.rules_for_level(lvl))
		else:
			board.load_dict(baked)
			board.place_bugs(int(TSLevels.rules_for_level(lvl).get("bugs", 0)), TSLevels.seed_for_level(lvl))
			board.place_pig(TSLevels.has_pig(lvl), TSLevels.seed_for_level(lvl) + int(TSLevels.rules_for_level(lvl).get("pig_shift", 0)))
		board.shape_terrain(str(TSLevels.rules_for_level(lvl).get("terrain", "")), TSLevels.seed_for_level(lvl), float(TSLevels.rules_for_level(lvl).get("terrain_low", TSBoard.TERRAIN_MAX_LOW)))
		var rng := RandomNumberGenerator.new()
		rng.seed = lvl * 7919 + i
		if bool(_play(board, TSLevels.difficulty_for_level(lvl), TSLevels.rules_for_level(lvl), rng, candidates, budget)["win"]):
			wins += 1
	return float(wins) / float(trials)


func _batch(tier: int, candidates: int, trials: int, seed_base: int) -> Dictionary:
	var wins := 0
	var drops := 0
	var lost := 0
	for i in trials:
		var board := TSBoard.new()
		board.generate(seed_base + i, TSLevels.rules_for_tier(tier))
		var rng := RandomNumberGenerator.new()
		rng.seed = 7777 + i
		var r := _play(board, tier, TSLevels.rules_for_tier(tier), rng, candidates)
		if r["win"]:
			wins += 1
			drops += int(r["drops"])
		lost += int(r["lost"])
	return {"win": float(wins) / trials, "drops": float(drops) / maxi(wins, 1), "lost": float(lost) / trials}


## One ball, played to a win or three misses, with the game's deal, fair deal
## and rules. With a `budget` of pieces (game.gd's piece counter), running out
## costs a heart, which buys one more piece dealt at random. "miss_turns" are
## the drops that missed, so _budget_outcome can replay the ball under any
## budget without playing it again.
func _play(board: TSBoard, tier: int, rules: Dictionary, rng: RandomNumberGenerator, candidates: int, budget := 0) -> Dictionary:
	var d: Dictionary = TSLevels.DIFFICULTIES[tier]
	var escape := int(rules.get("escape_size", d["escape_size"]))
	var bias := float(rules.get("common_bias", d["common_bias"]))
	var pieces: Array = rules["pieces"]
	var dealt: Array = []
	var next := _sim_deal(board, pieces, bias, rng, dealt)
	var misses := 0
	var miss_turns: Array = []
	var left := budget
	var bought := false   # the piece in hand was bought with a heart: no fair deal
	for turn in range(1, TURN_CAP + 1):
		var type_id := next
		next = _sim_deal(board, pieces, bias, rng, dealt)
		if not bought and rules.get("fair_deal", false) and not board.has_combo_spot(type_id):
			for other in pieces:
				if int(other) != type_id and board.has_combo_spot(int(other)):
					type_id = int(other)
					break
		bought = false
		var at := _best_move(board, type_id, rng, candidates, escape)
		var blind := rules.has("fog_cover") and board.blind(TSBoard.SHAPES[type_id]["offsets"], at, type_id, board.landing_depth(TSBoard.SHAPES[type_id]["offsets"], at))
		var res := board.place_and_resolve(TSBoard.SHAPES[type_id]["offsets"], at, type_id)
		board.resolve_geode_shots(res)   # a geode's rock lands at once here: no flight to show
		if int(res["pieces"]) == 0 and not blind:   # a guess in thick fog costs no heart
			misses += 1
			miss_turns.append(turn)
		if board.has_escape(escape):
			return {"win": true, "drops": turn, "lost": misses, "miss_turns": miss_turns}
		if misses >= LIVES or bool(res["overload"]):
			return {"win": false, "drops": turn, "lost": misses, "miss_turns": miss_turns}
		if budget > 0:
			left -= 1
			if left <= 0:
				misses += 1
				if misses >= LIVES:
					return {"win": false, "drops": turn, "lost": misses, "miss_turns": miss_turns}
				left = 1
				next = int(pieces[rng.randi() % pieces.size()])
				bought = true
	return {"win": false, "drops": TURN_CAP, "lost": misses, "miss_turns": miss_turns}


## Whether a ball played without a budget (its _play result) is still won
## with `budget` pieces: after each drop that does not win, the hearts lost
## are its misses so far plus one for every drop from the budget's last on.
func _budget_outcome(r: Dictionary, budget: int) -> bool:
	var end := int(r["drops"])
	var turns: Array = r["miss_turns"]
	var k := 0
	for t in range(1, end + 1):
		while k < turns.size() and int(turns[k]) <= t:
			k += 1
		if t == end:
			return bool(r["win"])
		if k + maxi(0, t - budget + 1) >= LIVES:
			return false
	return bool(r["win"])


## The game's deal (game.gd _deal): never one piece more than
## TSBoard.MAX_DEAL_RUN times running.
func _sim_deal(board: TSBoard, pieces: Array, bias: float, rng: RandomNumberGenerator, dealt: Array) -> int:
	var kind := board.deal_piece(pieces, bias, rng, TSBoard.deal_avoid(dealt))
	dealt.append(kind)
	if dealt.size() > TSBoard.MAX_DEAL_RUN:
		dealt.pop_front()
	return kind


func _best_move(board: TSBoard, type_id: int, rng: RandomNumberGenerator, candidates: int, escape: int) -> Vector2i:
	var offsets: Array = TSBoard.SHAPES[type_id]["offsets"]
	var best := Vector2i(0, 0)
	var best_score := -999999
	for _i in candidates:
		var at := Vector2i(rng.randi_range(0, TSBoard.COLS - 1), rng.randi_range(0, TSBoard.ROWS - 1))
		if not board.footprint_valid(offsets, at):
			continue
		var probe := board.clone()
		var res := probe.place_and_resolve(offsets, at, type_id)
		probe.resolve_geode_shots(res)
		var s := int(res["removed"]) * 10 + int(res["pieces"]) * 25 + int(probe.best_escape_patch(escape)["open"]) * 60
		# A player aims at the tie-downs: every layer knocked off is worth a lot.
		s += (board.tie_layers_left() - probe.tie_layers_left()) * 80
		# ...cuts the vines before they spread...
		s += (board.vined.size() - probe.vined.size()) * 50
		s += (board.bugs.size() - probe.bugs.size()) * 20   # shoos a ladybug if it can
		s += (probe.pig_coins - board.pig_coins) / 4   # ...goes for the Piggy Bank's coins...
		# ...wakes a twin, and all the more the second one in time...
		if not board.twins.is_empty():
			s += 60 if probe.twins.is_empty() else 0
			for id in probe.twins:
				s += 15 if int(probe.twins[id]) > 0 and int(board.twins.get(id, 0)) == 0 else 0
		if int(res.get("vine_grew", TSBoard.HOLE)) != TSBoard.HOLE:
			s -= 40
		# ...hits the Shell Keeper wherever it can (its weak spots)...
		s += (board.boss_hp - probe.boss_hp) * 90
		# ...and digs down to the key, then pops it.
		if board.key_piece != TSBoard.HOLE:
			s += 300 if probe.key_piece == TSBoard.HOLE else (_cover(board, board.key_piece) - _cover(probe, probe.key_piece)) * 30
		if bool(res["overload"]):
			s -= 500
		# In thick fog it can only guess where it doesn't see a match for itself.
		if board.fog.size() > 30:
			var depth := board.landing_depth(offsets, at)
			if board.blind(offsets, at, type_id, depth):
				var seen := board.match_preview(offsets, at, type_id, depth).filter(func(p: int) -> bool: return not board.hidden_by_fog(p))
				if seen.size() < TSBoard.MIN_MATCH - 1:
					s = 30 + rng.randi_range(0, 30)
		if s > best_score:
			best_score = s
			best = at
	return best


## How many blocks sit above piece `id`, over all its cells.
func _cover(board: TSBoard, id: int) -> int:
	if not board.plate_cols.has(id):
		return 0
	var n := 0
	for col in board.plate_cols[id]:
		var v: Vector2i = col
		var stack: Array = board.cells[v.x][v.y]
		for above in range(stack.find(id) + 1, stack.size()):
			if int(stack[above]) != TSBoard.HOLE:
				n += 1
	return n


func _ramp(trials: int) -> void:
	print("step  first level | careful  I    H    X    E   all | casual  I    H    X    E   all")
	for step in range(0, TSLevels.RAMP_STEPS + 1, 2):
		var first := TSLevels.LEVEL_LOOP_START + step * TSLevels.RAMP_EVERY
		var rates := {CAREFUL: {}, CASUAL: {}}
		for bot in [CAREFUL, CASUAL]:
			for lvl in range(first, first + TSLevels.LEVEL_LOOP_TEMPLATE.size()):
				var t := TSLevels.difficulty_for_level(lvl)
				if not rates[bot].has(t):
					rates[bot][t] = []
				rates[bot][t].append(_level(lvl, bot, trials))
		var line := "%4d  %5d       |" % [step, first]
		for bot in [CAREFUL, CASUAL]:
			line += "        " if bot == CAREFUL else " |       "
			var all := 0.0
			var n := 0
			for t in [1, 2, 3, 4]:
				var rs: Array = rates[bot].get(t, [])
				var sum := 0.0
				for r in rs:
					sum += r
				all += sum
				n += rs.size()
				line += " %3d%%" % roundi(100.0 * sum / maxf(rs.size(), 1))
			line += " %3d%%" % roundi(100.0 * all / maxf(n, 1))
		print(line)
