# The Play listing's Christmas dress, to swap in for the season and out again
# after it: eight captioned phone screenshots in store/screenshots_christmas/
# (1080 x 1920) and store/feature_christmas_1024x500.png. The all-year set
# (tools/make_store_screens.gd, tools/make_store_art.gd) is left alone. Built
# with tools/make_ads.gd's helpers from raw screens in
# store/screenshots_christmas_src/ (see store/aso.md for the commands).
#   Godot.exe --path . res://tools/make_christmas_store.tscn
extends Node

const ADS := preload("res://tools/make_ads.gd")
const SRC := "../../screenshots_christmas_src/"   # relative to make_ads.gd's SRC
const OUT := "res://store/screenshots_christmas/"
const FEATURE := "res://store/feature_christmas_1024x500.png"
const SIZE := Vector2i(1080, 1920)
const FEATURE_SIZE := Vector2i(1024, 500)
const BULBS := [Color(1.0, 0.36, 0.38), Color(1.0, 0.82, 0.3), Color(0.45, 0.82, 0.5), Color(0.5, 0.72, 1.0)]

# Critters: 91 Santa, 88 Rudy, 70 Snowman, 71 Frost Queen, 29 Elf, 3 Ginger,
# 37 Cocoa, 56 Flurry.
const SHOTS := [
	{"name": "01", "headline": "Spin the egg &\nmatch blocks!", "shot": "game.png", "critters": [91, 70]},
	{"name": "02", "headline": "Free the cute\ncritters!", "shot": "catch.png", "critters": [29, 71]},
	{"name": "03", "headline": "Beat the\nShell Keeper!", "shot": "boss.png", "critters": [88, 70]},
	{"name": "04", "headline": "Christmas is\nhere!", "shot": "camp_out.png", "critters": [88, 3]},
	{"name": "05", "headline": "Join the\nSnowball Fight!", "shot": "snow.png", "critters": [3]},
	{"name": "06", "headline": "A festive\nBattle Pass", "shot": "pass.png", "critters": [91, 71]},
	{"name": "07", "headline": "Collect 100+\nadorable critters", "shot": "collection.png", "critters": [56, 37]},
	{"name": "08", "headline": "Hundreds of cozy\nbrain teasers", "shot": "night.png", "critters": [71, 56]},
]

var _art: Node


func _ready() -> void:
	_art = ADS.new()
	_art.setup()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for s in SHOTS:
		var root := Control.new()
		var sub := _stage(root, SIZE)
		_art._sky(root, Vector2(SIZE))
		_overlay(root, Vector2(SIZE), "lights", 6)
		_art._headline(root, str(s["headline"]), 104, Rect2(30, 70, SIZE.x - 60, 320))
		var idea := {"shot": SRC + str(s["shot"]), "critters": s["critters"]}
		_art._phone_hero(root, idea, Rect2(0, 400, SIZE.x, SIZE.y - 430), false)
		_overlay(root, Vector2(SIZE), "snow", 0)
		await _save(sub, OUT + str(s["name"]) + ".png")
	await _feature()
	get_tree().quit(0)


# The feature graphic: the key art's title on the left over "Christmas is
# here!", the season's critters in the snow on the right.
func _feature() -> void:
	var root := Control.new()
	var sub := _stage(root, FEATURE_SIZE)
	_art._sky(root, Vector2(FEATURE_SIZE))
	_overlay(root, Vector2(FEATURE_SIZE), "lights", 5)
	_overlay(root, Vector2(FEATURE_SIZE), "ground", 0)
	_art._sprite(root, _art._crop(ADS.TITLE_RECT), Rect2(16, 78, 500, 220), 0.2)
	_art._headline(root, "Christmas is here!", 50, Rect2(16, 308, 500, 90))
	# Back row first: critter, centre, size, tilt.
	for c: Array in [[88, Vector2(600, 245), 150, -7.0], [71, Vector2(930, 235), 160, 7.0], [70, Vector2(852, 285), 175, -3.0],
			[91, Vector2(718, 270), 240, -4.0], [29, Vector2(600, 385), 140, 6.0], [3, Vector2(938, 385), 140, -8.0], [37, Vector2(808, 410), 120, 5.0]]:
		var px := float(c[2])
		var t := TextureRect.new()
		t.texture = TSProfile.critter_art(int(c[0]))
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.size = Vector2(px, px)
		t.position = (c[1] as Vector2) - t.size * 0.5
		t.pivot_offset = t.size * 0.5
		t.rotation = deg_to_rad(float(c[3]))
		root.add_child(t)
	_overlay(root, Vector2(FEATURE_SIZE), "snow", 0)
	await _save(sub, FEATURE)


func _stage(root: Control, s: Vector2i) -> SubViewport:
	var sub := SubViewport.new()
	sub.size = s
	sub.msaa_2d = Viewport.MSAA_4X
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sub)
	root.size = Vector2(s)
	sub.add_child(root)
	return sub


func _overlay(root: Control, s: Vector2, kind: String, swags: int) -> void:
	var o := Overlay.new()
	o.size = s
	o.kind = kind
	o.swags = swags
	root.add_child(o)


func _save(sub: SubViewport, path: String) -> void:
	for i in 6:
		await RenderingServer.frame_post_draw
	var img := sub.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)   # Play takes no alpha
	img.save_png(ProjectSettings.globalize_path(path))
	print("SHOT_OK ", path)
	sub.queue_free()


## Fairy lights across the top, a snow bank along the bottom, or falling snow.
class Overlay extends Control:
	var kind := "snow"
	var swags := 6

	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		match kind:
			"lights":
				for swag in swags:
					var a := Vector2(size.x * float(swag) / swags, 6.0)
					var b := Vector2(size.x * float(swag + 1) / swags, 6.0)
					var pts := PackedVector2Array()
					for i in 21:
						var u := float(i) / 20.0
						pts.append(a.lerp(b, u) + Vector2(0, 38.0 * sin(u * PI)))
					draw_polyline(pts, Color(0.36, 0.62, 0.5), 4.0, true)
					for i in range(2, 20, 3):
						var p := pts[i] + Vector2(0, 11)
						var col: Color = BULBS[(i / 3 + swag) % BULBS.size()]
						draw_circle(p, 20.0, Color(col, 0.25), true, -1.0, true)
						draw_circle(p, 9.0, col, true, -1.0, true)
						draw_circle(p + Vector2(-3, -3), 3.0, Color(1, 1, 1, 0.8), true, -1.0, true)
			"ground":
				for band: Array in [[400.0, 18.0, Color(0.72, 0.8, 0.98), 0.0], [436.0, 14.0, Color(0.95, 0.97, 1.0), 2.2]]:
					var pts := PackedVector2Array()
					for i in 65:
						var x := size.x * float(i) / 64.0
						pts.append(Vector2(x, float(band[0]) + float(band[1]) * sin(x / 130.0 + float(band[3]))))
					pts.append(size)
					pts.append(Vector2(0, size.y))
					draw_colored_polygon(pts, band[2])
			"snow":
				for i in int(size.x * size.y / 14000.0):
					var at := Vector2(rng.randf() * size.x, rng.randf() * size.y)
					draw_circle(at, rng.randf_range(2.0, 6.0), Color(1, 1, 1, rng.randf_range(0.35, 0.8)), true, -1.0, true)
