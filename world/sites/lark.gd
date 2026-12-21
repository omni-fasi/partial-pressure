extends "res://world/sites/site.gd"
## Habitat LARK: the old staging habitat halfway down the canyon, open to the sea through a moon pool. A window let go in March
## and she flooded. Weld the window shut, open the blow valve on the gas bank outside, and the water goes back out through
## the pool. Then she is a dry room at 48 m with bunks and a locker: a forward base.
const CELLS: Array[Vector3i] = [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(1, 0, 1)]
const NAME := "Habitat LARK"
const BANK_MOL := 15000.0                ## one good blow and a top-up: the rooms hold about 12000 mol at this depth
const BLOW := 25.0                       ## mol/s through the open valve: about eight minutes to blow her dry

var bank := BANK_MOL
var valve: Props.Switch
var _blown := false

func setup() -> void: id = "lark"; title = "Habitat LARK"; radius = 12.0
func structure_name() -> String: return NAME
func always_live() -> bool: return valve != null and valve.is_on

func locate() -> void:
	var c := WorldGen.canyon(240.0)
	pos = seek(float(c.x) - 26.0, 240.0, 48.0, 70.0, 6.0, 120.0); yaw = 0.0

func describe() -> String:
	var r := room()
	if r and not r.flooded() and r.water < r.volume * 0.2: return "Staging habitat, three cells. Dry inside."
	return "Staging habitat, three cells, flooded. One window gone. A gas bank outside for blowing the water out."

func room() -> Compartment: return structure.cell_comp.get(CELLS[1]) if structure else null
func broken_key() -> Vector4i: return Structure.face_key(CELLS[2], Vector3i(0, 0, 1))
## Lowest corner of the habitat in this site's frame: the structure grid starts here.
func _grid() -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(-2.5, _lift(), -2.5))
func _lift() -> float: return top_under(pos, Vector2(3.0, 3.0), yaw) - pos.y + 1.6
func _site_xf() -> Transform3D: return Transform3D(Basis(Vector3.UP, yaw), pos)
## Structure-local to this site's frame.
func _sl(local: Transform3D) -> Transform3D: return _site_xf().affine_inverse() * structure.xform * local

func make_structure() -> void:
	structure = Sim.add_structure("base", NAME, _site_xf() * _grid())
	var s := structure
	shell(s, CELLS, "hull")
	s.set_panel(Structure.face_key(CELLS[0], Vector3i.DOWN), "moonpool")
	s.set_panel(Structure.face_key(CELLS[1], Vector3i.RIGHT), "window")
	var w := s.set_panel(broken_key(), "window")
	w.hp = 0.0; w.ruptured = true
	s.rebuild_compartments()
	var sea := Ocean.pressure(s.to_world(Vector3.ZERO).y)
	for c in s.compartments: flood(c, sea, Ocean.temperature(s.to_world(Vector3.ZERO).y))
	var f := func(c: int, d: Vector3i) -> Vector4i: return Structure.face_key(CELLS[c], d)
	mount(s, "bed", f.call(1, Vector3i.DOWN), 1, 0.0, 0.68, 1)
	mount(s, "locker", f.call(2, Vector3i.DOWN), 1, 0.9, 0.0, 3)
	var bat := mount(s, "battery_small", f.call(2, Vector3i.DOWN), 1, -0.88, 0.45, 1)
	var lamp := mount(s, "light_ceiling", f.call(1, Vector3i.UP), -1, 0.0, 0.0)
	var mon := mount(s, "wall_monitor", f.call(0, Vector3i(0, 0, -1)), 1, 0.4, 0.4)
	for d: Device in [lamp, mon]: link(s, "power", bat, 0, d, 0)
	s.rebuild_nets()
	if bat: bat.state.charge = 0.0; bat.hp = 0.7
	for d: Device in s.devices.values():
		if d.def_id == "locker" and d.inventory():
			for it: Array in [["soda_lime", 3], ["ration", 3], ["water_bottle", 3], ["ore_titanium", 4], ["acrylic", 2], ["mechanical_parts", 2]]:
				if int(it[1]) > 0 and not Registry.item(it[0]).is_empty(): d.inventory().add(it[0], it[1])
			d.inventory().add("bottle_small", 1, Suit.filled("bottle_small", parts([35, 175, 0, 380, 0]), 18000.0).meta)

func build() -> void:
	if structure == null: return
	var g := _grid()
	var k := MeshKit.new()
	# name boards on the outside walls, and the through-water phone on its post
	var y := g.origin.y + 1.6
	k.box(Vector3(1.6, 0.5, 0.05), Vector3(g.origin.x + 3.75, y, g.origin.z - 0.12), "paint_dark", 0.01)
	paint(k, "LARK", Vector3(g.origin.x + 3.75, y - 0.17, g.origin.z - 0.15), Vector3(0, 180, 0), 0.36, Color(0.95, 0.72, 0.2))
	k.box(Vector3(0.05, 0.5, 1.4), Vector3(g.origin.x + 5.12, y, g.origin.z + 3.75), "paint_dark", 0.01)
	paint(k, "LARK", Vector3(g.origin.x + 5.15, y - 0.17, g.origin.z + 3.75), Vector3(0, 90, 0), 0.36, Color(0.95, 0.72, 0.2))
	var phone := Vector3(g.origin.x - 2.2, 0.0, g.origin.z + 4.6); phone.y = floor_y(phone)
	k.cyl(0.07, 2.2, phone + Vector3(0, 1.1, 0), "paint_yellow", Vector3.ZERO, 10, 0.01)
	k.box(Vector3(0.4, 0.5, 0.25), phone + Vector3(0, 2.0, 0.12), "paint_yellow", 0.03)
	k.box(Vector3(0.3, 0.08, 0.02), phone + Vector3(0, 2.1, 0.25), "glass_dark", 0.005)
	k.cyl(0.2, 0.3, phone + Vector3(0, 0.15, 0), "concrete", Vector3.ZERO, 12, 0.02)
	# the umbilical that once came down from the surface, lying cut on the seabed
	var pts := PackedVector3Array()
	for i in 9:
		var p := Vector3(g.origin.x - 1.0 - i * 3.0, 0.0, g.origin.z + 1.2 + sin(i * 0.9) * 1.4); p.y = floor_y(p) + 0.12
		if i == 0: p.y = g.origin.y + 0.6
		pts.append(p)
	k.tube(pts, 0.09, "rubber", 8, 0.6)
	# gas bank: six quads in a cradle by the pool, piped into the hull
	var b := Vector3(g.origin.x + 0.6, 0.0, g.origin.z - 3.4); b.y = floor_y(b)
	k.box(Vector3(3.2, 0.25, 1.5), b + Vector3(0, 0.12, 0), "paint_dark", 0.02)
	for i in 6:
		var q := b + Vector3(-1.25 + (i % 3) * 1.25, 0.25 + 0.42 + (i / 3) * 0.84, 0.0)
		k.cyl(0.4, 1.3, q, Mats.tint("paint_white", Color(0.28, 0.52, 0.44)), Vector3(90, 0, 0), 16, 0.05)
		k.cyl(0.08, 0.15, q + Vector3(0, 0, 0.72), "brass", Vector3(90, 0, 0), 8, 0.01)
	for x in [-1.5, 1.5]: k.box(Vector3(0.1, 1.9, 1.5), b + Vector3(x, 1.0, 0), "paint_yellow", 0.02)
	paint(k, "BLOW GAS  O2 6  N2 30  HE 64", b + Vector3(0, 1.98, 0.78), Vector3.ZERO, 0.12, Color(0.95, 0.93, 0.85))
	k.tube(PackedVector3Array([b + Vector3(1.3, 0.7, 0.75), b + Vector3(1.9, 0.7, 1.4), Vector3(g.origin.x + 0.6, g.origin.y + 0.3, g.origin.z - 0.2)]), 0.035, "steel", 8, 0.2)
	# a locator lamp on a stub mast over the living cell, still blinking on its own cell
	var top := Vector3(g.origin.x + 3.75, g.origin.y + Defs.CELL, g.origin.z + 1.25)
	k.cyl(0.05, 1.3, top + Vector3(0, 0.65, 0), "paint_yellow", Vector3.ZERO, 8, 0.01)
	k.cyl(0.11, 0.2, top + Vector3(0, 1.35, 0), "paint_dark", Vector3.ZERO, 12, 0.02)
	add_kit(k)
	add_beacon(top + Vector3(0, 1.55, 0), Color(1.0, 0.66, 0.2), "pulse", 3.0, {"energy": 5.0, "reach": 14.0, "halo": 4.0, "power": 30.0, "lens": 0.085})
	# the valve wheel itself
	var wk := MeshKit.new()
	wk.ring(0.22, 0.025, Vector3.ZERO, "paint_red", Vector3(0, 0, 90), 24, 8)
	for a in 4: wk.box(Vector3(0.03, 0.42, 0.03), Vector3.ZERO, "paint_red", 0.005, Vector3(a * 45, 0, 0))
	wk.cyl(0.05, 0.3, Vector3(0.15, 0, 0), "steel", Vector3(0, 0, 90), 10, 0.01)
	valve = Props.Switch.new(); valve.name = "blow_valve"; valve.title = "Blow valve, gas bank"
	valve.on_text = "Open the blow valve"; valve.off_text = "Shut the blow valve"; valve.hold = 1.2
	valve.collision_layer = Defs.L_DEVICE; valve.collision_mask = 0
	var wm := MeshInstance3D.new(); wm.mesh = wk.mesh(); valve.add_child(wm)
	var sh := CollisionShape3D.new(); var sp := SphereShape3D.new(); sp.radius = 0.3; sh.shape = sp; valve.add_child(sh)
	valve.position = b + Vector3(-1.85, 1.0, 0.0)
	valve.lines = func() -> Array:
		var l := ["Bank %d bar" % roundi(bank / BANK_MOL * 180.0)]
		var p: Panel3 = structure.panels.get(broken_key())
		if p and (p.ruptured or p.hp < 0.6): l.append("A window is open to the sea. Gas will bubble straight out")
		return l
	valve.allowed = func() -> String: return "The bank is empty" if bank <= 1.0 and not valve.is_on else ""
	valve.changed = func(on: bool) -> void:
		Sfx.play("valve", global_transform * valve.position)
		if on and not Sim.stepped.is_connected(_blow): Sim.stepped.connect(_blow)
	add_child(valve)
	# papers inside
	var wall := V.mount(Structure.face_key(CELLS[0], Vector3i(0, 0, 1)), -1, -0.4, 0.35)
	add_note("lark_board", "Maintenance board", _sl(wall), "clipboard")
	var bunk := Transform3D(Basis(Vector3.UP, 0.4), Structure.cell_center(CELLS[1]) + Vector3(0.3, -Defs.CELL * 0.5 + 0.62, -0.55))
	add_note("lark_plan", "Folded plan", _sl(bunk))

func _blow(dt: float) -> void:
	if valve == null or not valve.is_on or bank <= 0.0 or structure == null:
		if Sim.stepped.is_connected(_blow): Sim.stepped.disconnect(_blow)
		if valve and bank <= 0.0: valve.is_on = false
		return
	var r := room()
	if r == null: return
	var n := minf(bank, BLOW * dt); bank -= n
	var m := GasMix.make(); var f: Array = parts([35, 175, 0, 380, 0])
	for i in 5: m.n[i] = n * float(f[i])
	m.temp = r.temp
	r.add_gas(m)
	if r.flooded(): r.p_full = maxf(r.p_full, r.mix.pressure(r.gas_volume()))

func live(_dt: float) -> void:
	var r := room()
	if r and not _blown and not r.flooded() and r.water < r.volume * 0.1:
		_blown = true; Events.toast.emit("LARK is dry inside.", "good")

func save_extra() -> Dictionary: return {"bank": bank, "valve": valve.is_on if valve else false, "blown": _blown}
func load_extra(d: Dictionary) -> void:
	bank = float(d.get("bank", BANK_MOL)); _blown = bool(d.get("blown", false))
	if valve: valve.is_on = bool(d.get("valve", false))
	if valve and valve.is_on and not Sim.stepped.is_connected(_blow): Sim.stepped.connect(_blow)
