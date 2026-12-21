extends Node

## The word lists in res://lang, and the translator that reads them. Run with:
##   Godot --headless --path . res://tests/lang_test.tscn

var _failed := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("%s  %s" % ["ok  " if ok else "FAIL", what])


func _is(text: String, want: String) -> void:
	var got := TSLang.t(text).replace(" ", " ")
	_check(got == want, "%s: \"%s\" -> \"%s\"%s" % [TSLang.current, text.left(50), got.left(70), "" if got == want else " (wanted \"%s\")" % want])


func _ready() -> void:
	TSProfile.use_test_profile(30)
	TSLang.apply("en")
	_is("Level 12", "Level 12")
	_check(TranslationServer.translate("Level 12") == "Level 12", "English is left alone")
	_lists()
	for lang in ["es", "fr"]:
		TSLang.apply(lang)
		_names(lang)
	TSLang.apply("es")
	_is("Level 12", "Nivel 12")
	_is("+1,500 coins", "+1,500 monedas")
	_is("1 tie-down left", "Queda 1 amarre")
	_is("3 tie-downs left", "Quedan 3 amarres")
	_is("Level (You)", "Level (tú)")   # a player's name stays as they wrote it
	_is("Buy  ·  5,000 coins", "Comprar  ·  5,000 monedas")
	_is("Ends in 2d 5h", "Termina en 2d 5h")
	_is("Out of Bombs", "Sin bombas")
	_is("Rocks! Tap to fire two rocks: each one lands on a pair and finishes the match. Free on this level, and 3 shots to keep.", "¡Rocas! Toca para lanzar dos rocas: cada una cae sobre un par y completa la combinación. Gratis en este nivel, y además guarda 3 tiros.")
	_is("Winning team: 8,000 coins  ·  The other team: 1,000 coins", "Equipo ganador: 8,000 monedas  ·  El otro equipo: 1,000 monedas")
	_is("Congrats! sent to Level!", "¡¡Felicidades! enviado a Level!")
	_is("MailboxQ", "MailboxQ")
	_is("A free mailbox fix or upgrade at tier 12.", "Una reparación o mejora gratis en la etapa 12: buzón de correo.")
	TSLang.apply("fr")
	_is("Level 12", "Niveau 12")
	_is("+1,500 coins", "+1 500 pièces")
	_is("Ends in 2d 5h", "Fin dans 2 j 5 h")
	_is("48,250", "48 250")
	var label := TSUI.label("Settings", 20)
	add_child(label)
	_check(label.text == "Settings", "a label's own text stays English")
	TSLang.apply("en")
	_is("Settings", "Settings")
	await _picker()
	print("ALL PASSED" if _failed == 0 else "%d failure(s)" % _failed)
	get_tree().quit(1 if _failed else 0)


## Settings' Language: a tap on Français switches the game and is kept.
func _picker() -> void:
	var home: Control = load("res://scenes/home.tscn").instantiate()
	get_tree().root.add_child.call_deferred(home)
	await home.ready
	var tabs: Array = home.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text in TSLang.NAMES.values())
	_check(tabs.size() == 3, "Settings lists three languages")
	(tabs[2] as Button).pressed.emit()
	_check(TSProfile.language == "fr" and TSLang.current == "fr" and TSLang.wanted() == "fr", "picking Français switches to it and keeps it")
	TSProfile.language = ""
	_check(TSLang.wanted() == "en", "English until a language is picked")
	TSLang.apply("en")


## Every line is three parts with the same slots in each, and no English text is listed twice differently.
func _lists() -> void:
	var slot := RegEx.create_from_string("%[0-9.]*[dfsr]|\\{\\d+r?\\}")
	var bare := RegEx.create_from_string("(?<!%)%(?![%0-9.dfsr]| |$)")
	var seen := {}
	var bad := 0
	for file in TSLang.FILES:
		for line in FileAccess.get_file_as_string("res://lang/%s.txt" % file).split("\n"):
			line = line.strip_edges()
			if line == "" or line.begins_with("#"):
				continue
			var p := line.split(" | ")
			var why := ""
			if p.size() != 3:
				why = "not three parts"
			else:
				for i in [1, 2]:
					if p[i] != "=" and slot.search_all(p[i]).size() != slot.search_all(p[0]).size():
						why = "different slots"
					if bare.search(p[i]) != null:
						why = "a stray %"
				if seen.has(p[0]):
					why = "already listed" if seen[p[0]] != p[1] + p[2] else "listed twice"
				seen[p[0]] = p[1] + p[2]
			if why != "":
				bad += 1
				print("      %s.txt: %s: %s" % [file, why, line.left(110)])
	_check(bad == 0, "%d entries, every one well formed" % seen.size())


## Each critter, its line, and every camp spot and ship part on every planet.
func _names(lang: String) -> void:
	TSLang.logging = true
	TSLang.missing = {}
	for i in TSProfile.CRITTER_COUNT:
		TSLang.t(TSProfile.critter_name(i))
		TSLang.t(TSCritterBios.bio(TSProfile.critter_key(i)))
		for level in [1, 5, 8, TSProfile.CRITTER_MAX_LEVEL]:
			TSLang.t(TSProfile.progress_title(level, TSProfile.CRITTER_MAX_LEVEL, TSProfile.critter_name(i)))
	for planet in ["autumn", "christmas", "newyear", "valentine"]:
		TSProfile.planet_theme = planet
		TSLang.t(TSProfile.season_title(planet))
		for i in TSProfile.PART_COUNT:
			TSLang.t(TSProfile.part_name(i))
			for level in TSProfile.PART_MAX_LEVEL + 1:
				TSLang.t(TSProfile.part_stage(i, level))
	for r in Notify.reminders():
		TSLang.t(str(r["title"]))
		TSLang.t(str(r["body"]))
	_check(TSLang.missing.is_empty(), "%s: every critter, spot, part and reminder has a name %s" % [lang, str(TSLang.missing.keys()).left(900)])
	TSLang.logging = false
