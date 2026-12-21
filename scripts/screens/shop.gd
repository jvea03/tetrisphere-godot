extends TSScreen

## The Shop (Duckdoku's ShopScreen), in colour-coded sections that chips along
## the top jump to: the weekly featured sale, the No Ads pass, three bundles,
## coin packs and building-materials packs -- each led by a free daily pack
## (one free claim, then two more for an ad each, no ad with No Ads), the rest
## showing how much more each gives for the money, the popular one and the
## best value flagged -- and booster packs bought with coins. Every
## real-money item goes through Billing, simulated until the store plugins
## and product ids exist.

const FEATURED_SALES := [
	{"name": "Hatcher's Hoard", "coins": 130000, "bomb": 15, "skips": 40, "materials": 2000, "price": "$4.99", "orig_price": "$9.99", "product_id": "egg_featured_hatchers_hoard"},
]
const BUNDLES := [
	{"name": "Starter", "coins": 10000, "bomb": 4, "skips": 10, "price": "$0.99", "product_id": "egg_bundle_starter", "chest": "common"},
	{"name": "Value", "coins": 50000, "bomb": 11, "skips": 30, "materials": 1500, "price": "$2.99", "product_id": "egg_bundle_value", "chest": "rare"},
	{"name": "Mega", "coins": 150000, "bomb": 26, "skips": 80, "materials": 5000, "price": "$6.99", "product_id": "egg_bundle_mega", "chest": "legendary"},
]
const COIN_PACKS := [
	{"coins": 1000, "price": "Free", "starter": true},
	{"coins": 5000, "price": "$0.99", "product_id": "egg_coins_5000"},
	{"coins": 16000, "price": "$2.99", "product_id": "egg_coins_16000"},
	{"coins": 50000, "price": "$6.99", "product_id": "egg_coins_50000"},
	{"coins": 120000, "price": "$12.99", "product_id": "egg_coins_120000"},
	{"coins": 320000, "price": "$29.99", "product_id": "egg_coins_320000"},
]
## Building materials for the camp and the ship, packed like the coins: a free
## daily pack, then five for real money.
const MATERIAL_PACKS := [
	{"materials": 100, "price": "Free", "starter": true},
	{"materials": 500, "price": "$0.99", "product_id": "egg_materials_500"},
	{"materials": 1600, "price": "$2.99", "product_id": "egg_materials_1600"},
	{"materials": 5000, "price": "$6.99", "product_id": "egg_materials_5000"},
	{"materials": 12000, "price": "$12.99", "product_id": "egg_materials_12000"},
	{"materials": 32000, "price": "$29.99", "product_id": "egg_materials_32000"},
]
const STARTER_PACK_LIMIT := 3 # per day: 1 free + 2 ads
## The lifetime memberships (TSProfile.MEMBERSHIPS), as the Shop lists them.
const MEMBER_CARDS := [
	{"kind": "coins", "product_id": "egg_member_coins", "price": "$6.99", "icon": "coin", "tint": Color(1.0, 0.86, 0.45)},
	{"kind": "materials", "product_id": "egg_member_materials", "price": "$4.99", "icon": "materials", "tint": Color(0.9, 0.76, 0.6)},
	{"kind": "time", "product_id": "egg_member_time", "price": "$3.99", "icon": "skip", "tint": Color(0.66, 0.84, 1.0)},
]

var _list: VBoxContainer
var _scroll: ScrollContainer
var _chips: HBoxContainer
var _sections := {}   # section id -> its heading, for the chips
var _last_coins := -1
var _last_btn: Control
var _ad: Dictionary
var _ad_pack: Dictionary
var _ad_watching := false


func tab_id() -> String:
	return "shop"


func build() -> void:
	add_header("Shop", false)
	# Chips that jump the list to each section, the free one flagged while a
	# free claim is waiting.
	_chips = TSUI.hbox(8)
	_chips.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(_chips)
	_list = TSUI.vbox(16)
	_scroll = TSUI.scroll(_list)
	content.add_child(_scroll)
	_ad = TSUI.dialog(self, 560)
	Billing.purchase_result.connect(_on_purchase_result)
	Billing.prices_updated.connect(_refresh)
	_refresh()


## The sections, top to bottom: [id, title, colour, icon].
const SECTIONS := [
	["deals", "Featured Sale", Color(1.0, 0.54, 0.58), "tag"],
	["pass", "Battle Pass", Color(0.74, 0.56, 1.0), "pass"],
	["noads", "Remove Ads", Color(0.74, 0.62, 0.98), "noads"],
	["members", "Memberships", Color(1.0, 0.7, 0.36), "crown"],
	["bundles", "Bundles", Color(0.56, 0.74, 1.0), "chest"],
	["coins", "Coins", Color(1.0, 0.76, 0.3), "coin"],
	["materials", "Materials", Color(0.86, 0.64, 0.44), "materials"],
	["boosters", "Boosters", Color(1.0, 0.6, 0.72), "bomb"],
]
const CHIPS := [["deals", "Deals"], ["pass", "Pass"], ["coins", "Coins"], ["materials", "Materials"], ["boosters", "Boosters"]]


func _refresh() -> void:
	var now := TSProfile.coin_count
	if _last_coins >= 0 and now > _last_coins:
		var from := _last_btn.get_global_rect() if is_instance_valid(_last_btn) else wallet.get_global_rect()
		wallet.receive(from, _last_coins, now)
	elif _last_coins >= 0 and now < _last_coins:
		wallet.spend(_last_coins, now)
	else:
		wallet.sync()
	_last_coins = now
	for c in _list.get_children():
		c.queue_free()
	_sections.clear()
	for sec in SECTIONS:
		var id: String = sec[0]
		if id == "pass" and not TSProfile.battle_pass_open():
			continue   # the pass opens with the level-7 features
		var trailing := ""
		if id == "pass":
			trailing = "%s left" % TSUI.fmt_duration(TSProfile.battle_pass_seconds_remaining())
		if id == "deals":
			trailing = "%s left" % TSUI.fmt_duration(TSProfile.seconds_until_weekly_reset())
		_sections[id] = _header(sec[1], sec[2], sec[3], trailing, id)
		_list.add_child(_sections[id])
		match id:
			"deals":
				var sale: Dictionary = FEATURED_SALES[(int(TSClock.now() + 3 * 86400) / (7 * 86400)) % FEATURED_SALES.size()]
				_list.add_child(_featured_card(sale))
			"pass":
				_list.add_child(_pass_card())
			"noads":
				_list.add_child(_no_ads_card())
			"members":
				for mc: Dictionary in MEMBER_CARDS:
					_list.add_child(_member_card(mc))
			"bundles":
				var bundles := TSUI.hbox(12)
				for b in BUNDLES:
					bundles.add_child(_bundle_card(b))
				_list.add_child(bundles)
			"coins":
				_pack_rows(COIN_PACKS, "coins")
			"materials":
				_pack_rows(MATERIAL_PACKS, "materials")
			"boosters":
				for bid in TSProfile.BOOSTERS:
					_list.add_child(_booster_card(bid))
	_list.add_child(TSUI.spacer(12))
	_build_chips()
	TSUI.juice(_list)


func _build_chips() -> void:
	for c in _chips.get_children():
		c.queue_free()
	for chip in CHIPS:
		var id: String = chip[0]
		if not _sections.has(id):
			continue   # a section not shown (the pass before level 7)
		var b := Button.new()
		b.text = chip[1]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 46)
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_color_override("font_color", TSUI.INK)
		b.add_theme_color_override("font_pressed_color", TSUI.INK)
		b.add_theme_color_override("font_hover_color", TSUI.INK)
		var colour: Color = Color.WHITE
		for sec in SECTIONS:
			if sec[0] == id:
				colour = (sec[2] as Color).lerp(Color.WHITE, 0.45)
		var face := TSUI.sb(colour, 99, 2, 3, 14)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, face)
		b.pressed.connect(_jump_to.bind(id))
		_chips.add_child(b)
		if _free_waiting(id):
			TSUI.dot(b, 18.0).visible = true
	TSUI.juice(_chips)


## Glides the list so a section's heading sits at the top.
func _jump_to(id: String) -> void:
	var head: Control = _sections.get(id)
	if head == null:
		return
	TSSfx.play("tap")
	var to := mini(int(head.position.y), int(_scroll.get_v_scroll_bar().max_value - _scroll.size.y))
	create_tween().tween_property(_scroll, "scroll_vertical", maxi(0, to), 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## True while a section's daily pack (coins or materials) still has its
## free claim today.
func _free_waiting(id: String) -> bool:
	TSProfile.roll_starter_claims()
	if id == "coins":
		return TSProfile.starter_coin_claims == 0
	if id == "materials":
		return TSProfile.starter_material_claims == 0
	return false


## A section's heading: its icon, its name in white, and on the right what
## matters there (the sale's time left, the materials you have).
func _header(text: String, color: Color, icon: String, trailing: String, id: String) -> Control:
	var bar := TSUI.card(color, 20, 10, 3)
	var row := TSUI.hbox(8)
	bar.add_child(row)
	row.add_child(TSIcon.make(icon, 38))
	row.add_child(TSUI.expand(TSUI.outlined(TSUI.label(text, 30, Color.WHITE), TSUI.INK, 8)))
	if id == "materials":
		row.add_child(TSIcon.make("materials", 34))
		row.add_child(TSUI.outlined(TSUI.label(TSProfile.fmt_coins(TSProfile.materials), 24, Color.WHITE), TSUI.INK, 6))
	if trailing != "":
		row.add_child(TSIcon.make("clock", 32))
		row.add_child(TSUI.outlined(TSUI.label(trailing, 22, Color.WHITE), TSUI.INK, 6))
	return bar


## A section's packs three to a row -- its free daily pack first, as it
## always was -- the last row's cards widening to fill it.
func _pack_rows(packs: Array, kind: String) -> void:
	var base := _per_dollar(packs[1], kind)   # the smallest paid pack
	for start in range(0, packs.size(), 3):
		var row := TSUI.hbox(12)
		for p in packs.slice(start, start + 3):
			row.add_child(_free_card(p) if p.get("starter", false) else _pack_card(p, kind, base))
		_list.add_child(row)


## What a pack gives per dollar at its listed price, for the "+% more" tags.
static func _per_dollar(p: Dictionary, kind: String) -> float:
	var dollars := str(p["price"]).trim_prefix("$").to_float()
	return float(p[kind]) / dollars if dollars > 0.0 else 0.0


## The store's own localized price when it has answered, otherwise the
## catalog's USD string (editor, or before the store answers).
func _price(item: Dictionary) -> String:
	var live := Billing.price_of(str(item.get("product_id", "")))
	if live != "":
		return live
	if item.get("product_id", "") == Billing.NO_ADS: # $4.99, then $7.99 from the Christmas season
		return TSProfile.no_ads_price_label()
	return str(item["price"])


func _buy_button(text: String, on_press: Callable) -> Button:
	var b := TSUI.button(text, TSUI.GREEN, 24, Vector2(0, 62), 5)
	b.pressed.connect(func():
		_last_btn = b
		on_press.call())
	return b


## The week's sale: its haul piled up -- chest, bomb and materials -- under a
## percent-off sticker, what's in it as a list, and the old price struck
## through beside the new.
func _featured_card(item: Dictionary) -> Control:
	var card := TSUI.card(Color(1.0, 0.9, 0.78), 28, 14, 4)
	var row := TSUI.hbox(10)
	card.add_child(row)
	var art := Control.new()
	art.custom_minimum_size = Vector2(220, 210)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pieces := [["chest", 160, Vector2(0, 34), "legendary"], ["materials", 84, Vector2(4, 126), ""], ["bomb", 100, Vector2(118, 104), ""]]
	for pc in pieces:
		var ic := TSIcon.make(pc[0], pc[1], 0, pc[3])
		ic.position = pc[2]
		ic.size = Vector2(pc[1], pc[1])
		art.add_child(ic)
	var dollars := str(item["price"]).trim_prefix("$").to_float()
	var was := str(item["orig_price"]).trim_prefix("$").to_float()
	if was > dollars and dollars > 0.0:
		var off := TSUI.pill("%d%% OFF" % roundi((1.0 - dollars / was) * 100.0), TSUI.RED_DOT, 22, Color.WHITE)
		off.position = Vector2(108, 8)
		off.rotation = 0.18
		art.add_child(off)
	row.add_child(art)
	var v := TSUI.vbox(6)
	TSUI.expand(v)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	v.add_child(TSUI.title(item["name"], 34))
	var lines := [["coin", "%s coins" % TSProfile.fmt_coins(int(item["coins"]))], ["bomb", "%d bombs" % int(item["bomb"])], ["skip", "%d time skips" % int(item["skips"])]]
	if item.has("materials"):
		lines.append(["materials", "%s materials" % TSProfile.fmt_coins(int(item["materials"]))])
	for l in lines:
		var line := TSUI.hbox(6)
		line.add_child(TSIcon.make(l[0], 28))
		line.add_child(TSUI.label(l[1], 22))
		v.add_child(line)
	var buy_row := TSUI.hbox(8)
	var struck := RichTextLabel.new()
	struck.bbcode_enabled = true
	struck.fit_content = true
	struck.autowrap_mode = TextServer.AUTOWRAP_OFF
	struck.custom_minimum_size = Vector2(80, 0)
	struck.add_theme_font_override("normal_font", TSToon.hand_font())
	struck.add_theme_font_size_override("normal_font_size", 22)
	struck.add_theme_color_override("default_color", TSUI.MUTED)
	struck.text = "[s]%s[/s]" % item["orig_price"]
	struck.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy_row.add_child(struck)
	buy_row.add_child(TSUI.expand(_buy_button(_price(item), func(): Billing.purchase(item["product_id"]))))
	v.add_child(buy_row)
	return card


## The Battle Pass banner: this season's art, then everything premium gives
## over the season's 30 tiers -- its totals, its critters, ship part,
## stickers and tickets, and its perks -- with Buy (or Active) and a way to the pass.
func _pass_card() -> Control:
	const RIM := Color(0.74, 0.56, 1.0)
	var card := PanelContainer.new()
	var face := TSUI.sb(Color(1.0, 0.95, 0.84), 26, 4, 4, 14)
	face.border_color = RIM.darkened(0.2)
	card.add_theme_stylebox_override("panel", face)
	var v := TSUI.vbox(10)
	card.add_child(v)
	# The season's banner, its title over it.
	var art := TextureRect.new()
	art.texture = TSProfile.season_banner()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	# The whole picture, at its own shape, however wide the card is.
	art.custom_minimum_size = Vector2(0, 150)
	art.resized.connect(func() -> void:
		var want := roundf(art.size.x * 390.0 / 1100.0)
		if absf(art.custom_minimum_size.y - want) > 1.0:
			art.custom_minimum_size.y = want)
	art.clip_contents = true
	var theme := TSProfile.season_theme()
	if TSHolidayBanner.serves(theme) and not ResourceLoader.exists("res://icons/battle_pass_banner_%s.png" % theme):
		# No painted picture for this season: the pass screen's drawn scene.
		art.texture = null
		var scene := TSHolidayBanner.new()
		scene.holiday = theme
		scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.add_child(scene)
	var title := TSUI.vbox(-8)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 0.0
	title.add_child(TSUI.outlined(TSUI.label("Premium Pass  ·  Season %d" % TSProfile.battle_pass_season_number(), 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER), TSUI.INK, 9))
	title.add_child(TSUI.outlined(TSUI.label(TSProfile.season_name(), 24, Color(1.0, 0.95, 0.74), HORIZONTAL_ALIGNMENT_CENTER), TSUI.INK, 10))
	art.add_child(title)
	v.add_child(art)
	# Only what's exclusive to premium this season: its critters, ship part and
	# stickers, pictured. The rest is summed up in one line under them.
	var season := TSProfile.season_rewards()
	var stickers: Array = []
	for t in range(1, TSProfile.BATTLE_PASS_TIER_COUNT + 1):
		var r := TSProfile.battle_pass_paid_reward(t)
		if r.has("sticker"):
			stickers.append(str(r["sticker"]))
	var grid := GridContainer.new()
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for t in season["paid_critters"]:
		var c := int(season["paid_critters"][t])
		grid.add_child(_pass_item(TSIcon.make("critter", 64, c), TSProfile.critter_name(c)))
	for t in season["paid_parts"]:
		var p := int(season["paid_parts"][t])
		grid.add_child(_pass_item(TSIcon.make("part", 64, p), TSProfile.part_name(p)))
	for st in stickers:
		grid.add_child(_pass_item(TSIcon.make("sticker", 64, 0, st), TSStickers.sticker_name(st)))
	grid.columns = clampi(grid.get_child_count(), 1, 5)   # all on one row when they fit (five do)
	var center := CenterContainer.new()
	center.add_child(grid)
	v.add_child(TSUI.label("Exclusive this season", 20, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(center)
	# Everything else, in one line: coins, boosters and the rest on every tier.
	var more := TSUI.hbox(6)
	more.alignment = BoxContainer.ALIGNMENT_CENTER
	for ic in ["coin", "bomb", "materials"]:
		more.add_child(TSIcon.make(ic, 28))
	more.add_child(TSUI.label("Plus coins, boosters, and more on every tier!", 18, TSUI.INK))
	v.add_child(more)
	# The perks, two to a line.
	var perks := ["Pass-only critters", "Chests %d%% faster" % TSChests.TIMER_DISCOUNT_PERCENT, "Expeditions %d%% faster" % TSExpeditions.SPEED_UP_PERCENT, "A 4th chest slot", "+%d%% coins all season" % TSProfile.BATTLE_PASS_COIN_BONUS_PERCENT]   # the long ones in one column: Spanish and French just fit
	var pg := GridContainer.new()
	pg.columns = 2
	pg.add_theme_constant_override("h_separation", 16)
	for perk in perks:
		var line := TSUI.hbox(4)
		line.add_child(TSIcon.make("check", 22))
		line.add_child(TSUI.label(perk, 20))
		pg.add_child(line)
	var pc := CenterContainer.new()
	pc.add_child(pg)
	v.add_child(pc)
	var tier := TSProfile.battle_pass_tier()
	if tier > 0 and not TSProfile.battle_pass_purchased:
		v.add_child(TSUI.wrap(TSUI.label("Unlocks tier 1's rewards right away!" if tier == 1 else "Unlocks your %d tiers' rewards right away!" % tier, 19, TSFX.COL_GAIN, HORIZONTAL_ALIGNMENT_CENTER), 560))
	var row := TSUI.hbox(10)
	v.add_child(row)
	var see := TSUI.expand(TSUI.button("See the Pass", TSUI.CARD, 20, Vector2(0, 54), 4)) as Button
	see.pressed.connect(func() -> void: SceneFlow.go("res://scenes/battle_pass.tscn"))
	row.add_child(see)
	if TSProfile.battle_pass_purchased:
		row.add_child(TSUI.expand(TSUI.label("Premium active", 24, Color(0.3, 0.64, 0.3), HORIZONTAL_ALIGNMENT_CENTER)))
	else:
		var live := Billing.price_of("egg_battle_pass")
		var buy := TSUI.expand(TSUI.button("Unlock  ·  %s" % (live if live != "" else TSProfile.BATTLE_PASS_PRICE_LABEL), RIM, 22, Vector2(0, 54), 4)) as Button
		buy.pressed.connect(func() -> void:
			_last_btn = buy
			Billing.purchase("egg_battle_pass"))
		row.add_child(buy)
	return card


func _pass_item(art: Control, caption: String) -> Control:
	var c := TSUI.vbox(0)
	c.custom_minimum_size = Vector2(100, 0)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.add_child(art)
	c.add_child(TSUI.label(caption, 15, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	return c


func _no_ads_card() -> Control:
	var card := TSUI.card(TSUI.CARD, 26, 14, 3)
	var row := TSUI.hbox(14)
	card.add_child(row)
	row.add_child(TSIcon.make("noads", 110))
	var v := TSUI.vbox(4)
	TSUI.expand(v)
	row.add_child(v)
	v.add_child(TSUI.label("No Ads Pass", 28))
	var perks := ["Never watch an ad again", "+%d%% on every coin you earn" % TSProfile.no_ads_coin_bonus_percent(), "Chests unlock %d%% faster" % TSChests.TIMER_DISCOUNT_PERCENT]
	if not TSProfile.no_ads:
		perks.push_front("%s coins" % TSProfile.fmt_coins(TSProfile.NO_ADS_PASS_COINS))
	for perk in perks:
		var line := TSUI.hbox(6)
		line.add_child(TSIcon.make("check", 24))
		line.add_child(TSUI.label(perk, 19))
		v.add_child(line)
	if TSProfile.no_ads:
		row.add_child(TSUI.label("Active", 26, Color(0.3, 0.64, 0.3)))
	else:
		var nb := _buy_button(_price({"product_id": Billing.NO_ADS, "price": TSProfile.no_ads_price_label()}), func(): Billing.purchase(Billing.NO_ADS))
		nb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(nb)
	return card


## A lifetime membership: its icon, name, what it gives (the one-time bundle
## until it's owned), and Buy -- or Active once it's yours.
func _member_card(mc: Dictionary) -> Control:
	var kind: String = mc["kind"]
	var info: Dictionary = TSProfile.MEMBERSHIPS[kind]
	var owned := TSProfile.has_membership(kind)
	var card := TSUI.card((mc["tint"] as Color).lerp(Color.WHITE, 0.7), 26, 14, 3)
	var row := TSUI.hbox(14)
	card.add_child(row)
	var art := TSIcon.make(str(mc["icon"]), 96)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(art)
	var v := TSUI.vbox(4)
	TSUI.expand(v)
	row.add_child(v)
	var head := TSUI.hbox(8)
	head.add_child(TSUI.label(str(info["name"]), 28))
	head.add_child(TSUI.pill("LIFETIME", TSUI.GOLD, 15))
	v.add_child(head)
	var perks: Array = []
	if not owned:
		match kind:
			"coins": perks.append("%s coins now" % TSProfile.fmt_coins(int(info["coins"])))
			"materials": perks.append("%s materials now" % TSProfile.fmt_coins(int(info["materials"])))
			"time": perks.append("%s time skips now" % TSProfile.fmt_coins(int(info["skips"])))
	match kind:
		"coins":
			perks.append("+%s coins every day, by mail" % TSProfile.fmt_coins(int(info["daily"]["coins"])))
			perks.append("+%d%% coins on level wins" % TSProfile.MEMBER_WIN_BONUS_PERCENT)
		"materials":
			perks.append("+%s materials every day, by mail" % TSProfile.fmt_coins(int(info["daily"]["materials"])))
			perks.append("+%d%% materials on level wins" % TSProfile.MEMBER_WIN_BONUS_PERCENT)
		"time":
			perks.append("+%d time skips every day, by mail" % int(info["daily"]["skips"]))
			perks.append("Builds and chests %d%% faster" % TSProfile.MEMBER_TIME_PERCENT)
			perks.append("Expeditions %d%% faster" % TSExpeditions.SPEED_UP_PERCENT)
	for perk in perks:
		var line := TSUI.hbox(6)
		line.add_child(TSIcon.make("check", 24))
		line.add_child(TSUI.label(perk, 18))
		v.add_child(line)
	if owned:
		row.add_child(TSUI.label("Active", 26, Color(0.3, 0.64, 0.3)))
	else:
		var b := _buy_button(_price(mc), func(): Billing.purchase(str(mc["product_id"])))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
	return card


## A bundle on a card tinted like its chest, the biggest flagged best value:
## its chest, then what's in it, each with its own icon.
func _bundle_card(b: Dictionary) -> Control:
	var tint: Color = {"common": TSUI.PEACH, "rare": TSUI.SKY, "legendary": TSUI.LILAC}.get(b["chest"], TSUI.CARD)
	var card := TSUI.card(tint.lerp(Color.WHITE, 0.72), 24, 10, 3)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := TSUI.vbox(5)
	card.add_child(v)
	v.add_child(_ribbon("BEST VALUE" if b == BUNDLES[-1] else "", TSUI.GOLD_DARK))
	v.add_child(TSUI.label("%s Bundle" % b["name"], 22, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	var art := TSIcon.make("chest", 92, 0, b["chest"])
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(art)
	var lines := [["coin", TSProfile.fmt_coins(int(b["coins"]))], ["bomb", "%d" % int(b["bomb"])], ["skip", "%d" % int(b["skips"])]]
	if b.has("materials"):
		lines.append(["materials", TSProfile.fmt_coins(int(b["materials"]))])
	for l in lines:
		var line := TSUI.hbox(4)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_child(TSIcon.make(l[0], 30))
		line.add_child(TSUI.label(l[1] if l[0] == "coin" or l[0] == "materials" else "x" + l[1], 22))
		v.add_child(line)
	v.add_child(TSUI.spacer(0, true))   # every bundle's button along the bottom
	v.add_child(_buy_button(_price(b), func(): Billing.purchase(b["product_id"])))
	return card


## A five-pack of one booster ("bomb", "swap" -- the Any Piece -- or "rocks") for coins. Buying
## one before its unlock level unlocks it early.
func _booster_card(id: String) -> Control:
	var card := TSUI.card(TSUI.CARD, 26, 14, 3)
	var row := TSUI.hbox(14)
	card.add_child(row)
	row.add_child(TSIcon.make(id, 90))
	var v := TSUI.vbox(2)
	TSUI.expand(v)
	row.add_child(v)
	v.add_child(TSUI.label("%s x%d" % [TSProfile.BOOSTER_NAMES[id][0], TSProfile.BOMB_PACK_AMOUNT], 28))
	v.add_child(TSUI.label("You have %d" % TSProfile.booster_count(id), 20, TSUI.MUTED))
	var cost := TSProfile.booster_pack_cost(id)
	var b := _buy_button(TSProfile.fmt_coins(cost), func():
		if TSProfile.coin_count < cost:
			return
		TSProfile.coin_count -= cost
		TSAnalytics.spent("Booster", str(id).capitalize(), cost)
		TSProfile.add_boosters(id, TSProfile.BOMB_PACK_AMOUNT)
		TSProfile.save()
		_celebrate()
		_refresh())
	b.custom_minimum_size.x = 200
	b.disabled = TSProfile.coin_count < cost
	# Paid in coins: butter with a coin on it, so it never reads as real money.
	TSUI.restyle(b, TSUI.BUTTER, 4)
	var coin := TSIcon.make("coin", 32)
	coin.position = Vector2(16, 0)
	coin.size = Vector2(32, 32)
	b.add_child(coin)
	b.resized.connect(func() -> void: coin.position.y = (b.size.y - 32.0) * 0.5 - 2.0)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("h_separation", 0)
	b.text = "     " + b.text
	row.add_child(b)
	return card


## A pack's picture (TSIcon's coin_pack or material_pack, by its size: 0 the
## free one, 5 the biggest), centred in its card.
func _pack_art(icon: String, tier: int) -> Control:
	var art := TSIcon.make(icon, 118, tier)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return art


## A ribbon over a card's art ("MOST POPULAR", "BEST VALUE"), or a blank of
## the same height so a row's cards line up.
func _ribbon(text: String, colour: Color) -> Control:
	if text == "":
		return TSUI.spacer(26)
	var pill := TSUI.pill(text, colour, 15, Color.WHITE)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return pill


## A daily pack, free: on mint, its heap, its amount large, what's left today
## and a pink Claim (or Watch Ad) button.
func _free_card(p: Dictionary) -> Control:
	var mats := p.has("materials")
	var card := TSUI.card(Color(0.86, 0.97, 0.88), 24, 10, 4)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := TSUI.vbox(4)
	card.add_child(v)
	TSProfile.roll_starter_claims()
	var left := _starter_left(mats)
	var claims := TSProfile.starter_material_claims if mats else TSProfile.starter_coin_claims
	v.add_child(_ribbon("FREE" if claims == 0 else "", TSUI.RED_DOT))
	v.add_child(_pack_art("material_pack" if mats else "coin_pack", 0))
	v.add_child(TSUI.label(TSProfile.fmt_coins(int(p["materials" if mats else "coins"])), 28, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(TSUI.label("materials" if mats else "coins", 18, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(TSUI.label("Back tomorrow" if left <= 0 else ("Free now, %d more later" % (left - 1) if claims == 0 else ("%d more today" % left if TSProfile.no_ads else "%d ad%s left today" % [left, "" if left == 1 else "s"])), 16, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(TSUI.spacer(0, true))
	var b := TSUI.button(_starter_button_text(claims, left), TSUI.PINK if left > 0 else TSUI.GREY, 24, Vector2(0, 62), 5)
	if b.text == "Watch Ad":
		TSUI.ad_icon(b)
	b.pressed.connect(func():
		_last_btn = b
		_on_starter(p))
	b.disabled = left <= 0
	v.add_child(b)
	return card


## A paid coins or materials pack: its heap, its amount, how much more it
## gives for the money than the smallest pack, and its price. The middle
## pack is the popular one; the biggest, the best value.
func _pack_card(p: Dictionary, kind: String, base: float) -> Control:
	var card := TSUI.card(TSUI.CARD, 24, 10, 3)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := TSUI.vbox(4)
	card.add_child(v)
	var amount := int(p[kind])
	var packs: Array = COIN_PACKS if kind == "coins" else MATERIAL_PACKS
	var at := packs.find(p)
	var ribbon := ""
	if at == 3:
		ribbon = "MOST POPULAR"
	elif at == packs.size() - 1:
		ribbon = "BEST VALUE"
	v.add_child(_ribbon(ribbon, TSUI.CORAL if at == 3 else TSUI.GOLD_DARK))
	v.add_child(_pack_art("coin_pack" if kind == "coins" else "material_pack", at))
	v.add_child(TSUI.label(TSProfile.fmt_coins(amount), 28, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	var more := roundi((_per_dollar(p, kind) / base - 1.0) * 100.0) if base > 0.0 else 0
	if more >= 5:
		var bonus := TSUI.pill("+%d%% more" % more, TSUI.MINT.lerp(Color.WHITE, 0.3), 16)
		bonus.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(bonus)
	else:
		v.add_child(TSUI.label(kind, 17, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(TSUI.spacer(0, true))
	v.add_child(_buy_button(_price(p), func(): Billing.purchase(p["product_id"])))
	return card


## Claims of a daily pack left today. Everyone gets the ad claims -- they're
## asked for, never pushed, so payers too -- and the No Ads pass skips the ads.
func _starter_left(materials := false) -> int:
	TSProfile.roll_starter_claims()
	return maxi(STARTER_PACK_LIMIT - (TSProfile.starter_material_claims if materials else TSProfile.starter_coin_claims), 0)


## A daily pack's button: Free first, then Watch Ad (or Claim, with No Ads).
static func _starter_button_text(claims: int, left: int) -> String:
	if claims == 0:
		return "Free"
	if left <= 0:
		return "Claimed"
	return "Claim" if TSProfile.no_ads else "Watch Ad"


## A daily pack (coins or materials): the first claim is free, the rest an ad
## each (no ad with the No Ads pass).
func _on_starter(p: Dictionary) -> void:
	var mats := p.has("materials")
	if _starter_left(mats) <= 0:
		return
	if (TSProfile.starter_material_claims if mats else TSProfile.starter_coin_claims) == 0 or TSProfile.no_ads:
		_grant_starter(p)
		_celebrate()
		_refresh()
		return
	_open_ad(p)


## One claim of a daily pack, counted against today's.
func _grant_starter(p: Dictionary) -> void:
	if p.has("materials"):
		TSProfile.starter_material_claims += 1
		TSProfile.add_materials(int(p["materials"]))
		TSAnalytics.earned("Shop", "DailyFree", 0, int(p["materials"]))
	else:
		TSProfile.starter_coin_claims += 1
		TSProfile.coin_count += int(p["coins"])
		TSAnalytics.earned("Shop", "DailyFree", int(p["coins"]))
	TSProfile.save()


## "1,000 coins" or "100 materials": what a daily pack gives.
static func _pack_text(p: Dictionary) -> String:
	if p.has("materials"):
		return "%s materials" % TSProfile.fmt_coins(int(p["materials"]))
	return "%s coins" % TSProfile.fmt_coins(int(p["coins"]))


func _celebrate() -> void:
	TSSfx.play("upgrade")
	if is_instance_valid(_last_btn) and TSProfile.coin_count <= _last_coins:
		TSFX.sparkle_burst(self, _last_btn)


func _on_purchase_result(_id: String, success: bool) -> void:
	if not is_inside_tree():
		return
	if success:
		_celebrate()
	elif not Billing.available() and is_instance_valid(_last_btn):
		TSUI.note(self, _last_btn, "The store isn't available yet -- check back soon!")
	_refresh()


# -- the daily pack's ad claims -------------------------------------------------------

func _open_ad(pack: Dictionary) -> void:
	_ad_pack = pack
	_ad_watching = false
	var box: VBoxContainer = _ad["box"]
	for c in box.get_children():
		c.queue_free()
	box.add_child(TSUI.title("Free Materials" if pack.has("materials") else "Free Coins", 44))
	var ic := TSIcon.make("ad", 120)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(ic)
	var status := TSUI.wrap(TSUI.label("Watch a short ad to earn %s." % _pack_text(pack), 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(status)
	var progress := TSUI.bar(TSUI.SKY, 26)
	progress.visible = false
	box.add_child(progress)
	var watch := TSUI.button("Watch Ad", TSUI.SKY, 28)
	TSUI.ad_icon(watch)
	var close := TSUI.button("Not now", TSUI.GREY, 24, Vector2(0, 60))
	watch.pressed.connect(func():
		if _ad_watching or Ads.is_busy():
			return
		_ad_watching = true
		watch.visible = false
		close.visible = false
		progress.visible = Ads.simulated
		status.text = "Ad playing..." if Ads.simulated else "Loading ad..."
		if Ads.simulated:
			create_tween().tween_property(progress, "value", 100.0, Ads.SIMULATED_SECONDS)
		Ads.rewarded_result.connect(func(earned: bool):
			if not is_inside_tree():
				return
			_ad_watching = false
			progress.visible = false
			close.visible = true
			if not earned:
				watch.visible = true
				status.text = "The ad didn't finish -- nothing this time."
				return
			_grant_starter(_ad_pack)
			status.text = "You earned %s!" % _pack_text(_ad_pack)
			close.text = "Done"
			_refresh(), CONNECT_ONE_SHOT)
		Ads.show_rewarded("shop_materials" if pack.has("materials") else "shop_coins"))
	close.pressed.connect(func():
		if not _ad_watching:
			TSUI.conceal(_ad["root"]))
	box.add_child(watch)
	box.add_child(close)
	TSUI.juice(box)
	TSUI.reveal(_ad["root"], _ad["panel"])


func on_back_requested() -> bool:
	if _ad["root"].visible:
		if not _ad_watching:
			TSUI.conceal(_ad["root"])
		return true
	return false
