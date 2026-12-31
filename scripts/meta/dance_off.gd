class_name TSDanceOff
extends RefCounted

## The Dance-Off: the New Year season's event with a mini-game (TSDanceGame),
## open all season from its tile on Home. The DJ calls a row of moves and the
## player taps them back; every round is one move longer. PLAYS dances a day,
## both back at local midnight, and the tile is there only while one is left.
## Nothing can be lost: each round danced pays COINS_PER_ROUND, and all ROUNDS
## of them PERFECT_COINS more.

const PLAYS := 2
const ROUNDS := 10
const FIRST_MOVES := 2          # moves in round 1; one more every round
const STUMBLES := 1             # wrong taps forgiven in a dance
const COINS_PER_ROUND := 100
const PERFECT_COINS := 500

static var day := ""            # the local date `played` counts for
static var played := 0
static var best := 0            # the most rounds ever danced


static func to_save() -> Dictionary:
	return {"day": day, "played": played, "best": best}


static func from_save(data: Dictionary) -> void:
	day = str(data.get("day", ""))
	played = clampi(int(data.get("played", 0)), 0, PLAYS)
	best = clampi(int(data.get("best", 0)), 0, ROUNDS)


## Whether the season has it (and the player has got to the events).
static func is_live() -> bool:
	return TSNav.features_unlocked() and TSSeasons.wants_fireworks(TSProfile.season_theme())


## Dances left today. Only a later day brings them back: a clock put back doesn't.
static func left() -> int:
	return PLAYS if TSClock.date_string() > day else PLAYS - played


## Whether Home shows the tile.
static func tile_due() -> bool:
	return is_live() and left() > 0


## Starts a dance. It counts from the start, so leaving can't buy another go.
static func start() -> bool:
	if not tile_due():
		return false
	var today := TSClock.date_string()
	if today > day:
		day = today
		played = 0
	played += 1
	TSProfile.record_quest_event("mini_game")
	TSProfile.save()
	return true


static func coins_for(rounds: int) -> int:
	return rounds * COINS_PER_ROUND + (PERFECT_COINS if rounds >= ROUNDS else 0)


## Pays a finished dance, and returns the coins.
static func pay(rounds: int) -> int:
	var coins := coins_for(rounds)
	best = maxi(best, rounds)
	if coins > 0:
		TSProfile.coin_count += coins
		TSAnalytics.earned("Event", "DanceOff", coins)
	TSProfile.save()
	return coins


## The network has confirmed the time (TSProfile.mend_clock): dances taken on a
## day still to come count as today's.
static func mend(today: String) -> void:
	if day > today:
		day = today
