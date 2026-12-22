extends Node
## Runs test scripts: each extends Node (added to the tree) and has `func run() -> void` (may await).
## Use check(cond, "text") on this runner through `T`. Usage: tools/gd test tests/test_x.gd
var fails := 0
var passes := 0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] == "--check":
		for a in args.slice(1):
			var s = load("res://" + a.trim_prefix("res://").trim_prefix("./"))
			if s == null or (s is GDScript and not s.can_instantiate() and not s.is_abstract()): fails += 1; print("BROKEN ", a)
			else: print("ok ", a)
		get_tree().quit(1 if fails else 0); return
	Game.save_dir = "user://test_saves/"; DirAccess.make_dir_recursive_absolute(Game.save_dir)      # never among the player's own
	var idle := Game.state
	for a in args:
		Game.state = idle                      # a test that left the game "playing" with the simulation stopped would put the next one's diver to sleep
		var s = load("res://" + a.trim_prefix("res://").trim_prefix("./"))
		if s == null or not s.can_instantiate(): fails += 1; print("BROKEN ", a); continue
		var n: Node = s.new(); n.set("T", self); add_child(n)
		print("== ", a); var t0 := Time.get_ticks_msec()
		await n.run()
		print("   took %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
		n.queue_free()
		await get_tree().process_frame
	print("RESULT passed=%d failed=%d" % [passes, fails])
	get_tree().quit(1 if fails else 0)
func check(ok: bool, what: String) -> void:
	if ok: passes += 1
	else: fails += 1; print("  FAIL ", what)
func near(a: float, b: float, tol: float, what: String) -> void: check(absf(a - b) <= tol, "%s: got %.4f, wanted %.4f +-%.4f" % [what, a, b, tol])
## Saves the current frame when rendered with `tools/gd shot`.
func shot(path: String, settle_frames := 12) -> void:
	for i in settle_frames: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	get_viewport().get_texture().get_image().save_png(path); print("SHOT ", path)
