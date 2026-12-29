class_name TSScreen
extends Control

## Base for every menu screen: the paper background, a content column inside
## the safe area, an optional header (back arrow, title, info button), the
## bottom nav bar for the five tab screens, and the wallet. Subclasses build
## their content in build() into `content`.

## The five tabs, left to right; a tab slides in from the side it sits on.
const TABS := [
	{"id": "collection", "icon": "collection", "label": "Collection", "scene": "res://scenes/collection.tscn"},
	{"id": "shop", "icon": "shop", "label": "Shop", "scene": "res://scenes/shop.tscn"},
	{"id": "home", "icon": "home", "label": "Home", "scene": "res://scenes/home.tscn"},
	{"id": "leaderboard", "icon": "trophy", "label": "Ranks", "scene": "res://scenes/leaderboard.tscn"},
	{"id": "clubs", "icon": "clubs", "label": "Clubs", "scene": "res://scenes/clubs.tscn"},
]
const NAV_HEIGHT := 128.0
## On a wide screen (a foldable opened, an iPad on its side) the column and the
## nav bar stay this wide at most, centred: cards stretched further look lost.
const MAX_COLUMN := 1000.0

var content: VBoxContainer # the column screens fill
var header_row: HBoxContainer
var wallet: TSCoinPill
var nav: Control
var _margin: MarginContainer


func _ready() -> void:
	TSProfile.ensure_loaded()
	TSSfx.ensure_buses()
	add_child(TSUI.paper_rect())
	_margin = MarginContainer.new()
	_margin.name = "Margin"
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_margin)
	content = TSUI.vbox(16)
	_margin.add_child(content)
	if tab_id() != "":
		_build_nav()
	_fit_safe()
	build()
	TSUI.juice(self)
	get_viewport().size_changed.connect(_on_screen_changed)
	_enter()


## Lays the column and the nav bar out inside the safe area, each side on its
## own, no wider than max_column().
func _fit_safe() -> void:
	var left := TSUI.safe_left()
	var right := TSUI.safe_right()
	var wide := get_viewport_rect().size.x - left - right
	var side := maxf(24.0, (wide - max_column()) * 0.5)
	_margin.add_theme_constant_override("margin_left", int(left + side))
	_margin.add_theme_constant_override("margin_right", int(right + side))
	_margin.add_theme_constant_override("margin_top", 20 + int(TSUI.safe_top()))
	_margin.add_theme_constant_override("margin_bottom", 20 + int(TSUI.safe_bottom()) + (int(NAV_HEIGHT) if tab_id() != "" else 0))
	if nav != null:
		var nav_side := maxf(12.0, (wide - MAX_COLUMN) * 0.5 - 12.0)
		nav.offset_left = left + nav_side
		nav.offset_right = -right - nav_side
		nav.offset_top = -NAV_HEIGHT - 8 - TSUI.safe_bottom()
		nav.offset_bottom = -8 - TSUI.safe_bottom()


## A foldable opened, closed or turned: at once, and again in a moment, as the
## phone can report the new safe area a little after the new size.
func _on_screen_changed() -> void:
	if not is_inside_tree():
		return
	_fit_safe()
	await get_tree().create_timer(0.4).timeout
	if is_inside_tree():
		_fit_safe()


## The widest the content column gets (Home's reaches both edges).
func max_column() -> float:
	return MAX_COLUMN


## The screen's cards come in one after another: each fades in and grows
## from a touch small (the header first, straight away).
func _enter() -> void:
	var k := 0
	for c in content.get_children():
		if not (c is Control) or not (c as Control).visible:
			continue
		var ctl := c as Control
		ctl.modulate.a = 0.0
		var tw := ctl.create_tween()
		tw.tween_interval(0.04 * k)
		tw.tween_callback(func() -> void:
			ctl.pivot_offset = ctl.size * 0.5
			ctl.scale = Vector2.ONE * 0.96)
		tw.tween_property(ctl, "modulate:a", 1.0, 0.18)
		tw.parallel().tween_property(ctl, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		k = mini(k + 1, 8)


## Which nav tab this screen is ("" for a screen without the nav bar).
func tab_id() -> String:
	return ""


func build() -> void:
	pass


## A header: back arrow (or nothing), the title, then the wallet and/or an
## info button on the right.
func add_header(title_text: String, back: bool, with_wallet := true, info: Callable = Callable()) -> HBoxContainer:
	header_row = TSUI.hbox(12)
	content.add_child(header_row)
	if back:
		var b := TSUI.icon_button("back", 76, TSUI.SKY)
		b.pressed.connect(go_home)
		header_row.add_child(b)
	var t := TSUI.title(title_text, 44)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if back else HORIZONTAL_ALIGNMENT_LEFT
	TSUI.expand(t)
	# A long title ("7-Day Eggsperience") shrinks to fit beside the buttons
	# rather than pushing the screen wider than the phone.
	t.clip_text = true
	t.resized.connect(_fit_title.bind(t))
	header_row.add_child(t)
	if with_wallet:
		wallet = TSCoinPill.new()
		header_row.add_child(wallet)
	if info.is_valid():
		var i := TSUI.icon_button("info", 68, TSUI.CARD)
		i.pressed.connect(info)
		header_row.add_child(i)
	return header_row


## The biggest title size, up to 44, whose text fits the label's width.
func _fit_title(t: Label) -> void:
	var font := t.get_theme_font("font")
	var outline := t.get_theme_constant("outline_size")
	var fs := 44
	while fs > 26 and font.get_string_size(TSLang.t(t.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + outline > t.size.x:
		fs -= 2
	if t.get_theme_font_size("font_size") != fs:
		t.add_theme_font_size_override("font_size", fs)


func go_home() -> void:
	SceneFlow.go(SceneFlow.HOME)


func _build_nav() -> void:
	nav = PanelContainer.new()
	nav.name = "NavBar"
	nav.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	nav.add_theme_stylebox_override("panel", TSUI.sb(TSUI.CARD, 34, 3, 5, 8))
	add_child(nav)
	var row := TSUI.hbox(4)
	nav.add_child(row)
	var mine := _tab_index(tab_id())
	var calm_early := TSProfile.last_level <= 5
	for i in TABS.size():
		var tab: Dictionary = TABS[i]
		if calm_early and (tab["id"] == "leaderboard" or tab["id"] == "clubs"):
			continue
		var active := i == mine
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, NAV_HEIGHT - 26)
		var face := TSUI.sb(TSUI.PINK if active else Color(0, 0, 0, 0), 26, 3 if active else 0, 3 if active else 0, 2)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, face)
		var v := TSUI.vbox(0)
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var ic := TSIcon.make(tab["icon"], 58 if active else 50)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if active:   # the tab just landed on gives a little pop
			ic.ready.connect(func() -> void:
				ic.pivot_offset = ic.custom_minimum_size * 0.5
				ic.scale = Vector2.ONE * 0.6
				ic.create_tween().tween_property(ic, "scale", Vector2.ONE, 0.35).set_delay(0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT), CONNECT_ONE_SHOT)
		v.add_child(ic)
		v.add_child(TSUI.label(tab["label"], 19 if active else 17, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
		row.add_child(b)
		if tab["id"] == "clubs" and TSNav.CLUBS_BETA and TSNav.clubs_open():
			var beta := TSNav.beta_tag()
			beta.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			beta.offset_left = -62.0
			beta.offset_right = -2.0
			beta.offset_top = -8.0
			beta.rotation = 0.12
			b.add_child(beta)
		if tab["id"] == "shop" and not active:
			# Today's free coins or materials still waiting there.
			var dot := TSUI.dot(b)
			dot.offset_left -= 26.0   # in from the button's edge, by the bag
			dot.offset_right -= 26.0
			dot.offset_top += 8.0
			dot.offset_bottom += 8.0
			dot.visible = TSProfile.shop_free_waiting() and not calm_early
		if active:
			continue
		var dir := signi(i - mine)
		var go := func(): SceneFlow.slide(tab["scene"], dir)
		match tab["id"]:
			"collection":
				TSNav.gate(b, TSNav.collection_unlocked(), TSNav.COLLECTION_UNLOCK_LEVEL, self, go)
			"leaderboard":
				TSNav.gate_soon(b, TSNav.leaderboards_open(), TSNav.features_unlocked(), TSNav.FEATURES_UNLOCK_LEVEL, TSNav.LEADERBOARDS_SOON, "NOV 11", self, go)   # from level 7, when stars start
			"clubs":
				TSNav.gate_soon(b, TSNav.clubs_open(), TSNav.clubs_unlocked(), TSNav.CLUBS_UNLOCK_LEVEL, TSNav.CLUBS_SOON, TSNav.CLUBS_SOON_TAG, self, go)
			_:
				b.pressed.connect(go)


static func _tab_index(id: String) -> int:
	for i in TABS.size():
		if TABS[i]["id"] == id:
			return i
	return -1
