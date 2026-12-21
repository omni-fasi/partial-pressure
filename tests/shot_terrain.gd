extends Node
## The deep look in the real game: a vent field near and far, the canyon from its head on the shelf down to the trench.
## PNGs go to the scratch folder; SHOT_ONLY=<part of a name> renders one stop.
var T
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/terrain/view_%s.png"

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _view(p: Node, pos: Vector3, look: Vector3) -> void:
	p.teleport(pos)
	var d := (look - pos).normalized()
	p.rotation.y = atan2(-d.x, -d.z)
	p.set("_pitch", asin(clampf(d.y, -1.0, 1.0)))

func _floor(x: float, z: float, up: float) -> Vector3: return Vector3(x, WorldGen.height(x, z) + up, z)

func _canyon(z: float, up: float, side := 0.0) -> Vector3:
	var c := WorldGen.canyon(z); var x := float(c.x) + side
	return _floor(x, z, up)

func run() -> void:
	Game.seed_ = 1337
	var g: Node = load("res://main/game.tscn").instantiate()
	add_child(g)
	await _frames(120)
	var p: Node3D = Game.player
	var only: String = OS.get_environment("SHOT_ONLY")
	var v: Vector3 = WorldGen.vents()[0]; var v2: Vector3 = WorldGen.vents()[1]
	var stops := [
		["vent_near", v + Vector3(9, 3.5, 9), v + Vector3(0, 2.5, 0), true],
		["vent_dark", v + Vector3(26, 6, 26), v + Vector3(0, 2.5, 0), false],
		["vent_far", v + Vector3(70, 12, 40), v + Vector3(0, 2, 0), false],
		["canyon_head", _floor(30, 70, 4.0), _canyon(190, 0.0), true],
		["canyon_300", _canyon(270, 7.0), _canyon(330, 0.0), true],
		["canyon_700", _canyon(650, 7.0), _canyon(710, 0.0), true],
		["canyon_1150", _canyon(1100, 8.0), _canyon(1170, 0.0), true],
	]
	var o := p.global_position                                                # the lander inside and out: base and device materials
	stops.append(["home_in", o, o + Vector3(4, 0, 0), false])
	stops.append(["home_out", _floor(22.0, 16.0, 5.0), Vector3(0, -20.5, 0), false])
	var lit: Array[float] = []                                                 # marker posts whose lamp still works
	for z in range(160, 1400, 80): if hash(Vector2i(z, WorldGen._seed)) % 10 >= 3: lit.append(float(z))
	print("  lit markers at z ", lit)
	for z: float in [lit[1], lit[lit.size() / 2], lit[-2]]:
		var at := Vector3(WorldGen.cable_x(z) + 1.4, 0, z)
		stops.append(["mark_%d_near" % z, _floor(at.x - 4.0, z - 9.0, 2.5), _floor(at.x, z, 1.0), true])
		stops.append(["mark_%d_far" % z, _floor(WorldGen.cable_x(z - 62.0), z - 62.0, 5.0), _floor(at.x, z, 1.5), false])
	print("  vent 0 at ", v, ", vent 1 at ", v2)
	var m: ShaderMaterial = load("res://world/terrain.gd").material()
	for t in ["tex_albedo", "tex_normal", "tex_ra"]:
		var a: Texture2DArray = m.get_shader_parameter(t); print("  %s: format %d, %d layers, mipmaps %s" % [t, a.get_format(), a.get_layers(), a.has_mipmaps()])
	for s: Array in stops:
		if only != "" and not String(s[0]).contains(only): continue
		_view(p, s[1], s[2])
		p.set_lamp(s[3])
		if p.get("suit"): p.suit.helmet = true
		await _frames(110)
		_view(p, s[1], s[2])
		if String(s[0]).begins_with("mark"):                               # show the marker lamps at the top of their pulse
			for k in Game.sys("terrain")._cable: for n in Game.sys("terrain")._cable[k].get_children(): if n.has_method("level"): n.pattern = "steady"
		await T.shot(OUT % s[0], 16)
	var t: Node = Game.sys("terrain"); var lamps := 0
	for k in t._cable: for n in t._cable[k].get_children(): lamps += int(n.get_script() != null and n.has_method("level"))
	print("  cable pieces drawn %d, lit lamps among them %d" % [t._cable.size(), lamps])
