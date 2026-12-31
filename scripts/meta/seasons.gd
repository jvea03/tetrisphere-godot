class_name TSSeasons
extends RefCounted

## Season packs (res://seasons/, docs/seasons.md). One JSON file per season
## says when it starts and everything that season dresses: theme, planet,
## pass rewards, camp set, and the rest. A UTC instant belongs to the pack
## with the latest start that has already arrived; that pack ends when the
## next one starts, so a season can be longer or shorter than 28 days.
##
## A field a pack leaves out comes from default.json. Past the last pack,
## seasons stay on the 28-day grid but use a generic "horizon" pack: no
## premium critters and no 2026 trophy, so Camper, Santa and the rest are
## not offered again. default.json's "after_last" is "generic" for that.
## "cycle" is the old wrap, kept only if that key is removed.
##
## A pack's theme id is what Home, the camp, the voyage, the banner, the
## sleigh and the fireworks ask about (TSSeasons.look_for and the rest).
## Seasons 1-4 still resolve to the same rows the game shipped with.

const PACK_DIR := "res://seasons"
## Opened by path, not only by listing the folder, so an export that cannot
## list res:// still finds seasons 1-4. A new pack is picked up by the folder
## listing; add its filename here too if a release build ever misses it.
const FALLBACK_FILES := ["1.json", "2.json", "3.json", "4.json", "5.json", "6.json", "7.json", "8.json", "9.json", "10.json", "11.json", "12.json", "13.json", "14.json", "15.json", "16.json"]

static var _loaded := false
static var _default: Dictionary = {}
static var _files := {}          # id -> the file's raw JSON (the authored cycle)
static var _extra := {}          # id -> a pack add_pack inserted (tests)
static var _cache := {}          # season number -> resolved pack
static var _paid_season := {}    # critter index -> first season that pays it
static var _paid_ready := false
static var _critter_names := {}
static var _part_names := {}
static var _names_ready := false


## How many season files loaded (not the default, not a test pack).
static func authored_count() -> int:
	_ensure()
	return _files.size()


## The season a UTC instant (TSClock seconds) falls in, from 1.
static func number_at(unix: int) -> int:
	_ensure()
	var raws := _explicit_raws()
	if raws.is_empty():
		return _legacy_number(unix)
	raws.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _start_unix(a) < _start_unix(b))
	if unix < _start_unix(raws[0]):
		return int(raws[0]["id"])
	var chosen: Dictionary = raws[0]
	for raw in raws:
		if unix >= _start_unix(raw):
			chosen = raw
		else:
			break
	var last: Dictionary = raws[raws.size() - 1]
	if _start_unix(chosen) < _start_unix(last):
		return int(chosen["id"])
	@warning_ignore("integer_division")
	return int(last["id"]) + (unix - _start_unix(last)) / _span()


## When season `n` starts, UTC midnight, in unix seconds.
static func start_of(n: int) -> int:
	_ensure()
	if _files.is_empty() and _extra.is_empty():
		return _legacy_start(n)
	var raw := _explicit_raw(n)
	if not raw.is_empty():
		return _start_unix(raw)
	var last := _last_explicit()
	if not last.is_empty() and n > int(last["id"]):
		return _start_unix(last) + (n - int(last["id"])) * _span()
	return _legacy_start(n)


## When season `n` ends: the next pack's start, or `_span` later when nothing
## follows it. The end instant itself belongs to the next season.
static func end_of(n: int) -> int:
	_ensure()
	if _files.is_empty() and _extra.is_empty():
		return _legacy_end(n)
	var start := start_of(n)
	var next := -1
	for raw in _explicit_raws():
		var at := _start_unix(raw)
		if at > start and (next < 0 or at < next):
			next = at
	return next if next >= 0 else start + _span()


## Season `n` with every field filled in. Critters and parts are indexes, the
## way the pass has always stored them; the files name them.
static func pack(n: int) -> Dictionary:
	_ensure()
	n = maxi(n, 1)
	if _cache.has(n):
		return (_cache[n] as Dictionary).duplicate(true)
	var resolved: Dictionary
	if _files.is_empty() and _extra.is_empty():
		resolved = _legacy_pack(n)
	else:
		var raw := _explicit_raw(n)
		if raw.is_empty():
			if str(_default.get("after_last", "cycle")) == "generic":
				resolved = _generic_pack(n)
			else:
				var ids := _file_ids()
				raw = _files[int(ids[(n - 1) % ids.size()])]
				resolved = _resolve(raw, n)
		else:
			resolved = _resolve(raw, n)
	_cache[n] = resolved
	return resolved.duplicate(true)


## The reward row the pass already understands: theme, critter indexes, part
## indexes, and stickers when the season has any.
static func rewards_for(n: int) -> Dictionary:
	_ensure()
	if _files.is_empty() and _extra.is_empty():
		return _legacy_rewards(maxi(n, 1))
	return (pack(n)["rewards"] as Dictionary).duplicate(true)


## The banner path this season asks for. The caller still substitutes the
## generic banner when the file is not there (only Christmas has its own).
static func banner_for(n: int) -> String:
	_ensure()
	if _files.is_empty() and _extra.is_empty():
		return "res://icons/battle_pass_banner_%s.png" % str(_legacy_rewards(maxi(n, 1)).get("theme", "autumn"))
	return str(pack(n).get("banner", ""))


## The first season whose premium track pays critter `i`, or 0.
static func first_paid_season(critter: int) -> int:
	_ensure()
	if not _paid_ready:
		var built := {}
		if not (_files.is_empty() and _extra.is_empty()):
			for raw in _explicit_raws():
				var id := int(raw.get("id", 0))
				if id <= 0:
					continue
				for c in (rewards_for(id).get("paid_critters", {}) as Dictionary).values():
					var i := int(c)
					if not built.has(i) or id < int(built[i]):
						built[i] = id
		_paid_season = built
		_paid_ready = true
	return int(_paid_season.get(critter, 0))


## Tests: a season that is not a file yet. It takes part in the calendar
## (its start can make the previous season an uneven length) and supplies
## season `id`. It does not join the cycle used past the last authored file,
## so that cycle stays the shipped packs. `reload` drops it.
static func add_pack(raw: Dictionary) -> void:
	_ensure()
	var copy := raw.duplicate(true)
	var id := int(copy.get("id", 0))
	if id <= 0:
		push_error("TSSeasons: a pack needs an id")
		return
	copy["id"] = id
	_extra[id] = copy
	_cache.clear()
	_paid_ready = false


## Read the files again and drop any pack add_pack inserted.
static func reload() -> void:
	_extra.clear()
	_files.clear()
	_cache.clear()
	_paid_season.clear()
	_paid_ready = false
	_loaded = false
	_ensure()


# -- loading ----------------------------------------------------------------------

static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	_default = _read_json(PACK_DIR + "/default.json")
	if _default.is_empty():
		_default = _builtin_default()
	var names := {}
	for f in DirAccess.get_files_at(PACK_DIR):
		var name := str(f)
		if name.ends_with(".json") and name != "default.json":
			names[name] = true
	for f in FALLBACK_FILES:
		names[f] = true
	var ordered: Array = names.keys()
	ordered.sort()
	for name in ordered:
		var parsed := _read_json("%s/%s" % [PACK_DIR, name])
		if parsed.is_empty():
			continue
		var id := int(parsed.get("id", 0))
		if id <= 0 or not parsed.has("start"):
			push_error("TSSeasons: %s needs an id and a start date" % name)
			continue
		parsed["id"] = id
		_files[id] = parsed


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


static func _file_ids() -> Array:
	var ids: Array = _files.keys()
	ids.sort()
	return ids


static func _explicit_raw(n: int) -> Dictionary:
	if _extra.has(n):
		return _extra[n]
	return _files.get(n, {})


static func _explicit_raws() -> Array:
	var by_id := {}
	for id in _files:
		by_id[int(id)] = _files[id]
	for id in _extra:
		by_id[int(id)] = _extra[id]
	return by_id.values()


static func _last_explicit() -> Dictionary:
	var best: Dictionary = {}
	var at := -1
	for raw in _explicit_raws():
		var start := _start_unix(raw)
		if start >= at:
			at = start
			best = raw
	return best


static func _start_unix(raw: Dictionary) -> int:
	var s = raw.get("start", "")
	if typeof(s) == TYPE_STRING:
		return _unix(str(s))
	return int(s)


static func _unix(date: String) -> int:
	return int(Time.get_unix_time_from_datetime_string("%sT00:00:00" % date))


static func _span() -> int:
	return TSProfile.BATTLE_PASS_DAYS * 86400


# -- resolving a pack -------------------------------------------------------------

static func _resolve(raw: Dictionary, season_id: int) -> Dictionary:
	var theme := _text(raw, "theme", "autumn")
	var start := start_of(season_id)
	var start_date := ""
	var explicit := _explicit_raw(season_id)
	if not explicit.is_empty() and typeof(explicit.get("start", "")) == TYPE_STRING:
		start_date = str(explicit["start"])
	else:
		start_date = Time.get_date_string_from_unix_time(start)
	return {
		"id": season_id,
		"theme": theme,
		"start": start,
		"start_date": start_date,
		"planet": _text(raw, "planet", "New"),
		"background": _background(raw),
		"rewards": _rewards(raw, theme),
		"sites": _text(raw, "sites", "autumn"),
		"antics": _antics(raw),
		"hazard": _hazard(raw),
		"arrival": _arrival(raw),
		"music": _text(raw, "music", "default"),
		"teams": _teams(raw),
		"banner": _banner(raw),
		"title": _text(raw, "title", ""),
		"sky": _text(raw, "sky", ""),
		"icon": _text(raw, "icon", ""),
		"landmark": _text(raw, "landmark", ""),
		"events": _strings(raw["events"]) if raw.has("events") and raw["events"] is Array else [],
		"ui_tint": _ui_tint(raw),
		"banner_sky": _banner_sky(raw),
	}


static func _text(raw: Dictionary, key: String, fallback: String) -> String:
	if raw.has(key) and str(raw[key]) != "":
		return str(raw[key])
	if _default.has(key) and str(_default[key]) != "":
		return str(_default[key])
	return fallback


static func _background(raw: Dictionary) -> Dictionary:
	var base: Dictionary = _default.get("background", {}) if typeof(_default.get("background", {})) == TYPE_DICTIONARY else {}
	var over: Dictionary = raw["background"] if raw.has("background") and typeof(raw["background"]) == TYPE_DICTIONARY else {}
	return {
		"ground": _color(over["ground"] if over.has("ground") else base.get("ground", [0.9, 0.76, 0.46])),
		"tint": float(over["tint"] if over.has("tint") else base.get("tint", 0.6)),
		"leaves": _colors(over["leaves"] if over.has("leaves") else base.get("leaves", [])),
		"fall": str(over["fall"] if over.has("fall") else base.get("fall", "leaf")),
		"scatter": _strings(over["scatter"] if over.has("scatter") else base.get("scatter", [])),
	}


static func _rewards(raw: Dictionary, theme: String) -> Dictionary:
	var base: Dictionary = _default.get("rewards", {}) if typeof(_default.get("rewards", {})) == TYPE_DICTIONARY else {}
	var src: Dictionary = raw["rewards"] if raw.has("rewards") and typeof(raw["rewards"]) == TYPE_DICTIONARY else {}
	var out := {
		"theme": theme,
		"free_critters": _reward_map(src, base, "free_critters", "critter"),
		"paid_critters": _reward_map(src, base, "paid_critters", "critter"),
		"paid_parts": _reward_map(src, base, "paid_parts", "part"),
	}
	# The banner reads this ("Midnight Sparkle" under "Season 3"). A pack may
	# name it beside the theme or inside rewards; one with no name stays
	# unnamed, which is how a half-filled pack has always come back.
	var season_name := ""
	if raw.has("name") and str(raw["name"]) != "":
		season_name = str(raw["name"])
	elif src.has("name") and str(src["name"]) != "":
		season_name = str(src["name"])
	if season_name != "":
		out["name"] = season_name
	var free_s := _sticker_map_of(src, base, "free_stickers")
	var paid_s := _sticker_map_of(src, base, "paid_stickers")
	# Stickers are only on the seasons that have them. An empty map would make
	# this row differ from the one the pass has always returned.
	if not free_s.is_empty():
		out["free_stickers"] = free_s
	if not paid_s.is_empty():
		out["paid_stickers"] = paid_s
	return out


static func _reward_map(src: Dictionary, base: Dictionary, key: String, which: String) -> Dictionary:
	if src.has(key):
		return _tier_indexes(src[key], which)
	if base.has(key):
		return _tier_indexes(base[key], which)
	return {}


static func _sticker_map_of(src: Dictionary, base: Dictionary, key: String) -> Dictionary:
	if src.has(key):
		return _sticker_map(src[key])
	if base.has(key):
		return _sticker_map(base[key])
	return {}


static func _tier_indexes(src, which: String) -> Dictionary:
	var out := {}
	if typeof(src) != TYPE_DICTIONARY:
		return out
	for k in src:
		var idx := _critter_index(str(src[k])) if which == "critter" else _part_index(str(src[k]))
		if idx < 0:
			continue
		out[int(k)] = idx
	return out


static func _sticker_map(src) -> Dictionary:
	var out := {}
	if typeof(src) != TYPE_DICTIONARY:
		return out
	for k in src:
		out[int(k)] = str(src[k])
	return out


static func _hazard(raw: Dictionary) -> Dictionary:
	var base: Dictionary = _default.get("hazard", {}) if typeof(_default.get("hazard", {})) == TYPE_DICTIONARY else {}
	var over: Dictionary = raw["hazard"] if raw.has("hazard") and typeof(raw["hazard"]) == TYPE_DICTIONARY else {}
	return {
		"kind": _over(over, base, "kind", "asteroid"),
		"name": _over(over, base, "name", "an asteroid"),
		"hit": _over(over, base, "hit", "BONK! An asteroid hit the ship!"),
		"tail": _colors(over["tail"] if over.has("tail") else base.get("tail", [])),
		"burst": _colors(over["burst"] if over.has("burst") else base.get("burst", [])),
	}


static func _over(over: Dictionary, base: Dictionary, key: String, fallback: String) -> String:
	if over.has(key) and str(over[key]) != "":
		return str(over[key])
	if base.has(key) and str(base[key]) != "":
		return str(base[key])
	return fallback


static func _antics(raw: Dictionary) -> Array:
	if raw.has("antics") and raw["antics"] is Array and not (raw["antics"] as Array).is_empty():
		return _strings(raw["antics"])
	return _strings(_default.get("antics", []))


static func _arrival(raw: Dictionary) -> Array:
	if raw.has("arrival") and raw["arrival"] is Array and not (raw["arrival"] as Array).is_empty():
		return _strings(raw["arrival"])
	return _strings(_default.get("arrival", []))


static func _teams(raw: Dictionary) -> Dictionary:
	var src: Dictionary = raw["teams"] if raw.has("teams") and typeof(raw["teams"]) == TYPE_DICTIONARY else {}
	if not raw.has("teams"):
		src = _default.get("teams", {}) if typeof(_default.get("teams", {})) == TYPE_DICTIONARY else {}
	var out := {}
	for k in src:
		out[str(k)] = str(src[k])
	return out


static func _banner(raw: Dictionary) -> String:
	var rewards: Dictionary = raw["rewards"] if raw.has("rewards") and typeof(raw["rewards"]) == TYPE_DICTIONARY else {}
	if rewards.has("banner") and str(rewards["banner"]) != "":
		return str(rewards["banner"])
	if raw.has("banner") and str(raw["banner"]) != "":
		return str(raw["banner"])
	var base: Dictionary = _default.get("rewards", {}) if typeof(_default.get("rewards", {})) == TYPE_DICTIONARY else {}
	if base.has("banner") and str(base["banner"]) != "":
		return str(base["banner"])
	return str(_default.get("banner", "res://icons/battle_pass_banner.png"))


static func _names() -> void:
	if _names_ready:
		return
	_names_ready = true
	for i in TSProfile.CRITTERS.size():
		_critter_names[str(TSProfile.CRITTERS[i]["name"])] = i
	for i in TSProfile.PARTS.size():
		_part_names[str(TSProfile.PARTS[i]["name"])] = i


static func _critter_index(name: String) -> int:
	_names()
	if _critter_names.has(name):
		return int(_critter_names[name])
	if name.is_valid_int():
		return int(name)
	push_error("TSSeasons: no critter named \"%s\"" % name)
	return -1


static func _part_index(name: String) -> int:
	_names()
	if _part_names.has(name):
		return int(_part_names[name])
	if name.is_valid_int():
		return int(name)
	push_error("TSSeasons: no ship part named \"%s\"" % name)
	return -1


static func _color(v) -> Color:
	if v is Color:
		return v
	if v is Array and (v as Array).size() >= 3:
		var a: Array = v
		var alpha := 1.0
		if a.size() > 3:
			alpha = float(a[3])
		return Color(float(a[0]), float(a[1]), float(a[2]), alpha)
	return Color.WHITE


static func _colors(v) -> Array:
	var out: Array = []
	if v is Array:
		for c in v:
			out.append(_color(c))
	return out


static func _strings(v) -> Array:
	var out: Array = []
	if v is Array:
		for item in v:
			out.append(str(item))
	return out


# -- the old grid, if the packs cannot be read ------------------------------------

static func _legacy_starts() -> Array:
	var out: Array = []
	for d in TSProfile.BATTLE_PASS_CALENDAR:
		out.append(_unix(str(d)))
	return out


static func _legacy_number(now: int) -> int:
	var starts := _legacy_starts()
	if starts.is_empty():
		return 1
	var n := 1
	for i in starts.size():
		if now >= int(starts[i]):
			n = i + 1
	var last := int(starts[starts.size() - 1])
	if now >= last:
		@warning_ignore("integer_division")
		n = starts.size() + (now - last) / _span()
	return n


static func _legacy_start(n: int) -> int:
	var starts := _legacy_starts()
	if starts.is_empty():
		return 0
	return int(starts[0]) if n <= 1 else _legacy_end(n - 1)


static func _legacy_end(n: int) -> int:
	var starts := _legacy_starts()
	if starts.is_empty():
		return 0
	if n < starts.size():
		return int(starts[n])
	return int(starts[starts.size() - 1]) + (n - starts.size() + 1) * _span()


static func _legacy_rewards(n: int) -> Dictionary:
	var table := TSProfile.BATTLE_PASS_SEASON_REWARDS
	return (table[(n - 1) % table.size()] as Dictionary).duplicate(true)


static func _legacy_pack(n: int) -> Dictionary:
	var rewards := _legacy_rewards(n)
	var theme := str(rewards.get("theme", "autumn"))
	return {
		"id": n,
		"theme": theme,
		"start": _legacy_start(n),
		"start_date": Time.get_date_string_from_unix_time(_legacy_start(n)),
		"planet": "New",
		"background": _background({}),
		"rewards": rewards,
		"sites": theme,
		"antics": _antics({}),
		"hazard": _hazard({}),
		"arrival": _arrival({}),
		"music": "default",
		"teams": {},
		"banner": "res://icons/battle_pass_banner_%s.png" % theme,
	}


# -- what a theme id drives ------------------------------------------------------

## True when a pack uses this theme, or it is the generic season past the last pack.
static func has_theme(theme: String) -> bool:
	_ensure()
	if theme == "horizon":
		return true
	return not _raw_for_theme(theme).is_empty()


static func _raw_for_theme(theme: String) -> Dictionary:
	_ensure()
	for raw in _explicit_raws():
		if str(raw.get("theme", "")) == theme:
			return raw
	return {}


## Home's palette for a theme that is not one of the four hard-coded looks.
## Empty when the caller should keep TSShipScene.THEMES (seasons 1-4).
static func look_for(theme: String) -> Dictionary:
	if TSShipScene.THEMES.has(theme):
		return {}
	if theme == "horizon":
		return _background(_horizon_raw())
	var raw := _raw_for_theme(theme)
	if raw.is_empty():
		return {}
	return _background(raw)


## Which camp drawings this theme uses. A returning holiday points at a 2026
## set ("autumn", "christmas", "newyear") while its own theme id stays new.
static func sites_set(theme: String) -> String:
	var raw := _raw_for_theme(theme)
	if raw.is_empty():
		return "autumn" if theme == "horizon" else theme
	return _text(raw, "sites", theme)


static func sky_of(theme: String) -> String:
	var raw := _raw_for_theme(theme)
	return "" if raw.is_empty() else _text(raw, "sky", "")


static func wants_sleigh(theme: String) -> bool:
	return sky_of(theme) == "sleigh" or theme == "christmas"


static func wants_fireworks(theme: String) -> bool:
	return sky_of(theme) == "fireworks" or theme == "newyear"


## The season's own mini-game, "daily" (TSDailyGame) or "bonus" (TSBonusGame):
## its file's "games". "" when it names none.
static func game_for(theme: String, which: String) -> String:
	var games = _raw_for_theme(theme).get("games")
	return str((games as Dictionary).get(which, "")) if games is Dictionary else ""


static func antic_names(theme: String) -> Array:
	var raw := _raw_for_theme(theme)
	if raw.is_empty() or not (raw.get("antics") is Array):
		return []
	return _strings(raw["antics"])


static func events_for(theme: String) -> Array:
	var raw := _raw_for_theme(theme)
	if raw.is_empty() or not (raw.get("events") is Array):
		return []
	return _strings(raw["events"])


static func title_for(theme: String) -> String:
	if theme == "horizon":
		return "Open Sky"
	var raw := _raw_for_theme(theme)
	return "" if raw.is_empty() else _text(raw, "title", "")


static func tint_for(theme: String) -> Color:
	var raw := _raw_for_theme(theme)
	if raw.is_empty() or not (raw.get("tint") is Array):
		return Color(0, 0, 0, 0)
	return _color(raw["tint"])


static func icon_for(theme: String) -> String:
	var raw := _raw_for_theme(theme)
	return "" if raw.is_empty() else _text(raw, "icon", "")


static func landmark_for(theme: String) -> String:
	var raw := _raw_for_theme(theme)
	return "" if raw.is_empty() else _text(raw, "landmark", "")


static func planet_for(theme: String) -> String:
	var raw := _raw_for_theme(theme)
	return "" if raw.is_empty() else _text(raw, "planet", "")


static func hazard_for(theme: String) -> Dictionary:
	var raw := _raw_for_theme(theme)
	if raw.is_empty() or not (raw.get("hazard") is Dictionary):
		return {}
	return _hazard(raw)


static func music_key(theme: String) -> String:
	var raw := _raw_for_theme(theme)
	return theme if raw.is_empty() else _text(raw, "music", "default")


static func sticker_ids(theme: String) -> Array:
	var raw := _raw_for_theme(theme)
	if raw.is_empty():
		return []
	var rewards: Dictionary = raw["rewards"] if raw.get("rewards") is Dictionary else {}
	var out: Array = []
	for key in ["free_stickers", "paid_stickers"]:
		var m: Variant = rewards.get(key, {})
		if m is Dictionary:
			for v in (m as Dictionary).values():
				out.append(str(v))
	return out


## Sky colours and the critter line-up for a drawn banner.
static func banner_look(theme: String) -> Dictionary:
	var raw := _raw_for_theme(theme)
	var sky := _banner_sky(raw)
	var critters: Array = []
	if not raw.is_empty():
		var rewards := _rewards(raw, str(raw.get("theme", theme)))
		for key in ["free_critters", "paid_critters"]:
			for c in (rewards.get(key, {}) as Dictionary).values():
				critters.append(int(c))
		var trophy := int(TSProfile.SEASON_CRITTERS.get(theme, -1))
		if trophy >= 0 and not critters.has(trophy):
			critters.append(trophy)
	sky["critters"] = critters
	return sky


static func _ui_tint(raw: Dictionary) -> Color:
	if raw.get("tint") is Array:
		return _color(raw["tint"])
	return Color(0, 0, 0, 0)


static func _banner_sky(raw: Dictionary) -> Dictionary:
	var src: Dictionary = raw["banner_sky"] if raw.get("banner_sky") is Dictionary else {}
	return {
		"top": _color(src.get("top", [0.2, 0.25, 0.45])),
		"low": _color(src.get("low", [0.65, 0.75, 0.9])),
	}


## The season after the last pack: a meadow that is not Harvest Feast, and
## a pass with no critters, so the 2026 premium critters are not offered again.
static func _horizon_raw() -> Dictionary:
	return {
		"theme": "horizon",
		"name": "New Horizons",
		"title": "Open Sky",
		"planet": "Horizon",
		"sites": "autumn",
		"background": {
			"ground": [0.72, 0.82, 0.78], "tint": 0.45,
			"leaves": [[0.55, 0.75, 0.62], [0.75, 0.82, 0.7], [0.45, 0.66, 0.58], [0.86, 0.9, 0.84]],
			"fall": "leaf",
			"scatter": ["crater", "pebble", "pebble", "sprout"],
		},
		"rewards": {},
		"arrival": ["trees", "leaves"],
		"music": "default",
	}


static func _generic_pack(n: int) -> Dictionary:
	return _resolve(_horizon_raw(), n)


## Used only when default.json itself cannot be read. Kept in step with that
## file: a forgotten field must still land somewhere safe.
static func _builtin_default() -> Dictionary:
	return {
		"theme": "autumn",
		"planet": "New",
		"background": {
			"ground": [0.9, 0.76, 0.46], "tint": 0.6,
			"leaves": [[1.0, 0.56, 0.22], [0.94, 0.36, 0.26], [1.0, 0.78, 0.3], [0.86, 0.46, 0.2]],
			"fall": "leaf",
			"scatter": ["crater", "pebble", "leaves", "leaves", "pumpkin", "pebble"],
		},
		"rewards": {"banner": "res://icons/battle_pass_banner.png"},
		"sites": "autumn",
		"antics": ["flip", "sneeze", "spin", "trip", "wave", "doze", "jelly", "hiccup", "moonwalk", "puff"],
		"hazard": {
			"kind": "asteroid", "name": "an asteroid", "hit": "BONK! An asteroid hit the ship!",
			"tail": [[1.0, 0.55, 0.3], [1.0, 0.78, 0.4]],
			"burst": [[1.0, 0.7, 0.4], [0.72, 0.66, 0.68]],
		},
		"arrival": ["trees", "leaves"],
		"music": "default",
		"teams": {},
		"banner": "res://icons/battle_pass_banner.png",
	}
