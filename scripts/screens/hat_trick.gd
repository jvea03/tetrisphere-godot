extends "res://scripts/screens/dance_off.gd"

## Lucky Clover's daily game, Hat Trick (TSHatTrickGame): the daily game's
## screen with its own words, sky and picture, and a pill for each round.


func words() -> Dictionary:
	return {
		"game": "hat_trick", "title": "Hat Trick", "ribbon": "Find the clover!",
		"how": "Watch which hat the clover hides under, follow it as they shuffle, then tap it!",
		"each": "%d coins a find" % TSDailyGame.COINS_EACH,
		"all": "Find it all %d times for %d bonus coins. The hats get quicker!" % [TSDailyGame.TRIES, TSDailyGame.COINS_ALL],
		"left": "Games left today: %d", "go": "Shuffle!", "again": "Play again",
		"none": "That's all for today. Come back tomorrow for more hats!",
		"tomorrow": "Come back tomorrow for %d more games!" % TSDailyGame.PLAYS,
		"good": "Good eye!", "perfect": "Perfect eye!", "count": "Clovers found: %d of %d",
	}


func _sky() -> PackedColorArray:
	return PackedColorArray([Color(0.22, 0.50, 0.42), Color(0.62, 0.84, 0.56)])


func music_mode() -> String:
	return "menu"


func _make_demo() -> Control:
	return Hats.new()


func _make_game() -> Control:
	var g := TSHatTrickGame.new()
	g.setup(_critter("Clover"), _critter("Gold Keeper"))
	g.shot.connect(_on_shot)
	g.your_turn.connect(func() -> void: _say("Which hat?"))
	g.finished.connect(_on_finished)
	_heart.set_icon("hat")
	return g


func _on_start() -> void:
	super()
	if _running:
		_say("Watch closely!")


## A pill for the round: green if it was found, dark if not.
func _on_shot(n: int, hit: bool) -> void:
	_pips[n - 1].add_theme_stylebox_override("panel", TSUI.sb(TSHatTrickGame.GREEN if hit else TSUI.INK, 9, 2, 0, 0))
	_coins_label.text = TSProfile.fmt_coins(TSDailyGame.coins_for(game.rounds))
	_say("Found it!" if hit else "Not that one!")
	if n < TSDailyGame.TRIES:
		create_tween().tween_callback(func() -> void:
			if _running and game.state != TSHatTrickGame.PICK:
				_say("Watch closely!")).set_delay(TSHatTrickGame.REVEAL)


## The start card's picture: the clover under a hat, the hats swapping, and a
## finger on the right one.
class Hats extends Control:
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t = fmod(_t + delta, 3.6)
		queue_redraw()

	func _draw() -> void:
		draw_style_box(TSUI.sb(Color(0.74, 0.90, 0.68), 20, 3, 0, 0), Rect2(Vector2.ZERO, size))
		var px := 74.0
		var xs := [size.x * 0.5 - 110.0, size.x * 0.5, size.x * 0.5 + 110.0]
		var y := size.y - 12.0
		var u := smoothstep(1.1, 1.8, _t)
		var up := smoothstep(0.0, 0.15, _t) * (1.0 - smoothstep(0.7, 0.9, _t)) + smoothstep(2.5, 2.65, _t)
		var from := Vector2(lerpf(xs[0], xs[2], u), y)
		if up > 0.05:
			TSFourLeafGame.draw_clover(self, from + Vector2(0, -22), 17.0, 4, TSFourLeafGame.COLOURS[0])
		TSHatTrickGame.draw_hat(self, Vector2(lerpf(xs[2], xs[0], u), y - sin(u * PI) * 12.0), px)
		TSHatTrickGame.draw_hat(self, Vector2(xs[1], y), px)
		TSHatTrickGame.draw_hat(self, from + Vector2(0, -up * 34.0 + sin(u * PI) * 6.0), px, up * 0.12)
		if _t > 2.1 and _t < 2.9:
			var tip := Vector2(xs[2] + 14.0, y - 26.0)
			draw_circle(tip, 15.0, TSUI.INK, true, -1.0, true)
			draw_circle(tip, 12.0, Color(1.0, 0.9, 0.8), true, -1.0, true)
