extends Node
## The interface in the real game: a new game on the lander, every machine opened with the use key while looking at it, the key windows,
## Esc and the pause menu, and a check that no window covers the life-support strip or the messages.
## Usage: GD_RES=1280x720 tools/gd shot tests/shot_ui_game.gd   (SHOTS="load,hud,lander,keys,menu,warn,logs,death" renders some)
var T
const Kit := preload("res://main/menu_kit.gd")
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/ui_game/"
const CFG := "user://test_ui_game_settings.cfg"
var p: Node
var ui: Node
var tag := ""

func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame
func want(k: String) -> bool: var only := OS.get_environment("SHOTS"); return only == "" or only.contains(k)
func shot(id: String) -> void: await T.shot(OUT + tag + "_" + id + ".png", 8)

## Stands the diver in the room, a step back from the machine, and looks at the middle of it.
func face(d: Device) -> void:
	var s := d.structure; var at := d.world_pos(); var size: Vector3 = d.def.get("size", Vector3.ONE)
	var cell := Vector3i((s.xform.affine_inverse() * at / Defs.CELL).floor())
	if not s.cell_comp.has(cell): cell = Vector3i((s.xform.affine_inverse() * (at + d.xform.basis.z * 0.3) / Defs.CELL).floor())
	var mid := s.to_world(Structure.cell_center(cell))
	var mid_y := at + (s.xform.basis * d.xform.basis).y * size.y * 0.5
	var back := Vector3(mid.x - at.x, 0, mid.z - at.z)
	if back.length() < 0.3: back = Vector3(1, 0, 0)
	var stand := at + back.normalized() * clampf(back.length() + 0.3, 1.0, 1.6)
	stand.y = mid.y - Defs.CELL * 0.5 + 0.05
	p.teleport(stand); await frames(3)
	var dir: Vector3 = mid_y - p.eye_pos()
	p.rotation.y = atan2(-dir.x, -dir.z); p.set("_pitch", atan2(dir.y, Vector2(dir.x, dir.z).length())); await frames(4)

func use() -> void:
	Input.action_press("interact"); await frames(2); Input.action_release("interact"); await frames(3)
func key(action: String) -> void:
	var e: InputEvent = InputActions.event_for(Settings.key_code(action)); e.pressed = true; get_viewport().push_input(e); await frames(2)
	var u: InputEvent = e.duplicate(); u.pressed = false; get_viewport().push_input(u); await frames(2)

## No window may cover the strip at the bottom, the messages at the top right, or leave the screen.
func check_layout(name_: String) -> void:
	var w: UIWindow = ui.top()
	if w == null: return
	await frames(2)
	var r := w.get_global_rect(); var screen := w.get_viewport_rect()
	T.check(screen.encloses(r), "%s %s fits the screen: %s in %s" % [tag, name_, r, screen.size])
	if w.show_strip and ui.hud._strip.visible: T.check(not r.intersects(ui.hud._strip.get_global_rect()), "%s %s leaves the strip free" % [tag, name_])
	var small := 0
	for l: Node in w.find_children("*", "Label", true, false):
		var lab := l as Label
		if lab.is_visible_in_tree() and lab.get_theme_font_size("font_size") < 15: small += 1
	T.check(small == 0, "%s %s has no text under 15 px (%d)" % [tag, name_, small])

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var real := DisplayServer.window_get_size(); tag = "%dx%d" % [real.x, real.y]
	Game.seed_ = 1337; Game.flags = {}; Game.creative = false; Game.pending_load = {}
	Settings.path = CFG; Settings.load(); Settings.put("video/mode", "windowed")         # the settings window saves on closing: never into the player's file
	if not Game.has_node("Recorder"): var r: Node = load("res://main/recorder.gd").new(); r.name = "Recorder"; Game.add_child(r)
	var made: Array = []
	Kit.veil("Going down", func() -> void: var n: Node = load("res://main/game.tscn").instantiate(); made.append(n); add_child(n))
	var bar: ProgressBar = null; var step: Label = null; var t0 := Time.get_ticks_msec(); var at := 0; var said := ""; var steps := []
	while Time.get_ticks_msec() - t0 < 40000 and (made.is_empty() or Game.get_node_or_null("Veil") != null):
		var v := Game.get_node_or_null("Veil")
		if v and bar == null: bar = v.find_child("Progress", true, false); step = v.find_child("Step", true, false)
		if step and is_instance_valid(step) and step.text != said: said = step.text; steps.append("%s at %d ms" % [said, Time.get_ticks_msec() - t0])
		if want("load") and bar and is_instance_valid(bar) and at < 3 and bar.value >= [0.3, 0.66, 0.92][at]: await T.shot(OUT + tag + "_load_%d.png" % at, 0); at += 1
		await get_tree().process_frame
	print("%s  loading took %d ms: %s" % [tag, Time.get_ticks_msec() - t0, ", ".join(PackedStringArray(steps))])
	var worst := 0; var t1 := Time.get_ticks_usec(); var slow := []
	for i in 120:
		await get_tree().process_frame; var now := Time.get_ticks_usec(); worst = maxi(worst, now - t1)
		if now - t1 > 25000: slow.append("#%d %.0f ms" % [i, (now - t1) / 1000.0])
		t1 = now
	print("%s  slowest of the first 120 frames after the cover lifted: %.1f ms; over 25 ms: %s" % [tag, worst / 1000.0, slow])
	var g: Node = made[0]
	p = Game.player; ui = Game.ui
	if want("hud"): await shot("hud_spawn")
	if want("lander"): await _lander()
	if want("keys"): await _keys()
	if want("menu"): await _menu()
	if want("logs"): await _logs()
	if want("warn"): await _warn()
	if want("death"): await _death()
	ui.close_all(); await frames(2)
	g.queue_free(); Game.player = null; Game.ui = null; await frames(4)
	DirAccess.remove_absolute(CFG); Settings.path = "user://settings.cfg"; Settings.load()

func _lander() -> void:
	var seen := {}
	for d: Device in Sim.base.devices.values():
		if seen.has(d.def_id): continue
		seen[d.def_id] = true
		await face(d)
		var title := str(p.focus.get("title", ""))
		T.check(title != "", "%s: the crosshair finds the %s" % [tag, d.def_id])
		await use()
		var w: UIWindow = ui.top()
		print("%s  %-16s focus '%s'  window %s" % [tag, d.def_id, title, w.id if w else "-"])
		if w == null: continue
		await check_layout(d.def_id)
		await get_tree().create_timer(0.5).timeout
		await shot("win_" + d.def_id)
		await key("pause"); T.check(not ui.is_open(), "%s: Esc closes the %s window" % [tag, d.def_id])
		await frames(4)

func _keys() -> void:
	for a: String in ["inventory", "build_menu", "pda", "map"]:
		await key(a); var w: UIWindow = ui.top()
		T.check(w != null, "%s: %s key opens a window" % [tag, a])
		if w == null: continue
		await check_layout(w.id); await get_tree().create_timer(0.4).timeout; await shot("key_" + w.id)
		await key(a); T.check(not ui.is_open(), "%s: %s key closes it again" % [tag, a])

func _menu() -> void:
	await key("pause"); T.check(ui.top() != null and ui.top().id == "pause", "%s: Esc opens the pause menu" % tag)
	await check_layout("pause"); await shot("pause")
	var s: UIWindow = ui.open("settings"); if s: await check_layout("settings"); await shot("settings")
	await key("pause"); await key("pause"); T.check(not ui.is_open() and not get_tree().paused, "%s: Esc twice is back in the game" % tag)

func _logs() -> void:
	var sites := Game.sys("sites")
	if sites == null or not sites.has_method("read"): return
	for id: String in ["perrin_note", "corrie_order"]: sites.read(id)
	var w: UIWindow = ui.open("handbook", {"log": "corrie_order"}); await frames(4)
	T.check(w != null and w.current() == "log:corrie_order", "%s: the handbook opens on a read log" % tag)
	await check_layout("handbook log"); await shot("handbook_log"); ui.close_all(); await frames(2)

## Bad air in the lander, so the warnings show with their times.
func _warn() -> void:
	var room: Compartment = Sim.base.cell_comp.get(Vector3i(1, 1, 0))
	if room == null: return
	room.mix.add(Defs.Gas.CO2, 2.6 * room.gas_volume() / (Defs.R * room.temp))
	for d: Device in Sim.base.devices.values(): if d.def_id == "scrubber_lime": d.on = false
	await get_tree().create_timer(9.0).timeout
	await shot("hud_warn")
	var rows: Array = p.physio.warnings(); print("%s  warnings %s" % [tag, rows.map(func(w: Dictionary) -> String: return "%s (%.0f)" % [w.text, w.eta])])

func _death() -> void:
	p.hurt(500.0, "Bitten by a grey courser"); await get_tree().create_timer(2.6).timeout
	var w: UIWindow = ui.top()
	T.check(w != null and w.id == "death", "%s: the death window comes up" % tag)
	if w == null: return
	await check_layout("death"); await shot("death")
	w.rise(); await frames(10)
