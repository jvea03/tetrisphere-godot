class_name TSProfile
extends RefCounted

## The player, persisted to user://profile.cfg: identity, coins, boosters, the
## critter collection and ship parts, clubs, streaks, the simulated leaderboards,
## the Battle Pass and its quests. Everything the menus show and spend comes
## from here. Ported from Duckdoku's PlayerProfile and re-themed: ducks are
## critters (the little creatures sealed in the egg), ships are the crashed
## spaceship's parts, anchors are stars, crews are clubs, and Duckdoku's three boosters
## are the bomb, the Any Piece and Rocks.
##
## No backend: the leaderboards, clubs and club chat are simulated locally,
## the same deterministic way Duckdoku does it -- see those sections.

const SAVE_PATH := "user://profile.cfg"
## The save a date preview uses (TSClock.apply_preview): a copy of the real one
## the first time, then its own, so jumping ahead never touches the real save.
const PREVIEW_SAVE_PATH := "user://profile_preview.cfg"


static func _save_file() -> String:
	return PREVIEW_SAVE_PATH if TSClock.apply_preview() else SAVE_PATH
const SAVE_VERSION := 1
## The save is written encrypted. Obfuscation, not security -- the key ships
## in the binary -- but it stops casual coin editing.
const SAVE_KEY := "tetrisphere-profile-v1-2c9e"
const DEFAULT_NAME := "Hatchling"
const NAME_MAX_LENGTH := 18
const NAME_MIN_LENGTH := 2

## False for tests, so they never touch the player's real save.
static var persist: bool = true


## Tests and demo captures: a throwaway profile that never reads or writes the
## save, with the walkthroughs already seen and every booster in hand.
static func use_test_profile(level := 1) -> void:
	persist = false
	ensure_loaded()
	tutorial_seen = true
	intro_seen = true
	ship_story_seen = true
	review_done = true
	naming_off = true   # no name card unless a test asks for it
	notify_asked = true
	challenge_done_through = 1 << 30   # no challenge levels unless a test asks for one
	challenge_intro_seen = true
	boss_done_through = 1 << 30   # nor boss fights
	boss_tutorial_seen = true
	boss_fight_intro_seen = true
	pieces_intro_seen = true
	streak_intro_seen = true
	tie_tutorial_seen = true
	geode_tutorial_seen = true
	vine_tutorial_seen = true
	bug_tutorial_seen = true
	twin_tutorial_seen = true
	pig_tutorial_seen = true


	lock_tutorial_seen = true
	prism_tutorial_seen = true
	fog_tutorial_seen = true
	thick_fog_seen = true
	blast_tutorial_seen = true
	bomb_tutorial_seen = true
	slide_tutorial_seen = true
	goal_tutorial_seen = true
	bombs_unlocked = true
	bomb_count = 5
	swap_tutorial_seen = true
	rocks_tutorial_seen = true
	swaps_unlocked = true
	swap_count = 3
	rocks_unlocked = true
	rock_count = 2
	# A test player past the old gates has what that progress used to open.
	# A test of the new gates sets unlock_floor back to 0.
	unlock_floor = level if level >= TSNav.LEGACY_COLLECTION_UNLOCK_LEVEL else 0
	piece_counter_legacy = false
	last_level = level
	collection_gift_claimed = true   # no first visit due (TSNav.first_visit_due)
	TSTunables.apply({"weekend_star_multiplier": 1})   # so a test's stars don't depend on the day it runs

## Preset avatar ring colours to choose from on the Profile card.
const AVATAR_COLORS := [
	Color(1.00, 0.55, 0.70), # strawberry
	Color(1.00, 0.80, 0.36), # butter
	Color(0.50, 0.84, 0.62), # mint
	Color(0.52, 0.76, 0.98), # sky
	Color(0.74, 0.60, 0.95), # lilac
	Color(1.00, 0.66, 0.44), # peach
]

static var player_name: String = DEFAULT_NAME
static var avatar_index: int = 0
static var avatar_critter: int = 0 # the critter on the Home card, the Profile and the leaderboards
static var last_level: int = 1
static var coin_count: int = 0
## The Shop's daily 1,000-coin pack: claims taken today (free first, then
## ads -- see the Shop's STARTER_PACK_LIMIT) and the date they belong to.
static var starter_coin_claims: int = 0
static var starter_coin_claims_date: String = ""


## And the Shop's daily materials pack, claimed the same way, on its own count.
static var starter_material_claims: int = 0
static var starter_material_claims_date: String = ""


## Whether today's free coins or free materials in the Shop wait to be
## claimed (the Shop tab's red dot).
static func shop_free_waiting() -> bool:
	roll_starter_claims()
	return starter_coin_claims == 0 or starter_material_claims == 0


## Zeroes the daily packs' claims on the first look each day.
static func roll_starter_claims() -> void:
	var today := TSClock.date_string()
	var changed := false
	if starter_coin_claims_date != today:
		starter_coin_claims_date = today
		changed = changed or starter_coin_claims != 0
		starter_coin_claims = 0
	if starter_material_claims_date != today:
		starter_material_claims_date = today
		changed = changed or starter_material_claims != 0
		starter_material_claims = 0
	if changed:
		save()


## Rewarded ads around the game, each with its own daily cap (TSTunables
## "ad_<kind>_per_day"): "win_coins" doubles a win's coins, "chest" and "build"
## take AD_SKIP_SECONDS off a chest's or a build's timer. The mine's and the
## daily reward's doubling go by their own state, not a count.
const AD_SKIP_SECONDS := 30 * 60
static var ad_rewards_used: Dictionary = {}   # kind -> times today
static var ad_rewards_date: String = ""
static var inbox_done: Dictionary = {}   # TSInbox: message id -> collected or read


static func ad_rewards_left(kind: String) -> int:
	if ad_rewards_date != TSClock.date_string():
		ad_rewards_date = TSClock.date_string()
		ad_rewards_used = {}
	return maxi(TSTunables.get_int("ad_%s_per_day" % kind) - int(ad_rewards_used.get(kind, 0)), 0)


static func use_ad_reward(kind: String) -> void:
	ad_rewards_left(kind)   # rolls the day over
	ad_rewards_used[kind] = int(ad_rewards_used.get(kind, 0)) + 1
	save()


## The ad's half hour off a build under way (finishing it if that is all it had).
static func ad_skip_build(i: int) -> bool:
	if not is_part_building(i) or is_part_build_done(i):
		return false
	part_builds[i]["end"] = maxi(int(part_builds[i]["end"]) - AD_SKIP_SECONDS, _now_unix())
	TSAnalytics.design("Camp:Speedup:Ad:" + part_key(i))
	save()
	return true


## The Shop's No Ads pass ($4.99, $7.99 from 6 Dec 2026): every "watch an ad"
## step is skipped and its reward granted outright, and earned coins get a
## bonus on top (boost_earned_coins).
static var no_ads: bool = false
const NO_ADS_PASS_COINS := 40000 # bundled into the pass
## True once any real-money purchase has gone through. Payers are never
## offered an ad and see fewer interstitials.
static var is_payer: bool = false
## Set when a non-payer closes the win card past the interstitial gate
## instead of pressing Next Level: Home's PLAY shows that ad first.
static var interstitial_owed: bool = false
static var interstitial_win_count: int = 0
## Rewarded ads watched to the end, ever; and whether this player has been
## counted as a valuable player (TSAnalytics.valuable_player: level 10 won or
## the 3rd rewarded ad), which Google Ads can bid on.
static var rewarded_earned_count: int = 0
## Interstitials that actually went on screen, ever (not a no-fill). With
## rewarded_earned_count, reported beside each purchase. See docs/analytics.md.
static var interstitials_shown_count: int = 0
## Real-money purchases granted. A save from before this field loads as 0;
## record_purchase() then treats an existing payer's next buy as not their first.
static var purchase_count: int = 0
static var valuable_player_sent: bool = false
## level_10_won (and, through it, Meta's fb_mobile_level_achieved for level 10)
## has been emitted once. Shared by Android and iOS. A replay or a restart
## does not emit it again. Stays false until analytics are allowed, so the
## one send can wait for a later win after Allow.
static var level_10_won_sent: bool = false
## Meta's fb_mobile_tutorial_completion has been handed to the SDK once.
## Firebase's tutorial_complete still fires on every level-1 win.
static var meta_tutorial_sent: bool = false
## A watched double-coins ad whose win had no interstitial due buys off the
## next one that comes due (game.gd _take_interstitial_skip).
static var interstitial_skip: bool = false
## True from the moment an interstitial goes on screen until it closes (ads.gd),
## so an app killed mid-ad is noticed at the next launch: the ad is then owed.
static var interstitial_open: bool = false
## The last run was killed with an interstitial on screen (noticed on load,
## not saved): GameAnalytics reports it once (Ad:Interstitial:Abandoned).
static var interstitial_abandoned: bool = false
## Settings -> Share usage data (GameAnalytics, and Firebase on Android).
static var analytics_enabled: bool = true
## The answer on the consent card shown where the law asks first
## (TSPrivacyRegion): "" never asked, "yes" or "no".
static var analytics_consent: String = ""


static func no_ads_coin_bonus_percent() -> int:
	return TSTunables.get_int("no_ads_coin_bonus_percent")


static func record_purchase() -> void:
	# Already a payer, but the count was never stored (a save from before it
	# existed). This buy is not their first.
	if is_payer and purchase_count == 0:
		purchase_count = 1
	purchase_count += 1
	is_payer = true


## An interstitial went on screen. Counted whether or not analytics is on, so
## a later purchase still knows how many this player had seen.
static func note_interstitial_shown() -> void:
	interstitials_shown_count += 1
	save()


## The purchase just granted (record_purchase already ran) is this player's
## first. A report that never went through a grant counts as a first buy only
## when they have never paid.
static func purchase_was_first() -> bool:
	if purchase_count == 1:
		return true
	return purchase_count == 0 and not is_payer


## The No Ads pass price: $4.99 until the Christmas season starts (UTC day
## 20793, 6 Dec 2026), then $7.99. The stores hold the real price (the Shop
## shows theirs); this is for analytics and the Shop label before they answer.
const NO_ADS_PRICE_UP_DAY := 20793
## Tests pin the unix time (seconds) the price is read from. Negative uses the
## game's clock, TSClock.now(), so the day is UTC, the same
## instant the consoles' price change is measured from.
static var no_ads_price_unix := -1.0


static func no_ads_price_cents() -> int:
	var unix := no_ads_price_unix if no_ads_price_unix >= 0.0 else TSClock.now()
	return 799 if int(unix / 86400.0) >= NO_ADS_PRICE_UP_DAY else 499


## "$4.99" or "$7.99": the label shown before the store has answered.
static func no_ads_price_label() -> String:
	return "$%.2f" % (no_ads_price_cents() / 100.0)


## Grants the No Ads pass and its coin bundle (bought, not earned, so no bonus).
# -- memberships ---------------------------------------------------------------
# Lifetime Shop memberships (non-consumable, like the No Ads pass): each pays a
# one-time bundle when bought, then keeps giving: a daily gift by mail (TSInbox:
# one a day the game is opened). Coin Club and Material Club also add
# MEMBER_WIN_BONUS_PERCENT to what a level win pays; Time Saver takes
# MEMBER_TIME_PERCENT off chest unlocks (TSChests.timer_discount_percent) and
# camp and ship builds (part_build_seconds).
const MEMBERSHIPS := {
	"coins": {"name": "Coin Club", "coins": 40000, "daily": {"coins": 1000}},
	"materials": {"name": "Material Club", "materials": 4000, "daily": {"materials": 500}},
	"time": {"name": "Time Saver", "skips": 1000, "daily": {"skips": 50}},
}
const MEMBER_WIN_BONUS_PERCENT := 5
const MEMBER_TIME_PERCENT := 10

static var memberships: Array = []   # the kinds owned: "coins", "materials", "time"


static func has_membership(kind: String) -> bool:
	return memberships.has(kind)


## A membership bought (or restored on a new install): its bundle, once.
static func buy_membership(kind: String) -> void:
	if has_membership(kind) or not MEMBERSHIPS.has(kind):
		return
	memberships.append(kind)
	is_payer = true
	var m: Dictionary = MEMBERSHIPS[kind]
	coin_count += int(m.get("coins", 0))
	add_materials(int(m.get("materials", 0)))
	time_skips += int(m.get("skips", 0))
	TSAnalytics.earned("Shop", "Membership", int(m.get("coins", 0)), int(m.get("materials", 0)))
	save()


static func buy_no_ads_pass() -> void:
	if no_ads:
		return
	no_ads = true
	is_payer = true
	coin_count += NO_ADS_PASS_COINS
	TSAnalytics.earned("Shop", "NoAdsPass", NO_ADS_PASS_COINS)
	save()


# -- bombs -----------------------------------------------------------------
# The first booster. Bombs are kept between balls and aren't earned in play:
# they come from the level 3 lesson, the streaks, the Battle Pass, the
# Shop's packs, and an empty bomb button's ad or coin buy.

const BOMB_PACK_AMOUNT := 5
const BOMB_UNLOCK_LEVEL := 3        # taught there, after sliding at level 2
const BOMB_UNLOCK_GRANT := 3

static var bomb_count: int = 0
static var bombs_unlocked: bool = false


static func bomb_pack_cost() -> int:
	return TSTunables.get_int("bomb_pack_cost")


static func bomb_buy_count() -> int:
	return TSTunables.get_int("bomb_buy_count")


## The mid-game buy is the Shop's five-pack pro rata.
static func bomb_buy_cost() -> int:
	return booster_buy_cost("bomb")


## Grants each booster's starting stock once the level that brings it is
## reached: bombs, then the Any Piece, then Rocks.
static func note_level_started(level: int) -> void:
	var changed := false
	for id in BOOSTERS:
		if level >= booster_unlock_level(id) and not booster_unlocked(id):
			add_boosters(id, booster_unlock_grant(id))
			changed = true
	if changed:
		save()


# -- the Any Piece and Rocks ----------------------------------------------
# Two more boosters, kept, earned and bought like bombs. The Any Piece turns
# the piece you hold into a wild block that matches whatever it touches;
# Rocks fire two rocks, each finishing a match on the biggest near-match
# showing (see TSBoard.wild_kind and rock_targets). Each has its own count,
# unlock level and walkthrough. BOOSTERS lists all three by id, for the code
# that treats them alike (the empty-booster card, unlocks, the Shop).

const BOOSTERS := ["bomb", "swap", "rocks"]
const BOOSTER_NAMES := {   # title, one, many
	"bomb": ["Bomb", "bomb", "bombs"],
	"swap": ["Any Piece", "Any Piece", "Any Pieces"],   # id kept from when it was the Swap, so saves carry over
	"rocks": ["Rocks", "rock shot", "rock shots"],
}
const SWAP_UNLOCK_LEVEL := 6   # a few eggs after bombs, on its own
const SWAP_UNLOCK_GRANT := 3
const ROCKS_UNLOCK_LEVEL := 13  # after the piece counter and the first tie-downs
const ROCKS_UNLOCK_GRANT := 2
## Where these used to arrive. A save that had already reached them keeps the
## booster (the unlocked flag); these are only for a save that passed the old
## level without the flag.
const LEGACY_SWAP_UNLOCK_LEVEL := 4
const LEGACY_ROCKS_UNLOCK_LEVEL := 8

static var swap_count: int = 0
static var swaps_unlocked: bool = false
static var swap_tutorial_seen: bool = false
static var rock_count: int = 0          # rock shots: each fires two rocks
static var rocks_unlocked: bool = false
static var rocks_tutorial_seen: bool = false


static func booster_count(id: String) -> int:
	match id:
		"swap": return swap_count
		"rocks": return rock_count
	return bomb_count


static func booster_unlocked(id: String) -> bool:
	match id:
		"swap": return swaps_unlocked
		"rocks": return rocks_unlocked
	return bombs_unlocked


static func booster_unlock_level(id: String) -> int:
	match id:
		"swap": return SWAP_UNLOCK_LEVEL
		"rocks": return ROCKS_UNLOCK_LEVEL
	return BOMB_UNLOCK_LEVEL


static func booster_unlock_grant(id: String) -> int:
	match id:
		"swap": return SWAP_UNLOCK_GRANT
		"rocks": return ROCKS_UNLOCK_GRANT
	return BOMB_UNLOCK_GRANT


## Adds (or, with a negative n, spends) boosters; having any unlocks them.
static func add_boosters(id: String, n: int) -> void:
	match id:
		"swap":
			swap_count = maxi(0, swap_count + n)
			swaps_unlocked = true
		"rocks":
			rock_count = maxi(0, rock_count + n)
			rocks_unlocked = true
		_:
			bomb_count = maxi(0, bomb_count + n)
			bombs_unlocked = true


static func booster_pack_cost(id: String) -> int:
	return TSTunables.get_int(id + "_pack_cost")


static func booster_buy_count(id: String) -> int:
	return TSTunables.get_int(id + "_buy_count")


## The mid-game buy is the Shop's five-pack pro rata, for every booster.
static func booster_buy_cost(id: String) -> int:
	@warning_ignore("integer_division")
	return booster_pack_cost(id) * booster_buy_count(id) / BOMB_PACK_AMOUNT


## How far an older save had got when these gates moved. 0 for a new player
## and for a save written by this cadence. collection/features/daily stay open
## when this is past the old gate (TSNav.LEGACY_*), even though last_level is
## still short of the new one.
const UNLOCK_CADENCE := 2
static var unlock_floor: int = 0
## True when this save already played with the piece counter from level 6.
## New players meet it later (TSLevels.UNLIMITED_PIECES_THROUGH).
static var piece_counter_legacy: bool = false

static var tutorial_seen: bool = false # the Level 1 walkthrough, once ever
static var intro_seen: bool = false # the crash cutscene, once, after the first Level 1 win
## True only on a save created by this version's first launch. Older saves
## stay false, so a player who already started is not shown the cutscene late.
static var cutscene_after_win: bool = false
static var first_open_noted: bool = false # GameAnalytics FirstRun:Open, once
static var first_session_ended: bool = false # first_session_end, once
static var goal_tutorial_seen: bool = false # level 1's goal card, once, after the first pop


## The crash cutscene is due: this install was told to play it after Level 1,
## that win has happened (last_level has moved on), and it has not played.
static func cutscene_due() -> bool:
	return cutscene_after_win and not intro_seen and last_level > 1


## Still on the path to the first Level 1 win. Ads, the analytics question and
## the reminder ask wait until this is false.
static func before_first_win() -> bool:
	return last_level <= 1
static var tie_tutorial_seen: bool = false # the tie-down walkthrough, once, on the first egg with them
static var geode_tutorial_seen: bool = false # the geode walkthrough, once, on the first egg with them
static var bug_tutorial_seen: bool = false # the ladybug card, once, on the first egg with one
static var twin_tutorial_seen: bool = false # the Sleepy Twins card, once, on the first egg with one
static var pig_tutorial_seen: bool = false # the Piggy Bank card, once, on the first egg with one


static var vine_tutorial_seen: bool = false # the creeping-vines card, once, on the first egg with them
static var lock_tutorial_seen: bool = false # the lock-and-key card, once, on the first egg with padlocks
static var prism_tutorial_seen: bool = false # the prism card, once, on the first egg with prisms
static var fog_tutorial_seen: bool = false # the fog card, once, on the first egg with fog
static var thick_fog_seen: bool = false # the card on the first fog level (TSLevels.is_fog_level)
static var blast_tutorial_seen: bool = false # the bombs card, once, on the first egg with bombs
static var bomb_tutorial_seen: bool = false # the bomb walkthrough, once, when bombs arrive
static var slide_tutorial_seen: bool = false # the sliding walkthrough, once, at level 2
static var club_intro_seen: bool = false
static var collection_tutorial_seen: bool = false
static var daily_callout_seen: bool = false
## Test profiles are never asked to name themselves unless a test sets this false.
static var naming_off: bool = false
## The key (Online.name_key) of the name the server holds for this player.
static var name_claim: String = ""
static var name_taken: bool = false   # somebody else has player_name: choose another
static var name_later: bool = false    # this run only (not saved)
static var ship_story_seen: bool = false   # the first Home visit's "we have to rebuild the camp and ship", once
static var camp_callout_seen: bool = false   # Home's one-time pointer to the camp's build nodes

# The rating ask: Home offers the Play listing's review page a few times, well
# apart, on the way back from a win -- and never again once they've rated it
# or said no thanks.
const REVIEW_FIRST_LEVEL := 12
const REVIEW_GAP := 25
const REVIEW_MAX_ASKS := 3
static var review_next_level: int = REVIEW_FIRST_LEVEL
static var review_asks: int = 0
static var review_done: bool = false


static var won_since_home: bool = false   # a level won since Home last showed (not saved): the happy moment to ask


static func review_due() -> bool:
	return won_since_home and not review_done and review_asks < REVIEW_MAX_ASKS and last_level >= review_next_level


## Called as the ask goes up: counted whatever they answer, so closing it with
## Back is a "maybe later" too.
static func note_review_asked() -> void:
	review_asks += 1
	review_next_level = last_level + REVIEW_GAP
	save()
static var home_tutorial_seen: bool = false
static var collection_gift_claimed: bool = false
static var _loaded: bool = false

# -- audio/haptics toggles (Settings) ---------------------------------------
static var music_enabled: bool = true   # music_volume > 0 (kept for older saves)
static var sfx_enabled: bool = true     # sfx_volume > 0
static var music_volume: float = 1.0    # 0..1, Settings' slider: 0 is off
static var sfx_volume: float = 1.0
static var haptics_enabled: bool = true
static var language := ""   # picked in Settings (TSLang): "en", "es" or "fr"; "" for none picked
static var notifications_enabled: bool = true   # reminders (scripts/meta/notify.gd)
static var notify_asked: bool = false   # Home's "want reminders?" ask, once


## Settings toggles by name ("music_enabled", "sfx_enabled", "haptics_enabled",
## "notifications_enabled").
static func get_toggle(name: String) -> bool:
	match name:
		"music_enabled": return music_enabled
		"sfx_enabled": return sfx_enabled
		"haptics_enabled": return haptics_enabled
		"notifications_enabled": return notifications_enabled
		"analytics_enabled": return TSPrivacyRegion.switch_state()
	return false


## Settings' volume sliders, by name ("music", "sfx"): 0 to 1, 0 being off.
static func get_volume(name: String) -> float:
	return music_volume if name == "music" else sfx_volume


static func set_volume(name: String, v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if name == "music":
		music_volume = v
		music_enabled = v > 0.0
	else:
		sfx_volume = v
		sfx_enabled = v > 0.0


static func set_toggle(name: String, on: bool) -> void:
	match name:
		"music_enabled": music_enabled = on
		"sfx_enabled": sfx_enabled = on
		"haptics_enabled": haptics_enabled = on
		"notifications_enabled": notifications_enabled = on
		"analytics_enabled":
			# Settings -> Share usage data. On is a yes wherever the law asks
			# first (and undoes an earlier no); off stops everything.
			analytics_enabled = on
			if on and (TSPrivacyRegion.is_regulated() or analytics_consent == "no"):
				analytics_consent = "yes"
	save()

# -- critters (Collection) ---------------------------------------------------
# Each critter is a sticker, icons/critters/NNN.png (cut from the sheets in
# art/critter_sheets/ by tools/cut_critters.gd); its colour is the sticker's
# body colour, for its Collection tile and the egg's glowing core. Rarity sets
# its price, its level-up base and how many collection points each level is
# worth. Critter 0, Blu -- the creature from the first ball -- starts owned.
enum Rarity { COMMON, RARE, EPIC, LEGENDARY }
const RARITY_NAMES := ["Common", "Rare", "Epic", "Legendary"]
const CRITTER_RARITY_COST := [4500, 13500, 36000, 90000]   # -10% (was 5000, 15000, 40000, 100000)
const CRITTER_RARITY_POINTS := [5, 8, 12, 20]
const CRITTER_UNLOCK_COST := 4500   # a Common critter (CRITTER_RARITY_COST[0])

## {name (its key: critter_key), nick (what players see, where it has one:
## critter_name), art: its sticker number, color, rarity, hidden}. A hidden critter is
## saved for a later release: it is not in the Collection (unless already
## owned), can't be bought, and never stands in for a club mate or rival.
const CRITTERS := [
	{"name": "Blu", "art": 49, "color": Color(0.78, 0.91, 0.98), "rarity": Rarity.COMMON},
	{"name": "Gardy", "art": 0, "color": Color(0.99, 0.84, 0.71), "rarity": Rarity.COMMON},
	{"name": "Ghosty", "art": 1, "color": Color(0.98, 0.96, 0.98), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Ginger", "art": 2, "color": Color(0.80, 0.53, 0.33), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Goldie", "art": 3, "color": Color(0.99, 0.85, 0.33), "rarity": Rarity.LEGENDARY},
	{"name": "Grad", "nick": "Grad Gracie", "art": 4, "color": Color(0.99, 0.93, 0.85), "rarity": Rarity.COMMON},
	{"name": "Granny", "nick": "Granny Gwen", "art": 5, "color": Color(0.99, 0.80, 0.65), "rarity": Rarity.RARE},
	{"name": "Grandpa", "nick": "Grandpa Gus", "art": 6, "color": Color(0.99, 0.83, 0.70), "rarity": Rarity.RARE},
	{"name": "Sprout", "art": 7, "color": Color(0.80, 0.89, 0.53), "rarity": Rarity.COMMON},
	{"name": "Skater", "nick": "Skater Sky", "art": 8, "color": Color(0.78, 0.90, 0.97), "rarity": Rarity.RARE},
	{"name": "King", "nick": "King Kip", "art": 9, "color": Color(0.99, 0.94, 0.82), "rarity": Rarity.LEGENDARY},
	{"name": "Smooch", "art": 10, "color": Color(0.99, 0.80, 0.84), "rarity": Rarity.COMMON},
	{"name": "Knight", "nick": "Sir Nibbles", "art": 11, "color": Color(0.99, 0.80, 0.68), "rarity": Rarity.EPIC},
	{"name": "Knitter", "nick": "Knitter Kit", "art": 12, "color": Color(0.99, 0.95, 0.90), "rarity": Rarity.COMMON},
	{"name": "Postie", "nick": "Postie Pete", "art": 13, "color": Color(0.80, 0.91, 0.97), "rarity": Rarity.COMMON},
	{"name": "Mermaid", "nick": "Mermaid Marina", "art": 14, "color": Color(0.99, 0.82, 0.71), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Mama", "nick": "Mama Mabel", "art": 15, "color": Color(0.99, 0.79, 0.65), "rarity": Rarity.RARE},
	{"name": "Rawr", "art": 16, "color": Color(0.99, 0.86, 0.42), "rarity": Rarity.EPIC},
	{"name": "Popcorn", "art": 17, "color": Color(0.99, 0.92, 0.82), "rarity": Rarity.COMMON},
	{"name": "Nurse", "nick": "Nurse Nellie", "art": 18, "color": Color(0.99, 0.85, 0.86), "rarity": Rarity.COMMON},
	{"name": "Panda", "nick": "Panda Mochi", "art": 19, "color": Color(0.98, 0.98, 0.97), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Pie", "nick": "Pie Patty", "art": 20, "color": Color(0.99, 0.75, 0.49), "rarity": Rarity.COMMON, "hidden": true},
	{"name": "Dino", "nick": "Dino Dot", "art": 21, "color": Color(0.75, 0.91, 0.61), "rarity": Rarity.RARE},
	{"name": "Director", "nick": "Director Dex", "art": 22, "color": Color(0.99, 0.84, 0.74), "rarity": Rarity.COMMON},
	{"name": "Doc", "nick": "Doc Hart", "art": 23, "color": Color(0.78, 0.93, 0.98), "rarity": Rarity.COMMON},
	{"name": "Puppy", "nick": "Puppy Pickles", "art": 24, "color": Color(0.99, 0.96, 0.91), "rarity": Rarity.COMMON},
	{"name": "Donkey", "nick": "Donkey Dusty", "art": 25, "color": Color(0.77, 0.72, 0.72), "rarity": Rarity.COMMON},
	{"name": "Donut", "nick": "Donut Sprinkles", "art": 26, "color": Color(0.99, 0.75, 0.49), "rarity": Rarity.RARE},
	{"name": "Dragon", "nick": "Dragon Ember", "art": 27, "color": Color(0.99, 0.93, 0.77), "rarity": Rarity.LEGENDARY},
	{"name": "Elf", "nick": "Elf Jingle", "art": 28, "color": Color(0.99, 0.84, 0.74), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Fairy", "nick": "Fairy Fizz", "art": 29, "color": Color(0.99, 0.83, 0.85), "rarity": Rarity.EPIC},
	{"name": "Autumn", "nick": "Autumn Maple", "art": 30, "color": Color(0.99, 0.67, 0.24), "rarity": Rarity.RARE},
	{"name": "Firework", "nick": "Firework Flick", "art": 31, "color": Color(0.18, 0.28, 0.53), "rarity": Rarity.EPIC},
	{"name": "Capy", "art": 32, "color": Color(0.91, 0.65, 0.44), "rarity": Rarity.RARE},
	{"name": "Kitty", "nick": "Kitty Cleo", "art": 33, "color": Color(0.99, 0.97, 0.92), "rarity": Rarity.RARE},
	{"name": "Chick", "nick": "Chick Peep", "art": 34, "color": Color(0.99, 0.95, 0.67), "rarity": Rarity.COMMON},
	{"name": "Choco", "art": 35, "color": Color(0.76, 0.51, 0.39), "rarity": Rarity.COMMON},
	{"name": "Cocoa", "art": 36, "color": Color(0.99, 0.96, 0.91), "rarity": Rarity.COMMON},
	{"name": "Cinnamon", "art": 37, "color": Color(0.99, 0.72, 0.49), "rarity": Rarity.COMMON},
	{"name": "Scrubby", "art": 38, "color": Color(0.76, 0.92, 0.98), "rarity": Rarity.COMMON},
	{"name": "Builder", "nick": "Builder Bo", "art": 39, "color": Color(0.99, 0.78, 0.62), "rarity": Rarity.COMMON},
	{"name": "Moo", "art": 40, "color": Color(0.99, 0.97, 0.92), "rarity": Rarity.COMMON},
	{"name": "Cupid", "nick": "Cupid Cooper", "art": 41, "color": Color(0.99, 0.85, 0.88), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Gent", "nick": "Gent Gilbert", "art": 42, "color": Color(0.76, 0.92, 0.98), "rarity": Rarity.COMMON},
	{"name": "Artist", "nick": "Artist Arlo", "art": 43, "color": Color(0.99, 0.94, 0.87), "rarity": Rarity.COMMON},
	{"name": "Baby", "nick": "Baby Button", "art": 44, "color": Color(0.99, 0.99, 0.99), "rarity": Rarity.COMMON},
	{"name": "Chef", "nick": "Chef Basil", "art": 45, "color": Color(0.99, 0.78, 0.58), "rarity": Rarity.COMMON},
	{"name": "Biker", "nick": "Biker Benny", "art": 46, "color": Color(0.78, 0.91, 0.98), "rarity": Rarity.COMMON},
	{"name": "Explorer", "nick": "Explorer Ellie", "art": 47, "color": Color(0.99, 0.93, 0.86), "rarity": Rarity.RARE},
	{"name": "Party", "nick": "Party Penny", "art": 48, "color": Color(0.99, 0.82, 0.86), "rarity": Rarity.RARE},
	{"name": "Buff", "art": 50, "color": Color(0.93, 0.65, 0.39), "rarity": Rarity.COMMON},
	{"name": "Camo", "art": 51, "color": Color(0.99, 0.90, 0.73), "rarity": Rarity.RARE},
	{"name": "Camper", "nick": "Camper Cam", "art": 52, "color": Color(0.99, 0.72, 0.41), "rarity": Rarity.EPIC},
	{"name": "Pirate", "nick": "Pirate Pip", "art": 53, "color": Color(0.99, 0.93, 0.86), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Imp", "nick": "Imp Puck", "art": 54, "color": Color(0.83, 0.67, 0.87), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Shadow", "nick": "Shadow Nyx", "art": 55, "color": Color(0.36, 0.29, 0.31), "rarity": Rarity.LEGENDARY, "hidden": true},
	{"name": "Flurry", "art": 56, "color": Color(0.83, 0.93, 0.98), "rarity": Rarity.RARE},
	{"name": "Witch", "nick": "Witch Hazel", "art": 57, "color": Color(0.99, 0.93, 0.80), "rarity": Rarity.EPIC},
	{"name": "Wizard", "nick": "Wizard Merl", "art": 58, "color": Color(0.83, 0.93, 0.98), "rarity": Rarity.LEGENDARY, "hidden": true},
	{"name": "Wrench", "art": 59, "color": Color(0.99, 0.86, 0.41), "rarity": Rarity.COMMON},
	{"name": "Mayor", "nick": "Mayor Maxwell", "art": 60, "color": Color(0.99, 0.85, 0.73), "rarity": Rarity.RARE},
	{"name": "Boss", "nick": "Boss Bruno", "art": 61, "color": Color(0.99, 0.85, 0.74), "rarity": Rarity.COMMON},
	{"name": "Dentist", "nick": "Dr. Floss", "art": 62, "color": Color(0.98, 0.98, 0.98), "rarity": Rarity.COMMON},
	{"name": "Medic", "nick": "Medic Mel", "art": 63, "color": Color(0.99, 0.83, 0.85), "rarity": Rarity.COMMON},
	{"name": "Sharky", "art": 64, "color": Color(0.86, 0.93, 0.98), "rarity": Rarity.RARE},
	{"name": "Pearl", "art": 65, "color": Color(0.87, 0.87, 0.88), "rarity": Rarity.EPIC},
	{"name": "Skier", "nick": "Skier Sasha", "art": 66, "color": Color(0.99, 0.81, 0.65), "rarity": Rarity.COMMON},
	{"name": "Sledder", "nick": "Sledder Sully", "art": 67, "color": Color(0.99, 0.97, 0.93), "rarity": Rarity.COMMON, "hidden": true},
	{"name": "S'more", "art": 68, "color": Color(0.99, 0.82, 0.66), "rarity": Rarity.RARE},
	{"name": "Boarder", "nick": "Boarder Bodhi", "art": 69, "color": Color(0.80, 0.92, 0.98), "rarity": Rarity.COMMON},
	{"name": "Snowman", "nick": "Snowman Frosty", "art": 70, "color": Color(0.99, 0.99, 0.99), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Frost Queen", "nick": "Queen Crystal", "art": 71, "color": Color(0.82, 0.95, 0.99), "rarity": Rarity.LEGENDARY, "hidden": true},
	{"name": "Blossom", "art": 72, "color": Color(0.99, 0.86, 0.87), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Berry", "art": 73, "color": Color(0.99, 0.31, 0.29), "rarity": Rarity.RARE},
	{"name": "Sunny", "art": 74, "color": Color(0.99, 0.91, 0.48), "rarity": Rarity.RARE},
	{"name": "Shades", "art": 75, "color": Color(0.99, 0.96, 0.91), "rarity": Rarity.COMMON},
	{"name": "Zippy", "art": 76, "color": Color(0.78, 0.91, 0.98), "rarity": Rarity.EPIC},
	{"name": "Violet", "art": 77, "color": Color(0.98, 0.80, 0.85), "rarity": Rarity.RARE},
	{"name": "Super Pup", "nick": "Super Pup Ace", "art": 78, "color": Color(0.99, 0.96, 0.90), "rarity": Rarity.RARE},
	{"name": "Whiskers", "art": 79, "color": Color(0.99, 0.96, 0.91), "rarity": Rarity.RARE},
	{"name": "Surfer", "nick": "Surfer Kai", "art": 80, "color": Color(0.72, 0.91, 0.98), "rarity": Rarity.COMMON, "hidden": true},
	{"name": "Tourist", "nick": "Tourist Tilly", "art": 81, "color": Color(0.91, 0.67, 0.47), "rarity": Rarity.COMMON},
	{"name": "Turkey", "nick": "Turkey Tom", "art": 82, "color": Color(0.80, 0.55, 0.37), "rarity": Rarity.LEGENDARY},
	{"name": "Drizzle", "art": 83, "color": Color(0.88, 0.94, 0.98), "rarity": Rarity.COMMON},
	{"name": "Puddles", "art": 84, "color": Color(0.99, 0.95, 0.91), "rarity": Rarity.COMMON},
	{"name": "Bookworm", "nick": "Bookworm Bea", "art": 85, "color": Color(0.99, 0.96, 0.91), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Hood", "nick": "Hood Ruby", "art": 86, "color": Color(0.99, 0.95, 0.90), "rarity": Rarity.RARE},
	{"name": "Rosie", "art": 87, "color": Color(0.99, 0.83, 0.85), "rarity": Rarity.RARE},
	{"name": "Rudy", "art": 88, "color": Color(0.84, 0.61, 0.45), "rarity": Rarity.EPIC},
	{"name": "Jogger", "nick": "Jogger Jo", "art": 89, "color": Color(0.83, 0.93, 0.98), "rarity": Rarity.COMMON},
	{"name": "Sailor", "nick": "Sailor Salty", "art": 90, "color": Color(0.99, 0.96, 0.91), "rarity": Rarity.COMMON},
	{"name": "Santa", "nick": "Santa Nick", "art": 91, "color": Color(0.99, 0.98, 0.96), "rarity": Rarity.LEGENDARY, "hidden": true},
	{"name": "Labby", "art": 92, "color": Color(0.80, 0.90, 0.63), "rarity": Rarity.COMMON},
	{"name": "Diver", "nick": "Diver Finn", "art": 93, "color": Color(0.73, 0.89, 0.98), "rarity": Rarity.COMMON},
	{"name": "Piggy", "art": 94, "color": Color(0.99, 0.80, 0.84), "rarity": Rarity.COMMON},
	{"name": "Pilgrim", "nick": "Pilgrim Prudence", "art": 95, "color": Color(0.99, 0.81, 0.67), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Captain", "nick": "Captain Comet", "art": 96, "color": Color(0.76, 0.92, 0.98), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Polar", "nick": "Polar Snowy", "art": 97, "color": Color(0.99, 0.96, 0.93), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Groovy", "art": 98, "color": Color(0.97, 0.90, 0.35), "rarity": Rarity.EPIC},
	{"name": "Patch", "art": 99, "color": Color(0.99, 0.55, 0.16), "rarity": Rarity.COMMON},
	{"name": "Mischief", "art": 100, "color": Color(0.86, 0.67, 0.92), "rarity": Rarity.RARE},
	{"name": "Princess", "nick": "Princess Petal", "art": 101, "color": Color(0.99, 0.89, 0.80), "rarity": Rarity.LEGENDARY},
	{"name": "Bunny", "nick": "Bunny Hops", "art": 102, "color": Color(0.99, 0.96, 0.93), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Rainbow", "nick": "Rainbow Iris", "art": 103, "color": Color(0.80, 0.94, 0.99), "rarity": Rarity.LEGENDARY},
	# Season 5, Lucky Clover (Feb 23, 2027): appended so index == art number.
	# Not in a Battle Pass track yet; the season's pack wires them in.
	{"name": "Clover", "art": 104, "color": Color(0.58, 0.87, 0.64), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Mossy", "art": 105, "color": Color(0.78, 0.84, 0.71), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Lucky Charm", "nick": "Lucky Lou", "art": 106, "color": Color(0.99, 0.80, 0.65), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Gold Keeper", "nick": "Keeper Fergus", "art": 107, "color": Color(0.99, 0.93, 0.85), "rarity": Rarity.LEGENDARY, "hidden": true},
	{"name": "Shamrock", "art": 108, "color": Color(0.72, 0.89, 0.56), "rarity": Rarity.RARE, "hidden": true},   # S5 trophy
	# Season 6, Egg Hunt Meadow (Mar 23, 2027): appended in order, index == art number.
	{"name": "Lambkin", "art": 109, "color": Color(0.99, 0.94, 0.88), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Jelly Bean", "art": 110, "color": Color(0.80, 0.66, 0.94), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Egg Hunter", "nick": "Hunter Ivy", "art": 111, "color": Color(0.99, 0.82, 0.68), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Eggbert", "art": 112, "color": Color(0.99, 0.95, 0.86), "rarity": Rarity.LEGENDARY, "hidden": true},
	{"name": "Daffodil", "art": 113, "color": Color(0.99, 0.90, 0.50), "rarity": Rarity.RARE, "hidden": true},   # S6 trophy
	# Season 7, Rainforest Retreat (Apr 20, 2027): appended in order, index == art number.
	{"name": "Ribbit", "art": 114, "color": Color(0.99, 0.55, 0.45), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Fern", "art": 115, "color": Color(0.36, 0.70, 0.66), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Toucan", "nick": "Toucan Tico", "art": 116, "color": Color(0.22, 0.24, 0.36), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Canopy King", "nick": "King Lazlo", "art": 117, "color": Color(0.78, 0.55, 0.38), "rarity": Rarity.LEGENDARY, "hidden": true},
	{"name": "Sprig", "art": 118, "color": Color(0.80, 0.70, 0.96), "rarity": Rarity.RARE, "hidden": true},   # S7 trophy
	# Season 8, Sunny Shores (May 18, 2027): appended in order, index == art number.
	{"name": "Sandy", "art": 119, "color": Color(0.95, 0.83, 0.61), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Crabby", "art": 120, "color": Color(0.97, 0.50, 0.43), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Lifeguard", "nick": "Lifeguard Lu", "art": 121, "color": Color(0.99, 0.80, 0.67), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Wavey", "art": 122, "color": Color(0.36, 0.81, 0.88), "rarity": Rarity.LEGENDARY, "hidden": true},
	{"name": "Shelly", "art": 123, "color": Color(0.98, 0.80, 0.84), "rarity": Rarity.RARE, "hidden": true},   # S8 trophy
	# Season 9, Summer Fair (Jun 15, 2027): appended in order, index == art number.
	{"name": "Popper", "art": 124, "color": Color(1.00, 0.48, 0.56), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Cotton", "art": 125, "color": Color(1.00, 0.72, 0.82), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Juggler", "nick": "Juggler Jax", "art": 126, "color": Color(0.56, 0.85, 0.78), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Carnival King", "nick": "King Barnaby", "art": 127, "color": Color(0.99, 0.93, 0.85), "rarity": Rarity.LEGENDARY, "hidden": true},
	{"name": "Ferris", "art": 128, "color": Color(1.00, 0.88, 0.55), "rarity": Rarity.RARE, "hidden": true},   # S9 trophy
	# Season 10, Dino Dig (Jul 13, 2027): appended in order, index == art number.
	{"name": "Stego", "art": 129, "color": Color(0.56, 0.72, 0.94), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Ptero", "art": 130, "color": Color(0.98, 0.71, 0.63), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Digger", "nick": "Digger Dug", "art": 131, "color": Color(0.70, 0.66, 0.79), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Rexy", "art": 132, "color": Color(0.93, 0.58, 0.38), "rarity": Rarity.LEGENDARY, "hidden": true},
	{"name": "Amber", "art": 133, "color": Color(0.96, 0.69, 0.26), "rarity": Rarity.RARE, "hidden": true},   # S10 trophy
	# Season 11, School Days (Aug 10, 2027): appended in order, index == art number.
	{"name": "Crayon", "art": 134, "color": Color(0.80, 0.70, 0.96), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Doodle", "art": 135, "color": Color(0.97, 0.96, 0.92), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Teacher", "nick": "Miss Apple", "art": 136, "color": Color(0.99, 0.78, 0.82), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Professor", "nick": "Professor Hoot", "art": 137, "color": Color(0.86, 0.70, 0.52), "rarity": Rarity.LEGENDARY, "hidden": true},
	{"name": "Scout", "art": 138, "color": Color(0.70, 0.90, 0.84), "rarity": Rarity.RARE, "hidden": true},   # S11 trophy
	# Season 12, Pirate Cove (Sep 7, 2027): appended in order, index == art number.
	{"name": "Matey", "art": 139, "color": Color(0.80, 0.65, 0.48), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Parrot", "nick": "Parrot Polly", "art": 140, "color": Color(0.60, 0.80, 0.97), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Krakie", "art": 141, "color": Color(0.68, 0.62, 0.92), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Admiral", "nick": "Admiral Nelson", "art": 142, "color": Color(0.82, 0.66, 0.58), "rarity": Rarity.LEGENDARY, "hidden": true},
	{"name": "Deckhand", "nick": "Deckhand Dewey", "art": 143, "color": Color(0.99, 0.72, 0.58), "rarity": Rarity.RARE, "hidden": true},   # S12 trophy
	# Season 13, Spooky Hollow (Oct 5, 2027): appended in order, index == art number.
	{"name": "Bat", "nick": "Bat Bitsy", "art": 144, "color": Color(0.80, 0.67, 0.55), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Webster", "art": 145, "color": Color(0.83, 0.72, 0.92), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Candy Corn", "art": 146, "color": Color(1.00, 0.85, 0.45), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Count Fluff", "art": 147, "color": Color(0.55, 0.50, 0.75), "rarity": Rarity.LEGENDARY, "hidden": true},
	{"name": "Pumpkin Pal", "nick": "Pumpkin Jack", "art": 148, "color": Color(0.99, 0.93, 0.88), "rarity": Rarity.RARE, "hidden": true},   # S13 trophy
	# Season 14, Harvest Feast (Nov 2, 2027): appended in order, index == art number.
	{"name": "Acorn", "art": 149, "color": Color(0.90, 0.72, 0.45), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Corn Cob", "art": 150, "color": Color(1.00, 0.90, 0.45), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Farmer", "nick": "Farmer Hank", "art": 151, "color": Color(0.99, 0.92, 0.80), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Harvest Queen", "nick": "Queen Marigold", "art": 152, "color": Color(0.80, 0.40, 0.45), "rarity": Rarity.LEGENDARY, "hidden": true},
	{"name": "Scarecrow", "nick": "Scarecrow Sam", "art": 153, "color": Color(0.90, 0.80, 0.60), "rarity": Rarity.RARE, "hidden": true},   # S14 trophy
	# Season 15, North Pole Workshop (Nov 30, 2027): appended in order, index == art number.
	{"name": "Peppermint", "art": 154, "color": Color(0.98, 0.60, 0.65), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Tinsel", "art": 155, "color": Color(0.82, 0.84, 0.97), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Toy Maker", "nick": "Maker Toby", "art": 156, "color": Color(0.95, 0.84, 0.65), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Nutcracker", "nick": "Nutcracker Nils", "art": 157, "color": Color(0.38, 0.55, 0.88), "rarity": Rarity.LEGENDARY, "hidden": true},
	{"name": "Mittens", "art": 158, "color": Color(0.62, 0.85, 0.78), "rarity": Rarity.RARE, "hidden": true},   # S15 trophy
	# Season 16, New Year 2028 Midnight Masquerade (Dec 28, 2027): appended in order, index == art number.
	{"name": "Confetti", "art": 159, "color": Color(1.00, 0.95, 0.87), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Streamer", "art": 160, "color": Color(1.00, 0.67, 0.55), "rarity": Rarity.RARE, "hidden": true},
	{"name": "Maskie", "art": 161, "color": Color(0.98, 0.70, 0.40), "rarity": Rarity.EPIC, "hidden": true},
	{"name": "Duchess", "nick": "Duchess Odette", "art": 162, "color": Color(0.97, 0.80, 0.84), "rarity": Rarity.LEGENDARY, "hidden": true},
	{"name": "Chime", "art": 163, "color": Color(1.00, 0.82, 0.30), "rarity": Rarity.RARE, "hidden": true},   # S16 trophy
]
const CRITTER_COUNT := 164

## Once bought, a critter can be levelled up to CRITTER_MAX_LEVEL.
const CRITTER_MAX_LEVEL := 10
## Four tiers across a critter's levels, each with a title in
## front of the name ("Veteran Minty"), plus star pips on the tile.
const PROGRESS_TITLES := ["", "Seasoned", "Veteran", "Master"]
const CRITTER_LEVEL_UP_BASE := [5000, 7500, 10000, 12500] # by rarity, for level 1 -> 2
const CRITTER_LEVEL_UP_STEP := 2000

static var critter_unlocked: Array = []
static var critter_level: Array = [] # 0 while locked, 1..CRITTER_MAX_LEVEL once owned
## Critters handed over elsewhere (a Battle Pass reward), not yet seen in the
## Collection: their tiles wear a "NEW" badge.
static var new_critters: Array = []

# -- the camp and the ship (built and upgraded from Home's nodes) ----------------
# The crash site on Home: a camp the critters live in, and the crashed
# spaceship. Every spot starts broken (level 0); coins build or fix it (level
# 1), then upgrade it up to PART_MAX_LEVEL, from the node floating over it on
# Home, and every stage shows at the crash site (TSShipScene) -- cold ashes to
# a bonfire, a smoking engine to rainbow thrusters. The camp comes first: the
# ship's nodes don't appear until every camp spot reaches CAMP_LEVEL_FOR_SHIP.
# None of it counts toward the collection level, which is critters only.
# `stages` names what each level looks like, broken first; `fix` is the
# price of the first step, and each upgrade after costs one more multiple of
# it. Camp spots are cheaper than ship parts.
const PARTS := [
	# the camp
	{"name": "Campfire", "group": "camp", "fix": 250, "stages": ["Cold Ashes", "Little Fire", "Stone Ring", "Cooking Pot", "Bonfire"]},
	{"name": "Tent", "group": "camp", "fix": 350, "stages": ["Torn Tarp", "Pitched", "Flag", "String Lights", "Cabin Tent"]},
	{"name": "Workbench", "group": "camp", "fix": 450, "stages": ["Loose Planks", "Workbench", "Tool Rack", "Lamp", "Striped Awning"]},
	{"name": "Garden", "group": "camp", "fix": 550, "stages": ["Bare Dirt", "Sprouts", "Flowers", "Carrots", "Pumpkins"]},
	{"name": "Well", "group": "camp", "fix": 650, "stages": ["Pile of Stones", "Stone Well", "Roof & Bucket", "Working Crank", "Flower Boxes"]},
	{"name": "Lookout", "group": "camp", "fix": 750, "stages": ["Pile of Logs", "Platform", "Ladder & Rail", "Roof", "Flag"]},
	# the ship
	{"name": "Engine", "group": "ship", "fix": 1500, "stages": ["Smoking Wreck", "Running", "Chrome Nozzle", "Twin Boosters", "Rainbow Thrusters"]},
	{"name": "Hull", "group": "ship", "fix": 2000, "stages": ["Dented & Scorched", "Patched Up", "Racing Stripe", "Star Decals", "Gold Trim"]},
	{"name": "Cockpit", "group": "ship", "fix": 2500, "stages": ["Cracked Glass", "New Glass", "Tinted Glass", "Headlamp", "Golden Frame"]},
	{"name": "Antenna", "group": "ship", "fix": 1000, "stages": ["Bent", "Straightened", "Satellite Dish", "Twin Antennas", "Glowing Orb"]},
	{"name": "Fins", "group": "ship", "fix": 3000, "stages": ["Bent", "Straightened", "Striped Fins", "Fin Lights", "Golden Fins"]},
	{"name": "Portholes", "group": "ship", "fix": 3500, "stages": ["Smashed", "New Glass", "Lit Windows", "Curtains", "Golden Rims"]},
	{"name": "Nose Cone", "group": "ship", "fix": 2000, "stages": ["Buried", "Dug Out", "Racing Tip", "Nose Light", "Golden Tip"]},
	{"name": "Landing Legs", "group": "ship", "fix": 2500, "stages": ["Snapped", "Standing", "Springs", "Foot Lights", "Golden Legs"]},
	{"name": "Solar Panels", "group": "ship", "fix": 3000, "stages": ["Shattered", "One Panel", "Two Panels", "Sun Tracking", "Golden Frames"]},
	# the camp's later waves (after the ship parts, so older saves keep their places)
	{"name": "Hammock", "group": "camp", "fix": 800, "stages": ["Tangled Rope", "Hammock", "Pillow", "Sunshade", "Fairy Lights"]},
	{"name": "Picnic Table", "group": "camp", "fix": 850, "stages": ["Fallen Log", "Log Seat", "Picnic Table", "Checked Cloth", "Picnic Spread"]},
	{"name": "Clothesline", "group": "camp", "fix": 900, "stages": ["Loose Line", "Clothesline", "Socks", "Bedsheet", "Bunting"]},
	{"name": "Mailbox", "group": "camp", "fix": 950, "stages": ["Dented Can", "Mailbox", "Painted", "Flag Up", "Parcel Pile"]},
	{"name": "Windmill", "group": "camp", "fix": 1100, "stages": ["Broken Blades", "Spinning", "Painted Sails", "Little Door", "Flower Boxes"]},
	{"name": "Dock", "group": "camp", "fix": 1200, "stages": ["Driftwood", "Little Dock", "Rowboat", "Lantern Post", "Duck Float"]},
	{"name": "Playground", "group": "camp", "fix": 1300, "stages": ["Rope & Plank", "Swing", "Twin Swings", "Slide", "Seesaw"]},
	{"name": "Treehouse", "group": "camp", "fix": 1400, "stages": ["Bare Tree", "Platform", "Little House", "Rope Ladder", "Tire Swing"]},
	{"name": "Market Stall", "group": "camp", "fix": 1500, "stages": ["Crates", "Stall", "Awning", "Fruit Baskets", "Bell & Sign"]},
	{"name": "Greenhouse", "group": "camp", "fix": 1600, "stages": ["Glass Shards", "Frame", "Glass Panes", "Potted Plants", "Blossoms"]},
	{"name": "Hot Spring", "group": "camp", "fix": 1700, "stages": ["Puddle", "Stone Pool", "Steam", "Rubber Duck", "Bamboo Fence"]},
	{"name": "Observatory", "group": "camp", "fix": 1800, "stages": ["Rubble", "Round Base", "Dome", "Telescope", "Star Banner"]},
	{"name": "Oven", "group": "camp", "fix": 1900, "stages": ["Clay Lump", "Clay Oven", "Chimney", "Fresh Loaves", "Pie Shelf"]},
	{"name": "Statue", "group": "camp", "fix": 2000, "stages": ["Big Rock", "Rough Carving", "Critter Statue", "Pedestal", "Golden Statue"]},
	# the fuel tank by the ship: one of the first wave, a single level ("max"); it holds the fuel from expeditions (TSExpeditions)
	{"name": "Fuel Tank", "group": "camp", "fix": 300, "max": 1, "stages": ["Empty Pad", "Fuel Tank"]},
]
const PART_COUNT := 30
const CAMP_FIRE := 0
const CAMP_TENT := 1
const CAMP_BENCH := 2
const CAMP_GARDEN := 3
const CAMP_WELL := 4
const CAMP_LOOKOUT := 5
const PART_ENGINE := 6
const PART_HULL := 7
const PART_COCKPIT := 8
const PART_ANTENNA := 9
const PART_FINS := 10
const PART_PORTHOLES := 11
const PART_NOSE := 12
const PART_LEGS := 13
const PART_SOLAR := 14
const CAMP_HAMMOCK := 15
const CAMP_PICNIC := 16
const CAMP_CLOTHESLINE := 17
const CAMP_MAILBOX := 18
const CAMP_WINDMILL := 19
const CAMP_DOCK := 20
const CAMP_PLAYGROUND := 21
const CAMP_TREEHOUSE := 22
const CAMP_STALL := 23
const CAMP_GREENHOUSE := 24
const CAMP_SPRING := 25
const CAMP_OBSERVATORY := 26
const CAMP_OVEN := 27
const CAMP_STATUE := 28
const CAMP_FUEL_TANK := 29
const PART_MAX_LEVEL := 4        # built / fixed (1), then three upgrades
## How far every camp spot must be upgraded before the ship can be worked on.
const CAMP_LEVEL_FOR_SHIP := PART_MAX_LEVEL
## The camp opens in waves of five spots, so only a few build nodes show at a
## time: the next wave's spots appear once every spot in the one before is
## fully upgraded. Each finished wave is a Camp level -- Camp Lv 1 to start,
## Lv 5 with all four done -- and Camp Lv 5 opens the ship.
const CAMP_WAVES := [
	[CAMP_FIRE, CAMP_TENT, CAMP_BENCH, CAMP_GARDEN, CAMP_WELL, CAMP_FUEL_TANK],
	[CAMP_LOOKOUT, CAMP_HAMMOCK, CAMP_PICNIC, CAMP_CLOTHESLINE, CAMP_MAILBOX],
	[CAMP_WINDMILL, CAMP_DOCK, CAMP_PLAYGROUND, CAMP_TREEHOUSE, CAMP_STALL],
	[CAMP_GREENHOUSE, CAMP_SPRING, CAMP_OBSERVATORY, CAMP_OVEN, CAMP_STATUE],
]
const CAMP_MAX_LEVEL := 5

static var part_level: Array = []   # per part: 0 broken, 1 built / fixed, 2+ upgraded

## The egg's colours in play, and a palette of egg paints the menus draw for
## decoration (a golden egg on a sale, one per Eggsperience day). Not collectible.
const EGG_PAINTS := [
	{"cap": Color(1.00, 0.74, 0.82), "trim": Color(1.00, 0.97, 0.90)},   # strawberry: the egg in play
	{"cap": Color(1.00, 0.95, 0.80), "trim": Color(1.00, 0.72, 0.80)},
	{"cap": Color(0.66, 0.92, 0.78), "trim": Color(0.52, 0.38, 0.30)},
	{"cap": Color(0.62, 0.74, 0.98), "trim": Color(1.00, 0.97, 0.90)},
	{"cap": Color(1.00, 0.90, 0.50), "trim": Color(1.00, 1.00, 1.00)},
	{"cap": Color(0.80, 0.70, 0.98), "trim": Color(1.00, 0.90, 0.96)},
	{"cap": Color(1.00, 0.78, 0.64), "trim": Color(1.00, 0.97, 0.90)},
	{"cap": Color(0.62, 0.44, 0.34), "trim": Color(1.00, 0.84, 0.88)},
	{"cap": Color(0.62, 0.88, 0.88), "trim": Color(0.36, 0.28, 0.26)},
	{"cap": Color(0.30, 0.26, 0.52), "trim": Color(1.00, 0.86, 0.40)},
	{"cap": Color(1.00, 0.80, 0.30), "trim": Color(1.00, 1.00, 0.95)},   # golden
	{"cap": Color(1.00, 0.62, 0.72), "trim": Color(1.00, 0.92, 0.50)},
]
const EGG_PAINT_COUNT := 12


static func _blank_collection() -> void:
	critter_unlocked = []
	critter_level = []
	for i in CRITTER_COUNT:
		critter_unlocked.append(i == 0)
		critter_level.append(1 if i == 0 else 0)
	part_level = []
	for i in PART_COUNT:
		part_level.append(0)


static func _static_init() -> void:
	_blank_collection()


static func progress_tier(level: int, max_level: int) -> int:
	if level >= max_level:
		return 3
	var t := float(level - 1) / float(max_level - 1)
	if t < 0.33:
		return 0
	return 1 if t < 0.66 else 2


static func progress_title(level: int, max_level: int, name: String) -> String:
	var prefix: String = PROGRESS_TITLES[progress_tier(level, max_level)]
	return name if prefix == "" else "%s %s" % [prefix, name]


## A critter's name as players see it: its "nick" (Nurse Nellie) where it has
## one, else its name.
static func critter_name(i: int) -> String:
	return str(CRITTERS[i].get("nick", CRITTERS[i]["name"]))


## A critter's key: its first name (Nurse), which the season packs, the bios
## (TSCritterBios) and the sets look it up by. Never shown.
static func critter_key(i: int) -> String:
	return str(CRITTERS[i]["name"])


static func critter_color(i: int) -> Color:
	return CRITTERS[i]["color"]


## Its sticker. Kept once loaded: a canvas draw holds only the texture's RID,
## so a texture nothing else holds would be freed before it shows.
static var _critter_art := {}

static func critter_art(i: int) -> Texture2D:
	if not _critter_art.has(i):
		_critter_art[i] = load("res://icons/critters/%03d.png" % int(CRITTERS[i]["art"]))
	return _critter_art[i]


static func critter_rarity(i: int) -> int:
	return int(CRITTERS[i]["rarity"])


static func is_critter_hidden(i: int) -> bool:
	# A past season's premium critter comes out of hiding to buy (Santa, the
	# Frost Queen, Cupid: held back until their pass has been).
	return bool(CRITTERS[i].get("hidden", false)) and not _is_past_pass_critter(i)


## In the Collection: every critter not held back for later, and any held-back
## one already owned.
static func is_critter_listed(i: int) -> bool:
	return not is_critter_hidden(i) or is_critter_unlocked(i)


static func is_critter_unlocked(i: int) -> bool:
	return i >= 0 and i < critter_unlocked.size() and bool(critter_unlocked[i])


static func critter_level_of(i: int) -> int:
	return int(critter_level[i]) if i >= 0 and i < critter_level.size() else 0


static func is_critter_max_level(i: int) -> bool:
	return critter_level_of(i) >= CRITTER_MAX_LEVEL


static func critter_unlock_cost(i: int) -> int:
	return int(CRITTER_RARITY_COST[critter_rarity(i)])


static func critter_level_up_cost(i: int) -> int:
	return int(CRITTER_LEVEL_UP_BASE[critter_rarity(i)]) + CRITTER_LEVEL_UP_STEP * (critter_level_of(i) - 1)


static func unlock_critter(i: int) -> bool:
	if is_critter_unlocked(i) or is_critter_hidden(i) or is_critter_pass_exclusive(i) or coin_count < critter_unlock_cost(i):
		return false
	TSAnalytics.spent("Critter", "Unlock", critter_unlock_cost(i))
	TSAnalytics.design("Critter:Unlock:" + RARITY_NAMES[critter_rarity(i)], critter_unlock_cost(i))
	coin_count -= critter_unlock_cost(i)
	var level_before := collection_level()
	critter_unlocked[i] = true
	critter_level[i] = 1
	save()
	record_quest_event("critter_spend")
	_note_collection_level(level_before)
	if _check_planet_complete():   # the season's last critter needed
		save()
	return true


## Hands a critter over for free (a pass reward). False if already owned.
static func grant_critter(i: int) -> bool:
	if i < 0 or i >= CRITTER_COUNT or is_critter_unlocked(i):
		return false
	var level_before := collection_level()
	critter_unlocked[i] = true
	critter_level[i] = 1
	if not new_critters.has(i):
		new_critters.append(i)
	_note_collection_level(level_before)
	_check_planet_complete()   # the season's last critter needed (a trophy's own critter: already counted)
	return true


static func level_up_critter(i: int) -> bool:
	if not is_critter_unlocked(i) or is_critter_max_level(i):
		return false
	var cost := critter_level_up_cost(i)
	if coin_count < cost:
		return false
	coin_count -= cost
	TSAnalytics.spent("Critter", "LevelUp", cost)
	TSAnalytics.design("Critter:LevelUp:" + RARITY_NAMES[critter_rarity(i)], critter_level_of(i) + 1)
	var level_before := collection_level()
	critter_level[i] += 1
	save()
	record_quest_event("critter_spend")
	_note_collection_level(level_before)
	return true


## Each season's planet has its own work sites in place of the camp spots
## (TSSites draws them): the same place, wave, costs and levels, another name
## and other stages. part_name / part_stage give the planet's (planet_theme);
## the autumn camp is PARTS' own.
const SITES := {
	"christmas": {
		CAMP_FIRE: ["Yule Log Fire", ["Cold Embers", "Yule Log", "Stone Ring", "Cocoa Pot", "Roaring Yule Fire"]],
		CAMP_TENT: ["Igloo", ["Snow Pile", "Snow Dome", "Ice Door", "Icicle Lights", "Snow Palace"]],
		CAMP_BENCH: ["Toy Bench", ["Loose Planks", "Toy Bench", "Toy Rack", "Wrapping Station", "Candy Awning"]],
		CAMP_GARDEN: ["Tree Farm", ["Frozen Dirt", "Saplings", "Little Pines", "Baubles", "Star-Topped Tree"]],
		CAMP_WELL: ["Cocoa Fountain", ["Ice Chunks", "Fountain", "Cocoa Flowing", "Marshmallows", "Candy Cane Rim"]],
		CAMP_LOOKOUT: ["Bell Tower", ["Pile of Logs", "Platform", "Bell", "Peaked Roof", "Wreath"]],
		CAMP_HAMMOCK: ["Sled", ["Broken Runners", "Sled", "Blanket", "Scarf", "Sleigh Bells"]],
		CAMP_PICNIC: ["Cookie Table", ["Snowy Log", "Log Seats", "Cookie Table", "Red Cloth", "Cookie Feast"]],
		CAMP_CLOTHESLINE: ["Stocking Line", ["Loose Line", "Line", "Stockings", "Mittens", "Garland"]],
		CAMP_MAILBOX: ["North Pole Mailbox", ["Dented Can", "Mailbox", "Candy Stripes", "Flag Up", "Letters to Santa"]],
		CAMP_WINDMILL: ["Snow Mill", ["Broken Blades", "Spinning", "Striped Sails", "Little Door", "Snow Puffs"]],
		CAMP_DOCK: ["Ice Fishing Hut", ["Driftwood", "Ice Hole", "Little Hut", "Lantern", "Fish Flag"]],
		CAMP_PLAYGROUND: ["Sledding Hill", ["Snow Heap", "Sled Run", "Two Sleds", "Snowman", "Flag Run"]],
		CAMP_TREEHOUSE: ["Christmas Tree", ["Bare Pine", "Garland", "Baubles", "Lights", "Golden Star"]],
		CAMP_STALL: ["Cocoa Stand", ["Crates", "Stand", "Striped Awning", "Steaming Mugs", "Bell & Sign"]],
		CAMP_GREENHOUSE: ["Gingerbread House", ["Crumbs", "Cookie Walls", "Icing Roof", "Gumdrops", "Candy Cane Door"]],
		CAMP_SPRING: ["Skating Rink", ["Puddle", "Ice Rink", "Skater", "Lanterns", "Twinkle Lights"]],
		CAMP_OBSERVATORY: ["Sleigh Pad", ["Rubble", "Runway", "Sleigh", "Sacks of Gifts", "Sleigh Bells"]],
		CAMP_OVEN: ["Cookie Oven", ["Clay Lump", "Brick Oven", "Chimney", "Cookie Trays", "Gingerbread Shelf"]],
		CAMP_STATUE: ["Ice Sculpture", ["Ice Block", "Rough Carving", "Critter Sculpture", "Pedestal", "Sparkling Ice"]],
	},
	"newyear": {
		CAMP_FIRE: ["Sparkler Fire", ["Cold Ashes", "Sparkler Fire", "Stone Ring", "Fondue Pot", "Spark Fountain"]],
		CAMP_TENT: ["Party Tent", ["Torn Tarp", "Party Tent", "Pennants", "Disco Ball", "Big Top"]],
		CAMP_BENCH: ["Firework Bench", ["Loose Planks", "Bench", "Rocket Rack", "Fuse Spools", "Star Awning"]],
		CAMP_GARDEN: ["Starflower Garden", ["Bare Dirt", "Sprouts", "Moonflowers", "Starflowers", "Glowing Lamps"]],
		CAMP_WELL: ["Wishing Well", ["Pile of Stones", "Stone Well", "Starry Roof", "Coin Sparkles", "Wish Ribbons"]],
		CAMP_LOOKOUT: ["Clock Tower", ["Pile of Bricks", "Base", "Tower", "Clock Face", "Midnight Bell"]],
		CAMP_HAMMOCK: ["Stargazing Chairs", ["Fallen Log", "Deck Chair", "Two Chairs", "Blankets", "Star Lamp"]],
		CAMP_PICNIC: ["Party Table", ["Fallen Log", "Table", "Party Cloth", "Party Hats", "Confetti Feast"]],
		CAMP_CLOTHESLINE: ["Banner Line", ["Loose Line", "Line", "Pennants", "Lanterns", "Happy New Year"]],
		CAMP_MAILBOX: ["Wish Box", ["Dented Can", "Box", "Starry Paint", "Wish Slip", "Flying Wishes"]],
		CAMP_WINDMILL: ["Pinwheel Tower", ["Broken Pinwheel", "Spinning", "Glitter Sails", "Little Door", "Sparkle Lights"]],
		CAMP_DOCK: ["Lantern Dock", ["Driftwood", "Little Dock", "Paper Boat", "Lantern Post", "Floating Lanterns"]],
		CAMP_PLAYGROUND: ["Dance Floor", ["Loose Tiles", "Floor", "Light Tiles", "DJ Booth", "Disco Ball"]],
		CAMP_TREEHOUSE: ["Firework Tower", ["Scaffold", "Platform", "Rocket Rack", "Fireworks", "Big Rocket"]],
		CAMP_STALL: ["Party Shop", ["Crates", "Stall", "Awning", "Party Hats", "Balloons & Sign"]],
		CAMP_GREENHOUSE: ["Lantern House", ["Glass Shards", "Frame", "Glass Panes", "Paper Lanterns", "Glow"]],
		CAMP_SPRING: ["Bubbly Fountain", ["Puddle", "Stone Pool", "Bubbles", "Sparkling Jets", "Gold Rim"]],
		CAMP_OBSERVATORY: ["Karaoke Stage", ["Rubble", "Stage", "Curtains", "Spotlights", "Lyric Screen"]],
		CAMP_OVEN: ["Cake Bakery", ["Clay Lump", "Oven", "Chimney", "Cupcakes", "Tiered Cake"]],
		CAMP_STATUE: ["Golden Hourglass", ["Big Rock", "Base", "Hourglass", "Pedestal", "Golden Hourglass"]],
	},
	"valentine": {
		CAMP_FIRE: ["Heart Fire", ["Cold Ashes", "Little Fire", "Heart Stones", "Fondue Pot", "Heart Bonfire"]],
		CAMP_TENT: ["Rose Cottage", ["Torn Tarp", "Cottage", "Heart Door", "Rose Vines", "Heart Roof"]],
		CAMP_BENCH: ["Card Desk", ["Loose Planks", "Desk", "Paper Rack", "Lace Lamp", "Heart Awning"]],
		CAMP_GARDEN: ["Rose Garden", ["Bare Dirt", "Sprouts", "Rosebuds", "Roses", "Heart Topiary"]],
		CAMP_WELL: ["Kissing Well", ["Pile of Stones", "Stone Well", "Heart Roof", "Bucket of Petals", "Rose Boxes"]],
		CAMP_LOOKOUT: ["Cupid's Tower", ["Pile of Logs", "Platform", "Bow Rack", "Roof", "Heart Flag"]],
		CAMP_HAMMOCK: ["Porch Swing", ["Tangled Rope", "Swing Seat", "Heart Pillows", "Canopy", "Fairy Lights"]],
		CAMP_PICNIC: ["Sweetheart Picnic", ["Fallen Log", "Blanket", "Basket", "Heart Cloth", "Chocolate Spread"]],
		CAMP_CLOTHESLINE: ["Heart Garland", ["Loose Line", "Line", "Paper Hearts", "Ribbons", "Bunting"]],
		CAMP_MAILBOX: ["Love Letter Box", ["Dented Can", "Mailbox", "Pink Paint", "Heart Flag", "Letter Pile"]],
		CAMP_WINDMILL: ["Heart Windmill", ["Broken Blades", "Heart Sails", "Painted Roof", "Little Door", "Flower Boxes"]],
		CAMP_DOCK: ["Swan Boat Dock", ["Driftwood", "Little Dock", "Swan Boat", "Lantern Post", "Heart Float"]],
		CAMP_PLAYGROUND: ["Carousel", ["Loose Poles", "Platform", "Ponies", "Canopy", "Heart Lights"]],
		CAMP_TREEHOUSE: ["Blossom Treehouse", ["Bare Tree", "Blossoms", "Little House", "Heart Ladder", "Lanterns"]],
		CAMP_STALL: ["Chocolate Stand", ["Crates", "Stall", "Awning", "Chocolate Boxes", "Bell & Sign"]],
		CAMP_GREENHOUSE: ["Flower Shop", ["Glass Shards", "Frame", "Glass Panes", "Bouquets", "Heart Window"]],
		CAMP_SPRING: ["Love Fountain", ["Puddle", "Pool", "Heart Fountain", "Swans", "Rose Rim"]],
		CAMP_OBSERVATORY: ["Wedding Gazebo", ["Rubble", "Round Base", "Gazebo Roof", "Bell", "Heart Banner"]],
		CAMP_OVEN: ["Chocolate Kitchen", ["Clay Lump", "Oven", "Chimney", "Heart Cookies", "Cake Shelf"]],
		CAMP_STATUE: ["Cupid Statue", ["Big Rock", "Rough Carving", "Cupid Statue", "Pedestal", "Golden Cupid"]],
	},
}


## What a part is called on this planet: a season's work site, or PARTS' name.
static func part_name(i: int) -> String:
	var site := _site_row(i)
	return str(site[0]) if not site.is_empty() else str(PARTS[i]["name"])


## A part's own name whatever the planet (analytics keep it, season to season).
static func part_key(i: int) -> String:
	return str(PARTS[i]["name"]).replace(" ", "")


static func part_level_of(i: int) -> int:
	return int(part_level[i]) if i >= 0 and i < part_level.size() else 0


static func is_part_fixed(i: int) -> bool:
	return part_level_of(i) >= 1


## A part's top level: PART_MAX_LEVEL, or its own "max" (the Fuel Tank's 1).
static func part_max_level(i: int) -> int:
	return int(PARTS[i].get("max", PART_MAX_LEVEL)) if i >= 0 and i < PART_COUNT else PART_MAX_LEVEL


static func is_part_max_level(i: int) -> bool:
	return part_level_of(i) >= part_max_level(i)


## What a part looks like at a level: "Smoking Wreck", "Chrome Nozzle"...
static func part_stage(i: int, level: int) -> String:
	var site := _site_row(i)
	var stages: Array = site[1] if not site.is_empty() else PARTS[i]["stages"]
	return str(stages[clampi(level, 0, stages.size() - 1)])


## This planet's camp row: the pack's site set (so North Pole Workshop draws
## the Christmas camp), then that set's names.
static func _site_row(i: int) -> Array:
	var set_name := TSSeasons.sites_set(planet_theme)
	var site: Array = (SITES.get(set_name, {}) as Dictionary).get(i, [])
	if site.is_empty():
		site = TSSites.row(set_name, i)
	return site


## The price of the part's next step: fixing it, then each upgrade costing
## one more multiple of the fix.
## Coins a step costs: its part's "fix" times the level it builds up to,
## scaled for camp spots and ship parts. Materials (PART_MATERIALS) pace the
## camp; coins are kept lighter so a few levels a day still reach the ship
## within a season (tools/econ_sim.gd), and spare coins go to critters.
const CAMP_COIN_SCALE := 0.5294   # +10% twice, then +25% (was 0.35, 0.385, 0.4235)
const SHIP_COIN_SCALE := 0.924   # +10%, then +20% (was 0.7, 0.77)
## Camp spots from Camp Lv 3 on (CAMP_WAVES index) cost this much more in
## coins than CAMP_COIN_SCALE gives the first two waves.
const LATE_CAMP_WAVE := 2
const LATE_CAMP_COIN_PERCENT := 20

static func part_next_cost(i: int) -> int:
	return part_coin_cost(i, part_level_of(i) + 1)


## Coins the step up to `to_level` costs.
static func part_coin_cost(i: int, to_level: int) -> int:
	var scale := CAMP_COIN_SCALE if is_camp(i) else SHIP_COIN_SCALE
	if is_camp(i) and camp_wave_of(i) >= LATE_CAMP_WAVE:
		scale *= 1.0 + LATE_CAMP_COIN_PERCENT / 100.0
	return roundi(int(PARTS[i]["fix"]) * to_level * scale / 10.0) * 10


## A camp spot, or a part of the ship.
static func is_camp(i: int) -> bool:
	return str(PARTS[i]["group"]) == "camp"


## How many camp spots have reached CAMP_LEVEL_FOR_SHIP.
static func camp_spots_done() -> int:
	var n := 0
	for i in PART_COUNT:
		if is_camp(i) and part_level_of(i) >= mini(CAMP_LEVEL_FOR_SHIP, part_max_level(i)):
			n += 1
	return n


static func camp_spot_count() -> int:
	var n := 0
	for i in PART_COUNT:
		if is_camp(i):
			n += 1
	return n


## Whether every spot in a camp wave (CAMP_WAVES index) is fully upgraded.
## The Fuel Tank sits in the first wave on the map but never holds back a
## camp level (it opens with expeditions, expeditions_season, and a level once
## reached shouldn't be lost when it does).
static func is_camp_wave_done(wave: int) -> bool:
	for i in CAMP_WAVES[wave]:
		if int(i) == CAMP_FUEL_TANK:
			continue
		if part_level_of(int(i)) < mini(CAMP_LEVEL_FOR_SHIP, part_max_level(int(i))):
			return false
	return true


## The Camp level: 1, plus one for each wave finished in turn (up to 5).
static func camp_level() -> int:
	var lv := 1
	for w in CAMP_WAVES.size():
		if not is_camp_wave_done(w):
			break
		lv += 1
	return lv


## Every Camp level adds 1% to the coins a win pays.
const CAMP_COIN_BONUS_PERCENT := 1

static func camp_coin_bonus_percent() -> int:
	return camp_level() * CAMP_COIN_BONUS_PERCENT


## How far into the current Camp level: the open wave's steps taken, out of
## its five spots' worth (0..1). 1 once the camp is finished.
static func camp_level_progress() -> float:
	var w := camp_level() - 1
	if w >= CAMP_WAVES.size():
		return 1.0
	var done := 0
	var most := 0
	for i in CAMP_WAVES[w]:
		if int(i) == CAMP_FUEL_TANK:
			continue
		done += part_level_of(int(i))
		most += part_max_level(int(i))
	return float(done) / float(most)


## Which wave a camp spot is in (CAMP_WAVES index), or -1.
static func camp_wave_of(i: int) -> int:
	for w in CAMP_WAVES.size():
		if CAMP_WAVES[w].has(i):
			return w
	return -1


## The camp comes first: the ship opens at Camp Lv 5, every wave done.
static func is_ship_open() -> bool:
	return camp_level() >= CAMP_MAX_LEVEL


## Whether a part can be worked on yet: a camp spot once its wave is open
## (every wave before it finished), a ship part once the camp is done.
static func is_part_available(i: int) -> bool:
	if is_camp(i):
		return camp_wave_of(i) < camp_level()
	return is_ship_open()


## Older saves (and tests) may have fewer parts than there are now.
static func _fill_parts() -> void:
	while part_level.size() < PART_COUNT:
		part_level.append(0)


# -- building: materials, build time and builders -----------------------------
# Every step (build, fix or upgrade) costs coins and building materials, and
# takes time -- longer for each level, and longer in each later wave, longest
# on the ship. A critter builds it: each owned critter works on one thing at a
# time, so more critters means more at once. When the time is up the step is
# finished from its node on Home (or finished early for coins). Materials come
# from level wins, chests, the Battle Pass and the mine under the ship.

## Materials for a step: this much times the level it builds up to, by wave
## (CAMP_WAVES), with the ship last.
const PART_MATERIALS := [55, 110, 198, 264]   # +10%, then +25%, then Camp Lv 3 and 4 +20% (was 40, 80, 120, 160, then 44, 88, 132, 176, then 55, 110, 165, 220)
const SHIP_MATERIALS := 264   # +10%, then +20% (was 200, 220)
## Build time for a step, in seconds: this times the level it builds up to, by
## wave (Camp Lv 1 to 4), with the ship last.
const PART_BUILD_SECONDS := [36, 144, 518, 1037]   # all +20% on 31 Dec 2026 (were 30, 120, 432, 864)
const SHIP_BUILD_SECONDS := 3110   # +50%, then the same +20% (was 1728)
## Finishing a build early costs the remote-tunable "build_skip_coins_per_minute"
## (TSTunables) for each minute left, at least one minute's.
## Materials a win pays (the Daily Egg pays more).
const MATERIALS_PER_WIN := 30
const MATERIALS_PER_DAILY := 50

static var materials: int = 0
## Time skips: each takes TIME_SKIP_SECONDS off a build under way. From the
## Battle Pass.
const TIME_SKIP_SECONDS := 60
static var time_skips: int = 0
## Steps under way: part index -> {"end": unix time it is done, "critter": the builder}.
static var part_builds: Dictionary = {}


static func _now_unix() -> int:
	return int(TSClock.now())


## The network has confirmed the time: anything a clock set ahead left in the
## future comes back to now, so no timer has days more to run than it should
## and a reward collected "tomorrow" counts as today's.
static func mend_clock() -> void:
	var now := _now_unix()
	var today := TSClock.date_string()
	TSChests.mend(now)
	TSExpeditions.mend(now)
	TSSales.mend(now)
	TSSnowball.mend()
	TSDailyGame.mend(today)
	for i: int in part_builds:
		part_builds[i]["end"] = mini(int(part_builds[i]["end"]), now + part_build_seconds(i))
	mine_since = mini(mine_since, now)
	present_paid_at = mini(present_paid_at, now)
	bot_sticker_at = mini(bot_sticker_at, now)
	_mend_streak_dates(today)


## Streak dates later than today (a clock that was ahead, or a flight west over
## midnight) count as today's: the streak goes on, and nothing pays twice.
static func _mend_streak_dates(today: String) -> void:
	login_streak_last_date = _not_after(login_streak_last_date, today)
	login_reward_claimed_date = _not_after(login_reward_claimed_date, today)
	login_reward_doubled_date = _not_after(login_reward_doubled_date, today)
	daily_streak_last_date = _not_after(daily_streak_last_date, today)
	daily_reward_claimed_date = _not_after(daily_reward_claimed_date, today)


static func _not_after(date: String, today: String) -> String:
	return today if date > today else date   # "2026-12-16": they sort as text


## A step's tier for its materials and time: the camp spot's wave, or 4 for the ship.
static func _build_tier(i: int) -> int:
	return camp_wave_of(i) if is_camp(i) else PART_MATERIALS.size()


static func part_next_materials(i: int) -> int:
	var t := _build_tier(i)
	var base: int = PART_MATERIALS[t] if t < PART_MATERIALS.size() else SHIP_MATERIALS
	return base * (part_level_of(i) + 1)


static func part_build_seconds(i: int) -> int:
	var t := _build_tier(i)
	var base: int = PART_BUILD_SECONDS[t] if t < PART_BUILD_SECONDS.size() else SHIP_BUILD_SECONDS
	var secs := base * (part_level_of(i) + 1)
	if has_membership("time"):
		secs = roundi(secs * (1.0 - MEMBER_TIME_PERCENT / 100.0))   # Time Saver
	return secs


static func add_materials(n: int) -> void:
	materials = maxi(0, materials + n)


## The materials mine under the ship fills by itself -- more an hour the
## higher the Collection level -- up to MINE_CAP_SECONDS' worth, then waits
## to be emptied from its node on Home.
const MINE_BASE_PER_HOUR := 30
const MINE_PER_LEVEL_PER_HOUR := 5
const MINE_CAP_SECONDS := 6 * 3600
static var mine_since: int = 0   # unix time it was last emptied (0: not started yet)


static func mine_per_hour() -> int:
	return boost_earned_materials(MINE_BASE_PER_HOUR + MINE_PER_LEVEL_PER_HOUR * collection_level())


## How long it has been filling, up to the cap. (Starts it the first time.)
static func mine_seconds() -> int:
	if mine_since <= 0:
		mine_since = _now_unix()
	elif mine_since > _now_unix():
		mine_since = _now_unix()   # the clock went back: start over rather than stall
	return clampi(_now_unix() - mine_since, 0, MINE_CAP_SECONDS)


## What the mine has made since it was last emptied, up to its cap -- less
## what the bonus round has already taken out of it (mine_ahead).
static func mine_stored() -> int:
	return maxi(_mine_made() - mine_ahead, 0)


static func _mine_made() -> int:
	@warning_ignore("integer_division")
	return mine_per_hour() * mine_seconds() / 3600


## The most the mine holds: MINE_CAP_SECONDS' worth.
static func mine_cap() -> int:
	@warning_ignore("integer_division")
	return mine_per_hour() * MINE_CAP_SECONDS / 3600


static func is_mine_full() -> bool:
	return mine_seconds() >= MINE_CAP_SECONDS


## Empties the mine into materials; how many it held (0: nothing yet).
static func collect_mine() -> int:
	var n := mine_stored()
	if n <= 0:
		if mine_ahead > 0 and is_mine_full():
			# All it has made had been dug out early: that is paid back, and it starts again.
			mine_ahead = maxi(mine_ahead - _mine_made(), 0)
			mine_since = _now_unix()
			save()
		return 0
	mine_ahead = 0
	add_materials(n)
	TSAnalytics.earned("Mine", "Collect", 0, n)
	mine_since = _now_unix()
	mine_last_haul = n
	save()
	return n


## The mine's bonus round (TSMineGame): each log chopped or rock broken
## takes one material out of the mine early. It isn't extra: it counts
## towards the mine's cap (mine_ahead comes off what the mine has made), so
## the round stops once the mine is used up, and the mine has that much less
## to give until it has made it again.
static var mine_ahead: int = 0


## The mine's rounds and the expedition trail's runs come back together every
## RECHARGE_SECONDS, counted from the daily reset (local midnight): at 12, 4 and
## 8, morning and evening, whenever they were played.
const RECHARGE_SECONDS := 4 * 3600


## Which of those stretches a moment is in.
static func recharge_slot(at: int) -> int:
	return floori(float(at + TSClock.local_unix() - int(TSClock.now())) / RECHARGE_SECONDS)


## Seconds until the next recharge.
static func recharge_wait() -> int:
	return RECHARGE_SECONDS - posmod(TSClock.local_unix(), RECHARGE_SECONDS)


## MINE_BONUS_ROUNDS rounds till the next recharge (mine_bonus_at: when one
## was last started). They can be played one after another.
const MINE_BONUS_ROUNDS := 3
static var mine_bonus_at: int = 0
static var mine_bonus_played: int = 0
## The expedition trail's runs (TSExpeditions.trail_left): when one was last
## started, and how many since the recharge.
static var trail_at: int = 0
static var trail_played: int = 0
## PLAYTEST: true lifts the limit on the mine's rounds and the trail's runs. Keep it
## false; for playtesting, OS.is_debug_build() lifts it in debug builds only.
static var mine_bonus_no_wait: bool = false


## Rounds left before the recharge.
static func mine_bonus_left() -> int:
	if not expeditions_open():   # the mine's game starts with them, next season
		return 0
	if mine_bonus_no_wait:
		return MINE_BONUS_ROUNDS
	if recharge_slot(mine_bonus_at) != recharge_slot(_now_unix()):   # recharged since (or the clock went back: don't lock it out)
		mine_bonus_played = 0
	return maxi(MINE_BONUS_ROUNDS - mine_bonus_played, 0)


static func mine_bonus_open() -> bool:
	return mine_bonus_left() > 0 and mine_room() > 0


## Seconds until the rounds come back (0: there's one left).
static func mine_bonus_wait() -> int:
	if mine_bonus_left() > 0:
		return 0
	return recharge_wait()


## A round starts. False if there's none left
## or the mine has nothing to give.
static func start_mine_bonus() -> bool:
	if not mine_bonus_open():
		return false
	mine_bonus_at = _now_unix()
	mine_bonus_played += 1
	record_quest_event("mini_game")
	return true


## How many more the bonus round can take out now.
static func mine_room() -> int:
	return maxi(mine_cap() - _mine_made() - mine_ahead, 0)


## One log or rock: +1 material from the mine, if it has room. False when
## it's used up.
static func take_mine_piece() -> bool:
	if mine_room() <= 0:
		return false
	mine_ahead += 1
	add_materials(1)
	TSAnalytics.earned("Mine", "Bonus", 0, 1)
	save()
	return true


## Expeditions (TSExpeditions): the ones out now (kind -> {level, critters,
## start, end, week}), the week the levels done are for, and those levels.
static var expedition_runs: Dictionary = {}
static var expedition_week: int = -1
static var expedition_done: Dictionary = {}
## Fuel in the tank by the ship (TSExpeditions.FUEL_GOAL for the season's trophy). Empty on each new planet.
static var fuel: int = 0


## The last haul from the mine, which a rewarded ad can double once (0 after).
static var mine_last_haul: int = 0


static func double_mine_haul() -> int:
	var n := mine_last_haul
	if n <= 0:
		return 0
	add_materials(n)
	TSAnalytics.earned("Mine", "Double", 0, n)
	mine_last_haul = 0
	save()
	return n


static func is_part_building(i: int) -> bool:
	return part_builds.has(i)


static func part_build_seconds_left(i: int) -> int:
	if not part_builds.has(i):
		return 0
	return maxi(0, int(part_builds[i]["end"]) - _now_unix())


static func is_part_build_done(i: int) -> bool:
	return part_builds.has(i) and part_build_seconds_left(i) <= 0


## The critter building a part, or -1.
static func part_builder(i: int) -> int:
	return int(part_builds[i]["critter"]) if part_builds.has(i) else -1


## The critters free to build: owned, and not already on a build or an
## expedition. The first is the one a new build takes. Building comes first, so
## it takes the critters this week's expedition team can't use before the ones
## it can, leaving the team free to go: the avatar first in each group.
static func free_builders() -> Array:
	var busy := {}
	for b in part_builds.values():
		busy[int(b["critter"])] = true
	for c in TSExpeditions.away():   # off on an expedition
		busy[int(c)] = true
	var team: Array = TSExpeditions.week_set().get("critters", []) if expeditions_open() else []
	var out: Array = []
	var later: Array = []
	for c in [avatar()] + range(CRITTER_COUNT):
		if is_critter_unlocked(c) and not busy.has(c) and not out.has(c) and not later.has(c):
			if team.has(c):
				later.append(c)
			else:
				out.append(c)
	return out + later


static func builder_count() -> int:
	var n := 0
	for c in CRITTER_COUNT:
		if is_critter_unlocked(c):
			n += 1
	return n


## Why a step can't start now: "" if it can, else "locked", "max", "busy" (it
## is already being built), "builder" (every critter is busy), "materials" or
## "coins".
## Expeditions (and their trail), the Fuel Tank and the mine's bonus rounds open from this Battle Pass season on (season
## 3, from Dec 29 2026); until then the flag shows a locked card and the tank
## can't be built.
static var expeditions_season := 3   # tests may open them early

static func expeditions_open() -> bool:
	return battle_pass_season_number() >= expeditions_season


static func part_build_block(i: int) -> String:
	if i < 0 or i >= PART_COUNT or not is_part_available(i):
		return "locked"
	if i == CAMP_FUEL_TANK and not expeditions_open() and not is_part_fixed(i):
		return "season"
	if is_part_max_level(i):
		return "max"
	if is_part_building(i):
		return "busy"
	if free_builders().is_empty():
		return "builder"
	if materials < part_next_materials(i):
		return "materials"
	if coin_count < part_next_cost(i):
		return "coins"
	return ""


## Starts the next step on a part: pays its coins and materials and puts a
## free critter on it until its build time is up.
static func start_part_build(i: int) -> bool:
	if part_build_block(i) != "":
		return false
	TSAnalytics.spent("Camp", part_key(i), part_next_cost(i), part_next_materials(i))
	TSAnalytics.design("Camp:Build:" + part_key(i), part_level[i] + 1)
	coin_count -= part_next_cost(i)
	materials -= part_next_materials(i)
	part_builds[i] = {"end": _now_unix() + part_build_seconds(i), "critter": int(free_builders()[0])}
	save()
	return true


## A finished build: the part goes up a level and its critter is free again.
static func finish_part_build(i: int) -> bool:
	if not is_part_build_done(i):
		return false
	_complete_build(i)
	save()
	return true


static func _complete_build(i: int) -> void:
	part_builds.erase(i)
	_fill_parts()
	part_level[i] = mini(part_level[i] + 1, part_max_level(i))
	TSAnalytics.design("Camp:Built:" + part_key(i), part_level[i])
	_check_planet_complete()


## Coins to finish a build now: "build_skip_coins_per_minute" a minute left.
static func part_build_skip_cost(i: int) -> int:
	var minutes := maxi(1, ceili(part_build_seconds_left(i) / 60.0))
	return minutes * TSTunables.get_int("build_skip_coins_per_minute")


## How many time skips would finish a build (each takes a minute off).
static func time_skips_to_finish(i: int) -> int:
	return ceili(part_build_seconds_left(i) / float(TIME_SKIP_SECONDS))


## Spends up to n time skips on a build, a minute off each -- never more than
## it needs. Returns how many were used.
static func use_time_skips(i: int, n: int) -> int:
	if not is_part_building(i) or is_part_build_done(i):
		return 0
	var used := mini(mini(n, time_skips), time_skips_to_finish(i))
	if used <= 0:
		return 0
	time_skips -= used
	TSAnalytics.design("Camp:Speedup:TimeSkips", used)
	part_builds[i]["end"] = int(part_builds[i]["end"]) - used * TIME_SKIP_SECONDS
	save()
	return used


static func skip_part_build(i: int) -> bool:
	if not is_part_building(i):
		return false
	var cost := 0 if is_part_build_done(i) else part_build_skip_cost(i)
	if coin_count < cost:
		return false
	coin_count -= cost
	TSAnalytics.spent("Camp", "Speedup", cost)
	if cost > 0:
		TSAnalytics.design("Camp:Speedup:Coins", cost)
	_complete_build(i)
	save()
	return true


## Starts and at once finishes a step, paying for it as usual (tests, and
## anything that skips the wait).
static func improve_part(i: int) -> bool:
	if not start_part_build(i):
		return false
	_complete_build(i)
	save()
	return true


## Builds, fixes or upgrades a part for free (a pass reward) -- a gift, even
## before the ship opens. False if it is maxed or being built.
static func grant_part_level(i: int) -> bool:
	if i < 0 or i >= PART_COUNT or is_part_max_level(i) or is_part_building(i):
		return false
	_fill_parts()
	part_level[i] += 1
	_check_planet_complete()
	return true


static func parts_fixed() -> int:
	var n := 0
	for i in PART_COUNT:
		if is_part_fixed(i):
			n += 1
	return n


# -- the voyage -------------------------------------------------------------------
# Every Battle Pass season the critters fly on to a new planet. The first time
# the player comes in after a season starts, the ship launches (a cutscene:
# lift-off, space, a crash landing -- scenes/voyage.tscn) and lands on a planet
# dressed for the new season (planet_theme: autumn, christmas, newyear,
# valentine). It pays LAUNCH_REWARD_BASE plus LAUNCH_REWARD_PER_LEVEL for
# every ship part level fixed on the old planet -- so the work on it still pays
# -- and the camp and the ship start again from scratch there.
const LAUNCH_REWARD_BASE := 5000
const LAUNCH_REWARD_PER_LEVEL := 500

static var planet_number: int = 1          # which planet the critters are on (1, 2, ...)
static var planet_season: int = 0          # the Battle Pass season the planet was reached in (0: not yet set)
static var planet_theme: String = "autumn" # the season the planet is dressed for (TSShipScene.THEMES)
static var last_voyage_reward: int = 0     # coins the last voyage paid, for its cutscene


static func _is_ship_part(i: int) -> bool:
	return not is_camp(i)


## How far the ship is readied, 0..1: its parts' levels out of the most.
static func ship_readiness() -> float:
	var levels := 0
	var most := 0
	for i in PART_COUNT:
		if _is_ship_part(i):
			levels += part_level_of(i)
			most += PART_MAX_LEVEL
	return float(levels) / float(most) if most > 0 else 0.0


## The Ship level, once the camp is done (Camp Lv 5): Ship Lv 1 to start, one
## more each time every ship part has reached the next level, up to
## PART_MAX_LEVEL; then the ship is complete (is_ship_complete).
static func ship_level() -> int:
	var lowest := PART_MAX_LEVEL
	for i in PART_COUNT:
		if _is_ship_part(i):
			lowest = mini(lowest, part_level_of(i))
	return clampi(lowest + 1, 1, PART_MAX_LEVEL)


## How far into the current Ship level: the ship parts already at the level
## that raises it, out of them all (0..1). 1 once the ship is complete.
static func ship_level_progress() -> float:
	if is_ship_complete():
		return 1.0
	var lv := ship_level()
	var done := 0
	var parts := 0
	for i in PART_COUNT:
		if _is_ship_part(i):
			parts += 1
			if part_level_of(i) >= lv:
				done += 1
	return float(done) / float(parts) if parts > 0 else 0.0


## Every ship part built to the top.
static func is_ship_complete() -> bool:
	for i in PART_COUNT:
		if _is_ship_part(i) and part_level_of(i) < part_max_level(i):
			return false
	return true


## Every ship part fixed: the ship could fly.
static func is_ship_ready() -> bool:
	for i in PART_COUNT:
		if _is_ship_part(i) and not is_part_fixed(i):
			return false
	return true


## Days until the next voyage: the season's end, counted up.
static func days_to_voyage() -> int:
	@warning_ignore("integer_division")
	return maxi((battle_pass_seconds_remaining() + 86399) / 86400, 1)


static func launch_reward() -> int:
	var levels := 0
	for i in PART_COUNT:
		if _is_ship_part(i):
			levels += part_level_of(i)
	return LAUNCH_REWARD_BASE + LAUNCH_REWARD_PER_LEVEL * levels


## Whether a new season has started since the critters reached this planet --
## and the player is past the opening -- so the ship flies on now. A planet
## with no season yet (a new player, or a save from before voyages) gets one
## here: a brand-new player's is this season's, so nobody flies off the moment
## they arrive.
static func voyage_due() -> bool:
	# A planet reached in a season still to come: the phone's clock had been set
	# ahead. No voyage would come until that season had passed, so it counts as
	# last season's, and the ship flies on to this one's. Only on the network's
	# word for the date: a clock set back, offline, must not cost a camp.
	if TSClock.synced and planet_season > battle_pass_season_number():
		planet_season = battle_pass_season_number()
		if planet_theme != season_theme():
			planet_season = maxi(planet_season - 1, 1)
		save()
	if planet_season <= 0:
		# A brand-new player (nothing built yet) lands on this season's planet,
		# not the autumn one the save starts with. An old save with work done
		# keeps the camp it built -- and that camp belongs to the season its
		# theme last ran, so a player back after a break flies on to this
		# season's planet like everyone else instead of waiting out a season.
		var built := _anything_built()
		var now := battle_pass_season_number()
		if built:
			planet_season = season_of_theme(planet_theme, now)
		else:
			planet_season = now
			planet_theme = season_theme()
		save()
		if not built:
			return false
	# A new season while the player is still in the opening (no cutscene in the
	# middle of the walkthroughs) and nothing is built yet: they simply wake up
	# on this season's planet. With a camp built, the voyage waits for the
	# opening to finish, and flies them on then.
	if planet_season < battle_pass_season_number() and not _past_opening() and not _anything_built():
		planet_season = battle_pass_season_number()
		planet_theme = season_theme()
		save()
		return false
	return _past_opening() and planet_season < battle_pass_season_number()


## The cutscene and level 1's walkthrough are behind the player. Both belong to
## level 1, so anyone past it counts, even if a flag was never set (level 1
## left halfway and picked up again): those players never got a voyage.
static func _past_opening() -> bool:
	return (intro_seen and tutorial_seen) or last_level > 1


## Any camp site or ship part built on this planet.
static func _anything_built() -> bool:
	for i in PART_COUNT:
		if part_level_of(i) > 0:
			return true
	return false


## The latest season, up to `upto`, whose theme is `theme` -- the season a planet
## dressed for it belongs to. `upto` itself for a theme no season that early had.
static func season_of_theme(theme: String, upto: int) -> int:
	for n in range(upto, 0, -1):
		if str(season_rewards(n).get("theme", "")) == theme:
			return n
	return upto


## Saves from before season_of_theme recorded the season an old camp was first
## given a season in as its planet's season, though the camp was dressed for an
## earlier one (an autumn camp marked as Christmas's): no voyage came, and none
## would until the season after. Puts the planet back in its theme's season, so
## the voyage is due now. A planet whose theme matches its season is left alone.
static func _repair_planet_season() -> void:
	if planet_season <= 0:
		return
	if str(season_rewards(planet_season).get("theme", "")) != planet_theme:
		planet_season = season_of_theme(planet_theme, planet_season)


## The voyage: pays the reward, moves the critters to the next planet --
## dressed for this season -- with a fresh camp and ship. Returns the coins
## paid (also kept in last_voyage_reward), or 0 if no voyage is due.
## Whether the ship was fully fixed when the last voyage set off: a gleaming
## launch (hit by an asteroid on the way), or a patched-up one that falls apart.
static var last_voyage_ship_ready := false


static func take_voyage() -> int:
	if not voyage_due():
		return 0
	# Builds still running were paid for: they finish on the way, so they count.
	for i in part_builds.keys():
		_complete_build(int(i))
	last_voyage_ship_ready = is_ship_ready()
	var reward := boost_earned_coins(launch_reward())
	coin_count += reward
	TSAnalytics.earned("Voyage", "Return", reward)
	part_builds.clear()   # a new planet: every builder is free
	fuel = 0   # and an empty tank: fuel doesn't carry over
	for i in PART_COUNT:
		part_level[i] = 0
	planet_number += 1
	planet_season = battle_pass_season_number()
	planet_theme = season_theme()
	last_voyage_reward = reward
	save()
	return reward


# -- season trophies -------------------------------------------------------------
# Building a planet right up -- every camp site and every ship part at the top
# level -- completes its season. That earns, once per planet: a trophy for the
# season (kept for good, shown on the profile), the season's exclusive critter
# (SEASON_CRITTERS; never given anywhere else), and a lasting bonus of
# SEASON_TROPHY_BONUS_PERCENT more coins and materials from play, which adds up
# with every season completed.
const SEASON_CRITTERS := {"autumn": 95, "christmas": 29, "newyear": 58, "valentine": 72, "lucky_clover": 108, "egg_hunt_meadow": 113,
	"rainforest_retreat": 118, "sunny_shores": 123, "summer_fair": 128, "dino_dig": 133, "school_days": 138,
	"pirate_cove": 143, "spooky_hollow": 148, "harvest_feast": 153, "north_pole_workshop": 158, "new_year_2028": 163}
	# autumn..valentine: Pilgrim, Elf, Wizard, Blossom. 2027 keys (provisional, named after the art folders), in season order:
	# Shamrock, Daffodil, Sprig, Shelly, Ferris, Amber, Scout, Deckhand, Pumpkin Pal, Scarecrow, Mittens, Chime.
const SEASON_TROPHY_BONUS_PERCENT := 2
## Coins instead, when the season's critter is already owned (its theme come round again).
const SEASON_CRITTER_OWNED_COINS := 10000
const SEASON_TITLES := {"autumn": "Autumn Camp", "christmas": "Christmas Village", "newyear": "New Year Party", "valentine": "Valentine's Village"}

## From season SEASON_CRITTERS_FROM on (New Year, season 3), a planet's trophy
## also needs SEASON_CRITTERS_NEEDED of its season's new critters
## (season_new_critters): the four released in its Battle Pass (two free, two
## premium). Coins can buy enough of them in the Collection -- so a free
## player can make it too. Any owned, whenever unlocked, count.
const SEASON_CRITTERS_FROM := 3
const SEASON_CRITTERS_NEEDED := 3

## The seasons completed: {"theme", "season" (the Battle Pass season), "planet"}.
static var season_trophies: Array = []
## A season just completed, waiting for Home's card: {"theme", "critter", "coins"}; empty when none.
static var season_complete_pending: Dictionary = {}
## The new critters standing on the camp's platform (season_stage), in the order they came.
static var stage_critters: Array = []


## Every camp site and ship part on this planet at the top level.
static func is_planet_complete() -> bool:
	for i in PART_COUNT:
		if i == CAMP_FUEL_TANK and not expeditions_open():
			continue   # it can't be built yet
		if part_level_of(i) < part_max_level(i):
			return false
	return true


## Season `n`'s new critters: the ones released that season, in its Battle
## Pass (free, then premium), each once. Its featured set's older critters
## aren't among them.
static func season_new_critters(n: int) -> Array:
	var out: Array = []
	var rewards := season_rewards(maxi(n, 1))
	for c in (rewards["free_critters"] as Dictionary).values() + (rewards["paid_critters"] as Dictionary).values():
		if not out.has(int(c)):
			out.append(int(c))
	return out


## How many of this planet's season's new critters the trophy needs (0 before
## SEASON_CRITTERS_FROM).
static func season_critters_needed() -> int:
	var n := planet_season if planet_season > 0 else battle_pass_season_number()
	return SEASON_CRITTERS_NEEDED if n >= SEASON_CRITTERS_FROM else 0


## How many of this planet's season's new critters are owned.
static func season_critters_owned() -> int:
	var n := planet_season if planet_season > 0 else battle_pass_season_number()
	return season_new_critters(n).filter(func(c: int) -> bool: return is_critter_unlocked(c)).size()


## Who stands on the platform under Home's mine cart: this planet's season's
## new critters that are owned, as many as the trophy needs, first come first.
## {"on": who, "new": those who weren't there last time}; they count as there
## from now on.
static func season_stage() -> Dictionary:
	var need := season_critters_needed()
	var fresh := season_new_critters(planet_season if planet_season > 0 else battle_pass_season_number())
	var on: Array = stage_critters.filter(func(c: int) -> bool: return fresh.has(c) and is_critter_unlocked(c)).slice(0, need)
	var came: Array = []
	for c: int in fresh:
		if on.size() < need and is_critter_unlocked(c) and not on.has(c):
			on.append(c)
			came.append(c)
	if on != stage_critters and need > 0:
		stage_critters = on.duplicate()
		save()
	return {"on": on, "new": came}


## Built right up and, from SEASON_CRITTERS_FROM on, enough new critters: the trophy is due.
static func is_season_complete() -> bool:
	return is_planet_complete() and season_critters_owned() >= season_critters_needed() and (TSExpeditions.fuel_full() or not expeditions_open())   # no fuel needed before expeditions open


static func has_planet_trophy() -> bool:
	for t in season_trophies:
		if int((t as Dictionary).get("planet", 0)) == planet_number:
			return true
	return false


## The lasting bonus from season trophies: SEASON_TROPHY_BONUS_PERCENT each.
static func season_bonus_percent() -> int:
	return season_trophies.size() * SEASON_TROPHY_BONUS_PERCENT


static func season_title(theme: String) -> String:
	var from_pack := TSSeasons.title_for(theme)
	if from_pack != "":
		return from_pack
	return str(SEASON_TITLES.get(theme, "Season"))


## Once the planet is built right up: the trophy, the critter and the bonus,
## and the card for Home (season_complete_pending). Returns whether it was just earned.
static func _check_planet_complete() -> bool:
	if has_planet_trophy() or not is_season_complete():
		return false
	var theme := planet_theme
	season_trophies.append({"theme": theme, "season": planet_season if planet_season > 0 else battle_pass_season_number(), "planet": planet_number})
	var critter := int(SEASON_CRITTERS.get(theme, -1))
	var coins := 0
	if critter < 0 or not grant_critter(critter):
		coins = SEASON_CRITTER_OWNED_COINS
		coin_count += coins
		TSAnalytics.earned("Season", "Trophy", coins)
		critter = -1
	season_complete_pending = {"theme": theme, "critter": critter, "coins": coins}
	TSAnalytics.design("Season:Complete:" + theme.capitalize(), season_trophies.size())
	return true


static func is_critter_new(i: int) -> bool:
	return new_critters.has(i)


static func clear_new_critters(indices: Array = []) -> void:
	var before := new_critters.size()
	if indices.is_empty():
		new_critters.clear()
	else:
		for i in indices:
			new_critters.erase(i)
	if new_critters.size() != before:
		save()


## The presents on a Christmas planet's ground: each tap has a small chance
## (PRESENT_CHANCE) of coins or materials, and once one pays, none does for
## PRESENT_COOLDOWN seconds. Returns {} for nothing, else {coins} or {materials}.
const PRESENT_CHANCE := 0.15
const PRESENT_COOLDOWN := 300
static var present_paid_at: int = 0

static func open_present() -> Dictionary:
	var now := int(TSClock.now())
	if now - present_paid_at < PRESENT_COOLDOWN or randf() >= PRESENT_CHANCE:
		return {}
	present_paid_at = now
	var gift := {"coins": randi_range(2, 6) * 50} if randf() < 0.6 else {"materials": randi_range(2, 6) * 10}
	coin_count += boost_earned_coins(int(gift.get("coins", 0)))
	add_materials(int(gift.get("materials", 0)))
	TSAnalytics.earned("Present", "Open", int(gift.get("coins", 0)), int(gift.get("materials", 0)))
	save()
	return gift


## Makes an owned critter the avatar (Home, the Profile, the leaderboards).
static func set_avatar_critter(i: int) -> void:
	if not is_critter_unlocked(i) or avatar_critter == i:
		return
	avatar_critter = i
	save()
	push_boards()


static func avatar_color() -> Color:
	return AVATAR_COLORS[avatar_index]


## The avatar critter, falling back to the first critter (Blu) if the pick is not owned.
static func avatar() -> int:
	return avatar_critter if is_critter_unlocked(avatar_critter) else 0


## A critter portrait for someone else -- a club mate, a rival -- picked by seed.
static func npc_critter(seed_value: int) -> int:
	var shown: Array = []
	for i in CRITTER_COUNT:
		if not is_critter_hidden(i):
			shown.append(i)
	return int(shown[posmod(seed_value, shown.size())])


## The Collection walkthrough hands over a Common critter's worth of coins: kept
## at 5,000 when critters got 10% cheaper, so the gift buys one with some over.
const COLLECTION_GIFT_COINS := 5000

static func claim_collection_gift() -> int:
	if collection_gift_claimed:
		return 0
	collection_gift_claimed = true
	coin_count += COLLECTION_GIFT_COINS
	TSAnalytics.earned("Collection", "Gift", COLLECTION_GIFT_COINS)
	save()
	return COLLECTION_GIFT_COINS


## Collection level: every level across every owned critter counts (5-20
## points a level by rarity) -- the camp and the ship don't; each collection
## level past the first adds 1% to the building materials a win pays (and
## the mine under the ship fills faster). Coins grow with the Camp level.
const COLLECTION_POINTS_FIRST_LEVEL := 50
const COLLECTION_POINTS_LEVEL_STEP := 5
const COLLECTION_MATERIAL_BONUS_PERCENT := 1


static func collection_points() -> int:
	var total := 0
	for i in CRITTER_COUNT:
		total += critter_level_of(i) * int(CRITTER_RARITY_POINTS[critter_rarity(i)])
	return total


static func collection_material_bonus_percent() -> int:
	return (collection_level() - 1) * COLLECTION_MATERIAL_BONUS_PERCENT


## The materials a win pays (the Daily Egg more), collection bonus included.
static func win_materials(daily: bool) -> int:
	var base := MATERIALS_PER_DAILY if daily else MATERIALS_PER_WIN
	var paid := boost_earned_materials(roundi(base * (1.0 + collection_material_bonus_percent() / 100.0)))
	if has_membership("materials"):
		paid = roundi(paid * (1.0 + MEMBER_WIN_BONUS_PERCENT / 100.0))   # Material Club
	return paid


static func collection_points_for_level(level: int) -> int:
	return COLLECTION_POINTS_FIRST_LEVEL + (level - 1) * COLLECTION_POINTS_LEVEL_STEP


static func _note_collection_level(level_before: int) -> void:
	var gained := collection_level() - level_before
	if gained > 0:
		record_quest_event("collection_level", gained)


static func collection_level() -> int:
	var remaining := collection_points()
	var level := 1
	while remaining >= collection_points_for_level(level):
		remaining -= collection_points_for_level(level)
		level += 1
	return level


static func collection_level_progress() -> int:
	var remaining := collection_points()
	var level := 1
	while remaining >= collection_points_for_level(level):
		remaining -= collection_points_for_level(level)
		level += 1
	return remaining


# -- clubs (Clubs tab) --------------------------------------------------------
# No backend: CLUB_LIST is a fixed set of fictional clubs to join or search;
# joining or founding one is local state only.
const CLUB_LIST := [
	{"name": "Sunny Side Up", "members": 14, "capacity": 20},
	{"name": "Egg-cellent Friends", "members": 20, "capacity": 20},
	{"name": "The Shell Squad", "members": 7, "capacity": 15},
	{"name": "Hatch Patch", "members": 18, "capacity": 25},
	{"name": "Yolk Folk", "members": 5, "capacity": 10},
	{"name": "Cozy Nest", "members": 22, "capacity": 30},
	{"name": "Pastel Posse", "members": 9, "capacity": 12},
	{"name": "The Wobble Club", "members": 16, "capacity": 20},
]
const CLUB_CREATE_COST := 10000
const CLUB_DEFAULT_CAPACITY := 20

const RANK_LEADER := "Leader"
const RANK_OFFICER := "Officer"
const RANK_MEMBER := "Member"
const RANK_ORDER := [RANK_LEADER, RANK_OFFICER, RANK_MEMBER]

const CLUB_MEMBER_NAMES := [
	"Pudding", "Biscuit", "Noodle", "Waffles", "Sprinkles", "Toffee",
	"Dumpling", "Marshmallow", "Pickles", "Button", "Jellybean", "Peanut",
	"Muffin", "Pebble", "Taffy", "Cupcake", "Bubbles", "Nugget", "Clover", "Poppy",
]

static var has_club: bool = false
static var club_name: String = ""
static var club_is_owner: bool = false
static var club_joined_date: String = ""
static var club_joined_unix: int = 0
static var club_icon: int = 0
static var club_message: String = ""

const CLUB_ICON_COUNT := 10 # drawn by TSIcon ("badge" 0..9)
const CLUB_MESSAGE_MAX := 120

## Club chat, local like the rest: the player's own lines are kept, and
## simulated club mates chip in -- a few seeded lines when the club is joined
## and a reply now and then. Each line is {name, text, unix, is_player}.
const CLUB_CHAT_KEEP := 60
const CLUB_CHAT_LINE_MAX := 140
const CLUB_CHAT_OPENERS := [
	"Welcome to the club!", "Hi hi, new friend!", "Glad you're here!",
	"Stars up, everyone -- big week ahead.", "Anyone else stuck on an Extreme egg?",
	"Bombs are a lifesaver on the big holes.", "Nice run yesterday, club!",
]
const CLUB_CHAT_REPLIES := [
	"Yay!", "Nice one!", "On it.", "Same here.", "Let's climb!",
	"Good luck out there.", "Hehe, love it.", "Eggs-cellent!", "See you on the leaderboard.",
]
static var club_chat: Array = []


static func _is_known_club_name(name: String) -> bool:
	for club in CLUB_LIST:
		if club["name"] == name:
			return true
	return false


static func _push_chat(name: String, text: String, is_player: bool, unix: int = 0) -> void:
	club_chat.append({"name": name, "text": text, "unix": unix if unix > 0 else int(TSClock.now()), "is_player": is_player})
	while club_chat.size() > CLUB_CHAT_KEEP:
		club_chat.pop_front()


static func _seed_club_chat() -> void:
	club_chat = []
	if club_is_owner:
		return
	var now := int(TSClock.now())
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("club_chat_" + club_name)
	var mates := club_roster().filter(func(m): return not m["is_player"])
	if mates.is_empty():
		return
	for i in 3:
		var mate: Dictionary = mates[rng.randi_range(0, mates.size() - 1)]
		_push_chat(str(mate["name"]), CLUB_CHAT_OPENERS[rng.randi_range(0, CLUB_CHAT_OPENERS.size() - 1)], false, now - rng.randi_range(600, 6 * 3600))
	club_chat.sort_custom(func(a, b): return int(a["unix"]) < int(b["unix"]))


static func post_club_chat(text: String) -> bool:
	var line := TSFilter.clean(text.strip_edges().left(CLUB_CHAT_LINE_MAX))
	if not has_club or line == "":
		return false
	_push_chat(player_name, line, true)
	save()
	return true


## A simulated mate answers the player's last line (about half the time).
static func club_chat_reply() -> Dictionary:
	if not has_club:
		return {}
	var mates := club_roster().filter(func(m): return not m["is_player"])
	if mates.is_empty() or randf() < 0.45:
		return {}
	var mate: Dictionary = mates[randi() % mates.size()]
	_push_chat(str(mate["name"]), CLUB_CHAT_REPLIES[randi() % CLUB_CHAT_REPLIES.size()], false)
	save()
	return club_chat.back()


const CLUB_MESSAGES := [
	"Welcome! Dig holes, earn stars, have fun.",
	"Every star counts -- play a level a day and we climb.",
	"Cozy club, no pressure. Say hi!",
	"Top 3 this week, let's go!",
	"Bombs ready, lives full, hearts happy.",
]


static func club_icon_for(name: String) -> int:
	if has_club and name == club_name and club_is_owner:
		return club_icon
	return abs(hash("club_icon_" + name)) % CLUB_ICON_COUNT


static func club_message_for(name: String) -> String:
	if has_club and name == club_name and club_is_owner:
		return club_message
	return CLUB_MESSAGES[abs(hash("club_msg_" + name)) % CLUB_MESSAGES.size()]


static func set_club_message(text: String) -> bool:
	if not has_club or not club_is_owner:
		return false
	club_message = TSFilter.clean(text.strip_edges().left(CLUB_MESSAGE_MAX))
	save()
	return true


static func set_club_icon(icon: int) -> bool:
	if not has_club or not club_is_owner:
		return false
	club_icon = clampi(icon, 0, CLUB_ICON_COUNT - 1)
	save()
	return true


## 3-24 characters: letters, digits, spaces, apostrophes and hyphens,
## starting with a letter or digit, and clean.
const CLUB_NAME_MIN := 3
const CLUB_NAME_MAX := 24

static func is_valid_club_name(candidate: String) -> bool:
	var name := candidate.strip_edges()
	if name.length() < CLUB_NAME_MIN or name.length() > CLUB_NAME_MAX:
		return false
	var re := RegEx.new()
	re.compile("^[A-Za-z0-9][A-Za-z0-9 '-]*$")
	return re.search(name) != null and TSFilter.is_clean(name)


static func create_club(new_name: String, icon: int = 0) -> bool:
	var trimmed := new_name.strip_edges()
	if has_club or not is_valid_club_name(trimmed) or coin_count < CLUB_CREATE_COST:
		return false
	coin_count -= CLUB_CREATE_COST
	TSAnalytics.spent("Club", "Create", CLUB_CREATE_COST)
	has_club = true
	club_name = trimmed
	club_is_owner = true
	club_icon = clampi(icon, 0, CLUB_ICON_COUNT - 1)
	club_message = ""
	club_chat = []
	club_joined_date = TSClock.date_string()
	club_joined_unix = int(TSClock.now())
	save()
	return true


static func join_club(target_name: String) -> bool:
	if has_club:
		return false
	has_club = true
	club_name = target_name
	club_is_owner = false
	club_joined_date = TSClock.date_string()
	club_joined_unix = int(TSClock.now())
	_seed_club_chat()
	save()
	return true


static func leave_club() -> void:
	has_club = false
	club_name = ""
	club_is_owner = false
	club_icon = 0
	club_message = ""
	club_chat = []
	club_joined_date = ""
	club_joined_unix = 0
	save()


## Simulated roster -- deterministic per club name and week. The player is
## always in it: Leader of a club they founded, a new Member of one they joined.
static func club_roster() -> Array:
	if not has_club:
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("club_roster_" + club_name + "_" + _period_key("weekly"))
	var npc_count := 0
	if not club_is_owner:
		for club in CLUB_LIST:
			if club["name"] == club_name:
				npc_count = maxi(int(club["members"]) - 1, 0)
				break
	var roster: Array = []
	for i in range(npc_count):
		@warning_ignore("integer_division")
		var rank: String = RANK_LEADER if i == 0 else (RANK_OFFICER if i <= maxi(npc_count / 5, 1) else RANK_MEMBER)
		roster.append({
			"name": CLUB_MEMBER_NAMES[i % CLUB_MEMBER_NAMES.size()],
			"rank": rank,
			"stars": rng.randi_range(0, 60),
			"tenure_seconds": rng.randi_range(3600, 200 * 86400),
			"critter": npc_critter(hash(str(CLUB_MEMBER_NAMES[i % CLUB_MEMBER_NAMES.size()]))),
			"is_player": false,
		})
	roster.append({
		"name": player_name,
		"rank": RANK_LEADER if club_is_owner else RANK_MEMBER,
		"stars": club_score(),
		"tenure_seconds": club_tenure_seconds(),
		"critter": avatar(),
		"is_player": true,
	})
	roster.sort_custom(func(a, b):
		var ra: int = RANK_ORDER.find(a["rank"])
		var rb: int = RANK_ORDER.find(b["rank"])
		if ra != rb:
			return ra < rb
		return int(a["stars"]) > int(b["stars"]))
	return roster


static func club_tenure_seconds() -> int:
	if club_joined_unix <= 0:
		return 0
	return maxi(int(TSClock.now()) - club_joined_unix, 0)


## Weekly club-vs-club board: the player is their club's only real
## contributor, so the club's score is their weekly star total; rival clubs
## are simulated from the week key.
const CLUB_LEADERBOARD_REWARDS := [10000, 5000, 2500]
static var club_leaderboard_key: String = ""
static var club_leaderboard_reward_message: String = ""


static func club_score() -> int:
	return int(period_star_total["weekly"])


static func simulated_club_rivals_for(week_key: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("club_leaderboard_" + week_key)
	var rivals := []
	for club in CLUB_LIST:
		var score := rng.randi_range(10, 120) # drawn even when skipped, so the seed stays stable
		if has_club and club["name"] == club_name:
			continue
		rivals.append({"name": club["name"], "score": score, "is_player": false})
	rivals.sort_custom(func(a, b): return int(a["score"]) > int(b["score"]))
	return rivals


## Must run BEFORE _roll_period("weekly") resets the total it reads.
static func _roll_club_leaderboard() -> void:
	if not has_club:
		return
	var week_key := _period_key("weekly")
	if club_leaderboard_key == week_key:
		return
	if club_leaderboard_key != "":
		_resolve_club_leaderboard(club_leaderboard_key, club_score())
	club_leaderboard_key = week_key


static func _resolve_club_leaderboard(week_key: String, club_total: int) -> void:
	var better := 0
	for rival in simulated_club_rivals_for(week_key):
		if int(rival["score"]) > club_total:
			better += 1
	if better < CLUB_LEADERBOARD_REWARDS.size():
		var reward: int = boost_earned_coins(CLUB_LEADERBOARD_REWARDS[better])
		_queue_board_prize("Club Leaderboard", better + 1, "%d stars" % club_total, reward)
		club_leaderboard_reward_message = "%s placed #%d (%d stars)! Collect +%s coins on Home." % [club_name, better + 1, club_total, fmt_coins(reward)]


static func club_standings() -> Array:
	_roll_club_leaderboard()
	_roll_period("weekly")
	var entries := simulated_club_rivals_for(_period_key("weekly"))
	if has_club:
		entries.append({"name": club_name, "score": club_score(), "is_player": true})
	entries.sort_custom(func(a, b): return int(a["score"]) > int(b["score"]))
	return entries


## Seconds to the coming Monday 00:00 local.
static func seconds_until_weekly_reset() -> int:
	var dt := TSClock.datetime_dict()
	var days_left: int = (8 - int(dt["weekday"])) % 7
	if days_left == 0:
		days_left = 7
	var today_secs: int = int(dt["hour"]) * 3600 + int(dt["minute"]) * 60 + int(dt["second"])
	return days_left * 86400 - today_secs


# -- daily streaks --------------------------------------------------------------
# Two independent streaks: showing up at all (login) and playing the Daily
# Egg. Every 7th day of either pays bombs; each day also has a coin claim.
const STREAK_REWARD_INTERVAL := 7
const STREAK_REWARD_BOMBS := 5
const STREAK_REWARD_SKIPS := 10   # time skips with the 7th day's bombs
const DAILY_LOGIN_REWARD_COINS := 200
const STREAK_MILESTONE_REWARD_COINS := 500
const DAILY_EGG_REWARD_COINS := 500           # each day of the Daily Egg streak
const DAILY_EGG_MILESTONE_REWARD_COINS := 1000 # and every 7th day of it

# -- win streak ----------------------------------------------------------------
# Levels won in a row, from TSNav.FEATURES_UNLOCK_LEVEL on, once
# the feature opens (TSNav.WIN_STREAK_OPEN_DATE, November 4). Three tiers,
# at WIN_STREAK_TIERS wins in a row: from 2, each level starts with a rock
# thrown at it (game.gd); from 4, also WIN_STREAK_PIECES more on the piece
# counter; from 6, a second rock. Losing a level ends the run unless a continue
# saves it; restarting one ends it too. The Daily Egg neither counts nor
# breaks it.
const WIN_STREAK_TIERS := [2, 4, 6]   # the wins in a row each tier starts at
const WIN_STREAK_ROCKS := [0, 1, 1, 2]   # rocks thrown at a level's start, by tier
const WIN_STREAK_PIECES := 2   # added to the piece counter from tier 2
static var win_streak: int = 0
static var win_streak_best: int = 0

# Challenge levels (TSLevels.CHALLENGE_*): the newest one played, won or lost.
static var challenge_done_through: int = 0
static var challenge_intro_seen: bool = false
# Boss fights (TSLevels.BOSS_FIGHT_*): the newest one beaten (each must be, to go on).
static var boss_done_through: int = 0
static var boss_tutorial_seen: bool = false     # the Keeper's walkthrough (level 11, or the first fight)
static var boss_fight_intro_seen: bool = false  # the first boss fight's card: it must be beaten
static var pieces_intro_seen: bool = false   # the piece counter's card, once
static var streak_intro_seen: bool = false   # the win streak's card, once, as its pill first shows
static var starter_chest_given: bool = false   # Home's walkthrough's free chest: never twice, even on a replay


## Settings' Replay Tips: the walkthroughs and one-time cards show again, each
## where it first did -- Home's (the chests, Battle Pass, 7-Day Eggsperience,
## the Daily Egg, the camp), the Collection's and Clubs', the blockers', the
## piece counter's, the win streak's and the next challenge's. Not the lessons
## of levels 1-3 or the boosters' first use (those hand out boosters), and
## never the starter chest again.
static func replay_tips() -> void:
	ship_story_seen = false
	home_tutorial_seen = false
	daily_callout_seen = false
	camp_callout_seen = false
	collection_tutorial_seen = false
	club_intro_seen = false
	tie_tutorial_seen = false
	geode_tutorial_seen = false
	vine_tutorial_seen = false
	bug_tutorial_seen = false
	twin_tutorial_seen = false
	pig_tutorial_seen = false


	lock_tutorial_seen = false
	prism_tutorial_seen = false
	fog_tutorial_seen = false
	thick_fog_seen = false
	blast_tutorial_seen = false
	pieces_intro_seen = false
	streak_intro_seen = false
	challenge_intro_seen = false
	boss_tutorial_seen = false
	boss_fight_intro_seen = false
	starter_chest_given = true
	save()


## The challenge waiting before the next level -- the newest one behind the
## player not yet played -- or -1.
static func challenge_due() -> int:
	var slot := TSLevels.challenge_slot_at(last_level - 1)
	return slot if slot > challenge_done_through else -1


## The boss fight waiting before the next level -- the newest one behind the
## player not yet beaten -- or -1.
static func boss_due() -> int:
	var slot := TSLevels.boss_fight_slot_at(last_level - 1)
	return slot if slot > boss_done_through else -1


## A boss fight is done once it is won (lost, it waits: the next level is behind it).
static func mark_boss_beaten(after: int) -> void:
	boss_done_through = maxi(boss_done_through, after)
	save()


## A challenge counts as played the moment it starts, so quitting can't buy a retry.
static func mark_challenge_played(after: int) -> void:
	challenge_done_through = maxi(challenge_done_through, after)
	save()


static func win_streak_counts(level_number: int) -> bool:
	if not TSNav.win_streak_open():
		return false
	# A save that already had the streak keeps counting from the old level.
	var from := TSNav.LEGACY_FEATURES_UNLOCK_LEVEL if unlock_floor >= TSNav.LEGACY_FEATURES_UNLOCK_LEVEL else TSNav.FEATURES_UNLOCK_LEVEL
	return level_number >= from


static func add_win_streak() -> void:
	win_streak += 1
	win_streak_best = maxi(win_streak_best, win_streak)


## 0 with no streak, else 1-3: the rocks a level starts with.
static func win_streak_tier() -> int:
	var tier := 0
	for wins in WIN_STREAK_TIERS:
		if win_streak >= int(wins):
			tier += 1
	return tier


static func win_streak_rocks() -> int:
	return int(WIN_STREAK_ROCKS[win_streak_tier()])


static func win_streak_pieces() -> int:
	return WIN_STREAK_PIECES if win_streak_tier() >= 2 else 0


static var login_streak_count: int = 0
static var login_streak_last_date: String = ""
static var daily_streak_count: int = 0
static var daily_streak_last_date: String = ""
static var daily_completed_date: String = ""
static var login_reward_claimed_date: String = ""
static var daily_reward_claimed_date: String = ""
## Not saved: a just-happened notice for the Streak screen.
static var streak_reward_message: String = ""


static func _yesterday_of(date_str: String) -> String:
	var unix := Time.get_unix_time_from_datetime_string(date_str + "T00:00:00")
	return Time.get_date_string_from_unix_time(unix - 86400)


static func _append_streak_message(msg: String) -> void:
	streak_reward_message = msg if streak_reward_message == "" else "%s\n%s" % [streak_reward_message, msg]


## Once per real day the app is opened (Home calls it).
static func record_login() -> void:
	var today := TSClock.date_string()
	_mend_streak_dates(today)
	if login_streak_last_date == today:
		return
	if login_streak_last_date != "" and login_streak_last_date == _yesterday_of(today):
		login_streak_count += 1
	elif login_streak_count > 0 and not TSClock.sure():
		# Days missed, by a clock that may be wrong: the streak isn't lost on its word.
		login_streak_last_date = today
		record_quest_event("login")
		save()
		return
	else:
		login_streak_count = 1
	login_streak_last_date = today
	record_quest_event("login")
	if login_streak_count % STREAK_REWARD_INTERVAL == 0:
		bomb_count += STREAK_REWARD_BOMBS
		time_skips += boost_earned_skips(STREAK_REWARD_SKIPS)
		bombs_unlocked = true
		_append_streak_message("Login streak: %d days! +%d bombs, +%d time skips" % [login_streak_count, STREAK_REWARD_BOMBS, boost_earned_skips(STREAK_REWARD_SKIPS)])
	save()


## Once when the player starts the day's Daily Egg.
static func record_daily_play() -> void:
	var today := TSClock.date_string()
	_mend_streak_dates(today)
	if daily_streak_last_date == today:
		return
	if daily_streak_last_date != "" and daily_streak_last_date == _yesterday_of(today):
		daily_streak_count += 1
	elif daily_streak_count > 0 and not TSClock.sure():
		daily_streak_last_date = today   # as in record_login
		save()
		return
	else:
		daily_streak_count = 1
	daily_streak_last_date = today
	if daily_streak_count % STREAK_REWARD_INTERVAL == 0:
		bomb_count += STREAK_REWARD_BOMBS
		time_skips += boost_earned_skips(STREAK_REWARD_SKIPS)
		bombs_unlocked = true
		_append_streak_message("Daily Egg streak: %d days! +%d bombs, +%d time skips" % [daily_streak_count, STREAK_REWARD_BOMBS, boost_earned_skips(STREAK_REWARD_SKIPS)])
	save()


static func can_claim_login_reward() -> bool:
	var today := TSClock.date_string()
	return login_streak_last_date == today and login_reward_claimed_date != today


static func login_reward_amount() -> int:
	return boost_earned_coins(STREAK_MILESTONE_REWARD_COINS if login_streak_count % STREAK_REWARD_INTERVAL == 0 else DAILY_LOGIN_REWARD_COINS)


static func claim_login_reward() -> int:
	if not can_claim_login_reward():
		return 0
	var reward := login_reward_amount()
	coin_count += reward
	TSAnalytics.earned("Daily", "Login", reward)
	login_reward_claimed_date = login_streak_last_date
	login_reward_claimed_amount = reward
	save()
	return reward


## Today's login coins, claimed, can be doubled once by a rewarded ad.
static var login_reward_claimed_amount: int = 0
static var login_reward_doubled_date: String = ""


static func can_double_login_reward() -> bool:
	var today := TSClock.date_string()
	return login_reward_claimed_date == today and login_reward_doubled_date != today and login_reward_claimed_amount > 0


static func double_login_reward() -> int:
	if not can_double_login_reward():
		return 0
	coin_count += login_reward_claimed_amount
	TSAnalytics.earned("Daily", "LoginDouble", login_reward_claimed_amount)
	login_reward_doubled_date = TSClock.date_string()
	save()
	return login_reward_claimed_amount


static func can_claim_daily_reward() -> bool:
	var today := TSClock.date_string()
	return daily_streak_last_date == today and daily_reward_claimed_date != today


static func daily_reward_amount() -> int:
	return boost_earned_coins(DAILY_EGG_MILESTONE_REWARD_COINS if daily_streak_count % STREAK_REWARD_INTERVAL == 0 else DAILY_EGG_REWARD_COINS)


static func claim_daily_reward() -> int:
	if not can_claim_daily_reward():
		return 0
	var reward := daily_reward_amount()
	coin_count += reward
	TSAnalytics.earned("Daily", "Reward", reward)
	daily_reward_claimed_date = daily_streak_last_date
	save()
	return reward


static func has_claimed_all_streak_rewards_today() -> bool:
	var today := TSClock.date_string()
	# Before the Daily Egg unlocks there is only the login streak to collect.
	return login_reward_claimed_date == today and (daily_reward_claimed_date == today or not TSNav.daily_unlocked())


static func mark_daily_completed() -> void:
	daily_completed_date = TSClock.date_string()
	save()


static func is_daily_completed_today() -> bool:
	return daily_completed_date == TSClock.date_string()


# -- the leaderboard name -------------------------------------------------------------

const NAME_TAKEN := "That name is taken -- try another"
const NAME_OFFLINE := "Connect to the internet to check that name"

static var _checking_name := false


## Without a name of their own: still the default one, or one that turned out to
## be somebody else's.
static func needs_name() -> bool:
	return name_taken or Online.name_key(player_name) == Online.name_key(DEFAULT_NAME)


## The leaderboards are theirs, and they must name themselves first (not again
## this run once they couldn't be checked and said "Not now").
static func must_name() -> bool:
	return not naming_off and not name_later and needs_name() and TSNav.leaderboards_open() and stars_open()


## A name the studio has ruled out (store/inbox.json "blocked_names").
static func name_blocked(name: String) -> bool:
	TSInbox.load_cache()
	var key := Online.name_key(name)
	return TSInbox.blocked_names.any(func(n: String) -> bool: return Online.name_key(n) == key)


## The computer players' names are spoken for.
static func _bot_name(name: String) -> bool:
	var key := Online.name_key(name)
	return TSBots.NAMES.any(func(n: String) -> bool: return Online.name_key(n) == key)


## Why `raw` can't be a name, as far as the phone can tell ("" if it might be).
static func name_problem(raw: String) -> String:
	var wanted := raw.strip_edges()
	if wanted.length() < NAME_MIN_LENGTH:
		return "Type a name of at least %d letters" % NAME_MIN_LENGTH
	if Online.name_key(wanted) == Online.name_key(DEFAULT_NAME):
		return "Pick a name of your own"
	if not TSFilter.is_clean(wanted) or name_blocked(wanted):
		return "That name isn't allowed -- please choose another"
	if _bot_name(wanted):
		return NAME_TAKEN
	return ""


## Takes `raw` as the player's name if nobody else has it: done("") once it is
## theirs, or done(why not). Asking needs a connection.
static func choose_name(raw: String, done: Callable) -> void:
	var problem := name_problem(raw)
	if problem != "":
		done.call(problem)
		return
	var wanted := raw.strip_edges().left(NAME_MAX_LENGTH)
	var key := Online.name_key(wanted)
	if key == name_claim and not name_taken:   # theirs already (new capitals or spaces)
		_set_name(wanted, key)
		done.call("")
		return
	Online.claim_name(wanted, func(result: String) -> void:
		if result == "ok":
			if name_claim != key:
				Online.release_name(name_claim)
			_set_name(wanted, key)
			done.call("")
		else:
			done.call(NAME_TAKEN if result == "taken" else NAME_OFFLINE))


static func _set_name(wanted: String, key: String) -> void:
	player_name = wanted
	name_claim = key
	name_taken = false
	save()
	push_boards()   # the boards show the new name


## A name from before names were unique (or saved while the server couldn't be
## asked): claims it, and if somebody else has it, asks for a new one.
static func verify_name() -> void:
	if _checking_name or needs_name():
		return
	var mine := player_name
	var key := Online.name_key(mine)
	if not name_blocked(mine) and key == name_claim:
		return
	if name_blocked(mine) or _bot_name(mine):
		name_taken = true
		save()
		return
	_checking_name = true
	Online.claim_name(mine, func(result: String) -> void:
		_checking_name = false
		if player_name != mine or result == "unavailable":
			return
		if result == "ok":
			name_claim = key
		else:
			name_taken = true
		save())


# -- leaderboards ("stars") ---------------------------------------------------------
# A local placeholder, not a real cross-player board: rivals are fictional,
# their scores seeded from the date, so they are the same for everyone on a
# given day. Swap in a real backend if one is ever set up.
const LEADERBOARD_RIVAL_NAMES := [
	"Sir Wobbles", "Lady Yolk", "Captain Crumble",
	"Mochi Mae", "Professor Peep", "Duchess Doodle",
]
const LEADERBOARD_DAILY_COIN_REWARDS := [2000, 1500, 1000]
const LEADERBOARD_WEEKLY_COIN_REWARDS := [5000, 4000, 3000]
const LEADERBOARD_SEASON_COIN_REWARDS := [10000, 7500, 5000]

static var daily_star_total: int = 0
static var daily_star_date: String = ""
static var period_star_total: Dictionary = {"weekly": 0, "season": 0}
static var period_star_key: Dictionary = {"weekly": "", "season": ""}
static var leaderboard_reward_message: String = ""
## Board prizes are paid for a board's FINAL standing, once it has reset:
## settling queues the prize here, and Home's results card pays it.
static var pending_board_prizes: Array = []
## Finished boards still to be placed online: {period, board, stars}. Each is
## asked once there is a connection (resolve_board_results); a top-3 place
## queues its prize.
static var pending_board_results: Array = []
## Stickers from the Battle Pass (TSStickers; the basic three need no entry),
## and the players whose stickers this player has blocked (Online uids).
static var stickers_owned: Array = []
## Collection sets whose coins have been claimed (TSSets ids).
static var sets_claimed: Array = []
## Each set's rank claimed (TSSets): set id -> 1..MAX_RANK. A set in
## sets_claimed but not here is rank 1 (claimed before sets had ranks).
static var sets_rank: Dictionary = {}
## Where this player last saw themselves on each board: board id -> [rank,
## stars], so the leaderboard can animate a climb (or a slip) since then.
static var board_seen: Dictionary = {}
static var blocked_players: Array = []
## When a leaderboard bot last sent this player a sticker (Online._maybe_bot_sticker).
static var bot_sticker_at := 0

# -- invite a friend (in the Inbox; online.gd's invite section) ----------------
## Each player has a friend code; a newer player enters it in their Inbox (any
## time before level 10) and gets a welcome gift. A friend counts for the one
## who invited them once they reach level 10, and five tiers of rewards come to
## the inviter's Inbox as their friends count up.
const INVITE_FRIEND_LEVEL := 10
const INVITE_TIERS := [
	{"friends": 1, "rewards": {"coins": 2000}},
	{"friends": 2, "rewards": {"coins": 3000, "bomb": 2}},
	{"friends": 3, "rewards": {"coins": 5000, "materials": 300}},
	{"friends": 4, "rewards": {"coins": 7500, "swap": 3, "rocks": 3}},
	{"friends": 5, "rewards": {"coins": 15000, "materials": 1000, "bomb": 3, "swap": 3, "rocks": 3}},
]
const INVITE_WELCOME := {"coins": 1000, "bomb": 1}   # for entering a friend's code
const INVITE_NEW_DAYS := 7   # a code can be entered in a player's first week only (the rules check it too)
## The day this player first played on this phone ("2026-12-03"). Saves from
## before it was kept read as long ago.
static var first_play_date := ""
static var invite_code := ""         # this player's friend code ("" till made online)
static var invited_by := ""          # the inviter's player id, once a code is entered
static var invite_level_sent := 0    # the level last told to the inviter (up to 10)
static var invite_friends: Array = []   # who this player invited, last fetched: {uid, name, avatar, level}


## How many invited friends have reached level 10.
static func invite_friends_done() -> int:
	return invite_friends.filter(func(f: Dictionary) -> bool: return int(f.get("level", 0)) >= INVITE_FRIEND_LEVEL).size()


## A friend's code can be entered once, by a new player: before level 10
## (they climb to 10 after) and in their first week.
static func can_enter_invite_code() -> bool:
	return invited_by == "" and last_level < INVITE_FRIEND_LEVEL and days_since_first_play() < INVITE_NEW_DAYS


static func days_since_first_play() -> int:
	if first_play_date == "":
		return 1 << 20
	var then := Time.get_unix_time_from_datetime_string(first_play_date)
	var today := Time.get_unix_time_from_datetime_string(TSClock.date_string())
	return int(round(float(today - then) / 86400.0))
## Boards this player's row was written to online. Only these can pay a prize:
## a board from before the online leaderboards (the simulated ones, or the
## local day and week before the switch to UTC) has nobody on it online, and
## would otherwise rank everyone first.
static var boards_joined: Array = []
## Prizes are paid only on a board with at least this many players, so a
## near-empty board isn't a free top 3.
const BOARD_MIN_FOR_PRIZES := 10


static func _queue_board_prize(board: String, place: int, score: String, coins: int) -> void:
	pending_board_prizes.append({"board": board, "place": place, "score": score, "coins": coins})


static func claim_board_prizes() -> int:
	var total := 0
	for p in pending_board_prizes:
		total += int(p["coins"])
	pending_board_prizes = []
	coin_count += total
	TSAnalytics.earned("Leaderboard", "Prize", total)
	if total > 0:
		save()
	return total


static func _append_leaderboard_message(msg: String) -> void:
	leaderboard_reward_message = msg if leaderboard_reward_message == "" else "%s\n%s" % [leaderboard_reward_message, msg]


static func _roll_leaderboard_day() -> void:
	var today := TSClock.utc_date_string()   # the shared board's day: UTC, the same for everyone
	if daily_star_date == today:
		return
	if daily_star_date > today:   # the clock was ahead: back to the day it really is, with its stars
		daily_star_total += _take_back_board(Online.board_id("daily", today))
		daily_star_date = today
		return
	if daily_star_date != "" and daily_star_total > 0:
		_resolve_leaderboard_day(daily_star_date, daily_star_total)
	daily_star_date = today
	daily_star_total = 0


## A board closed early by a clock set ahead, open again: its result no longer
## waits for a prize. Returns the stars it held.
static func _take_back_board(board: String) -> int:
	for r: Dictionary in pending_board_results:
		if str(r["board"]) == board:
			pending_board_results.erase(r)
			return int(r["stars"])
	return 0


static func _resolve_leaderboard_day(date_str: String, player_total: int) -> void:
	if not TSNav.leaderboards_open():
		return
	pending_board_results.append({"period": "daily", "board": Online.board_id("daily", date_str), "stars": player_total})


## Places each finished board online, as its players (and bots) finished it; a
## top-3 place queues its coins (Home's results card pays them). Boards it can't
## ask about yet wait for the next try. done() runs after each one placed.
static func resolve_board_results(done := Callable()) -> void:
	if pending_board_results.is_empty() or not Online.enabled() or not TSClock.sure():
		return
	settle_boards()   # on the confirmed time, so a board a wrong clock closed isn't paid early
	for r: Dictionary in pending_board_results.duplicate():
		if not boards_joined.has(str(r["board"])):
			pending_board_results.erase(r)   # never played online: nothing to place
			save()
			continue
		Online.place_on(str(r["board"]), int(r["stars"]), func(place: int) -> void:
			if place <= 0 or not pending_board_results.has(r):
				return
			if place <= 3:
				# A top-3 place pays only on a board with enough players.
				Online.board_size(str(r["board"]), func(n: int) -> void:
					if n < 0 or not pending_board_results.has(r):
						return
					# The bots that topped the board up count too, as the player saw it.
					var bots := TSBots.fill_count(str(r["board"]), n)
					var final_place := place + TSBots.beating(str(r["board"]), bots, int(r["stars"]))
					_settle_board_result(r, final_place if n + bots >= BOARD_MIN_FOR_PRIZES else 0)
					if done.is_valid():
						done.call())
				return
			_settle_board_result(r, place)
			if done.is_valid():
				done.call())


## A finished board placed: its prize queued if `place` is in the top 3.
static func _settle_board_result(r: Dictionary, place: int) -> void:
	pending_board_results.erase(r)
	boards_joined.erase(str(r["board"]))
	var period := str(r["period"])
	if period == "snowball":   # a Snowball Fight team's Top Throwers
		if place > 0 and place <= TSSnowball.TOP_COINS.size():
			var won: int = boost_earned_coins(TSSnowball.TOP_COINS[place - 1])
			var look := str(r.get("look", "snow"))   # a row queued before the Confetti Clash is a Snowball Fight
			var team_name := TSSnowball.team_name(str(r.get("team", "")), look)
			var count := TSSnowball.words("count", look) % fmt_coins(int(r["stars"]))
			_queue_board_prize(TSSnowball.words("prize", look), place, count, won)
			_append_leaderboard_message("%s: #%d thrower for %s (%s)! Collect +%s coins on Home." % [TSSnowball.words("title", look), place, team_name, count, fmt_coins(won)])
		save()
		return
	var table: Array = LEADERBOARD_DAILY_COIN_REWARDS if period == "daily" else (LEADERBOARD_WEEKLY_COIN_REWARDS if period == "weekly" else LEADERBOARD_SEASON_COIN_REWARDS)
	if place > 0 and place <= table.size():
		var coins: int = boost_earned_coins(table[place - 1])
		_queue_board_prize("%s Leaderboard" % period.capitalize(), place, "%d stars" % int(r["stars"]), coins)
		_append_leaderboard_message("%s leaderboard: #%d place (%d stars)! Collect +%s coins on Home." % [period.capitalize(), place, int(r["stars"]), fmt_coins(coins)])
	save()


## Coins per star on a win. Live-tunable.
static func coins_per_star() -> int:
	return TSTunables.get_int("coins_per_star")


## Every difficulty pays the base; Extreme pays double.
const DIFFICULTY_COIN_MULTIPLIER := [1.0, 1.0, 1.0, 1.0, 2.0] # Beginner .. Extreme, as in Duckdoku

static func difficulty_coin_multiplier(difficulty: int) -> float:
	if difficulty < 0 or difficulty >= DIFFICULTY_COIN_MULTIPLIER.size():
		return 1.0
	return float(DIFFICULTY_COIN_MULTIPLIER[difficulty])


## The coins a win pays for `stars_earned` stars, camp bonus included.
static func win_coin_payout(stars_earned: int, difficulty: int = 0) -> int:
	var base := stars_earned * coins_per_star() * (1.0 + camp_coin_bonus_percent() / 100.0)
	var paid := boost_earned_coins(roundi(base * difficulty_coin_multiplier(difficulty)))
	if has_membership("coins"):
		paid = roundi(paid * (1.0 + MEMBER_WIN_BONUS_PERCENT / 100.0))   # Coin Club
	return paid


## A wallet total, short enough for its pill: "99,999" in full, then "100k",
## "254k", and from a million "1.2M".
static func fmt_wallet(n: int) -> String:
	if absi(n) >= 1000000:
		@warning_ignore("integer_division")
		var tenths := n / 100000   # rounded down, as the k are
		return ("%dM" % (tenths / 10)) if tenths % 10 == 0 else ("%d.%dM" % [tenths / 10, absi(tenths % 10)])
	if absi(n) >= 100000:
		@warning_ignore("integer_division")
		return "%dk" % (n / 1000)
	return fmt_coins(n)


## "180,030" -- every coin figure the player reads goes through this.
static func fmt_coins(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## The No Ads pass and an active Battle Pass each add their bonus to every
## coin EARNED (wins, streaks, prizes, pass tiers -- not purchases).
const BATTLE_PASS_COIN_BONUS_PERCENT := 5

static func battle_pass_active() -> bool:
	return battle_pass_purchased and battle_pass_seconds_remaining() > 0


static func earned_coin_bonus_percent() -> int:
	var pct := 0
	pct += season_bonus_percent()   # season trophies, for good
	if no_ads:
		pct += no_ads_coin_bonus_percent()
	if battle_pass_active():
		pct += BATTLE_PASS_COIN_BONUS_PERCENT
	return pct


## Time skips earned in play (chests, login and Daily Egg streaks, Battle Pass
## tiers), times the remote-tunable "skips_earned_percent" (TSTunables; 200 =
## twice the base). Purchases and inbox gifts are not boosted.
static func boost_earned_skips(base: int) -> int:
	return roundi(base * TSTunables.get_int("skips_earned_percent") / 100.0)


## Materials earned in play (wins, chests, the mine, the Battle Pass and its
## Bonus Chest), times the remote-tunable "materials_earned_percent" (TSTunables;
## 120 = 20% more). Purchases and inbox gifts are not boosted.
static func boost_earned_materials(base: int) -> int:
	return roundi(base * TSTunables.get_int("materials_earned_percent") / 100.0 * (1.0 + season_bonus_percent() / 100.0))   # season trophies add theirs


static func boost_earned_coins(base: int) -> int:
	var pct := earned_coin_bonus_percent()
	if pct <= 0:
		return base
	return roundi(base * (1.0 + pct / 100.0))


## Stars only start counting once the Battle Pass exists (the level-7 features).
static func stars_open() -> bool:
	return TSNav.features_unlocked()


## Coins paid by something other than the level just played (an Eggsperience day
## finishing): logged here so the win card can list them.
static var coin_notices: Array[Dictionary] = []

static func note_coins(label: String, coins: int) -> void:
	if coins > 0:
		coin_notices.append({"label": label, "coins": coins})
		TSAnalytics.earned("Event", label.get_slice(" Day", 0).replace(" ", ""), coins)   # "Eggsperience Day 3" -> Eggsperience


## Settles every board whose day, week or season has rolled over.
static func settle_boards() -> void:
	if not TSNav.leaderboards_open():
		return
	_roll_leaderboard_day()
	if TSNav.clubs_open():
		_roll_club_leaderboard()
	_roll_period("weekly")
	_roll_period("season")


## A win: stars = lives left + bonus (the first-attempt bonus). Pays coins
## per star, climbs the Battle Pass, and adds to every board. Returns the
## stars awarded (0 before the pass opens -- the coins are still paid).
static func add_stars(lives_remaining: int, bonus: int = 0, difficulty: int = 0) -> int:
	var earned: int = maxi(lives_remaining, 0) + maxi(bonus, 0)
	var win_coins := win_coin_payout(earned, difficulty)
	coin_count += win_coins
	TSAnalytics.earned("Level", "Win", win_coins)
	if not stars_open():
		save()
		return 0
	add_battle_pass_xp(earned)
	add_lifetime("stars", earned)   # lifetime stats count each star once
	var counted := earned * star_multiplier()
	if TSNav.leaderboards_open():
		settle_boards()
		daily_star_total += counted
		period_star_total["weekly"] += counted
		period_star_total["season"] += counted
		push_boards()
	save()
	return counted


## The board a period is on now (its Online id).
static func current_board(period: String) -> String:
	if period == "daily":
		_roll_leaderboard_day()
		return Online.board_id("daily", daily_star_date)
	_roll_period(period)
	return Online.board_id(period, period_star_key[period])


## This player's stars on a period's board now.
static func my_board_stars(period: String) -> int:
	return daily_star_total if period == "daily" else int(period_star_total[period])


## Writes this player's row on every board (after a win, a new name or avatar).
static func push_boards() -> void:
	verify_name()
	if needs_name():
		return   # no row under the default name, or somebody else's
	for period in ["daily", "weekly", "season"]:
		Online.push(current_board(period), my_board_stars(period))


## A board's rows as last fetched from Online, topped up with bots while there
## are few players (TSBots), none from blocked players, with this player's own
## row, as it stands on the phone, in its place.
static func standings_for(period: String) -> Array:
	var board := current_board(period)
	var others: Array = Online.entries(board).filter(func(e: Dictionary) -> bool: return not e.get("is_player", false))
	var entries: Array = others.duplicate()
	if Online.boards.has(board):   # only once the board has been fetched: nothing made up offline
		var real := others.size() + (1 if my_board_stars(period) > 0 else 0)
		entries.append_array(TSBots.rows(board, TSBots.fill_count(board, real), TSBots.progress(board)))
	entries = entries.filter(func(e: Dictionary) -> bool: return not blocked_players.has(e.get("uid", "")))
	entries.append({"uid": Online.uid, "name": player_name, "avatar": avatar(), "stars": my_board_stars(period), "is_player": true})
	entries.sort_custom(func(a, b): return int(a["stars"]) > int(b["stars"]) or (int(a["stars"]) == int(b["stars"]) and a.get("is_player", false) and not b.get("is_player", false)))
	return entries


## A board's current key. The season board runs with the Battle Pass season
## (the packs in res://seasons/), so the two start and end together.
static func _period_key(period: String) -> String:
	if period == "season":
		return "S%d" % battle_pass_season_number()
	return "W%d" % _local_week_index()


static func period_length_days(period: String) -> int:
	if period == "weekly":
		return 7
	var n := battle_pass_season_number()
	@warning_ignore("integer_division")
	return maxi(1, (_season_end(n) - _board_season_start(n)) / 86400)


## The length of the board `key` (a finished one, scored as the next begins).
static func _board_length_days(period: String, key: String) -> int:
	if period == "season" and key.begins_with("S"):
		var n := int(key.substr(1))
		@warning_ignore("integer_division")
		return maxi(1, (_season_end(n) - _board_season_start(n)) / 86400)
	return 7 if period == "weekly" else 30   # a monthly season board from before the seasons lined up


static func period_days_elapsed(period: String) -> int:
	if period == "weekly":
		return (_utc_day_index() + 3) % 7 + 1
	@warning_ignore("integer_division")
	return clampi((int(TSClock.now()) - _board_season_start(battle_pass_season_number())) / 86400 + 1, 1, period_length_days(period))


## Where season `n`'s board starts counting: the season's start, or the day
## the leaderboards opened if that came later (so the first board's rivals
## don't bring weeks of stars the player could never have earned).
static func _board_season_start(n: int) -> int:
	return maxi(_season_start(n), int(Time.get_unix_time_from_datetime_string(TSNav.LEADERBOARDS_OPEN_DATE + "T00:00:00")))


## Seconds until the season board (and the Battle Pass season) ends.
static func seconds_until_season_reset() -> int:
	return maxi(_season_end(battle_pass_season_number()) - int(TSClock.now()), 0)


## Days since the epoch in local time (1970-01-01 was a Thursday, so +3 makes
## Monday the start of each week).
static func _local_day_index() -> int:
	var date := TSClock.date_string()
	return int(Time.get_unix_time_from_datetime_string(date + "T00:00:00") / 86400)


static func _local_week_index() -> int:
	@warning_ignore("integer_division")
	return (_local_day_index() + 3) / 7


## A leaderboard's current key: as _period_key, but its week runs in UTC so
## every player is on the same board (quests, clubs and the shop keep the
## player's local week).
static func _board_key(period: String) -> String:
	if period == "season":
		return _period_key("season")
	@warning_ignore("integer_division")
	return "W%d" % ((_utc_day_index() + 3) / 7)


## Days since the epoch in UTC.
static func _utc_day_index() -> int:
	@warning_ignore("integer_division")
	return int(TSClock.now()) / 86400


## Seconds to the leaderboards' next day and week, at UTC midnight (the week
## from Monday).
static func seconds_until_board_day() -> int:
	return 86400 - int(TSClock.now()) % 86400


static func seconds_until_board_week() -> int:
	return (6 - (_utc_day_index() + 3) % 7) * 86400 + seconds_until_board_day()


static func _roll_period(period: String) -> void:
	var key := _board_key(period)
	if period_star_key[period] == key:
		return
	var prev_key: String = period_star_key[period]
	var prev_total: int = period_star_total[period]
	if prev_key.substr(0, 1) == key.substr(0, 1) and prev_key.substr(1).is_valid_int() and int(prev_key.substr(1)) > int(key.substr(1)):
		# As in _roll_leaderboard_day: the clock was ahead.
		period_star_total[period] = prev_total + _take_back_board(Online.board_id(period, key))
		period_star_key[period] = key
		return
	if prev_key != "" and prev_total > 0:
		_resolve_period(period, prev_key, prev_total)
	period_star_key[period] = key
	period_star_total[period] = 0


static func _resolve_period(period: String, key: String, player_total: int) -> void:
	if not TSNav.leaderboards_open():
		return
	pending_board_results.append({"period": period, "board": Online.board_id(period, key), "stars": player_total})


# -- Battle Pass ------------------------------------------------------------------
# Seasons are the packs in res://seasons/ (TSSeasons): each names its own start
# date, and it ends when the next pack starts. Past the last pack, seasons run
# BATTLE_PASS_DAYS and the four looks below repeat. The season state resets on
# its own the next time anything touches the pass after a boundary.
const BATTLE_PASS_DAYS := 28
## The legacy grid: the leaderboard rules were written against these dates, and
## the game falls back to them if the packs cannot be read. Season 1 opened on
## the day this calendar came in and runs to Dec 1; season 2, Christmas, starts
## then. Seasons 1-4's packs reproduce it (season 3 on Dec 29, season 4 on Jan 26).
const BATTLE_PASS_CALENDAR := ["2026-10-16", "2026-12-01"]
## Season 1 carries on the season that was running when the calendar came in
## (the old 28-day bucket 740): same saved key, so its stars, claims and any
## bought pass carry over.
const BATTLE_PASS_FIRST_KEY := "BP740"
const BATTLE_PASS_TIER_COUNT := 30
const BATTLE_PASS_TIER_BASE := 30
const BATTLE_PASS_TIER_STEP := 1
## What each tier asks, as a percent of BASE + STEP a tier (to the nearest
## star), from a season on: [season, percent]. Autumn (season 1) asked 100%,
## 1,276 stars for all 30 tiers. From Christmas (season 2, 1 Dec 2026) 150%:
## 1,921 stars (with the weekends' double stars, about 17% more play than
## autumn asked). From New Year (season 3, 29 Dec 2026) 15% more again, 173%:
## 2,208 stars (battle_pass_star_percent). The save records the percent its
## stars were banked under ("battle_pass_cost"): a build without a change
## records the old one, so a player who updates partway through a season keeps
## their tier (_rescaled_pass_xp).
const BATTLE_PASS_STAR_PERCENTS := [[2, 150], [3, 173]]
const BATTLE_PASS_PRICE_LABEL := "$4.99"
const TIER_BUY_COINS_PER_STAR := 250

static var battle_pass_key: String = ""
static var battle_pass_xp: int = 0 # stars banked this season
static var battle_pass_purchased: bool = false
static var battle_pass_free_claimed: Array = []
static var battle_pass_paid_claimed: Array = []
## Past the last tier the pass keeps going: every BONUS_CHEST_STARS more stars
## fills a Bonus Chest of coins and materials (more with the premium track),
## as many as the player earns. How many this season's pass has paid out:
static var battle_pass_bonus_claimed: int = 0
const BONUS_CHEST_STARS := 50
const BONUS_CHEST_COINS := 2000
const BONUS_CHEST_MATERIALS := 150
const BONUS_CHEST_PREMIUM_TIMES := 2   # the premium track doubles each chest


## What season `n`'s tiers ask (this one's for 0), as a percent.
static func battle_pass_star_percent(n := 0) -> int:
	var season := n if n > 0 else battle_pass_season_number()
	var percent := 100
	for step: Array in BATTLE_PASS_STAR_PERCENTS:
		if season >= int(step[0]):
			percent = int(step[1])
	return percent


## A tier's stars at `percent` (this season's for 0).
static func battle_pass_tier_cost(tier: int, percent := 0) -> int:
	if tier <= 1:
		return 0
	if percent <= 0:
		percent = battle_pass_star_percent()
	return roundi((BATTLE_PASS_TIER_BASE + (tier - 2) * BATTLE_PASS_TIER_STEP) * percent / 100.0)


static func battle_pass_stars_for_tier(tier: int, percent := 0) -> int:
	if percent <= 0:
		percent = battle_pass_star_percent()
	var total := 0
	for t in range(1, tier + 1):
		total += battle_pass_tier_cost(t, percent)
	return total


## Stars banked when the tiers asked `from` percent, as they stand at `to`: the
## same tier reached and the same share of the way to the next; past the last
## tier, the same stars over it (so the Bonus Chests stay as they were).
static func _rescaled_pass_xp(xp: int, from: int, to: int) -> int:
	if from == to or xp <= 0:
		return xp
	var tier := 0
	while tier < BATTLE_PASS_TIER_COUNT and xp >= battle_pass_stars_for_tier(tier + 1, from):
		tier += 1
	var over := xp - battle_pass_stars_for_tier(tier, from)
	if tier >= BATTLE_PASS_TIER_COUNT:
		return battle_pass_stars_for_tier(tier, to) + over
	@warning_ignore("integer_division")
	return battle_pass_stars_for_tier(tier, to) + over * battle_pass_tier_cost(tier + 1, to) / battle_pass_tier_cost(tier + 1, from)


static func _battle_pass_key() -> String:
	var n := battle_pass_season_number()
	return BATTLE_PASS_FIRST_KEY if n == 1 else "S%d" % n


## When season `n` (1-based) began. The packs say so (TSSeasons).
static func _season_start(n: int) -> int:
	return TSSeasons.start_of(n)


## When season `n` (1-based) ends: the next pack's start, or BATTLE_PASS_DAYS
## later when nothing follows it.
static func _season_end(n: int) -> int:
	return TSSeasons.end_of(n)


static func _sized_claim_array(arr: Array) -> Array:
	var result: Array = arr.duplicate()
	while result.size() < BATTLE_PASS_TIER_COUNT:
		result.append(false)
	if result.size() > BATTLE_PASS_TIER_COUNT:
		result.resize(BATTLE_PASS_TIER_COUNT)
	return result


static func _roll_battle_pass() -> void:
	battle_pass_free_claimed = _sized_claim_array(battle_pass_free_claimed)
	battle_pass_paid_claimed = _sized_claim_array(battle_pass_paid_claimed)
	var key := _battle_pass_key()
	if battle_pass_key == key:
		return
	if battle_pass_key != "" and _season_of_key(battle_pass_key) > battle_pass_season_number():
		battle_pass_key = key   # the clock was ahead: keep the stars, the claims and a bought pass
		save()
		return
	# A new season. Anything the last one owed that wasn't claimed is collected
	# now, from that season's own rewards (the pass's tiers it reached; the
	# premium track too if it was bought), and Home says what came in.
	var old_key := battle_pass_key
	var old_xp := battle_pass_xp
	var old_bought := battle_pass_purchased
	var old_free: Array = battle_pass_free_claimed.duplicate()
	var old_paid: Array = battle_pass_paid_claimed.duplicate()
	var old_bonus := battle_pass_bonus_claimed
	battle_pass_key = key   # first, so anything below that reads the pass sees the new season
	battle_pass_xp = 0
	battle_pass_purchased = false
	battle_pass_free_claimed.fill(false)
	battle_pass_paid_claimed.fill(false)
	battle_pass_bonus_claimed = 0
	if old_key != "":
		_collect_left_behind(_season_of_key(old_key), old_xp, old_bought, old_free, old_paid)
		var old_percent := battle_pass_star_percent(_season_of_key(old_key))
		for _i in maxi(_bonus_chests_for(old_xp, old_percent) - old_bonus, 0):
			_collect_reward(battle_pass_bonus_reward(old_bought))
	save()


## What a finished season's pass still owed, collected for the player:
## battle_pass_auto_claimed sums it up for Home's card (it adds up if two
## seasons pass before Home shows it).
static var battle_pass_auto_claimed: Dictionary = {}

static func _collect_left_behind(season_n: int, xp: int, bought: bool, free_claimed: Array, paid_claimed: Array) -> void:
	var reached := 0
	var percent := battle_pass_star_percent(season_n)
	while reached < BATTLE_PASS_TIER_COUNT and xp >= battle_pass_stars_for_tier(reached + 1, percent):
		reached += 1
	for t in range(1, reached + 1):
		if t - 1 < free_claimed.size() and not bool(free_claimed[t - 1]):
			_collect_reward(battle_pass_free_reward(t, season_n))
		if bought and t - 1 < paid_claimed.size() and not bool(paid_claimed[t - 1]):
			_collect_reward(battle_pass_paid_reward(t, season_n))


static func _collect_reward(reward: Dictionary) -> void:
	var s := battle_pass_auto_claimed
	var before := {"coins": coin_count, "materials": materials, "skips": time_skips, "bomb": bomb_count, "pass_tickets": pass_tickets}
	_apply_reward(reward)
	TSAnalytics.earned("BattlePass", "SeasonEnd", coin_count - int(before["coins"]), materials - int(before["materials"]))
	s["coins"] = int(s.get("coins", 0)) + coin_count - int(before["coins"])
	s["materials"] = int(s.get("materials", 0)) + materials - int(before["materials"])
	s["skips"] = int(s.get("skips", 0)) + time_skips - int(before["skips"])
	s["bomb"] = int(s.get("bomb", 0)) + bomb_count - int(before["bomb"])
	s["pass_tickets"] = int(s.get("pass_tickets", 0)) + pass_tickets - int(before["pass_tickets"])
	for k in ["critter", "part", "sticker"]:
		if reward.has(k):
			var list: Array = s.get(k + "s", [])
			list.append(reward[k])
			s[k + "s"] = list


## The season a pass key was for: 1 for the first, "S2" -> 2; an older key
## from before the calendar counts as the season before this one.
static func _season_of_key(key: String) -> int:
	if key == BATTLE_PASS_FIRST_KEY:
		return 1
	if key.begins_with("S") and key.substr(1).is_valid_int():
		return int(key.substr(1))
	return maxi(1, battle_pass_season_number() - 1)


static func battle_pass_seconds_remaining() -> int:
	_roll_battle_pass()
	return maxi(_season_end(battle_pass_season_number()) - int(TSClock.now()), 0)


static func battle_pass_tier() -> int:
	_roll_battle_pass()
	var tier := 0
	while tier < BATTLE_PASS_TIER_COUNT and battle_pass_xp >= battle_pass_stars_for_tier(tier + 1):
		tier += 1
	return tier


static func battle_pass_tier_progress() -> int:
	var tier := battle_pass_tier()
	if tier >= BATTLE_PASS_TIER_COUNT:
		return 0
	return battle_pass_xp - battle_pass_stars_for_tier(tier)


static func battle_pass_open() -> bool:
	return TSNav.features_unlocked() and battle_pass_seconds_remaining() > 0


## How many times a star counts toward the leaderboards and the Battle Pass
## now: on Saturday and Sunday (local time) the "weekend_star_multiplier"
## tunable's 2 (1 turns it off; never more than MAX_STAR_MULTIPLIER).
const MAX_STAR_MULTIPLIER := 5


static func star_multiplier() -> int:
	@warning_ignore("integer_division")
	var weekday := (TSClock.local_unix() / 86400 + 3) % 7   # Monday is 0
	if weekday < 5:
		return 1
	return clampi(TSTunables.get_int("weekend_star_multiplier"), 1, MAX_STAR_MULTIPLIER)


## Stars for the pass, counted `times` over (0: as stars earned now count,
## star_multiplier). Returns what was credited.
static func add_battle_pass_xp(amount: int, times := 0) -> int:
	if not battle_pass_open():
		return 0
	_roll_battle_pass()
	var credited: int = maxi(amount, 0) * (times if times > 0 else star_multiplier())
	battle_pass_xp += credited
	return credited


static func battle_pass_tier_buy_cost() -> int:
	var tier := battle_pass_tier()
	if tier >= BATTLE_PASS_TIER_COUNT:
		return 0
	var needed: int = battle_pass_stars_for_tier(tier + 1) - battle_pass_xp
	return maxi(needed, 1) * TIER_BUY_COINS_PER_STAR


## Two Battle Pass currencies, sent as inbox gifts (TSInbox): a Tier Skip
## moves the pass up one tier; PASS_TICKETS_FOR_PREMIUM Pass Tickets unlock
## this season's premium track. Both keep from season to season.
const PASS_TICKETS_FOR_PREMIUM := 10
## From the Christmas season (season 2) on, every season's pass gives Pass
## Tickets: one on each of these tiers, on top of what the tier already pays
## -- 2 on the free track, 3 on the premium one.
const PASS_TICKET_SEASON := 2
const PASS_TICKET_FREE_TIERS := [12, 24]
const PASS_TICKET_PAID_TIERS := [8, 18, 28]
static var tier_skips: int = 0
static var pass_tickets: int = 0


static func can_use_tier_skip() -> bool:
	return tier_skips > 0 and battle_pass_open() and battle_pass_tier() < BATTLE_PASS_TIER_COUNT


## Spends a Tier Skip: the pass moves up to the start of the next tier.
static func use_tier_skip() -> bool:
	if not can_use_tier_skip():
		return false
	var tier := battle_pass_tier()
	tier_skips -= 1
	battle_pass_xp = battle_pass_stars_for_tier(tier + 1)
	save()
	return true


static func can_redeem_pass_tickets() -> bool:
	_roll_battle_pass()
	return pass_tickets >= PASS_TICKETS_FOR_PREMIUM and not battle_pass_purchased and battle_pass_open()


## Trades PASS_TICKETS_FOR_PREMIUM tickets for this season's premium track.
static func redeem_pass_tickets() -> bool:
	if not can_redeem_pass_tickets():
		return false
	pass_tickets -= PASS_TICKETS_FOR_PREMIUM
	battle_pass_purchased = true
	save()
	return true


static func purchase_battle_pass_tier() -> bool:
	if not battle_pass_open():
		return false
	var cost := battle_pass_tier_buy_cost()
	if cost <= 0 or coin_count < cost:
		return false
	var tier := battle_pass_tier()
	coin_count -= cost
	TSAnalytics.spent("BattlePass", "Tier", cost)
	battle_pass_xp = battle_pass_stars_for_tier(tier + 1)
	save()
	return true


static func purchase_battle_pass() -> bool:
	_roll_battle_pass()
	if battle_pass_purchased:
		return false
	battle_pass_purchased = true
	save()
	return true


## Collectibles per season -- {tier: critter} per track, and {tier: part} on
## the premium one (a free fix or upgrade of that ship part); coins and bombs
## are the same every season -- and its "theme", which dresses the pass (the
## banner, the icon), and its "name", shown under "Season N" on the banner.
## Season 1 is the autumn one that was running when the calendar came in (so what players saw stays put); season 2 is Christmas,
## 3 New Year's, 4 Valentine's.
## The packs (res://seasons/) are what the pass reads now; the critters are
## named there and resolved back to these indexes. Past the last pack, later
## seasons still walk this list and wrap. Each season's premium critters are
## pass-only.
const BATTLE_PASS_SEASON_REWARDS := [
	{"theme": "autumn", "name": "Harvest Feast", "free_critters": {15: 31, 30: 99}, "paid_critters": {1: 52, 30: 82}, "paid_parts": {25: PART_COCKPIT}}, # Autumn, Patch; Camper, Turkey; the cockpit
	{"theme": "christmas", "name": "Winter Wonderland", "free_critters": {15: 70, 30: 3}, "paid_critters": {1: 91, 30: 71}, "paid_parts": {25: PART_ENGINE}, "free_stickers": {10: "snowman", 20: "cocoa"}, "paid_stickers": {5: "jolly", 15: "gift"}}, # Snowman, Ginger; Santa, Frost Queen; the engine
	{"theme": "newyear", "name": "Midnight Sparkle", "free_critters": {15: 49, 30: 56}, "paid_critters": {1: 32, 30: 4}, "paid_parts": {25: PART_FINS}, "free_stickers": {10: "party", 20: "midnight"}, "paid_stickers": {5: "cheers", 15: "boom"}}, # Party, Flurry; Firework, Goldie; the fins
	{"theme": "valentine", "name": "Love in Bloom", "free_critters": {15: 87, 30: 11}, "paid_critters": {1: 42, 30: 101}, "paid_parts": {25: PART_PORTHOLES}}, # Rosie, Smooch; Cupid, Princess; the portholes
]
## The premium critters -- the Camper and the Turkey (autumn),
## Santa and the Frost Queen (Christmas), Firework and Goldie (New Year),
## Cupid and the Princess (Valentine's).
## Pass-only while their season runs (and before it); once it has ended they
## join the Collection to buy with coins, like any other critter.
const BATTLE_PASS_EXCLUSIVE_CRITTERS := [52, 82, 91, 71, 32, 4, 42, 101]


## The theme dressing the pass this season ("autumn", "christmas", "newyear", "valentine"),
## from this season's pack.
static func season_theme() -> String:
	return str(season_rewards().get("theme", "autumn"))


## The name of the season running now (or season `n`), for the Battle Pass's banner.
static func season_name(n := 0) -> String:
	return str(season_rewards(n).get("name", ""))


## The Battle Pass banner for the season running now (the Shop's pass card
## and the pass screen): the Christmas one in the Christmas season, the autumn
## one otherwise (tools/make_pass_banner builds the Christmas one). A pack names
## the file it wants; one that is not there is still this generic banner.
static func season_banner() -> Texture2D:
	var path := TSSeasons.banner_for(battle_pass_season_number())
	if path == "" or not ResourceLoader.exists(path):
		path = "res://icons/battle_pass_banner.png"
	return load(path)


## The season running now (or `at`, in TSClock seconds), from 1. The packs'
## start dates decide it (TSSeasons). A new one starts only on the network's word
## for the date: it ends a bought pass and leaves the camp behind, and a phone's
## clock set ahead must not do that. Until then it is the last confirmed time's.
static func battle_pass_season_number(at := -1) -> int:
	var now := at if at >= 0 else int(TSClock.now())
	if at < 0 and not TSClock.sure() and TSClock.floor_now() > 0.0:
		now = int(TSClock.floor_now())
	return TSSeasons.number_at(now)


## Whether season `n` (this one for 0) gives Pass Tickets.
static func _tickets_season(n: int) -> bool:
	return (n if n > 0 else battle_pass_season_number()) >= PASS_TICKET_SEASON


## A season's rewards: this one's, or season `n`'s. The pack names the critters;
## the row that comes back is still tier -> index, as the pass has always read it.
static func season_rewards(n := 0) -> Dictionary:
	if n <= 0:
		n = battle_pass_season_number()
	return TSSeasons.rewards_for(n)


static func is_critter_pass_exclusive(i: int) -> bool:
	return BATTLE_PASS_EXCLUSIVE_CRITTERS.has(i) and not _is_past_pass_critter(i)


## The season a premium critter is first a pass reward (1-based), or 0.
static func _pass_critter_season(i: int) -> int:
	var from_packs := TSSeasons.first_paid_season(i)
	if from_packs > 0:
		return from_packs
	for n in BATTLE_PASS_SEASON_REWARDS.size():
		if (BATTLE_PASS_SEASON_REWARDS[n]["paid_critters"] as Dictionary).values().has(i):
			return n + 1
	return 0


## A premium critter whose season's pass has ended: coins can buy it now.
static func _is_past_pass_critter(i: int) -> bool:
	var first := _pass_critter_season(i)
	return first > 0 and first < battle_pass_season_number()


## Free track: coins on the odd tiers, 500 at tier 1 and +100 a tier; 2 bombs every 5th tier
## (unless that tier hands out a critter).
const BATTLE_PASS_FREE_COINS_BASE := 500
const BATTLE_PASS_PAID_COINS_BASE := 2000
const BATTLE_PASS_PAID_COINS_STEP := 200   # premium coins: twice what they were (1000 + 100 a tier)
const BATTLE_PASS_COINS_STEP := 100

## Every tier pays coins or building materials, taking turns: coins on the odd
## tiers, materials on the even ones (100 + 20 a tier free, 200 + 40 premium, times boost_earned_materials).
## Time skips come only on every 5th tier: 5 free, 10 premium.
const BATTLE_PASS_SKIP_EVERY := 5

static func _pass_currency(tier: int, coins: int, materials: int, skips: int) -> Dictionary:
	var r := {"coins": coins} if tier % 2 == 1 else {"materials": boost_earned_materials(materials)}
	if tier % BATTLE_PASS_SKIP_EVERY == 0:
		r["skips"] = boost_earned_skips(skips)
	return r


static func battle_pass_free_reward(tier: int, season_n := 0) -> Dictionary:
	var r := _pass_currency(tier, BATTLE_PASS_FREE_COINS_BASE + BATTLE_PASS_COINS_STEP * (tier - 1), 100 + 20 * tier, 5)
	if _tickets_season(season_n) and PASS_TICKET_FREE_TIERS.has(tier):
		r["pass_tickets"] = 1
	var critters: Dictionary = season_rewards(season_n)["free_critters"]
	var stickers: Dictionary = season_rewards(season_n).get("free_stickers", {})
	if critters.has(tier):
		r["critter"] = critters[tier]
	elif stickers.has(tier):
		r["sticker"] = stickers[tier]
	elif tier % 5 == 0:
		r["bomb"] = 2
	return r


## Premium track: coins on the odd tiers, 2000 at tier 1 and +200 a tier, and bombs every tier --
## 1 a tier, 3 on every 5th, 5 on the 10th and 20th -- unless the tier hands
## out a critter or a ship part.
static func battle_pass_paid_reward(tier: int, season_n := 0) -> Dictionary:
	var r := _pass_currency(tier, BATTLE_PASS_PAID_COINS_BASE + BATTLE_PASS_PAID_COINS_STEP * (tier - 1), 200 + 40 * tier, 10)
	if _tickets_season(season_n) and PASS_TICKET_PAID_TIERS.has(tier):
		r["pass_tickets"] = 1
	var season := season_rewards(season_n)
	if season["paid_critters"].has(tier):
		r["critter"] = season["paid_critters"][tier]
	elif season["paid_parts"].has(tier):
		r["part"] = season["paid_parts"][tier]
	elif (season.get("paid_stickers", {}) as Dictionary).has(tier):
		r["sticker"] = season["paid_stickers"][tier]
	elif tier % 10 == 0:
		r["bomb"] = 5
	elif tier % 5 == 0:
		r["bomb"] = 3
	else:
		r["bomb"] = 1
	return r


static func _apply_reward(reward: Dictionary) -> void:
	coin_count += boost_earned_coins(int(reward.get("coins", 0)))
	add_materials(int(reward.get("materials", 0)))
	time_skips += int(reward.get("skips", 0))
	if reward.has("critter"):
		grant_critter(int(reward["critter"]))
	if reward.has("part"):
		# A part that can't take the step -- already at its best, or mid-build --
		# pays out its top upgrade's price instead.
		var p := int(reward["part"])
		if not grant_part_level(p):
			coin_count += int(PARTS[p]["fix"]) * part_max_level(p)
	if int(reward.get("bomb", 0)) > 0:
		bomb_count += int(reward["bomb"])
		bombs_unlocked = true
	if reward.has("sticker"):
		TSStickers.grant(str(reward["sticker"]))
	pass_tickets += int(reward.get("pass_tickets", 0))


static func has_claimable_battle_pass_reward() -> bool:
	_roll_battle_pass()
	if battle_pass_bonus_ready() > 0:
		return true
	var reached := battle_pass_tier()
	for i in range(reached):
		if not bool(battle_pass_free_claimed[i]):
			return true
		if battle_pass_purchased and not bool(battle_pass_paid_claimed[i]):
			return true
	return false


static func can_claim_battle_pass_free(tier: int) -> bool:
	_roll_battle_pass()
	if tier < 1 or tier > BATTLE_PASS_TIER_COUNT:
		return false
	return battle_pass_tier() >= tier and not bool(battle_pass_free_claimed[tier - 1])


static func can_claim_battle_pass_paid(tier: int) -> bool:
	_roll_battle_pass()
	if not battle_pass_purchased or tier < 1 or tier > BATTLE_PASS_TIER_COUNT:
		return false
	return battle_pass_tier() >= tier and not bool(battle_pass_paid_claimed[tier - 1])


## Bonus Chests (past the last tier): how many `xp` stars fill, the stars into
## the next one, how many wait to be opened, what one holds, and opening one.
static func _bonus_chests_for(xp: int, percent := 0) -> int:
	var over := xp - battle_pass_stars_for_tier(BATTLE_PASS_TIER_COUNT, percent)
	@warning_ignore("integer_division")
	return maxi(over, 0) / BONUS_CHEST_STARS


static func battle_pass_bonus_earned() -> int:
	_roll_battle_pass()
	return _bonus_chests_for(battle_pass_xp)


static func battle_pass_bonus_progress() -> int:
	_roll_battle_pass()
	return maxi(battle_pass_xp - battle_pass_stars_for_tier(BATTLE_PASS_TIER_COUNT), 0) % BONUS_CHEST_STARS


static func battle_pass_bonus_ready() -> int:
	return maxi(battle_pass_bonus_earned() - battle_pass_bonus_claimed, 0)


static func battle_pass_bonus_reward(premium := false) -> Dictionary:
	var times := BONUS_CHEST_PREMIUM_TIMES if premium else 1
	return {"coins": BONUS_CHEST_COINS * times, "materials": boost_earned_materials(BONUS_CHEST_MATERIALS * times)}


static func claim_battle_pass_bonus() -> Dictionary:
	if battle_pass_bonus_ready() <= 0:
		return {}
	var coins_was := coin_count
	var mats_was := materials
	_apply_reward(battle_pass_bonus_reward(battle_pass_purchased))
	battle_pass_bonus_claimed += 1
	save()
	TSAnalytics.earned("BattlePass", "BonusChest", coin_count - coins_was, materials - mats_was)
	return {"coins": coin_count - coins_was, "materials": materials - mats_was}   # as paid, coin boosts and all


static func claim_battle_pass_free(tier: int) -> Dictionary:
	if not can_claim_battle_pass_free(tier):
		return {}
	var reward := battle_pass_free_reward(tier)
	_apply_reward(reward)
	TSAnalytics.earned("BattlePass", "Free", int(reward.get("coins", 0)), int(reward.get("materials", 0)))
	battle_pass_free_claimed[tier - 1] = true
	save()
	return reward


static func claim_battle_pass_paid(tier: int) -> Dictionary:
	if not can_claim_battle_pass_paid(tier):
		return {}
	var reward := battle_pass_paid_reward(tier)
	_apply_reward(reward)
	TSAnalytics.earned("BattlePass", "Premium", int(reward.get("coins", 0)), int(reward.get("materials", 0)))
	battle_pass_paid_claimed[tier - 1] = true
	save()
	return reward


# -- quests (the Battle Pass screen's Quests tab) ---------------------------------
## Each quest counts one stat toward a target; reaching it completes the
## quest, and Collect pays its stars into the pass. The game reports:
##   "win"          a normal level won
##   "flawless"     a normal level won without losing a life
##   "clear"        pieces destroyed in play (by the count)
##   "match"        a fresh ball started
##   "daily_puzzle" the day's Daily Egg won
##   "booster"      a booster used: a bomb, Any Piece or Rocks
##   "chest"        a chest opened
##   "login", "collection_level", "critter_spend"
##   "mini_game"    a round of the mine's game, a run along an expedition's
##                  trail or a Fireworks Show started
## "needs" hides a quest until the player has the games (_quest_open). New
## quests go at the end: saves keep what's done by its place in the list.
const DAILY_QUESTS := [
	{"name": "Log in", "points": 2, "stat": "login", "target": 1},
	{"name": "Win 1 level", "points": 3, "stat": "win", "target": 1},
	{"name": "Clear 30 pieces", "points": 5, "stat": "clear", "target": 30},
	{"name": "Win 5 levels", "points": 8, "stat": "win", "target": 5},
	{"name": "Complete a Daily Egg", "points": 10, "stat": "daily_puzzle", "target": 1},
	{"name": "Open 3 chests", "points": 10, "stat": "chest", "target": 3},
	{"name": "Send a sticker", "points": 3, "stat": "sticker", "target": 1},
	{"name": "Play a mini game", "points": 5, "stat": "mini_game", "target": 1, "needs": "games"},
]
const WEEKLY_QUESTS := [
	{"name": "Log in 5 days", "points": 12, "stat": "login", "target": 5},
	{"name": "Go up a Collection level", "points": 15, "stat": "collection_level", "target": 1},
	{"name": "Win 30 levels", "points": 30, "stat": "win", "target": 30},
	{"name": "Use 10 boosters", "points": 15, "stat": "booster", "target": 10},
	{"name": "Clear 300 pieces", "points": 20, "stat": "clear", "target": 300},
	{"name": "Buy or upgrade 3 critters", "points": 15, "stat": "critter_spend", "target": 3},
	{"name": "Win 7 levels without losing a life", "points": 30, "stat": "flawless", "target": 7},
	{"name": "Send 5 stickers", "points": 10, "stat": "sticker", "target": 5},
	{"name": "Win a challenge level", "points": 20, "stat": "challenge", "target": 1},
	{"name": "Play 20 mini games", "points": 30, "stat": "mini_game", "target": 20, "needs": "games"},
]
## Each new week ADDS its set; older weeks' quests stay listed for this long,
## within their season (a new season starts the list again).
const QUEST_WEEKS_KEPT := 4

static var quest_daily_date: String = ""
static var quest_daily_progress: Dictionary = {}
static var quest_daily_done: Array = []
static var quest_daily_claimed: Array = []
## Quests finished on a double-star day: index -> how many times their stars
## count, whenever they are collected (the weekly sets keep theirs in
## "boost"). A quest finished on a weekday counts once, even collected at a
## weekend.
static var quest_daily_boost: Dictionary = {}
static var quest_weekly: Dictionary = {}


## Whether the player has what a quest asks for: the mini games start with the
## expeditions' season, and every camp has the mine's.
static func _quest_open(needs: String) -> bool:
	return needs != "games" or expeditions_open()


static func _quest_week_number(key: String) -> int:
	return int(key.substr(1))


static func _roll_quests() -> void:
	var today := TSClock.date_string()
	if quest_daily_date != today:
		quest_daily_date = today
		quest_daily_progress = {}
		quest_daily_done = []
		quest_daily_claimed = []
		quest_daily_boost = {}
	_pad_quest_flags(quest_daily_done, quest_daily_claimed, DAILY_QUESTS.size())
	var week := _period_key("weekly")
	var this_week := _quest_week_number(week)
	var season := battle_pass_season_number()
	# Weekly quests belong to the Battle Pass season they started in: a new
	# season drops every set from the one before (this week's too, if it began
	# then -- a fresh set takes its place below). A set from before sets were
	# marked belongs to the season its week began in.
	for key in quest_weekly.keys():
		var marked: Dictionary = quest_weekly[key]
		if not marked.has("season"):
			marked["season"] = battle_pass_season_number((_quest_week_number(key) * 7 - 3) * 86400)
		if this_week - _quest_week_number(key) >= QUEST_WEEKS_KEPT or int(marked["season"]) != season:
			quest_weekly.erase(key)
	if not quest_weekly.has(week):
		quest_weekly[week] = {"progress": {}, "done": [], "claimed": [], "season": season}
	for key in quest_weekly.keys():
		var week_set: Dictionary = quest_weekly[key]
		_pad_quest_flags(week_set["done"], week_set["claimed"], WEEKLY_QUESTS.size())


static func _pad_quest_flags(done: Array, claimed: Array, count: int) -> void:
	while done.size() < count:
		done.append(false)
	while claimed.size() < count:
		claimed.append(false)


## Lifetime totals for the Profile's stats: every quest event ("win",
## "flawless", "clear" (pieces popped), "booster", "daily_puzzle", "chest"...),
## and "loss" and "stars"; lifetime_seconds is time in play. Counting began
## with 1.3.3, so an older save's wins start from the levels it had beaten.
static var lifetime: Dictionary = {}
static var lifetime_seconds: float = 0.0


static func add_lifetime(stat: String, amount: int = 1) -> void:
	lifetime[stat] = int(lifetime.get(stat, 0)) + amount


static func lifetime_of(stat: String) -> int:
	return int(lifetime.get(stat, 0))


## Eggs won in all: journey levels and challenges ("win"), and Daily Eggs.
static func eggs_won() -> int:
	return lifetime_of("win") + lifetime_of("daily_puzzle")


static func record_quest_event(stat: String, amount: int = 1) -> Array:
	add_lifetime(stat, amount)
	_roll_quests()
	var completed: Array = []
	quest_daily_progress[stat] = int(quest_daily_progress.get(stat, 0)) + amount
	completed += _complete_quests(DAILY_QUESTS, quest_daily_progress, quest_daily_done, quest_daily_boost)
	for key in quest_weekly:
		var week: Dictionary = quest_weekly[key]
		week["progress"][stat] = int(week["progress"].get(stat, 0)) + amount
		if not week.has("boost"):
			week["boost"] = {}
		completed += _complete_quests(WEEKLY_QUESTS, week["progress"], week["done"], week["boost"])
	TSHunt.record_event(stat, amount)
	if stat == "clear":
		TSSnowball.note_pieces(amount)
	save()
	return completed


static func _complete_quests(defs: Array, progress: Dictionary, done: Array, boost: Dictionary) -> Array:
	var completed: Array = []
	for i in defs.size():
		if done[i]:
			continue
		var q: Dictionary = defs[i]
		if int(progress.get(q["stat"], 0)) >= int(q["target"]):
			done[i] = true
			if star_multiplier() > 1:
				boost[i] = star_multiplier()
			completed.append(q)
	return completed


## Collect a finished quest: its stars go to the pass (if open). week_key ""
## is today's daily set. Returns the stars credited, or -1 if nothing to collect.
static func claim_quest(week_key: String, index: int) -> int:
	_roll_quests()
	var defs: Array = DAILY_QUESTS if week_key == "" else WEEKLY_QUESTS
	var done: Array = quest_daily_done if week_key == "" else quest_weekly.get(week_key, {}).get("done", [])
	var claimed: Array = quest_daily_claimed if week_key == "" else quest_weekly.get(week_key, {}).get("claimed", [])
	if index < 0 or index >= done.size() or not done[index] or claimed[index]:
		return -1
	claimed[index] = true
	var boost: Dictionary = quest_daily_boost if week_key == "" else quest_weekly.get(week_key, {}).get("boost", {})
	var credited := add_battle_pass_xp(int(defs[index]["points"]), int(boost.get(index, 1)))   # stars only: no materials
	save()
	return credited


## Collect All on the pass: every reached, unclaimed reward on both tracks.
## Returns how many were collected.
static func claim_all_battle_pass(with_bonus := true) -> int:
	var n := 0
	while with_bonus and battle_pass_bonus_ready() > 0 and not claim_battle_pass_bonus().is_empty():
		n += 1
	for t in range(1, BATTLE_PASS_TIER_COUNT + 1):
		if can_claim_battle_pass_free(t) and not claim_battle_pass_free(t).is_empty():
			n += 1
		if can_claim_battle_pass_paid(t) and not claim_battle_pass_paid(t).is_empty():
			n += 1
	return n


## Collect All on the quests: every finished, unclaimed daily and weekly quest.
static func claim_all_quests() -> int:
	var n := 0
	var rows: Array = daily_quest_rows()
	for group in weekly_quest_groups():
		rows += group["rows"]
	for q in rows:
		if q["done"] and not q["claimed"] and claim_quest(q["week_key"], q["index"]) >= 0:
			n += 1
	return n


static func has_unclaimed_quests() -> bool:
	return has_unclaimed_daily_quests() or has_unclaimed_weekly_quests()


static func has_unclaimed_daily_quests() -> bool:
	_roll_quests()
	for i in quest_daily_done.size():
		if quest_daily_done[i] and not quest_daily_claimed[i]:
			return true
	return false


static func has_unclaimed_weekly_quests() -> bool:
	_roll_quests()
	for key in quest_weekly:
		var week_set: Dictionary = quest_weekly[key]
		for i in week_set["done"].size():
			if week_set["done"][i] and not week_set["claimed"][i]:
				return true
	return false


static func daily_quest_rows() -> Array:
	_roll_quests()
	return _quest_rows(DAILY_QUESTS, quest_daily_progress, quest_daily_done, quest_daily_claimed, "", quest_daily_boost)


static func weekly_quest_groups() -> Array:
	_roll_quests()
	var this_week := _quest_week_number(_period_key("weekly"))
	var keys := quest_weekly.keys()
	keys.sort_custom(func(a, b): return _quest_week_number(a) > _quest_week_number(b))
	var groups: Array = []
	for key in keys:
		var week: Dictionary = quest_weekly[key]
		groups.append({
			"week_key": key,
			"weeks_ago": this_week - _quest_week_number(key),
			"rows": _quest_rows(WEEKLY_QUESTS, week["progress"], week["done"], week["claimed"], key, week.get("boost", {})),
		})
	return groups


static func _quest_rows(defs: Array, progress: Dictionary, done: Array, claimed: Array, week_key: String, boost: Dictionary) -> Array:
	var rows: Array = []
	for i in defs.size():
		var q: Dictionary = defs[i].duplicate()
		if not done[i] and int(progress.get(q["stat"], 0)) <= 0 and not _quest_open(str(q.get("needs", ""))):
			continue
		q["progress"] = mini(int(progress.get(q["stat"], 0)), int(q["target"]))
		q["done"] = bool(done[i])
		q["claimed"] = bool(claimed[i])
		q["index"] = i
		q["week_key"] = week_key
		# What it pays: as counted when it was finished, or as finishing it now would.
		q["stars"] = int(q["points"]) * (int(boost.get(i, 1)) if q["done"] else star_multiplier())
		rows.append(q)
	return rows


# -- saving -----------------------------------------------------------------------

## A save written before these once-flags. True when a flag changed. has_* is
## whether that key is in the file (a false this version saved still counts).
## Past level 10 already produced level_10_won on every win, so it is not
## emitted again; past level 1 does not emit another Meta tutorial.
static func note_legacy_analytics_flags(has_level_10_key: bool, has_tutorial_key: bool) -> bool:
	var changed := false
	if not has_level_10_key and last_level > 10:
		level_10_won_sent = true
		changed = true
	if not has_tutorial_key and last_level > 1:
		meta_tutorial_sent = true
		changed = true
	return changed


## Idempotent -- safe to call from every screen's _ready().
## `-- fresh level=N` (the editor's build only): the level being tested, 0 if none.
static var test_level := 0
## Every one-time lesson, card and callout, marked seen for a level test.
static func _mark_all_seen() -> void:
	tutorial_seen = true
	intro_seen = true
	slide_tutorial_seen = true
	goal_tutorial_seen = true
	swap_tutorial_seen = true
	rocks_tutorial_seen = true
	tie_tutorial_seen = true
	geode_tutorial_seen = true
	vine_tutorial_seen = true
	bug_tutorial_seen = true
	twin_tutorial_seen = true
	pig_tutorial_seen = true


	lock_tutorial_seen = true
	prism_tutorial_seen = true
	fog_tutorial_seen = true
	thick_fog_seen = true
	blast_tutorial_seen = true
	bomb_tutorial_seen = true
	club_intro_seen = true
	collection_tutorial_seen = true
	daily_callout_seen = true
	ship_story_seen = true
	camp_callout_seen = true
	home_tutorial_seen = true
	challenge_intro_seen = true
	pieces_intro_seen = true
	streak_intro_seen = true
	# (not the Keeper's walkthrough: a level-11 or boss-fight test shows it)


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	# `Godot --path . -- fresh` (the editor's build only): play as a brand-new
	# player -- the intro and every lesson from level 1 -- with nothing read
	# from or written to the save.
	if OS.has_feature("editor") and OS.get_cmdline_user_args().has("fresh"):
		persist = false
		print("[TSProfile] fresh start: nothing is loaded or saved")
		# `-- fresh level=100`: a test of that level -- straight into it (no
		# Home, no challenge before it) with every lesson, card and callout
		# already seen.
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("level="):
				last_level = maxi(int(a.trim_prefix("level=")), 1)
				test_level = last_level
				challenge_done_through = last_level
				boss_done_through = last_level
				_mark_all_seen()
			# `-- fresh boss=25`: the boss fight after level 25, straight in (as a player who has met the Keeper before).
			elif a.begins_with("boss="):
				var after := maxi(int(a.trim_prefix("boss=")), TSLevels.BOSS_FIGHT_FIRST_AFTER)
				last_level = after + 1
				challenge_done_through = last_level
				boss_done_through = after - 1
				_mark_all_seen()
				boss_tutorial_seen = true   # the fight itself, not the lesson a first-time player gets
				boss_fight_intro_seen = true
	var cfg := _read_save() if persist else null
	if cfg == null:
		planet_theme = season_theme()   # a new player starts on this season's planet
		first_play_date = TSClock.date_string()
		# Play the crash story after Level 1, not in front of it. Tests use a
		# throwaway profile (persist false) and opt in themselves.
		if persist:
			cutscene_after_win = true
		return
	var g := func(key: String, default: Variant) -> Variant: return cfg.get_value("profile", key, default)
	TSClock.restore_floor(float(g.call("clock_confirmed", 0.0)))   # first: what follows reads the date
	player_name = str(g.call("name", DEFAULT_NAME))
	if not TSFilter.is_clean(player_name):
		player_name = DEFAULT_NAME
	name_claim = str(g.call("name_claim", ""))
	name_taken = bool(g.call("name_taken", false))
	avatar_index = clampi(int(g.call("avatar_index", 0)), 0, AVATAR_COLORS.size() - 1)
	avatar_critter = clampi(int(g.call("avatar_critter", 0)), 0, CRITTER_COUNT - 1)
	last_level = maxi(int(g.call("last_level", 1)), 1)
	coin_count = int(g.call("coin_count", 0))
	starter_coin_claims = int(g.call("starter_coin_claims", 0))
	starter_coin_claims_date = str(g.call("starter_coin_claims_date", ""))
	starter_material_claims = int(g.call("starter_material_claims", 0))
	starter_material_claims_date = str(g.call("starter_material_claims_date", ""))
	var used: Variant = g.call("ad_rewards_used", {})
	ad_rewards_used = used if used is Dictionary else {}
	ad_rewards_date = str(g.call("ad_rewards_date", ""))
	var inbox: Variant = g.call("inbox_done", {})
	inbox_done = inbox if inbox is Dictionary else {}
	no_ads = bool(g.call("no_ads", false))
	memberships = (g.call("memberships", []) as Array).filter(func(k: Variant) -> bool: return MEMBERSHIPS.has(str(k)))
	season_trophies = (g.call("season_trophies", []) as Array).filter(func(t: Variant) -> bool: return t is Dictionary)
	var done: Variant = g.call("season_complete_pending", {})
	season_complete_pending = done if done is Dictionary else {}
	stage_critters = []
	for c: Variant in g.call("stage_critters", []):
		if c is int or c is float:
			stage_critters.append(int(c))
	is_payer = bool(g.call("is_payer", false)) or no_ads
	interstitial_owed = bool(g.call("interstitial_owed", false))
	interstitial_win_count = int(g.call("interstitial_win_count", 0))
	rewarded_earned_count = int(g.call("rewarded_earned_count", 0))
	interstitials_shown_count = int(g.call("interstitials_shown_count", 0))
	purchase_count = int(g.call("purchase_count", 0))
	valuable_player_sent = bool(g.call("valuable_player_sent", false))
	level_10_won_sent = bool(g.call("level_10_won_sent", false))
	meta_tutorial_sent = bool(g.call("meta_tutorial_sent", false))
	# Keys this version wrote are left as saved, including a false from a win
	# before consent, so that win can still send on a later allowed win.
	var analytics_backfill := note_legacy_analytics_flags(
		cfg.has_section_key("profile", "level_10_won_sent"),
		cfg.has_section_key("profile", "meta_tutorial_sent"))
	interstitial_skip = bool(g.call("interstitial_skip", false))
	analytics_enabled = bool(g.call("analytics_enabled", true))
	analytics_consent = str(g.call("analytics_consent", ""))
	if bool(g.call("interstitial_open", false)):
		interstitial_abandoned = true
		interstitial_owed = interstitial_owed or not no_ads
	bomb_count = int(g.call("bomb_count", 0))
	bombs_unlocked = bool(g.call("bombs_unlocked", false))
	swap_count = int(g.call("swap_count", 0))
	swaps_unlocked = bool(g.call("swaps_unlocked", false))
	swap_tutorial_seen = bool(g.call("swap_tutorial_seen", false))
	rock_count = int(g.call("rock_count", 0))
	rocks_unlocked = bool(g.call("rocks_unlocked", false))
	rocks_tutorial_seen = bool(g.call("rocks_tutorial_seen", false))
	tutorial_seen = bool(g.call("tutorial_seen", false))
	intro_seen = bool(g.call("intro_seen", false))
	cutscene_after_win = bool(g.call("cutscene_after_win", false))
	first_open_noted = bool(g.call("first_open_noted", false))
	first_session_ended = bool(g.call("first_session_ended", false))
	goal_tutorial_seen = bool(g.call("goal_tutorial_seen", false))
	tie_tutorial_seen = bool(g.call("tie_tutorial_seen", false))
	geode_tutorial_seen = bool(g.call("geode_tutorial_seen", false))
	bug_tutorial_seen = bool(g.call("bug_tutorial_seen", false))
	twin_tutorial_seen = bool(g.call("twin_tutorial_seen", false))
	pig_tutorial_seen = bool(g.call("pig_tutorial_seen", false))


	vine_tutorial_seen = bool(g.call("vine_tutorial_seen", false))
	lock_tutorial_seen = bool(g.call("lock_tutorial_seen", false))
	prism_tutorial_seen = bool(g.call("prism_tutorial_seen", false))
	fog_tutorial_seen = bool(g.call("fog_tutorial_seen", false))
	thick_fog_seen = bool(g.call("thick_fog_seen", false))
	blast_tutorial_seen = bool(g.call("blast_tutorial_seen", false))
	bomb_tutorial_seen = bool(g.call("bomb_tutorial_seen", false))
	slide_tutorial_seen = bool(g.call("slide_tutorial_seen", false))
	club_intro_seen = bool(g.call("club_intro_seen", false))
	collection_tutorial_seen = bool(g.call("collection_tutorial_seen", false))
	daily_callout_seen = bool(g.call("daily_callout_seen", false))
	camp_callout_seen = bool(g.call("camp_callout_seen", false))
	# A save from before the story existed: anyone past level 1 has started without it.
	ship_story_seen = bool(g.call("ship_story_seen", last_level > 1))
	review_next_level = int(g.call("review_next_level", REVIEW_FIRST_LEVEL))
	review_asks = int(g.call("review_asks", 0))
	review_done = bool(g.call("review_done", false))
	home_tutorial_seen = bool(g.call("home_tutorial_seen", false))
	collection_gift_claimed = bool(g.call("collection_gift_claimed", false))
	music_enabled = bool(g.call("music_enabled", true))
	sfx_enabled = bool(g.call("sfx_enabled", true))
	# A save from before the sliders: Off becomes 0, On full volume.
	music_volume = clampf(float(g.call("music_volume", 1.0 if music_enabled else 0.0)), 0.0, 1.0)
	sfx_volume = clampf(float(g.call("sfx_volume", 1.0 if sfx_enabled else 0.0)), 0.0, 1.0)
	music_enabled = music_volume > 0.0
	sfx_enabled = sfx_volume > 0.0
	haptics_enabled = bool(g.call("haptics_enabled", true))
	language = str(g.call("language", ""))
	notifications_enabled = bool(g.call("notifications_enabled", true))
	notify_asked = bool(g.call("notify_asked", false))
	var cu: Array = g.call("critter_unlocked", [])
	var cl: Array = g.call("critter_level", [])
	var pl: Array = g.call("camp_and_ship", [])   # the camp-first list (an older ship-only one is ignored)
	materials = maxi(0, int(g.call("materials", 0)))
	mine_since = maxi(0, int(g.call("mine_since", 0)))
	mine_last_haul = maxi(0, int(g.call("mine_last_haul", 0)))
	mine_ahead = maxi(0, int(g.call("mine_ahead", 0)))
	mine_bonus_at = maxi(0, int(g.call("mine_bonus_at", 0)))
	mine_bonus_played = maxi(0, int(g.call("mine_bonus_played", 0)))
	trail_at = maxi(0, int(g.call("trail_at", 0)))
	trail_played = maxi(0, int(g.call("trail_played", 0)))
	var er: Variant = g.call("expedition_runs", {})
	expedition_runs = {}
	if er is Dictionary:
		for k in er:
			if TSExpeditions.KINDS.has(str(k)) and er[k] is Dictionary and (er[k] as Dictionary).has("end"):
				expedition_runs[str(k)] = er[k]
	expedition_week = int(g.call("expedition_week", -1))
	var ed: Variant = g.call("expedition_done", {})
	expedition_done = ed if ed is Dictionary else {}
	fuel = maxi(0, int(g.call("fuel", 0)))
	time_skips = maxi(0, int(g.call("time_skips", 0)))
	part_builds = {}
	var pb: Variant = g.call("part_builds", {})
	if pb is Dictionary:
		for k in pb:
			if int(k) >= 0 and int(k) < PART_COUNT and (pb[k] is Dictionary) and (pb[k] as Dictionary).has("end"):
				part_builds[int(k)] = {"end": int(pb[k]["end"]), "critter": int(pb[k].get("critter", 0))}
	planet_number = maxi(1, int(g.call("planet_number", 1)))
	planet_season = int(g.call("planet_season", 0))
	planet_theme = str(g.call("planet_theme", "autumn"))
	_repair_planet_season()
	_blank_collection()
	for i in CRITTER_COUNT:
		if i < cu.size():
			critter_unlocked[i] = cu[i] == true or i == 0
		if i < cl.size() and cl[i] != null:
			critter_level[i] = maxi(int(cl[i]), 1 if critter_unlocked[i] else 0)
	for i in PART_COUNT:
		if i < pl.size() and pl[i] != null:
			part_level[i] = clampi(int(pl[i]), 0, part_max_level(i))
	# A save from before the Fuel Tank with the first wave already finished: it
	# stands built, so the camp stays at the level it reached.
	if pl.size() > 0 and pl.size() <= CAMP_FUEL_TANK and part_level_of(CAMP_FUEL_TANK) == 0:
		var first_done := true
		for i: int in CAMP_WAVES[0]:
			if i != CAMP_FUEL_TANK and part_level_of(i) < CAMP_LEVEL_FOR_SHIP:
				first_done = false
		if first_done:
			part_level[CAMP_FUEL_TANK] = 1
	new_critters = []
	for i in g.call("new_critters", []):
		if int(i) >= 0 and int(i) < CRITTER_COUNT:
			new_critters.append(int(i))
	has_club = bool(g.call("has_club", false))
	club_name = str(g.call("club_name", ""))
	club_is_owner = bool(g.call("club_is_owner", false))
	club_joined_date = str(g.call("club_joined_date", ""))
	club_joined_unix = int(g.call("club_joined_unix", 0))
	club_icon = int(g.call("club_icon", 0))
	club_message = TSFilter.clean(str(g.call("club_message", "")))
	club_chat = g.call("club_chat", [])
	club_leaderboard_key = str(g.call("club_leaderboard_key", ""))
	if has_club and not club_is_owner and not _is_known_club_name(club_name):
		club_is_owner = true
	win_streak = maxi(0, int(g.call("win_streak", 0)))
	win_streak_best = maxi(win_streak, int(g.call("win_streak_best", 0)))
	challenge_done_through = int(g.call("challenge_done_through", 0))
	challenge_intro_seen = bool(g.call("challenge_intro_seen", false))
	boss_done_through = int(g.call("boss_done_through", 0))
	boss_tutorial_seen = bool(g.call("boss_tutorial_seen", false))
	boss_fight_intro_seen = bool(g.call("boss_fight_intro_seen", false))
	pieces_intro_seen = bool(g.call("pieces_intro_seen", false))
	streak_intro_seen = bool(g.call("streak_intro_seen", false))
	starter_chest_given = bool(g.call("starter_chest_given", false))
	login_streak_count = int(g.call("login_streak_count", 0))
	login_streak_last_date = str(g.call("login_streak_last_date", ""))
	daily_streak_count = int(g.call("daily_streak_count", 0))
	daily_streak_last_date = str(g.call("daily_streak_last_date", ""))
	daily_completed_date = str(g.call("daily_completed_date", ""))
	login_reward_claimed_date = str(g.call("login_reward_claimed_date", ""))
	login_reward_claimed_amount = maxi(0, int(g.call("login_reward_claimed_amount", 0)))
	login_reward_doubled_date = str(g.call("login_reward_doubled_date", ""))
	daily_reward_claimed_date = str(g.call("daily_reward_claimed_date", ""))
	daily_star_total = int(g.call("daily_star_total", 0))
	daily_star_date = str(g.call("daily_star_date", ""))
	period_star_total = g.call("period_star_total", period_star_total)
	period_star_key = g.call("period_star_key", period_star_key)
	pending_board_prizes = []
	for p in g.call("pending_board_prizes", []):
		if p is Dictionary and p.has("coins"):
			pending_board_prizes.append(p)
	lifetime = (g.call("lifetime", {}) as Dictionary).duplicate()
	lifetime_seconds = float(g.call("lifetime_seconds", 0.0))
	if not lifetime.has("win") and last_level > 1:
		lifetime["win"] = last_level - 1   # a save from before the stats: the levels it had beaten
	pending_board_results = []
	for r in g.call("pending_board_results", []):
		if r is Dictionary and r.has("board") and r.has("stars"):
			pending_board_results.append(r)
	stickers_owned = (g.call("stickers_owned", []) as Array).filter(func(id: Variant) -> bool: return TSStickers.ALL.has(str(id)))
	blocked_players = (g.call("blocked_players", []) as Array).duplicate()
	bot_sticker_at = int(g.call("bot_sticker_at", 0))
	invite_code = str(g.call("invite_code", ""))
	first_play_date = str(g.call("first_play_date", ""))   # none kept: a save from before, so not a new player
	invited_by = str(g.call("invited_by", ""))
	invite_level_sent = int(g.call("invite_level_sent", 0))
	invite_friends = (g.call("invite_friends", []) as Array).duplicate(true)
	sets_claimed = (g.call("sets_claimed", []) as Array).duplicate()
	sets_rank = (g.call("sets_rank", {}) as Dictionary).duplicate()
	var auto: Variant = g.call("battle_pass_auto_claimed", {})
	battle_pass_auto_claimed = (auto as Dictionary).duplicate(true) if auto is Dictionary else {}
	tier_skips = maxi(0, int(g.call("tier_skips", 0)))
	pass_tickets = maxi(0, int(g.call("pass_tickets", 0)))
	present_paid_at = int(g.call("present_paid_at", 0))
	boards_joined = (g.call("boards_joined", []) as Array).duplicate()
	board_seen = {}
	var seen: Variant = g.call("board_seen", {})
	if seen is Dictionary:
		for b: String in seen:   # only the boards still running are worth keeping
			if b.ends_with(TSClock.utc_date_string()) or b.begins_with("weekly") or b.begins_with("season"):
				board_seen[b] = seen[b]
	battle_pass_key = str(g.call("battle_pass_key", ""))
	battle_pass_xp = _rescaled_pass_xp(int(g.call("battle_pass_xp", 0)), int(g.call("battle_pass_cost", 100)),
		battle_pass_star_percent(_season_of_key(battle_pass_key)))
	battle_pass_purchased = bool(g.call("battle_pass_purchased", false))
	battle_pass_free_claimed = g.call("battle_pass_free_claimed", [])
	battle_pass_paid_claimed = g.call("battle_pass_paid_claimed", [])
	battle_pass_bonus_claimed = int(g.call("battle_pass_bonus_claimed", 0))
	quest_daily_date = str(g.call("quest_daily_date", ""))
	quest_daily_progress = g.call("quest_daily_progress", {})
	quest_daily_done = g.call("quest_daily_done", [])
	quest_daily_claimed = g.call("quest_daily_claimed", [])
	quest_daily_boost = g.call("quest_daily_boost", {})
	quest_weekly = g.call("quest_weekly", {})
	TSChests.from_save(g.call("chests", {}))
	TSHunt.from_save(g.call("hunt", {}))
	TSSnowball.from_save(g.call("snowball", {}))
	TSBonusGame.from_save(g.call("bonus_games", {}), g.call("fireworks_show", {}))
	TSDailyGame.from_save(g.call("daily_game", {}))
	TSSales.from_save(g.call("sales", {}))
	var cadence := int(g.call("unlock_cadence", 0))
	if cadence >= UNLOCK_CADENCE:
		unlock_floor = int(g.call("unlock_floor", 0))
		piece_counter_legacy = bool(g.call("piece_counter_legacy", false))
	else:
		_migrate_unlocks()
	TSSession.restore()   # a ball left in play last time
	if analytics_backfill:
		save()


## An older save keeps every gate it had already passed. Boosters are flags,
## so a player who was handed them stays handed them; one who passed the old
## level without the flag (a save from before the flag) is handed them now.
## Nothing already open is closed.
static func _migrate_unlocks() -> void:
	unlock_floor = last_level
	piece_counter_legacy = last_level > TSLevels.LEGACY_UNLIMITED_PIECES_THROUGH
	if last_level >= BOMB_UNLOCK_LEVEL and not bombs_unlocked:
		add_boosters("bomb", BOMB_UNLOCK_GRANT)
	if last_level >= LEGACY_SWAP_UNLOCK_LEVEL and not swaps_unlocked:
		add_boosters("swap", SWAP_UNLOCK_GRANT)
	if last_level >= LEGACY_ROCKS_UNLOCK_LEVEL and not rocks_unlocked:
		add_boosters("rocks", ROCKS_UNLOCK_GRANT)


static func save() -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	var s := func(key: String, value: Variant) -> void: cfg.set_value("profile", key, value)
	s.call("clock_confirmed", TSClock.floor_now())
	s.call("name", player_name)
	s.call("name_claim", name_claim)
	s.call("name_taken", name_taken)
	s.call("avatar_index", avatar_index)
	s.call("avatar_critter", avatar_critter)
	s.call("last_level", last_level)
	s.call("coin_count", coin_count)
	s.call("starter_coin_claims", starter_coin_claims)
	s.call("starter_material_claims", starter_material_claims)
	s.call("starter_material_claims_date", starter_material_claims_date)
	s.call("starter_coin_claims_date", starter_coin_claims_date)
	s.call("ad_rewards_used", ad_rewards_used)
	s.call("ad_rewards_date", ad_rewards_date)
	s.call("inbox_done", inbox_done)
	s.call("no_ads", no_ads)
	s.call("memberships", memberships)
	s.call("season_trophies", season_trophies)
	s.call("season_complete_pending", season_complete_pending)
	s.call("stage_critters", stage_critters)
	s.call("is_payer", is_payer)
	s.call("interstitial_owed", interstitial_owed)
	s.call("interstitial_win_count", interstitial_win_count)
	s.call("rewarded_earned_count", rewarded_earned_count)
	s.call("interstitials_shown_count", interstitials_shown_count)
	s.call("purchase_count", purchase_count)
	s.call("valuable_player_sent", valuable_player_sent)
	s.call("level_10_won_sent", level_10_won_sent)
	s.call("meta_tutorial_sent", meta_tutorial_sent)
	s.call("interstitial_skip", interstitial_skip)
	s.call("interstitial_open", interstitial_open)
	s.call("analytics_enabled", analytics_enabled)
	s.call("analytics_consent", analytics_consent)
	s.call("bomb_count", bomb_count)
	s.call("bombs_unlocked", bombs_unlocked)
	s.call("swap_count", swap_count)
	s.call("swaps_unlocked", swaps_unlocked)
	s.call("swap_tutorial_seen", swap_tutorial_seen)
	s.call("rock_count", rock_count)
	s.call("rocks_unlocked", rocks_unlocked)
	s.call("rocks_tutorial_seen", rocks_tutorial_seen)
	s.call("tutorial_seen", tutorial_seen)
	s.call("intro_seen", intro_seen)
	s.call("cutscene_after_win", cutscene_after_win)
	s.call("first_open_noted", first_open_noted)
	s.call("first_session_ended", first_session_ended)
	s.call("goal_tutorial_seen", goal_tutorial_seen)
	s.call("tie_tutorial_seen", tie_tutorial_seen)
	s.call("geode_tutorial_seen", geode_tutorial_seen)
	s.call("bug_tutorial_seen", bug_tutorial_seen)
	s.call("twin_tutorial_seen", twin_tutorial_seen)
	s.call("pig_tutorial_seen", pig_tutorial_seen)


	s.call("vine_tutorial_seen", vine_tutorial_seen)
	s.call("lock_tutorial_seen", lock_tutorial_seen)
	s.call("prism_tutorial_seen", prism_tutorial_seen)
	s.call("fog_tutorial_seen", fog_tutorial_seen)
	s.call("thick_fog_seen", thick_fog_seen)
	s.call("blast_tutorial_seen", blast_tutorial_seen)
	s.call("bomb_tutorial_seen", bomb_tutorial_seen)
	s.call("slide_tutorial_seen", slide_tutorial_seen)
	s.call("club_intro_seen", club_intro_seen)
	s.call("collection_tutorial_seen", collection_tutorial_seen)
	s.call("daily_callout_seen", daily_callout_seen)
	s.call("camp_callout_seen", camp_callout_seen)
	s.call("ship_story_seen", ship_story_seen)
	s.call("review_next_level", review_next_level)
	s.call("review_asks", review_asks)
	s.call("review_done", review_done)
	s.call("home_tutorial_seen", home_tutorial_seen)
	s.call("collection_gift_claimed", collection_gift_claimed)
	s.call("music_enabled", music_enabled)
	s.call("sfx_enabled", sfx_enabled)
	s.call("music_volume", music_volume)
	s.call("sfx_volume", sfx_volume)
	s.call("haptics_enabled", haptics_enabled)
	s.call("language", language)
	s.call("notifications_enabled", notifications_enabled)
	s.call("notify_asked", notify_asked)
	s.call("critter_unlocked", critter_unlocked)
	s.call("critter_level", critter_level)
	s.call("new_critters", new_critters)
	s.call("camp_and_ship", part_level)
	s.call("part_builds", part_builds)
	s.call("materials", materials)
	s.call("mine_since", mine_since)
	s.call("mine_last_haul", mine_last_haul)
	s.call("mine_ahead", mine_ahead)
	s.call("mine_bonus_at", mine_bonus_at)
	s.call("mine_bonus_played", mine_bonus_played)
	s.call("trail_at", trail_at)
	s.call("trail_played", trail_played)
	s.call("expedition_runs", expedition_runs)
	s.call("expedition_week", expedition_week)
	s.call("expedition_done", expedition_done)
	s.call("fuel", fuel)
	s.call("time_skips", time_skips)
	s.call("planet_number", planet_number)
	s.call("planet_season", planet_season)
	s.call("planet_theme", planet_theme)
	s.call("has_club", has_club)
	s.call("club_name", club_name)
	s.call("club_is_owner", club_is_owner)
	s.call("club_joined_date", club_joined_date)
	s.call("club_joined_unix", club_joined_unix)
	s.call("club_icon", club_icon)
	s.call("club_message", club_message)
	s.call("club_chat", club_chat)
	s.call("club_leaderboard_key", club_leaderboard_key)
	s.call("win_streak", win_streak)
	s.call("win_streak_best", win_streak_best)
	s.call("challenge_done_through", challenge_done_through)
	s.call("challenge_intro_seen", challenge_intro_seen)
	s.call("boss_done_through", boss_done_through)
	s.call("boss_tutorial_seen", boss_tutorial_seen)
	s.call("boss_fight_intro_seen", boss_fight_intro_seen)
	s.call("pieces_intro_seen", pieces_intro_seen)
	s.call("streak_intro_seen", streak_intro_seen)
	s.call("starter_chest_given", starter_chest_given)
	s.call("login_streak_count", login_streak_count)
	s.call("login_streak_last_date", login_streak_last_date)
	s.call("daily_streak_count", daily_streak_count)
	s.call("daily_streak_last_date", daily_streak_last_date)
	s.call("daily_completed_date", daily_completed_date)
	s.call("login_reward_claimed_date", login_reward_claimed_date)
	s.call("login_reward_claimed_amount", login_reward_claimed_amount)
	s.call("login_reward_doubled_date", login_reward_doubled_date)
	s.call("daily_reward_claimed_date", daily_reward_claimed_date)
	s.call("daily_star_total", daily_star_total)
	s.call("daily_star_date", daily_star_date)
	s.call("period_star_total", period_star_total)
	s.call("period_star_key", period_star_key)
	s.call("pending_board_prizes", pending_board_prizes)
	s.call("lifetime", lifetime)
	s.call("lifetime_seconds", lifetime_seconds)
	s.call("pending_board_results", pending_board_results)
	s.call("stickers_owned", stickers_owned)
	s.call("sets_claimed", sets_claimed)
	s.call("sets_rank", sets_rank)
	s.call("board_seen", board_seen)
	s.call("boards_joined", boards_joined)
	s.call("present_paid_at", present_paid_at)
	s.call("tier_skips", tier_skips)
	s.call("pass_tickets", pass_tickets)
	s.call("battle_pass_auto_claimed", battle_pass_auto_claimed)
	s.call("blocked_players", blocked_players)
	s.call("bot_sticker_at", bot_sticker_at)
	s.call("invite_code", invite_code)
	s.call("first_play_date", first_play_date)
	s.call("invited_by", invited_by)
	s.call("invite_level_sent", invite_level_sent)
	s.call("invite_friends", invite_friends)
	s.call("battle_pass_key", battle_pass_key)
	s.call("battle_pass_xp", battle_pass_xp)
	s.call("battle_pass_cost", battle_pass_star_percent(_season_of_key(battle_pass_key)))
	s.call("battle_pass_purchased", battle_pass_purchased)
	s.call("battle_pass_free_claimed", battle_pass_free_claimed)
	s.call("battle_pass_paid_claimed", battle_pass_paid_claimed)
	s.call("battle_pass_bonus_claimed", battle_pass_bonus_claimed)
	s.call("quest_daily_date", quest_daily_date)
	s.call("quest_daily_progress", quest_daily_progress)
	s.call("quest_daily_done", quest_daily_done)
	s.call("quest_daily_claimed", quest_daily_claimed)
	s.call("quest_daily_boost", quest_daily_boost)
	s.call("quest_weekly", quest_weekly)
	s.call("chests", TSChests.to_save())
	s.call("hunt", TSHunt.to_save())
	s.call("snowball", TSSnowball.to_save())
	s.call("bonus_games", TSBonusGame.to_save())
	s.call("daily_game", TSDailyGame.to_save())
	s.call("sales", TSSales.to_save())
	s.call("unlock_cadence", UNLOCK_CADENCE)
	s.call("unlock_floor", unlock_floor)
	s.call("piece_counter_legacy", piece_counter_legacy)
	s.call("save_version", SAVE_VERSION)
	_write_save(cfg)


## Debug builds' Settings > Restart Progress: the save (and its spare copies)
## moved aside to "<save>.reset-<time>" -- kept, not deleted -- with the online
## account, inbox and sticker files, the parked ball forgotten, and nothing
## saved again this run, so the game next opens as a fresh install does. In a
## date preview a FRESH_MARK is left, or its next run would start from a copy
## of the real save (which isn't touched).
static func debug_reset_progress() -> void:
	var main := _save_file()
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	for path in [main, main + ".bak", main + ".tmp", "user://online_auth.json", "user://inbox_cache.json", "user://stickers.cfg"]:
		if FileAccess.file_exists(path):
			DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".reset-" + stamp))
	if main != SAVE_PATH:
		var mark := FileAccess.open(main + FRESH_MARK, FileAccess.WRITE)
		if mark != null:
			mark.close()
	TSSession.clear()
	persist = false


## Debug builds' Settings > Level Warp: straight to level `n`, the lessons of
## the first levels counted as seen.
static func debug_warp(n: int) -> void:
	last_level = maxi(n, 1)
	intro_seen = intro_seen or last_level > 1
	tutorial_seen = tutorial_seen or last_level > 1
	slide_tutorial_seen = slide_tutorial_seen or last_level > 2
	TSSession.clear()
	TSSession.forget()
	save()


## Never written over in place: the new save goes to <save>.tmp first, then the
## old one steps aside to <save>.bak and the new one takes its place, so a
## phone killing the app mid-write always leaves one whole save on disk.
static func _write_save(cfg: ConfigFile) -> void:
	var main := _save_file()
	var tmp := main + ".tmp"
	var bak := main + ".bak"
	if cfg.save_encrypted_pass(tmp, SAVE_KEY) != OK:
		return
	var dir := DirAccess.open(main.get_base_dir())
	if dir == null:
		return
	if dir.file_exists(main.get_file()):
		if dir.file_exists(bak.get_file()):
			dir.remove(bak.get_file())
		dir.rename(main.get_file(), bak.get_file())
	dir.rename(tmp.get_file(), main.get_file())
	if main != SAVE_PATH and dir.file_exists(main.get_file() + FRESH_MARK):
		dir.remove(main.get_file() + FRESH_MARK)   # there's a save again


## Beside a preview save just restarted: start as a new player.
const FRESH_MARK := ".fresh"


## Where to read the save from, first choice first. A preview's first run
## starts from the real save (read, never written) -- unless it was restarted.
static func _save_paths(main: String) -> Array:
	if main != SAVE_PATH and not FileAccess.file_exists(main) and not FileAccess.file_exists(main + FRESH_MARK):
		return [SAVE_PATH, SAVE_PATH + ".bak"]
	return [main, main + ".tmp", main + ".bak"]


static func _read_save() -> ConfigFile:
	var main := _save_file()
	for path in _save_paths(main):
		if not FileAccess.file_exists(path):
			continue
		var cfg := ConfigFile.new()
		if cfg.load_encrypted_pass(path, SAVE_KEY) == OK and cfg.has_section("profile"):
			if path.begins_with(main) and path != main and FileAccess.file_exists(main):
				DirAccess.remove_absolute(main)
			return cfg
	return null
