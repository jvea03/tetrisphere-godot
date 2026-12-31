# Rewrites the table in docs/level-journey.md from scripts/levels.gd:
#   Godot --headless --path . res://tools/write_level_journey.tscn
# FROM=161 LAST=280 OUT=<file> prints just those rows to a file instead, to
# look further down the loop.
extends Node

const DOC := "res://docs/level-journey.md"
const LAST := 160


func _ready() -> void:
	TSLevels.pigs_from = ""
	TSLevels.twins_from = ""   # shown as they will be from their season on
	TSProfile.use_test_profile(1)
	if OS.get_environment("OUT") != "":
		var rows: Array[String] = []
		for n in range(int(OS.get_environment("FROM")), int(OS.get_environment("LAST")) + 1):
			rows.append(_row(n))
		var o := FileAccess.open(OS.get_environment("OUT"), FileAccess.WRITE)
		o.store_string("\n".join(rows) + "\n")
		o.close()
		get_tree().quit()
		return
	var out: Array[String] = []
	for line in FileAccess.get_file_as_string(DOC).split("\n"):
		if not line.begins_with("| ") or line.begins_with("| Level"):
			out.append(line)
		elif line.begins_with("| 1 |"):
			for n in range(1, LAST + 1):
				out.append(_row(n))
	var f := FileAccess.open(DOC, FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	get_tree().quit()


func _row(n: int) -> String:
	var r := TSLevels.rules_for_level(n)
	var has: Array[String] = []
	if TSLevels.is_boss(n):
		has.append("**BOSS (lesson)**")
	if TSLevels.is_debut(n):
		has.append("debut")
	if TSLevels.is_fog_level(n):
		has.append("**FOG LEVEL**")
	if TSLevels.is_vine_level(n):
		has.append("**VINE LEVEL**")
	if TSLevels.is_explosive(n):
		has.append("explosives")
	for k: Array in [["ties", "ties"], ["geodes", "geodes"], ["vines", "vines"], ["locks", "locks"], ["prisms", "prisms"], ["fog", "fog"], ["charges", "bombs"], ["bugs", "ladybugs"], ["twins", "twins"], ["pig", "piggy bank"], ["terrain", "landscape"]]:
		if r.has(k[0]):
			has.append(k[1])
	if TSLevels.has_z(n):
		has.append("Z piece")
	if has.is_empty():
		has.append("plain")
	if int(r.get("escape_size", 3)) == 2:
		has.append("2x2 hole")
	if preload("res://scripts/game.gd").FREE_MISSES.has(n):
		has.append("%d free misses" % preload("res://scripts/game.gd").FREE_MISSES[n])
	var after: Array[String] = []
	if TSLevels.is_challenge_slot(n):
		after.append("**CHALLENGE**")
	if TSLevels.is_boss_fight_slot(n):
		after.append("**BOSS FIGHT (Keeper health %d)**" % int(TSLevels.boss_fight_rules(n)["boss_hp"]))
	if TSBonusGame.is_slot(n):
		after.append("**BONUS GAME** (the season's own)")
	return "| %d | %s | %s | %s |" % [n, "BIHXE"[TSLevels.difficulty_for_level(n)], ", ".join(has), ", ".join(after)]
