class_name TSNav
extends RefCounted

## Level gates on the bottom nav and Home (Duckdoku's NavLock). A locked tab
## stays in the bar, dimmed, and tapping it says when it unlocks.

## What a new player meets, one thing at a time. Level 1 is the hands-on aim
## and drop, level 2 is sliding, level 3 is bombs. After that, one new mechanic
## about every 2-3 levels, and Play Next keeps going until Home's features, but
## for one stop on Home after level 4 (first_visit_due):
##   5 ship story + camp building + Collection, 6 Any Piece, 9 piece counter, 10 tie-downs (already on the egg),
##   13 Rocks, 15 chest + Battle Pass + Eggsperience, 16 Starter Sprinkle,
##   19 the win card's X and coins ad (18 is the level after the first
##   challenge), 21 Daily Egg.
## LEGACY_* are the gates this replaced. A save that had already passed one
## keeps it (TSProfile.unlock_floor); a new player uses the levels above.
const COLLECTION_UNLOCK_LEVEL := 5 # and the camp's build spots on Home
const FULL_WIN_CARD_LEVEL := 19 # before it, the win card has no X and no coins ad: Next Level, and Home from level 5
const CLUBS_UNLOCK_LEVEL := 25
const FEATURES_UNLOCK_LEVEL := 15 # chest tray + Battle Pass + Eggsperience (with their Home walkthrough)
## After this level is won (`last_level` is then one higher), Home or the win
## card may ask for notification permission. Level 1's win is the crash story,
## levels 2-3 still teach sliding and bombs, and level 4's win is the Home
## detour -- so the ask waits until the Level 5 win.
const NOTIFY_ASK_AFTER_LEVEL := 5
const DAILY_UNLOCK_LEVEL := 21 # the Daily Egg tile on Home
const LEGACY_COLLECTION_UNLOCK_LEVEL := 5
const LEGACY_FEATURES_UNLOCK_LEVEL := 7
const LEGACY_DAILY_UNLOCK_LEVEL := 10

const LOCKED_ALPHA := 0.45


static func collection_unlocked() -> bool:
	return TSProfile.last_level >= COLLECTION_UNLOCK_LEVEL or TSProfile.unlock_floor >= LEGACY_COLLECTION_UNLOCK_LEVEL


## The stop after level 4: Home's ship story and camp, then the Collection,
## whose Play goes back to the levels. Due until the Collection's gift is taken,
## so Replay Tips never brings it back.
static func first_visit_due() -> bool:
	return collection_unlocked() and not TSProfile.collection_tutorial_seen and not TSProfile.collection_gift_claimed


static func clubs_unlocked() -> bool:
	return TSProfile.last_level >= CLUBS_UNLOCK_LEVEL


static func features_unlocked() -> bool:
	return TSProfile.last_level >= FEATURES_UNLOCK_LEVEL or TSProfile.unlock_floor >= LEGACY_FEATURES_UNLOCK_LEVEL


## Whether the one-time reminders ask may show: Level 5 has been won, Level 1
## is behind the player, and they have not already been asked.
static func notify_ask_due() -> bool:
	return not TSProfile.notify_asked and not TSProfile.before_first_win() and TSProfile.last_level > NOTIFY_ASK_AFTER_LEVEL


static func daily_unlocked() -> bool:
	return TSProfile.last_level >= DAILY_UNLOCK_LEVEL or TSProfile.unlock_floor >= LEGACY_DAILY_UNLOCK_LEVEL


## Leaderboards and Clubs run on locally simulated rivals (no backend). One
## switch (Tunables "social_enabled") turns both on early (the editor has it on).
static var as_released := false   # true: the editor too sees what players do (tools/store_shot --release)


static func social_enabled() -> bool:
	return (OS.has_feature("editor") and not as_released) or TSTunables.get_bool("social_enabled")


## The leaderboards (Ranks) and Clubs (teams) open on these local dates; until
## then their tabs say so.
const LEADERBOARDS_OPEN_DATE := "2026-11-11"
const LEADERBOARDS_SOON := "Leaderboards open November 11!"
## Clubs have no date yet: "" keeps them "coming soon" (their teams are still
## simulated on the phone). A "YYYY-MM-DD" here would open them that day.
const CLUBS_OPEN_DATE := ""
const CLUBS_SOON := "Clubs are coming soon!"
const CLUBS_SOON_TAG := "SOON"


static func leaderboards_open() -> bool:
	return social_enabled() or leaderboards_open_on(TSClock.date_string())


static func leaderboards_open_on(date: String) -> bool:   # a "YYYY-MM-DD" local date
	return date >= LEADERBOARDS_OPEN_DATE


## Clubs (teams) open on their own date, in the editor too.
static func clubs_open() -> bool:
	return TSTunables.get_bool("social_enabled") or clubs_open_on(TSClock.date_string())


static func clubs_open_on(date: String) -> bool:
	return CLUBS_OPEN_DATE != "" and date >= CLUBS_OPEN_DATE


## The win streak starts on its own local date (from FEATURES_UNLOCK_LEVEL on): before it,
## no streak is counted, shown or rewarded. The editor sees it at once, unless
## as_released.
const WIN_STREAK_OPEN_DATE := "2026-11-04"

static func win_streak_open() -> bool:
	return (OS.has_feature("editor") and not as_released) or win_streak_open_on(TSClock.date_string())


static func win_streak_open_on(date: String) -> bool:   # a "YYYY-MM-DD" local date
	return date >= WIN_STREAK_OPEN_DATE


## Wires one nav tab: `go` runs once unlocked; otherwise a note says when.
static func gate(btn: BaseButton, unlocked: bool, unlock_level: int, screen: Control, go: Callable) -> void:
	btn.modulate = Color(1, 1, 1, 1.0 if unlocked else LOCKED_ALPHA)
	if unlocked:
		btn.pressed.connect(go)
	else:
		btn.pressed.connect(func(): TSUI.note(screen, btn, "Unlocks at level %d" % unlock_level))


## Clubs open as a beta (their teams are simulated on the phone): a BETA tag
## on their tab and beside their title.
const CLUBS_BETA := true

static func beta_tag(size := 15) -> PanelContainer:
	var tag := TSUI.pill("BETA", TSUI.SKY, size, TSUI.INK)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tag


## As gate, for a feature not open yet: the tab dimmed under a `tag_text` tag
## ("SOON", or the date), and a tap says `soon`.
static func gate_soon(btn: BaseButton, open: bool, unlocked: bool, unlock_level: int, soon: String, tag_text: String, screen: Control, go: Callable) -> void:
	if open:
		gate(btn, unlocked, unlock_level, screen, go)
		return
	for c in btn.get_children():   # its icon and label dimmed, the tag bright
		(c as CanvasItem).modulate = Color(1, 1, 1, LOCKED_ALPHA)
	var tag := TSUI.pill(tag_text, TSUI.CORAL, 15, Color.WHITE)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tag.offset_left = -64.0
	tag.offset_right = -2.0
	tag.offset_top = -8.0
	tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN   # a longer word in another language stays on the screen
	tag.rotation = 0.12
	btn.add_child(tag)
	btn.pressed.connect(func(): TSUI.note(screen, btn, soon))
