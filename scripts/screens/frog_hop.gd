extends "res://scripts/screens/dance_off.gd"

## Rainforest Retreat's daily game, Frog Hop (TSFrogHopGame): the daily game's
## screen with its own words, sky and picture, and a pill for each leap.


func words() -> Dictionary:
	return {
		"game": "frog_hop", "title": "Frog Hop", "ribbon": "Cross the river!",
		"how": "Hold to power up the jump, then let go to land on the next lily pad!",
		"each": "%d coins a landing" % TSDailyGame.COINS_EACH,
		"all": "Land all %d jumps for %d bonus coins. The pads get smaller!" % [TSDailyGame.TRIES, TSDailyGame.COINS_ALL],
		"left": "Crossings left today: %d", "go": "Hop to it!", "again": "Hop again",
		"none": "That's all for today. Come back tomorrow for more hops!",
		"tomorrow": "Come back tomorrow for %d more crossings!" % TSDailyGame.PLAYS,
		"good": "Nice hopping!", "perfect": "Perfect hopping!", "count": "Jumps landed: %d of %d",
	}


func _sky() -> PackedColorArray:
	return PackedColorArray([Color(0.14, 0.38, 0.32), Color(0.50, 0.76, 0.52)])


func music_mode() -> String:
	return "menu"


func _make_demo() -> Control:
	return Leap.new()


func _make_game() -> Control:
	var g := TSFrogHopGame.new()
	g.setup(_critter("Ribbit"), [_critter("Fern"), _critter("Toucan")] as Array[int])
	g.shot.connect(_on_shot)
	g.finished.connect(_on_finished)
	_heart.set_icon("frog_hop")
	return g


func _on_start() -> void:
	super()
	if _running:
		_status.text = TSLang.t("Jumps left: %d") % TSDailyGame.TRIES


## A pill for the leap: green if it landed, dark if it splashed.
func _on_shot(n: int, hit: bool) -> void:
	_pips[n - 1].add_theme_stylebox_override("panel", TSUI.sb(Color(0.50, 0.82, 0.44) if hit else TSUI.INK, 9, 2, 0, 0))
	_coins_label.text = TSProfile.fmt_coins(TSDailyGame.coins_for(game.rounds))
	_status.text = TSLang.t("Jumps left: %d") % (TSDailyGame.TRIES - n)


## The start card's picture: a finger held down as the dots reach out to the
## next pad, then let go.
class Leap extends Control:
	var _t := 0.0
	var _frog := 0

	func _init() -> void:
		for i in TSProfile.CRITTERS.size():
			if TSProfile.critter_key(i) == "Ribbit":
				_frog = i
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	func _process(delta: float) -> void:
		_t = fmod(_t + delta, 2.8)
		queue_redraw()

	func _draw() -> void:
		draw_style_box(TSUI.sb(Color(0.56, 0.84, 0.84), 20, 3, 0, 0), Rect2(Vector2.ZERO, size))
		var from := Vector2(size.x * 0.2, size.y - 22.0)
		var far := size.x * 0.42
		TSFrogHopGame.draw_pad(self, from, 40.0, false)
		TSFrogHopGame.draw_pad(self, from + Vector2(far, 0), 40.0, true, true)
		var at := from
		if _t < 1.4:
			var reach := far * clampf((_t - 0.3) / 1.0, 0.0, 1.0)
			for k in int(reach / 20.0):
				var u := (k + 1) / (reach / 20.0)
				draw_circle(from + Vector2(reach * u, -sin(u * PI) * 48.0), 4.0, Color.WHITE, true, -1.0, true)
		else:
			var u := clampf((_t - 1.4) / 0.4, 0.0, 1.0)
			at = from + Vector2(far * u, -sin(u * PI) * 48.0)
		draw_texture_rect(TSProfile.critter_art(_frog), Rect2(at + Vector2(-25, -46), Vector2(50, 50)), false)
		var tip := Vector2(size.x * 0.88, size.y * 0.55)
		var held := _t > 0.3 and _t < 1.4
		if held:
			draw_arc(tip, 21.0, -PI * 0.5, -PI * 0.5 + TAU * (_t - 0.3) / 1.1, 24, Color.WHITE, 5.0, true)
		draw_circle(tip, 14.0 if held else 16.0, TSUI.INK, true, -1.0, true)
		draw_circle(tip, 11.0 if held else 13.0, Color(1.0, 0.9, 0.8), true, -1.0, true)
