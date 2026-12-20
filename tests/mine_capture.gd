# Pictures of the mine's bonus round with its pile at a few sizes:
#   OUT=<folder> Godot --path . res://tests/mine_capture.tscn
extends Control

const SIZES := [1, 6, 20, 60]


func _ready() -> void:
	TSProfile.use_test_profile(20)
	RenderingServer.set_default_clear_color(Color(1.0, 0.97, 0.9))
	for i in SIZES.size():
		var g := TSMineGame.new()
		g.position = Vector2(20.0, 10.0 + 300.0 * i)
		add_child(g)
		g.start()
		g.kind = "log" if i % 2 == 0 else "rock"
		for k in int(SIZES[i]):
			g.pile.append({"kind": "log" if g._rng.randf() < 0.5 else "rock", "left": 0.0, "turn": g._rng.randf_range(-0.35, 0.35)})
		g.total = SIZES[i]
		g.left = 120
		if i == 1:
			g._throw_piece()
			g.pile.back()["left"] = TSMineGame.FLY_SECONDS * 0.5
		g.set_process(false)
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + "/mine_pile.png")
	get_tree().quit()
