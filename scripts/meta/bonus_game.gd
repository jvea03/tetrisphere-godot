class_name TSBonusGame
extends RefCounted

## The season's bonus game, waiting between levels (see due): the first on a
## tile on Home, the rest on PLAY. Each season names its own (its file's
## games.bonus): the Fireworks Show at New Year, Candy Heart Catch at
## Valentine's, Four-Leaf Frenzy in Lucky Clover, Basket Rush in Egg Hunt Meadow,
## Butterfly Loop in Rainforest Retreat; a season that names none has none. Thirty seconds; nothing can be lost.
## Stars for the share caught or set off, THRESHOLDS of it, and the Ace --
## every last one -- is worth ACE_STARS more. Each star pays COINS_PER_STAR.
## What a player has done is kept game by game, so a new season's starts fresh.

const GAMES := {
	"fireworks": {"icon": "fireworks", "scene": "res://scenes/fireworks_show.tscn", "source": "FireworksShow", "play": "SHOW!", "color": Color(0.24, 0.30, 0.66)},
	"candy_catch": {"icon": "candy", "scene": "res://scenes/candy_catch.tscn", "source": "CandyCatch", "play": "CATCH!", "color": Color(0.93, 0.42, 0.60)},
	"four_leaf": {"icon": "four_leaf", "scene": "res://scenes/four_leaf.tscn", "source": "FourLeafFrenzy", "play": "PICK!", "color": Color(0.26, 0.62, 0.38)},
	"basket_rush": {"icon": "egg_sort", "scene": "res://scenes/basket_rush.tscn", "source": "BasketRush", "play": "SORT!", "color": Color(0.58, 0.44, 0.84)},
	"butterfly_loop": {"icon": "butterfly", "scene": "res://scenes/butterfly_loop.tscn", "source": "ButterflyLoop", "play": "LOOP!", "color": Color(0.16, 0.56, 0.52)},
}
const COINS_PER_STAR := 1000
const ACE_STARS := 2
const THRESHOLDS := [0.35, 0.6, 0.85]   # the share for 1, 2 and 3 stars

## One waits between levels, like a challenge: after level FIRST_AFTER, then
## every EVERY, the first time the player passes there. The very first of a game
## a player meets is a tile on Home's left instead of on PLAY; once one has been
## finished the tile is gone for good and the rest wait on PLAY.
const FIRST_AFTER := 25
const EVERY := 20
static var records := {}         # game -> {done: the newest slot played, first: one finished, best: most stars}
static var _on := ""             # the game started and not yet paid: a season can end in the middle


static func to_save() -> Dictionary:
	return records


## `fireworks` is what 1.4.3 and before kept, when the Fireworks Show was the only one.
static func from_save(data: Dictionary, fireworks := {}) -> void:
	records = {}
	if not fireworks.is_empty() and not data.has("fireworks"):
		data = data.merged({"fireworks": fireworks})
	for k in data:
		if GAMES.has(k) and data[k] is Dictionary:
			var d: Dictionary = data[k]
			records[k] = {"done": maxi(int(d.get("done", 0)), 0), "first": bool(d.get("first", false)), "best": clampi(int(d.get("best", 0)), 0, 3 + ACE_STARS)}


static func record(k: String) -> Dictionary:
	if not records.has(k):
		records[k] = {"done": 0, "first": false, "best": 0}
	return records[k]


## This season's game, or "" if it has none.
static func kind() -> String:
	var k := TSSeasons.game_for(TSProfile.season_theme(), "bonus")
	return k if GAMES.has(k) else ""


static func _of(what: String) -> String:
	return str((GAMES.get(kind(), GAMES["fireworks"]) as Dictionary)[what])


static func icon() -> String:
	return _of("icon")


static func scene() -> String:
	return _of("scene")


## The PLAY button's word for it.
static func play_word() -> String:
	return _of("play")


## The PLAY button's colour for it.
static func play_color() -> Color:
	return (GAMES.get(kind(), GAMES["fireworks"]) as Dictionary)["color"]


## Whether the season has one (and the player has got to the events).
static func is_live() -> bool:
	return TSNav.features_unlocked() and kind() != ""


## Whether one comes after level `after`.
static func is_slot(after: int) -> bool:
	return after >= FIRST_AFTER and (after - FIRST_AFTER) % EVERY == 0


## The one waiting before the next level: the newest slot behind the player not
## yet played, or -1. A player already past one when the season starts finds it
## waiting straight away.
static func due() -> int:
	var after := TSProfile.last_level - 1
	if not is_live() or after < FIRST_AFTER:
		return -1
	var slot := after - (after - FIRST_AFTER) % EVERY
	return slot if slot > int(record(kind())["done"]) else -1


## The one waiting on PLAY (or straight after a level): the first is on the
## Home tile instead.
static func due_on_play() -> int:
	return due() if first_done() else -1


## The first one waiting, on its tile on Home's left.
static func tile_due() -> bool:
	return due() >= 0 and not first_done()


## Whether the player has finished one of this season's.
static func first_done() -> bool:
	return kind() != "" and bool(record(kind())["first"])


## Whether game `k` can be started now: a screen can stay open past its season's end.
static func ready_for(k: String) -> bool:
	return kind() == k and due() >= 0


## Starts the one of game `k` waiting. It counts as played the moment it starts,
## so leaving can't buy a second go. False if there is none.
static func start(k: String) -> bool:
	if not ready_for(k):
		return false
	var slot := due()
	_on = k
	record(_on)["done"] = slot
	TSProfile.record_quest_event("mini_game")
	return true


## The one started has been played to its end: the Home tile is gone (pay saves).
static func finish() -> void:
	record(_on)["first"] = true


## How many of `total` star number `n` (1 to 3) takes.
static func needed(n: int, total: int) -> int:
	return ceili(float(THRESHOLDS[n - 1]) * total)


static func stars_for(got: int, total: int) -> int:
	if total > 0 and got >= total:
		return 3 + ACE_STARS
	var n := 0
	for k in 3:
		if got >= needed(k + 1, total):
			n = k + 1
	return n


## Pays the stars of the one started, and returns the coins.
static func pay(stars: int) -> int:
	var coins := stars * COINS_PER_STAR
	var rec := record(_on)
	rec["best"] = maxi(int(rec["best"]), stars)
	if coins > 0:
		TSProfile.coin_count += coins
		TSAnalytics.earned("Event", str((GAMES.get(_on, GAMES["fireworks"]) as Dictionary)["source"]), coins)
	TSProfile.save()
	return coins
