extends Node
## The sites as a diver first meets them in the real game: about 40 m off, helmet lamp on, at night.
## SHOT_ONLY=kestrel,lark renders only those. PNGs go to the scratch folder as far_<site>.png.
var T
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/story/far_%s.png"
const ORDER := ["kestrel", "lark", "supply_boat", "container", "wren", "bell", "rig", "junction", "post", "bones"]

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _view(p: Node, pos: Vector3, look: Vector3) -> void:
	p.teleport(pos)
	var d := (look - pos).normalized()
	p.rotation.y = atan2(-d.x, -d.z)
	p.set("_pitch", asin(clampf(d.y, -1.0, 1.0)))
	p.set("velocity", Vector3.ZERO)

## A spot about `dist` metres from the site with open water between, a little above the ground.
func _eye(site: Dictionary, dist: float) -> Vector3:
	var c: Vector3 = site.pos + Vector3(0, 3.0, 0)
	var best := Vector3.INF; var score := INF
	var fixed := OS.get_environment("SHOT_ANGLE")
	for i in 16:
		var a := i * TAU / 16.0 if fixed == "" else deg_to_rad(float(fixed))
		var e := c + Vector3(cos(a), 0, sin(a)) * dist
		e.y = maxf(c.y + 4.0, WorldGen.height(e.x, e.z) + 3.0)
		var blocked := 0.0
		for j in 20:
			var q := e.lerp(c, j / 20.0)
			blocked += maxf(0.0, WorldGen.height(q.x, q.z) - q.y + 1.0)
		var s := blocked * 10.0 + absf(e.y - c.y) * 0.5
		if s < score: score = s; best = e
	return best

func run() -> void:
	Game.seed_ = 1337; Game.creative = true; Game.flags = {"skip_tutorial": true}
	var g: Node = load("res://main/game.tscn").instantiate()
	add_child(g)
	await _frames(120)
	var p: Node3D = Game.player
	var only := OS.get_environment("SHOT_ONLY").split(",", false)
	var dist := float(OS.get_environment("SHOT_DIST")) if OS.get_environment("SHOT_DIST") != "" else 40.0
	Sim.time = Defs.DAY_LENGTH * (0.67 + 0.05)              # an hour or so past midnight: no daylight anywhere
	var sites := Game.sys("sites")
	var list: Dictionary = {}
	for s: Dictionary in sites.list(): list[s.id] = s
	if OS.get_environment("SHOT_POWER") != "":                 # shore power on: KESTREL lit up
		sites.site("junction").set_closed(true)
		for i in 40: Sim.step(Defs.SIM_DT)
		sites.site("kestrel").live(0.5)
	for id: String in ORDER:
		if not only.is_empty() and not only.has(id): continue
		var s: Dictionary = list[id]
		var eye := _eye(s, dist); var look: Vector3 = s.pos + Vector3(0, 2.0, 0)
		_view(p, eye, look)
		p.set_lamp(true)
		if p.get("suit"): p.suit.helmet = true
		await _frames(110)
		_view(p, eye, look)
		var site: Node = sites.site(id)
		var lamps := site.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.get("pattern") != null)
		var keep := {}
		for b: Node in lamps: keep[b] = [b.pattern, b.period, b.get("_t")]
		for b: Node in lamps: if b.pattern != "steady": b.pattern = "steady"          # the moment of a flash
		await T.shot(OUT % (id + "_flash"), 16)
		for b: Node in lamps:                                                           # between flashes
			if keep[b][0] != "steady": b.pattern = keep[b][0]; b.period = 1e6; b.set("_t", 5e5)
		await T.shot(OUT % (id + "_dark"), 10)
		for b: Node in lamps: b.pattern = keep[b][0]; b.period = keep[b][1]; b.set("_t", keep[b][2])
		print("  %s from %.0f m at %.0f m depth, %d lamps" % [id, eye.distance_to(s.pos), -eye.y, lamps.size()])
