class_name TSFireworksShow
extends RefCounted

## The Fireworks Show: the New Year season's bonus game, one show a day from a
## tile on Home. Thirty seconds of rockets to link by colour (TSFireworksGame);
## nothing can be lost. Stars for how many are set off, THRESHOLDS of them, and
## the Ace -- every last one -- is worth ACE_STARS more. Each star pays
## COINS_PER_STAR.

const COINS_PER_STAR := 1000
const ACE_STARS := 2
const THRESHOLDS := [0.35, 0.6, 0.85]   # the share of the show for 1, 2 and 3 stars

## The local date of the last show started, and the most stars ever earned.
static var last_day := ""
static var best := 0
## PLAYTEST: as many shows a day as you like in debug builds (the editor, a
## debug install). Never in a release build.
static var no_wait: bool = OS.is_debug_build()


static func to_save() -> Dictionary:
	return {"day": last_day, "best": best}


static func from_save(data: Dictionary) -> void:
	last_day = str(data.get("day", ""))
	best = clampi(int(data.get("best", 0)), 0, 3 + ACE_STARS)


## Whether the season has the show (and the player has got to the events).
static func is_live() -> bool:
	return TSNav.features_unlocked() and TSSeasons.wants_fireworks(TSProfile.season_theme())


## Whether today's show is still to come.
static func ready() -> bool:
	return is_live() and (no_wait or last_day != TSClock.date_string())


## Seconds until tomorrow's show.
static func wait() -> int:
	return 0 if ready() else 86400 - TSClock.local_unix() % 86400


## Starts today's show. False if it has been played.
static func start() -> bool:
	if not ready():
		return false
	last_day = TSClock.date_string()
	TSProfile.save()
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
