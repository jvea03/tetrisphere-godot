class_name TSDailyGame
extends RefCounted

## The season's daily mini-game: PLAYS goes a day, both back at local midnight,
## from a tile on Home that is there only while one is left. Each season names
## its own (its file's games.daily): the Dance-Off at New Year, Cupid's Arrow at
## Valentine's, Hat Trick in Lucky Clover, Egg Stack in Egg Hunt Meadow, Frog Hop in
## Rainforest Retreat; a season that names none has none. Every one is TRIES tries (rounds danced, arrows
## shot, hats picked, eggs dropped), COINS_EACH for each that comes off and
## COINS_ALL more for every one, so no season pays better than another. Nothing
## can be lost.

const GAMES := {
	"dance_off": {"icon": "dance", "scene": "res://scenes/dance_off.tscn", "source": "DanceOff"},
	"cupids_arrow": {"icon": "cupid", "scene": "res://scenes/cupids_arrow.tscn", "source": "CupidsArrow"},
	"hat_trick": {"icon": "hat", "scene": "res://scenes/hat_trick.tscn", "source": "HatTrick"},
	"egg_stack": {"icon": "egg_stack", "scene": "res://scenes/egg_stack.tscn", "source": "EggStack"},
	"frog_hop": {"icon": "frog_hop", "scene": "res://scenes/frog_hop.tscn", "source": "FrogHop"},
}
const PLAYS := 2
const TRIES := 10
const COINS_EACH := 100
const COINS_ALL := 500

static var day := ""            # the local date `played` counts for
static var played := 0
static var best := {}           # game -> the most tries that ever came off
static var _on := ""            # the game started and not yet paid: a season can end in the middle


static func to_save() -> Dictionary:
	return {"day": day, "played": played, "best": best}


static func from_save(data: Dictionary) -> void:
	day = str(data.get("day", ""))
	played = clampi(int(data.get("played", 0)), 0, PLAYS)
	best = (data["best"] as Dictionary).duplicate() if data.get("best") is Dictionary else {}


## This season's game, or "" if it has none.
static func kind() -> String:
	var k := TSSeasons.game_for(TSProfile.season_theme(), "daily")
	return k if GAMES.has(k) else ""


static func icon() -> String:
	return str((GAMES.get(kind(), GAMES["dance_off"]) as Dictionary)["icon"])


static func scene() -> String:
	return str((GAMES.get(kind(), GAMES["dance_off"]) as Dictionary)["scene"])


## Whether the season has one (and the player has got to the events).
static func is_live() -> bool:
	return TSNav.features_unlocked() and kind() != ""


## Goes left today. Only a later day brings them back: a clock put back doesn't.
static func left() -> int:
	return PLAYS if TSClock.date_string() > day else PLAYS - played


## Whether Home shows the tile.
static func tile_due() -> bool:
	return is_live() and left() > 0


## Whether game `k` can be started now: a screen can stay open past its season's end.
static func ready_for(k: String) -> bool:
	return tile_due() and kind() == k


## Starts a go of game `k`. It counts from the start, so leaving can't buy another.
static func start(k: String) -> bool:
	if not ready_for(k):
		return false
	var today := TSClock.date_string()
	if today > day:
		day = today
		played = 0
	played += 1
	_on = k
	TSProfile.record_quest_event("mini_game")
	TSProfile.save()
	return true


static func coins_for(score: int) -> int:
	return score * COINS_EACH + (COINS_ALL if score >= TRIES else 0)


## Pays the go that was started, and returns the coins.
static func pay(score: int) -> int:
	var coins := coins_for(score)
	best[_on] = maxi(int(best.get(_on, 0)), score)
	if coins > 0:
		TSProfile.coin_count += coins
		TSAnalytics.earned("Event", str((GAMES.get(_on, GAMES["dance_off"]) as Dictionary)["source"]), coins)
	TSProfile.save()
	return coins


## The network has confirmed the time (TSProfile.mend_clock): goes taken on a
## day still to come count as today's.
static func mend(today: String) -> void:
	if day > today:
		day = today
