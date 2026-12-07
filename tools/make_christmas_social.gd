# The Facebook Page and Instagram for the Christmas season, into
# store/social/christmas/: a feed post (1080 x 1350), a story (1080 x 1920,
# the bottom left clear for a link sticker) and the Page's cover photo
# (1640 x 624; phones show only its middle 16:9, so the title stays there).
# The Christmas store screenshots' look (tools/make_christmas_store.gd): the
# key art's sky, fairy lights, snow, the season's critters.
#   Godot.exe --path . res://tools/make_christmas_social.tscn
extends Node

const ADS := preload("res://tools/make_ads.gd")
const XMAS := preload("res://tools/make_christmas_store.gd")
const SRC := "../../screenshots_christmas_src/"   # relative to make_ads.gd's SRC
const OUT := "res://store/social/christmas/"

var _art: Node


func _ready() -> void:
	_art = ADS.new()
	_art.setup()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _post()
	await _story()
	await _cover()
	get_tree().quit(0)


## The feed post: the title, "Christmas is here!", and the Christmas camp in
## a phone with Santa and Rudy peeking round it.
func _post() -> void:
	var s := Vector2i(1080, 1350)
	var root := Control.new()
	var sub := _stage(root, s)
	_art._sky(root, Vector2(s))
	_overlay(root, Vector2(s), "lights", 6)
	_art._sprite(root, _art._crop(ADS.TITLE_RECT), Rect2(215, 70, 650, 237), 0.2)
	_art._headline(root, "Christmas is here!", 80, Rect2(30, 300, s.x - 60, 110))
	var idea := {"shot": SRC + "camp_out.png", "critters": [91, 88]}
	_art._phone_hero(root, idea, Rect2(0, 420, s.x, s.y - 440), false)
	_overlay(root, Vector2(s), "snow", 0)
	await _save(sub, OUT + "christmas_post_1080x1350.png")


## The story: the same, taller, with the bottom fifth clear for a link sticker.
func _story() -> void:
	var s := Vector2i(1080, 1920)
	var root := Control.new()
	var sub := _stage(root, s)
	_art._sky(root, Vector2(s))
	_overlay(root, Vector2(s), "lights", 6)
	_art._sprite(root, _art._crop(ADS.TITLE_RECT), Rect2(165, 110, 750, 273), 0.2)
	_art._headline(root, "Christmas is here!", 92, Rect2(30, 390, s.x - 60, 130))
	var idea := {"shot": SRC + "camp_out.png", "critters": [91, 88]}
	_art._phone_hero(root, idea, Rect2(0, 540, s.x, 1000), false)
	_overlay(root, Vector2(s), "snow", 0)
	await _save(sub, OUT + "christmas_story_1080x1920.png")


## The cover: the title and "Christmas is here!" in the middle, the season's
## critters in the snow either side.
func _cover() -> void:
	var s := Vector2i(1640, 624)
	var root := Control.new()
	var sub := _stage(root, s)
	_art._sky(root, Vector2(s))
	_overlay(root, Vector2(s), "lights", 7)
	var ground := XMAS.Overlay.new()
	ground.size = Vector2(s)
	ground.kind = "ground"
	ground.position = Vector2(0, 110)   # the snow bank's bands sit for a 500-tall card
	root.add_child(ground)
	_art._sprite(root, _art._crop(ADS.TITLE_RECT), Rect2(470, 70, 700, 255), 0.2)
	_art._headline(root, "Christmas is here!", 64, Rect2(420, 335, 800, 100))
	# Critter, centre, size, tilt: back row first.
	for c: Array in [[70, Vector2(170, 380), 190, -5.0], [88, Vector2(380, 420), 200, 6.0], [91, Vector2(250, 500), 240, -3.0],
			[71, Vector2(1470, 380), 200, 5.0], [3, Vector2(1270, 440), 170, -7.0], [29, Vector2(1400, 510), 210, 4.0]]:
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
	_overlay(root, Vector2(s), "snow", 0)
	await _save(sub, OUT + "christmas_cover_1640x624.png")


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
	var o := XMAS.Overlay.new()
	o.size = s
	o.kind = kind
	o.swags = swags
	root.add_child(o)


func _save(sub: SubViewport, path: String) -> void:
	for i in 6:
		await RenderingServer.frame_post_draw
	var img := sub.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(ProjectSettings.globalize_path(path))
	print("SHOT_OK ", path)
	sub.queue_free()
