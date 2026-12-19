class_name TSClock
extends RefCounted

## The game's clock: the device's own, corrected by the network's time once
## that has been read (sync, at launch). Builds, the mine, chests, daily
## rewards, streaks, sales and seasons all read the time here, so turning the
## phone's clock forward or back doesn't move them while the player is online.
## Offline, it is the device's clock, but never earlier than a time the network
## has already confirmed (floor_now, kept in the save).
##
## Nothing that can't be undone goes by a clock that may be wrong: a new season
## (TSProfile.battle_pass_season_number), a Snowball Fight's end and the boards'
## prizes wait for sure(). Once the time is confirmed, TSProfile.mend_clock puts
## right any timer or date a wrong clock left in the future.

const SYNC_URL := "https://www.google.com/generate_204"   # tiny, fast, and its reply carries the time
## Asked if the first fails: a clock months out makes every https certificate
## look expired, so only a plain request can put it right. It carries nothing.
const SYNC_URL_PLAIN := "http://connectivitycheck.gstatic.com/generate_204"
const TRUST := 120.0     # a device clock within two minutes of the network's is left alone
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

static var offset := 0.0     # network time minus device time, in seconds
## Previewing a date in the editor (Project Settings > tetrisphere/preview_date,
## e.g. "2026-12-08" for the Christmas season): the clock runs that far ahead,
## and the profile saves to its own file so the real save is left alone. Only
## in the editor with a window -- never in a release build or a headless test.
static var preview_shift := 0.0
static var _preview_checked := false
static var synced := false   # the network's time has been read since launch, or since the game last came back
static var checked := false  # a first answer has come, or failed to (the loading screen waits a moment for it)
static var strict := false   # tests: the floor and sure() as in a real game, on a throwaway profile
## The last time the network confirmed (0 never), and the game's own ticks then:
## those can't be wound, though they may stop while the phone sleeps.
static var _confirmed := 0.0
static var _confirmed_ticks := 0


## Seconds since 1970, UTC.
static func now() -> float:
	apply_preview()
	var t := Time.get_unix_time_from_system() + offset
	if _real():
		t = maxf(t, floor_now())
	return t + preview_shift


## Not a test or a capture, which set `offset` to the day they want.
static func _real() -> bool:
	return strict or TSProfile.persist


## Whether the time can be trusted for what can't be undone.
static func sure() -> bool:
	return synced or not _real() or preview_shift != 0.0


## The earliest it can be now: the last confirmed time, plus what the game has
## run since. 0 if none was ever confirmed. Kept in the save (TSProfile).
static func floor_now() -> float:
	return 0.0 if _confirmed <= 0.0 else _confirmed + (Time.get_ticks_msec() - _confirmed_ticks) / 1000.0


## The save's confirmed time, at launch (unless the network has answered already).
static func restore_floor(at: float) -> void:
	if not synced and at > 0.0:
		_confirmed = at
		_confirmed_ticks = Time.get_ticks_msec()


## The game is back from the background: the phone's clock may have been changed
## meanwhile, so it isn't sure again until the network answers.
static func resumed() -> void:
	synced = false


## Reads the preview date once (see preview_shift). True while previewing.
static func apply_preview() -> bool:
	if not _preview_checked:
		_preview_checked = true
		var date := str(ProjectSettings.get_setting("tetrisphere/preview_date", ""))
		if date != "" and OS.has_feature("editor") and DisplayServer.get_name() != "headless":
			var at := Time.get_unix_time_from_datetime_string(date + "T12:00:00")
			if at > 0:
				preview_shift = float(at) - Time.get_unix_time_from_system()
				print("[TSClock] previewing ", date, " -- saves go to ", TSProfile.PREVIEW_SAVE_PATH)
	return preview_shift != 0.0


## The local time now as unix seconds (for local dates and midnights).
static func local_unix() -> int:
	return int(now()) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60


## Today's local date, "2026-10-05".
static func date_string() -> String:
	return Time.get_date_string_from_unix_time(local_unix())


## Today's date in UTC, "2026-10-05": the shared leaderboards' day, the same
## for every player wherever they are.
static func utc_date_string() -> String:
	return Time.get_date_string_from_unix_time(int(now()))


## The local date and time, as Time.get_datetime_dict_from_system() gives it.
static func datetime_dict() -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(local_unix())


## Asks the network for the time (one small request, no player data) and
## corrects the clock if the device's is off by more than TRUST. Quietly
## does nothing offline. `done`, if given, runs once the request has finished
## either way (offline too), so a caller can re-read the time afterwards.
static func sync(host: Node, done := Callable(), url := SYNC_URL) -> void:
	var asked := Time.get_unix_time_from_system()
	var http := HTTPRequest.new()
	http.timeout = 6.0
	host.add_child(http)
	http.request_completed.connect(func(result: int, _code: int, headers: PackedStringArray, _body: PackedByteArray) -> void:
		http.queue_free()
		var read := result == HTTPRequest.RESULT_SUCCESS and read_headers(headers, asked)
		if not read and url == SYNC_URL:
			sync(host, done, SYNC_URL_PLAIN)
			return
		checked = true
		if done.is_valid():
			done.call())
	if http.request(url, PackedStringArray(), HTTPClient.METHOD_HEAD) != OK:
		http.queue_free()
		checked = true
		if done.is_valid():
			done.call()


## Takes the time from a reply's Date header, to a request sent at `asked` (the
## device's clock). False if it has none, or the phone slept in between: the
## reply's time is old by then.
static func read_headers(headers: PackedStringArray, asked: float) -> bool:
	if absf(Time.get_unix_time_from_system() - asked) > 20.0:
		return false
	for h in headers:
		if h.to_lower().begins_with("date:"):
			var t := parse_http_date(h.substr(5).strip_edges())
			if t > 0:
				apply_network_time(float(t))
				return true
	return false


static func apply_network_time(network: float) -> void:
	var off := network - Time.get_unix_time_from_system()
	offset = off if absf(off) > TRUST else 0.0
	_confirmed = network
	_confirmed_ticks = Time.get_ticks_msec()
	synced = true
	if _real() and TSProfile._loaded:
		TSProfile.mend_clock()


## An HTTP date ("Mon, 05 Oct 2026 10:00:00 GMT") as unix seconds; 0 if it
## doesn't read.
static func parse_http_date(s: String) -> int:
	var parts := s.split(" ", false)
	if parts.size() < 5:
		return 0
	var month := MONTHS.find(parts[2]) + 1
	var hms := parts[4].split(":")
	if month <= 0 or hms.size() != 3 or not parts[1].is_valid_int() or not parts[3].is_valid_int():
		return 0
	return int(Time.get_unix_time_from_datetime_dict({
		"year": int(parts[3]), "month": month, "day": int(parts[1]),
		"hour": int(hms[0]), "minute": int(hms[1]), "second": int(hms[2]),
	}))
