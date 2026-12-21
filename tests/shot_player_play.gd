extends Node
## The play test (tests/test_player_play.gd) with a picture at every stage, rendered. Usage: GD_TIMEOUT=150 tools/gd shot tests/shot_player_play.gd
var T
func run() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/claude-1000/s/906258323848/scratchpad/player/play")
	var t: Node = load("res://tests/test_player_play.gd").new(); t.set("T", T); t.set("shots", "/tmp/claude-1000/s/906258323848/scratchpad/player/play/")
	add_child(t); await t.run(); t.queue_free()
