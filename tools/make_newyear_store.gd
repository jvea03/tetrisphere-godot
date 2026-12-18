# The Play listing's New Year dress (29 December to 25 January), as
# tools/make_christmas_store.gd made Christmas's: eight captioned phone
# screenshots in store/screenshots_newyear/ (1080 x 1920) and
# store/feature_newyear_1024x500.png. Firework bursts across the top and
# falling confetti in place of the fairy lights and snow, and the New Year
# critters round the phone. The all-year and Christmas sets are left alone.
# Built with tools/make_ads.gd's helpers from raw screens in
# store/screenshots_newyear_src/ (see store/aso.md, "New Year listing").
#   Godot --path . res://tools/make_newyear_store.tscn
extends Node

const ADS := preload("res://tools/make_ads.gd")
const SRC := "../../screenshots_newyear_src/"   # relative to make_ads.gd's SRC
const OUT := "res://store/screenshots_newyear/"
const FEATURE := "res://store/feature_newyear_1024x500.png"
const SIZE := Vector2i(1080, 1920)
const FEATURE_SIZE := Vector2i(1024, 500)
## TSFireworks' colours, and its gold.
const SPARKS := [Color(1.0, 0.76, 0.12), Color(1.0, 0.32, 0.56), Color(0.22, 0.6, 1.0), Color(0.62, 0.36, 1.0), Color(0.16, 0.8, 0.5)]
const GOLD := Color(1.0, 0.72, 0.16)

# Critters: 32 Firework, 4 Goldie, 49 Party, 56 Flurry, 58 Wizard (the season's
# trophy critter), 37 Cocoa.
const SHOTS := [
	{"name": "01", "headline": "Spin the egg &\nmatch blocks!", "shot": "game.png", "critters": [32, 49]},
	{"name": "02", "headline": "Free the cute\ncritters!", "shot": "catch.png", "critters": [4, 56]},
	{"name": "03", "headline": "Beat the\nBig Bad Woof!", "shot": "boss.png", "critters": [58, 49]},
	{"name": "04", "headline": "Happy\nNew Year!", "shot": "camp_out.png", "critters": [32, 4]},
	{"name": "05", "headline": "Build a sparkly\nnew camp", "shot": "camp.png", "critters": [49]},
	{"name": "06", "headline": "A New Year\nBattle Pass", "shot": "pass.png", "critters": [32, 4]},
	{"name": "07", "headline": "Collect 100+\nadorable critters", "shot": "collection.png", "critters": [56, 37]},
	{"name": "08", "headline": "Hundreds of cozy\nbrain teasers", "shot": "night.png", "critters": [58, 56]},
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
		_overlay(root, Vector2(SIZE), "bursts")
		_art._headline(root, str(s["headline"]), 104, Rect2(30, 70, SIZE.x - 60, 320))
		var idea := {"shot": SRC + str(s["shot"]), "critters": s["critters"]}
		_art._phone_hero(root, idea, Rect2(0, 400, SIZE.x, SIZE.y - 430), false)
		_overlay(root, Vector2(SIZE), "confetti")
		await _save(sub, OUT + str(s["name"]) + ".png")
	await _feature()
	get_tree().quit(0)


# The feature graphic: the key art's title on the left over "Happy New Year!",
# the season's critters on a hill under the fireworks on the right.
func _feature() -> void:
	var root := Control.new()
	var sub := _stage(root, FEATURE_SIZE)
	_art._sky(root, Vector2(FEATURE_SIZE))
	_overlay(root, Vector2(FEATURE_SIZE), "bursts")
	_overlay(root, Vector2(FEATURE_SIZE), "ground")
	_art._sprite(root, _art._crop(ADS.TITLE_RECT), Rect2(16, 78, 500, 220), 0.2)
	_art._headline(root, "Happy New Year!", 50, Rect2(16, 308, 500, 90))
	# Back row first: critter, centre, size, tilt.
	for c: Array in [[49, Vector2(600, 245), 150, -7.0], [56, Vector2(930, 235), 160, 7.0], [4, Vector2(852, 285), 175, -3.0],
			[32, Vector2(718, 270), 240, -4.0], [58, Vector2(600, 385), 140, 6.0], [37, Vector2(888, 400), 140, -6.0]]:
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
	_overlay(root, Vector2(FEATURE_SIZE), "confetti")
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


func _overlay(root: Control, s: Vector2, kind: String) -> void:
	var o := Overlay.new()
	o.size = s
	o.kind = kind
	root.add_child(o)


func _save(sub: SubViewport, path: String) -> void:
	for i in 6:
		await RenderingServer.frame_post_draw
	var img := sub.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)   # the stores take no alpha
	img.save_png(ProjectSettings.globalize_path(path))
	print("SHOT_OK ", path)
	sub.queue_free()


## Firework bursts along the top, a dusky hill along the bottom (the feature
## graphic), or falling confetti. Sized from the canvas, so one look fits the
## phone shots, the iPad and the feature graphic.
class Overlay extends Control:
	var kind := "confetti"

	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 29
		var k := minf(size.x, size.y) / 1080.0
		match kind:
			"bursts":
				# Bursts in the corners and between, clear of the middle where the
				# headline sits: centre (in parts of the width, the top band), radius.
				var at := [[0.1, 0.07, 150.0], [0.9, 0.06, 170.0], [0.5, 0.025, 90.0], [0.27, 0.15, 80.0], [0.75, 0.16, 95.0]]
				if size.x > size.y * 1.5:   # the feature graphic: up over the critters
					at = [[0.62, 0.2, 120.0], [0.9, 0.16, 140.0], [0.76, 0.06, 80.0], [0.05, 0.1, 70.0]]
				for i in at.size():
					var b: Array = at[i]
					var c := Vector2(size.x * float(b[0]), size.y * float(b[1]))
					var r := float(b[2]) * k * (2.2 if size.x > size.y * 1.5 else 1.0)
					var col: Color = SPARKS[i % SPARKS.size()]
					draw_circle(c, r * 0.85, Color(col, 0.12), true, -1.0, true)
					var rays := 14 + (i % 3) * 2
					for j in rays:
						var a := TAU * float(j) / rays + float(i) * 0.4
						var d := Vector2(cos(a), sin(a))
						var spark: Color = GOLD if j % 2 == 0 and i % 2 == 0 else col
						draw_line(c + d * r * 0.25, c + d * r * 0.85, Color(spark, 0.9), maxf(3.0, 5.0 * k), true)
						draw_circle(c + d * r, maxf(3.5, 7.0 * k), spark, true, -1.0, true)
						draw_circle(c + d * r * 1.12, maxf(2.0, 3.5 * k), Color(1, 1, 1, 0.75), true, -1.0, true)
					draw_circle(c, maxf(4.0, 9.0 * k), Color(1, 1, 1, 0.9), true, -1.0, true)
			"ground":
				for band: Array in [[400.0, 18.0, Color(0.42, 0.3, 0.62), 0.0], [436.0, 14.0, Color(0.6, 0.46, 0.78), 2.2]]:
					var pts := PackedVector2Array()
					for i in 65:
						var x := size.x * float(i) / 64.0
						pts.append(Vector2(x, float(band[0]) + float(band[1]) * sin(x / 130.0 + float(band[3]))))
					pts.append(size)
					pts.append(Vector2(0, size.y))
					draw_colored_polygon(pts, band[2])
			"confetti":
				for i in int(size.x * size.y / 16000.0):
					var at := Vector2(rng.randf() * size.x, rng.randf() * size.y)
					var col: Color = SPARKS[rng.randi() % SPARKS.size()]
					var w := rng.randf_range(5.0, 11.0) * maxf(k, 0.5)
					draw_set_transform(at, rng.randf() * TAU)
					draw_rect(Rect2(-w / 2.0, -w * 0.22, w, w * 0.44), Color(col, rng.randf_range(0.55, 0.9)))
				draw_set_transform(Vector2.ZERO)
