# Pictures of Home's Expeditions card: picking a team, a team out with the
# trail ready, a run under way, and the info sheet.
#   OUT=<folder> Godot --path . res://tests/expedition_capture.tscn [-- es]
extends Node

var _home: Node


func _ready() -> void:
	TSProfile.use_test_profile(60)
	if OS.get_cmdline_user_args().has("es"):
		TSLang.apply("es")
	TSProfile.home_tutorial_seen = true
	TSProfile.starter_chest_given = true
	TSProfile.camp_callout_seen = true
	TSProfile.daily_callout_seen = true
	TSProfile.collection_tutorial_seen = true
	TSProfile.expeditions_season = 1
	TSProfile.mine_bonus_no_wait = false
	TSProfile.expedition_runs = {}
	TSProfile.expedition_done = {}
	var crew: Array = TSExpeditions.week_set()["critters"]
	for c: int in crew:
		TSProfile.critter_unlocked[c] = true
		TSProfile.critter_level[c] = 4
	_home = load("res://scenes/home.tscn").instantiate()
	add_child(_home)
	await get_tree().create_timer(1.5).timeout
	var card: TSExpeditionCard = _home._expeditions
	card.open("materials")
	await _save("pick")
	TSProfile.expedition_done = {"materials": 2}
	card.open("materials")
	(card._level_button(1, false, true, true) as Button).pressed.emit()
	await _save("again")
	TSExpeditions.send("coins", crew.slice(0, 3))
	card.open("materials")
	await _save("busy")
	card.open("coins")
	await _save("out")
	# a run under way: jump now and then, for a while
	var trail: TSTrailGame = card._trail
	trail._rng.seed = 7
	trail.waiting = false
	trail.playing = true
	card._on_trail_started()
	await _play(trail, 150)
	await _save("run")
	# late in the run: faster, closer, bigger
	trail._time = 21.0
	await _play(trail, 150)
	await _save("late")
	# the finish
	trail._time = 26.0
	await _play(trail, 400)
	await _save("finish")
	# the woods and the mesas, for materials and fuel
	for k: String in ["materials", "fuel"]:
		trail.kind = k
		trail.ready_up()
		trail.waiting = false
		trail.playing = true
		await _play(trail, 120)
		await _save("run_" + k)
	card._open_info()
	await _save("info")
	get_tree().quit()


## Plays on for `frames`, jumping each rock, log or stump as it comes.
func _play(trail: TSTrailGame, frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
		if not trail.playing:
			return
		if trail._y >= 0.0:
			var reach := 0.16 * trail.speed
			for th: Dictionary in trail._things:
				var gap := float(th["x"]) - TSTrailGame.LEAD_X
				if not th["what"] in ["pick", "finish"] and gap > 0.0 and gap < reach:
					trail._vy = -TSTrailGame.JUMP
					break

func _save(file: String) -> void:
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/expedition_%s.png" % [OS.get_environment("OUT"), file])
