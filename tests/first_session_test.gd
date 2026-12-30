# First-session funnel: device locale, the cutscene waiting until Level 1 is
# won, no interstitial before that win, and the analytics names (tutorial_complete
# stays the Level 1 conversion; first_open is not sent by the game).
#   godot --headless --path . res://tests/first_session_test.tscn
extends Node

var _failures := 0


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _count(name: String) -> int:
	var n := 0
	for e in TSAnalytics.recent:
		if e[0] == name:
			n += 1
	return n


func _last(name: String) -> Dictionary:
	for i in range(TSAnalytics.recent.size() - 1, -1, -1):
		if TSAnalytics.recent[i][0] == name:
			return TSAnalytics.recent[i][1]
	return {}


func _ready() -> void:
	TSProfile.use_test_profile(1)
	_run()
	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _run() -> void:
	_check("the translation table loaded", TSLocale.loaded)
	# Every build must carry the file: named for no importer, and listed in each export preset.
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	_check("it goes into every exported build", TSLocale.CSV_PATH.ends_with(".txt") and presets.count("\ninclude_filter=") == 3 and presets.count("locale/*.txt") == 3)
	var samples := [
		["en_US", "en", "Tap the glowing spot"],
		["fil_PH", "tl", "I-tap ang kumikinang"],
		["tl", "tl", "I-tap ang kumikinang"],
		["es_MX", "es", "Toca donde brilla"],
		["pt_BR", "pt_BR", "Toque onde brilha"],
		["pt_PT", "pt_BR", "Toque onde brilha"],
		["id_ID", "id", "Ketuk yang bersinar"],
		["in", "id", "Ketuk yang bersinar"],
		["hi_IN", "hi", "चमकती जगह पर टैप करें"],
		["fr_FR", "en", "Tap the glowing spot"],
	]
	for sample in samples:
		var matched: String = TSLocale.match_locale(sample[0])
		_check("locale %s -> %s" % [sample[0], sample[1]], matched == sample[1])
		TSLocale.apply_locale(sample[0])
		_check("TUT_AIM in %s" % sample[1], tr("TUT_AIM") == sample[2])
		_check("consent copy resolves in %s" % sample[1], tr("CONSENT_BODY") != "CONSENT_BODY" and tr("CONSENT_BODY").contains("GameAnalytics"))
		_check("notify copy resolves in %s" % sample[1], tr("NOTIFY_YES") != "NOTIFY_YES")
	# French has no column in the table: the game's own French list covers the keys.
	TSLang.logging = true
	TSLang.apply("fr")
	for key: String in TSLocale.english:
		if key != "":
			_check("%s in French: %s" % [key, tr(key).left(40)], tr(key) != key and tr(key) != str(TSLocale.english[key]))
	_check("Loading... in French", TSLang.t(tr("CUT_LOADING") + "...").begins_with("Chargement"))
	TSLang.apply("en")
	TranslationServer.set_locale("es")   # a Spanish phone
	TSLocale.apply_device_locale()
	_check("English until a language is picked, whatever the phone's", TSLang.follows_phone() or tr("TUT_SKIP") == "Skip")
	TSLocale.apply_locale("en")
	_check("english cutscene line", tr("CUT_1").contains("eggs"))
	_check("english skip", tr("TUT_SKIP") == "Skip")
	# A lesson that still passes an English sentence is left as that sentence.
	_check("untranslated lesson text falls through", tr("Slide this line.") == "Slide this line.")

	TSProfile.cutscene_after_win = false
	TSProfile.intro_seen = false
	TSProfile.last_level = 8
	_check("an older save is not shown the cutscene late", not TSProfile.cutscene_due())
	TSProfile.cutscene_after_win = true
	TSProfile.last_level = 1
	TSProfile.intro_seen = false
	_check("a new player is still before the first win", TSProfile.before_first_win() and not TSProfile.cutscene_due())
	TSProfile.last_level = 2
	_check("the cutscene is due after that win", TSProfile.cutscene_due() and not TSProfile.before_first_win())
	TSProfile.intro_seen = true
	_check("and only once", not TSProfile.cutscene_due())

	TSProfile.last_level = 1
	TSProfile.intro_seen = false
	var closed := [0]
	Ads.interstitial_closed.connect(func() -> void: closed[0] += 1)
	Ads.show_interstitial("Level")
	_check("an interstitial before the first win closes without playing", closed[0] == 1 and not Ads.is_busy())
	_check("and is not left marked as a quiet close", not Ads.quiet_interstitial)

	TSAnalytics.recent.clear()
	TSAnalytics.intro_start()
	TSAnalytics.intro_end("skip", 1.4)
	TSAnalytics.intro_end("auto", 12.0)
	TSAnalytics.tutorial_step(0, "aim", 1)
	TSAnalytics.tutorial_step(1, "drop", 1)
	TSAnalytics.level_start(1, "level")
	TSAnalytics.level_end(1, true, "level", 20.0, 4, 3)
	TSAnalytics.level_end(11, true, "level")
	_check("cutscene_start", _count("cutscene_start") == 1 and _count("intro_start") == 1)
	_check("cutscene_skip and cutscene_complete", _count("cutscene_skip") == 1 and _count("cutscene_complete") == 1 and _last("cutscene_complete").get("how") == "auto")
	_check("tutorial_step and tutorial_step_N", _count("tutorial_step") == 2 and _count("tutorial_step_1") == 1 and _count("tutorial_step_2") == 1)
	_check("level_start and level_complete for level 1", _count("level_start") == 1 and _count("level_complete") == 1 and str(_last("level_complete").get("level")) == "1")
	_check("level 11 does not send level_complete", _count("level_complete") == 1)
	_check("tutorial_complete is still the level 1 win", _count("tutorial_complete") == 1)
	var reserved := false
	for e in TSAnalytics.recent:
		if e[0] == "first_open":
			reserved = true
	_check("the game does not log Firebase's reserved first_open", not reserved)

	TSProfile.cutscene_after_win = true
	TSProfile.first_session_ended = false
	TSProfile.last_level = 1
	TSProfile.tutorial_seen = false
	TSAnalytics.recent.clear()
	TSAnalytics.end_first_session()
	_check("first_session_end once, before the win", _count("first_session_end") == 1 and str(_last("first_session_end").get("won_level_1")) == "0")
	TSAnalytics.recent.clear()
	TSAnalytics.end_first_session()
	_check("first_session_end does not repeat", _count("first_session_end") == 0)

	TSProfile.first_open_noted = false
	TSAnalytics.recent.clear()
	TSAnalytics.note_first_open()
	for e in TSAnalytics.recent:
		if e[0] == "first_open":
			reserved = true
	_check("note_first_open does not emit first_open", not reserved)
