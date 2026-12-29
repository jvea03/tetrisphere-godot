class_name TSInbox
extends RefCounted

## Messages and gifts to players, with no server or accounts: the game reads a
## small file (store/inbox.json on GitHub; see docs/inbox.md) and each phone
## works out which messages are for it, by level, login streak and date. A
## message shows until it is collected or read (TSProfile.inbox_done). One small
## request, no player data; offline, the last file read is used. The same file
## carries the remote settings (TSTunables; docs/remote-settings.md).

const URL := "https://raw.githubusercontent.com/jvea03/tetrisphere-godot/main/store/inbox.json"
const CACHE_PATH := "user://inbox_cache.json"
const MAX_BODY := 200
## What a message can give: its key in the file -> its icon.
const REWARDS := {"coins": "coin", "materials": "materials", "bomb": "bomb", "swap": "swap", "rocks": "rocks", "skips": "skip",
	"tier_skips": "tier_skip", "pass_tickets": "ticket"}

static var messages: Array = []
## Gifts for this one player, from the Firebase console (Online.check_gifts,
## private_gift): read when Home opens, kept for this run.
static var private_gifts: Array = []
static var _fetched := false
static var _cache_read := false


## The messages in a file's text, the broken ones left out; null if it isn't
## an inbox file at all (so a bad edit can't wipe the last good one).
static func parse(text: String) -> Variant:
	var data: Variant = TSAnalytics.parse_json(text)
	if not data is Dictionary or not data.get("messages") is Array:
		return null
	var out: Array = []
	for m: Variant in data["messages"]:
		if not m is Dictionary or str(m.get("id", "")) == "" or str(m.get("title", "")) == "":
			continue
		var rewards := {}
		var given: Variant = m.get("rewards", {})
		if given is Dictionary:
			for key: String in REWARDS:
				var n: Variant = given.get(key, 0)
				if (n is float or n is int) and int(n) > 0:
					rewards[key] = int(n)
		out.append({
			"id": str(m["id"]), "title": str(m["title"]), "body": str(m.get("body", "")).left(MAX_BODY), "rewards": rewards,
			"from": str(m.get("from", "")), "until": str(m.get("until", "")),
			"min_level": int(m.get("min_level", 0)), "max_level": int(m.get("max_level", 0)), "min_streak": int(m.get("min_streak", 0)),
		})
	return out


## Whether a message is for a player at this level and login streak, on this
## local date ("2026-11-06"; from and until both count).
static func applies(m: Dictionary, level: int, streak: int, date: String) -> bool:
	if level < int(m["min_level"]) or (int(m["max_level"]) > 0 and level > int(m["max_level"])) or streak < int(m["min_streak"]):
		return false
	return (str(m["from"]) == "" or date >= str(m["from"])) and (str(m["until"]) == "" or date <= str(m["until"]))


## The messages showing for this player now: today's membership gifts first,
## then the file's, newest first.
static func active() -> Array:
	load_cache()
	var out: Array = []
	for m: Dictionary in messages:
		if not TSProfile.inbox_done.has(m["id"]) and applies(m, TSProfile.last_level, TSProfile.login_streak_count, TSClock.date_string()):
			out.push_front(m)
	for m: Dictionary in private_gifts:
		if not TSProfile.inbox_done.has(m["id"]) and applies(m, TSProfile.last_level, TSProfile.login_streak_count, TSClock.date_string()):
			out.push_front(m)
	for m: Dictionary in member_gifts() + invite_gifts() + welcome_back_gifts():
		if not TSProfile.inbox_done.has(m["id"]):
			out.push_front(m)
	return out


## A reason to come back the day after the first: on a new player's first
## day a note says a gift waits tomorrow; from the next day (within
## WELCOME_BACK_DAYS of the first) the gift itself. Saves from before
## first_play_date was kept get neither.
const WELCOME_BACK := {"coins": 1000, "bomb": 2, "swap": 2}
const WELCOME_BACK_DAYS := 7


static func welcome_back_gifts() -> Array:
	if TSProfile.first_play_date == "":
		return []
	var days := TSProfile.days_since_first_play()
	if days == 0:
		return [_gift("welcome-back-note", "A gift tomorrow!", "Come back tomorrow to open a welcome-back gift: 1,000 coins, 2 Bombs and 2 Any Pieces. See you then!", {})]
	if days >= 1 and days <= WELCOME_BACK_DAYS:
		return [_gift("welcome-back", "Welcome back!", "You came back! Here's your gift to help free more critters.", WELCOME_BACK)]
	return []


## Day 1, gift still unclaimed: the win card can tease tomorrow's reward.
static func welcome_back_tease_due() -> bool:
	return first_play_date_is_today() and not TSProfile.inbox_done.has("welcome-back")


static func first_play_date_is_today() -> bool:
	return TSProfile.first_play_date != "" and TSProfile.days_since_first_play() == 0


## Day 2+ and the welcome-back gift is still in the Inbox, uncollected.
static func welcome_back_waiting() -> bool:
	if TSProfile.inbox_done.has("welcome-back"):
		return false
	for m: Dictionary in welcome_back_gifts():
		if str(m.get("id", "")) == "welcome-back":
			return true
	return false


## Invite a friend's gifts: the welcome gift for entering a friend's code, and
## each reward tier reached by friends at level 10 (TSProfile.INVITE_TIERS).
static func invite_gifts() -> Array:
	var out: Array = []
	if TSProfile.invited_by != "":
		out.append(_gift("invite-welcome", "Welcome, friend!", "Thanks for joining your friend in Egg Escape. Here's a gift to start you off!", TSProfile.INVITE_WELCOME))
	var done := TSProfile.invite_friends_done()
	for i in TSProfile.INVITE_TIERS.size():
		var tier: Dictionary = TSProfile.INVITE_TIERS[i]
		if done >= int(tier["friends"]):
			var n := int(tier["friends"])
			out.append(_gift("invite-tier-%d" % (i + 1), "Friend reward %d of %d" % [i + 1, TSProfile.INVITE_TIERS.size()],
				"%d friend%s reached level %d. Thanks for sharing Egg Escape!" % [n, "" if n == 1 else "s", TSProfile.INVITE_FRIEND_LEVEL], tier["rewards"]))
	return out


## A gift for one player from its Firestore document (gifts/{id}, written in
## the console; docs/inbox.md): title, body, the REWARDS keys as numbers, and
## an optional until. null without a title. Its id, "private-" + the document's,
## is never shared with the file's messages.
static func private_gift(doc_id: String, f: Dictionary) -> Variant:
	if doc_id == "" or str(f.get("title", "")).strip_edges() == "":
		return null
	var rewards := {}
	for key: String in REWARDS:
		var n: Variant = f.get(key, 0)
		if (n is float or n is int) and int(n) > 0:
			rewards[key] = int(n)
	return {"id": "private-" + doc_id, "doc": doc_id, "title": str(f["title"]), "body": str(f.get("body", "")).left(MAX_BODY), "rewards": rewards,
		"from": "", "until": str(f.get("until", "")), "min_level": 0, "max_level": 0, "min_streak": 0}


static func _gift(id: String, title: String, body: String, rewards: Dictionary) -> Dictionary:
	return {"id": id, "title": title, "body": body, "rewards": rewards.duplicate(), "from": "", "until": "", "min_level": 0, "max_level": 0, "min_streak": 0}


## Today's daily gift from each membership owned (TSProfile.MEMBERSHIPS), made
## here on the phone: "member-coins-2026-12-05". One a day, for the day the
## game is opened; a day missed isn't sent later.
static func member_gifts() -> Array:
	var out: Array = []
	var today := TSClock.date_string()
	for kind: String in TSProfile.MEMBERSHIPS:
		var info: Dictionary = TSProfile.MEMBERSHIPS[kind]
		if not TSProfile.has_membership(kind) or not info.has("daily"):
			continue
		var what: Dictionary = info["daily"]
		var parts := PackedStringArray()
		for key: String in what:
			parts.append("%s %s" % [TSProfile.fmt_coins(int(what[key])), {"coins": "coins", "materials": "materials", "skips": "time skips"}.get(key, key)])
		out.append({"id": "member-%s-%s" % [kind, today], "title": "%s: your daily gift" % info["name"],
			"body": "Thanks for being a member! Here are today's %s." % " and ".join(parts), "rewards": what.duplicate(),
			"from": today, "until": today, "min_level": 0, "max_level": 0, "min_streak": 0})
	return out


## Gives a message's rewards and retires it, once.
static func claim(m: Dictionary) -> void:
	if TSProfile.inbox_done.has(m["id"]):
		return
	TSProfile.inbox_done[m["id"]] = true
	if m.has("doc"):
		private_gifts.erase(m)
		Online.remove_gift(str(m["doc"]))   # collected: gone from Firebase too
	# Past days' membership gifts can't come back (only today's is made), so
	# their "done" marks are dropped rather than kept forever.
	var today := TSClock.date_string()
	for id: Variant in TSProfile.inbox_done.keys():
		if str(id).begins_with("member-") and not str(id).ends_with(today):
			TSProfile.inbox_done.erase(id)
	var rewards: Dictionary = m["rewards"]
	TSProfile.coin_count += int(rewards.get("coins", 0))
	TSProfile.add_materials(int(rewards.get("materials", 0)))
	TSAnalytics.earned("Inbox", "Gift", int(rewards.get("coins", 0)), int(rewards.get("materials", 0)))
	TSProfile.time_skips += int(rewards.get("skips", 0))
	TSProfile.tier_skips += int(rewards.get("tier_skips", 0))
	TSProfile.pass_tickets += int(rewards.get("pass_tickets", 0))
	for booster: String in ["bomb", "swap", "rocks"]:
		if rewards.has(booster):
			TSProfile.add_boosters(booster, int(rewards[booster]))
	TSProfile.save()


## Reads the file once a run and calls `done` if it arrives. Quietly does
## nothing offline, or on a throwaway profile (tests and tools).
static func fetch(host: Node, done: Callable) -> void:
	if _fetched or not TSProfile.persist:
		return
	load_cache()
	var http := HTTPRequest.new()
	http.timeout = 8.0
	http.body_size_limit = 64 * 1024
	host.add_child(http)
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			return
		var text := body.get_string_from_utf8()
		if not take(text):
			return
		_fetched = true
		_cache_read = true
		var f := FileAccess.open(CACHE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(text)
		done.call())
	if http.request(URL) != OK:
		http.queue_free()


## Uses a file's messages and its settings (TSTunables), if it is an inbox
## file at all.
## The oldest version allowed to play ("1.3.4"), from the file's
## "min_version_android" and "min_version_ios"; empty for none. Older builds
## are asked to update (Home's Update Required card). Android builds before
## 1.3.4 can't read it, nor iOS builds up to 1.3.4.
static var min_version_android := ""
static var min_version_ios := ""
## Leaderboard names nobody may use, from the file's "blocked_names": a player
## under one is asked to choose another (TSProfile.verify_name). Moderation
## without a build; capitals and spaces don't count.
static var blocked_names: Array = []


## Whether this build must be updated before playing: on Android or iOS,
## against that platform's minimum, compared with this build's version (application/config/version, bumped with the
## export presets).
static func update_required() -> bool:
	load_cache()
	var least := min_version_android if OS.get_name() == "Android" else (min_version_ios if OS.get_name() == "iOS" else "")
	if least == "":
		return false
	return older(str(ProjectSettings.get_setting("application/config/version", "0")), least)


## "1.3.3" is older than "1.3.4" (and "1.3" than "1.3.1").
static func older(a: String, b: String) -> bool:
	var pa := a.split(".")
	var pb := b.split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y:
			return x < y
	return false


static func take(text: String) -> bool:
	var read: Variant = parse(text)
	if read == null:
		return false
	messages = read
	var data: Dictionary = TSAnalytics.parse_json(text)
	var name: String = data["settings_name"] if data.get("settings_name") is String else ""
	TSTunables.apply_remote(data.get("settings"), name)
	min_version_android = str(data.get("min_version_android", "")) if data.get("min_version_android") is String else ""
	min_version_ios = str(data.get("min_version_ios", "")) if data.get("min_version_ios") is String else ""
	var blocked: Variant = data.get("blocked_names", [])
	blocked_names = (blocked as Array).filter(func(n: Variant) -> bool: return n is String) if blocked is Array else []
	TSAnalytics.user_property("remote_settings", name if name != "" else "default")
	return true


## The last file read, once a run: its messages and settings.
static func load_cache() -> void:
	if _cache_read or not TSProfile.persist:
		return
	_cache_read = true
	if FileAccess.file_exists(CACHE_PATH):
		take(FileAccess.get_file_as_string(CACHE_PATH))
