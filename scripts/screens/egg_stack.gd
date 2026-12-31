extends "res://scripts/screens/dance_off.gd"

## Egg Hunt Meadow's daily game, Egg Stack (TSEggStackGame): the daily game's
## screen with its own words, sky and picture, and a pill for each egg.


func words() -> Dictionary:
	return {
		"game": "egg_stack", "title": "Egg Stack", "ribbon": "Stack them up!",
		"how": "Tap to drop the egg when it's right above the tower. If it misses, it rolls away!",
		"each": "%d coins an egg" % TSDailyGame.COINS_EACH,
		"all": "Stack all %d eggs for %d bonus coins. They swing faster and faster!" % [TSDailyGame.TRIES, TSDailyGame.COINS_ALL],
		"left": "Towers left today: %d", "go": "Start stacking!", "again": "Stack again",
		"none": "That's all for today. Come back tomorrow for more eggs!",
		"tomorrow": "Come back tomorrow for %d more towers!" % TSDailyGame.PLAYS,
		"good": "What a tower!", "perfect": "Perfect tower!", "count": "Eggs stacked: %d of %d",
	}


func _sky() -> PackedColorArray:
	return PackedColorArray([Color(0.44, 0.62, 0.86), Color(0.98, 0.80, 0.88)])


func music_mode() -> String:
	return "menu"


func _make_demo() -> Control:
	return Drop.new()


func _make_game() -> Control:
	var g := TSEggStackGame.new()
	g.setup(_critter("Lambkin"), _critter("Eggbert"))
	g.shot.connect(_on_shot)
	g.finished.connect(_on_finished)
	_heart.set_icon("egg_stack")
	return g


func _on_start() -> void:
	super()
	if _running:
		_status.text = TSLang.t("Eggs left: %d") % TSDailyGame.TRIES


## A pill for the egg: its colour if it stands, dark if it rolled away.
func _on_shot(n: int, hit: bool) -> void:
	var c: Color = TSEggStackGame.COLOURS[(n - 1) % TSEggStackGame.COLOURS.size()] if hit else TSUI.INK
	_pips[n - 1].add_theme_stylebox_override("panel", TSUI.sb(c, 9, 2, 0, 0))
	_coins_label.text = TSProfile.fmt_coins(TSDailyGame.coins_for(game.rounds))
	_status.text = TSLang.t("Eggs left: %d") % (TSDailyGame.TRIES - n)


## The start card's picture: an egg swinging over another, let go as it passes.
class Drop extends Control:
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	func _process(delta: float) -> void:
		_t = fmod(_t + delta, 3.0)
		queue_redraw()

	func _draw() -> void:
		draw_style_box(TSUI.sb(Color(0.78, 0.89, 0.98), 20, 3, 0, 0), Rect2(Vector2.ZERO, size))
		var mid := size.x * 0.5
		var low := size.y - 28.0
		draw_line(Vector2(mid - 60, size.y - 6), Vector2(mid + 60, size.y - 6), TSUI.INK, 5.0, true)
		TSEggStackGame.draw_egg(self, Vector2(mid, low), 16.0, TSEggStackGame.COLOURS[1], 1)
		var x := mid + cos(minf(_t, 1.5) * PI / 1.0) * 120.0   # over the middle at 1.5 s
		var y := lerpf(26.0, low - 40.0, clampf((_t - 1.5) / 0.25, 0.0, 1.0) ** 2)
		TSCupidsArrowGame.draw_cloud(self, Vector2(x, 6), 26.0, Color.WHITE)
		TSEggStackGame.draw_egg(self, Vector2(x, y), 16.0, TSEggStackGame.COLOURS[0], 0)
		if _t > 1.3 and _t < 1.9:
			var tip := Vector2(size.x * 0.84, size.y * 0.6)
			draw_circle(tip, 15.0, TSUI.INK, true, -1.0, true)
			draw_circle(tip, 12.0, Color(1.0, 0.9, 0.8), true, -1.0, true)
			if _t > 1.5:
				draw_arc(tip, 15.0 + (_t - 1.5) * 40.0, 0, TAU, 24, Color(1, 1, 1, 0.9), 3.0, true)
