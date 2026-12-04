# Levels 6 and 7 (FREE_MISSES): the first misses cost no heart, then hearts go
# as usual; other levels charge from the first miss; a parked egg keeps its
# free misses. Run with:
#   Godot.exe --path . res://tests/free_miss_test.tscn
extends "res://scripts/game.gd"

var _frames := 0
var _failures := 0


func _ready() -> void:
	TSProfile.use_test_profile(10)
	super()


func _process(delta: float) -> void:
	super(delta)
	_frames += 1
	if _frames == 10:
		_run()


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _run() -> void:
	for lv in [6, 7]:
		_start_level(lv)
		_check("level %d starts with 3 free misses and 3 hearts" % lv, _free_misses == 3 and lives == LIVES)
		for i in 3:
			_missed()
		_check("level %d: three misses cost no heart" % lv, lives == LIVES and _free_misses == 0 and lose_reason == "")
		_missed()
		_check("level %d: the fourth costs one" % lv, lives == LIVES - 1)
	_start_level(6)
	_missed()
	var snap := _snapshot()
	_check("a parked egg saves its free misses", int(snap["free_misses"]) == 2)
	_start_level(8)
	_check("level 8 has none", _free_misses == 0)
	_missed()
	_check("level 8: the first miss costs a heart", lives == LIVES - 1)
	_start_level(5)
	_missed()
	_check("level 5 still never charges", lives == LIVES)
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(_failures)
