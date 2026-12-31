# Level definitions. A level chooses which pieces the shell is tiled from and
# which pieces the player is dealt; the rules themselves live in board.gd.
# This file also holds the difficulty tiers and the level plan -- which tier
# every level plays at -- taken from Duckdoku.
class_name TSLevels
extends RefCounted

# The five difficulty tiers, Duckdoku's: Beginner, Intermediate, Hard, Expert,
# Extreme. Each sets Tetrisphere's three levers.
#
# The pieces. Beginner is the two lines, flat and upright (and, from level 9,
# any two pieces). Intermediate adds the 2x2 O square. Hard mixes any three
# of the six pieces -- the lines, the square, the plus, the capital L and T --
# and Expert and Extreme any four (see tier_mix); the lists below are each
# tier's first mix. Every piece a level deals is also tiled into its shell,
# so each one has somewhere to match from the first drop.
#
# The size of the creature in the core. A level is won when the creature can
# escape: through a square hole `escape_size` cells across, dug all the way
# down to the core. The bigger the creature, the bigger the hole it needs.
# `scale` is how big it is drawn, relative to the core, so the difficulty is
# visible once you dig down to it.
#
# The deal. `common_bias` is the chance the next piece dealt is the one most
# common on the board, buried or not (see TSBoard.deal_piece); otherwise it
# is one of the others, evenly. An even deal is 1 / the number of pieces --
# 0.5 for Beginner's two, 0.33 for three, 0.25 for four -- so above that you
# mostly get the piece with the most places to match, below it the rarer ones.
#
# The plus is hard to place, and four pieces share out the match spots, so
# Expert and Extreme give some of it back: a smaller critter than their
# pieces alone would suggest (3x3 and 4x4) and a deal that leans on the
# common piece (65% and 70%; at 95% Extreme looked like it dealt one
# piece). Armour (ARMOR_SHARE) then sets the pace: the win rates
# are tuned with tests/sim.gd to about 95 / 50 / 30 / 20 / 10% for the
# casual sim bot, Beginner to Extreme.
const LINES := [TSBoard.I_FLAT, TSBoard.I_UPRIGHT]
const WITH_O := [TSBoard.I_FLAT, TSBoard.I_UPRIGHT, TSBoard.O]
const WITH_PLUS := [TSBoard.I_FLAT, TSBoard.I_UPRIGHT, TSBoard.O, TSBoard.PLUS]
const DIFFICULTIES := [
	{"name": "BEGINNER", "pieces": LINES, "escape_size": 2, "scale": 0.55, "common_bias": 0.8},
	{"name": "INTERMEDIATE", "pieces": WITH_O, "escape_size": 3, "scale": 0.7, "common_bias": 0.65},
	{"name": "HARD", "pieces": WITH_O, "escape_size": 4, "scale": 0.85, "common_bias": 0.5},
	{"name": "EXPERT", "pieces": WITH_PLUS, "escape_size": 3, "scale": 0.55, "common_bias": 0.65},
	{"name": "EXTREME", "pieces": WITH_PLUS, "escape_size": 4, "scale": 0.85, "common_bias": 0.7},
]
const DEFAULT_DIFFICULTY := 1   # INTERMEDIATE
const DIFF_EXTREME := 4

# The level plan, Duckdoku's difficulty curve level for level (its level
# design sheet, "Difficulty Curve"): the tier of each of levels 1-50, which
# are baked into LEVEL_BANK so every player gets the same fifty balls. From
# LEVEL_LOOP_START on, the tiers repeat LEVEL_LOOP_TEMPLATE (Duckdoku's
# levels 51-70) and each ball is generated from its level's seed, so a level
# is the same ball every time it is played. Duckdoku's other two columns --
# board size (6x6 / 8x8 / 10x10) and starting hints -- have no Tetrisphere
# equivalent (the egg is one size, and there are no hints), so only the tier
# carries over.
# The loop is 7 Intermediate, 7 Hard, 5 Expert and one Extreme to finish
# (Duckdoku's had Extreme at 56 and 61 too; they play as Expert).
# 0 Beginner, 1 Intermediate, 2 Hard, 3 Expert, 4 Extreme.
const LEVEL_PLAN := [
	0, 0, 0, 0, 0, 0, 1, 1, 0, 0, # 1-10
	1, 0, 0, 1, 2, 1, 2, 1, 1, 2, # 11-20
	1, 3, 2, 1, 4, 1, 2, 1, 1, 3, # 21-30
	2, 1, 2, 2, 1, 1, 4, 1, 2, 3, # 31-40
	1, 2, 1, 2, 1, 4, 1, 1, 2, 0, # 41-50
]
const LEVEL_LOOP_TEMPLATE := [
	1, 1, 2, 3, 2, 3, 1, 2, 1, 3, # 51-60
	3, 1, 2, 2, 1, 2, 3, 1, 2, 4, # 61-70
]
const LEVEL_LOOP_START := 51
const LEVEL_BANK := "res://levels/levels.json"
const SEARCH_MIX := -1.0   # see rules_for_tier; below -1 changes nothing
## The share of each tier's blockers that wear armour (TSBoard.armored): a hit
## knocks it off, and only then can the blocker be broken -- sliding into it
## does nothing. None in Beginner, more as the tiers climb.
const ARMOR_SHARE := [0.0, 0.5, 0.3, 0.45, 0.2]   # tuned with the 5-cell L and T in the mix
## Tie-downs (TSBoard.TIE): 1x1 stakes of one to three layers, every one of
## which must be broken before the critter can escape. They arrive at
## TIE_FROM_LEVEL, on every other level (the even ones) up to VINE_FROM_LEVEL;
## from there they are one of the main kinds of level, on every one in the
## BLOCKER_EVERY rotation that has no vines, padlocks or prisms (TIE_SLOT, and
## a newer blocker's slot until it arrives). Per tier, how many a level has and
## the most layers each may have.
const TIE_FROM_LEVEL := 10
const TIE_COUNT := [1, 2, 2, 2, 2]
## From VINE_FROM_LEVEL, where tie-downs are a main kind of level: more of
## them, up to five on an Extreme egg, each one layer deep (TIE_LAYERS_MAIN):
## at two or three layers, four or five of them made a wall (1-4% wins for the
## casual sim bot on Expert and Extreme, against 27% and 17% without them).
const TIE_COUNT_MAIN := [2, 3, 3, 3, 5]
const TIE_LAYERS_MAIN := 1
const TIE_LAYERS := [2, 2, 2, 2, 3]
## Geodes (TSBoard.GEODE): 1x2 stones that take three hits and fire a rock as
## they crack open. From GEODE_FROM_LEVEL on the odd levels (tie-downs have
## the even ones), GEODE_COUNT[tier] to an egg.
const GEODE_FROM_LEVEL := 13
const GEODE_COUNT := [1, 1, 2, 2, 2]
## The main blockers take turns, one level in BLOCKER_EVERY each, by the
## level's remainder: explosives levels on 0, vines on VINE_SLOT, padlocks on
## LOCK_SLOT, prisms on PRISM_SLOT and tie-downs on TIE_SLOT. A new blocker
## arrives every BLOCKER_GAP levels from VINE_FROM_LEVEL, its first egg a
## breather; until then its slot plays tie-downs.
const BLOCKER_EVERY := 5
const BLOCKER_GAP := 20
const VINE_SLOT := 1
const LOCK_SLOT := 2
const PRISM_SLOT := 3
const TIE_SLOT := 4
## Creeping vines (TSBoard.vined): from VINE_FROM_LEVEL, on VINE_SLOT,
## VINE_COUNT[tier] pieces start wrapped -- and spread if left alone.
const VINE_FROM_LEVEL := 50
const VINE_COUNT := [2, 2, 2, 3, 3]
## Lock & key (TSBoard.locked, key_piece): from LOCK_FROM_LEVEL, on LOCK_SLOT
## (never a vine level), LOCK_COUNT[tier] padlocked blockers and one buried key.
const LOCK_FROM_LEVEL := VINE_FROM_LEVEL + BLOCKER_GAP
const LOCK_COUNT := [3, 3, 3, 4, 4]
## Prism stones (TSBoard.prisms): from PRISM_FROM_LEVEL on PRISM_SLOT
## (one of their own: never with vines or padlocks), PRISM_COUNT[tier] of them,
## in place of tie-downs.
const PRISM_FROM_LEVEL := LOCK_FROM_LEVEL + BLOCKER_GAP
const PRISM_COUNT := [2, 2, 2, 3, 3]
## Fog (TSBoard.fog): from FOG_FROM_LEVEL on every third level, FOG_COUNT[tier]
## clouds. It only hides colours, so it may share an egg with other blockers.
const FOG_FROM_LEVEL := PRISM_FROM_LEVEL + BLOCKER_GAP
const FOG_COUNT := [1, 1, 1, 2, 2]
## Fog levels and vine levels: an egg under FOG_LEVEL_COVER of fog, or with
## VINE_LEVEL_COVER of it wrapped in vines, from the start, and no other
## blocker. Each comes every COVER_EVERY levels, the first soon after its
## blocker's own lesson. In thick fog a guess costs no heart (game.gd
## _in_thick_fog).
const COVER_EVERY := 20
const VINE_LEVEL_FROM := 61
const VINE_LEVEL_COVER := 0.5
const FOG_LEVEL_FROM := 114
const FOG_LEVEL_COVER := 0.8
## Ladybugs (TSBoard.bugs): from BUG_FROM_LEVEL on every BUG_EVERY levels,
## BUG_COUNT[tier] of them (one on the first level), sharing the egg with whatever
## else it has -- but never an explosives, boss, fog or vine level, one with fog
## (it would hide them) or another blocker's first egg.
const BUG_FROM_LEVEL := 34
const BUG_EVERY := 4
const BUG_COUNT := [1, 1, 2, 2, 2]
## tests/sim.gd's `-- bugs`: the same eggs without them, to compare.
static var bugs_off := false
## Sleepy Twins (TSBoard.twins): one pair on every TWIN_EVERY-th level from
## TWIN_FROM_LEVEL, for good, once their season starts (TWINS_FROM, UTC). Like
## the ladybugs, never on an explosives, boss, fog or vine level, one with fog,
## or another blocker's first egg -- nor on a ladybug level.
const TWIN_FROM_LEVEL := 56
const TWIN_EVERY := 4
## Where a level's twins sit, as SEED_SHIFT picks its egg: of five tries, the
## one that leaves the level nearest to as winnable as without them
## (tests/sim.gd's `-- twinpick`). A level not listed keeps its first.
const TWIN_SHIFT := {56: 4, 64: 1, 68: 3, 76: 1, 84: 2, 88: 4, 92: 4, 104: 1, 108: 1, 112: 1, 132: 1, 156: 4, 168: 4, 192: 3, 204: 1, 208: 1, 216: 1, 228: 2, 232: 1, 244: 1, 252: 2, 264: 2, 268: 1, 276: 2, 288: 2}
static var twin_try := -1   # the simulator's: this shift on every level
const TWINS_FROM := "2027-02-23"
## "" where the date doesn't matter (tests, tools); "never" for eggs without them.
static var twins_from := TWINS_FROM
## The Piggy Bank (TSBoard.pigs): one on every PIG_EVERY-th level from
## PIG_FROM_LEVEL, for good, once its season starts (PIGS_FROM, UTC); where the
## twins may not go, nor may it.
const PIG_FROM_LEVEL := 27
const PIG_EVERY := 6
const PIG_SHIFT := {33: 1, 39: 4, 69: 3, 87: 3, 99: 4, 111: 1, 117: 3, 123: 2, 129: 1, 147: 2, 159: 1, 177: 1, 183: 3, 207: 1, 213: 2, 219: 3, 231: 1, 237: 2, 267: 4, 279: 2}   # where it sits, as TWIN_SHIFT (tests/sim.gd's `-- pigpick`)
static var pig_try := -1
const PIGS_FROM := "2027-03-23"
static var pigs_from := PIGS_FROM
## Bombs (TSBoard.charged), a blocker: from BLAST_FROM_LEVEL on every third
## level, about one coloured piece in ten (BLAST_SHARE), in any layer but the top one, carries
## a little bomb that blows up what is round it when it breaks, setting off the
## next. Like fog it may share an egg with other blockers.
const BLAST_FROM_LEVEL := FOG_FROM_LEVEL + BLOCKER_GAP
const BLAST_SHARE := 0.1
## Explosives levels: every BLOCKER_EVERY levels from EXPLOSIVE_FROM_LEVEL,
## except a blocker's first egg and an Extreme level (and never a challenge).
## Fewer colours (EXPLOSIVE_COLOURS of the pieces, never two of the five-cell
## ones without the square), a deeper shell (EXPLOSIVE_DEPTH, 6 layers) and a
## hole of at least 4x4 (EXPLOSIVE_MIN_HOLE) whatever the tier, where the
## generator may build bigger same-colour groups (EXPLOSIVE_GROUP), so a match
## reaches down through the layers, the pieces above fall, and fall into the
## next match: chains. No other blockers but bombs (when the level has them)
## and no landscape. Not baked (levels 20 to 45 are generated).
const EXPLOSIVE_FROM_LEVEL := 20
## Boss levels: the Shell Keeper (TSBoard.boss_turn) wraps the egg, and the
## critter is out once it is beaten -- a plain shell otherwise (no other
## blocker), the tier's pieces and grey. On the level track only once: level
## 11, the lesson (game.gd's boss walkthrough), an easy one -- less health and
## more pieces. After that the Keeper comes back in boss fights between levels
## (BOSS_FIGHT_*), as challenges do.
const BOSS_LEVELS := [11]
const BOSS_SPOTS := 6     # weak spots on the shell
const BOSS_HP := 10       # hits to beat it (a bomb or rock hits twice)
const BOSS_PIECES := 16   # its piece budget
const BOSS_LESSON_HP := 8   # the casual bot wins 98%, in about 5 drops (`tests/sim.gd -- boss 11 8 6`)
const BOSS_LESSON_PIECES := 24
const EXPLOSIVE_DEPTH := 6
const EXPLOSIVE_MIN_HOLE := 4   # the opening a critter needs here, whatever the tier (3x3 was quick on a win streak)
const EXPLOSIVE_COLOURS := 3
const EXPLOSIVE_GROUP := 4
## A blocker's first egg (VINE_FROM_LEVEL, LOCK_FROM_LEVEL) is its lesson:
## INTRO_COUNT of it, and a deal that helps INTRO_BIAS more than the tier's.
const INTRO_COUNT := 2
const INTRO_BIAS := 0.15

## A slow ramp past the baked fifty, as the loop of tiers comes round again and
## again: every RAMP_EVERY levels from LEVEL_LOOP_START the eggs get one step
## harder, up to RAMP_STEPS (level 551 on) -- the deal favours the piece the
## board needs a little less, the shell holds a little more grey, and a little
## more of the grey wears armour. Tiers, pieces, holes, tie-downs and geodes
## stay as the loop has them. Tuned with `tests/sim.gd -- ramp`.
const RAMP_EVERY := 50
const RAMP_STEPS := 10
const RAMP_BIAS := 0.015    # deal bias (common_bias) taken off per step
const RAMP_GREY := 0.006    # blocker_share added per step
const RAMP_ARMOR := 0.02    # armour share added per step


## How many steps of the ramp a level is on: 0 up to level 100, 1 from 101...
static func ramp_step(level: int) -> int:
	if level < LEVEL_LOOP_START:
		return 0
	return mini((level - LEVEL_LOOP_START) / RAMP_EVERY, RAMP_STEPS)


static var _bank: Dictionary = {}
static var _bank_loaded := false


## The tier a level plays at.
static func difficulty_for_level(level: int) -> int:
	if SOFTENED.has(level):
		return int(SOFTENED[level])
	# A blocker's first egg is a breather: Intermediate at most.
	if is_debut(level):
		return mini(_planned_tier(level), 1)
	return _planned_tier(level)


## Levels played a tier easier than the plan has them, to ease the curve where
## it fell too fast (picked with `tests/sim.gd`): Expert 22 and Extreme 25
## were walls before level 30 (20% and 10% for the casual bot), so both play
## as Hard; level 23 was a second hard
## level straight after the Expert 22; Extreme level 46 and level 101 (straight
## after the padlocks' breather; Extreme then, Expert now) were lost on every
## egg, so 46 plays as Expert and 101 as Hard. Level 11, the Shell Keeper's
## lesson (BOSS_LEVELS), plays as Beginner: the Keeper is the lesson, not the egg. The pieces each level gets still take
## turns by the plan (tier_mix counts _planned_tier), so no other level changes.
const SOFTENED := {11: 0, 22: 2, 23: 1, 25: 2, 46: 3, 101: 2}

## The first step up a tier, eased: levels 7 and 8 are the first Intermediate
## eggs (a 3x3 hole) and land as Home opens up (chests, the Pass, the win
## streak). The casual bot won 65-68% there, after 90%+ on 1-6. Level 7 now
## deals two pieces (LEVEL_PIECES); levels 8 and 11 (58% after 80-100% on
## 9, 10 and 12), all three, get a deal that favours the piece the board
## needs this much more.
const FIRST_STEP_BIAS := {8: 0.1, 11: 0.1}

## Levels whose critter gets out through a smaller hole than its tier's (2x2,
## Beginner's size, for Intermediate's 3x3). Level 8 (the first egg with all
## three Intermediate pieces) and level 14 (the first Intermediate egg with
## tie-downs) were the casual bot's lowest before level 15: 83% and 68%, now
## 95% and 85% (`tests/sim.gd -- journey 7 15 60`). Their eggs were already
## the best of 17 tried, and a kinder deal (FIRST_STEP_BIAS) did nothing.
## Level 15, the first Hard egg (4x4 hole), was a wall too (GameAnalytics, Nov
## 2026: 12 fails) at 63%: a 2x2 hole takes it to 89% (3x3: 74%).
const SMALL_HOLE := {8: 2, 14: 2, 15: 2}


static func _planned_tier(level: int) -> int:
	if level >= 1 and level <= LEVEL_PLAN.size():
		return LEVEL_PLAN[level - 1]
	return LEVEL_LOOP_TEMPLATE[posmod(level - LEVEL_LOOP_START, LEVEL_LOOP_TEMPLATE.size())]


static func tier_name(level: int) -> String:
	return str(DIFFICULTIES[difficulty_for_level(level)]["name"])


## A generated level's seed, so it is the same ball on every attempt. A level
## in SEED_SHIFT takes the seed that many steps on: its first egg played as a
## wall, far below its tier's win rate (chosen with `tests/sim.gd -- probe`).
static func seed_for_level(level: int) -> int:
	if is_explosive(level):
		return shifted_seed(level, int(EXPLOSIVE_SHIFT.get(level, 0)))
	return shifted_seed(level, int(SEED_SHIFT.get(level, LATE_SHIFT.get(level, 0))))


static func base_seed(level: int) -> int:
	return hash("tetrisphere_level_%d" % level)


## Level `level`'s egg number `shift` (0 is its own). A seed family of its own
## -- not base_seed + shift, since neighbouring levels' seeds are 1 apart and
## "the next seed" would be another level's egg.
static func shifted_seed(level: int, shift: int) -> int:
	return base_seed(level) if shift == 0 else hash("tetrisphere_level_%d_egg_%d" % [level, shift])


## Which egg each explosives level plays (as SEED_SHIFT does for the others):
## of nine tried (`tests/sim.gd -- probe 30,40 8 24`), the one the casual sim
## bot wins nearest 45% of the time, its wins taking three drops or more. Half
## land at 46-54%; 18 (20, 30, 160, 220, 280 among them) had nothing harder
## than 63-83%, so they play as treats. Picked for the 5-layer egg; on 8 Dec 2026,
## with 6 layers and the 4x4 hole, 14 that had become walls or pushovers were
## picked again the same way (75, 140, 155, 209, 229, 275, 325, 340, 349, 500,
## 525, 560, 615, 655), and every explosives level's piece budget redone.
## Past 660, a level plays its own egg.
const EXPLOSIVE_SHIFT := {20: 2, 25: 1, 30: 8, 35: 0, 40: 6, 45: 3, 55: 2, 60: 2, 65: 0, 75: 7, 80: 2, 85: 8, 95: 3, 105: 4, 115: 5, 120: 4, 125: 2, 135: 3, 140: 4, 145: 5, 149: 2, 155: 7, 160: 8, 165: 4, 169: 7, 175: 0, 180: 2, 185: 1, 189: 6, 195: 3, 200: 5, 205: 0, 209: 5, 215: 2, 220: 4, 225: 2, 229: 0, 235: 1, 240: 3, 245: 1, 249: 3, 255: 7, 260: 5, 265: 3, 269: 0, 275: 2, 280: 6, 285: 6, 289: 5, 295: 3, 300: 2, 305: 5, 309: 4, 315: 8, 320: 7, 325: 7, 329: 1, 335: 0, 340: 4, 345: 3, 349: 8, 355: 3, 360: 4, 365: 2, 369: 4, 375: 6, 380: 2, 385: 0, 389: 4, 395: 5, 400: 2, 405: 3, 409: 4, 415: 8, 420: 7, 425: 2, 429: 4, 435: 1, 440: 2, 445: 0, 449: 4, 455: 7, 460: 2, 465: 3, 469: 0, 475: 0, 480: 8, 485: 7, 489: 3, 495: 1, 500: 8, 505: 5, 509: 4, 515: 8, 520: 1, 525: 5, 529: 0, 535: 2, 540: 3, 545: 6, 549: 0, 555: 1, 560: 5, 565: 2, 569: 4, 575: 7, 580: 4, 585: 0, 589: 3, 595: 7, 600: 6, 605: 2, 609: 0, 615: 8, 620: 5, 625: 2, 629: 3, 635: 2, 640: 3, 645: 5, 649: 1, 655: 7, 660: 1}


## Which egg each of these plays, as SEED_SHIFT: levels that became a wall with
## the Z or with their bombs buried, and the fog and vine levels (picked nearest
## 30% for the casual bot). Not in SEED_SHIFT, which keeps the Z away (_with_z).
const LATE_SHIFT := {61: 6, 78: 1, 81: 7, 101: 8, 107: 1, 134: 3, 138: 7, 141: 5, 154: 5, 167: 6, 173: 2, 174: 2, 181: 3, 194: 1, 198: 8, 201: 1, 207: 4, 210: 1, 214: 5, 216: 3, 221: 2, 234: 4, 241: 8, 261: 3, 274: 6, 276: 3, 281: 8, 287: 3, 290: 8, 294: 7, 301: 3, 306: 5, 313: 6, 314: 8, 321: 5, 334: 1, 341: 1, 350: 2, 354: 2, 361: 6, 366: 5, 381: 7, 384: 5, 396: 4, 401: 6, 407: 2, 421: 5, 423: 3, 426: 3, 434: 7, 441: 4, 447: 4, 454: 7, 456: 4, 461: 8, 470: 5, 481: 3, 483: 3, 484: 6, 494: 6, 501: 1, 504: 1, 507: 7, 510: 1, 514: 1, 521: 8, 538: 5, 541: 3, 554: 3, 561: 3, 564: 8, 574: 4, 576: 8, 581: 7, 587: 8, 594: 5, 598: 2, 601: 8, 610: 2, 621: 3, 627: 2, 634: 3, 641: 3, 643: 4, 647: 5, 654: 1, 656: 5}


const SEED_SHIFT := {
	1: 6, 2: 5, 9: 2,                                  # Beginner: the first session -- level 1 a few drops of practice (not one), level 2 (the sliding lesson) rarely lost, level 9 more than a drop or two
	8: 7, 11: 27,                                      # Intermediate: the first two full Intermediate eggs, eased (with FIRST_STEP_BIAS)
	14: 2, 16: 1, 18: 11, 24: 7, 52: 7, 57: 4, 102: 4,  # Intermediate (23, softened from Hard, keeps its own egg)
	17: 12, 20: 2, 22: 6, 25: 2, 27: 4, 39: 2, 101: 2, # Hard: the first stretch (15-27) smoothed -- 22 and 25 softened from Expert and Extreme; 39; 101 (from Extreme)
	34: 3, 42: 1, 58: 6, 63: 6, 64: 2,                 # Hard
	54: 5, 60: 4, 46: 8,                               # Expert (46 softened from Extreme)
	61: 2,                                             # Extreme
}


## A baked level's ball (see TSBoard.to_dict), or {} for a generated one.
static func baked_board(level: int) -> Dictionary:
	if not _bank_loaded:
		_bank_loaded = true
		var f := FileAccess.open(LEVEL_BANK, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_bank = parsed
	return {} if is_explosive(level) or is_boss(level) else _bank.get(str(level), {})


## The Daily Egg: a level picked from today's date, never a Beginner or an
## Extreme one (the next level up instead) -- the same for everyone all day
## and different tomorrow.
static func daily_level() -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("daily_" + TSClock.date_string())
	var level := rng.randi_range(11, 70)
	while difficulty_for_level(level) == 0 or difficulty_for_level(level) == DIFF_EXTREME:
		level += 1
	return level


## A tier's full level rules: LEVELS[0] with that tier's pieces. The line
## pattern only knows flat and upright lines, so a tier with more pieces tiles
## every layer by search -- which, with the O's and pluses to fill its
## pockets, lands about as little grey on the surface as the pattern does.
## Those tiers also let same types sit side by side (a negative mix; groups
## still never pass seed_group_max): three or four pieces spread the match
## spots thin, and a ball kept fully apart left too few to aim at.
static func rules_for_tier(tier: int) -> Dictionary:
	var rules := _with_pieces(LEVELS[0].duplicate(true), DIFFICULTIES[tier]["pieces"])
	rules["armor_share"] = float(ARMOR_SHARE[tier])
	return rules


static func _with_pieces(rules: Dictionary, pieces: Array) -> Dictionary:
	rules["pieces"] = pieces.duplicate()
	if pieces != LINES:
		rules["generator"] = "search"
		rules["mix"] = SEARCH_MIX
	else:
		rules["generator"] = LEVELS[0]["generator"]
		rules["mix"] = LEVELS[0]["mix"]
	return rules


## Early levels that break from their tier's pieces, each a little lesson in
## shapes: level 3 is only the square and the upright line, level 4 only the
## flat line and the plus, and level 6 the upright line and the plus -- so it
## never looks like level 5, which is the two lines. Level 7, the first
## Intermediate egg, brings its bigger hole with two pieces (the flat line and
## the square) before 8 deals all three. Dealt and tiled into the shell alike.
const LEVEL_PIECES := {
	3: [TSBoard.O, TSBoard.I_UPRIGHT],
	4: [TSBoard.I_FLAT, TSBoard.PLUS],
	6: [TSBoard.I_UPRIGHT, TSBoard.PLUS],
	7: [TSBoard.I_FLAT, TSBoard.O],
}

## After level BEGINNER_MIX_FROM, a Beginner level is any two of the four
## pieces rather than always the two lines: each takes the next pair in this
## rotation (by how many such levels came before it), so the six pairs all
## come round in turn and no two in a row match.
const BEGINNER_MIX_FROM := 9
const BEGINNER_PAIRS := [
	[TSBoard.I_FLAT, TSBoard.O],
	[TSBoard.I_UPRIGHT, TSBoard.PLUS],
	[TSBoard.I_FLAT, TSBoard.I_UPRIGHT],
	[TSBoard.O, TSBoard.PLUS],
	[TSBoard.I_UPRIGHT, TSBoard.O],
	[TSBoard.I_FLAT, TSBoard.PLUS],
]


## The six pieces the harder tiers mix from: the two lines, the square, the
## plus, the capital L and the capital T.
const PIECE_POOL := [TSBoard.I_FLAT, TSBoard.I_UPRIGHT, TSBoard.O, TSBoard.PLUS, TSBoard.L, TSBoard.T]
## How many of PIECE_POOL each mixing tier uses: Hard any three, Expert and
## Extreme any four. Each level of the tier takes the next combination in turn
## (by how many levels of that tier came before it), so every combination
## comes round and no two in a row match. Each tier keeps its own turn.
const TIER_MIX := {2: 3, 3: 4, 4: 4}


## Every way to pick k of PIECE_POOL, in a fixed order.
static func _combos(k: int, from := 0) -> Array:
	if k == 0:
		return [[]]
	var out: Array = []
	for i in range(from, PIECE_POOL.size() - k + 1):
		for rest in _combos(k - 1, i + 1):
			out.append([PIECE_POOL[i]] + rest)
	return out


## An explosives level's colours: EXPLOSIVE_COLOURS of PIECE_POOL, the next
## combination in turn on each one (never a heavy mix), so no two in a row match.
static func explosive_colours(level: int) -> Array:
	var combos := _combos(EXPLOSIVE_COLOURS).filter(func(c: Array) -> bool: return not heavy_mix(c))
	@warning_ignore("integer_division")
	return combos[posmod(level / BLOCKER_EVERY, combos.size())]


## The pieces a Hard, Expert or Extreme level is built from.
static func tier_mix(level: int) -> Array:
	var tier := difficulty_for_level(level)
	var combos := _combos(int(TIER_MIX[tier]))
	# A softened level takes the first mix unlike its new tier's neighbours.
	if SOFTENED.has(level):
		var near: Array = []
		for step: int in [-1, 1]:
			var l := level + step
			# Back, an earlier softened level counts too (22 and 25 are both
			# Hard by softening); forward, they're skipped, so this never loops.
			while l >= 1 and l < level + 200 and (difficulty_for_level(l) != tier or (step > 0 and SOFTENED.has(l))):
				l += step
			if l >= 1 and l < level + 200:
				near.append(tier_mix(l))
		for c in combos:
			if not near.has(c):
				return c
	var before := 0
	for l in range(1, level):
		if _planned_tier(l) == tier:
			before += 1
	return _with_z(level, before, combos[before % combos.size()])


## The big Z comes in at level Z_FROM_LEVEL, once the L and the T are old
## friends. It isn't in PIECE_POOL -- one more there would hand every level
## above Intermediate another mix than the one it was tuned with. It takes the
## place of a five-cell piece (the plus, L or T, in turn) on every other level
## that mixes pieces, so a mix stays about as hard. Levels whose egg was picked
## by hand (SEED_SHIFT, SOFTENED), explosives levels and the first level of a
## new blocker keep their own pieces.
const Z_FROM_LEVEL := 44
const Z_TURN := 0


static func has_z(level: int) -> bool:
	return rules_for_level(level)["pieces"].has(TSBoard.Z)


## `mix`, the `turn`th of its tier, with the Z in it if it's a level for it.
static func _with_z(level: int, turn: int, mix: Array) -> Array:
	@warning_ignore("integer_division")
	var round_of := turn / _combos(mix.size()).size()   # the mixes that had no Z have it the next time round
	if level < Z_FROM_LEVEL or (turn + round_of) % 2 != Z_TURN or SEED_SHIFT.has(level) or is_debut(level) or is_explosive(level) or is_boss(level):
		return mix
	var fives := mix.filter(func(k: int) -> bool: return k in [TSBoard.PLUS, TSBoard.L, TSBoard.T])
	if fives.is_empty():
		return mix
	@warning_ignore("integer_division")
	var out: int = fives[(turn / 2) % fives.size()]
	return mix.map(func(k: int) -> int: return TSBoard.Z if k == out else k)


## The two pieces a Beginner level from BEGINNER_MIX_FROM on is built from.
static func beginner_pair(level: int) -> Array:
	var before := 0
	for l in range(BEGINNER_MIX_FROM, level):
		if _planned_tier(l) == 0:
			before += 1
	return BEGINNER_PAIRS[before % BEGINNER_PAIRS.size()]


## The egg's landscape (TSBoard.shape_terrain), for the big eggs only: every
## other Extreme level (37, 90, 130, 190...) and every other challenge
## (after levels 40, 80, 120...; never the one that teaches them), so about
## half of each keep the smooth shell. Lifting surface pieces breaks the pairs
## a fresh shell is built around and opens the grey-heavy layer below, which
## makes an egg a good deal harder (tests/sim.gd: an Intermediate egg went
## from about 50% to under 15%). So a terrain egg needs a hole one cell
## narrower (TERRAIN_HOLE_SMALLER) and deals its most useful piece a little
## more often (TERRAIN_BIAS); with TSBoard.TERRAIN_MAX_LOW at 20% the casual
## bot then wins level 37 about 10-20% (smooth 27%), 90 37% (37%), and the
## challenges after 40 and 80 10% and 13% (10%, 17%; the careful bot 97%
## both). On the ramp (from LEVEL_LOOP_START + RAMP_EVERY, with its extra grey
## and armour) a full landscape made a wall (level 130: 3%, smooth 20%), so
## ramped eggs get a gentler one, half the bite (TERRAIN_GENTLE_LOW): the casual
## bot then wins 130, 190, 230, 310 30%, 23%, 3%, 23% (smooth 20, 0, 7, 7) and
## the challenges after 120, 160, 200, 240 63%, 3%, 23%, 27% (smooth 10, 7, 10,
## 7). "" for a smooth shell.
const TERRAIN_BIAS := 0.05
const TERRAIN_HOLE_SMALLER := 1   # the escape hole a terrain egg needs, this much narrower
## A ramped egg's gentler landscape: at most this much of it lowered (a static
## var so tests/sim.gd's `-- terrain` can try others).
static var TERRAIN_GENTLE_LOW := 0.1

## tests/sim.gd's `-- terrain`: the same eggs with the smooth shell, to compare.
static var smooth_only := false

static func terrain_for_level(level: int) -> String:
	if smooth_only or difficulty_for_level(level) != DIFF_EXTREME or is_debut(level):
		return ""
	var nth := 0   # which Extreme level this is, from 0
	for l in range(1, level):
		if difficulty_for_level(l) == DIFF_EXTREME:
			nth += 1
	if nth % 2 == 1:
		return ""
	@warning_ignore("integer_division")
	return TSBoard.TERRAINS[(nth / 2) % TSBoard.TERRAINS.size()]


static func challenge_terrain(after: int) -> String:
	if smooth_only or after == CHALLENGE_TUTORIAL_AFTER or after < CHALLENGE_FIRST_AFTER:
		return ""
	@warning_ignore("integer_division")
	var nth := (after - CHALLENGE_FIRST_AFTER) / CHALLENGE_EVERY
	if nth % 2 == 1:
		return ""
	@warning_ignore("integer_division")
	return TSBoard.TERRAINS[(nth / 2 + 2) % TSBoard.TERRAINS.size()]


## A level's full rules: its tier's, except where noted. Level 1's egg is
## only two layers deep (every other egg is three), so the critter is never
## far below -- a gentle first ball; levels 3, 4 and 6 have their own pieces
## (LEVEL_PIECES); Beginner levels from BEGINNER_MIX_FROM on are any two
## pieces (beginner_pair); and Hard, Expert and Extreme levels mix three or
## four of the six pieces (tier_mix).
static func rules_for_level(level: int) -> Dictionary:
	var rules := rules_for_tier(difficulty_for_level(level))
	if has_geodes(level):
		rules["geodes"] = GEODE_COUNT[difficulty_for_level(level)]
	if has_ties(level):
		var tier := difficulty_for_level(level)
		rules["ties"] = TIE_COUNT_MAIN[tier] if level >= VINE_FROM_LEVEL else TIE_COUNT[tier]
		rules["tie_layers"] = TIE_LAYERS_MAIN if level >= VINE_FROM_LEVEL else TIE_LAYERS[tier]
	# Vines and padlocks are a level's challenge in place of tie-downs.
	if has_vines(level):
		rules["vines"] = VINE_COUNT[difficulty_for_level(level)]
		rules.erase("ties")
		rules.erase("tie_layers")
	if has_locks(level):
		rules["locks"] = LOCK_COUNT[difficulty_for_level(level)]
		rules.erase("ties")
		rules.erase("tie_layers")
	if has_prisms(level):
		rules["prisms"] = PRISM_COUNT[difficulty_for_level(level)]
		rules.erase("ties")
		rules.erase("tie_layers")
	if has_fog(level):
		rules["fog"] = FOG_COUNT[difficulty_for_level(level)]
	if has_bugs(level):
		rules["bugs"] = 1 if level == BUG_FROM_LEVEL else BUG_COUNT[difficulty_for_level(level)]
	if has_twins(level):
		rules["twins"] = true
		rules["twin_shift"] = twin_try if twin_try >= 0 else int(TWIN_SHIFT.get(level, 0))
	if has_pig(level):
		rules["pig"] = true
		rules["pig_shift"] = pig_try if pig_try >= 0 else int(PIG_SHIFT.get(level, 0))
	# Level 1, the walkthrough's egg: a thin shell (two layers, not three) with
	# a 3x3 hole to open -- a few drops of practice before the critter is out,
	# where a 2x2 hole in it went in a drop. Level 2, the sliding lesson, is
	# the same thin shell with the small hole, and a deal that almost always
	# hands over the piece the board has most of: the baked egg is still three
	# deep (the bank is shared), and the game peels it to this depth.
	if level == 1:
		rules["shell_depth"] = 2
		rules["escape_size"] = 3
	if SMALL_HOLE.has(level):
		rules["escape_size"] = int(SMALL_HOLE[level])
	if LEVEL_PIECES.has(level):
		rules = _with_pieces(rules, LEVEL_PIECES[level])
	elif TIER_MIX.has(difficulty_for_level(level)):
		rules = _with_pieces(rules, tier_mix(level))
	elif level >= BEGINNER_MIX_FROM and difficulty_for_level(level) == 0:
		rules = _with_pieces(rules, beginner_pair(level))
	# Two or more five-cell pieces and no square to fill the gaps between them
	# leave few ways to match: such a heavy mix digs a hole one size smaller,
	# and was challenge enough without tie-downs on top -- before vines, that
	# is; from there tie-downs are a main kind of level and stay.
	if heavy_mix(rules["pieces"]):
		rules["escape_size"] = int(DIFFICULTIES[difficulty_for_level(level)]["escape_size"]) - 1
		if level < VINE_FROM_LEVEL:
			rules.erase("ties")
			rules.erase("tie_layers")
	# Past the baked fifty, the slow ramp (ramp_step).
	var step := ramp_step(level)
	rules["common_bias"] = float(DIFFICULTIES[difficulty_for_level(level)]["common_bias"]) - RAMP_BIAS * step
	if FIRST_STEP_BIAS.has(level):
		rules["common_bias"] = float(rules["common_bias"]) + float(FIRST_STEP_BIAS[level])
	if is_debut(level):
		rules["common_bias"] = minf(float(rules["common_bias"]) + INTRO_BIAS, 0.95)
		for k in ["vines", "locks", "prisms"]:
			if rules.has(k):
				rules[k] = mini(int(rules[k]), INTRO_COUNT)
		if rules.has("fog"):
			rules["fog"] = 1
	if step > 0:
		rules["blocker_share"] = float(rules["blocker_share"]) + RAMP_GREY * step
		rules["armor_share"] = minf(float(rules["armor_share"]) + RAMP_ARMOR * step, 0.9)
	if has_blasts(level):
		rules["charges"] = BLAST_SHARE
	if is_boss(level):
		for k in ["ties", "tie_layers", "geodes", "vines", "locks", "prisms", "fog", "charges"]:
			rules.erase(k)
		rules["boss_spots"] = BOSS_SPOTS
		rules["boss_hp"] = BOSS_LESSON_HP
		return rules
	if is_fog_level(level) or is_vine_level(level):
		for k in ["ties", "tie_layers", "geodes", "vines", "locks", "prisms", "fog", "charges"]:
			rules.erase(k)
		if is_fog_level(level):
			rules["fog_cover"] = FOG_LEVEL_COVER
		else:
			rules["vine_cover"] = VINE_LEVEL_COVER
		return rules   # and no landscape
	if is_explosive(level):
		for k in ["ties", "tie_layers", "geodes", "vines", "locks", "prisms", "fog"]:
			rules.erase(k)
		# The depth is the challenge: none of the late ramp's extra grey and armour.
		var tier := difficulty_for_level(level)
		var base := rules_for_tier(tier)
		rules = _with_pieces(rules, explosive_colours(level))
		rules["mix"] = SEARCH_MIX
		rules["generator"] = "search"
		rules["blocker_share"] = base["blocker_share"]
		rules["armor_share"] = base["armor_share"]
		rules["escape_size"] = maxi(EXPLOSIVE_MIN_HOLE, int(DIFFICULTIES[tier]["escape_size"]))
		rules["shell_depth"] = EXPLOSIVE_DEPTH
		rules["seed_group_max"] = EXPLOSIVE_GROUP
		return rules
	# After the tier's bias, so the lesson's deal is not written back over.
	if level == 2:
		rules["shell_depth"] = 2
		rules["escape_size"] = 2
		rules["common_bias"] = 0.95
	return _with_terrain(rules, terrain_for_level(level), difficulty_for_level(level), step)


## A terrain egg's rules: the landscape, and the kinder deal that pays for it.
static func _with_terrain(rules: Dictionary, terrain: String, tier: int, step := 0) -> Dictionary:
	if terrain != "":
		rules["terrain"] = terrain
		if step > 0:
			rules["terrain_low"] = TERRAIN_GENTLE_LOW
		rules["common_bias"] = minf(float(rules["common_bias"]) + TERRAIN_BIAS, 0.95)
		rules["escape_size"] = maxi(int(rules.get("escape_size", DIFFICULTIES[tier]["escape_size"])) - TERRAIN_HOLE_SMALLER, 2)
	return rules


## The piece counter (game.gd): how many pieces a level deals before each one
## more costs a heart. Every level has its own, from `tests/sim.gd -- budget`
## (written by tools/write_piece_budgets.gd): the fewest pieces that keep all
## but 3% of the casual bot's wins (all of them, on a level it seldom wins,
## which also gets at least its tier's usual budget), so the counter adds
## pressure without moving the level's difficulty. PIECE_BUDGETS covers
## levels 1 to PIECE_BUDGET_LAST; past it, levels take the budget of the
## matching level in its last 60 (the loop of tiers and the blockers' turns
## both repeat every 60, and the ramp is at its top). Never below
## MIN_PIECE_BUDGET. Rerun the sim and rewrite the file after retuning a
## level. Levels 1 to UNLIMITED_PIECES_THROUGH have no counter, the next
## ones to EARLY_PIECES_THROUGH get EARLY_PIECES more while it is new, and
## challenges have CHALLENGE_PIECES (see below). Journey levels past
## LATE_CUT_AFTER deal LATE_PIECES_PERCENT of their budget; the Daily Egg,
## which isn't one, keeps all of it.
const PIECE_BUDGETS := "res://levels/piece_budgets.json"
const PIECE_BUDGET_LAST := 660
const MIN_PIECE_BUDGET := 10
const UNLIMITED_PIECES_THROUGH := 8   # levels 1-8 have no counter (a budget of 0); it arrives at 9, after the Any Piece
const LEGACY_UNLIMITED_PIECES_THROUGH := 5   # saves that already had the counter keep it from level 6
const EARLY_PIECES_THROUGH := 30   # levels 6-30 get EARLY_PIECES on top of their budget, as the counter is new
const EARLY_PIECES := 2
const LATE_CUT_AFTER := 50
const LATE_PIECES_PERCENT := 85   # to the nearest whole piece
## Past STREAK_CUT_AFTER, a player on a long win streak gets fewer pieces: one
## less from a 5-win streak, two from 7, three from 9, four from 11, five from
## 13, six from 15
## (STREAK_CUTS: streak -> pieces off, the longest that applies). Only levels that count toward the streak;
## see game.gd _start.
const STREAK_CUT_AFTER := 50
const STREAK_CUTS := [[15, 6], [13, 5], [11, 4], [9, 3], [7, 2], [5, 1]]
const STREAK_MIN_PIECES := 7   # the cut never leaves a level fewer than this
static var _budgets: Dictionary = {}


static func piece_budget(level: int, daily := false) -> int:
	var through := LEGACY_UNLIMITED_PIECES_THROUGH if TSProfile.piece_counter_legacy else UNLIMITED_PIECES_THROUGH
	if level <= through:
		return 0
	if is_boss(level) and not daily:
		return BOSS_LESSON_PIECES + TSTunables.get_int("piece_budget_extra")
	if _budgets.is_empty():
		var f := FileAccess.open(PIECE_BUDGETS, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_budgets = parsed
	var at := level
	if at > PIECE_BUDGET_LAST:
		at = PIECE_BUDGET_LAST - 59 + posmod(level - (PIECE_BUDGET_LAST - 59), 60)
	var early := EARLY_PIECES if level <= EARLY_PIECES_THROUGH else 0
	var budget := int(_budgets.get(str(at), 25))
	if level > LATE_CUT_AFTER and not daily:
		budget = roundi(budget * LATE_PIECES_PERCENT / 100.0)
	return maxi(MIN_PIECE_BUDGET, budget) + early + TSTunables.get_int("piece_budget_extra")


## The pieces taken off a level's budget for a win streak of `streak` (STREAK_CUTS).
static func streak_piece_cut(level: int, streak: int) -> int:
	if level <= STREAK_CUT_AFTER:
		return 0
	for cut in STREAK_CUTS:
		if streak >= int(cut[0]):
			return int(cut[1])
	return 0


## `pieces` (the streak's bonus in it) with a win streak's cut taken off, down to
## STREAK_MIN_PIECES at the least.
static func after_streak_cut(pieces: int, level: int, streak: int) -> int:
	return maxi(pieces - streak_piece_cut(level, streak), mini(pieces, STREAK_MIN_PIECES))


## Challenge levels: an Extreme egg against a CHALLENGE_SECONDS clock, set
## between two levels -- after level CHALLENGE_FIRST_AFTER, then every
## CHALLENGE_EVERY -- and played once: won or lost, the journey goes on to the
## next level. They are not levels themselves (no level number, no progress).
## Before them, a tutorial one after CHALLENGE_TUTORIAL_AFTER: an Intermediate
## egg on a longer clock (CHALLENGE_TUTORIAL_SECONDS), to learn the rules on.
const CHALLENGE_TUTORIAL_AFTER := 17
const CHALLENGE_TUTORIAL_TIER := 1   # Intermediate
const CHALLENGE_FIRST_AFTER := 40
const CHALLENGE_EVERY := 20
const CHALLENGE_SECONDS := 120
const CHALLENGE_TUTORIAL_SECONDS := 180
const CHALLENGE_BONUS_COINS := 3000
## Out of time, a buy-out: CHALLENGE_BUYOUT_SECONDS more on the clock (and a
## heart back, if one was lost) for CHALLENGE_BUYOUT_COINS. Out of hearts, none.
const CHALLENGE_BUYOUT_SECONDS := 60
const CHALLENGE_BUYOUT_COINS := 1000
## A challenge's piece counter, on top of its clock: past every budget
## `tests/sim.gd -- challengebudget` finds (14 to 29 pieces), so the clock
## stays the pressure and the counter only stops a race of careless drops.
const CHALLENGE_PIECES := 30


## The clock a challenge starts with: the tutorial one's is longer.
static func challenge_seconds(after: int) -> int:
	return CHALLENGE_TUTORIAL_SECONDS if after == CHALLENGE_TUTORIAL_AFTER else CHALLENGE_SECONDS


static func is_challenge_slot(after: int) -> bool:
	return after == CHALLENGE_TUTORIAL_AFTER or (after >= CHALLENGE_FIRST_AFTER and (after - CHALLENGE_FIRST_AFTER) % CHALLENGE_EVERY == 0)


## The newest challenge at or before level `after`, or -1 (none yet).
static func challenge_slot_at(after: int) -> int:
	if after < CHALLENGE_TUTORIAL_AFTER:
		return -1
	if after < CHALLENGE_FIRST_AFTER:
		return CHALLENGE_TUTORIAL_AFTER
	return after - (after - CHALLENGE_FIRST_AFTER) % CHALLENGE_EVERY


## A challenge's tier: Extreme, but Intermediate for the tutorial one.
static func challenge_tier(after: int) -> int:
	return CHALLENGE_TUTORIAL_TIER if after == CHALLENGE_TUTORIAL_AFTER else DIFF_EXTREME


## The challenge after level `after`: Extreme's rules, its pieces taking turns
## through the four-piece mixes challenge by challenge, and the slow ramp of
## the levels around it. No blockers: the clock is the challenge. The tutorial
## one is Intermediate's egg as it stands.
static func challenge_rules(after: int) -> Dictionary:
	if after == CHALLENGE_TUTORIAL_AFTER:
		var easy := rules_for_tier(CHALLENGE_TUTORIAL_TIER)
		easy["common_bias"] = float(DIFFICULTIES[CHALLENGE_TUTORIAL_TIER]["common_bias"])
		return easy
	var rules := rules_for_tier(DIFF_EXTREME)
	var combos := _combos(int(TIER_MIX[DIFF_EXTREME]))
	@warning_ignore("integer_division")
	rules = _with_pieces(rules, combos[maxi(0, (after - CHALLENGE_FIRST_AFTER) / CHALLENGE_EVERY) % combos.size()])
	if heavy_mix(rules["pieces"]):
		rules["escape_size"] = int(DIFFICULTIES[DIFF_EXTREME]["escape_size"]) - 1
	var step := ramp_step(after)
	rules["common_bias"] = float(DIFFICULTIES[DIFF_EXTREME]["common_bias"]) - RAMP_BIAS * step
	if step > 0:
		rules["blocker_share"] = float(rules["blocker_share"]) + RAMP_GREY * step
		rules["armor_share"] = minf(float(rules["armor_share"]) + RAMP_ARMOR * step, 0.9)
	return _with_terrain(rules, challenge_terrain(after), DIFF_EXTREME, step)


static func challenge_seed(after: int) -> int:
	return hash("tetrisphere_challenge_%d" % after)


## Boss fights: the Shell Keeper back for a rematch, between two levels --
## after level BOSS_FIGHT_FIRST_AFTER, then every BOSS_FIGHT_EVERY (between
## the challenges, never on one). Unlike a challenge, a fight must be won: the
## next level waits till the Keeper is beaten (retries and continues as a
## level's). No level number, no clock. An Extreme egg with a plain shell; the
## Keeper starts on BOSS_FIGHT_HP and gains BOSS_FIGHT_HP_STEP every fourth
## fight, up to BOSS_FIGHT_HP_MAX (the casual bot, with no boosters, wins
## 10-60% of a fight at 10, by the fight's pieces: `tests/sim.gd -- bossfight`).
const BOSS_FIGHT_FIRST_AFTER := 38
const BOSS_FIGHT_EVERY := 25   # once each round of the day (TSToon.SKIES), always at night
const BOSS_FIGHT_TIER := 4   # Extreme
const BOSS_FIGHT_HP := 10
const BOSS_FIGHT_HP_STEP := 1
const BOSS_FIGHT_HP_MAX := 12
const BOSS_FIGHT_RUBBLE := 5   # grey blockers a rubble turn throws (the lesson: TSBoard.BOSS_RUBBLE); 6 once angry, and 2 with each hop
const BOSS_FIGHT_BONUS_COINS := 3000


static func is_boss_fight_slot(after: int) -> bool:
	return after >= BOSS_FIGHT_FIRST_AFTER and (after - BOSS_FIGHT_FIRST_AFTER) % BOSS_FIGHT_EVERY == 0


## The newest boss fight at or before level `after`, or -1 (none yet).
static func boss_fight_slot_at(after: int) -> int:
	if after < BOSS_FIGHT_FIRST_AFTER:
		return -1
	return after - (after - BOSS_FIGHT_FIRST_AFTER) % BOSS_FIGHT_EVERY


## The Keeper's health in the boss fight after level `after`.
static func boss_fight_hp(after: int) -> int:
	@warning_ignore("integer_division")
	var nth := maxi(0, (after - BOSS_FIGHT_FIRST_AFTER) / BOSS_FIGHT_EVERY)
	@warning_ignore("integer_division")
	return mini(BOSS_FIGHT_HP + BOSS_FIGHT_HP_STEP * (nth / 4), BOSS_FIGHT_HP_MAX)


## The boss fight after level `after`: Extreme's egg, plain, the Keeper round it.
static func boss_fight_rules(after: int) -> Dictionary:
	var rules := rules_for_tier(BOSS_FIGHT_TIER)
	var combos := _combos(int(TIER_MIX[BOSS_FIGHT_TIER])) if TIER_MIX.has(BOSS_FIGHT_TIER) else []
	if not combos.is_empty():
		@warning_ignore("integer_division")
		rules = _with_pieces(rules, combos[maxi(0, (after - BOSS_FIGHT_FIRST_AFTER) / BOSS_FIGHT_EVERY) % combos.size()])
	rules["common_bias"] = float(DIFFICULTIES[BOSS_FIGHT_TIER]["common_bias"])
	for k in ["ties", "tie_layers", "geodes", "vines", "locks", "prisms", "fog", "charges"]:
		rules.erase(k)
	rules["boss_spots"] = BOSS_SPOTS
	rules["boss_hp"] = boss_fight_hp(after)
	rules["boss_rubble"] = BOSS_FIGHT_RUBBLE
	return rules


## Which egg a boss fight plays, as SEED_SHIFT does for levels.
const BOSS_FIGHT_SHIFT := {38: 2, 113: 4, 138: 1, 163: 3, 188: 3}


static func boss_fight_seed(after: int, shift := -1) -> int:
	if shift < 0:
		shift = int(BOSS_FIGHT_SHIFT.get(after, 0))
	return hash("tetrisphere_boss_%d" % after) if shift == 0 else hash("tetrisphere_boss_%d_egg_%d" % [after, shift])


# The rules every level shares. This is Beginner's; rules_for_tier swaps in
# each tier's pieces.
const LEVELS := [
	{
		"name": "RESCUE 1:1",
		# Dealt to the player, and tiled into the shell (set per tier).
		"pieces": LINES,
		# "pattern" lays the surface and bottom layer out from a fixed
		# flat/upright pattern that is 20% grey (see TSBoard); the search fills
		# the hidden middle layer. Search alone ran about 40% grey here.
		"generator": "pattern",
		# Largest connected same-type group a fresh ball may hold. At 2, every
		# match is one the player builds; above 3, a drop beside a ready-made
		# group would destroy the whole group.
		"seed_group_max": 2,
		# Most of each layer the generator may fill with blockers, as a share.
		# It backs up and rearranges pieces to stay under this, where it can.
		"blocker_cap": 1.0,
		# Chance the generator reaches for a blocker before trying a piece.
		"blocker_share": 0.08,
		# How hard the generator keeps same types apart (0 = not at all;
		# negative draws them together, up to seed_group_max), so
		# the colours interleave instead of forming bands.
		"mix": 1.0,
		# Never hand over a piece with nowhere to make a match when another
		# piece has somewhere; a forced miss would cost a life however you play.
		"fair_deal": true,
	},
]


## Whether this level's egg has tie-downs (see TIE_FROM_LEVEL).
static func has_ties(level: int) -> bool:
	if level < TIE_FROM_LEVEL:
		return false
	if level < VINE_FROM_LEVEL:
		return level % 2 == 0
	if is_debut(level) or is_explosive(level) or is_boss(level):
		return false
	return not (has_vines(level) or has_locks(level) or has_prisms(level))


## A mix with two or more five-cell pieces (plus, L, T) and no O square:
## the hardest to match in, so its hole is one size smaller (rules_for_level).
static func heavy_mix(pieces: Array) -> bool:
	if pieces.has(TSBoard.O):
		return false
	var big := 0
	for k in pieces:
		if (TSBoard.SHAPES[int(k)]["offsets"] as Array).size() >= 5:
			big += 1
	return big >= 2


## Whether this level's egg has geodes (see GEODE_FROM_LEVEL).
static func has_geodes(level: int) -> bool:
	return level >= GEODE_FROM_LEVEL and level % 2 == 1


## Whether this level's egg has creeping vines (see VINE_FROM_LEVEL).
static func has_vines(level: int) -> bool:
	return _in_slot(level, VINE_FROM_LEVEL, VINE_SLOT)


## Whether this level's egg has padlocks and a key (see LOCK_FROM_LEVEL).
static func has_locks(level: int) -> bool:
	return _in_slot(level, LOCK_FROM_LEVEL, LOCK_SLOT)


## Whether this level's egg has prism stones (see PRISM_FROM_LEVEL).
static func has_prisms(level: int) -> bool:
	return _in_slot(level, PRISM_FROM_LEVEL, PRISM_SLOT)


## Whether this level's egg has fog (see FOG_FROM_LEVEL).
static func has_fog(level: int) -> bool:
	return level >= FOG_FROM_LEVEL and (level - FOG_FROM_LEVEL) % 3 == 0


## Whether this level's egg has ladybugs (see BUG_FROM_LEVEL).
static func has_bugs(level: int) -> bool:
	return not bugs_off and level >= BUG_FROM_LEVEL and (level - BUG_FROM_LEVEL) % BUG_EVERY == 0 and not (is_debut(level) or is_boss(level) \
		or is_explosive(level) or is_fog_level(level) or is_vine_level(level) or has_fog(level))


## Whether this level's egg has the Sleepy Twins (see TWIN_FROM_LEVEL).
static func has_twins(level: int) -> bool:
	return level >= TWIN_FROM_LEVEL and (level - TWIN_FROM_LEVEL) % TWIN_EVERY == 0 and TSClock.utc_date_string() >= twins_from \
		and not (is_debut(level) or is_boss(level) or is_explosive(level) or is_fog_level(level) or is_vine_level(level) or has_fog(level) or has_bugs(level))


## Whether this level's egg has a Piggy Bank (see PIG_FROM_LEVEL).
static func has_pig(level: int) -> bool:
	return level >= PIG_FROM_LEVEL and (level - PIG_FROM_LEVEL) % PIG_EVERY == 0 and TSClock.utc_date_string() >= pigs_from \
		and not (is_debut(level) or is_boss(level) or is_explosive(level) or is_fog_level(level) or is_vine_level(level) or has_fog(level) or has_bugs(level) or has_twins(level))


## Whether this is a fog level (see FOG_LEVEL_FROM).
static func is_fog_level(level: int) -> bool:
	return level >= FOG_LEVEL_FROM and (level - FOG_LEVEL_FROM) % COVER_EVERY == 0


## Whether this is a vine level (see VINE_LEVEL_FROM).
static func is_vine_level(level: int) -> bool:
	return level >= VINE_LEVEL_FROM and (level - VINE_LEVEL_FROM) % COVER_EVERY == 0


## Whether this level's egg has bombs (see BLAST_FROM_LEVEL).
static func has_blasts(level: int) -> bool:
	return level >= BLAST_FROM_LEVEL and (level - BLAST_FROM_LEVEL) % 3 == 0


## Whether this level is an explosives level (see EXPLOSIVE_FROM_LEVEL).
static func is_explosive(level: int) -> bool:
	if level < EXPLOSIVE_FROM_LEVEL - 1 or is_debut(level) or is_boss(level) or is_fog_level(level) or is_vine_level(level) or difficulty_for_level(level) == DIFF_EXTREME:
		return false
	if level % BLOCKER_EVERY == 0:
		return level >= EXPLOSIVE_FROM_LEVEL
	# An Extreme level's turn moves to the level before it (which plays
	# tie-downs then, as the Extreme one does in its place).
	var next := level + 1
	return next % BLOCKER_EVERY == 0 and next >= EXPLOSIVE_FROM_LEVEL and not is_debut(next) and not is_boss(next) and difficulty_for_level(next) == DIFF_EXTREME


## A main blocker's levels: its first egg, then its slot of the rotation.
static func _in_slot(level: int, from: int, slot: int) -> bool:
	return level == from or (level > from and level % BLOCKER_EVERY == slot)


## A new blocker's first egg: a breather (see difficulty_for_level).
static func is_debut(level: int) -> bool:
	return level in [VINE_FROM_LEVEL, LOCK_FROM_LEVEL, PRISM_FROM_LEVEL, FOG_FROM_LEVEL, BLAST_FROM_LEVEL]


## Whether this level is a boss level: the Shell Keeper (BOSS_LEVELS).
static func is_boss(level: int) -> bool:
	return level in BOSS_LEVELS


## The Keeper's lesson egg -- level 11's (BOSS_LEVELS): easy, a Beginner egg
## with less health and more pieces. A player who first meets the Keeper in a
## boss fight (past level 11 already when it came) plays this one there.
static func boss_lesson_rules() -> Dictionary:
	return rules_for_level(BOSS_LEVELS[0])
