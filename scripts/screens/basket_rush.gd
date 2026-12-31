extends "res://scripts/screens/fireworks_show.gd"

## Egg Hunt Meadow's bonus game, Basket Rush (TSBasketRushGame): the bonus
## game's screen with its own words, a spring meadow with a path down it, and a
## fanfare of eggs.


func words() -> Dictionary:
	return {
		"game": "basket_rush", "title": "Basket Rush", "ribbon": "Sort the eggs!", "go": "Start sorting!",
		"how": "Tap left or right to send each egg to the matching basket. Look out when the baskets swap!",
		"ace": "Sort every single one for an Ace: 2 bonus stars!",
		"later": "The next basket rush comes after a few more levels!", "over": "The eggs are all packed away. See you next time!",
		"good": "Great sorting!", "count": "%d of %d eggs sorted",
	}


func _make_game() -> Control:
	return TSBasketRushGame.new()


func _make_demo() -> Control:
	return Sort.new()


func _burst(at: Vector2, c: int) -> void:
	game.spray(at, TSEggStackGame.COLOURS[c % 5], 16)


## An Ace: a big egg of little ones.
func _salute() -> void:
	var egg := TSEggStackGame.egg_points(game.sky.get_center(), 170.0)
	for i in egg.size():
		game.spray(egg[i], TSEggStackGame.COLOURS[i % 5], 3)


func _draw_back() -> void:
	var w := size.x
	var h := size.y
	var g := _ground()
	var t := Time.get_ticks_msec() / 1000.0
	var far := TSUI.safe_top() + 250.0   # where the sky meets the meadow
	var top := Color(0.56, 0.76, 0.96)
	var low := Color(1.0, 0.93, 0.95)
	_back.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, far + 20.0), Vector2(0, far + 20.0)]), PackedColorArray([top, top, low, low]))
	for k in 4:
		TSCupidsArrowGame.draw_cloud(_back, Vector2(fposmod(k * 230.0 + t * (6.0 + k), w + 260.0) - 130.0, far - 70.0 - 34.0 * (k % 2)), 46.0 + 8.0 * (k % 3), Color(1, 1, 1, 0.85), false)
	var bands := [[far, 14.0, 1.2, 0.6, Color(0.76, 0.90, 0.60)], [lerpf(far, g, 0.4), 18.0, 1.0, 2.4, Color(0.69, 0.87, 0.55)], [g - 6.0, 14.0, 1.3, 1.0, Color(0.52, 0.76, 0.46)]]
	for i in bands.size():
		var band: Array = bands[i]
		var edge := PackedVector2Array()
		for k in 41:
			var x := w * k / 40.0
			edge.append(Vector2(x, float(band[0]) + sin(x / w * TAU * float(band[2]) + float(band[3])) * float(band[1])))
		if i == bands.size() - 1:   # the path, and the flowers either side, before the near bank
			_draw_path()
			_draw_flowers(far, g, t)
		var pts := edge.duplicate()
		pts.append(Vector2(w, h))
		pts.append(Vector2(0, h))
		_back.draw_colored_polygon(pts, band[4])
		if i != 1:
			_back.draw_polyline(edge, TSUI.INK, 4.0, true)
	_draw_shadows()


## The path the eggs roll down, wider toward the front.
func _draw_path() -> void:
	if not is_instance_valid(game):
		return
	for coat: Array in [[7.0, TSUI.INK], [0.0, Color(0.96, 0.86, 0.66)]]:
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		for k in 25:
			var u := k / 24.0
			var p: Vector2 = game.path(u)
			var half := lerpf(26.0, 50.0, u) + float(coat[0]) * 0.6
			left.append(p + Vector2(-half, 0))
			right.append(p + Vector2(half, 0))
		var end: Vector2 = game.path(1.0)
		for k in 9:   # a round end
			left.append(end + Vector2.from_angle(PI - PI * k / 8.0) * Vector2(50.0 + float(coat[0]) * 0.6, 36.0 + float(coat[0]) * 0.6))
		right.reverse()
		left.append_array(right)
		_back.draw_colored_polygon(left, coat[1])
	for k in 9:
		_back.draw_circle(game.path(0.08 + 0.11 * k) + Vector2(14.0 if k % 2 == 0 else -16.0, 0), 4.0, Color(0.88, 0.75, 0.54), true, -1.0, true)


func _draw_flowers(far: float, g: float, t: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for k in 14:
		var y := lerpf(far + 80.0, g - 200.0, k / 13.0)
		var u := clampf(inverse_lerp(far, g - 120.0, y), 0.0, 1.0)
		var side := -1.0 if k % 2 == 0 else 1.0
		var x := size.x * 0.5 + side * rng.randf_range(150.0, maxf(size.x * 0.5 - 24.0, 170.0))
		TSEggStackGame.draw_tulip(_back, Vector2(x, y), lerpf(30.0, 52.0, u), TSEggStackGame.COLOURS[k % 5].lerp(Color.WHITE, 0.2), sin(t * 1.5 + k) * 3.0)


## The start card's picture: a pink egg sent left, a blue one right.
class Sort extends Control:
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	func _process(delta: float) -> void:
		_t = fmod(_t + delta, 2.8)
		queue_redraw()

	func _draw() -> void:
		draw_style_box(TSUI.sb(Color(0.76, 0.90, 0.60), 20, 3, 0, 0), Rect2(Vector2.ZERO, size))
		var y := size.y - 48.0
		var c := 0 if _t < 1.4 else 1
		var u := fmod(_t, 1.4)
		var way := -1.0 if c == 0 else 1.0
		for k in 2:
			TSBasketRushGame.draw_basket(self, Vector2(size.x * (0.2 + 0.6 * k), y), 38.0, k)
		var mid := Vector2(size.x * 0.5, y - 2.0)
		if u < 0.75:
			TSEggStackGame.draw_egg(self, Vector2(mid.x, lerpf(-24.0, mid.y, u / 0.75)), 16.0, TSBasketRushGame.COLOURS[c], c)
		elif u < 1.05:
			var v := (u - 0.75) / 0.3
			TSEggStackGame.draw_egg(self, Vector2(mid.x + way * size.x * 0.3 * v, mid.y - sin(v * PI) * 34.0), 16.0, TSBasketRushGame.COLOURS[c], c, way * v * 4.0)
		if u > 0.6 and u < 1.0:
			var tip := Vector2(mid.x + way * size.x * 0.41, size.y * 0.42)
			draw_circle(tip, 14.0, TSUI.INK, true, -1.0, true)
			draw_circle(tip, 11.0, Color(1.0, 0.9, 0.8), true, -1.0, true)
