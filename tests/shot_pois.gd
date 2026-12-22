extends Node3D
## One picture per kind of point of interest, at its real depth, lit by the diver's lamp. PPSHOT=kind,kind renders only those;
## PPFAR=1 adds pictures from 40 m off of the finds that show a lamp or a float.
var T
var sys := {}
var cam: Camera3D
var lamp: SpotLight3D
var P: Node3D
const OUT := "user://shots/pois/"
## Where to stand for each kind, in the find's own frame: [eye, target].
const FRAMES := {
	"trawler": [Vector3(12, 9, 12), Vector3(0, 1.5, 0)],
	"dive_ship": [Vector3(13, 13, 19), Vector3(-3, 2.5, 0)],
	"salvage_barge": [Vector3(15, 8, 15), Vector3(1, 2.5, 0)],
	"schooner": [Vector3(13, 5.5, 9), Vector3(0, 0.6, 0)],
	"lifeboat": [Vector3(6, 2.6, 5.5), Vector3(0, 0.8, 0)],
	"aircraft": [Vector3(8, 4.5, 9), Vector3(0, 1.0, 0)],
	"car": [Vector3(5.5, 2.4, 4.5), Vector3(0, 0.6, 0)],
	"containers": [Vector3(-12, 4.5, 8), Vector3(-1, 1.5, -1)],
	"survey_camp": [Vector3(9, 4.0, 9), Vector3(-0.5, 1.0, 0)],
	"research_lander": [Vector3(5, 2.6, 4.5), Vector3(0, 1.3, 0)],
	"sonar_array": [Vector3(9, 4.5, -6), Vector3(2.5, 1.8, 2)],
	"cable_repeater": [Vector3(3.6, 1.9, 2.6), Vector3(0, 0.3, 0)],
	"mooring": [Vector3(6, 3.0, 6.5), Vector3(1.5, 0.8, 0.8)],
	"diver_cache": [Vector3(3.0, 1.9, 3.0), Vector3(0, 0.3, 0)],
	"debris": [Vector3(8, 4.0, 8), Vector3(0, 0.5, 0)],
}

func run() -> void:
	Game.world = self; Game.seed_ = 1337; Game.difficulty = "standard"; WorldGen.setup(1337)
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); Sim.time = 300.0; Sim.running = false
	cam = Camera3D.new(); cam.near = 0.04; cam.far = 700; cam.fov = 62.0; add_child(cam); cam.make_current()
	lamp = SpotLight3D.new(); lamp.light_energy = 5.0; lamp.spot_range = 30.0; lamp.spot_angle = 34.0; lamp.spot_angle_attenuation = 0.75
	lamp.light_color = Color(1.0, 0.95, 0.86); lamp.shadow_enabled = true; cam.add_child(lamp); lamp.position = Vector3(0.25, -0.2, 0)
	for e in [["terrain", "res://world/terrain.gd"], ["env", "res://world/sea_env.gd"], ["sites", "res://world/sites.gd"], ["pois", "res://world/pois/pois.gd"]]:
		if ResourceLoader.exists(e[1]): var n: Node = load(e[1]).new(); sys[e[0]] = n; add_child(n); if e[0] == "env": Game.env = n
	P = sys.pois; P.streaming = false
	for k in ["terrain", "env", "pois"]: if sys.has(k) and sys[k].has_method("start"): sys[k].start(true)
	Events.game_started.emit(true)
	var only := OS.get_environment("PPSHOT").split(",", false)
	var done := {}
	for e: Dictionary in P.finds:
		var kind: String = e.kind
		var pick := only.has(str(e.id)) or ((only.is_empty() or only.has(kind)) and not done.has(kind) and (not FIRST_BP.has(kind) or str(e.bp) != ""))
		if not pick: continue                                               # one per kind: the one with the blueprint when there is one
		done[kind] = true
		await _view(e, kind if not only.has(str(e.id)) else str(e.id))
		if OS.get_environment("PPFAR") == "1" and kind in ["survey_camp", "salvage_barge", "dive_ship", "research_lander", "sonar_array", "mooring"]: await _view(e, kind + "_far", 40.0)
		P._drop(e.id)
	Game.world = null
const FIRST_BP := ["survey_camp", "research_lander", "salvage_barge", "sonar_array", "dive_ship"]

func _view(e: Dictionary, name: String, far := 0.0) -> void:
	var n: Node3D = P.build_now(e.id)
	var f: Array = FRAMES.get(str(e.kind), [Vector3(8, 4, 8), Vector3.ZERO])
	var want: Vector3 = f[0]; var to: Vector3 = f[1]
	if far > 0.0: want = want.normalized() * far + Vector3(0, 4, 0)
	var at := _clear_eye(n, want, to)
	cam.global_position = n.to_global(at); cam.look_at(n.to_global(to))
	for i in 70: await get_tree().process_frame
	await T.shot(OUT + name + ".png", 12)
	var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME); var prims := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	n.visible = false
	for i in 4: await get_tree().process_frame
	var d0 := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME); var p0 := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	n.visible = true
	print("  %s (%s) %.0f m: scene %d draws, the find %d draws and %dk primitives (with shadows)" % [name, e.id, e.depth, draws, draws - d0, (prims - p0) / 1000])

## Swings round the find until the ground does not stand between the eye and the target.
func _clear_eye(n: Node3D, want: Vector3, to: Vector3) -> Vector3:
	for i in 16:
		var a := (i / 2 + 1) * (0.4 if i % 2 else -0.4) if i > 0 else 0.0
		var off := Basis(Vector3.UP, a) * (want - Vector3(to.x, 0, to.z)) + Vector3(to.x, 0, to.z)
		var g := n.to_global(off)
		off.y = maxf(off.y, WorldGen.height(g.x, g.z) + 1.4 - n.global_position.y)
		var ok := true
		var a3 := n.to_global(off); var b3 := n.to_global(to)
		for j in 9:
			var p := a3.lerp(b3, j / 8.0)
			if WorldGen.height(p.x, p.z) > p.y - 0.2 and j < 8: ok = false; break
		if ok: return off
	return want
