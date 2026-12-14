# Invite a friend (TSProfile.INVITE_*, TSInbox.invite_gifts, Online's invite
# section): codes are tidied and checked; a friend counts at level 10; each
# of the five tiers comes to the Inbox once its friends are in, and pays once;
# entering a code gives the welcome gift, only for a new player (before level
# 10, in their first week) and only once; the phone is known by a hash.
# Run with:
#   Godot.exe --headless --path . res://tests/invite_test.tscn
extends Node
var _f := 0
func _check(l: String, c: bool) -> void:
	print(("PASS  " if c else "FAIL  ") + l)
	if not c: _f += 1


func _ids() -> Array:
	return TSInbox.invite_gifts().map(func(m: Dictionary) -> String: return m["id"]).filter(func(id: String) -> bool: return not TSProfile.inbox_done.has(id))


func _ready() -> void:
	TSProfile.use_test_profile(30)
	TSProfile.inbox_done = {}
	var OnlineScript: GDScript = load("res://scripts/meta/online.gd")
	_check("a typed code is tidied: capitals, spaces and dashes don't matter",
		OnlineScript.clean_invite_code("egg 4me") == "EGG4ME" and OnlineScript.clean_invite_code("EG-G4M-E") == "EGG4ME")
	_check("a code too short, or with a letter codes never use, is refused",
		OnlineScript.clean_invite_code("EGG4M") == "" and OnlineScript.clean_invite_code("EGG1ME") == "" and OnlineScript.clean_invite_code("EGGOME") == "")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var made: String = OnlineScript.make_invite_code(rng)
	_check("a made code is one a player can type back", OnlineScript.clean_invite_code(made) == made)
	_check("five tiers, each needing more friends and paying more coins", TSProfile.INVITE_TIERS.size() == 5 and _rising())

	TSProfile.invite_friends = [{"name": "A", "level": 9}, {"name": "B", "level": 6}]
	_check("a friend at level 9 doesn't count yet; nothing in the Inbox", TSProfile.invite_friends_done() == 0 and _ids().is_empty())
	TSProfile.invite_friends = [{"name": "A", "level": 10}, {"name": "B", "level": 6}]
	_check("at level 10 they count, and the first reward waits in the Inbox", TSProfile.invite_friends_done() == 1 and _ids() == ["invite-tier-1"]
		and TSInbox.active().any(func(m: Dictionary) -> bool: return m["id"] == "invite-tier-1"))
	var coins := TSProfile.coin_count
	var tier1: Dictionary = TSInbox.invite_gifts()[0]
	TSInbox.claim(tier1)
	TSInbox.claim(tier1)
	_check("collected, it pays once and leaves the Inbox", TSProfile.coin_count == coins + int(TSProfile.INVITE_TIERS[0]["rewards"]["coins"]) and _ids().is_empty())
	var rows: Array = []
	for k in 7:
		rows.append({"name": "F%d" % k, "level": 10})
	TSProfile.invite_friends = rows
	_check("seven friends at level 10: tiers 2 to 5 wait, and no sixth", _ids().size() == 4 and _ids().has("invite-tier-5") and not _ids().has("invite-tier-6"))
	var bombs := TSProfile.bomb_count
	for m: Dictionary in TSInbox.invite_gifts():
		TSInbox.claim(m)
	_check("all collected: boosters and coins paid, nothing left", _ids().is_empty() and TSProfile.bomb_count > bombs)

	TSProfile.invited_by = ""
	TSProfile.last_level = 9
	TSProfile.first_play_date = TSClock.date_string()
	_check("a new player (first played today) before level 10 with no code yet may enter one", TSProfile.can_enter_invite_code())
	TSProfile.first_play_date = Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(TSClock.date_string()) - 6 * 86400)
	_check("still on their sixth day", TSProfile.can_enter_invite_code())
	TSProfile.first_play_date = Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(TSClock.date_string()) - 7 * 86400)
	_check("not from their eighth day (a week on)", not TSProfile.can_enter_invite_code())
	TSProfile.first_play_date = ""
	_check("nor a save from before first-play dates were kept", not TSProfile.can_enter_invite_code())
	TSProfile.first_play_date = TSClock.date_string()
	var key: String = OnlineScript.device_key()
	_check("the phone is known by a hash of its id, the same every time, never the id", key.length() == 64 and key == OnlineScript.device_key() and not key.contains(OS.get_unique_id()))
	TSProfile.last_level = 10
	_check("not at level 10", not TSProfile.can_enter_invite_code())
	TSProfile.last_level = 4
	TSProfile.invited_by = "someone"
	_check("nor once one is entered; then the welcome gift waits", not TSProfile.can_enter_invite_code() and _ids().has("invite-welcome"))
	coins = TSProfile.coin_count
	for m: Dictionary in TSInbox.invite_gifts():
		if m["id"] == "invite-welcome":
			TSInbox.claim(m)
	_check("the welcome gift pays once", TSProfile.coin_count == coins + int(TSProfile.INVITE_WELCOME["coins"]) and not _ids().has("invite-welcome"))
	_check("offline (a test profile), nothing is sent", not Online.enabled())
	await _test_reply_after_close()
	print("invite_test: %d failure(s)" % _f)
	get_tree().quit(1 if _f > 0 else 0)


## The friends-list reply used to call is_inside_tree() on Home. That reply is
## deferred, so Home may already be gone (Play was tapped). In a Godot 4.7.1
## release export that call SIGSEGVs. The callback captures the screen and
## asks Online.still_open, which rejects a freed node without touching it.
func _test_reply_after_close() -> void:
	var screen := Node.new()
	add_child(screen)
	# A dictionary, not a bool: a lambda's assignment to a captured local stays inside it.
	var state := {"refreshed": false}
	var on_reply := func(ok: bool) -> void:
		if ok and Online.still_open(screen):
			state["refreshed"] = true
	on_reply.call(true)
	_check("a screen still open gets the friends-list refresh", state["refreshed"])
	state["refreshed"] = false
	on_reply.call(false)
	_check("a failed reply does not refresh", not state["refreshed"])
	screen.queue_free()
	await get_tree().process_frame
	on_reply.call(true)
	_check("a screen freed before the reply is left alone", not state["refreshed"])
	_check("null is not an open screen", not Online.still_open(null))
	var parked := Node.new()
	_check("a node that has not joined the tree is not open", not Online.still_open(parked))
	add_child(parked)
	_check("a node in the tree is open", Online.still_open(parked))
	parked.queue_free()
	await get_tree().process_frame


func _rising() -> bool:
	for i in range(1, TSProfile.INVITE_TIERS.size()):
		var a: Dictionary = TSProfile.INVITE_TIERS[i - 1]
		var b: Dictionary = TSProfile.INVITE_TIERS[i]
		if int(b["friends"]) <= int(a["friends"]) or int(b["rewards"]["coins"]) <= int(a["rewards"]["coins"]):
			return false
	return true
