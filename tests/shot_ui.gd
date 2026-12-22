extends Node3D
## Pictures of the HUD in a room, in the sea and while building, the systems overlay, and every window of the interface,
## on a furnished base inside the real game scene. Usage: tools/gd shot tests/shot_ui.gd   (SHOTS="hud,win" renders some)
var T
const OUT := "user://shots/ui/"
const Kit := preload("res://tests/test_ui.gd")
var g: Node
var p: Player
var ui: Node
var b: Structure
var o: Dictionary

func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func shot(id: String) -> void: await T.shot(OUT + id + ".png", 8)
func want(k: String) -> bool: var only := OS.get_environment("SHOTS"); return only == "" or only.contains(k)
## Stand at `at` (base metres) looking at `to`.
func stand(at: Vector3, to: Vector3) -> void:
	p.teleport(b.to_world(at)); await frames(4)
	var d := b.to_world(to) - p.eye_pos(); p.rotation.y = atan2(-d.x, -d.z); p._pitch = atan2(d.y, Vector2(d.x, d.z).length())

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT); Game.seed_ = 1337; Game.creative = false; Game.flags = {}
	g = load("res://main/game.tscn").instantiate(); add_child(g); await frames(20)
	p = Game.player; ui = Game.ui; b = Sim.base; o = Kit.furnish(b)
	for c in b.compartments: c.temp = 293.0
	Kit.fill(b, Vector3i(0, 0, 0), "Workshop", Ocean.pressure(b.xform.origin.y) * 0.0 + 104.0, [0.196, 0.786, 0.012]); Kit.fill(b, Vector3i(4, 0, 0), "Wet lock", 442.0, [0.10, 0.90])
	for e: Array in [[Vector3(3.0, 2.2, 2.4), 2.0], [Vector3(9.0, 2.2, 2.4), 1.6]]:
		var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.84, 0.64); l.omni_range = 8.0; l.light_energy = e[1]; l.shadow_enabled = true; add_child(l); l.global_position = b.to_world(e[0])
	var kit := Kit.make_player(Vector3.ZERO); p.inventory.slots = kit.inventory.slots.duplicate(true); p.suit.gear.tank2 = kit.suit.gear.tank2; kit.free(); p.inventory.changed.emit()
	o.vent.set_control("mode", "Off")
	for i in 900: Sim.step(0.1)                           # two minutes of history for the graphs
	p.physio.food = 21.0
	Events.objective_changed.emit({"id": "power", "title": "Keep the lights on", "text": "One turbine is not enough at night. Build a second one and connect it to the battery.", "progress": 1, "goal": 2})
	if want("hud"): await _hud_room(); await _hud_build()
	if want("overlay"): await _overlay()
	if want("win"): await _windows()
	if want("hud"): await _hud_sea()                     # last: the wet mask stays on the lens for a while
	ui.close_all(); g.queue_free(); Game.player = null; Game.ui = null; await frames(4)

func _hud_room() -> void:
	await stand(Vector3(4.6, 0.1, 3.4), (b.xform.affine_inverse() * o.fab.world_pos()) + Vector3(0, 0.9, 0))
	(b.cell_comp[Vector3i(0, 0, 0)] as Compartment).mix.add(Defs.Gas.CO2, 3.2 * (b.cell_comp[Vector3i(0, 0, 0)] as Compartment).volume / (Defs.R * 293.0))
	Events.radio.emit("Kestrel", "Surface here. We read your beacon. Storm front in six hours, so we will not come down before tomorrow.")
	Events.toast.emit("Cable connected.", "good"); Events.item_gained.emit("ore_iron", 3); Events.item_gained.emit("ore_iron", 2)
	await wait(1.2); await shot("hud_room")

func _hud_build() -> void:
	var bl := Game.sys("builder"); bl.select("device", "electrolyzer", 0); await stand(Vector3(2.0, 0.1, 3.8), Vector3(2.6, 0.0, 1.5)); await wait(0.8); await shot("hud_build"); bl.cancel()
	bl.select("panel", "hull", 0); await stand(Vector3(2.0, 0.1, 3.8), Vector3(5.0, 1.2, 1.2)); await wait(0.6); await shot("hud_build_panel"); bl.cancel(); await frames(4)

func _hud_sea() -> void:
	p.suit.gear.tank = Suit.filled("bottle_small", [0.21, 0.79], 2300.0); p.suit.active_tank = "tank"; p.suit.helmet = true
	for i in p.physio.tissues.size(): p.physio.tissues[i].n2 = [420.0, 330.0, 220.0][mini(i, 2)]
	p.physio.cns = 0.22; p.physio.core_temp -= 1.6
	await stand(Vector3(-9.0, 1.6, 12.0), Vector3(5.0, 1.0, 2.0)); p.rotation.y += 0.55; await wait(1.4); await shot("hud_sea")
	p.suit.gear.tank = Suit.filled("bottle_small", [0.21, 0.79]); p.suit.helmet = false
	for t in p.physio.tissues: t.n2 = 75.0
	p.physio.cns = 0.0; p.physio.core_temp = Physiology.T_WELL

func _overlay() -> void:
	await stand(Vector3(9.4, 0.1, 2.6), Vector3(1.0, 0.7, 2.2)); ui.overlay.set_mode(1); ui.hud.overlay_changed(ui.overlay.MODES[1]); await wait(0.8); await shot("overlay_air")
	ui.overlay.set_mode(2); ui.hud.overlay_changed(ui.overlay.MODES[2]); await wait(0.8); await shot("overlay_power"); ui.overlay.set_mode(0); ui.hud.overlay_changed("")

func _windows() -> void:
	await stand(Vector3(5.6, 0.1, 3.0), Vector3(6.2, 0.9, 0.7))
	for e: Array in [["device_ely", o.ely], ["device_vent", o.vent], ["device_battery", o.bat], ["crafter", o.fab], ["container", o.locker], ["bottle", o.filler]]:
		var d: Device = e[1]
		if e[0] == "crafter": d.queue.clear(); p.inventory.add("steel_plate", 10)
		if e[0] == "bottle": d.attach(p.inventory.slots[25])
		var w: UIWindow = ui.open_device(d)
		if w and e[0] == "crafter": w._select("pipe"); w._craft(5); w._select("part_motor"); d.set_keep(0, "part_motor", 2); d.set_keep(1, "pipe", 6); w._select("part_board")
		await wait(0.7); await shot("win_" + e[0]); ui.close_all(); await frames(2)
	var inv: UIWindow = ui.open("inventory"); inv._pick(inv._grid.views[3]); await wait(0.6); await shot("win_inventory"); ui.close_all(); await frames(2)
	for tab: String in ["gas", "industry", "sets"]:
		var bw: UIWindow = ui.open("build", {"tab": tab}); await wait(0.6)
		if tab == "industry": for c: Control in bw._cards: if c.part.id == "fabricator": bw._show(c.part)
		await shot("win_build_" + tab); ui.close_all(); await frames(2)
	if ui.has_window("device") and Registry.devices.has("sub_keel"):
		var k: Device = Kit.put(b, "sub_keel", Vector3(5, -0.2, 14)); await frames(4); p.teleport(k.world_pos() + Vector3(0, 0.6, 3)); await frames(2); k.set_control("design", "MINNOW"); await wait(1.2); ui.open_device(k); await wait(0.7); await shot("win_yard"); ui.close_all(); var hm: Device = Kit.put(b, "helm", Vector3(3.0, 0, 1.6)); ui.open("device", {"device": hm, "remote": true}); await wait(0.7); await shot("win_helm"); ui.close_all(); await frames(2)
