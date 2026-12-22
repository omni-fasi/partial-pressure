extends StaticBody3D
## One machine in the world: its model, its collision box and what happens when the player uses it.
## While it is a frame it shows the cage (AssemblyView), plays the parts going in and out, and says in one line what to do next.
const SLIDE := 0.35                             ## seconds a part takes from the hand into its socket
const LEAD := {"gearbox": 0.30, "pump": 0.30, "propeller": 0.15, "rotor": 0.15, "gauges": 0.15}      ## how long the fit sound runs before its clunk
## What the parts of a machine do for it, as [mod, more, less]. A part whose mods the machine does not use is just as good as another.
const GAIN := {"thrust": ["more thrust", "less thrust"], "output": ["makes more power", "makes less power"], "speed": ["works faster", "works slower"],
	"rate": ["moves more", "moves less"], "capacity": ["holds more charge", "holds less charge"], "watts": ["uses more power", "uses less power"], "noise": ["louder", "quieter"]}
const USES := {"turbine_small": ["output"], "turbine_large": ["output"], "reactor": ["output", "rate"], "electrolyzer": ["rate", "watts"], "smelter": ["rate", "watts"], "fabricator": ["speed", "watts"], "fabricator_mk2": ["speed", "watts"],
	"battery_bank": ["capacity"], "thruster": ["thrust", "watts", "noise"], "thruster_large": ["thrust", "watts", "noise"], "ballast_tank": ["rate"]}
var device: Device
var visual: DeviceVisual                        ## null while it is a frame
var frame: AssemblyView                         ## null once it is a machine
var near := false                               ## refresh the model every frame
var rising := false                             ## built whole: the parts are arriving, nothing to do by hand
var _flights: Array[MeshInstance3D] = []        ## parts on their way in; they stay until the last one has landed
var _air := 0
var _where := ""                                ## where the next missing part is
var _where_at := -10000

func setup(d: Device) -> void:
	device = d; name = "Dev%d" % d.uid; transform = d.xform
	collision_layer = Defs.L_DEVICE; collision_mask = 0
	_dress()
	if Assembly.is_assembly(d.def_id): d.assembly_changed.connect(_on_assembly)

## A frame shows its cage and sockets, a machine its model. The collision box is the same size for both.
func _on_assembly() -> void:
	if device.finished() == (frame == null):
		_badge()
		if frame and (_air == 0 or device.weld > 0.0): frame.refresh()       # a part shows in its socket once it has got there
		return
	_land_all()
	for c in get_children(): if c == visual or c == frame or c is CollisionShape3D: remove_child(c); c.queue_free()
	var seam: Mesh = frame._seam.mesh if frame else null
	visual = null; frame = null; rising = false; remove_meta(&"lit"); _dress()
	if visual and seam: _cool_down(seam)
func _dress() -> void:
	if device.finished(): visual = Visuals.create(device.def_id, device); add_child(visual); _badge()
	else: frame = AssemblyView.new(); add_child(frame); frame.setup(device)
	for b: Array in boxes(device.def, visual):
		var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = b[0]; c.shape = s; c.position = b[1]; add_child(c)

## A part from a wreck that the casing hides puts its brass name plate on the outside. Rotors and propellers are seen turning.
const PLATES := {"electrolyzer": Vector3(0, 0.66, 0.36), "smelter": Vector3(0.58, 0.96, 0.425), "fabricator": Vector3(0.02, 0.45, 0.366), "fabricator_mk2": Vector3(0.66, 0.60, 0.42), "battery_bank": Vector3(0, 1.45, 0.34),
	"reactor": Vector3(0, 0.40, 1.0), "turbine_small": Vector3(0, 0.63, 0.20), "turbine_large": Vector3(0, 1.0, 0.31), "ballast_tank": Vector3(0.45, 0.0, 1.0), "thruster": Vector3(0.45, 0.0, 0.76), "thruster_large": Vector3(0.90, 0.16, 1.25)}      # what hangs on a wall wears it on its side
var _plates: MeshInstance3D
var _plated := ""
static func inside(d: Device) -> PackedStringArray:
	var out := PackedStringArray()
	for i in d.fit: if Assembly.is_salvage(i) and not out.has(Registry.item_name(i)): out.append(Registry.item_name(i))
	return out
func _badge() -> void:
	if visual == null or not PLATES.has(device.def_id): return
	var names := PackedStringArray()
	for i in device.fit: if Assembly.is_salvage(i) and not Assembly.part_type(i) in ["rotor", "propeller"] and not names.has(Registry.item_name(i).to_upper()): names.append(Registry.item_name(i).to_upper())
	var text := "\n".join(names)
	if text == _plated and (text == "" or is_instance_valid(_plates)): return
	_plated = text
	if is_instance_valid(_plates): _plates.queue_free()
	_plates = null
	if text == "": return
	var k := MeshKit.new(); DevKit.plate(k, text, Vector3.ZERO, Vector3.ZERO, 0.045, "brass", DevKit.INK); _plates = k.node(false); _plates.position = PLATES[device.def_id]; _plates.rotation.y = PI * 0.5 if device.def.get("mount", "") == "wall" else 0.0; visual.add_child(_plates)

## The node of a machine, or null while nobody shows it.
static func of(d: Device) -> Node3D:
	var v: Variant = d.structure.body if d and d.structure else null
	return v.device_node(d.uid) if v is StructureView and is_instance_valid(v) else null

# ------------------------------------------------------------------------------------------------- parts going in and out
## Where a socket holds this part, in device space, scaled to the room there is.
func _socket(slot: int, item: String) -> Transform3D:
	if frame and slot < frame.sockets.size() and is_instance_valid(frame.sockets[slot]):
		return frame.seat(slot, item)
	return Assembly.slot_xform(device.def, slot).scaled_local(Vector3.ONE * minf(1.0, Assembly.slot_room(device.def) / _big(item)))
static func _big(item: String) -> float: var s := PartArt.size(item); return maxf(0.01, s[s.max_axis_index()])
## A part flies from the hand (world position) into its socket and knocks home. Only the picture: call it just before the state changes, so that the
## socket does not show the part before it got there.
func fly_in(slot: int, item: String, from: Vector3, delay := 0.0) -> void:
	var m := MeshInstance3D.new(); m.mesh = PartArt.mesh(item); add_child(m); _flights.append(m); _air += 1
	var to := _socket(slot, item); var a := to_local(from); var way := a - to.origin; way = way.normalized() if way.length() > 0.05 else Vector3.BACK
	var gate := Transform3D(to.basis, to.origin + way * 0.22); var start := Transform3D(Basis(way.cross(Vector3.UP).normalized() if absf(way.y) < 0.9 else Vector3.RIGHT, 0.5) * to.basis * 0.7, a)
	m.transform = start; m.visible = delay <= 0.0
	if frame and delay <= 0.0: frame.sockets[slot].visible = false
	var t := create_tween()
	if delay > 0.0: t.tween_interval(delay); t.tween_callback(func() -> void:
		m.visible = true
		if frame: frame.sockets[slot].visible = false)
	var step := func(f: float) -> void: if is_instance_valid(m): m.transform = start.interpolate_with(gate, ease(f, -1.8))
	t.tween_method(step, 0.0, 1.0, SLIDE * 0.6)
	var seat := func(f: float) -> void: if is_instance_valid(m): m.transform = gate.interpolate_with(to, f * f)
	t.tween_method(seat, 0.0, 1.0, SLIDE * 0.4)
	t.tween_callback(_landed.bind(way))
	var type := Assembly.part_type(item); var at := global_transform * to.origin
	var s := create_tween(); s.tween_interval(maxf(0.001, delay + SLIDE - float(LEAD.get(type, 0.0)))); s.tween_callback(func() -> void: Sfx.play("fit_" + type, at))
func _landed(way: Vector3) -> void:
	_air -= 1
	if _air <= 0 and not rising: _land_all()
	if frame: _jolt(-way * 0.018, 0.14)
func _land_all() -> void:
	for m in _flights: if is_instance_valid(m): m.queue_free()
	_flights.clear(); _air = 0
	if frame == null: return
	for m in frame.sockets: m.visible = true
	frame.refresh()
## The casing of a machine that goes together by itself slides shut, 0..1.
func close(f: float) -> void:
	if frame == null: return
	if _air > 0 or not _flights.is_empty(): _land_all()
	device.weld = clampf(f, 0.01, 0.99); frame.refresh()
## And out again, towards the hand.
func fly_out(slot: int, item: String, to: Vector3) -> void:
	var m := MeshInstance3D.new(); m.mesh = PartArt.mesh(item); add_child(m)
	var a := _socket(slot, item); var b := Transform3D(a.basis * 0.6, to_local(to)); m.transform = a
	var t := create_tween()
	t.tween_method(func(f: float) -> void: if is_instance_valid(m): m.transform = a.interpolate_with(b, f * f), 0.0, 1.0, 0.25); t.tween_callback(m.queue_free)
	if frame: _jolt((b.origin - a.origin).normalized() * 0.012, 0.12)
func _jolt(by: Vector3, sec: float) -> void:
	var f := frame; f.position = by
	f.create_tween().tween_property(f, "position", Vector3.ZERO, sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
## A frame just put down lands with a thud. With parts it goes together by itself in `sec` seconds, one after the other.
func drop(parts: Array[String], sec: float) -> void:
	if frame == null: return
	var up := Vector3(0, 0, 0.12) if device.def.get("mount", "floor") == "wall" else Vector3(0, 0.12, 0)
	frame.position = up; frame.create_tween().tween_property(frame, "position", Vector3.ZERO, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var fx := Game.sys("fx")
	if fx and fx.has_method("burst"): fx.burst("silt" if device.def.get("mount", "") == "seabed" else "build_dust", global_position + global_basis.y * 0.05, global_basis.y, 0.8)
	if parts.is_empty(): return
	rising = true
	var gap := (sec - SLIDE - 0.5) / maxi(1, parts.size() - 1) if parts.size() > 1 else 0.0; var reach := device.def.get("size", Vector3.ONE) as Vector3
	for i in parts.size(): fly_in(i, parts[i], global_transform * (_socket(i, parts[i]).origin + Vector3(0, reach.y * 0.35, reach.z * 0.5 + 0.7)), 0.05 + gap * i)
## The seam of a casing that was just closed glows and cools.
func _cool_down(seam: Mesh) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree(): return
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.grow = true; m.grow_amount = 0.004
	var n := MeshInstance3D.new(); n.mesh = seam; n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
	var glow := func(f: float) -> void: m.albedo_color = Color(2.6 * f * f, 1.3 * f * f, 0.35 * f * f * f, f)
	glow.call(1.0); var t := n.create_tween(); t.tween_method(glow, 1.0, 0.0, 1.2); t.tween_callback(n.queue_free)

## Sockets that take this item light up green; with wrong = true the empty ones flash red. "" puts the lights out.
func light(item: String, wrong := false) -> void:
	if frame == null: return
	var types := Assembly.slots(device.def_id); var one := Assembly.slot_for(device, item) if item != "" else -1
	for i in types.size(): frame.highlight(i, 0 if i == one else (2 if wrong and device.fit[i] == "" else -1))
## Socket of the part that went in last, -1 if the frame is empty.
static func last_slot(d: Device) -> int:
	if not d.fit_order.is_empty(): return d.fit_order.back()
	for i in range(d.fit.size() - 1, -1, -1): if d.fit[i] != "": return i
	return -1

## For StructureView: hide it when far away, let the model move when near.
func show_model(on: bool) -> void:
	if visual: visual.visible = on
	else: frame.visible = on
func refresh(dt: float) -> void: if visual: visual.refresh(dt)
func has_lamp() -> bool: return visual != null and not visual.find_children("*", "Light3D", true, false).is_empty()

## Collision boxes [size, centre]. A model may offer its own through colliders().
static func boxes(def: Dictionary, model: Node = null) -> Array:
	if model and model.has_method("colliders"): return model.call("colliders")
	var s: Vector3 = def.get("size", Vector3.ONE); var c := centre(def)
	if String(def.get("script", "")).ends_with("/dock.gd"):    # a collar is walked through
		var w := (s.x - 1.04) * 0.5; var top := 0.84           # the doorway behind it reaches from the floor to 84 cm above the middle
		return [[Vector3(w, s.y, s.z), Vector3(-(1.04 + w) * 0.5, 0, c.z)], [Vector3(w, s.y, s.z), Vector3((1.04 + w) * 0.5, 0, c.z)], [Vector3(1.04, s.y * 0.5 - top, s.z), Vector3(0, (s.y * 0.5 + top) * 0.5, c.z)]]
	return [[s, c]]
## Middle of the bounding box in device space.
static func centre(def: Dictionary) -> Vector3:
	var s: Vector3 = def.get("size", Vector3.ONE)
	match def.get("mount", "floor"):
		"wall": return Vector3(0, 0, s.z * 0.5)
		"ceiling": return Vector3(0, -s.y * 0.5, 0)
	return Vector3(0, s.y * 0.5, 0)

func interact_info(_player: Node) -> Dictionary:
	if device == null or device.structure == null: return {}
	var lines: Array[String] = []
	if not device.finished(): return _frame_info(_player)
	if device.hp <= 0.0: lines.append("Broken. Weld it.")
	elif device.hp < 0.6: lines.append("Damaged, %d%%" % int(device.hp * 100.0))
	if not device.on and device.def.get("watts", 0.0) > 0.0: lines.append("Switched off")
	elif device.status != "": lines.append(device.status)
	for r: Dictionary in device.readouts():
		if lines.size() >= 4: break
		if r.get("hidden", false) or r.get("kind", "number") == "text" and String(r.value) == device.status: continue
		var v := show_value(r)
		if v != "": lines.append("%s  %s" % [r.get("label", r.key), v])
	var good := inside(device)
	if not good.is_empty() and lines.size() < 4: lines.append("Inside: %s." % ", ".join(good).to_lower())
	var acts: Array = []
	for a in ["interact", "alt_interact"]:
		var t := device.use_text(a)
		if t != "": acts.append({"action": a, "text": t})
	var held := _held(_player); var slot := Assembly.swap_slot(device, held) if held != "" else -1
	if slot >= 0:
		acts.push_front({"action": "primary", "text": "Swap %s" % _word(Assembly.standard(Assembly.part_type(held))), "hold": Assembly.SWAP_TIME})
		lines.push_front(gain_text(device, slot, held))
		if lines.size() > 3: lines.resize(3)
	return {"title": device.display_name(), "lines": lines, "actions": acts, "device": device}

# ------------------------------------------------------------------------------------------------- what to say
static func _word(item: String) -> String: return Registry.item_name(item).to_lower()
static func _held(player: Node) -> String: return str((player.held() as Dictionary).get("id", "")) if player and player.has_method("held") else ""
static func _hands(player: Node) -> Hands: return player.get("hands") as Hands if player and "hands" in player else null

## Always one next step: fit what is in hand, else take the next part or the welder in hand, else where to get it.
func _frame_info(player: Node) -> Dictionary:
	var title := device.display_name(); var lines: Array[String] = []; var acts: Array = []
	if rising: return {"title": title, "lines": ["Going together."], "actions": [], "device": device}
	var held := _held(player); var part := Assembly.part_type(held); var full := Assembly.missing(device).is_empty(); var hands := _hands(player)
	if full and held == "welder": acts.append({"action": "primary", "text": "Weld the casing shut", "hold": 0.6 if Game.creative else Assembly.WELD_TIME})
	else:
		if part != "" and not part in Assembly.slots(device.def_id): lines.append("Not a part of this.")
		lines.append(Assembly.needs_text(device))
		if Assembly.slot_for(device, held) >= 0: acts.append({"action": "primary", "text": "Fit " + _word(held)})
		else:
			var next := hands.next_for(device) if hands else ""
			if next != "": acts.append({"action": "interact", "text": "Take the %s in hand" % _word(next)})
			else: lines.append(_whereabouts(player, "" if full else Assembly.missing(device)[0]))
	var last := last_slot(device)
	if last >= 0 and (held in ["", "welder"] or part != ""): acts.append({"action": "secondary", "text": "Take the %s out" % _word(device.fit[last])})
	return {"title": title, "lines": lines, "actions": acts, "device": device}

## Where a missing part (or the welder, type "") lies, or how to come by one. Looked up twice a second at most.
func _whereabouts(player: Node, type: String) -> String:
	var now := Time.get_ticks_msec()
	if now - _where_at < 500: return _where
	_where_at = now; var item := Assembly.standard(type) if type != "" else "welder"; var name_ := Registry.item_name(item)
	var is_it := func(id: String) -> bool: return Assembly.part_type(id) == type if type != "" else id == "welder"
	var at: Array = [device.structure]; var s := Stores.structure_near((player as Node3D).global_position) if player is Node3D and player.is_inside_tree() else null
	if s and not s in at: at.append(s)
	if Sim.base and not Sim.base in at: at.append(Sim.base)
	for q: Structure in at:
		for d: Device in q.devices.values():
			var v := d.inventory()
			if v and v.slots.any(func(e: Dictionary) -> bool: return not e.is_empty() and is_it.call(String(e.id))):
				_where = "%s: in %s." % [name_, d.display_name()]; return _where
	_where = "Make a %s at the fabricator." % name_.to_lower()
	return _where

## Does this machine run any different for having this part?
static func helps(def_id: String, item: String) -> bool:
	var m: Dictionary = Registry.item(item).get("mods", {}); return USES.get(def_id, []).any(func(k: String) -> bool: return m.has(k))
## "Brass propeller: more thrust, quieter." Compares it with what is in the socket now.
static func gain_text(d: Device, slot: int, item: String) -> String:
	var a: Dictionary = Registry.item(d.fit[slot]).get("mods", {}); var b: Dictionary = Registry.item(item).get("mods", {}); var words := PackedStringArray()
	for k: String in USES.get(d.def_id, []):
		var f := float(b.get(k, 1.0)) / float(a.get(k, 1.0))
		if absf(f - 1.0) > 0.01: words.append(GAIN[k][0 if f > 1.0 else 1])
	return "%s: %s." % [Registry.item_name(item), ", ".join(words) if not words.is_empty() else "no difference in this machine"]

static func show_value(r: Dictionary) -> String:
	var v: Variant = r.get("value")
	if v is String: return v
	if v is bool: return "Yes" if v else "No"
	if not (v is float or v is int): return ""
	var f := float(v)
	match String(r.get("unit", "")):
		"kPa": return Fmt.bar(f) if r.get("kind", "") == "pressure" else Fmt.kpa(f)
		"W": return Fmt.watts(f)
		"J": return Fmt.energy(f)
		"K": return Fmt.temp(f)
		"s": return Fmt.time(f)
		"%": return "%d%%" % int(roundf(f))
	return ("%d %s" if absf(f) >= 100.0 or v is int else "%.1f %s") % [f, r.get("unit", "")]

func interact(player: Node, action: String) -> void:
	if device == null or device.structure == null: return
	if not device.finished():
		var h := _hands(player)
		if action == "interact" and h and not rising: h.bring_for(device)
		return
	if device.on_use(player, action): Events.device_used.emit(device); return
	if action == "interact" and Game.ui and Game.ui.has_method("open_device"): Game.ui.open_device(device); Events.device_used.emit(device)
