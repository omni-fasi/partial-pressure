extends "res://build/tool_base.gd"
## Machines. Snaps to 25 cm on the surface that fits the machine, slides flush against walls, and says why a place is no good.
## A big one (Assembly) goes down as a frame with a click; holding the button builds it whole. Quick building swaps the two.
const SNAP := 0.25
const CABLE_GAP := 0.13                           ## room behind a machine whose connection is on its back
const H := Art.H

var _def: Dictionary
var _size: Vector3
var _mount := "floor"
var _turn := 0
var _model: Node3D
var _marks: MultiMeshInstance3D                   ## ports in the colour of what goes in
var _state := -1
var _pop := 0.0
var _made: Device                                 ## what this tool put down last: no red ghost over it while the crosshair rests there
var _big := false
var _press := -1.0                                ## seconds the button is down on a big machine, -1 = up
var _at := {}                                     ## {s, spot} where it went down: the ghost waits there, so the hand may drift meanwhile

func start() -> void:
	_big = Assembly.is_assembly(id); _def = Registry.device(id); _size = _def.get("size", Vector3.ONE); _mount = _def.get("mount", "floor")
	_model = Node3D.new(); _model.visible = false; b.add_child(_model)
	var v := Visuals.create(id); _model.add_child(v); _strip(v)
	_marks = MultiMeshInstance3D.new(); _marks.multimesh = MultiMesh.new(); _marks.multimesh.transform_format = MultiMesh.TRANSFORM_3D; _marks.multimesh.use_colors = true
	var k := MeshKit.new(); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.no_depth_test = true; m.render_priority = 22; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	k.cyl(0.045, 0.05, Vector3(0, 0.03, 0), m, Vector3.ZERO, 12, 0.0).cyl(0.0, 0.09, Vector3(0, 0.11, 0), m, Vector3.ZERO, 12, 0.0, 0.0)
	_marks.multimesh.mesh = k.mesh(); var ports: Array = _def.get("ports", []); _marks.multimesh.instance_count = ports.size(); _marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in ports.size():
		_marks.multimesh.set_instance_transform(i, Transform3D(_y_along(ports[i].get("dir", Vector3.UP)), ports[i].get("pos", Vector3.ZERO))); _marks.multimesh.set_instance_color(i, LineArt.color(ports[i].type).lightened(0.15))
	_model.add_child(_marks)

func stop() -> void:
	if _model: _model.queue_free(); _model = null

static func _y_along(d: Vector3) -> Basis:
	var y := d.normalized(); var x := (Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD).cross(y).normalized()
	return Basis(x, y, x.cross(y))
## A ghost has no lights, no shadows, no sound.
func _strip(n: Node) -> void:
	if n is Light3D: (n as Light3D).visible = false
	elif n is GPUParticles3D: (n as GPUParticles3D).emitting = false; (n as GPUParticles3D).visible = false
	elif n is GeometryInstance3D: (n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children(): _strip(c)
func _paint(n: Node, m: Material) -> void:
	if n == _marks: return
	if n is GeometryInstance3D: (n as GeometryInstance3D).material_override = m
	for c in n.get_children(): _paint(c, m)

func _keys() -> Array: return [key("primary", "Build"), key("rotate", "Turn"), key("secondary", "Put away")]

func tick(aim: Dictionary, input: Dictionary, dt: float) -> void:
	if input.get("rotate", false): _turn += 1; Sfx.play("ui_click")
	if input.get("off", false): _press = -1.0
	var s: Structure = _at.s if _press >= 0.0 else null; var spot: Dictionary = _at.spot if _press >= 0.0 else {}
	if spot.is_empty():
		if _beside_frame(aim, input): return
		var h: Dictionary = aim.hit
		if h.is_empty(): _none("Aim at %s." % _wanted(), dt); return
		s = h.view.structure if h.view else Sim.base; spot = _place(s, h, aim)
		if spot.is_empty() or not spot.has("xf"): _none(spot.get("why", "Goes on %s." % _wanted()), dt); return
	var r := _check(s, spot); var state: int = r[0]; var xf: Transform3D = spot.xf
	_model.visible = state != BAD or _made == null or _made.structure != s or _made.xform.origin.distance_to(xf.origin) > 0.6; _model.global_transform = (s.body.global_transform if s.body is Node3D and s.body.is_inside_tree() else s.xform) * xf.scaled_local(Vector3.ONE * (1.0 + _pop * 0.05)); _pop = maxf(0.0, _pop - dt * 6.0)
	if _big: _offer(s, spot, r, input, dt); return
	_tint(state); var lines := _keys()
	if r[2] != "": lines.push_front(r[2])
	b.show_hint(state, r[1], _def.cost, lines)
	if state == WARN:
		if b.confirm(input, dt): _put(s, xf)
	elif input.get("just", false):
		if state == OK: _put(s, xf)
		else: Sfx.play("ui_error")

func _tint(state: int) -> void: if state != _state: _state = state; _paint(_model, b.ghost(state))
func _none(why: String, _dt: float) -> void:
	_model.visible = false; b._held = 0.0; b.show_hint(BAD, why, Assembly.frame_cost(id) if _big else _def.cost, _keys())

## A frame that waits for its parts is under the crosshair: no ghost over it. A click brings what it needs next to hand.
func _beside_frame(aim: Dictionary, input: Dictionary) -> bool:
	var h: Dictionary = b.ray(aim.from, aim.dir, Defs.L_TERRAIN | Defs.L_STRUCTURE | Defs.L_DEVICE, Interactor.REACH)
	if h.is_empty() or not h.collider is DeviceNode or (h.collider.device as Device).finished(): return false
	var d: Device = h.collider.device
	_model.visible = false; b._held = 0.0; b.show_hint(OK, "", {}, [key("secondary", "Put away")], 1, d.display_name())
	if input.get("just", false) and not _next_in_hand(d): Sfx.play("ui_error")
	return true
static func _next_in_hand(d: Device) -> bool:
	var h: Variant = Game.player.get("hands") if Game.player else null
	return h is Hands and (h as Hands).bring_for(d)

# ------------------------------------------------------------------------------------------------- big machines
func _offer(s: Structure, spot: Dictionary, r: Array, input: Dictionary, dt: float) -> void:
	var quick := Assembly.quick(); var frame := Assembly.frame_cost(id); var all: Dictionary = b.whole(id); var can_all: bool = b.can_pay(all.pay)
	var state: int = r[0]; var why: String = r[1]; var lines: Array = []
	if state == WARN: why = ""; state = OK; r[2] = r[1]                              # crooked is a matter of taste, and a frame is quickly taken back
	if state == OK and not b.can_pay(frame): state = BAD; why = b.missing(frame)
	elif state == OK and quick and not can_all: state = WARN; why = b.missing(all.pay) + " to build it whole."
	if r[2] != "": lines.append(r[2])
	var own: String = b.treasure(id)
	if quick: lines.append_array([key("primary", "Build it whole"), key("primary", "Hold: just the frame")])
	else:
		lines.append("Parts: %s." % _parts_text())
		lines.append(key("primary", "Place the frame")); lines.append(key("primary", "Hold: build it whole") if can_all else "Whole: %s." % b.missing(all.pay).to_lower())
	if own != "": lines.append("Your %s stays out of it. Fit it by hand, or swap it in later." % Registry.item_name(own).to_lower())
	lines.append_array([key("rotate", "Turn"), key("secondary", "Put away")])
	var act := 0                                                                     # 1 a click, 2 a hold
	if _press < 0.0:
		if input.get("just", false):
			if state == BAD: Sfx.play("ui_error")
			else: _press = 0.0; _at = {"s": s, "spot": spot}
	elif state == BAD: _press = -1.0; Sfx.play("ui_error")
	elif input.get("primary", false):
		_press += dt
		if _press >= b.CONFIRM: act = 2
	else: act = 1
	b._held = _press if _press > 0.15 else 0.0                                       # a plain click shows no bar
	_tint(state); b.show_hint(state, why, all.pay if quick else frame, lines)
	b.hint["parts"] = Assembly.slots(id); b.hint["whole"] = all.pay; b.hint["can_whole"] = can_all
	if act == 0: return
	_press = -1.0; b._held = 0.0; b._need_release = act == 2
	if (act == 2) != quick: _stand(s, spot.xf, all.pay, all.parts)
	else: _stand(s, spot.xf, frame, [] as Array[String])

## "rotor, motor" or "2 pumps, switchboard, gauge cluster"
func _parts_text() -> String:
	var n := {}; var out := PackedStringArray()
	for t: String in Assembly.slots(id): n[t] = int(n.get(t, 0)) + 1
	for t: String in n: var w := Registry.item_name(Assembly.standard(t)).to_lower(); out.append(w if n[t] == 1 else "%d %ss" % [n[t], w])
	return ", ".join(out)

func _stand(s: Structure, xf: Transform3D, cost: Dictionary, parts: Array[String]) -> void:
	if not b.can_pay(cost): Sfx.play("ui_error"); Events.toast.emit(b.missing(cost) + ".", "warn"); return
	b.pay(cost); _pop = 1.0
	_made = b.stand(s, id, xf, parts); b.built("device", id, s, s.to_world(xf.origin))
	if parts.is_empty(): _next_in_hand(_made)                                            # the first part comes to hand by itself
func _wanted() -> String: return {"floor": "a floor", "wall": "a wall", "ceiling": "a ceiling", "seabed": "the seabed"}.get(_mount, "a surface")

func _put(s: Structure, xf: Transform3D) -> void:
	if not b.pay(_def.cost): Sfx.play("ui_error"); return
	_made = s.add_device(id, xf); _pop = 1.0
	b.built("device", id, s, s.to_world(xf.origin))

# ------------------------------------------------------------------------------------------------- finding the spot
## {xf, key?, terrain?} or {why}.
func _place(s: Structure, h: Dictionary, aim: Dictionary) -> Dictionary:
	var p := s.to_local(h.position); var inv := s.xform.basis.inverse(); var n: Vector3 = (inv * (h.normal as Vector3)); var look: Vector3 = inv * (aim.dir as Vector3); var ground: bool = h.view == null
	if _mount == "seabed": return _on_seabed(s, p, n, look, ground)
	if ground:
		if _def.get("place", "indoor") == "indoor" or _mount != "floor": return {"why": "Goes inside a sealed room." if _def.get("place", "indoor") == "indoor" else "Goes on %s." % _wanted()}
		return _on_seabed(s, p, n, look, true)
	var k: Vector4i = h.view.panel_of(h)
	if k == NO: return {}
	n = n.round(); var cell := Structure.cell_of(p + n * 0.4)
	match _mount:
		"floor": return _on_floor(s, p, n, cell, look)
		"wall": return _on_wall(s, p, n, cell, look, k)
		"ceiling": return _on_ceiling(s, p, cell, look)
	return {}

func _snap(v: float) -> float: return snappedf(v, SNAP)
## Quarter turn that makes the front look back at the player.
static func _facing(look: Vector3) -> int: return posmod(roundi(atan2(-look.x, -look.z) / (PI * 0.5)), 4)

func _on_floor(s: Structure, p: Vector3, n: Vector3, cell: Vector3i, look: Vector3) -> Dictionary:
	var q := _facing(look); var against := -1
	if absf(n.y) < 0.5:                                         # looking at a wall: stand against it
		q = posmod(roundi(atan2(n.x, n.z) / (PI * 0.5)), 4); p += n * (_size.z * 0.5 + 0.1); against = 0 if absf(n.x) > 0.5 else 2
	elif n.y < 0.0: return {"why": "Goes on the floor."}
	while not _floor_at(s, cell) and cell.y > -64:               # drop down to the next deck, three storeys at most
		cell.y -= 1
		if Structure.cell_of(p).y - cell.y > 3: return {"why": "Needs a floor under it."}
		if s.panels.has(Vector4i(cell.x, cell.y, cell.z, 1)): return {"why": "Needs a floor under it."}
	var yaw := Basis(Vector3.UP, (q + _turn) * PI * 0.5); var ext := (yaw * _size).abs(); var c := Vector3(_snap(p.x), cell.y * Defs.CELL + H, _snap(p.z))
	var back := Vector3.ZERO
	for port: Dictionary in _def.get("ports", []):
		if (port.get("dir", Vector3.UP) as Vector3).z < -0.5: back = yaw * Vector3.FORWARD
	for ax: int in [0, 2]:
		var r := _room_along(s, c + Vector3(0, minf(_size.y * 0.5, 1.2), 0), ax, ext, back[ax])
		if r.y - r.x < ext[ax] - 0.005: return {"why": "Too big for this corner."}
		c[ax] = clampf(c[ax], r.x + ext[ax] * 0.5, r.y - ext[ax] * 0.5)
		if ax == against: c[ax] = r.x + ext[ax] * 0.5 if n[ax] > 0.0 else r.y - ext[ax] * 0.5      # flush, not a hand off it
	return {"xf": Transform3D(yaw, c)}
static func _floor_at(s: Structure, c: Vector3i) -> bool: return s.panels.has(Vector4i(c.x, c.y - 1, c.z, 1))

func _on_wall(s: Structure, p: Vector3, n: Vector3, cell: Vector3i, look: Vector3, hit_key: Vector4i) -> Dictionary:
	if absf(n.y) > 0.5 and s.kind == "sub" and _def.get("place", "indoor") == "outdoor" and not s.cell_comp.has(cell):
		return _on_roof(s, p, n, hit_key)                       # a boat takes thrusters and lamps on its roof and keel too
	if absf(n.y) > 0.5:                                         # looking at the floor or the ceiling: take the closest wall ahead
		var best := INF; var pick := Vector3i.ZERO
		for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			if not s.panels.has(Structure.face_key(cell, d)): continue
			var gap := absf((Structure.face_center(Structure.face_key(cell, d)) - p).dot(Vector3(d))) - Vector3(d).dot(look) * 1.2
			if gap < best: best = gap; pick = d
		if pick == Vector3i.ZERO: return {"why": "Goes on a wall."}
		n = -Vector3(pick); hit_key = Structure.face_key(cell, pick)
		p = Structure.face_center(hit_key) * Vector3(pick).abs() + p * (Vector3.ONE - Vector3(pick).abs()); p.y = (cell.y + 0.5) * Defs.CELL
	var ax := 0 if absf(n.x) > 0.5 else 2; var u := 2 - ax
	var f := Basis(Vector3.UP.cross(n), Vector3.UP, n) * Basis(Vector3.BACK, _turn * PI * 0.5); var ext := (f * _size).abs()
	var c := Vector3(_snap(p.x), _snap(p.y), _snap(p.z)); c[ax] = Structure.face_center(hit_key)[ax] + n[ax] * H
	if String(_def.get("script", "")).ends_with("/dock.gd"):    # a collar goes around the doorway
		return {"xf": Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), Structure.face_center(hit_key) + n * H), "key": hit_key}
	for a: int in [u, 1]:
		var r := _room_along(s, c + n * minf(_size.z * 0.5, 0.4), a, ext, 0.0)
		if r.y - r.x < ext[a] - 0.005: return {"why": "Too big for this wall."}
		c[a] = clampf(c[a], r.x + ext[a] * 0.5, r.y - ext[a] * 0.5)
	return {"xf": Transform3D(f, c), "key": hit_key}

## Out of a boat's roof (or down from its keel), the machine's top towards the bow, the way the yard mounts lift thrusters.
func _on_roof(s: Structure, p: Vector3, n: Vector3, hit_key: Vector4i) -> Dictionary:
	var z := Vector3(0, signf(n.y), 0); var y := Vector3.FORWARD
	var f := Basis(y.cross(z), y, z) * Basis(Vector3.BACK, _turn * PI * 0.5); var ext := (f * _size).abs()
	var c := Vector3(_snap(p.x), Structure.face_center(hit_key).y + z.y * H, _snap(p.z))
	for a: int in [0, 2]:
		var r := _room_along(s, c + z * minf(_size.z * 0.5, 0.4), a, ext, 0.0)
		if r.y - r.x < ext[a] - 0.005: return {"why": "Too big for this spot."}
		c[a] = clampf(c[a], r.x + ext[a] * 0.5, r.y - ext[a] * 0.5)
	return {"xf": Transform3D(f, c), "key": hit_key}

func _on_ceiling(s: Structure, p: Vector3, cell: Vector3i, look: Vector3) -> Dictionary:
	if not s.panels.has(Vector4i(cell.x, cell.y, cell.z, 1)): return {"why": "Needs a ceiling here."}
	var yaw := Basis(Vector3.UP, (_facing(look) + _turn) * PI * 0.5); var ext := (yaw * _size).abs(); var c := Vector3(_snap(p.x), (cell.y + 1) * Defs.CELL - H, _snap(p.z))
	for ax: int in [0, 2]:
		var r := _room_along(s, c - Vector3(0, _size.y * 0.5 + 0.02, 0), ax, ext, 0.0)
		if r.y - r.x < ext[ax] - 0.005: return {"why": "Too big for this corner."}
		c[ax] = clampf(c[ax], r.x + ext[ax] * 0.5, r.y - ext[ax] * 0.5)
	return {"xf": Transform3D(yaw, c), "key": Vector4i(cell.x, cell.y, cell.z, 1)}

func _on_seabed(s: Structure, p: Vector3, n: Vector3, look: Vector3, ground: bool) -> Dictionary:
	if not ground and (n.y < 0.7 or s.cell_comp.has(Structure.cell_of(p + n * 0.3))): return {"why": "Goes on the seabed."}
	var yaw := Basis(Vector3.UP, roundf(atan2(-look.x, -look.z) / (PI * 0.25)) * PI * 0.25 + _turn * PI * 0.25); var c := Vector3(_snap(p.x), p.y, _snap(p.z)); var steep := 0.0
	if ground:
		if _def.get("needs_vent", false):
			var v := WorldGen.nearest_vent(s.to_world(p), 6.0)
			if v != Vector3.INF: var l := s.to_local(v); c.x = l.x; c.z = l.z
		var w := s.to_world(c); var lo := INF; var hi := -INF; var e := (yaw * _size).abs() * 0.4
		for i in [-1, 0, 1]: for j in [-1, 0, 1]: var g := WorldGen.height(w.x + e.x * i, w.z + e.z * j); lo = minf(lo, g); hi = maxf(hi, g)
		c.y = s.to_local(Vector3(w.x, lerpf(lo, hi, 0.35), w.z)).y; steep = hi - lo
	return {"xf": Transform3D(yaw, c), "terrain": true, "steep": steep}

## Free stretch around `at` along one axis: from wall to wall, or as long as the machine needs. gap_dir: side that wants cable room.
func _room_along(s: Structure, at: Vector3, ax: int, ext: Vector3, gap_dir: float) -> Vector2:
	var out := Vector2(at[ax] - 6.0, at[ax] + 6.0); var step := Structure.axis_vec(ax); var u := 1 if ax != 1 else 0; var w := 2 if ax != 2 else 0
	for sg: int in [-1, 1]:
		for du: float in [-0.45, 0.45]: for dw: float in [-0.45, 0.45]:
			var q := at
			if ax == 1 or u != 1: q[u] += ext[u] * du
			q[w] += ext[w] * dw
			if Structure.cell_of(q)[u] != Structure.cell_of(at)[u] and _shut(s, at, q, u) or Structure.cell_of(q)[w] != Structure.cell_of(at)[w] and _shut(s, at, q, w): continue
			var c := Structure.cell_of(q)
			for i in 3:
				var k := Structure.face_key(c, step * sg)
				if s.panels.has(k) and (s.panels[k] as Panel3).type != "frame":
					var plane := Structure.face_center(k)[ax] - sg * (H + (CABLE_GAP if gap_dir * sg > 0.5 else 0.0))
					if sg < 0: out.x = maxf(out.x, plane)
					else: out.y = minf(out.y, plane)
					break
				c += step * sg
	return out
static func _shut(s: Structure, a: Vector3, q: Vector3, ax: int) -> bool:      ## is there a plate between a and q along this axis
	var c := Structure.cell_of(a); return s.panels.has(Structure.face_key(c, Structure.axis_vec(ax) * (1 if q[ax] > a[ax] else -1)))

# ------------------------------------------------------------------------------------------------- is it allowed
## [state, reason, note]
func _check(s: Structure, spot: Dictionary) -> Array:
	var xf: Transform3D = spot.xf; var place: String = _def.get("place", "indoor"); var cell := Structure.cell_of(xf * Structure.mount_probe(_mount)); var room: Compartment = s.cell_comp.get(cell); var world := s.to_world(xf.origin)
	if _def.get("sub_only", false) and s.kind != "sub": return [BAD, "Only works on a submarine.", ""]
	if place == "indoor" and room == null: return [BAD, "Seal this room first." if s.panels.has(Structure.face_key(cell, Vector3i(0, -1, 0))) else "Goes inside a sealed room.", ""]
	if place == "outdoor" and room != null: return [BAD, "Goes outside, in the water.", ""]
	if _def.get("needs_vent", false) and WorldGen.nearest_vent(world, 6.0) == Vector3.INF: return [BAD, "Needs a hydrothermal vent within 6 m.", ""]
	if _def.has("max_depth") and -world.y > float(_def.max_depth): return [BAD, "Too deep: %s, it reaches %d m." % [Fmt.depth(world.y), int(_def.max_depth)], ""]
	var why := _support(s, spot)
	if why != "": return [BAD, why, ""]
	var skin := 0.03; var lift := 0.0
	if spot.has("terrain"): lift = minf(0.45, _size.y * 0.4)
	var c := DeviceNode.centre(_def) + Vector3(0, lift * 0.5, 0)
	var who: Node = b.occupant(s.xform * xf * Transform3D(Basis.IDENTITY, c), _size - Vector3(skin, skin + lift, skin) * 2.0, Defs.L_DEVICE | Defs.L_PLAYER | Defs.L_RESOURCE | Defs.L_CREATURE | (0 if String(_def.get("script", "")).ends_with("/dock.gd") else Defs.L_STRUCTURE))
	if who == null and Game.player and _hits_player(s.xform * xf): who = Game.player
	if who:
		if who == Game.player: return [BAD, "You are in the way.", ""]
		if "device" in who and who.device is Device: return [BAD, "%s is in the way." % (who.device as Device).display_name(), ""]
		if who is CollisionObject3D and (who as CollisionObject3D).collision_layer & Defs.L_RESOURCE: return [BAD, "Clear the rock first.", ""]
		return [BAD, "No room here.", ""]
	if not _big and not b.can_pay(_def.cost): return [BAD, b.missing(_def.cost), ""]
	var note := ""
	if room and room.flooded(): note = "%s is flooded." % room.name
	if float(spot.get("steep", 0.0)) > maxf(0.7, _size.x * 0.45): return [WARN, "Steep ground. It will stand crooked.", note]
	if String(_def.get("script", "")).ends_with("/dock.gd") and s.panels.has(spot.key) and Art.form((s.panels[spot.key] as Panel3).type) != "door": return [WARN, "Behind a collar you want a pressure door, not a plate.", note]
	return [OK, "", note]
func _hits_player(xf: Transform3D) -> bool:
	var p := xf.affine_inverse() * (Game.player.global_position + Vector3(0, 0.6, 0)) - DeviceNode.centre(_def); var e := _size * 0.5 + Vector3(0.2, 0.5, 0.2)
	return absf(p.x) < e.x and absf(p.y) < e.y and absf(p.z) < e.z

## Plates must carry it: no holes, doors or glass behind or under it.
func _support(s: Structure, spot: Dictionary) -> String:
	if spot.has("terrain"): return ""
	var xf: Transform3D = spot.xf; var dock := String(_def.get("script", "")).ends_with("/dock.gd")
	var edge: Array[float] = [-0.5, 0.0, 0.5]
	if _mount == "wall" and maxf(_size.x, _size.y) < 0.45: edge = [0.0]                  # a lamp hangs on one bolt: the rim of a window will do
	for u in edge: for v in edge:
		var o := Vector3(u * _size.x, v * _size.y, 0) * 0.94 if _mount == "wall" else Vector3(u * _size.x, 0, v * _size.z) * 0.94
		var into := Vector3(0, 0, -1) if _mount == "wall" else (Vector3.UP if _mount == "ceiling" else Vector3.DOWN)
		var p := xf * (o - into * 0.1); var k := Structure.face_key(Structure.cell_of(p), Vector3i((xf.basis * into).round())); var pan: Panel3 = s.panels.get(k)
		if pan == null: return "Part of it hangs over the edge."
		if pan.ruptured: return "That plate is torn open. Weld it first."
		if dock and Art.form(pan.type) == "door": continue
		if not LineArt.solid_at(k, pan, xf * o): return {"moonpool": "Would cover the moon pool.", "hatch": "Would block the hatch.", "ladder": "Would block the ladder.", "door": "Would block the door.", "frame": "Nothing here to hold it."}.get(Art.form(pan.type), "Glass will not carry it.")
	return ""
