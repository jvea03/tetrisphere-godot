# Pictures of the critter peeking out of the egg on levels 1 to 3.
#   OUT=<folder> Godot --path . res://tests/peek_capture.tscn
extends Node


func _ready() -> void:
	for lv in [1, 2, 3]:
		TSProfile.use_test_profile(lv)
		TSSession.forget()
		var game: Node = load("res://main.tscn").instantiate()
		add_child(game)
		await _shot("%d_a" % lv, 1.6)
		game._cam_target_theta += 0.6
		await _shot("%d_b" % lv, 1.0)
		if lv == 1:
			game._point_to_match()
			game._drop()
			await _shot("1_c", 2.5)
		game.queue_free()
		await get_tree().process_frame
	get_tree().quit()


func _shot(file: String, wait: float) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/peek_%s.png" % [OS.get_environment("OUT"), file])
