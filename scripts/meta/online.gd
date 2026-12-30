extends Node

## The online side, on the game's Firebase project over its REST APIs (so
## Android and iOS work alike, with no SDK): real leaderboards, and stickers
## players send each other from them. See docs/online.md and firestore.rules.
##
## - Sign-in is anonymous: each install gets a Firebase user id, kept in
##   AUTH_PATH with its refresh token. No email, no Google sign-in.
## - A board is boards/{board}/entries/{uid}: name, avatar (a critter), stars.
##   The phone writes its own row whenever its stars change, and reads the top
##   TOP_N. A finished board's place is a count of rows with more stars.
## - A sticker is stickers/{to}/got/{from}: one waiting per sender per
##   receiver (a new one replaces it), so nobody can be flooded. Received
##   ones are shown once, when the player opens Ranks, and deleted.
## Everything is quiet offline, and on a throwaway profile (tests).

signal boards_changed   # a board arrived
signal stickers_arrived

const API_KEY := TSAnalytics.API_KEY
const PROJECT := TSAnalytics.PROJECT_ID
const SIGN_UP := "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=" + API_KEY
const REFRESH := "https://securetoken.googleapis.com/v1/token?key=" + API_KEY
const DOCS := "https://firestore.googleapis.com/v1/projects/" + PROJECT + "/databases/(default)/documents"
const AUTH_PATH := "user://online_auth.json"
## tools/online_check: talks to Firebase from a throwaway profile, with its
## own sign-in file, so the real save on that machine is never touched.
var check_mode := false
var auth_path := AUTH_PATH
const TOP_N := 50
const FETCH_EVERY := 60.0       # seconds a board stays fresh
const STICKERS_EVERY := 120.0   # seconds between looks for new stickers

var uid := ""
var _id_token := ""
var _refresh_token := ""
var _expires_at := 0.0          # Time.get_unix_time_from_system() the id token lapses
var _signing_in := false
var _waiting: Array = []        # calls queued for the sign-in

var boards := {}                # board id -> {"entries": [...], "at": unix time}
var received: Array = []        # stickers waiting to be shown: {from, name, avatar, sticker}
var _stickers_at := -1.0e9
var _pushed := {}               # board id -> the stars last written
var last_error := ""
const RETRY_SECONDS := 20.0
var retry_seconds := RETRY_SECONDS   # tests shorten it
var _no_connection := false     # the last call never reached the server
var _retrying := false          # a catch_up is on its way


func enabled() -> bool:
	return check_mode or force_fake or (TSProfile.persist and TSNav.leaderboards_open())


# -- a fake leaderboard, for testing in the editor ------------------------------------
# Run from the Godot editor with the real save (not a test's throwaway profile,
# not tools/online_check, not as_released), the boards fill with made-up
# players and nothing goes to Firebase: a sticker sent to one "arrives", and
# about half the time they send one back a few seconds later, so receiving can
# be tried too. Every sticker is owned there (TSStickers.owns). A release
# build never does any of this.
const FAKE_NAMES := ["Sunny", "Pip", "Marshmallow", "Bean", "Clover", "Waffles", "Juniper", "Tofu", "Biscuit", "Pebble",
	"Noodle", "Maple", "Sprout", "Dumpling", "Comet", "Peaches", "Mochi", "Rascal", "Button", "Ziggy"]


var _fake_greeted := false
var force_fake := false   # tests/menu_capture `fake`: on a throwaway profile too

func fake() -> bool:
	return force_fake or (OS.has_feature("editor") and not TSNav.as_released and not check_mode and TSProfile.persist)


## A fake board's rows: the same for a board id every time.
func _fake_rows(board: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("fake_" + board)
	var per_day := 1 if board.begins_with("daily") else (4 if board.begins_with("weekly") else 12)
	var rows: Array = []
	for k in FAKE_NAMES.size():
		rows.append({"uid": "fake_%d" % k, "name": FAKE_NAMES[k], "avatar": rng.randi_range(0, TSProfile.CRITTER_COUNT - 1),
			"stars": rng.randi_range(0, 30) * per_day, "is_player": false})
	rows.sort_custom(func(a, b): return int(a["stars"]) > int(b["stars"]))
	return rows


## A fake player sometimes answers a sticker with one of their own.
func _fake_reply(to_uid: String) -> void:
	if randf() < 0.5:
		return
	var k := int(to_uid.trim_prefix("fake_"))
	var reply: String = TSStickers.ALL.keys().pick_random()
	get_tree().create_timer(randf_range(2.0, 5.0)).timeout.connect(func() -> void:
		received.append({"from": to_uid, "name": FAKE_NAMES[k % FAKE_NAMES.size()], "avatar": k * 7 % TSProfile.CRITTER_COUNT, "sticker": reply})
		stickers_arrived.emit())


# -- boards ------------------------------------------------------------------------

## "daily_2026-11-14", "weekly_W2915", "season_S2": the shared board for a
## period and the key TSProfile keeps its stars under.
static func board_id(period: String, key: String) -> String:
	return "%s_%s" % [period, key.replace("/", "-")]


## Writes the player's row on a board (name, avatar, stars), if any changed.
## Those four fields are the whole document. firestore.rules rejects any other
## shape, a stars total the board's age cannot support, and a total lower than
## the one already stored. `t` is the device clock and the rules do not compare
## it to the server, so a wrong phone clock still posts.
func push(board: String, stars: int) -> void:
	if fake() or stars <= 0:
		return   # no row until there's a star to show (none below level 7)
	var sig := "%d|%s|%d" % [stars, TSProfile.player_name, TSProfile.avatar()]   # what the row says now
	if not enabled() or str(_pushed.get(board, "")) == sig:
		return
	_pushed[board] = sig
	var fields := {"name": TSProfile.player_name, "avatar": TSProfile.avatar(), "stars": stars, "t": int(Time.get_unix_time_from_system())}
	_call("PATCH", "%s/boards/%s/entries/%s" % [DOCS, board, uid_placeholder()], {"fields": to_fields(fields)}, func(ok: bool, _data: Variant) -> void:
		if not ok:
			_pushed.erase(board)
			if _no_connection:
				_retry_later()   # a refusal (the rules) would only be refused again
		elif not TSProfile.boards_joined.has(board):
			TSProfile.boards_joined.append(board)   # only boards played online can pay a prize
			TSProfile.save())


## Sends what the boards have not got yet: stars won offline, as soon as the
## connection is back (_retry_later), or when Home opens, for a player who closed
## the game while offline. What has already been written this run is not sent again.
func catch_up() -> void:
	if fake() or not enabled():
		return
	TSProfile.push_boards()
	if TSSnowball.is_live() and TSSnowball.week == TSSnowball._week_now():
		TSSnowball.push_board(true)
	push_invite_level()


## A row could not be sent: tries again in a moment, for as long as it takes.
func _retry_later() -> void:
	if _retrying:
		return
	_retrying = true
	get_tree().create_timer(retry_seconds).timeout.connect(func() -> void:
		_retrying = false
		catch_up())


## Fetches a board's top TOP_N (if it isn't fresh), then boards_changed.
func fetch(board: String, force := false) -> void:
	if not enabled():
		return
	if fake():
		boards[board] = {"entries": _fake_rows(board), "at": Time.get_unix_time_from_system()}
		boards_changed.emit.call_deferred()
		return
	var have: Dictionary = boards.get(board, {})
	if not force and not have.is_empty() and absf(Time.get_unix_time_from_system() - float(have["at"])) < FETCH_EVERY:
		return
	var query := {"structuredQuery": {
		"from": [{"collectionId": "entries"}],
		"orderBy": [{"field": {"fieldPath": "stars"}, "direction": "DESCENDING"}],
		"limit": TOP_N}}
	_call("POST", "%s/boards/%s:runQuery" % [DOCS, board], query, func(ok: bool, data: Variant) -> void:
		if not ok or not data is Array:
			return
		var entries: Array = []
		for item: Variant in data:
			if not item is Dictionary or not (item as Dictionary).has("document"):
				continue
			var doc: Dictionary = item["document"]
			var f := from_fields(doc.get("fields", {}))
			var id := str(doc.get("name", "")).get_file()
			entries.append({"uid": id, "name": str(f.get("name", "?")), "avatar": int(f.get("avatar", 0)), "stars": int(f.get("stars", 0)), "is_player": id == uid})
		boards[board] = {"entries": entries, "at": Time.get_unix_time_from_system()}
		boards_changed.emit())


## The rows of a board as last fetched (empty until one arrives).
func entries(board: String) -> Array:
	return (boards.get(board, {}) as Dictionary).get("entries", [])


## How many players are on a board. done(n), or done(-1) if it couldn't ask.
func board_size(board: String, done: Callable) -> void:
	if not enabled() or fake():
		done.call(-1 if not fake() else 20)
		return
	var query := {"structuredAggregationQuery": {"structuredQuery": {"from": [{"collectionId": "entries"}]}, "aggregations": [{"alias": "n", "count": {}}]}}
	_call("POST", "%s/boards/%s:runAggregationQuery" % [DOCS, board], query, func(ok: bool, data: Variant) -> void:
		if not ok or not data is Array or (data as Array).is_empty():
			done.call(-1)
			return
		var res: Dictionary = (data as Array)[0].get("result", {})
		var n: Dictionary = (res.get("aggregateFields", {}) as Dictionary).get("n", {})
		done.call(int(n.get("integerValue", "0"))))


## The sum of a board's stars (a Snowball Fight team's score). done(n), or
## done(-1) if it couldn't ask.
func board_sum(board: String, done: Callable) -> void:
	if not enabled():
		done.call(-1)
		return
	if fake():
		var n := 0
		for e: Dictionary in _fake_rows(board):
			n += int(e["stars"])
		done.call(n)
		return
	var query := {"structuredAggregationQuery": {"structuredQuery": {"from": [{"collectionId": "entries"}]}, "aggregations": [{"alias": "s", "sum": {"field": {"fieldPath": "stars"}}}]}}
	_call("POST", "%s/boards/%s:runAggregationQuery" % [DOCS, board], query, func(ok: bool, data: Variant) -> void:
		if not ok or not data is Array or (data as Array).is_empty():
			done.call(-1)
			return
		var res: Dictionary = (data as Array)[0].get("result", {})
		var s: Dictionary = (res.get("aggregateFields", {}) as Dictionary).get("s", {})
		done.call(int(s.get("integerValue", s.get("doubleValue", 0)))))


## A finished board's place for `stars`: 1 + how many rows have more. Calls
## done(place), or done(0) if it couldn't ask.
func place_on(board: String, stars: int, done: Callable) -> void:
	if not enabled():
		done.call(0)
		return
	if fake():
		done.call(1 + _fake_rows(board).filter(func(e: Dictionary) -> bool: return int(e["stars"]) > stars).size())
		return
	var query := {"structuredAggregationQuery": {
		"structuredQuery": {"from": [{"collectionId": "entries"}],
			"where": {"fieldFilter": {"field": {"fieldPath": "stars"}, "op": "GREATER_THAN", "value": {"integerValue": str(stars)}}}},
		"aggregations": [{"alias": "n", "count": {}}]}}
	_call("POST", "%s/boards/%s:runAggregationQuery" % [DOCS, board], query, func(ok: bool, data: Variant) -> void:
		if not ok or not data is Array or (data as Array).is_empty():
			done.call(0)
			return
		var res: Dictionary = (data as Array)[0].get("result", {})
		var n: Dictionary = (res.get("aggregateFields", {}) as Dictionary).get("n", {})
		done.call(int(n.get("integerValue", "0")) + 1))


# -- stickers ----------------------------------------------------------------------

## Sends a sticker to a player (replacing any of ours still waiting there).
func send_sticker(to_uid: String, sticker: String, done: Callable) -> void:
	if not enabled() or to_uid == "" or to_uid == uid or not TSStickers.owns(sticker):
		done.call(false)
		return
	if fake():
		get_tree().create_timer(0.4).timeout.connect(func() -> void: done.call(true))
		_fake_reply(to_uid)
		return
	if TSBots.is_bot(to_uid):
		get_tree().create_timer(0.4).timeout.connect(func() -> void: done.call(true))   # nobody to deliver to
		_bot_reply(to_uid)
		return
	var fields := {"name": TSProfile.player_name, "avatar": TSProfile.avatar(), "sticker": sticker, "t": int(Time.get_unix_time_from_system())}
	_call("PATCH", "%s/stickers/%s/got/%s" % [DOCS, to_uid, uid_placeholder()], {"fields": to_fields(fields)}, func(ok: bool, _data: Variant) -> void:
		done.call(ok))


## Looks for stickers sent to this player (now and then), leaving the new
## ones in `received` (not from anyone blocked) and deleting them online.
func check_stickers(force := false) -> void:
	if fake():
		# The fake leaderboard: one sticker from a fake player, once a run, to try
		# the received card without sending first.
		if not _fake_greeted:
			_fake_greeted = true
			var k := randi() % FAKE_NAMES.size()
			get_tree().create_timer(1.5).timeout.connect(func() -> void:
				received.append({"from": "fake_%d" % k, "name": FAKE_NAMES[k], "avatar": k * 7 % TSProfile.CRITTER_COUNT, "sticker": TSStickers.ALL.keys().pick_random()})
				stickers_arrived.emit())
		return
	if not enabled() or (not force and absf(Time.get_unix_time_from_system() - _stickers_at) < STICKERS_EVERY):
		return
	_stickers_at = Time.get_unix_time_from_system()
	_maybe_bot_sticker()
	_call("GET", "%s/stickers/%s/got?pageSize=50" % [DOCS, uid_placeholder()], null, func(ok: bool, data: Variant) -> void:
		if not ok or not data is Dictionary:
			return
		var fresh := false
		for doc: Variant in (data as Dictionary).get("documents", []):
			var f := from_fields((doc as Dictionary).get("fields", {}))
			var from := str((doc as Dictionary).get("name", "")).get_file()
			_call("DELETE", "%s/stickers/%s/got/%s" % [DOCS, uid, from], null, func(_ok: bool, _d: Variant) -> void: pass)
			if TSProfile.blocked_players.has(from) or not TSStickers.ALL.has(str(f.get("sticker", ""))):
				continue
			received.append({"from": from, "name": str(f.get("name", "?")), "avatar": int(f.get("avatar", 0)), "sticker": str(f.get("sticker", ""))})
			fresh = true
		if fresh:
			stickers_arrived.emit())



# -- private gifts -------------------------------------------------------------------

## Gifts for one player, added by hand in the Firebase console as documents in
## `gifts` with `to` = the player's uid (docs/inbox.md). Home asks once a run;
## they wait in the Inbox like the file's messages, and one collected is
## deleted here. Only the player they're for can read or delete them, and no
## phone can write one (firestore.rules). done() once they're in TSInbox.
var _gifts_asked := false


func check_gifts(done: Callable) -> void:
	if _gifts_asked or not enabled() or fake():
		return
	_gifts_asked = true
	var query := {"structuredQuery": {
		"from": [{"collectionId": "gifts"}],
		"where": {"fieldFilter": {"field": {"fieldPath": "to"}, "op": "EQUAL", "value": {"stringValue": uid_placeholder()}}},
		"limit": 20}}
	_call("POST", "%s:runQuery" % DOCS, query, func(ok: bool, data: Variant) -> void:
		if not ok or not data is Array:
			_gifts_asked = false   # try again next time Home opens
			return
		TSInbox.private_gifts = gifts_from(data)
		done.call())


## The gifts in a runQuery reply.
static func gifts_from(reply: Array) -> Array:
	var out: Array = []
	for item: Variant in reply:
		if not item is Dictionary or not (item as Dictionary).has("document"):
			continue
		var doc: Dictionary = item["document"]
		var g: Variant = TSInbox.private_gift(str(doc.get("name", "")).get_file(), from_fields(doc.get("fields", {})))
		if g != null:
			out.append(g)
	return out


## Deletes a collected gift. If this fails it stays in Firebase, but the
## phone has it in TSProfile.inbox_done, so it isn't given twice.
func remove_gift(doc_id: String) -> void:
	if doc_id == "" or not enabled() or fake():
		return
	_call("DELETE", "%s/gifts/%s" % [DOCS, doc_id.uri_encode()], null, func(_ok: bool, _d: Variant) -> void: pass)


# -- bots' stickers --------------------------------------------------------------
# The leaderboard's bots (TSBots) send stickers too, now and then: one from a
# bot on today's board at most every BOT_STICKER_GAP, and only some of the
# times the player looks; and a bot sent one sometimes answers with its own.
# Bots send the basic three, and in the Christmas season the festive ones too.

const BOT_STICKER_GAP := 6 * 3600
const BOT_STICKER_CHANCE := 0.4
const BOT_REPLY_CHANCE := 0.35


func _maybe_bot_sticker() -> void:
	var now := int(TSClock.now())
	if absi(now - TSProfile.bot_sticker_at) < BOT_STICKER_GAP or randf() >= BOT_STICKER_CHANCE:
		return
	var board := TSProfile.current_board("daily")
	var bots := TSBots.rows(board, TSBots.fill_count(board, 1), TSBots.progress(board)).filter(
		func(e: Dictionary) -> bool: return not TSProfile.blocked_players.has(str(e["uid"])))
	if bots.is_empty():
		return
	TSProfile.bot_sticker_at = now
	TSProfile.save()
	var bot: Dictionary = bots.pick_random()
	get_tree().create_timer(randf_range(2.0, 6.0)).timeout.connect(func() -> void:
		_bot_sends(bot, _bot_sticker_pick()))


## A bot the player sent a sticker to answers, sometimes, a few seconds later.
func _bot_reply(to_uid: String) -> void:
	if randf() >= BOT_REPLY_CHANCE or TSProfile.blocked_players.has(to_uid):
		return
	var board := TSProfile.current_board("daily")
	for e: Dictionary in TSBots.rows(board, TSBots.NAMES.size(), TSBots.progress(board)):
		if str(e["uid"]) == to_uid:
			get_tree().create_timer(randf_range(3.0, 8.0)).timeout.connect(func() -> void:
				_bot_sends(e, _bot_sticker_pick()))
			return


func _bot_sends(bot: Dictionary, sticker: String) -> void:
	received.append({"from": str(bot["uid"]), "name": str(bot["name"]), "avatar": int(bot["avatar"]), "sticker": sticker})
	stickers_arrived.emit()


static func _bot_sticker_pick() -> String:
	var pool: Array = ["congrats", "congrats", "congrats", "sad", "angry"]
	var seasonal := TSSeasons.sticker_ids(TSProfile.season_theme())
	if not seasonal.is_empty():
		pool.append_array(seasonal)
	elif TSProfile.season_theme() == "christmas":
		pool.append_array(["jolly", "snowman", "gift", "cocoa"])
	elif TSProfile.season_theme() == "newyear":
		pool.append_array(["party", "midnight", "cheers", "boom"])
	return pool.pick_random()

## Takes the waiting stickers (to show them).
func take_received() -> Array:
	var out := received
	received = []
	return out


## Reports a player's name (for review in the Firebase console).
func report(player: String, name: String) -> void:
	if not enabled() or fake() or TSBots.is_bot(player):
		return
	var fields := {"uid": player, "name": name, "by": uid_placeholder(), "t": int(Time.get_unix_time_from_system())}
	_call("POST", "%s/reports" % DOCS, {"fields": to_fields(fields)}, func(_ok: bool, _d: Variant) -> void: pass)


# -- invite a friend ---------------------------------------------------------------
# invite_codes/{code}: {uid} -- a player's friend code, theirs for good.
# invited/{friend}: {inviter, code} -- the one code this player entered (a
#   player counts for one inviter only; the rules check the code is the inviter's).
# invites/{inviter}/friends/{friend}: {name, avatar, level} -- written by the
#   friend as they climb; the inviter reads them. A friend counts at level 10.

const INVITE_CODE_CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"   # no 0/O, 1/I
const INVITE_CODE_LENGTH := 6
const FAKE_FRIENDS := [["Pip", 12], ["Mochi", 10], ["Bean", 6]]


static func make_invite_code(rng: RandomNumberGenerator) -> String:
	var code := ""
	for i in INVITE_CODE_LENGTH:
		code += INVITE_CODE_CHARS[rng.randi_range(0, INVITE_CODE_CHARS.length() - 1)]
	return code


## A code typed by a player, tidied: capitals, no spaces or dashes. "" if it
## can't be one.
static func clean_invite_code(text: String) -> String:
	var code := text.to_upper().replace(" ", "").replace("-", "")
	if code.length() != INVITE_CODE_LENGTH:
		return ""
	for ch in code:
		if not INVITE_CODE_CHARS.contains(ch):
			return ""
	return code


## This player's friend code, made and registered the first time. done(code),
## or done("") offline.
func ensure_invite_code(done: Callable) -> void:
	if TSProfile.invite_code != "":
		done.call(TSProfile.invite_code)
		return
	if fake():
		TSProfile.invite_code = "EGG4ME"
		done.call(TSProfile.invite_code)
		return
	if not enabled():
		done.call("")
		return
	_claim_code(3, done)


func _claim_code(tries: int, done: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var code := make_invite_code(rng)
	var fields := {"uid": uid_placeholder(), "t": int(Time.get_unix_time_from_system())}
	# Creating the code's document fails if somebody has it: then try another.
	_call("POST", "%s/invite_codes?documentId=%s" % [DOCS, code], {"fields": to_fields(fields)}, func(ok: bool, _data: Variant) -> void:
		if ok:
			TSProfile.invite_code = code
			TSProfile.save()
			done.call(code)
		elif tries > 1 and last_error.contains(" 409 "):
			_claim_code(tries - 1, done)
		else:
			done.call(""))


## Enters a friend's code. done("ok"), or done("own" | "unknown" | "used" |
## "new_only" | "device" | "unavailable"). Only a new player can: an account
## first online in the last INVITE_NEW_DAYS days (the rules check its sign-in
## token's auth_time), on a phone no code was entered on before (a hash of the
## phone's id, invite_devices/{hash}); the code's mark and the phone's are
## written together.
func redeem_invite(code: String, done: Callable) -> void:
	if code == TSProfile.invite_code:
		done.call("own")
		return
	if fake():
		get_tree().create_timer(0.5).timeout.connect(func() -> void:
			TSProfile.invited_by = "fake_inviter"
			done.call("ok"))
		return
	if not enabled():
		done.call("unavailable")
		return
	_call("GET", "%s/invite_codes/%s" % [DOCS, code], null, func(got: bool, data: Variant) -> void:
		if not got:
			done.call("unknown" if last_error.contains(" 404 ") else "unavailable")
			return
		var inviter := str(from_fields((data as Dictionary).get("fields", {})).get("uid", "")) if data is Dictionary else ""
		if inviter == "":
			done.call("unknown")
			return
		if inviter == uid:
			done.call("own")
			return
		if account_age_days() > TSProfile.INVITE_NEW_DAYS:
			done.call("new_only")
			return
		_call("GET", "%s/invited/%s" % [DOCS, uid_placeholder()], null, func(have: bool, _d: Variant) -> void:
			if have:
				done.call("used")
				return
			if not last_error.contains(" 404 "):
				done.call("unavailable")
				return
			var device := device_key()
			if device == "":
				device = ("eggescape-invite-uid:" + uid).sha256_text()   # no id from this phone: at least one per account
			_call("GET", "%s/invite_devices/%s" % [DOCS, device], null, func(seen: bool, _d2: Variant) -> void:
				if seen:
					done.call("device")
					return
				if not last_error.contains(" 404 "):
					done.call("unavailable")
					return
				var t := int(Time.get_unix_time_from_system())
				var root := "projects/%s/databases/(default)/documents" % PROJECT
				var writes := [
					{"update": {"name": "%s/invited/{uid}" % root, "fields": to_fields({"inviter": inviter, "code": code, "device": device, "t": t})},
						"currentDocument": {"exists": false}},
					{"update": {"name": "%s/invite_devices/%s" % [root, device], "fields": to_fields({"uid": "{uid}", "t": t})},
						"currentDocument": {"exists": false}},
				]
				_call("POST", "%s:commit" % DOCS, {"writes": writes}, func(ok: bool, _d3: Variant) -> void:
					if not ok:
						done.call("unavailable")
						return
					TSProfile.invited_by = inviter
					TSProfile.invite_level_sent = 0
					TSProfile.save()
					push_invite_level()
					done.call("ok")))))


## This phone, for "one friend code per phone": a hash of its id (Android's
## ANDROID_ID, iOS's identifierForVendor), never the id itself.
static func device_key() -> String:
	var id := OS.get_unique_id()
	return ("eggescape-invite:" + id).sha256_text() if id != "" else ""


## How many days since this account first went online, from its sign-in
## token (0 if there's no token yet).
func account_age_days() -> float:
	var parts := _id_token.split(".")
	if parts.size() < 2:
		return 0.0
	var b64 := parts[1].replace("-", "+").replace("_", "/")
	while b64.length() % 4 != 0:
		b64 += "="
	var claims: Variant = TSAnalytics.parse_json(Marshalls.base64_to_utf8(b64))
	if not claims is Dictionary or not (claims as Dictionary).has("auth_time"):
		return 0.0
	return (Time.get_unix_time_from_system() - float(claims["auth_time"])) / 86400.0


## Tells this player's inviter how far they've got, up to level 10.
func push_invite_level() -> void:
	var level := mini(TSProfile.last_level, TSProfile.INVITE_FRIEND_LEVEL)
	if TSProfile.invited_by == "" or level <= TSProfile.invite_level_sent or fake() or not enabled():
		return
	var fields := {"name": TSProfile.player_name, "avatar": TSProfile.avatar(), "level": level, "t": int(Time.get_unix_time_from_system())}
	_call("PATCH", "%s/invites/%s/friends/%s" % [DOCS, TSProfile.invited_by, uid_placeholder()], {"fields": to_fields(fields)}, func(ok: bool, _d: Variant) -> void:
		if ok:
			TSProfile.invite_level_sent = level
			TSProfile.save())


## A screen an HTTP reply might return to. False once it has been freed or has
## left the tree. Callers must capture the screen weakly (`var here := weakref(self)`,
## then here.get_ref(): capturing it outright logs an error once it is freed) and ask this, not `is_inside_tree()`: that call on a freed node is a SIGSEGV
## in a release export. Godot 4.7.1's validated call does not check the pointer
## (Play: Node::is_inside_tree inside GodotLib_step, BuildId 5a324c51…). A freed
## capture arrives here as null, which this rejects without touching it.
static func still_open(node: Variant) -> bool:
	return is_instance_valid(node) and node is Node and (node as Node).is_inside_tree()


## The friends this player invited, with their levels, into
## TSProfile.invite_friends; then done(true), or done(false) if it couldn't ask.
func fetch_invited_friends(done: Callable) -> void:
	if fake():
		var rows: Array = []
		for k in FAKE_FRIENDS.size():
			rows.append({"uid": "fake_friend_%d" % k, "name": FAKE_FRIENDS[k][0], "avatar": k * 5 % TSProfile.CRITTER_COUNT, "level": FAKE_FRIENDS[k][1]})
		TSProfile.invite_friends = rows
		done.call(true)
		return
	if not enabled() or TSProfile.invite_code == "":
		done.call(false)
		return
	_call("GET", "%s/invites/%s/friends?pageSize=100" % [DOCS, uid_placeholder()], null, func(ok: bool, data: Variant) -> void:
		if not ok or not data is Dictionary:
			done.call(false)
			return
		var rows: Array = []
		for doc: Variant in (data as Dictionary).get("documents", []):
			var f := from_fields((doc as Dictionary).get("fields", {}))
			rows.append({"uid": str((doc as Dictionary).get("name", "")).get_file(), "name": TSFilter.clean(str(f.get("name", "?"))),
				"avatar": int(f.get("avatar", 0)), "level": int(f.get("level", 1))})
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["level"]) > int(b["level"]))
		TSProfile.invite_friends = rows
		TSProfile.save()
		done.call(true))


# -- names -------------------------------------------------------------------------

## Tests stand in for the server: called with (name, done) in claim_name.
var name_answer := Callable()


## A name's id in the registry (names/{key}): capitals and spaces don't count,
## so "Egg Bert" and "eggbert" are the one name.
static func name_key(name: String) -> String:
	var n := name.to_lower()
	for gap in [" ", "\t", " ", "​"]:
		n = n.replace(gap, "")
	return n.sha256_text()


## Takes `name` for this player, unless somebody else has it. done("ok"),
## done("taken"), or done("unavailable") if the server couldn't say (offline).
func claim_name(name: String, done: Callable) -> void:
	if name_answer.is_valid():
		name_answer.call(name, done)
		return
	if fake():
		done.call("ok")
		return
	if not enabled():
		done.call("unavailable")
		return
	var key := name_key(name)
	var fields := {"uid": uid_placeholder(), "name": name, "t": int(Time.get_unix_time_from_system())}
	# Creating the name's document fails if it is there: then see whose it is.
	_call("POST", "%s/names?documentId=%s" % [DOCS, key], {"fields": to_fields(fields)}, func(ok: bool, _data: Variant) -> void:
		if ok:
			done.call("ok")
			return
		_call("GET", "%s/names/%s" % [DOCS, key], null, func(got: bool, data: Variant) -> void:
			if not got or not data is Dictionary or not (data as Dictionary).has("fields"):
				done.call("unavailable")
				return
			done.call("ok" if str(from_fields((data as Dictionary)["fields"]).get("uid", "")) == uid else "taken")))


## Gives up a name this player held (by its key), for others to take.
func release_name(key: String) -> void:
	if key != "" and enabled() and not fake() and not name_answer.is_valid():
		_call("DELETE", "%s/names/%s" % [DOCS, key], null, func(_ok: bool, _d: Variant) -> void: pass)


# -- Firestore values ----------------------------------------------------------------

static func to_fields(d: Dictionary) -> Dictionary:
	var out := {}
	for k: String in d:
		var v: Variant = d[k]
		if v is bool:
			out[k] = {"booleanValue": v}
		elif v is int:
			out[k] = {"integerValue": str(v)}
		elif v is float:
			out[k] = {"doubleValue": v}
		else:
			out[k] = {"stringValue": str(v)}
	return out


static func from_fields(f: Variant) -> Dictionary:
	var out := {}
	if not f is Dictionary:
		return out
	for k: String in f:
		var v: Dictionary = f[k]
		if v.has("integerValue"):
			out[k] = int(v["integerValue"])
		elif v.has("doubleValue"):
			out[k] = float(v["doubleValue"])
		elif v.has("booleanValue"):
			out[k] = bool(v["booleanValue"])
		elif v.has("stringValue"):
			out[k] = str(v["stringValue"])
	return out


# -- requests and sign-in ------------------------------------------------------------

## The uid in a path, filled in once signed in (_call swaps it).
func uid_placeholder() -> String:
	return "{uid}"


## One REST call, signed in first (anonymously, once per install). done(ok, json).
func _call(method: String, url: String, body: Variant, done: Callable) -> void:
	if _id_token != "" and Time.get_unix_time_from_system() < _expires_at - 60.0:
		_send(method, url, body, done)
		return
	_waiting.append([method, url, body, done])
	_sign_in()


func _send(method: String, url: String, body: Variant, done: Callable) -> void:
	url = url.replace("{uid}", uid)
	if body is Dictionary:
		body = JSON.parse_string(JSON.stringify(body).replace("{uid}", uid))
	var methods := {"GET": HTTPClient.METHOD_GET, "POST": HTTPClient.METHOD_POST, "PATCH": HTTPClient.METHOD_PATCH, "DELETE": HTTPClient.METHOD_DELETE}
	var http := HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var asked := Time.get_unix_time_from_system()
	http.request_completed.connect(func(result: int, code: int, h: PackedStringArray, bytes: PackedByteArray) -> void:
		http.queue_free()
		_no_connection = result != HTTPRequest.RESULT_SUCCESS
		if result == HTTPRequest.RESULT_SUCCESS and not TSClock.synced:
			TSClock.read_headers(h, asked)   # any reply tells the time
		if code == 401:
			_id_token = ""   # lapsed, though this phone's clock says not: sign in again next time
		var text := bytes.get_string_from_utf8()
		var ok := result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300
		if not ok:
			last_error = "%s %d %s" % [method, code, text.left(200)]
		done.call(ok, TSAnalytics.parse_json(text) if text != "" else null))
	var headers := PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + _id_token])
	if http.request(url, headers, methods[method], JSON.stringify(body) if body != null else "") != OK:
		http.queue_free()
		done.call(false, null)


func _sign_in() -> void:
	if _signing_in:
		return
	_signing_in = true
	if _refresh_token == "":
		_load_auth()
	var http := HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, bytes: PackedByteArray) -> void:
		http.queue_free()
		_signing_in = false
		_no_connection = result != HTTPRequest.RESULT_SUCCESS
		var data: Variant = TSAnalytics.parse_json(bytes.get_string_from_utf8())
		if result != HTTPRequest.RESULT_SUCCESS or code != 200 or not data is Dictionary:
			last_error = "sign-in %d" % code
			if code == 400 and _refresh_token != "":
				_refresh_token = ""   # a refresh token gone bad: a new anonymous user next time
			_fail_waiting()
			return
		var d: Dictionary = data
		_id_token = str(d.get("idToken", d.get("id_token", "")))
		_refresh_token = str(d.get("refreshToken", d.get("refresh_token", _refresh_token)))
		uid = str(d.get("localId", d.get("user_id", uid)))
		_expires_at = Time.get_unix_time_from_system() + float(d.get("expiresIn", d.get("expires_in", "3600")))
		_save_auth()
		var calls := _waiting
		_waiting = []
		for c in calls:
			_send(c[0], c[1], c[2], c[3]))
	var headers := PackedStringArray(["Content-Type: application/json"])
	if _refresh_token != "":
		http.request(REFRESH, headers, HTTPClient.METHOD_POST, JSON.stringify({"grant_type": "refresh_token", "refresh_token": _refresh_token}))
	else:
		http.request(SIGN_UP, headers, HTTPClient.METHOD_POST, JSON.stringify({"returnSecureToken": true}))


func _fail_waiting() -> void:
	var calls := _waiting
	_waiting = []
	for c in calls:
		(c[3] as Callable).call(false, null)


func _load_auth() -> void:
	if not FileAccess.file_exists(auth_path):
		return
	var d: Variant = TSAnalytics.parse_json(FileAccess.get_file_as_string(auth_path))
	if d is Dictionary:
		uid = str(d.get("uid", ""))
		_refresh_token = str(d.get("refresh", ""))


func _save_auth() -> void:
	var f := FileAccess.open(auth_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"uid": uid, "refresh": _refresh_token}))
