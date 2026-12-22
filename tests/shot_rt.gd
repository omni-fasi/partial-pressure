extends Node
## Ray-traced reflections in the real game, off and on side by side: the starter lander inside, and a wet steel plate outside under
## the diver lamp. Also saves the reflection alone, and prints the pass's GPU time.
##   RT_ONLY=<part of a view name> renders only the matching views.
var T
const DIR := "user://shots/rt/"

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _view(p: Node, pos: Vector3, look: Vector3) -> void:
	p.teleport(pos)
	var d := (look - pos).normalized()
	p.rotation.y = atan2(-d.x, -d.z)
	p.set("_pitch", asin(clampf(d.y, -1.0, 1.0)))

func _grab(p: Node, pos: Vector3, look: Vector3, settle: int) -> Image:
	for i in settle:
		if i % 20 == 0: _view(p, pos, look)
		await get_tree().process_frame
	_view(p, pos, look)
	await _frames(2)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img

func _ground(at: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 30.0, at + Vector3.DOWN * 60.0)
	var hit := get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit.has("position") else Vector3(at.x, WorldGen.height(at.x, at.z), at.z)

## A small lit room with no game around it: checks the GPU path alone (RT_SPIKE=1).
func _spike() -> void:
	var root := Node3D.new(); add_child(root)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.02, 0.05, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.1, 0.12, 0.14)
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var cam := Camera3D.new(); root.add_child(cam); cam.position = Vector3(0, 1.6, 4); cam.look_at(Vector3(0, 0.3, 0)); cam.current = true
	var floor_m := StandardMaterial3D.new(); floor_m.metallic = 0.95; floor_m.roughness = 0.08; floor_m.albedo_color = Color(0.8, 0.8, 0.82)
	var red := StandardMaterial3D.new(); red.albedo_color = Color(0.8, 0.15, 0.05); red.roughness = 0.6
	var lit := StandardMaterial3D.new(); lit.emission_enabled = true; lit.emission = Color(1.0, 0.7, 0.3); lit.emission_energy_multiplier = 4.0
	var plane := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(8, 8); plane.mesh = pm; plane.material_override = floor_m; root.add_child(plane)
	var b1 := MeshInstance3D.new(); b1.mesh = BoxMesh.new(); b1.material_override = red; b1.position = Vector3(-0.8, 0.5, -1.0); root.add_child(b1)
	var b2 := MeshInstance3D.new(); var sm := SphereMesh.new(); b2.mesh = sm; b2.material_override = lit; b2.position = Vector3(1.0, 0.6, -1.6); root.add_child(b2)
	var l := OmniLight3D.new(); l.position = Vector3(0, 2.5, 1); l.omni_range = 8; l.light_energy = 2.0; root.add_child(l)
	var rt: Node = load("res://render/rt/rt_reflections.gd").new()
	root.add_child(rt)
	rt.start(true)
	printerr("spike: supported=", rt.supported())
	for k in 6:
		await _frames(20)
		printerr("spike: ", k, " ", rt.stats())
	var on := await _grab_cam(10)
	rt.set_mode(0)
	var off := await _grab_cam(20)
	rt.set_mode(1); rt.call("set_option", "debug", 1)
	var refl := await _grab_cam(30)
	rt.call("set_option", "debug", 2)
	var why := await _grab_cam(10)
	for k in [3, 4, 5]:
		rt.call("set_option", "debug", k)
		var dbg := await _grab_cam(6)
		dbg.save_png(DIR + "spike_dbg%d.png" % k)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	on.save_png(DIR + "spike_on.png"); off.save_png(DIR + "spike_off.png"); refl.save_png(DIR + "spike_refl.png"); why.save_png(DIR + "spike_why.png")
	printerr("spike: done ", rt.stats())
	var fx: Variant = rt.get("_effect")
	if fx: printerr("spike: camera projection ", fx.get("proj_seen"))
	T.check(rt.stats().error == "", "spike: no GPU error")

func _grab_cam(settle: int) -> Image:
	await _frames(settle)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img

func run() -> void:
	if OS.get_environment("RT_SPIKE") != "":
		await _spike()
		return
	Game.seed_ = 1337
	if OS.get_environment("RT_NONE") != "": ProjectSettings.set_setting("rendering/driver/threads/thread_model", 2)     # the rt system then stays out
	var g: Node = load("res://main/game.tscn").instantiate()
	add_child(g)
	var rt: Node = Game.sys("rt")
	var step := OS.get_environment("RT_STEP") != ""
	if step and rt: rt.set_mode(0)
	for i in 20:
		await _frames(10)
		if step and rt: rt.set_mode(0)
		printerr("rt shot: frame %d  %d ms  mem %d MB  %s" % [(i + 1) * 10, Time.get_ticks_msec(), OS.get_static_memory_usage() >> 20, rt.stats() if rt else {}])
	if step and rt:
		var sc: Object = rt.get("_scene")
		var cam := get_viewport().get_camera_3d().global_position
		sc.set("_cam", cam)
		var pend: Array = sc.get("_pending")
		printerr("rt step pending ", pend.size(), " mem ", OS.get_static_memory_usage() >> 20)
		var batch := pend.duplicate(); pend.clear()
		var k := 0
		for n: Variant in batch:
			if is_instance_valid(n): sc.call("_admit", n)
			k += 1
			if k % 500 == 0: printerr("rt step admit ", k, " mem ", OS.get_static_memory_usage() >> 20)
		printerr("rt step admitted ", sc.call("counts"), " mem ", OS.get_static_memory_usage() >> 20)
		sc.call("_select", cam)
		printerr("rt step selected ", sc.call("counts"), " mem ", OS.get_static_memory_usage() >> 20)
		sc.call("_ground", cam)
		await _frames(5)
		sc.call("_take_tiles")
		printerr("rt step ground ", sc.call("counts"), " mem ", OS.get_static_memory_usage() >> 20)
		var want: Array = sc.get("_want")
		sc.call("_read_meshes")
		printerr("rt step read ", sc.call("counts"), " readbacks ", sc.get("readbacks"), " mem ", OS.get_static_memory_usage() >> 20)
		var fx: Object = rt.get("_effect")
		var ups: Array = (sc.get("_uploads") as Array).duplicate()
		(sc.get("_uploads") as Array).clear()
		var near_keep: Array = (sc.get("_near") as Array).duplicate()
		(sc.get("_near") as Array).clear()
		var tiles: Dictionary = sc.get("_tiles")
		for t: Variant in tiles.values(): t.near = false
		rt.set_process(false)
		if OS.get_environment("RT_NOMV") != "": fx.set("needs_motion_vectors", false)
		rt.set("mode", 1)
		rt.call("_attach")
		fx.set("mode", 1)
		fx.set("main_cam", get_viewport().get_camera_3d().get_camera_transform())
		for i in 4:
			await _frames(1)
			printerr("rt gpu A (setup only) %d mem %d MB %s" % [i, OS.get_static_memory_usage() >> 20, rt.stats()])
		var only_one: Array = ups.slice(0, 1)
		(sc.get("_uploads") as Array).append_array(only_one)
		for i in 3:
			await _frames(1)
			printerr("rt gpu B (1 blas) %d mem %d MB %s" % [i, OS.get_static_memory_usage() >> 20, rt.stats()])
		(sc.get("_uploads") as Array).append_array(ups.slice(1))
		for i in 4:
			await _frames(1)
			printerr("rt gpu C (all blas) %d mem %d MB %s" % [i, OS.get_static_memory_usage() >> 20, rt.stats()])
		(sc.get("_near") as Array).append_array(near_keep.slice(0, 4))
		sc.set("_tlas_dirty", true)
		for i in 4:
			await _frames(1)
			printerr("rt gpu D (4 items traced) %d mem %d MB %s" % [i, OS.get_static_memory_usage() >> 20, rt.stats()])
		(sc.get("_near") as Array).append_array(near_keep.slice(4))
		for t: Variant in tiles.values(): t.near = true
		sc.set("_tlas_dirty", true)
		for i in 4:
			await _frames(1)
			printerr("rt gpu E (all traced) %d mem %d MB %s" % [i, OS.get_static_memory_usage() >> 20, rt.stats()])
		rt.set_process(true)
		rt.set_mode(1)
		for i in 60:
			await _frames(1)
			printerr("rt step %d  mem %d MB  %s" % [i, OS.get_static_memory_usage() >> 20, rt.stats()])
	T.check(rt != null and rt.has_method("supported"), "rt system is there")
	if rt == null: return
	var p: Node3D = Game.player
	if Game.env and Game.env.has_method("set_reflections"): Game.env.call("set_reflections", "hybrid")
	printerr("rt supported=", rt.supported(), " stats=", rt.stats(), " size=", get_viewport().get_visible_rect().size, " scale3d=", get_viewport().scaling_3d_scale)
	if not rt.supported():
		print("rt: not supported here, nothing to compare")
		return
	if p.get("suit"): p.suit.helmet = true
	if Game.ui: Game.ui.visible = false
	var hands: Node = p.get("hands")
	if hands is Node3D: (hands as Node3D).visible = false
	if p.has_method("set_lamp"): p.call("set_lamp", true)
	var only: String = OS.get_environment("RT_ONLY")
	# inside: from where the diver wakes up
	var o := p.global_position
	var views := {
		"in_a": [o, o + Vector3(4, -1.4, 0)],
		"in_d": [o, o + Vector3(0, -1.2, -4)],
	}
	# outside: a polished, wet steel plate on the seabed, the lander behind it
	var mid := Sim.base.to_world(Vector3(3.75, 3.75, 1.25))
	var dir := Vector3(0.5, 0.0, 0.85).normalized()
	var spot := _ground(mid + dir * 6.5)
	var plate := MeshInstance3D.new()
	var box := BoxMesh.new(); box.size = Vector3(2.4, 0.04, 1.6); plate.mesh = box
	var steel := StandardMaterial3D.new(); steel.albedo_color = Color(0.78, 0.79, 0.8); steel.metallic = 0.95; steel.roughness = 0.1
	plate.material_override = steel
	g.add_child(plate)
	plate.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), spot + Vector3.UP * 0.12)
	rt.track(plate)
	var eye := spot + dir * 3.2 + Vector3.UP * 1.5
	views["plate"] = [eye, spot - dir * 0.6]
	views["plate_far"] = [spot + dir * 1.6 + Vector3.UP * 0.9, spot - dir * 4.0 + Vector3.UP * 0.6]
	for k: String in views:
		if only != "" and not k.contains(only): continue
		var at: Vector3 = views[k][0]; var look: Vector3 = views[k][1]
		rt.set_mode(0)
		var off := await _grab(p, at, look, 50)
		rt.set_mode(1)
		var on := await _grab(p, at, look, 90)
		var st: Dictionary = rt.stats()
		rt.call("set_option", "debug", 1)
		var refl := await _grab(p, at, look, 30)
		rt.call("set_option", "debug", 0)
		off.save_png(DIR + k + "_off.png"); on.save_png(DIR + k + "_on.png"); refl.save_png(DIR + k + "_refl.png")
		var w := off.get_width(); var h := off.get_height()
		var cmp := Image.create(w * 2 + 8, h, false, Image.FORMAT_RGBA8)
		cmp.fill(Color(0, 0, 0))
		cmp.blit_rect(off, Rect2i(0, 0, w, h), Vector2i.ZERO)
		cmp.blit_rect(on, Rect2i(0, 0, w, h), Vector2i(w + 8, 0))
		cmp.resize((w * 2 + 8) / 2, h / 2, Image.INTERPOLATE_LANCZOS)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
		cmp.save_png(DIR + k + "_cmp.png")
		printerr("SHOT %s%s_cmp.png  ms_gpu=%.2f rays=%d blas=%d tlas=%d vram=%.1f MB frames=%d readbacks=%d err=%s" % [DIR, k, st.ms_gpu, st.rays, st.blas, st.tlas_instances, st.vram_mb, st.get("frames", 0), st.get("readbacks", 0), st.get("error", "")])
		T.check(st.error == "", "%s: no GPU error" % k)
		T.check(st.tlas_instances > 0 and st.blas > 0, "%s: something to hit" % k)
		T.check(st.ms_gpu > 0.0 and st.ms_gpu < 3.0, "%s: pass under 3 ms (%.2f)" % [k, st.ms_gpu])
		var diff := 0.0
		for y in range(0, h, 16):
			for x in range(0, w, 16):
				var a := off.get_pixel(x, y); var b := on.get_pixel(x, y)
				diff += absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
		print("  mean change %.4f" % (diff / float((h / 16) * (w / 16))))
