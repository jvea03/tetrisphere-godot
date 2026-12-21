class_name TSLocale
extends Node

## First-session copy (locale/first_session.txt) as Godot translations.
## (Comma-separated, but named .txt: Godot imports a .csv and leaves the file
## itself out of an exported build.) Loaded here, not via the editor importer, so a
## headless run and a phone build resolve tr() the same way. Duckdoku can take this script and the CSV
## together. Filipino, Spanish, Brazilian Portuguese, Indonesian and Hindi in
## that file are machine translations for a native speaker to review.
##
## The game starts in English until the player picks a language in Settings
## (TSLang); the phone's is followed only with tetrisphere/follow_phone_language
## on. Then the device locale is read once at launch (OS.get_locale): fil and tl map
## to Filipino, any Portuguese to pt_BR (the only Portuguese we ship), id and
## Android's old "in" to Indonesian, es* to Spanish, hi* to Hindi, and
## everything else to English.

const CSV_PATH := "res://locale/first_session.txt"
const SUPPORTED := ["en", "es", "pt_BR", "tl", "id", "hi"]

static var loaded := false
## Each key's English, for the languages the table has no column for (TSLang).
static var english := {}


func _ready() -> void:
	load_csv()
	apply_device_locale()


## Parses the CSV into one Translation per locale column and registers them.
## Safe to call again (tests). Lines starting with # are notes, not rows.
static func load_csv(path: String = CSV_PATH) -> void:
	if loaded:
		return
	if not FileAccess.file_exists(path):
		push_warning("TSLocale: missing " + path)
		return
	var text := FileAccess.get_file_as_string(path)
	if text != "" and text.unicode_at(0) == 0xFEFF:   # as a number: a "\\uFEFF" in the script comes out empty in an exported build
		text = text.substr(1)
	var lines := text.split("\n")
	var header: PackedStringArray = []
	var messages: Array[Dictionary] = []
	for raw in lines:
		var line := raw.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var cells := _split_csv(line)
		if header.is_empty():
			header = cells
			continue
		if cells.is_empty():
			continue
		var row := {}
		for i in mini(header.size(), cells.size()):
			row[header[i]] = cells[i]
		messages.append(row)
		english[str(row.get("keys", ""))] = str(row.get("en", ""))
	if header.is_empty() or header[0] != "keys":
		push_warning("TSLocale: " + path + " has no keys column")
		return
	for col in range(1, header.size()):
		var locale := header[col]
		var trn := Translation.new()
		trn.locale = locale
		for row in messages:
			var key := str(row.get("keys", ""))
			if key == "":
				continue
			trn.add_message(key, str(row.get(locale, key)))
		TranslationServer.add_translation(trn)
	loaded = true


## Picks a supported locale from a device locale string ("en_US", "fil_PH",
## "pt_PT", "in"). Exposed for tests.
static func match_locale(raw: String) -> String:
	var code := raw.strip_edges().replace("-", "_").to_lower()
	if code.begins_with("fil") or code.begins_with("tl"):
		return "tl"
	if code.begins_with("pt"):
		return "pt_BR"
	if code.begins_with("es"):
		return "es"
	# Android used "in" for Indonesian before "id".
	if code == "in" or code.begins_with("in_") or code.begins_with("id"):
		return "id"
	if code.begins_with("hi"):
		return "hi"
	return "en"


## English, unless the game follows the phone's language (TSLang.follows_phone).
static func apply_device_locale() -> void:
	TranslationServer.set_locale(match_locale(OS.get_locale()) if TSLang.follows_phone() else "en")


static func apply_locale(code: String) -> void:
	if not loaded:
		load_csv()
	TranslationServer.set_locale(match_locale(code))


static func _split_csv(line: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var cur := ""
	var quoted := false
	var i := 0
	while i < line.length():
		var c := line[i]
		if quoted:
			if c == "\"":
				if i + 1 < line.length() and line[i + 1] == "\"":
					cur += "\""
					i += 1
				else:
					quoted = false
			else:
				cur += c
		elif c == "\"":
			quoted = true
		elif c == ",":
			out.append(cur)
			cur = ""
		else:
			cur += c
		i += 1
	out.append(cur)
	return out
