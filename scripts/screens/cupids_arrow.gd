extends "res://scripts/screens/dance_off.gd"

## Valentine's daily game, Cupid's Arrow (TSCupidsArrowGame): the daily game's
## screen with its own words, sky and picture, and a pill for each arrow.


func words() -> Dictionary:
	return {
		"game": "cupids_arrow", "title": "Cupid's Arrow", "ribbon": "Pop the hearts!",
		"how": "Drag to aim, then let go to shoot. The hearts keep moving, so aim ahead of them!",
		"each": "%d coins a heart" % TSDailyGame.COINS_EACH,
		"all": "Hit with all %d arrows for %d bonus coins. Watch out for rain clouds!" % [TSDailyGame.TRIES, TSDailyGame.COINS_ALL],
		"left": "Rounds left today: %d", "go": "Take aim!", "again": "Shoot again",
		"none": "That's all for today. Come back tomorrow for more arrows!",
		"tomorrow": "Come back tomorrow for %d more rounds!" % TSDailyGame.PLAYS,
		"good": "Sweet shooting!", "perfect": "Perfect aim!", "count": "Hearts popped: %d of %d",
	}


func _sky() -> PackedColorArray:
	return PackedColorArray([Color(0.62, 0.42, 0.74), Color(1.0, 0.72, 0.8)])


func music_mode() -> String:
	return "menu"


func _make_demo() -> Control:
	return Aim.new()


func _make_game() -> Control:
	var g := TSCupidsArrowGame.new()
	g.setup(_critter("Cupid"))
	g.shot.connect(_on_shot)
	g.finished.connect(_on_finished)
	_heart.set_icon("cupid")
	return g


func _on_start() -> void:
	super()
	if _running:
		_status.text = TSLang.t("Arrows left: %d") % TSDailyGame.TRIES


## A pill for the arrow: its colour if it hit, dark if it went by.
func _on_shot(n: int, hit: bool) -> void:
	var c: Color = TSCupidsArrowGame.COLOURS[0] if hit else TSUI.INK
	_pips[n - 1].add_theme_stylebox_override("panel", TSUI.sb(c, 9, 2, 0, 0))
	_coins_label.text = TSProfile.fmt_coins(TSDailyGame.coins_for(game.rounds))
	_status.text = TSLang.t("Arrows left: %d") % (TSDailyGame.TRIES - n)


## The start card's picture: a finger drags the aim ahead of a heart, and pops it.
class Aim extends Control:
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t = fmod(_t + delta, 3.0)
		queue_redraw()

	func _draw() -> void:
		draw_style_box(TSUI.sb(Color(1.0, 0.8, 0.86), 20, 3, 0, 0), Rect2(Vector2.ZERO, size))
		var from := Vector2(70.0, size.y - 26.0)
		var meet := Vector2(size.x - 130.0, 36.0)
		var dir := (meet - from).normalized()
		var gone := _t > 2.0
		if not gone:
			TSCupidsArrowGame.draw_heart(self, meet + Vector2((_t - 2.0) * 90.0, 0), 24.0, TSCupidsArrowGame.COLOURS[0])
		else:
			for k in 8:
				var out := Vector2.from_angle(TAU * k / 8.0) * (_t - 2.0) * 90.0
				draw_colored_polygon(TSCupidsArrowGame.heart_points(meet + out, maxf(8.0 * (3.0 - _t), 2.0)), TSCupidsArrowGame.COLOURS[k % 2])
		if _t < 1.6:   # aiming: the line, and the finger on it
			var u := minf(_t / 0.9, 1.0)
			var d := Vector2.from_angle(lerpf(-1.2, dir.angle(), u))
			for k in 8:
				draw_circle(from + d * (70.0 + 30.0 * k), 4.0, Color.WHITE, true, -1.0, true)
			TSCupidsArrowGame.draw_arrow(self, from + d * 52.0, d, 50.0)
			var tip := from + d * 190.0 + Vector2(6, 12)
			draw_circle(tip, 14.0, TSUI.INK, true, -1.0, true)
			draw_circle(tip, 11.0, Color(1.0, 0.9, 0.8), true, -1.0, true)
		elif not gone:
			TSCupidsArrowGame.draw_arrow(self, from.lerp(meet, 0.15 + (_t - 1.6) / 0.4 * 0.8), dir, 50.0)
