extends Node
## Every menu screen in Spanish and French on a 720-wide phone: lists what makes
## one wider than the screen. Run: Godot --headless --path . res://tests/lang_width_test.tscn

const SCREENS := ["home", "shop", "collection", "battle_pass", "hunt", "streak", "leaderboard", "snowball", "clubs", "dance_off", "cupids_arrow", "candy_catch", "hat_trick", "four_leaf", "egg_stack", "basket_rush", "frog_hop", "butterfly_loop"]


func _ready() -> void:
	TSProfile.use_test_profile(30)
	var bad := 0
	var english := {}   # Home's buttons are wider than this counts, in English too
	for lang in ["en", "es", "fr"]:
		TSLang.apply(lang)
		for s in SCREENS:
			var screen: Control = load("res://scenes/%s.tscn" % s).instantiate()
			add_child(screen)
			for _i in 5:
				await get_tree().process_frame
			var wide := _widest(screen, 720.0)
			if lang == "en":
				english[s] = wide != ""
			elif wide != "" and not english[s]:
				bad += 1
				print("WIDE  %s %s: %s" % [lang, s, wide])
			screen.queue_free()
			await get_tree().process_frame
		# The win card's ad button, with a big win on it (a screen of its own: main.tscn).
		var ad := TSUI.button(TSAdReward.text("Double Coins (+%s)" % TSProfile.fmt_coins(12345)), TSUI.SKY, 28, Vector2(0, 76))
		TSUI.ad_icon(ad)
		add_child(ad)
		await get_tree().process_frame
		print("%s win ad button: %d wide" % [lang, ad.get_combined_minimum_size().x])
		if ad.get_combined_minimum_size().x > 640.0:
			bad += 1
			print("WIDE  %s win card: %s" % [lang, _words(ad)])
		ad.queue_free()
	print("ALL PASSED" if bad == 0 else "%d failure(s)" % bad)
	get_tree().quit(1 if bad else 0)


## The innermost visible control past the right edge, among those laid out by containers.
func _widest(c: Control, limit: float) -> String:
	var found := ""
	for k in c.get_children():
		if k is Control and (k as Control).visible and not k is ScrollContainer:
			var deeper := _widest(k, limit)
			if deeper != "":
				found = deeper
	if found == "" and c.get_parent() is Container and c.get_combined_minimum_size().x > limit - 36.0:
		found = "%s needs %d: %s" % [c.get_class(), c.get_combined_minimum_size().x, _words(c).left(160)]
	return found


func _words(c: Node) -> String:
	var out := ""
	if c is Label or c is Button:
		out = TSLang.t(c.get("text")) + " / "
	for k in c.get_children():
		out += _words(k)
	return out
