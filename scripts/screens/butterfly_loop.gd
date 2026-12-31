extends "res://scripts/screens/fireworks_show.gd"

## Rainforest Retreat's bonus game, Butterfly Loop (TSButterflyLoopGame): the
## bonus game's screen with its own words, a clearing under the canopy, and a
## fanfare of butterflies.


func words() -> Dictionary:
	return {
		"game": "butterfly_loop", "title": "Butterfly Loop", "ribbon": "Round them up!", "go": "Start looping!",
		"how": "Draw a circle around the butterflies to catch them. Keep the bees out of it!",
		"ace": "Catch every single butterfly for an Ace: 2 bonus stars!",
		"later": "The next butterflies come after a few more levels!", "over": "The butterflies have flown home. See you next time!",
		"good": "Lovely looping!", "count": "%d of %d butterflies",
	}


func _make_game() -> Control:
	return TSButterflyLoopGame.new()


func _make_demo() -> Control:
	return Ring.new()


func _burst(at: Vector2, c: int) -> void:
	game.spray(at, TSButterflyLoopGame.COLOURS[c % 5], 12)


## An Ace: a big ring of butterflies.
func _salute() -> void:
	for k in 24:
		game.spray(game.sky.get_center() + Vector2.from_angle(TAU * k / 24.0) * 180.0, TSButterflyLoopGame.COLOURS[k % 5], 3)


func _draw_back() -> void:
	var w := size.x
	var h := size.y
	var g := _ground()
	var t := Time.get_ticks_msec() / 1000.0
	var top := Color(0.30, 0.60, 0.50)
	var low := Color(0.86, 0.95, 0.68)
	_back.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, g), Vector2(0, g)]), PackedColorArray([top, top, low, low]))
	for k in 4:   # sunbeams
		var x := w * (0.12 + 0.28 * k) + sin(t * 0.3 + k) * 16.0
		_back.draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 70, 0), Vector2(x - 60, g), Vector2(x - 200, g)]), Color(1.0, 1.0, 0.8, 0.15))
	for layer: Array in [[5, 26.0, Color(0.56, 0.78, 0.56)], [3, 42.0, Color(0.44, 0.68, 0.48)]]:   # pale trunks, so nothing hides in front of them
		for k in int(layer[0]):
			var x := w * (k + 0.5) / int(layer[0]) + 30.0 * sin(k * 2.3 + int(layer[0]))
			var thick: float = layer[1]
			_back.draw_colored_polygon(PackedVector2Array([Vector2(x - thick * 0.5, -10), Vector2(x + thick * 0.5, -10), Vector2(x + thick * 0.8, g), Vector2(x - thick * 0.8, g)]), layer[2])
			for s: float in [-1.0, 1.0]:
				_back.draw_circle(Vector2(x + s * thick * 1.8, g - 8.0), thick * 1.5, layer[2], true, -1.0, true)
	for k in 6:   # vines hanging from the canopy
		var x := w * (0.04 + 0.184 * k)
		var long := TSUI.safe_top() + 200.0 + 60.0 * (k % 3)
		var vine := PackedVector2Array()
		for i in 13:
			vine.append(Vector2(x + sin(i * 0.7 + t * 0.8 + k) * 7.0 * i / 12.0, long * i / 12.0))
		_back.draw_polyline(vine, Color(0.24, 0.50, 0.32), 5.0, true)
		for i in range(4, 13, 2):
			_back.draw_circle(vine[i] + Vector2(8.0 if i % 4 == 0 else -8.0, 2), 7.0, Color(0.34, 0.64, 0.36), true, -1.0, true)
	if _flash > 0.0:
		_back.draw_rect(Rect2(0, 0, w, g), Color(1.0, 1.0, 0.7, 0.10 * _flash))
	for k in 7:   # big leaves along the bank, behind it
		for a: float in [-2.2, -1.57, -0.95]:
			TSFrogHopGame.draw_leaf(_back, Vector2(w * (0.02 + 0.16 * k), g + 10.0), Vector2.from_angle(a + sin(t * 0.9 + k) * 0.04), 64.0 + 10.0 * (k % 2), Color(0.30, 0.62, 0.36) if k % 2 == 0 else Color(0.42, 0.72, 0.38))
	var bank := PackedVector2Array()
	for k in 41:
		var x := w * k / 40.0
		bank.append(Vector2(x, g + sin(x / w * TAU * 1.3 + 1.0) * 12.0))
	var pts := bank.duplicate()
	pts.append(Vector2(w, h))
	pts.append(Vector2(0, h))
	_back.draw_colored_polygon(pts, Color(0.36, 0.62, 0.38))
	_back.draw_polyline(bank, TSUI.INK, 4.0, true)
	_draw_shadows()


## The start card's picture: a ring drawn round two butterflies, a bee left out.
class Ring extends Control:
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	func _process(delta: float) -> void:
		_t = fmod(_t + delta, 2.8)
		queue_redraw()

	func _draw() -> void:
		draw_style_box(TSUI.sb(Color(0.74, 0.90, 0.66), 20, 3, 0, 0), Rect2(Vector2.ZERO, size))
		var mid := Vector2(size.x * 0.4, size.y * 0.5)
		var wide := Vector2(88.0, size.y * 0.5 - 14.0)
		var flap := absf(sin(_t * 9.0))
		TSButterflyLoopGame.draw_bee(self, Vector2(size.x * 0.82, mid.y + sin(_t * 4.0) * 5.0), 21.0, flap)
		var drawn := clampf((_t - 0.3) / 1.2, 0.0, 1.0)
		var caught := _t > 1.6
		for k in 2:
			var at := mid + Vector2(-36.0 + 72.0 * k, 0)
			if caught:
				for i in 4:
					var u := _t - 1.6
					TSButterflyLoopGame.draw_butterfly(self, at + Vector2.from_angle(TAU * i / 4.0 + k) * u * 60.0, maxf(12.0 * (1.0 - u), 0.5), TSButterflyLoopGame.COLOURS[k], flap, 0.0, false)
			else:
				TSButterflyLoopGame.draw_butterfly(self, at, 25.0, TSButterflyLoopGame.COLOURS[k], flap)
		if drawn > 0.0 and _t < 1.9:
			var line := PackedVector2Array()
			for i in 33:
				var a := -PI * 0.5 + TAU * drawn * i / 32.0
				line.append(mid + Vector2(cos(a), sin(a)) * wide)
			draw_polyline(line, TSUI.INK, 10.0, true)
			draw_polyline(line, Color(0.62, 0.92, 0.46) if not caught else Color.WHITE, 5.0, true)
			if not caught:
				draw_circle(line[-1], 14.0, TSUI.INK, true, -1.0, true)
				draw_circle(line[-1], 11.0, Color(1.0, 0.9, 0.8), true, -1.0, true)
