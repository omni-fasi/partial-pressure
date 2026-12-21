extends Node3D
## A pressure door or hatch: moving parts, collision, lamps and the prompt that says what waits on the other side.
## Built in panel space (x right, y up, z = positive side of the face). Reads the Panel3; Structure.set_open is the only way it changes.
const Kit := preload("res://build/panel_kit.gd")
const Art := preload("res://build/panel_art.gd")
const HINGE := Vector3(0, 0.70, 0.12)
const DOOR_TIME := 1.05
const HATCH_TIME := 1.25

var structure: Structure
var key: Vector4i
var panel: Panel3
var frame_body: StaticBody3D                   ## fixed wall around a door, also a target for the hand
var leaf_body: StaticBody3D
var _is_door := true
var _t := 0.0                                  ## 0 shut .. 1 open
var _moving := false
var _leaves: Array[MeshInstance3D] = []
var _wheels: Array[Node3D] = []
var _lamps: Array[StandardMaterial3D] = []     ## on the +z side, on the -z side
var _pivot: Node3D
var _lamp_in := 0.0

func setup(s: Structure, k: Vector4i) -> void:
	structure = s; key = k; panel = s.panels[k]; _is_door = Art.form(panel.type) == "door"; name = "Door"
	_t = 1.0 if panel.open else 0.0
	leaf_body = _body(); frame_body = _body() if _is_door else null
	if _is_door:
		for side: int in [-1, 1]: _leaves.append(_mesh(Art.leaf_id(panel.type, side), self))
		add_child(leaf_body); _shape(leaf_body, Vector3(Art.DOOR_W, Art.DOOR_H, 0.08), Vector3(0, Art.DOOR_Y, 0))
		add_child(frame_body)
		for b: Array in Art.boxes("door", false): _shape(frame_body, b[0], b[1])
		for f: float in [1.0, -1.0]:
			var n := Node3D.new(); n.transform = Transform3D(Basis(Vector3(f, 0, 0), Vector3.UP, Vector3(0, 0, f)), Vector3.ZERO); add_child(n)
			var w := Node3D.new(); w.position = Vector3(0.845, -0.15, 0.135); n.add_child(w); _mesh("wheel", w); _wheels.append(w)
			_lamp(n, Vector3(0.56, 0.985, 0.07))
	else:
		_pivot = Node3D.new(); _pivot.position = HINGE; add_child(_pivot)
		var lid := _mesh(Art.lid_id(panel.type), _pivot); lid.position = -HINGE; _leaves.append(lid)
		_pivot.add_child(leaf_body); leaf_body.position = -HINGE; _shape(leaf_body, Vector3(1.12, 1.12, 0.16), Vector3(0, 0, 0.05))
		for f: float in [1.0, -1.0]:
			var w := Node3D.new(); w.transform = Transform3D(Basis(Vector3(f, 0, 0), Vector3.UP, Vector3(0, 0, f)), -HINGE + Vector3(0, 0, 0.165 if f > 0.0 else -0.05)); _pivot.add_child(w); _mesh("wheel", w); _wheels.append(w)
			var n := Node3D.new(); n.transform = Transform3D(Basis(Vector3(f, 0, 0), Vector3.UP, Vector3(0, 0, f)), Vector3.ZERO); add_child(n); _lamp(n, Vector3(0.82, 0.82, 0.07))
	_pose(); _update_lamps()

func _body() -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = Defs.L_STRUCTURE; b.collision_mask = 0
	return b
func _shape(b: StaticBody3D, size: Vector3, at: Vector3) -> void:
	var c := CollisionShape3D.new(); c.shape = Art.shape(size); c.position = at; b.add_child(c)
func _mesh(id: String, to: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = Art.mesh(id); to.add_child(m)
	return m
func _lamp(to: Node3D, at: Vector3) -> void:
	var k := Kit.new(); k.cyl(0.034, 0.035, Vector3(0, 0, 0.012), "steel2", Vector3(90, 0, 0), 12, 0.004)
	var base := MeshInstance3D.new(); base.mesh = k.mesh(); base.position = at; to.add_child(base)
	var m := StandardMaterial3D.new(); m.emission_enabled = true; m.roughness = 0.4; _lamps.append(m)
	var g := MeshKit.new(); g.capsule(0.024, 0.07, Vector3(0, 0, 0.022), m, Vector3(90, 0, 0), 10)
	var glass := g.node(false); glass.position = at; to.add_child(glass)

## The panel's state may have changed: start moving if needed.
func sync() -> void:
	panel = structure.panels.get(key)
	if panel == null: return
	var want := 1.0 if panel.open else 0.0
	if not _moving and not is_equal_approx(want, _t):
		_moving = true; Sfx.play("door" if _is_door else "hatch", global_position)
	_update_lamps()

func set_damage(c: Vector4) -> void:
	for l in _leaves: l.set_instance_shader_parameter("extra", c)

func _process(dt: float) -> void:
	_lamp_in -= dt
	if _lamp_in <= 0.0: _lamp_in = 0.4; _update_lamps()
	if not _moving or panel == null: return
	var want := 1.0 if panel.open else 0.0
	_t = move_toward(_t, want, dt / (DOOR_TIME if _is_door else HATCH_TIME))
	_pose()
	if _t == want: _moving = false

func _pose() -> void:
	var spin := smoothstep(0.0, 0.42, _t); var go := smoothstep(0.30, 1.0, _t)            # first the dogs, then the leaf
	for w in _wheels: w.rotation.z = -spin * TAU * 0.9
	if _is_door:
		_leaves[0].position.x = -go * 0.535; _leaves[1].position.x = go * 0.535
		leaf_body.collision_layer = Defs.L_STRUCTURE if go < 0.45 else 0
	else:
		_pivot.rotation.x = -deg_to_rad(104.0) * go
		leaf_body.collision_layer = Defs.L_STRUCTURE if go < 0.1 else Defs.L_ITEM       # an open lid can be reached but never blocks the way

# ------------------------------------------------------------------------------------------------- what is on each side
func _side(cell: Vector3i) -> Dictionary:
	var at := Structure.face_center(key); var c: Compartment = structure.cell_comp.get(cell)
	var low := at.y - 1.0 if key.w != 1 else at.y + (0.05 if cell.y > key.y else -0.05)
	if c == null:
		var wet := structure.to_world(at).y < 0.0
		return {"comp": null, "p": structure.sea_pressure_local(at), "wet": wet, "deep": wet}
	return {"comp": c, "p": c.pressure_at(at.y), "wet": c.is_wet_at(low + 0.12), "deep": c.flooded() or c.is_wet_at(at.y + (0.4 if key.w != 1 else 0.0))}

func _view_from(local: Vector3) -> Array:                       ## [this side, other side] for someone standing at `local`
	var cells := Structure.face_cells(key); var pos := (local - Structure.face_center(key))[key.w] > 0.0
	return [_side(cells[1 if pos else 0]), _side(cells[0 if pos else 1])]

static func _risky(a: Dictionary, b: Dictionary) -> bool: return a.comp != b.comp and (absf(a.p - b.p) > 8.0 or (b.wet and not a.wet) or (a.wet and not b.wet))

func interact_info(player: Node) -> Dictionary:
	if panel == null: return {}
	var v := _view_from(structure.to_local((player as Node3D).global_position + Vector3(0, 0.9, 0))); var here: Dictionary = v[0]; var there: Dictionary = v[1]
	var lines: Array[String] = []
	var what := "open sea" if there.comp == null else (there.comp as Compartment).name
	if panel.ruptured: lines.append("Torn open. Weld it.")
	elif here.comp == there.comp: lines.append("Same air on both sides")
	else:
		lines.append("Other side is %s, %s" % ["flooded" if there.deep and there.comp else ("open sea" if there.comp == null else ("ankle-deep in water" if there.wet else "dry")), Fmt.bar(there.p)])
		if there.comp: lines.append(what)
		if not panel.open and absf(here.p - there.p) > 8.0: lines.append("%s difference. %s" % [Fmt.bar(absf(here.p - there.p)), "The water comes in." if there.deep and there.p > here.p else ("Air rushes out." if here.p > there.p else "Air rushes in.")])
		elif not panel.open and there.deep and not here.deep: lines.append("Opening it floods this side.")
	if not panel.ruptured and panel.hp < 0.6: lines.append("Leaking, %d%% hull left" % int(panel.hp * 100.0))
	if panel.locked: lines.append(lock_reason())
	var out := {"title": panel.def.name, "lines": lines, "actions": [], "warn": _risky(here, there) and not panel.open}
	if panel.ruptured or panel.locked: return out
	var risky := not panel.open and _risky(here, there)
	out.actions = [{"action": "interact", "text": "Close" if panel.open else ("Force open" if risky else "Open"), "hold": 1.1 if risky else 0.0}]
	return out

func interact(_player: Node, action: String) -> void:
	if action != "interact" or panel == null: return
	if not structure.set_open(key, not panel.open): Sfx.play("ui_error"); Events.toast.emit(lock_reason() + "." if panel.locked else "It does not move.", "warn")

## Who holds a locked door shut: a story may say so on the panel, else a docking collar or the airlock controller.
func lock_reason() -> String:
	for d: Device in structure.devices.values():
		if String(d.def.get("script", "")).ends_with("/dock.gd") and d.has_method("door") and d.call("door") == panel:
			return panel.get_meta("lock_reason", "Held by the docking collar")
	return panel.get_meta("lock_reason", "Held by the airlock controller")

func _update_lamps() -> void:
	if panel == null: return
	var cells := Structure.face_cells(key); var a := _side(cells[1]); var b := _side(cells[0])
	for i in 2:                                                  # each lamp tells about the far side
		var here: Dictionary = a if i == 0 else b; var there: Dictionary = b if i == 0 else a
		var c := Color(0.25, 0.9, 0.4)
		if panel.ruptured or (_risky(here, there) and (there.deep or absf(here.p - there.p) > 60.0)): c = Color(1.0, 0.13, 0.06)
		elif _risky(here, there): c = Color(1.0, 0.6, 0.12)
		_lamps[i].albedo_color = c * 0.3; _lamps[i].emission = c; _lamps[i].emission_energy_multiplier = 2.2
