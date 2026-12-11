# The store event cards for the Christmas events (store/events/): Google Play's
# Promotional content and the App Store's In-App Events. No words on them: both
# stores print the event's name over the image (the App Store along the bottom,
# so the art keeps clear of the bottom third). Each event in two shapes:
# 1920 x 1080 (the card; Play's image too) and 1080 x 1920 (the App Store's
# event page). Uses make_ads.gd's sky, snow and critters.
#   Godot.exe --path . res://tools/make_event_cards.tscn
extends "res://tools/make_ads.gd"

const EVENTS_OUT := "res://store/events/"
const SHAPES := {"card": Vector2i(1920, 1080), "page": Vector2i(1080, 1920)}
const WINTER := [88, 66, 56, 37, 69, 68, 36, 38, 27, 91]
const TEAM_A := [88, 66, 56]
const TEAM_B := [69, 68, 91]


func _ready() -> void:
	setup()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(EVENTS_OUT))
	for ev in ["12_days", "snowball_fight"]:
		for shape: String in SHAPES:
			await _render_event(ev, shape)
	get_tree().quit(0)


func _render_event(ev: String, shape: String) -> void:
	var size: Vector2i = SHAPES[shape]
	var sub := SubViewport.new()
	sub.size = size
	sub.transparent_bg = false
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sub)
	var root := Control.new()
	root.size = Vector2(size)
	sub.add_child(root)
	var s := Vector2(size)
	_sky(root, s)
	_snow(root, s)
	# The art sits in the top two thirds; the stores' text goes below it.
	var art := Rect2(s.x * 0.04, s.y * 0.05, s.x * 0.92, s.y * 0.6)
	if ev == "12_days":
		_gifts_scene(root, art, shape == "card")
	else:
		_snowball_scene(root, art, shape == "card")
	for i in 6:
		await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(EVENTS_OUT + "christmas_%s_%dx%d.png" % [ev, size.x, size.y])
	var img := sub.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(path)
	print("EVENT_OK ", path)
	sub.queue_free()


func _icon(root: Control, kind: String, sz: float, at: Vector2, rot: float, variant: int = 0, tint := "") -> void:
	var c := TSIcon.make(kind, sz, variant, tint)
	c.size = Vector2(sz, sz)
	c.position = at - c.size / 2.0
	c.pivot_offset = c.size / 2.0
	c.rotation = deg_to_rad(rot)
	root.add_child(c)


const GIFT_TINTS := [Color(0.62, 0.84, 1.0), Color(1.0, 0.72, 0.8), Color(0.72, 0.92, 0.7), Color(1.0, 0.86, 0.5), Color(0.82, 0.74, 1.0)]


## A pyramid of twelve presents in mixed colours, centred on `at` (its base).
func _gift_heap(root: Control, at: Vector2, g: float) -> void:
	var idx := 0
	for r in 3:
		var cnt: int = [5, 4, 3][r]
		for k in cnt:
			var x := at.x + (k - (cnt - 1) / 2.0) * g * 1.02
			var c := TSIcon.make("gift", g)
			c.tint = GIFT_TINTS[(idx * 2 + r) % GIFT_TINTS.size()]
			c.size = Vector2(g, g)
			c.position = Vector2(x, at.y - g * 0.5 - r * g * 0.7) - c.size / 2.0
			c.pivot_offset = c.size / 2.0
			c.rotation = deg_to_rad([-6.0, 4.0, -2.0, 7.0][idx % 4])
			root.add_child(c)
			idx += 1


## Winter critters gathered round a heap of presents: a gift a day.
func _gifts_scene(root: Control, art: Rect2, wide: bool) -> void:
	var mid := art.get_center().x
	if wide:
		var g := art.size.y * 0.27
		_gift_heap(root, Vector2(mid, art.end.y), g)
		var cs := art.size.y * 0.5
		_icon(root, "critter", cs, Vector2(mid - g * 3.4, art.position.y + cs * 0.55), -8.0, int(WINTER[0]))
		_icon(root, "critter", cs * 0.9, Vector2(mid - g * 3.9, art.end.y - cs * 0.45), 6.0, int(WINTER[1]))
		_icon(root, "critter", cs, Vector2(mid + g * 3.4, art.position.y + cs * 0.55), 8.0, int(WINTER[9]))
		_icon(root, "critter", cs * 0.9, Vector2(mid + g * 3.9, art.end.y - cs * 0.45), -6.0, int(WINTER[4]))
		_icon(root, "critter", cs * 0.8, Vector2(mid, art.end.y - g * 2.6 - cs * 0.38), 0.0, int(WINTER[2]))
	else:
		var g := art.size.x * 0.17
		_gift_heap(root, Vector2(mid, art.end.y), g)
		var cs := art.size.x * 0.4
		_icon(root, "critter", cs, Vector2(mid - cs * 0.62, art.position.y + cs * 0.55), -8.0, int(WINTER[0]))
		_icon(root, "critter", cs, Vector2(mid + cs * 0.62, art.position.y + cs * 0.65), 8.0, int(WINTER[9]))
		_icon(root, "critter", cs * 0.85, Vector2(mid - cs * 0.8, art.position.y + cs * 1.55), 6.0, int(WINTER[1]))
		_icon(root, "critter", cs * 0.85, Vector2(mid + cs * 0.8, art.position.y + cs * 1.6), -6.0, int(WINTER[4]))


## Two teams of critters, snowballs flying between them.
func _snowball_scene(root: Control, art: Rect2, wide: bool) -> void:
	var cell := art.size.y * 0.42 if wide else art.size.x * 0.36
	var left_x := art.position.x + cell * 0.6
	var right_x := art.end.x - cell * 0.6
	var step := (art.size.y - cell) / 2.0
	for k in 3:
		var y := art.position.y + cell * 0.5 + k * step
		var off := cell * 0.3 * (k % 2)
		_icon(root, "critter", cell, Vector2(left_x + off, y), -8.0 + k * 5.0, int(TEAM_A[k]))
		_icon(root, "critter", cell, Vector2(right_x - off, y), 8.0 - k * 5.0, int(TEAM_B[k]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var n := 11 if wide else 7
	for i in n:
		var t := (i + 0.5) / n
		var x := lerpf(left_x + cell * 0.75, right_x - cell * 0.75, t)
		var y := art.position.y + art.size.y * (0.15 + 0.7 * rng.randf()) - sin(t * PI) * art.size.y * 0.08
		_icon(root, "snowball", cell * rng.randf_range(0.3, 0.45), Vector2(x, y), rng.randf_range(-30, 30))
