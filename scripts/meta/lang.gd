class_name TSLang
extends RefCounted

## The game in other languages. The code is written in English throughout; the
## lists in res://lang give each text in Spanish and French, and a Translator
## handed to Godot swaps them in as labels and buttons are drawn. So a label's
## own text stays English (the code and the tests read it), and in English
## nothing here runs at all.
##
## A list entry is "English | Español | Français". An entry with %d or %s in it
## matches any number or words there ("%d stars" matches "12 stars"). What the
## words say is translated too, unless the translation writes them as %r (a
## player's name). {1}, {2}... in a translation put them in another order, and
## {1r} is the same without translating. "=" means as in English.
##
## Text drawn by hand (draw_string), measured, sent to the phone (a reminder) or
## copied goes through TSLang.t(). A label showing a player's own words needs
## TSLang.raw(label).

const NAMES := {"en": "English", "es": "Español", "fr": "Français"}
const FILES := ["ui", "game", "camp", "critters"]

static var current := "en"
## Text with no translation, kept while `logging` (tests and tools).
static var missing := {}
static var logging := false
static var _translator: Translator


## Whether a player who hasn't picked a language gets the phone's. Off (the
## project setting "tetrisphere/follow_phone_language") the game starts in
## English and Settings' Language switches it.
static func follows_phone() -> bool:
	return bool(ProjectSettings.get_setting("tetrisphere/follow_phone_language", false))


## The language to use: the one picked in Settings, or else the phone's (follows_phone).
static func wanted() -> String:
	var pick: String = TSProfile.language
	if pick == "" and follows_phone():
		pick = OS.get_locale_language()
	return pick if NAMES.has(pick) else "en"


static func apply(to := "") -> void:
	var lang := to if to != "" else wanted()
	if lang == current:
		return
	if _translator != null:
		TranslationServer.remove_translation(_translator)
		_translator = null
	current = lang
	if lang != "en":
		_translator = Translator.new()
		_translator.read(lang)
		TranslationServer.add_translation(_translator)
	TranslationServer.set_locale(lang)


## The game is quitting: Godot must not still hold the Translator, a script
## object, when the scripts are taken down (it crashed on the way out).
static func release() -> void:
	if _translator != null:
		TranslationServer.remove_translation(_translator)
		_translator = null
	current = "en"


static func t(text: String) -> String:
	return text if _translator == null else _translator.translated(text)


## Marks a label whose words are a player's: never translated.
static func raw(c: Control) -> Control:
	c.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return c


## Shrinks a label's letters until its translation is no wider than `width`.
## English is left as designed.
static func fit(l: Label, width: float) -> void:
	if _translator == null:
		return
	var px := l.get_theme_font_size("font_size")
	while px > 12 and TSToon.hand_font().get_string_size(t(l.text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	l.add_theme_font_size_override("font_size", px)


class Translator extends Translation:
	const CACHE_MAX := 3000
	const NUMBER := "([+-]?[\\d][\\d,.]*[KMB]?)"
	const WORDS := "((?:(?!  ·  |\\n|\\. ).)+?)"   # never across two sentences, or two parts of a line

	var lang := "es"
	var _exact := {}
	var _lower := {}      # lower-case English -> translation, for text the code puts in capitals or small letters
	var _patterns := {}   # first two letters -> patterns, longest wording first; "" for those starting with a slot
	var _cache := {}
	var _any_letter := RegEx.create_from_string("\\p{L}")
	var _letters := RegEx.create_from_string("\\p{L}{2}")
	var _slot := RegEx.create_from_string("%%|%[0-9.]*[dfsr]|\\{\\d+r?\\}")
	var _sentence := RegEx.create_from_string("[.!?] +")
	var _thousands := RegEx.create_from_string("(?<=\\d),(?=\\d{3})")
	var _before_mark := RegEx.create_from_string("(?<=[\\p{L}\\d%)\"»]) ?([!?;:])(?=\\s|$|\")")
	var _france := true   # France puts a space before ! and ?; Canada doesn't

	func read(to: String) -> void:
		lang = to
		locale = to
		_france = not OS.get_locale().replace("-", "_").begins_with("fr_CA")
		for file in FILES:
			var text := FileAccess.get_file_as_string("res://lang/%s.txt" % file)
			if text == "":
				push_error("lang/%s.txt is missing" % file)
			for line in text.split("\n"):
				line = line.strip_edges()
				if line == "" or line.begins_with("#"):
					continue
				var parts := line.split(" | ")
				if parts.size() != 3:
					push_error("lang/%s.txt: not three parts: %s" % [file, line])
					continue
				var key := parts[0].replace("\\n", "\n")
				var to_text := parts[1 if to == "es" else 2].replace("\\n", "\n")
				_add(key, key if to_text == "=" else to_text)
		for k in _patterns:
			(_patterns[k] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["weight"] > b["weight"])

	func _add(key: String, to_text: String) -> void:
		var slots := _slot.search_all(key)
		var is_pattern := false
		for m in slots:
			is_pattern = is_pattern or m.get_string() != "%%"
		if not is_pattern:
			var plain := key.replace("%%", "%")
			_exact[plain] = _finish(to_text.replace("%%", "%"))
			if not _lower.has(plain.to_lower()):
				_lower[plain.to_lower()] = _exact[plain]
			return
		var rx := "(?s)^"
		var at := 0
		var weight := 0
		for m in slots:
			var lit := key.substr(at, m.get_start() - at)
			weight += lit.length()
			rx += _escape(lit)
			var s := m.get_string()
			rx += "%" if s == "%%" else (WORDS if s.ends_with("s") else NUMBER)
			at = m.get_end()
		weight += key.length() - at
		rx += _escape(key.substr(at)) + "$"
		var first := slots[0].get_start()
		var bucket := key.substr(0, 2) if first >= 2 else ""
		if not _patterns.has(bucket):
			_patterns[bucket] = []
		_patterns[bucket].append({"rx": RegEx.create_from_string(rx), "to": to_text, "weight": weight})

	func _escape(s: String) -> String:
		var out := ""
		for ch in s:
			out += "\\" + ch if ch in "\\^$.|?*+()[]{}" else ch
		return out

	func _get_message(src: StringName, _context: StringName) -> StringName:
		var text := String(src)
		return StringName(translated(str(TSLocale.english.get(text, text))))   # a first-session key goes by its English

	func translated(text: String) -> String:
		if text == "":
			return ""
		if _cache.has(text):
			return _cache[text]
		var out := _look_up(text)
		if out == "":
			out = _pieces(text)
		if out == "":
			out = _numbers(text)
			if TSLang.logging and _letters.search(text) != null:
				TSLang.missing[text] = true
		if _cache.size() >= CACHE_MAX:
			_cache.clear()
		_cache[text] = out
		return out

	## A whole entry, plain or with slots; "" if there is none.
	func _look_up(text: String) -> String:
		if _exact.has(text):
			return _exact[text]
		if _any_letter.search(text) == null:
			return ""
		for bucket in [text.substr(0, 2), ""]:
			for p: Dictionary in _patterns.get(bucket, []):
				var m := (p["rx"] as RegEx).search(text)
				if m != null:
					return _fill(p["to"], m.strings)
		var low := text.to_lower()
		if _lower.has(low):
			var found: String = _lower[low]
			return found.to_upper() if text == text.to_upper() else (found.to_lower() if text == low else found)
		return ""

	func _fill(to_text: String, found: PackedStringArray) -> String:
		var out := ""
		var at := 0
		var n := 0
		for m in _slot.search_all(to_text):
			out += to_text.substr(at, m.get_start() - at)
			at = m.get_end()
			var s := m.get_string()
			if s == "%%":
				out += "%"
				continue
			var i := 0
			if s.begins_with("{"):
				i = int(s.trim_prefix("{"))
			else:
				n += 1
				i = n
			if i >= found.size():
				continue
			out += found[i] if s.ends_with("r") or s.ends_with("r}") else translated(found[i])
		return _finish(out + to_text.substr(at))

	## Text put together from parts that each have an entry: lines, a bullet,
	## the two sides of a dot, or sentences. "" if no part has one.
	func _pieces(text: String) -> String:
		if text.begins_with("•  "):
			return "•  " + translated(text.substr(3))
		for sep in ["\n", "  ·  ", "  (", "  "]:
			if text.contains(sep):
				var parts := text.split(sep)
				for i in parts.size():
					parts[i] = translated(parts[i])
				return sep.join(parts)
		var ends := _sentence.search_all(text)
		for i in range(ends.size() - 1, -1, -1):
			var cut := ends[i].get_start() + 1
			var head := _look_up(text.substr(0, cut))
			if head != "" and ends[i].get_end() < text.length():
				return head + " " + translated(text.substr(ends[i].get_end()))
			if head != "":
				return head + " "
		return ""

	func _numbers(text: String) -> String:
		return _thousands.sub(text, "\u00a0", true) if lang == "fr" else text

	## French spacing: 1 234, and in France a space before ! ? ; and everywhere before a colon.
	func _finish(text: String) -> String:
		if lang != "fr":
			return text
		text = _numbers(text).replace(" %", "\u00a0%")
		if _france:
			return _before_mark.sub(text, "\u00a0$1", true)
		return text.replace(" :", "\u00a0:")
