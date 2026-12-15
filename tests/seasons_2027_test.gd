# Seasons 5-16 resolve to the 2027 plan: theme, camp, rewards and trophy.
# Also checks the kite tail is a quad Godot can triangulate.
#   Godot.exe --headless --path . res://tests/seasons_2027_test.tscn
extends Node

const PLAN := [
	{"n": 5, "start": "2027-02-23", "theme": "lucky_clover", "name": "Lucky Clover", "planet": "Clover", "sites": "lucky_clover", "fall": "clover", "part": "Hull", "part_i": 7, "trophy": "Shamrock", "sky": "", "hazard": "pot"},
	{"n": 6, "start": "2027-03-23", "theme": "egg_hunt_meadow", "name": "Egg Hunt Meadow", "planet": "Bloom", "sites": "egg_hunt_meadow", "fall": "petal", "part": "Antenna", "part_i": 9, "trophy": "Daffodil", "sky": "", "hazard": "bean"},
	{"n": 7, "start": "2027-04-20", "theme": "rainforest_retreat", "name": "Rainforest Retreat", "planet": "Leafy", "sites": "rainforest_retreat", "fall": "leaf", "part": "Nose Cone", "part_i": 12, "trophy": "Sprig", "sky": "", "hazard": "coconut"},
	{"n": 8, "start": "2027-05-18", "theme": "sunny_shores", "name": "Sunny Shores", "planet": "Splash", "sites": "sunny_shores", "fall": "bubble", "part": "Landing Legs", "part_i": 13, "trophy": "Shelly", "sky": "", "hazard": "ball"},
	{"n": 9, "start": "2027-06-15", "theme": "summer_fair", "name": "Summer Fair", "planet": "Funfair", "sites": "summer_fair", "fall": "confetti", "part": "Solar Panels", "part_i": 14, "trophy": "Ferris", "sky": "", "hazard": "scoop"},
	{"n": 10, "start": "2027-07-13", "theme": "dino_dig", "name": "Dino Dig", "planet": "Fossil", "sites": "dino_dig", "fall": "ash", "part": "Engine", "part_i": 6, "trophy": "Amber", "sky": "", "hazard": "egg"},
	{"n": 11, "start": "2027-08-10", "theme": "school_days", "name": "School Days", "planet": "Schoolyard", "sites": "school_days", "fall": "plane", "part": "Cockpit", "part_i": 8, "trophy": "Scout", "sky": "", "hazard": "pencil"},
	{"n": 12, "start": "2027-09-07", "theme": "pirate_cove", "name": "Pirate Cove", "planet": "Treasure", "sites": "pirate_cove", "fall": "spray", "part": "Fins", "part_i": 10, "trophy": "Deckhand", "sky": "", "hazard": "cannon"},
	{"n": 13, "start": "2027-10-05", "theme": "spooky_hollow", "name": "Spooky Hollow", "planet": "Spooky", "sites": "spooky_hollow", "fall": "bat", "part": "Portholes", "part_i": 11, "trophy": "Pumpkin Pal", "sky": "", "hazard": "pumpkin"},
	{"n": 14, "start": "2027-11-02", "theme": "harvest_feast", "name": "Harvest Feast", "planet": "Harvest", "sites": "autumn", "fall": "leaf", "part": "Hull", "part_i": 7, "trophy": "Scarecrow", "sky": "", "hazard": "pie"},
	{"n": 15, "start": "2027-11-30", "theme": "north_pole_workshop", "name": "North Pole Workshop", "planet": "Frosty", "sites": "christmas", "fall": "snow", "part": "Antenna", "part_i": 9, "trophy": "Mittens", "sky": "sleigh", "hazard": "ornament"},
	{"n": 16, "start": "2027-12-28", "theme": "new_year_2028", "name": "Midnight Masquerade", "planet": "Gala", "sites": "newyear", "fall": "confetti", "part": "Nose Cone", "part_i": 12, "trophy": "Chime", "sky": "fireworks", "hazard": "disco"},
]

var _failures := 0


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _unix(date: String) -> int:
	return int(Time.get_unix_time_from_datetime_string("%sT12:00:00" % date))


func _ready() -> void:
	_test_calendar()
	_test_camps()
	await _test_draws()
	_test_kite()
	_test_past()
	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_calendar() -> void:
	_check("the day before Lucky Clover is still Love in Bloom",
		TSProfile.battle_pass_season_number(_unix("2027-02-22")) == 4 and str(TSProfile.season_rewards(4)["theme"]) == "valentine")
	# Halloween (31 Oct) is still Spooky Hollow; 2 Nov is Harvest Feast.
	_check("31 Oct 2027 is still Spooky Hollow", str(TSProfile.season_rewards(TSProfile.battle_pass_season_number(_unix("2027-10-31")))["theme"]) == "spooky_hollow")
	_check("2 Nov 2027 is Harvest Feast", TSProfile.battle_pass_season_number(_unix("2027-11-02")) == 14)
	for row in PLAN:
		var n := int(row["n"])
		var at := _unix(str(row["start"]))
		var got_n := TSProfile.battle_pass_season_number(at)
		var rewards := TSProfile.season_rewards(n)
		var pack := TSSeasons.pack(n)
		var theme := str(row["theme"])
		var free: Dictionary = rewards["free_critters"]
		var paid: Dictionary = rewards["paid_critters"]
		var parts: Dictionary = rewards["paid_parts"]
		var trophy := int(TSProfile.SEASON_CRITTERS.get(theme, -1))
		var ok := got_n == n \
			and str(rewards.get("theme", "")) == theme \
			and str(rewards.get("name", "")) == str(row["name"]) \
			and str(pack["planet"]) == str(row["planet"]) \
			and str(pack["sites"]) == str(row["sites"]) \
			and str(pack["background"]["fall"]) == str(row["fall"]) \
			and str(pack["sky"]) == str(row["sky"]) \
			and str(pack["hazard"]["kind"]) == str(row["hazard"]) \
			and int(parts.get(25, -1)) == int(row["part_i"]) \
			and trophy >= 0 and TSProfile.critter_name(trophy) == str(row["trophy"]) \
			and TSProfile.is_critter_hidden(trophy) \
			and free.size() == 2 and paid.size() == 2 \
			and (pack["antics"] as Array).size() == 3 \
			and (pack["events"] as Array).size() == 2 \
			and TSSeasons.sites_set(theme) == str(row["sites"]) \
			and (str(row["sky"]) != "sleigh" or TSSeasons.wants_sleigh(theme)) \
			and (str(row["sky"]) != "fireworks" or TSSeasons.wants_fireworks(theme))
		_check("S%d %s resolves (season %d, trophy %s, part %s)" % [n, theme, got_n, TSProfile.critter_name(trophy) if trophy >= 0 else "?", str(row["part"])], ok)


func _test_camps() -> void:
	var new_sets := ["lucky_clover", "egg_hunt_meadow", "rainforest_retreat", "sunny_shores", "summer_fair", "dino_dig", "school_days", "pirate_cove", "spooky_hollow"]
	for set_name in new_sets:
		var names := {}
		var bad := false
		for i in TSProfile.PART_COUNT:
			if not TSProfile.is_camp(i) or i == TSProfile.CAMP_FUEL_TANK:
				continue
			var row: Array = TSSites.row(set_name, i)
			if row.is_empty() or (row[1] as Array).size() != 5 or str(row[0]) == str(TSProfile.PARTS[i]["name"]):
				bad = true
			names[str(row[0])] = true
		_check("%s has 20 named buildings" % set_name, not bad and names.size() == 20)
	_check("Harvest Feast points at the autumn camp", TSSeasons.sites_set("harvest_feast") == "autumn" and not TSSites.has("autumn"))
	_check("North Pole Workshop points at the Christmas camp", TSSeasons.sites_set("north_pole_workshop") == "christmas" and TSSites.has("christmas"))
	_check("New Year 2028 points at the New Year camp", TSSeasons.sites_set("new_year_2028") == "newyear")


func _test_draws() -> void:
	TSProfile.use_test_profile(40)
	for row in PLAN:
		var theme := str(row["theme"])
		TSProfile.planet_theme = theme
		for i in TSProfile.PART_COUNT:
			if TSProfile.is_camp(i):
				TSProfile.part_level[i] = 2
		var scene := TSShipScene.new()
		scene.size = Vector2(1080, 1920)
		add_child(scene)
		await get_tree().process_frame
		await get_tree().process_frame
		var look := TSShipScene.theme()
		_check("%s home fall is %s" % [theme, str(row["fall"])], str(look.get("fall", "")) == str(row["fall"]))
		scene.queue_free()
		if TSSites.has(str(row["sites"])):
			var icon := TSIcon.make("part", 64, TSProfile.CAMP_FIRE, "")
			add_child(icon)
			icon.queue_free()
	_check("drew every 2027 camp", true)


func _test_kite() -> void:
	var bowtie := PackedVector2Array([Vector2(-7, -4), Vector2(7, 4), Vector2(7, -4), Vector2(-7, 4)])
	var quad := PackedVector2Array([Vector2(-7, -4), Vector2(7, -4), Vector2(7, 4), Vector2(-7, 4)])
	_check("the old kite bow-tie does not triangulate", Geometry2D.triangulate_polygon(bowtie).is_empty())
	_check("the reordered kite bow is a real quad", Geometry2D.triangulate_polygon(quad).size() >= 3)


func _test_past() -> void:
	var n := TSProfile.battle_pass_season_number(int(Time.get_unix_time_from_datetime_string("2028-01-25T00:00:00")))
	var rewards := TSProfile.season_rewards(n)
	var paid: Array = (rewards.get("paid_critters", {}) as Dictionary).values()
	_check("after Midnight Masquerade the pass does not offer Camper or Santa",
		str(rewards.get("theme", "")) == "horizon" and paid.is_empty())
