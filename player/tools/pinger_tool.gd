class_name ToolPinger
extends HeldTool
## Handheld sonar. One ping sweeps a circle: rays go out over a few dozen ticks (never all at once) and draw the rock round the diver
## out to 80 m on the HUD scope, with gaps in the rock marked as openings. Metal echoes come from the wrecks, finds and crates the
## world knows about; caves from the cave system. An unknown echo is marked as heard on the map, so the sonar is a way to find places.

const RANGE := 80.0
const AZ := 90                                ## bearings per sweep, 4 degrees apart
const ELEV: Array[float] = [-0.50, -0.22, 0.0, 0.22, 0.50]
const SWEEP := 0.8                            ## seconds the rays take
const SHOW := 9.0                             ## seconds the picture stays up
const COOLDOWN := 2.5
const MASK := Defs.L_TERRAIN | Defs.L_STRUCTURE | Defs.L_RESOURCE

## The last ping. rock: hit points; level: 1 where the ray ran near the diver's own depth; echoes: [{pos, label, kind: metal|cave|opening, id}].
var rock := PackedVector3Array()
var level := PackedFloat32Array()
var echoes: Array = []
var done := false                             ## the last sweep has finished
var origin := Vector3.ZERO
var _next := -1                               ## next ray of the sweep, -1 when idle
var _since := 99.0
var _per_az := PackedFloat32Array()           ## nearest wall straight out at each bearing, for the openings
var _layer: CanvasLayer
var _scope: PingerScope
var _screen: ToolScreen
var _redraw := 0.0
var _skip: Array[RID] = []

static func shell(k: MeshKit, m: Callable) -> void:
	k.box(Vector3(0.034, 0.100, 0.040), Vector3(0, -0.004, 0.004), m.call("rubber"), 0.010, Vector3(-10, 0, 0))
	k.box(Vector3(0.090, 0.080, 0.150), Vector3(0, 0.080, -0.020), m.call("paint_white"), 0.016).box(Vector3(0.094, 0.018, 0.154), Vector3(0, 0.050, -0.020), m.call("paint_orange"), 0.005)
	k.cyl(0.050, 0.070, Vector3(0, 0.082, -0.120), m.call("paint_dark"), Vector3(90, 0, 0), 22, 0.01).cyl(0.044, 0.010, Vector3(0, 0.082, -0.158), m.call("brass"), Vector3(90, 0, 0), 22, 0.002)
	k.cyl(0.036, 0.004, Vector3(0, 0.082, -0.1635), m.call("tint:paint_white:3c4a46"), Vector3(90, 0, 0), 22, 0.0)
	k.box(Vector3(0.074, 0.066, 0.006), Vector3(0, 0.086, 0.057), m.call("black"), 0.004).bolts(Vector2(0.076, 0.070), Vector3(0, 0.086, 0.058), m.call("steel_dark"), 0.0035)
	k.cyl(0.008, 0.012, Vector3(0.030, 0.132, 0.020), m.call("paint_orange"), Vector3.ZERO, 12, 0.002).cyl(0.010, 0.010, Vector3(-0.028, 0.130, 0.030), m.call("brass"), Vector3.ZERO, 14, 0.002)
	k.tube(PackedVector3Array([Vector3(-0.040, 0.050, 0.040), Vector3(-0.065, 0.0, 0.05), Vector3(-0.05, -0.09, 0.09), Vector3(-0.01, -0.18, 0.14)]), 0.007, m.call("rubber"), 8, 0.04)

func build() -> void:
	rest = Vector3(0.150, -0.215, -0.370); tilt = Vector3(-10, 10, -2); muzzle = Vector3(0, 0.082, -0.165)
	var m := ToolShapes.view; var k := MeshKit.new(); shell(k, m); ToolShapes.fist(k, Transform3D(Basis.IDENTITY, Vector3(0, -0.012, 0.004)), 1.0, m, sleeve, false, 0.019, Vector3(0.20, -0.62, 0.72)); add_model(k)
	_screen = ToolScreen.make(Vector2i(240, 200), PingerScope.INK); add_child(_screen)
	add_child(ToolShapes.screen(Vector2(0.066, 0.055), Vector3(0, 0.086, 0.0612), Vector3.ZERO, _screen.material()))
	_layer = CanvasLayer.new(); _layer.layer = 9; add_child(_layer)
	_scope = PingerScope.new(); _scope.tool = self; _scope.theme = UITheme.theme(); _layer.add_child(_scope); _layer.visible = false

## Starts a ping. False while the transducer recovers from the last one.
func ping() -> bool:
	if _since < COOLDOWN: return false
	_since = 0.0; done = false; _next = 0; origin = player.eye_pos()
	rock.clear(); level.clear(); echoes = []
	_per_az.resize(AZ); _per_az.fill(INF)
	Sfx.play("sonar_ping", origin); working = 1.0
	return true

static func count(n: int) -> String: return "1 echo" if n == 1 else "%d echoes" % n

## Bearing (radians from north, clockwise) the sweep is painting now, or -1 when it is done.
func sweep_bearing() -> float: return TAU * float(_next / ELEV.size()) / AZ if _next >= 0 else -1.0

func use(dt: float, _primary: bool, _secondary: bool, just: bool, _just2: bool) -> void:
	_since += dt
	if just: ping()
	if _next >= 0: _cast(maxi(1, ceili(AZ * ELEV.size() * dt / SWEEP)))

## A few more rays of the sweep. Rays only run in the physics tick, which is where tools are used.
func _cast(n: int) -> void:
	var space := player.get_world_3d().direct_space_state; var total := AZ * ELEV.size()
	if _skip.is_empty(): _skip.append(player.get_rid())
	for i in n:
		if _next >= total: _finish(); return
		var az := _next / ELEV.size(); var e: float = ELEV[_next % ELEV.size()]; var b := TAU * az / AZ
		var dir := Vector3(sin(b) * cos(e), sin(e), -cos(b) * cos(e))
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + dir * RANGE, MASK, _skip))
		_next += 1
		if h.is_empty(): continue
		var p: Vector3 = h.position
		if absf((h.normal as Vector3).y) > 0.85: continue                    # flat sand and flat roofs: no outline worth drawing
		rock.append(p); level.append(1.0 if absf(e) < 0.3 else 0.0)
		if e == 0.0 and absf((h.normal as Vector3).y) < 0.7: _per_az[az] = minf(_per_az[az], Vector2(p.x - origin.x, p.z - origin.z).length())
	if _next >= total: _finish()

func _finish() -> void:
	_next = -1; done = true
	var found: Array = []
	_metal(found); _caves(found); _openings(found)
	echoes = found

## Wrecks, finds, crates and hulls within range. Places nobody has found yet are marked as heard.
func _metal(out: Array) -> void:
	for sys_name: String in ["sites", "pois"]:
		var s := Game.sys(sys_name)
		if s == null or not s.has_method("list"): continue
		for e: Variant in s.call("list"):
			if not (e is Dictionary) or not ((e as Dictionary).get("pos") is Vector3): continue
			var d: Dictionary = e; var pos: Vector3 = d.pos
			if pos.distance_to(origin) > RANGE: continue
			var found := bool(d.get("found", false)); var label := String(d.get("name", ""))      # the list already names unknown places by their echo
			if label == "": label = "Metal echo"
			out.append({"pos": pos, "label": label, "kind": "metal", "id": String(d.get("id", ""))})
			if not found and not bool(d.get("heard", false)) and s.has_method("hear") and d.has("id"): s.call("hear", d.id)
	for n in player.get_tree().get_nodes_in_group("liftable"):
		var c := n as Node3D
		if c and c.global_position.distance_to(origin) <= RANGE: out.append({"pos": c.global_position, "label": "Small metal echo", "kind": "metal", "id": ""})
	var sites := Game.sys("sites"); var owns := sites != null and sites.has_method("owns")     # wrecks are already in the list above
	for st: Structure in Sim.structures.values():
		var at := st.xform.origin
		if st.panels.is_empty() or at.distance_to(origin) > RANGE or at.distance_to(origin) < 6.0: continue
		if not (owns and bool(sites.call("owns", st))): out.append({"pos": at, "label": st.name, "kind": "metal", "id": ""})

func _caves(out: Array) -> void:
	var c := Game.sys("caves")
	if c == null: return
	if c.has_method("list"):
		for e: Variant in c.call("list"):
			if not (e is Dictionary) or not ((e as Dictionary).get("pos") is Vector3): continue
			var d: Dictionary = e; var pos: Vector3 = d.pos
			if pos.distance_to(origin) > RANGE: continue
			var found := bool(d.get("found", false))
			out.append({"pos": pos, "label": String(d.get("name", "Cave")) if found else "Cave opening", "kind": "cave", "radius": float(d.get("radius", 8.0)), "id": String(d.get("id", ""))})
			if not found and not bool(d.get("heard", false)) and c.has_method("hear") and d.has("id"): c.call("hear", d.id)
	if c.has_method("chambers_near"):
		for e: Variant in c.call("chambers_near", origin, RANGE):
			if e is Dictionary and (e as Dictionary).get("pos") is Vector3: out.append({"pos": e.pos, "label": "Chamber", "kind": "cave", "radius": float(e.get("radius", 6.0)), "id": ""})

## A short run of bearings with no near return, between rock close on both sides: a way through.
func _openings(out: Array) -> void:
	var found := 0
	for a in AZ:
		if found >= 3: return
		if _per_az[a] < 30.0 or _per_az[(a - 1 + AZ) % AZ] >= 30.0: continue
		var run := 0
		while run < 5 and _per_az[(a + run) % AZ] > maxf(_per_az[(a - 1 + AZ) % AZ] * 2.0, 30.0): run += 1
		if run == 0 or run > 4: continue
		var after := _per_az[(a + run) % AZ]
		if after >= 30.0: continue
		var mid := TAU * (a + (run - 1) * 0.5) / AZ; var r := (_per_az[(a - 1 + AZ) % AZ] + after) * 0.5 + 2.0
		out.append({"pos": origin + Vector3(sin(mid), 0, -cos(mid)) * r, "label": "Opening", "kind": "opening", "id": ""}); found += 1

func animate(dt: float) -> void:
	var a := clampf((SHOW - _since) / 1.5, 0.0, 1.0) if done or _next >= 0 else 0.0
	_scope.alpha = a; var ui_open: bool = Game.ui != null and is_instance_valid(Game.ui) and Game.ui.has_method("is_open") and Game.ui.is_open()
	_layer.visible = a > 0.0 and not ui_open
	working = maxf(0.0, working - dt * 1.5)
	_redraw -= dt
	if _layer.visible and _redraw <= 0.0: _redraw = 0.05; _scope.queue_redraw()
	_screen.write("SONAR", "Sweeping" if _next >= 0 else ("%s\nrock %d" % [ToolPinger.count(echoes.size()), rock.size()] if done else "Ready"), clampf(float(maxi(_next, 0)) / (AZ * ELEV.size()), 0.0, 1.0) if _next >= 0 else 0.0)
func stow() -> void:
	if _layer: _layer.visible = false
	_next = -1

func info() -> Dictionary:
	var lines: Array = []
	if done and _since < SHOW:
		var sorted: Array = echoes.duplicate(); sorted.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return (x.pos as Vector3).distance_to(origin) < (y.pos as Vector3).distance_to(origin))
		for e: Dictionary in sorted.slice(0, 3): lines.append("%s, %d m" % [e.label, int((e.pos as Vector3).distance_to(player.global_position))])
		if sorted.is_empty(): lines.append("Rock only.")
	return {"title": "", "lines": lines, "actions": [act("primary", "Ping")] if _since >= COOLDOWN else [], "progress": 0.0}
