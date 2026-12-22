class_name ToolReel
extends HeldTool
## Guide reel. Primary on rock or a structure: tie off (the first time) or add a tie-off. The line pays out behind you and bends round
## rock on its own. Hold the option key to reel in: it winds the line and pulls you back along it. Put the reel away and the line is
## clipped off where you are; come back to its end with the reel to take it up again. One line per reel (slot meta "line" = its uid).

const REACH := 3.2
const TIE_MASK := Defs.L_TERRAIN | Defs.L_STRUCTURE | Defs.L_DEVICE | Defs.L_RESOURCE
const PICKUP := 3.5                           ## how close to a clipped-off end the reel can take it up
const REEL_SPEED := 1.7

var line: GuideLine                          ## being laid from this reel right now
var reeling := false
var _spool: Node3D
var _spin := 0.0
var _wrap_in := 0.0
var _warned := false
var _was_len := 0.0
var _clicks := 0.0

static func shell(k: MeshKit, m: Callable) -> void:
	k.cyl(0.054, 0.008, Vector3(-0.027, 0.10, 0), m.call("paint_orange"), Vector3(0, 0, 90), 22, 0.003).cyl(0.054, 0.008, Vector3(0.027, 0.10, 0), m.call("paint_orange"), Vector3(0, 0, 90), 22, 0.003)
	k.cyl(0.011, 0.074, Vector3(0, 0.10, 0), m.call("steel"), Vector3(0, 0, 90), 10, 0.002)
	k.box(Vector3(0.012, 0.11, 0.022), Vector3(0.039, 0.045, 0.0), m.call("steel_dark"), 0.004).box(Vector3(0.012, 0.11, 0.022), Vector3(-0.039, 0.045, 0.0), m.call("steel_dark"), 0.004)
	k.box(Vector3(0.090, 0.016, 0.030), Vector3(0, -0.006, 0.0), m.call("steel_dark"), 0.005)
	k.box(Vector3(0.032, 0.105, 0.036), Vector3(0, -0.066, 0.012), m.call("rubber"), 0.012, Vector3(-8, 0, 0))
	k.tube(PackedVector3Array([Vector3(0.0, 0.0, -0.012), Vector3(0.0, 0.10, -0.075), Vector3(0.0, 0.16, -0.060)]), 0.0045, m.call("steel"), 6, 0.03)
	k.ring(0.010, 0.003, Vector3(0.0, 0.163, -0.060), m.call("brass"), Vector3(0, 0, 0), 12, 5)
	k.cyl(0.006, 0.030, Vector3(0.046, 0.13, 0.030), m.call("steel"), Vector3(0, 0, 90), 8, 0.0).cyl(0.009, 0.028, Vector3(0.062, 0.13, 0.030), m.call("rubber_orange"), Vector3(0, 0, 90), 10, 0.003)

## The wound line and the hub: the part that turns.
static func spool(k: MeshKit, m: Callable) -> void:
	var wound: Material = m.call("tint:rubber:c9c2ad")                                     # line wound tight: matt, not the sheen of one strand
	k.cyl(0.040, 0.044, Vector3.ZERO, wound, Vector3(0, 0, 90), 22, 0.002).cyl(0.016, 0.058, Vector3.ZERO, m.call("black"), Vector3(0, 0, 90), 10, 0.003)
	for x: float in [-0.012, 0.0, 0.012]: k.ring(0.0402, 0.0012, Vector3(x, 0, 0), m.call("tint:rubber:8a8574"), Vector3(0, 0, 90), 22, 4)
	for i in 3: k.box(Vector3(0.004, 0.008, 0.070), Vector3(0.0305, 0, 0), m.call("black"), 0.001, Vector3(i * 60.0, 0, 0))

func build() -> void:
	rest = Vector3(0.205, -0.250, -0.420); tilt = Vector3(-6, -10, -4); muzzle = Vector3(0.0, 0.163, -0.060)
	var m := ToolShapes.view; var k := MeshKit.new(); shell(k, m); ToolShapes.fist(k, Transform3D(Basis.IDENTITY, Vector3(0, -0.070, 0.012)), 1.0, m, sleeve, false, 0.018)
	add_model(k); _spool = Node3D.new(); _spool.position = Vector3(0, 0.10, 0); add_child(_spool)
	var s := MeshKit.new(); spool(s, m); add_model(s, _spool)

# ---- the reel's line -------------------------------------------------------------------------------------------------
func _slot() -> Dictionary: return player.held() if str(player.held().get("id", "")) == item_id else {}
## The line this reel has out, wherever it is, or null.
func own_line() -> GuideLine:
	var gw := GearWorld.it; var meta: Dictionary = _slot().get("meta", {}); var id := int(meta.get("line", 0))
	if gw == null or id == 0: return null
	var l := gw.line_by_uid(id)
	if l == null: _set_meta(0)
	return l
func _set_meta(id: int) -> void:
	var s := _slot()
	if s.is_empty(): return
	if not s.has("meta"): s["meta"] = {}
	if id == 0: (s.meta as Dictionary).erase("line")
	else: (s.meta as Dictionary)["line"] = id

## Rock or structure within reach under the crosshair: {pos} or {}.
func aim_tie() -> Dictionary:
	var h := player.interactor.hit
	if h.is_empty() or player.interactor.distance > REACH: return {}
	var c := h.collider as CollisionObject3D
	if c == null or not (c.collision_layer & TIE_MASK): return {}
	return {"pos": (h.position as Vector3) + (h.normal as Vector3) * 0.03}

func tie_off(at: Vector3) -> GuideLine:
	var gw := GearWorld.it
	if gw == null: return null
	line = gw.add_line(at); line.laying = true; line.holder = player; _set_meta(line.uid); line.set_end(muzzle_world()); _was_len = 0.0
	Sfx.play("pickup", at); Events.toast.emit("Tied off. The line pays out behind you.", "info")
	return line
func take_up(l: GuideLine) -> void:
	line = l; l.laying = true; l.holder = player; _was_len = l.length(); Sfx.play("pickup", l.end)
## Clips the line off where the reel is now and lets go of it.
func park() -> void:
	if line == null: return
	if is_instance_valid(line): line.laying = false; line.holder = null; line.set_end(line.end)
	line = null; reeling = false

func use(dt: float, primary: bool, secondary: bool, just: bool, _just2: bool) -> void:
	if line != null and not is_instance_valid(line): line = null
	if line:
		_lay(dt, secondary)
		if just and not reeling:
			var a := aim_tie()
			if not a.is_empty() and line.add_point(a.pos, true): Sfx.play("pickup", a.pos)
		return
	reeling = false; working = 0.0
	if not just: return
	var mine := own_line()
	if mine:
		if mine.end.distance_to(player.eye_pos()) < PICKUP: take_up(mine)
		else: Events.toast.emit("This reel's line is still out. Its end is %d m away." % int(mine.end.distance_to(player.eye_pos())), "info")
		return
	var a := aim_tie()
	if a.is_empty(): Events.toast.emit("Nothing to tie to. Aim at rock or a structure.", "info"); return
	tie_off(a.pos)

func _lay(dt: float, wind: bool) -> void:
	var reel := muzzle_world()
	reeling = wind
	if reeling: _reel_in(dt, reel); return
	line.set_end(reel)
	_wrap_in -= dt
	if _wrap_in <= 0.0: _wrap_in = 0.1; line.wrap(player.get_world_3d().direct_space_state, [player.get_rid()])
	var over := line.length() - GuideLine.MAX_LEN
	if over > 0.0:                                            # spool empty: the line holds the diver back
		var d := (reel - line.last()).normalized(); var out := player.velocity.dot(d)
		if out > 0.0: player.velocity -= d * out
		player.velocity -= d * minf(over * 3.0, 2.0)
		if not _warned: _warned = true; Events.toast.emit("Reel empty. 150 m out.", "warn")
	elif over < -3.0: _warned = false
	var l := line.length(); var paid := maxf(0.0, l - _was_len); _was_len = l
	_spin += paid / 0.046; working = clampf(paid / maxf(dt, 1e-4) / 2.0, 0.0, 1.0)

## Winds in: the reel pulls the diver to the last anchor, takes it in, and so on back to the tie-off.
func _reel_in(dt: float, reel: Vector3) -> void:
	var n := line.points.size(); var target := line.last(); var d := target - reel
	if minf(d.length(), target.distance_to(player.eye_pos())) < 0.9:
		if n > 1: line.pop_point(); Sfx.play("ui_click", null, -12.0); return
		_finish(); return
	player.velocity = player.velocity.lerp(d.normalized() * REEL_SPEED, 1.0 - exp(-5.0 * dt))
	line.set_end(reel); _was_len = line.length()
	_spin -= player.velocity.length() * dt / 0.046; working = 1.0; loud = 0.1
	_clicks -= dt
	if _clicks <= 0.0: _clicks = 0.22; Sfx.play("ui_click", null, -16.0, 1.3)

func _finish() -> void:
	var gw := GearWorld.it
	if gw and line: gw.remove_line(line)
	line = null; reeling = false; _set_meta(0); working = 0.0
	Sfx.play("pickup", player.eye_pos()); Events.toast.emit("Line in.", "info")

func animate(dt: float) -> void:
	_spool.rotation.x = _spin
	if reeling: position += Vector3(0, sin(Time.get_ticks_msec() * 0.03) * 0.002, 0)
	working = maxf(0.0, working - dt)
func stow() -> void: park()

func info() -> Dictionary:
	var acts: Array = []; var lines: Array = []; var prog := 0.0
	var tie := aim_tie()
	if line:
		var out := line.length(); prog = out / GuideLine.MAX_LEN
		if not tie.is_empty() and not reeling: acts.append(act("primary", "Tie off here"))
		acts.append(act("secondary", "Hold to reel in"))
		lines.append("%d m out, %d m on the reel" % [int(out), maxi(0, int(GuideLine.MAX_LEN - out))])
	else:
		var mine := own_line()
		if mine:
			var far := mine.end.distance_to(player.eye_pos())
			if far < PICKUP: acts.append(act("primary", "Take up the line"))
			else: lines.append("Line out. Its end is %d m away." % int(far))
		elif not tie.is_empty(): acts.append(act("primary", "Tie off here"))
		else: lines.append("150 m on the reel. Tie off to rock or a structure.")
	return {"title": "", "lines": lines, "actions": acts, "progress": prog}
