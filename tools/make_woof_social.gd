# The Big Bad Woof post for the Facebook Page and Instagram, into
# store/social/woof/: a feed post (1080 x 1350) with level 11 in a phone
# (store/ads/src/game_woof.png, from tools/store_shot.tscn).
#   Godot.exe --path . res://tools/make_woof_social.tscn
extends "res://tools/make_christmas_social.gd"


func _ready() -> void:
	_art = ADS.new()
	_art.setup()
	var dir := "res://store/social/woof/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var s := Vector2i(1080, 1350)
	var root := Control.new()
	var sub := _stage(root, s)
	_art._sky(root, Vector2(s))
	_overlay(root, Vector2(s), "lights", 6)
	_art._sprite(root, _art._crop(ADS.TITLE_RECT), Rect2(215, 70, 650, 237), 0.2)
	_art._headline(root, "Beat the Big Bad Woof!", 74, Rect2(30, 300, s.x - 60, 110))
	_art._phone_hero(root, {"shot": "game_woof.png", "critters": [91, 88]}, Rect2(0, 420, s.x, s.y - 440), false)
	_overlay(root, Vector2(s), "snow", 0)
	await _save(sub, dir + "woof_post_1080x1350.png")
	get_tree().quit(0)
