class_name TSFireworksShow
extends RefCounted

## The Fireworks Show: the New Year season's bonus game, waiting between
## levels (see due): the first on a tile on Home, the rest on PLAY. Thirty seconds of rockets to link by colour (TSFireworksGame);
## nothing can be lost. Stars for how many are set off, THRESHOLDS of them, and
## the Ace -- every last one -- is worth ACE_STARS more. Each star pays
## COINS_PER_STAR.

const COINS_PER_STAR := 1000
const ACE_STARS := 2
const THRESHOLDS := [0.35, 0.6, 0.85]   # the share of the show for 1, 2 and 3 stars

## A show waits between levels, like a challenge: after level FIRST_AFTER,
## then every EVERY, in the season, the first time the player passes there.
## The very first one a player meets is a tile on Home's left instead of on
## PLAY; once one has been finished (first_done) the tile is gone for good and
## the rest wait on PLAY. The newest slot played, and the most stars earned.
const FIRST_AFTER := 25
const EVERY := 20
static var done_through := 0
static var first_done := false
static var best := 0


static func to_save() -> Dictionary:
	return {"done": done_through, "first": first_done, "best": best}


static func from_save(data: Dictionary) -> void:
	done_through = maxi(int(data.get("done", 0)), 0)
	first_done = bool(data.get("first", false))
	best = clampi(int(data.get("best", 0)), 0, 3 + ACE_STARS)


## Whether the season has the show (and the player has got to the events).
static func is_live() -> bool:
	return TSNav.features_unlocked() and TSSeasons.wants_fireworks(TSProfile.season_theme())


## Whether a show comes after level `after`.
static func is_slot(after: int) -> bool:
	return after >= FIRST_AFTER and (after - FIRST_AFTER) % EVERY == 0


## The show waiting before the next level: the newest slot behind the player
## not yet played, or -1. A player already past one when the season starts
## finds it waiting straight away.
static func due() -> int:
	var after := TSProfile.last_level - 1
	if not is_live() or after < FIRST_AFTER:
		return -1
	var slot := after - (after - FIRST_AFTER) % EVERY
	return slot if slot > done_through else -1


## The show waiting on PLAY (or straight after a level): the first one is on
## the Home tile instead.
static func due_on_play() -> int:
	return due() if first_done else -1


## The first show waiting, on its tile on Home's left.
static func tile_due() -> bool:
	return not first_done and due() >= 0


## Starts the show waiting. It counts as played the moment it starts, so
## leaving can't buy a second go. False if there is none.
static func start() -> bool:
	var slot := due()
	if slot < 0:
		return false
	done_through = slot
	TSProfile.record_quest_event("mini_game")
	return true


## How many of `total` fireworks star number `n` (1 to 3) takes.
static func needed(n: int, total: int) -> int:
	return ceili(float(THRESHOLDS[n - 1]) * total)


static func stars_for(popped: int, total: int) -> int:
	if total > 0 and popped >= total:
		return 3 + ACE_STARS
	var n := 0
	for k in 3:
		if popped >= needed(k + 1, total):
			n = k + 1
	return n


## Pays a finished show's stars, and returns the coins.
static func pay(stars: int) -> int:
	var coins := stars * COINS_PER_STAR
	best = maxi(best, stars)
	if coins > 0:
		TSProfile.coin_count += coins
		TSAnalytics.earned("Event", "FireworksShow", coins)
	TSProfile.save()
	return coins
