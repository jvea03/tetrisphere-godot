extends Control

## The first screen: the studio's splash, The Little Guy Games' logo, as in
## Duckdoku -- the same logo on the same pale blue, at the same share of the
## screen -- for a moment, then on. A brand-new player goes straight into
## Level 1 (the crash cutscene plays once after that win, not in front of it).
## A player still before Home's features goes through the loading screen into
## their next egg, and everyone else to Home. Nothing here waits on the
## network: the clock check and the inbox are started elsewhere and do not
## hold this screen. A tap skips the splash.

const SPLASH_SECONDS := 1.5
const INTRO := "res://scenes/intro.tscn"
const STUDIO_LOGO := "res://icons/company_logo.png"
const STUDIO_BG := Color(0.858824, 0.933333, 0.980392)   # Duckdoku's splash blue
const STUDIO_LOGO_PX := 390.0   # Duckdoku's 260 on its 480-wide screen, on our 720

var _advanced := false


func _ready() -> void:
	TSProfile.ensure_loaded()
	TSLang.apply()
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)
	var bg := ColorRect.new()
	bg.color = STUDIO_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var logo := TextureRect.new()
	logo.texture = load(STUDIO_LOGO)
	logo.custom_minimum_size = Vector2.ONE * STUDIO_LOGO_PX
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	center.add_child(logo)
	get_tree().create_timer(SPLASH_SECONDS).timeout.connect(_advance)


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		_advance()


func _advance() -> void:
	if _advanced:
		return
	_advanced = true
	TSAnalytics.note_first_open()
	Ads.begin_if_past_first_win()
	if _wants_intro():
		SceneFlow.go(INTRO)
		return
	Loading.target_scene_path = SceneFlow.GAME if _straight_in() else ("res://scenes/voyage.tscn" if TSProfile.voyage_due() else SceneFlow.HOME)
	SceneFlow.go("res://scenes/loading.tscn")


## Still before Home's features: straight back into the next egg, not Home, so
## Play Next is the whole early game. A save that already had the Collection
## (and so already opened on Home) still does. In 1.3.1, new players who came
## back landed on Home and some left again without starting one. A returning
## day-2+ player whose welcome-back gift is ready still lands on Home, even
## before Level 15, so they can claim it.
static func _straight_in() -> bool:
	if TSProfile.test_level > 0:   # a level test (`-- fresh level=N`)
		return true
	if TSNav.first_visit_due():   # left before Home's first visit was over
		return false
	if TSInbox.welcome_back_waiting():   # day 2+: Home, so the gift (and login streak) can be claimed
		return false
	if TSProfile.unlock_floor >= TSNav.LEGACY_COLLECTION_UNLOCK_LEVEL:
		return TSProfile.last_level < TSNav.LEGACY_COLLECTION_UNLOCK_LEVEL
	return not TSNav.features_unlocked()


## The crash cutscene, once, after Level 1 has been won and not before.
func _wants_intro() -> bool:
	return TSProfile.cutscene_due()
