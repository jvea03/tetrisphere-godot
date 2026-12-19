# Screenshots of a 2027 season: Home, the built camp, and the pass.
#   SEASON_DATE=2027-02-23 SEASON_THEME=lucky_clover SEASON_SCREEN=home \
#   OUT=/tmp SHOT=s5_home.png Godot --path . res://tests/season_capture.tscn
extends Control

var _screen := ""
var _scene: Node
var _glided := false
var _saved := false
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var date := OS.get_environment("SEASON_DATE")
	var theme := OS.get_environment("SEASON_THEME")
	_screen = OS.get_environment("SEASON_SCREEN")
	if date == "" or theme == "":
		push_error("SEASON_DATE and SEASON_THEME are required")
		get_tree().quit(1)
		return
	TSClock.offset = float(Time.get_unix_time_from_datetime_string(date + "T12:00:00")) - Time.get_unix_time_from_system()
	TSProfile.use_test_profile(40)
	var n := TSProfile.battle_pass_season_number()
	TSProfile.planet_season = n
	TSProfile.planet_theme = theme
	TSProfile.intro_seen = true
	TSProfile.tutorial_seen = true
	TSProfile.home_tutorial_seen = true
	TSProfile.daily_callout_seen = true
	TSProfile.camp_callout_seen = true
	TSProfile.collection_tutorial_seen = true
	TSProfile.club_intro_seen = true
	TSProfile.analytics_consent = "yes"
	TSProfile.coin_count = 50000
	TSProfile.battle_pass_xp = 400
	TSSales.roll()
	TSSales.mark_popup_shown()
	if _screen == "camp":
		for i in TSProfile.PART_COUNT:
			if TSProfile.is_camp(i):
				TSProfile.part_level[i] = TSProfile.part_max_level(i)
	var path := "res://scenes/battle_pass.tscn" if _screen == "pass" else "res://scenes/home.tscn"
	_scene = (load(path) as PackedScene).instantiate()
	if _scene is Control:
		(_scene as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_scene)


func _process(delta: float) -> void:
	_t += delta
	if _screen == "camp" and not _glided and _t > 1.0 and _scene != null:
		_glided = true
		var world: Node = _scene.get("_world") as Node
		if world != null and world.has_method("glide_to_part"):
			world.call("glide_to_part", TSProfile.CAMP_TENT)
	var delay := 3.0 if _screen == "camp" else 2.2
	if _saved or _t < delay:
		return
	_saved = true
	var folder := OS.get_environment("OUT")
	var shot := OS.get_environment("SHOT")
	if folder != "" and shot != "":
		var img := get_viewport().get_texture().get_image()
		img.save_png(folder.path_join(shot))
		print("saved ", folder.path_join(shot), " ", img.get_width(), "x", img.get_height())
	get_tree().quit()
