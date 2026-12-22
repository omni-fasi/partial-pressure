extends Node
## What a diver sees in the running game, away from the base. Pictures are half size and go to user://shots/explore/.
##   XSEED=7            the world                         XHOUR=0.5   time of day to hold (0..1 of Game.day_phase; unset: as it is)
##   XDO=salvage        every salvage part from 16, 8 and 3 m (XONLY=winch,brass picks parts)
##   XDO=find           XONLY=schooner_0,car_1: those finds from four sides, 16 m beyond their middle part
##   XDO=deep           a vent from 30, 14 and 7 m; the black angler; a heavy part before and after it is unbolted
##   XDO=way            the nearest of every small thing between the finds, from 6 m and from 2.6 m
##   XDO=route          XONLY=0,1,2: five minutes from the lander on three bearings, a picture every 30 s, looking where he swims
var T
const DIR := "user://shots/explore/"
const SWIM := 2.3                          ## m/s, a diver with fins who is not in a hurry
var p: Node3D
var hold := -1.0

class Well extends Physiology:
	func step(_dt: float, _breath: Dictionary, _medium: Medium, _exertion := 0.0, _insulation := 0.4) -> void: pass

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _view(pos: Vector3, look: Vector3) -> void:
	p.teleport(pos - Vector3(0, 0.46, 0)); var off: Vector3 = pos - (p.get("camera") as Node3D).global_position
	if off.length() < 3.0: p.global_position += off
	var d := (look - pos).normalized()
	p.rotation.y = atan2(-d.x, -d.z); p.set("_pitch", asin(clampf(d.y, -1.0, 1.0)))

func _snap(name_: String, pos: Vector3, look: Vector3, settle := 70) -> void:
	_view(pos, look); await _frames(3)
	var f := Game.sys("fauna")
	if f and f.get("creatures").size() < 14:                       # he swam here, so the fish are about already
		f.eye = pos; f._slow(); for i in 26: f._populate(true)
	await _frames(settle); _view(pos, look); await _frames(8); _view(pos, look); await _frames(2)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image(); img.resize(800, 450, Image.INTERPOLATE_LANCZOS)
	img.save_png(DIR + "%d_%s.png" % [Game.seed_, name_])

func _process(_dt: float) -> void:
	if hold >= 0.0: Sim.time = hold

func run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	Game.seed_ = int(OS.get_environment("XSEED")) if OS.get_environment("XSEED") != "" else 1337
	var g: Node = load("res://main/game.tscn").instantiate(); add_child(g); await _frames(60)
	p = Game.player; p.physio = Well.new(); p.set_lamp(true); p.suit.helmet = true; if Game.ui: Game.ui.visible = false
	if OS.get_environment("XHOUR") != "": hold = (fposmod(float(OS.get_environment("XHOUR")) - Game.day_phase(), 1.0)) * Defs.DAY_LENGTH + Sim.time
	var only := OS.get_environment("XONLY").split(",", false)
	var pois := Game.sys("pois")
	match OS.get_environment("XDO"):
		"salvage":
			for d: Dictionary in pois.salvage_list():
				if not only.is_empty() and not Array(only).any(func(s: String) -> bool: return s in str(d.item)): continue
				var e: Dictionary = pois.find(d.find_id); var short := str(d.item).trim_prefix("part_")
				var out: Vector3 = d.pos - (e.pos as Vector3); out.y = 0.0; out = out.normalized() if out.length() > 0.3 else Vector3.RIGHT
				_view(d.pos + out * 16.0 + Vector3(0, 6, 0), d.pos); await _frames(110)
				for r: float in [16.0, 8.0, 3.0]: await _snap("%s_%d" % [short, r], _open(d.pos, out, r), d.pos, 25)
				print("  %s on %s, %.0f m deep, %.0f m from home" % [short, e.name, e.depth, Vector2(d.pos.x, d.pos.z).length()])
		"find":
			for id: String in only:
				var e: Dictionary = pois.find(id)
				if e.is_empty(): print("  no ", id); continue
				_view((e.pos as Vector3) + Vector3(10, 6, 10), e.pos); await _frames(110)
				for i in 4:
					var a := float(e.yaw) + 0.6 + i * PI * 0.5; var at: Vector3 = e.pos + Vector3(cos(a), 0, sin(a)) * (float(e.r) * 0.55 + 9.0)
					at.y = maxf(e.pos.y + 4.0, WorldGen.height(at.x, at.z) + 2.0); await _snap("%s_%d" % [id, i], at, e.pos + Vector3(0, 1.2, 0), 30)
		"rocks":                                           # every rock drawn inside the plan of a big find
			for e: Dictionary in pois.finds:
				if not e.big: continue
				_view(e.pos + Vector3(0, 14, 0), e.pos + Vector3(1, 0, 0)); await _frames(120); var t: Node = Game.sys("terrain"); var n := 0
				for k: Vector2i in t._rocks: for m: MultiMeshInstance3D in t._rocks[k].get("nodes", []): for i in m.multimesh.instance_count:
					var o := m.multimesh.get_instance_transform(i).origin
					if Vector2(o.x - e.pos.x, o.z - e.pos.z).length() < float(e.r) * 0.7: n += 1; print("  %s: rock %d at %s of it, scale %.1f" % [e.id, m.get_meta(&"form"), o - e.pos, m.multimesh.get_instance_transform(i).basis.get_scale().x])
				var top := 0.0
				for a in 24: for d: float in [4.0, 8.0, 12.0, 16.0]:
					if d < float(e.r) * 0.75: top = maxf(top, WorldGen.height(e.pos.x + cos(a * TAU / 24) * d, e.pos.z + sin(a * TAU / 24) * d) - e.pos.y)
				print("  %s: %d rocks, ground up to %.1f m over its middle" % [e.id, n, top])
		"deep":
			var v: Vector3 = WorldGen.vents()[0]
			_view(v + Vector3(9, 5, 9), v); await _frames(300)
			for r: float in [30.0, 14.0, 7.0]:
				var eye := v + Vector3(0.7, 0.3, 0.7) * r; eye.y = maxf(eye.y, WorldGen.height(eye.x, eye.z) + 1.5); await _snap("vent_%d" % r, eye, v + Vector3(0, 3.0, 0), 60)
			var a: Node3D = Game.sys("fauna").spawn("angler", v + Vector3(20, 6, 20)); a.fade = 1.0; a.set_process(false)
			for r: float in [2.2, 1.0]:
				var o := v + Vector3(20, 9, 20); _view(o, o + Vector3(1, 0, 0)); await _frames(20)
				a.global_position = o + Vector3(r, -0.1, 0); a.fwd = Vector3(-0.75, 0, 0.5).normalized(); a.want_dir = a.fwd; a.speed = 0.0; a.fade = 1.0; await _frames(4); a.global_transform = Transform3D(Basis.looking_at(a.fwd), o + Vector3(r, -0.1, 0))
				await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.resize(800, 450); im.save_png(DIR + "angler_%d.png" % r)
			for item: String in ["part_propeller_brass", "part_motor_winch", "part_rotor_aircraft"]:
				var at: Vector3 = pois.salvage_pos(item); var e: Dictionary = pois.find(pois.salvage[item]); var out: Vector3 = at - (e.pos as Vector3); out.y = 0.0; out = out.normalized()
				_view(at + out * 5.0 + Vector3(0, 2, 0), at); await _frames(110); pois.unbolt(item); await _snap("loose_" + item.trim_prefix("part_"), _open(at, out, 3.4), at, 40)
		"way":
			var near := {}
			for x in range(-16, 17): for z in range(-9, 26):
				var e: Dictionary = pois.way.at(Vector2i(x, z))
				if not e.is_empty() and (not near.has(e.kind) or (e.pos as Vector3).length() < (near[e.kind].pos as Vector3).length()): near[e.kind] = e
			for kind: String in near:
				if not only.is_empty() and not kind in only: continue
				var at: Vector3 = near[kind].pos; var d := Vector3(cos(float(near[kind].yaw) - 1.2), 0, -sin(float(near[kind].yaw) - 1.2))
				_view(at + d * 6.0 + Vector3(0, 2.5, 0), at); await _frames(100)
				await _snap("way_%s_6" % kind, at + d * 6.0 + Vector3(0, 2.2, 0), at + Vector3(0, 0.7, 0), 20); await _snap("way_%s_3" % kind, at + d * 3.0 + Vector3(0, 1.3, 0), at + Vector3(0, 0.4, 0), 20)
				print("  %s %.0f m from home, %.0f m deep" % [kind, Vector2(at.x, at.z).length(), -at.y])
		"route":
			for r: int in ([0, 1, 2] if only.is_empty() else Array(only).map(func(s: String) -> int: return int(s))):
				var b: float = [PI * 0.5, PI * 0.5 + TAU / 3.0, PI * 0.5 - TAU / 3.0][r]; var dir := Vector3(cos(b), 0, sin(b))
				for i in range(1, 11):
					# everything within 18 m of this half minute's swim, and a look at the nearest of it from where he passes
					var seen := []; var best := {"d": 1e9}
					for m in range(0, 69, 3):
						var q := dir * (SWIM * 30.0 * (i - 1) + m)
						for x in range(-1, 2): for z in range(-1, 2):
							var e: Dictionary = pois.way.at(Vector2i(floori(q.x / pois.way.CELL) + x, floori(q.z / pois.way.CELL) + z))
							if e.is_empty(): continue
							var d := Vector2(e.pos.x - q.x, e.pos.z - q.z).length()
							if d < 18.0 and not e.kind in seen: seen.append(e.kind)
							if d < 18.0 and d < best.d: best = {"d": d, "q": q, "at": e.pos}
						for e: Dictionary in pois.finds: if Vector2(e.pos.x - q.x, e.pos.z - q.z).length() < 26.0 + float(e.r) and not e.id in seen: seen.append(e.id)
					var at := dir * SWIM * 30.0 * i; at.y = WorldGen.height(at.x, at.z) + 3.5
					print("  route %d, %d s: %.0f m deep, %s, passed %s" % [r, i * 30, -at.y, WorldGen.biome(at.x, at.z), seen])
					if OS.get_environment("XLIST") != "": continue
					var to := at + dir * 20.0; to.y = WorldGen.height(to.x, to.z) + 1.0
					if best.has("q"): at = best.q - dir * 6.0; at.y = maxf(WorldGen.height(at.x, at.z), WorldGen.height(best.at.x, best.at.z)) + 3.0; to = best.at
					await _snap("route%d_%02d" % [r, i], at, to, 90)

## A spot at this distance with a clear line to the thing, on the outer side if there is one.
func _open(to: Vector3, out: Vector3, dist: float) -> Vector3:
	var space := (p as Node3D).get_world_3d().direct_space_state
	for el: float in [0.25, 0.5, 0.8]:
		for i in 14:
			var d := out.rotated(Vector3.UP, ((i + 1) / 2) * 0.42 * (1.0 if i % 2 else -1.0)); var eye := to + (d * cos(el) + Vector3.UP * sin(el)) * dist
			if eye.y < WorldGen.height(eye.x, eye.z) + 0.8: continue
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, to, Defs.L_TERRAIN | Defs.L_STRUCTURE | Defs.L_DEVICE))
			if h.is_empty() or (h.position as Vector3).distance_to(to) < 0.9: return eye
	return to + Vector3(0.1, dist, 0.1)
