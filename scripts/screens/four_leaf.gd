extends "res://scripts/screens/fireworks_show.gd"

## Lucky Clover's bonus game, Four-Leaf Frenzy (TSFourLeafGame): the bonus
## game's screen with its own words, a green meadow under a rainbow, and a
## fanfare of clovers.


func words() -> Dictionary:
	return {
		"game": "four_leaf", "title": "Four-Leaf Frenzy", "ribbon": "Feeling lucky?", "go": "Start picking!",
		"how": "Tap the four-leaf clovers before they fold away. Leave the three-leaf ones!",
		"ace": "Pick every single one for an Ace: 2 bonus stars!",
		"later": "The next clover patch comes after a few more levels!", "over": "The clovers have gone to sleep. See you next time!",
		"good": "Lucky you!", "count": "%d of %d four-leaf clovers",
	}


func _make_game() -> Control:
	return TSFourLeafGame.new()


func _make_demo() -> Control:
	return Pick.new()


## The clovers grow right down to the critters' feet.
func _layout() -> void:
	super()
	if is_instance_valid(game):
		game.sky.size.y += 90.0


func _burst(at: Vector2, c: int) -> void:
	game.spray(at, TSFourLeafGame.COLOURS[c % 4], 16)


## An Ace: a big four-leaf clover of little ones.
func _salute() -> void:
	var mid: Vector2 = game.sky.get_center()
	for k in 4:
		var d := Vector2.from_angle(TAU * (k + 0.5) / 4.0)
		var leaf := TSCupidsArrowGame.heart_points(mid + d * 120.0, 100.0, d.angle() + PI * 0.5)
		for i in range(0, leaf.size(), 2):
			game.spray(leaf[i], TSFourLeafGame.COLOURS[k], 2)


func _draw_back() -> void:
	var w := size.x
	var h := size.y
	var g := _ground()
	var t := Time.get_ticks_msec() / 1000.0
	var far := TSUI.safe_top() + 270.0   # where the sky meets the meadow
	var top := Color(0.50, 0.77, 0.95)
	var low := Color(0.90, 0.97, 0.88)
	_back.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, far), Vector2(0, far)]), PackedColorArray([top, top, low, low]))
	TSHatTrickGame.draw_rainbow(_back, Vector2(w * 0.5, far + 60.0), w * 0.46, 16.0, 0.4)
	for k in 3:
		TSCupidsArrowGame.draw_cloud(_back, Vector2(fposmod(k * 260.0 + t * (6.0 + k), w + 260.0) - 130.0, far - 90.0 + 22.0 * (k % 2)), 50.0, Color(1, 1, 1, 0.8), false)
	# The meadow in broad bands, lighter toward the back.
	var bands := [[far, 16.0, 1.2, 0.6, Color(0.70, 0.88, 0.56)], [lerpf(far, g, 0.35), 20.0, 1.0, 2.4, Color(0.64, 0.85, 0.52)], [lerpf(far, g, 0.7), 18.0, 1.4, 4.0, Color(0.57, 0.80, 0.48)], [g - 6.0, 14.0, 1.3, 1.0, Color(0.44, 0.70, 0.42)]]
	for i in bands.size():
		var band: Array = bands[i]
		var edge := PackedVector2Array()
		for k in 41:
			var x := w * k / 40.0
			edge.append(Vector2(x, float(band[0]) + sin(x / w * TAU * float(band[2]) + float(band[3])) * float(band[1])))
		var pts := edge.duplicate()
		pts.append(Vector2(w, h))
		pts.append(Vector2(0, h))
		_back.draw_colored_polygon(pts, band[4])
		if i == 0 or i == bands.size() - 1:
			_back.draw_polyline(edge, TSUI.INK, 4.0, true)
	if _flash > 0.0:
		_back.draw_rect(Rect2(0, far, w, g - far), Color(1.0, 0.95, 0.6, 0.10 * _flash))
	var rng := RandomNumberGenerator.new()   # tufts of grass and tiny flowers, faint enough not to look like clovers
	rng.seed = 5
	for k in 46:
		var p := Vector2(rng.randf() * w, rng.randf_range(far + 36.0, g - 20.0))
		if k % 4 == 0:
			_back.draw_circle(p, 4.5, Color(1, 1, 1, 0.75), true, -1.0, true)
			_back.draw_circle(p, 2.0, Color(1.0, 0.86, 0.4), true, -1.0, true)
			continue
		for b in 3:
			_back.draw_line(p, p + Vector2((b - 1) * 6.0 + sin(t * 1.5 + k) * 2.0, -12.0), Color(0.40, 0.68, 0.38, 0.55), 3.0, true)
	_draw_shadows()


## The start card's picture: a three-leaf left alone, a four-leaf picked.
class Pick extends Control:
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t = fmod(_t + delta, 2.6)
		queue_redraw()

	func _draw() -> void:
		draw_style_box(TSUI.sb(Color(0.70, 0.88, 0.56), 20, 3, 0, 0), Rect2(Vector2.ZERO, size))
		var y := size.y * 0.5
		for k in 4:
			var at := Vector2(size.x * (0.17 + 0.22 * k), y - 4.0)
			var four := k == 2
			if four and _t > 1.3:
				for b in 6:
					var d := Vector2.from_angle(TAU * b / 6.0) * (_t - 1.3) * 70.0
					TSFourLeafGame.draw_clover(self, at + d, maxf(9.0 * (2.3 - _t), 0.0), 4, Color(1.0, 0.85, 0.35), 0.0, false)
				continue
			TSFourLeafGame.draw_clover(self, at, 32.0 * minf(_t / 0.25, 1.0), 4 if four else 3, TSFourLeafGame.COLOURS[k], 0.25 * (k - 1) + sin(_t * 2.4 + k) * 0.06)
		if _t > 0.8 and _t < 1.6:
			var tip := Vector2(size.x * 0.61 + 12.0, y + 16.0 + (6.0 if _t < 1.15 else 0.0))
			draw_circle(tip, 15.0, TSUI.INK, true, -1.0, true)
			draw_circle(tip, 12.0, Color(1.0, 0.9, 0.8), true, -1.0, true)
