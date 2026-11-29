# The App Store's Christmas screenshots: the Play set's Christmas dress
# (tools/make_christmas_store.gd: fairy lights, falling snow, the same eight
# captions and Christmas critters) at Apple's sizes and with the all-year App
# Store layout (tools/make_ios_screens.gd). From the raw screens in
# store/screenshots_christmas_src/ (commands in store/aso.md, "Christmas
# listing"), into build/store/ios_christmas/<size>/NN.png. The all-year set is
# left alone, to switch back to after the season. Upload with tools/asc.py
# screenshots.
#   Godot --path . res://tools/make_ios_christmas_screens.tscn
extends Node

const ADS := preload("res://tools/make_ads.gd")
const XMAS := preload("res://tools/make_christmas_store.gd")
const SRC := "../../screenshots_christmas_src/"   # relative to make_ads.gd's SRC
const OUT := "res://build/store/ios_christmas/"
## iPhone 6.7" (APP_IPHONE_67), iPhone 6.5" (APP_IPHONE_65), iPad 13" (APP_IPAD_PRO_3GEN_129).
const SIZES := [Vector2i(1290, 2796), Vector2i(1284, 2778), Vector2i(2048, 2732)]

var _art: Node


func _ready() -> void:
	_art = ADS.new()
	_art.setup()
	for size in SIZES:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "%dx%d" % [size.x, size.y]))
		for s in XMAS.SHOTS:
			await _make(s, size)
	get_tree().quit(0)


func _make(s: Dictionary, size: Vector2i) -> void:
	var sub := SubViewport.new()
	sub.size = size
	sub.msaa_2d = Viewport.MSAA_4X
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sub)
	var root := Control.new()
	root.size = Vector2(size)
	sub.add_child(root)
	# As make_ios_screens.gd: scaled from the 1080 x 1920 layout by width, the
	# iPad by height (or the headline would be huge).
	var k := float(size.x) / 1080.0
	if size.x > 1500:
		k = float(size.y) / 1920.0 * 0.85
	var head_h := 340.0 * k
	_art._sky(root, Vector2(size))
	_overlay(root, Vector2(size), "lights", 8 if size.x > 1500 else 6)
	_art._headline(root, str(s["headline"]), int(104 * k), Rect2(30 * k, 70 * k, size.x - 60 * k, head_h))
	var idea := {"shot": SRC + str(s["shot"]), "critters": s["critters"]}
	var top := 70 * k + head_h + 20 * k
	_art._phone_hero(root, idea, Rect2(0, top, size.x, size.y - top - 40 * k), false)
	_overlay(root, Vector2(size), "snow", 0)
	for i in 6:
		await RenderingServer.frame_post_draw
	var img := sub.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)   # Apple takes no alpha
	img.save_png(ProjectSettings.globalize_path(OUT + "%dx%d/%s.png" % [size.x, size.y, s["name"]]))
	print("SHOT_OK %dx%d %s" % [size.x, size.y, s["name"]])
	sub.queue_free()


func _overlay(root: Control, s: Vector2, kind: String, swags: int) -> void:
	var o: Control = XMAS.Overlay.new()
	o.size = s
	o.kind = kind
	o.swags = swags
	root.add_child(o)
