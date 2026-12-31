extends "res://scripts/screens/fireworks_show.gd"

## Valentine's bonus game, Candy Heart Catch (TSCandyCatchGame): the bonus
## game's screen with its own words, a rosy dusk over the hills, and a fanfare
## of hearts.

const SCENE_HILLS := [Color(0.90, 0.58, 0.74), Color(0.80, 0.48, 0.68), Color(0.66, 0.38, 0.60)]


func words() -> Dictionary:
	return {
		"game": "candy_catch", "title": "Candy Heart Catch", "ribbon": "It's raining candy!", "go": "Start catching!",
		"how": "Slide the basket to catch the falling candy hearts. Dodge the cracked ones!",
		"ace": "Catch every single one for an Ace: 2 bonus stars!",
		"later": "The next candy rain comes after a few more levels!", "over": "The candy rain is over. See you next time!",
		"good": "Sweet catch!", "count": "%d of %d candy hearts",
	}


func _make_game() -> Control:
	return TSCandyCatchGame.new()


func _make_demo() -> Control:
	return Basket.new()


func _burst(at: Vector2, c: int) -> void:
	game.spray(at, TSCandyCatchGame.COLOURS[c], 16)


## An Ace: a big heart of little ones.
func _salute() -> void:
	for p in TSCupidsArrowGame.heart_points(game.sky.get_center(), 190.0):
		game.spray(p, TSCandyCatchGame.COLOURS[randi() % 5], 3)


func _draw_back() -> void:
	var w := size.x
	var h := size.y
	var g := _ground()
	var t := Time.get_ticks_msec() / 1000.0
	var top := Color(0.46, 0.34, 0.70)
	var mid := Color(0.96, 0.58, 0.74)
	var low := Color(1.0, 0.86, 0.76)
	_back.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, g * 0.6), Vector2(0, g * 0.6)]), PackedColorArray([top, top, mid, mid]))
	_back.draw_polygon(PackedVector2Array([Vector2(0, g * 0.6), Vector2(w, g * 0.6), Vector2(w, h), Vector2(0, h)]), PackedColorArray([mid, mid, low, low]))
	if _flash > 0.0:
		_back.draw_rect(Rect2(0, 0, w, h), Color(TSCandyCatchGame.COLOURS[_flash_colour], 0.08 * _flash))
	for k in 6:   # the clouds the candy comes from, and a few lower down
		var x := fposmod(k * 173.0 + t * (6.0 + k % 3), w + 260.0) - 130.0
		TSCupidsArrowGame.draw_cloud(_back, Vector2(x, TSUI.safe_top() + 190.0 + (k % 2) * 70.0 + (k / 4) * 190.0), 70.0 + 12.0 * (k % 3), Color(1.0, 0.93, 0.96, 0.75 if k < 4 else 0.35), false)
	for i in HILLS.size():
		var edge := PackedVector2Array()
		for k in 41:
			var x := w * k / 40.0
			edge.append(Vector2(x, _hill_y(HILLS[i], x)))
		if i == 1:
			_draw_cabins(HILLS[i], t)
		var pts := edge.duplicate()
		pts.append(Vector2(w, h))
		pts.append(Vector2(0, h))
		_back.draw_colored_polygon(pts, SCENE_HILLS[i])
		_back.draw_polyline(edge, TSUI.INK, 4.0, true)
		if i > 0:   # rose bushes along it
			for k in 6:
				var x := w * (0.05 + 0.18 * k + 0.07 * i)
				var c := Vector2(x, _hill_y(HILLS[i], x) + 6.0)
				_back.draw_circle(c, 23.0, TSUI.INK, true, -1.0, true)
				_back.draw_circle(c, 19.5, Color(0.47, 0.70, 0.50), true, -1.0, true)
				for r in 6:   # roses, one in the middle and five round it
					var at := c + (Vector2.ZERO if r == 5 else Vector2.from_angle(TAU * r / 5.0 - PI * 0.5) * 12.0)
					_back.draw_circle(at, 5.0, Color(0.93, 0.36, 0.52), true, -1.0, true)
					_back.draw_circle(at, 2.2, Color(1.0, 0.7, 0.8), true, -1.0, true)
	_draw_shadows()


## The start card's picture: the basket sliding under each falling heart, and
## out of the way of a cracked one.
class Basket extends Control:
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	func _process(delta: float) -> void:
		_t = fmod(_t + delta, 3.0)
		queue_redraw()

	func _draw() -> void:
		draw_style_box(TSUI.sb(Color(1.0, 0.8, 0.86), 20, 3, 0, 0), Rect2(Vector2.ZERO, size))
		var w := size.x
		var stops := [w * 0.25, w * 0.6, w * 0.25]
		var k := int(_t)
		var u := smoothstep(0.1, 0.75, _t - k)
		var x := lerpf(stops[(k + 2) % 3], stops[k], u)
		var fall := (_t - k)
		TSCandyCatchGame.draw_candy(self, Vector2(stops[k], lerpf(-24.0, size.y - 46.0, fall)), 17.0, TSCandyCatchGame.COLOURS[k], 0.15)
		if k == 1 or k == 2:
			TSCandyCatchGame.draw_candy(self, Vector2(w * 0.86, lerpf(-24.0, size.y + 24.0, (_t - 1.0) / 2.0)), 17.0, Color.WHITE, -0.15, true)
		TSCandyCatchGame.draw_basket(self, Vector2(x, size.y - 46.0), 46.0, 0.4)
