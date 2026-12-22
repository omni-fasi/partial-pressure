extends Node
## Life in the new places, in the real game: glow-worms on a cave roof with the lamp off, blind shrimp in the lamp, the crevice
## eel's eyes in a crack, tube worms and mats at a vent, the glass reef on the wall, the angler, a cold seep, the siphonophore,
## isopods at bait and Haldane's tenants when the town is there.
## The caves system may not exist yet: then a chamber is built here (a closed shell of rock deep in the trench, its collider on
## the terrain layer) and cave_life is pointed at it, which is exactly what it does with a real one.
##   SHOT_ONLY=<part of a stop name>
var T
const OUT := "user://shots/life/caves_%s.png"
const CaveLife := preload("res://world/creatures/cave_life.gd")

class Caves extends Node:
	var list: Array = []
	func chambers_near(p: Vector3, r: float) -> Array: return list.filter(func(c: Dictionary) -> bool: return (c.pos as Vector3).distance_to(p) < r + float(c.radius))
	func inside(p: Vector3) -> bool:
		for c: Dictionary in list:
			if CaveLife.field(p, c, false) < 0.0: return true
		return false

var p: Node3D
var f: Node

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _view(pos: Vector3, look: Vector3) -> void:
	p.teleport(pos); p.velocity = Vector3.ZERO
	var d := (look - pos).normalized()
	p.rotation.y = atan2(-d.x, -d.z)
	p.set("_pitch", asin(clampf(d.y, -1.0, 1.0)))

## Holds the diver still at a viewpoint for some frames (the sea and his own buoyancy would move him).
func _hold(pos: Vector3, look: Vector3, n: int) -> void:
	for i in n: _view(pos, look); await get_tree().physics_frame

func _snap(name: String, pos: Vector3, look: Vector3, settle := 40) -> void:
	await _hold(pos, look, settle)
	await T.shot(OUT % name, 2)

## A closed shell of noisy rock around an ellipsoid chamber, normals inwards, collider on the terrain layer.
func _grotto(c: Dictionary) -> StaticBody3D:
	var noise := FastNoiseLite.new(); noise.seed = 77; noise.frequency = 0.55; noise.fractal_octaves = 3
	var mid := Vector3((c.pos as Vector3).x, (float(c.floor_y) + float(c.roof_y)) * 0.5, (c.pos as Vector3).z); var r: float = c.radius; var h := (float(c.roof_y) - float(c.floor_y)) * 0.5
	var rings := 56; var segs := 112; var v := PackedVector3Array(); var col := PackedColorArray(); var idx := PackedInt32Array()
	for i in rings + 1:
		var th := PI * i / rings
		for j in segs + 1:
			var ph := TAU * j / segs; var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var bump := 1.0 + 0.05 * noise.get_noise_3dv(d * 3.0) + 0.025 * noise.get_noise_3dv(d * 9.0)
			if d.y > 0.6: bump -= 0.10 * maxf(0.0, noise.get_noise_3dv(d * 14.0)) * (d.y - 0.6) * 2.5            # drips on the roof
			var q := mid + Vector3(d.x * r, d.y * h, d.z * r) * bump; v.append(q)
			var k := 0.5 + 0.5 * noise.get_noise_3dv(d * 5.0); col.append(Color(0.30, 0.27, 0.23).lerp(Color(0.42, 0.40, 0.36), k).darkened(0.25 if d.y < -0.5 else 0.0))
	for i in rings: for j in segs:
		var a := i * (segs + 1) + j; var b := a + segs + 1
		idx.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in v.size(): st.set_color(col[i]); st.add_vertex(v[i])
	for i in idx: st.add_index(i)
	st.generate_normals(); var mesh := st.commit()
	var mat := StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.roughness = 0.92; mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var body := StaticBody3D.new(); body.collision_layer = Defs.L_TERRAIN; body.collision_mask = 0
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat; body.add_child(mi)
	var shape := ConcavePolygonShape3D.new(); shape.backface_collision = true; shape.set_faces(mesh.get_faces()); var cs := CollisionShape3D.new(); cs.shape = shape; body.add_child(cs)
	add_child(body); return body

## The game scene with only the systems these pictures need (main/game.gd does the same with all of them; the whole game no
## longer fits the 1.5 GB the shot runner allows). Same environment, terrain, plants, animals, effects and diver.
class World extends Node3D:
	var sys := {}
const SYSTEMS := [["terrain", "res://world/terrain.gd"], ["env", "res://world/sea_env.gd"], ["flora", "res://world/flora.gd"], ["fauna", "res://world/fauna.gd"],
	["sites", "res://world/sites.gd"], ["structures", "res://build/structure_manager.gd"], ["fx", "res://art/fx.gd"], ["player", "res://player/player.gd"]]
func _world(town: bool) -> void:
	var w := World.new(); w.name = "Game"; Game.world = w; Sim.running = false; WorldGen.setup(Game.seed_); Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0))
	add_child(w)
	for e: Array in SYSTEMS:
		if not town and e[0] in ["sites", "structures"]: continue
		if not ResourceLoader.exists(e[1]): continue
		var n: Node = (load(e[1]) as Script).new(); n.name = String(e[0]).capitalize(); w.sys[e[0]] = n
		if e[0] == "player": Game.player = n
		if e[0] == "env": Game.env = n
		w.add_child(n)
	if ResourceLoader.exists("res://main/starter_base.gd"): load("res://main/starter_base.gd").build(Sim.base)
	for e: Array in SYSTEMS: if w.sys.has(e[0]) and w.sys[e[0]].has_method("start"): w.sys[e[0]].start(true)
	Game.state = Game.State.PLAYING; Sim.running = true; Events.game_started.emit(true)

func run() -> void:
	Game.seed_ = 1337
	var t0 := Time.get_ticks_msec(); var only: String = OS.get_environment("SHOT_ONLY")
	_world(only == "" or "town" in only)
	await _frames(160)
	print("  world up in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	p = Game.player; f = Game.sys("fauna")
	if p.get("suit"): p.suit.helmet = true
	if only == "" or "cave" in only: await _caves()
	if only == "" or "vent" in only: await _vent()
	if only == "" or "reef" in only: await _reef()
	if only == "" or "seep" in only: await _seep()
	if only == "" or "deep" in only: await _deep()
	if only == "" or "town" in only: await _town()

func _caves() -> void:
	var at := Vector3(-700, 0, 1500); at.y = WorldGen.height(at.x, at.z) + 22.0
	var c := {"pos": at, "radius": 9.0, "kind": "karst", "floor_y": at.y - 4.0, "roof_y": at.y + 5.0, "name": "shot grotto"}
	var stub := Caves.new(); stub.list = [c]; add_child(stub); f.caves.source = stub
	var rock := _grotto(c)
	_view(at + Vector3(0, -2.5, 0), at + Vector3(3, 3, 0)); p.set_lamp(false)
	await _hold(at + Vector3(0, -2.5, 0), at + Vector3(3, 3, 0), 90); f.caves.finish(); await _frames(60)
	var room: CaveLife.Room = f.caves.rooms.values()[0] if not f.caves.rooms.is_empty() else null
	if room == null: push_error("shot: no cave room grown"); return
	print("  cave: %d curtains, residents %s" % [f.caves.growth_count("glow_worms"), str(f.creatures.filter(func(q) -> bool: return CaveLife.field(q.global_position, c, false) < 0.0).map(func(q) -> String: return q.creature_id))])
	await _snap("glow_dark", at + Vector3(-5.0, -3.0, -2.0), at + Vector3(3.0, 3.5, 2.0), 120)
	await _snap("glow_dark_near", at + Vector3(-1.5, -1.0, 0.5), at + Vector3(1.5, 4.5, -0.5), 30)
	p.set_lamp(true)
	var sw: Node3D = null; var eel: Node3D = null
	for q in f.creatures:
		if q.creature_id == "cave_shrimp" and sw == null: sw = q
		if q.creature_id == "cave_eel": eel = q
	if sw: await _snap("shrimp_lamp", sw.global_position + Vector3(3.2, -0.6, 1.4), sw.global_position, 50)
	if eel == null and not room.dens.is_empty():                                     # this chamber's eel stayed away: put one in a crack for the picture
		var d: Array = room.dens[0]; eel = f.spawn("cave_eel", d[0]); if eel: eel.den_at(d[0], d[1]); eel.fade = 1.0
	if eel:
		var out: Vector3 = eel.out; var mouth: Vector3 = (eel.den as Vector3) + out * 0.2; var side := out.cross(Vector3.UP).normalized()
		await _snap("eel_eyes", mouth + out * 7.5 + side * 1.2 + Vector3.UP * 0.3, mouth, 60)
		await _snap("eel_gape", mouth + out * 2.9 + side * 2.0 + Vector3.DOWN * 0.2, mouth + out * 0.3, 80)
	p.set_lamp(false); stub.list = []; f.caves.look_round(); rock.queue_free(); stub.queue_free(); f.caves.source = null
	await _frames(5)

func _vent() -> void:
	var v: Vector3 = WorldGen.vents()[0]; p.set_lamp(true)
	await _hold(v + Vector3(5.5, 2.4, 5.5), v, 200)
	await _snap("vent_life", v + Vector3(5.5, 2.4, 5.5), v + Vector3(0, 0.6, 0), 20)

func _reef() -> void:
	var flora: Node = Game.sys("flora"); var spot := Vector3.INF
	for z in range(700, 1890, 24):
		for x in range(-480, 480, 48):
			if WorldGen.biome(x, z) != &"wall" or -WorldGen.height(x, z) < 400.0: continue
			var e: Dictionary = (flora._lay_out(Vector3i(0, floori(x / 24.0), floori(z / 24.0))) as Dictionary).get("glass_reef", {})
			if not e.is_empty() and int(e.n) >= 2: spot = e.pos[0]; break
		if spot != Vector3.INF: break
	if spot == Vector3.INF: print("  no glass reef found"); return
	var n := WorldGen.normal(spot.x, spot.z); var out := Vector3(n.x, 0, n.z).normalized() if Vector2(n.x, n.z).length() > 0.05 else Vector3.RIGHT
	var eye := spot + out * 4.5 + Vector3.UP * 2.6; eye.y = maxf(eye.y, WorldGen.height(eye.x, eye.z) + 1.2); p.set_lamp(true)
	await _hold(eye, spot + Vector3.UP * 1.0, 200)
	await _snap("wall_reef", eye, spot + Vector3.UP * 1.0, 20)

func _seep() -> void:
	var seeps := (load("res://world/flora.gd") as Script).call("seeps_near", Rect2(-1200, -500, 2400, 2400), Game.seed_) as PackedVector2Array
	if seeps.is_empty(): return
	var c: Vector2 = seeps[0]; var g := Vector3(c.x, WorldGen.height(c.x, c.y), c.y); p.set_lamp(true)
	await _hold(g + Vector3(4.0, 2.6, 3.0), g, 200)
	await _snap("seep", g + Vector3(4.0, 2.6, 3.0), g, 20)

func _deep() -> void:
	var at := Vector3(-300, 0, 1600); at.y = WorldGen.height(at.x, at.z) + 6.0; p.set_lamp(false)
	await _hold(at, at + Vector3(0, 0, -4), 120)
	var an: Node3D = f.spawn("angler", at + Vector3(0.2, -0.1, -2.2)); if an: an.fade = 1.0; an.fwd = Vector3(1, 0, 0.35).normalized(); an.want_speed = 0.0
	await _snap("angler_dark", at, at + Vector3(0.2, -0.2, -2.2), 60)
	p.set_lamp(true); await _snap("angler_lamp", at, at + Vector3(0.2, -0.2, -2.2), 20)
	if an: an.leaving = true
	var ch: Node3D = f.spawn("siphonophore", at + Vector3(-6, 3, -14)); if ch: ch.fade = 1.0; ch.lay(ch.global_position, Vector3(1, 0, 0.2).normalized())
	p.set_lamp(false); await _snap("siphonophore", at + Vector3(0, 1, 0), at + Vector3(-1, 3, -14), 90)
	if ch: ch.leaving = true
	var floor_ := Vector3(at.x + 8, 0, at.z); floor_.y = WorldGen.height(floor_.x, floor_.z)
	var bait: Node3D = load("res://world/item_drop.gd").spawn("raw_fish", 1, floor_ + Vector3.UP * 0.3) if ResourceLoader.exists("res://world/item_drop.gd") else null
	for i in 3:
		var a := i * 2.1; var q := floor_ + Vector3(cos(a) * 2.2, 0, sin(a) * 2.2); var iso: Node3D = f.spawn("isopod", q); if iso: iso.fade = 1.0
	p.set_lamp(true); await _hold(floor_ + Vector3(-2.5, 1.8, 2.0), floor_, 600)
	await _snap("isopods", floor_ + Vector3(-2.5, 1.8, 2.0), floor_, 5)
	if bait and is_instance_valid(bait): bait.queue_free()

func _town() -> void:
	var sites := Game.sys("sites"); var city: Node = sites.site("city") if sites and sites.has_method("site") else null
	if city == null or not city.get("pos") is Vector3: print("  no city site yet"); return
	var at: Vector3 = city.pos; p.set_lamp(true)
	await _hold(at + Vector3(-30, 14, 30), at, 240)
	f.town.look_round(); await _frames(30)
	var best := Vector3.INF
	for id: String in f.town.kinds:
		var e: Dictionary = f.town.kinds[id]
		for i: int in e.n:
			var q: Vector3 = e.pos[i]; var n: Vector3 = e.nrm[i]
			if absf(n.y) < 0.3 and (best == Vector3.INF or q.distance_to(at) < best.distance_to(at)): best = q
	print("  town growth %s, tenants %s" % [str(f.town.kinds.keys().map(func(k: String) -> String: return "%s %d" % [k, f.town.count(k)])), str(f.creatures.filter(func(q) -> bool: return q.creature_id in ["grouper", "octopus"]).map(func(q) -> String: return q.creature_id))])
	if best != Vector3.INF:
		var e: Dictionary = {}
		for id: String in f.town.kinds: if (f.town.kinds[id].pos as PackedVector3Array).has(best): e = f.town.kinds[id]
		var n: Vector3 = e.nrm[(e.pos as PackedVector3Array).find(best)] if not e.is_empty() else Vector3.RIGHT
		await _snap("town_hull", best + n * 3.2 + Vector3.UP * 1.0, best, 120)
	for q in f.creatures:
		if q.creature_id == "grouper":
			await _snap("grouper", q.global_position + Vector3(2.2, 0.4, 1.0), q.global_position, 30); break
	for q in f.creatures:
		if q.creature_id == "octopus":
			await _snap("octopus", q.global_position + Vector3(1.6, 1.1, 0.8), q.global_position, 30); break
