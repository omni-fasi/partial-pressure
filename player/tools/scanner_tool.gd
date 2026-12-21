class_name ToolScanner
extends HeldTool
## Reads the water and the air on its own; hold the trigger on something to identify it; the option key pings for ore.

const RANGE := 14.0
const TIME := 1.1
const PING_EVERY := 1.6
var _screen: ToolScreen
var _led: StandardMaterial3D
var _aim: Node
var _held: Node
var _prog := 0.0
var _done_for: Node
var _result := {}                            ## {title, text} on the display for a while after a scan
var _show := 0.0
var _read_in := 0.0
var _ping_in := 0.0
var _sweep := 0.0
var _head: Node3D
var _page := ["", ""]

static func shell(k: MeshKit, m: Callable) -> void:
	k.box(Vector3(0.036, 0.100, 0.040), Vector3(0, -0.002, 0.002), m.call("rubber"), 0.010)
	k.box(Vector3(0.128, 0.110, 0.052), Vector3(0, 0.106, 0.000), m.call("paint_white"), 0.014).box(Vector3(0.132, 0.022, 0.056), Vector3(0, 0.060, 0.000), m.call("paint_teal"), 0.006)
	k.box(Vector3(0.112, 0.078, 0.006), Vector3(0, 0.113, 0.027), m.call("black"), 0.004).bolts(Vector2(0.116, 0.098), Vector3(0, 0.107, 0.026), m.call("steel_dark"), 0.004)
	for i in 3: k.cyl(0.0065, 0.008, Vector3(-0.036 + i * 0.022, 0.0615, 0.030), m.call(["paint_orange", "paint_white", "paint_white"][i]), Vector3(90, 0, 0), 12, 0.002)
	k.cyl(0.010, 0.014, Vector3(0.044, 0.0615, 0.031), m.call("brass"), Vector3(90, 0, 0), 14, 0.002)
	k.cyl(0.0045, 0.110, Vector3(0.052, 0.210, -0.010), m.call("steel"), Vector3.ZERO, 8).sphere(0.008, Vector3(0.052, 0.266, -0.010), m.call(ToolShapes.HOSE), 10)
	k.tube(PackedVector3Array([Vector3(-0.050, 0.055, -0.010), Vector3(-0.075, 0.010, -0.010), Vector3(-0.060, -0.080, 0.050), Vector3(-0.010, -0.180, 0.130)]), 0.008, m.call("rubber"), 8, 0.04)

func build() -> void:
	rest = Vector3(0.150, -0.205, -0.360); tilt = Vector3(-12, 12, -2); muzzle = Vector3(0, 0.110, -0.10)
	var m := ToolShapes.view; var k := MeshKit.new(); shell(k, m); ToolShapes.fist(k, Transform3D(Basis.IDENTITY, Vector3(0, -0.012, 0)), 1.0, m, sleeve, false, 0.019, Vector3(0.20, -0.62, 0.72)); add_model(k)
	_screen = ToolScreen.make(Vector2i(300, 200), Color(0.55, 0.95, 0.66)); add_child(_screen)
	add_child(ToolShapes.screen(Vector2(0.104, 0.0693), Vector3(0, 0.113, 0.0306), Vector3.ZERO, _screen.material())); var s := MeshKit.new()
	_led = ToolShapes.view("glow:ffb040:1.0").duplicate(); s.cyl(0.004, 0.004, Vector3(0.020, 0.0615, 0.030), _led, Vector3(90, 0, 0), 10, 0.001); add_model(s)
	_head = Node3D.new(); _head.position = Vector3(-0.030, 0.175, -0.006); add_child(_head)
	var h := MeshKit.new(); h.cyl(0.012, 0.022, Vector3(0, -0.004, 0), m.call("steel_dark"), Vector3.ZERO, 14, 0.002).box(Vector3(0.060, 0.020, 0.012), Vector3(0, 0.016, 0), m.call("steel"), 0.004).box(Vector3(0.052, 0.012, 0.004), Vector3(0, 0.016, -0.007), m.call("black"), 0.001); add_model(h, _head)

func use(dt: float, primary: bool, _secondary: bool, _just: bool, just2: bool) -> void:
	_ping_in = maxf(0.0, _ping_in - dt); _show = maxf(0.0, _show - dt); eased(primary, dt)
	_aim = _look()
	if just2 and _ping_in <= 0.0: _ping_in = PING_EVERY; _ping()
	if primary and _aim and _aim != _done_for:
		if _held != _aim: _held = _aim; _prog = 0.0; Sfx.play("scan", player.eye_pos())
		_prog += dt / TIME
		if _prog >= 1.0: _finish(_aim)
	else:
		_prog = maxf(0.0, _prog - dt * 3.0)
		if not primary: _held = null; _done_for = null

## Scannable node under the crosshair, further out than hands reach.
func _look() -> Node:
	var from := player.eye_pos(); var dir := player.look_dir(); var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * RANGE, Interactor.MASK, [player.get_rid()])
	var h := space.intersect_ray(q)
	if not h.is_empty():
		var n := owner_with(h.collider, "scan_info")
		if n: return n
		if from.distance_to(h.position) < 4.0 and (h.collider as CollisionObject3D).collision_layer & (Defs.L_STRUCTURE | Defs.L_DEVICE): return h.collider
	return null

func _finish(n: Node) -> void:
	_prog = 0.0; _done_for = n; var info := describe(n)
	if info.is_empty(): return
	_result = info; _show = 9.0; Sfx.play("ui_good", player.eye_pos())
	Events.scanned.emit(info.id)
	if Game.ui and Game.ui.has_method("show_scan"): Game.ui.show_scan(info)

## {id, title, text} for anything: creature, ore, wreck, hull panel, machine.
func describe(n: Node) -> Dictionary:
	if is_instance_valid(n) and n.has_method("scan_info"):
		var r: Variant = n.call("scan_info")
		if r is Dictionary and not (r as Dictionary).is_empty():
			var d: Dictionary = r; var lines: Array = d.get("lines", [])
			var text: String = d.get("text", d.get("desc", "\n".join(PackedStringArray(lines))))
			var out := d.duplicate(); out.id = str(d.get("id", n.name)); out.title = str(d.get("title", d.get("name", out.id))); out.text = text
			return out
	var a := ToolAim.find(player, 4.0)
	match a.get("kind", ""):
		"device":
			var d: Device = a.device
			return {"id": d.def_id, "title": d.display_name(), "text": "%s\nCondition %d%%" % [d.status if d.status != "" else ("Running" if d.active else "Idle"), roundi(d.hp * 100)]}
		"panel":
			var p: Panel3 = a.panel
			return {"id": p.type, "title": p.def.get("name", p.type), "text": "Load %s of %s\nCondition %d%%" % [Fmt.bar(absf(p.load_kpa)), Fmt.bar(p.rating()) if p.rating() < 1e6 else "any", roundi(p.hp * 100)]}
		"line": return {"id": a.line.type, "title": Line.TIERS[a.line.type][a.line.tier].name, "text": "Broken here"}
	return {}

## Nearest ore: distance and bearing relative to where the diver looks.
func _ping() -> void:
	Sfx.play("sonar_ping", player.eye_pos()); _sweep = 1.0
	var field := Game.sys("resources")
	var got: Variant = field.nearest(player.global_position, 70.0) if field and field.has_method("nearest") else null
	var at := Vector3.INF; var label := "Ore"
	if got is Node3D and is_instance_valid(got):
		at = got.global_position
		if got.has_method("scan_info"): label = str((got.scan_info() as Dictionary).get("title", got.scan_info().get("name", label)))
	elif got is Dictionary and not (got as Dictionary).is_empty():
		at = got.get("pos", Vector3.INF); label = str(got.get("title", got.get("name", Registry.item_name(str(got.get("item", "ore"))))))
	elif got is Vector3: at = got
	if at == Vector3.INF: _result = {"title": "No echo", "text": "Nothing worth cutting within 70 m."}
	else:
		var rel := at - player.global_position; var f := -player.global_basis.z
		var ang := rad_to_deg(wrapf(atan2(rel.x, -rel.z) - atan2(f.x, -f.z), -PI, PI)); var side := "ahead" if absf(ang) < 12.0 else ("behind" if absf(ang) > 150.0 else "%d° %s" % [absi(int(ang)), "right" if ang > 0.0 else "left"])
		var dy := int(rel.y)
		_result = {"title": label, "text": "%d m, %s\n%s" % [int(rel.length()), side, "level" if absi(dy) < 3 else ("%d m %s" % [absi(dy), "up" if dy > 0 else "down"])]}
	_show = 7.0

func animate(dt: float) -> void:
	_sweep = maxf(0.0, _sweep - dt * 0.8); _head.rotation.y += dt * (0.6 + 9.0 * maxf(working, _sweep))
	_led.emission_energy_multiplier = 3.0 if (_prog > 0.0 and fposmod(_prog * 8.0, 1.0) < 0.5) or _show > 0.0 else 0.2
	_read_in -= dt
	if _prog > 0.01: _screen.write("READING", "Hold steady", _prog); return
	if _show > 0.0: _screen.write(str(_result.get("title", "")).to_upper(), str(_result.get("text", ""))); return
	if _read_in > 0.0: return
	_read_in = 0.25; _page = ambient(); _screen.write(_page[0], _page[1])

## Title and text about the water or air around the diver.
func ambient() -> Array:
	var md := player.medium
	if md.wet:
		var c := Ocean.current(md.pos, Sim.time) if md.comp == null else Vector3.ZERO
		return ["%s   %s" % [Fmt.depth(md.pos.y).to_upper(), Fmt.temp(md.temp)], "%s\ncurrent %.1f m/s\nseabed %d m" % [Fmt.bar(md.pressure), c.length(), int(-WorldGen.height(md.pos.x, md.pos.z))]]
	if md.comp == null: return ["SURFACE", "Open air\n%s" % Fmt.bar(md.pressure)]
	return [md.comp.name.to_upper(), "%s  %s\nO2  %s\nCO2 %s\nN2  %s" % [Fmt.bar(md.pressure), Fmt.temp(md.temp), Fmt.kpa(md.partial(Defs.Gas.O2)), Fmt.kpa(md.partial(Defs.Gas.CO2)), Fmt.kpa(md.partial(Defs.Gas.N2))] + ("\nHe  %s" % Fmt.kpa(md.partial(Defs.Gas.HE)) if md.partial(Defs.Gas.HE) > 0.5 else "")]

func stow() -> void: _prog = 0.0; working = 0.0; _held = null

func info() -> Dictionary:
	var acts: Array = [act("secondary", "Ping for ore")]
	if _aim: acts.push_front(act("primary", "Hold to scan"))
	return {"title": str(_result.get("title", "")) if _show > 0.0 else "", "lines": str(_result.get("text", "")).split("\n") if _show > 0.0 else PackedStringArray(), "actions": acts, "progress": clampf(_prog, 0.0, 1.0)}
