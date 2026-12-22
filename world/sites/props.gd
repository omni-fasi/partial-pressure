extends RefCounted
## Things the diver handles at the sites: crates to search, papers to read, scrap to cut, a breaker, a handset.
## Each is a small StaticBody3D with the usual interact_info/interact (or mine) so the player needs nothing special.
const DevKit := preload("res://art/devices/lib/dev_kit.gd")

## A body that collides like the ground and shows `mesh`. Far away it is not drawn at all.
static func body(mesh: Mesh, layer: int, shape: Shape3D = null, far := 220.0, shadows := true) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = layer; b.collision_mask = 0
	var m := MeshInstance3D.new(); m.mesh = mesh; m.visibility_range_end = far; m.visibility_range_end_margin = 12.0
	m.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if not shadows: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(m)
	var c := CollisionShape3D.new(); c.shape = shape if shape else mesh.create_trimesh_shape(); b.add_child(c)
	return b

## A crate, locker or bag with things in it. The contents are an Inventory the container window can show.
class Loot extends StaticBody3D:
	var key := ""
	var title := "Crate"
	var inv: Inventory
	var site: Node
	func _init(key_: String, title_: String, site_: Node, mesh: Mesh, shape: Shape3D) -> void:
		key = key_; title = title_; site = site_; inv = Inventory.new(12, title_); name = key_
		collision_layer = Defs.L_DEVICE; collision_mask = 0
		var m := MeshInstance3D.new(); m.mesh = mesh; m.visibility_range_end = 160.0; add_child(m)
		var c := CollisionShape3D.new(); c.shape = shape; add_child(c)
	func interact_info(_player: Node) -> Dictionary:
		var n := 0
		for s: Dictionary in inv.slots: n += 1 if not s.is_empty() else 0
		return {"title": title, "lines": ["Empty" if n == 0 else ("Something inside" if n == 1 else "%d things inside" % n)], "actions": [{"action": "interact", "text": "Search"}]}
	func interact(player: Node, _action: String) -> void:
		site.found_by_hand()
		if Game.ui and Game.ui.has_method("open") and Game.ui.has_method("has_window") and Game.ui.has_window("container"):
			Game.ui.open("container", {"inventory": inv, "title": title}); return
		for s: Dictionary in inv.slots.duplicate(true):               # no window: hand everything over
			if s.is_empty(): continue
			if player.has_method("give"): player.give(s.id, int(s.get("count", 1)), s.get("meta", {}))
		inv.from_data([]); Sfx.play("pickup", global_position)

## A written thing: a logbook, a tag, a letter. Reading it files it under the logs.
class Note extends StaticBody3D:
	var log_id := ""
	var site: Node
	var what := "Papers"
	func _init(id_: String, what_: String, site_: Node, mesh: Mesh, shape: Shape3D) -> void:
		log_id = id_; what = what_; site = site_; name = "log_" + id_
		collision_layer = Defs.L_DEVICE; collision_mask = 0
		var m := MeshInstance3D.new(); m.mesh = mesh; m.visibility_range_end = 120.0; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)
		var c := CollisionShape3D.new(); c.shape = shape; add_child(c)
	func interact_info(_player: Node) -> Dictionary:
		var l: Dictionary = site.sites.log_entry(log_id)
		var seen: bool = site.sites.log_read(log_id)
		return {"title": l.get("title", what) if seen else what, "lines": [l.get("author", "")] if seen else ["Not read"], "actions": [{"action": "interact", "text": "Read again" if seen else "Read"}]}
	func interact(_player: Node, _action: String) -> void:
		site.found_by_hand(); site.sites.read(log_id)
	func scan_info() -> Dictionary:
		var l: Dictionary = site.sites.log_entry(log_id)
		return {"id": "log:" + log_id, "title": what, "text": "Writing on it. Read it with %s." % InputActions.key_name("interact") if not site.sites.log_read(log_id) else str(l.get("title", what))}

## Drawings for something the diver cannot make yet: a plan chest, a tube of prints. Taking them teaches a blueprint
## (Game.learn(bp, where)). `taken` is saved by the site that owns it.
class Plans extends StaticBody3D:
	var bp := ""
	var where := ""
	var title := "Plan chest"
	var what := ""                           ## "ROV and dock": what the drawings are of, for the lines
	var taken := false
	var site: Node
	func _init(bp_: String, title_: String, what_: String, where_: String, site_: Node, mesh: Mesh, shape: Shape3D) -> void:
		bp = bp_; title = title_; what = what_; where = where_; site = site_; name = "plans_" + bp_
		collision_layer = Defs.L_DEVICE; collision_mask = 0
		var m := MeshInstance3D.new(); m.mesh = mesh; m.visibility_range_end = 120.0; add_child(m)
		var c := CollisionShape3D.new(); c.shape = shape; add_child(c)
	func interact_info(_player: Node) -> Dictionary:
		if taken: return {"title": title, "lines": ["Empty. You have the drawings of the %s." % what], "actions": []}
		return {"title": title, "lines": ["Drawings: %s" % what], "actions": [{"action": "interact", "text": "Take the drawings", "hold": 0.8}]}
	func interact(_player: Node, _action: String) -> void:
		if taken: return
		set_taken(true)
		if site and site.has_method("found_by_hand"): site.found_by_hand()
		Sfx.play("pickup", global_position)
		var fresh := false
		if Game.has_method("learn"): fresh = Game.learn(bp, where)
		if not fresh: Events.toast.emit("Drawings of the %s. You know these already." % what, "info")
	func set_taken(v: bool) -> void:
		taken = v
		var sheets := get_node_or_null("sheets") as Node3D
		if sheets: sheets.visible = not v
	func scan_info() -> Dictionary:
		return {"id": "plans:" + bp, "title": title, "text": ("Drawings of the %s, rolled and dry in a sealed chest." % what) if not taken else "Empty."}

## Twisted metal that the cutter turns into salvage.
class Scrap extends StaticBody3D:
	var key := ""
	var left := 4
	var total := 4
	var _work := 0.0
	var site: Node
	func _init(key_: String, n: int, site_: Node, mesh: Mesh, shape: Shape3D) -> void:
		key = key_; left = n; total = n; site = site_; name = key_
		collision_layer = Defs.L_RESOURCE; collision_mask = 0
		var m := MeshInstance3D.new(); m.mesh = mesh; m.visibility_range_end = 160.0; add_child(m)
		var c := CollisionShape3D.new(); c.shape = shape; add_child(c)
	func mine(work: float) -> Dictionary:
		if left <= 0 or work <= 0.0: return {}
		_work += work / 2.4
		var got := 0
		while _work >= 1.0 and left > 0: _work -= 1.0; left -= 1; got += 1
		if left <= 0: _gone()
		return {"salvage": got} if got > 0 else {}
	func _gone() -> void:
		Sfx.play("remove", global_position); visible = false; collision_layer = 0
	func set_left(n: int) -> void:
		left = clampi(n, 0, total)
		if left <= 0: _gone()
	func scan_info() -> Dictionary:
		return {"id": "salvage", "title": "Scrap", "text": "Cut it loose for salvage. %d of %d pieces left." % [left, total]}

## Anything with two states and a long pull: a breaker, a valve wheel, a latch.
class Switch extends StaticBody3D:
	var title := ""
	var on_text := ""
	var off_text := ""
	var hold := 1.4
	var is_on := false
	var allowed: Callable                    ## () -> String: "" when it may move, else why not
	var changed: Callable                    ## (is_on: bool) -> void
	var lines: Callable                      ## () -> Array
	func interact_info(_player: Node) -> Dictionary:
		var why: String = allowed.call() if allowed.is_valid() else ""
		var l: Array = lines.call() if lines.is_valid() else []
		if why != "": return {"title": title, "lines": l + [why], "actions": []}
		return {"title": title, "lines": l, "actions": [{"action": "interact", "text": off_text if is_on else on_text, "hold": hold}]}
	func interact(_player: Node, _action: String) -> void:
		if allowed.is_valid() and allowed.call() != "": return
		is_on = not is_on
		if changed.is_valid(): changed.call(is_on)

## A lamp that shows a place in the dark from fifty metres: a lens, a halo that the water scatters, and a small light on
## whatever stands round it. pattern: "steady", "flash" (one short strobe a period), "double" (two quick ones), "pulse" (a slow
## swell). Far from the camera it hides and stops working, so a site costs nothing until the diver is near it.
class Beacon extends Node3D:
	const SHOW := 260.0                        ## m: beyond this nothing of it is drawn
	const GLOW := preload("res://art/shaders/glow.gdshader")
	static var _halos := {}                    ## colour -> shared halo material
	static var _lit := {}                      ## colour -> lens materials [off, on]
	var color := Color(1.0, 0.95, 0.85)
	var pattern := "flash"
	var period := 2.5
	var phase := 0.0
	var energy := 3.0                          ## omni light at the peak; 0 = lens and halo only
	var reach := 12.0
	var halo := 2.6                            ## m across
	var power := 12.0                          ## halo brightness at the peak
	var lens := 0.07                           ## m, radius
	var on := true
	var _t := 0.0
	var _look := 0.0
	var _light: OmniLight3D
	var _halo: MeshInstance3D
	var _lens: MeshInstance3D
	var _bright := false
	var _last := -1.0
	var _mats: Array = []

	func _ready() -> void:
		var key := color.to_html()
		if not _lit.has(key):
			var off := StandardMaterial3D.new(); off.albedo_color = color.darkened(0.55); off.roughness = 0.25; off.metallic_specular = 0.8
			var hot := StandardMaterial3D.new(); hot.albedo_color = color; hot.emission_enabled = true; hot.emission = color; hot.emission_energy_multiplier = 9.0
			_lit[key] = [off, hot]
			var hm := ShaderMaterial.new(); hm.shader = GLOW; hm.set_shader_parameter("glow_color", color); _halos[key] = hm
		_mats = _lit[key]
		var sm := SphereMesh.new(); sm.radius = lens; sm.height = lens * 2.0; sm.radial_segments = 12; sm.rings = 6
		_lens = MeshInstance3D.new(); _lens.mesh = sm; _lens.material_override = _mats[0]; _lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_lens)
		var q := QuadMesh.new(); q.size = Vector2.ONE
		_halo = MeshInstance3D.new(); _halo.mesh = q; _halo.material_override = _halos[key]; _halo.scale = Vector3.ONE * halo
		_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _halo.set_instance_shader_parameter("power", 0.0); add_child(_halo)
		if energy > 0.0:
			_light = OmniLight3D.new(); _light.light_color = color; _light.omni_range = reach; _light.omni_attenuation = 1.4; _light.shadow_enabled = false
			_light.light_energy = 0.03; _light.light_specular = 0.3
			_light.distance_fade_enabled = true; _light.distance_fade_begin = SHOW - 60.0; _light.distance_fade_length = 50.0
			add_child(_light)
		_look = randf() * 0.5

	func set_on(v: bool) -> void:
		on = v; _look = 0.0
		if not v: _show(0.0); visible = false

	## 0..1 at `t` seconds into the period.
	func level(t: float) -> float:
		match pattern:
			"steady": return 1.0
			"flash": return exp(-t * 22.0) if t < 0.3 else 0.0
			"double": return (exp(-t * 22.0) if t < 0.3 else 0.0) + (exp(-(t - 0.34) * 22.0) if t >= 0.34 and t < 0.64 else 0.0)
			"pulse": return pow(sin(PI * t / 1.1), 2.0) if t < 1.1 else 0.0
		return 1.0

	func _show(v: float) -> void:
		if v == _last: return                    # a steady lamp, or dark between flashes: nothing to change
		_last = v
		if _light: _light.light_energy = maxf(0.03, energy * v)
		_halo.set_instance_shader_parameter("power", power * v)
		var b := v > 0.25
		if b != _bright: _bright = b; _lens.material_override = _mats[1] if b else _mats[0]

	func _process(dt: float) -> void:
		_look -= dt
		if _look <= 0.0:
			_look = 0.5
			var cam := get_viewport().get_camera_3d()
			var near := on and cam != null and cam.global_position.distance_to(global_position) < SHOW
			if near != visible: visible = near
			var env := Game.env
			if near and is_instance_valid(env) and env.has_method("visibility"): (_halos[color.to_html()] as ShaderMaterial).set_shader_parameter("haze", 3.0 / maxf(float(env.visibility()), 4.0))
		if not visible or not on: return
		_t += dt
		_show(level(fposmod(_t + phase, period)))

static var _glow_tex: GradientTexture2D
## A soft warm card just inside a window: from a distance the room reads as lit. Close up it fades so the real room shows.
static func window_glow(size: Vector2, color: Color, energy: float) -> MeshInstance3D:
	var q := QuadMesh.new(); q.size = size
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0, 0, 0); m.roughness = 1.0; m.metallic_specular = 0.0       # emission only: unshaded would drop it
	m.emission_enabled = true; m.emission = color; m.emission_energy_multiplier = energy
	if _glow_tex == null:                                  # brighter in the middle, like a lamp somewhere behind the glass
		var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1)); gr.set_color(1, Color(0.22, 0.22, 0.22))
		_glow_tex = GradientTexture2D.new(); _glow_tex.gradient = gr; _glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.45, 0.4); _glow_tex.fill_to = Vector2(0.95, 0.9); _glow_tex.width = 64; _glow_tex.height = 64
	m.emission_texture = _glow_tex; m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH; m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	m.distance_fade_min_distance = 3.5; m.distance_fade_max_distance = 7.0
	var mi := MeshInstance3D.new(); mi.mesh = q; mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = Beacon.SHOW
	return mi
