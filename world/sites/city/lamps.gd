extends RefCounted
## Haldane's lamps after all that time: caged work lamps on hull corners and trestles, most of them dead. A few still take the
## current: one steady and dim, one that cannot hold its arc, one that burns for a while and dies, one swinging on its cable. They
## differ in colour because they were made by three makers and drowned in different ways.
const Plan := preload("res://world/sites/city/plan.gd")
const Kit := preload("res://world/sites/city/kit.gd")
const Ground := preload("res://world/sites/city/ground.gd")
const Props := preload("res://world/sites/props.gd")
const C := 2.5
const TINTS := [Color(1.0, 0.52, 0.20), Color(1.0, 0.86, 0.60), Color(1.0, 0.70, 0.40), Color(0.72, 0.86, 0.84)]
const ALIVE := 7                                   ## of about fifteen

## A lamp that has been under water too long.
class Worn extends Props.Beacon:
	const FAR := preload("res://world/sites/city/lamp_far.gdshader")
	static var _far_mats := {}                     ## colour -> material
	static var _quad: QuadMesh
	var _far: MeshInstance3D                       ## its glow from across the town
	var since := 0.0                               ## s since it was switched on
	var hold := 1.0                                ## how much of its light is left
	var _q := randf() * 50.0
	func level(t: float) -> float:
		match pattern:
			"flicker":
				var k := floorf((t + _q) * 11.0); var h := fposmod(sin(k * 12.9898) * 43758.5, 1.0); var bad := fposmod((t + _q) * 0.17, 1.0) > 0.45
				return hold * (0.10 if h < (0.55 if bad else 0.07) else 1.0)
			"dying": return hold * (1.0 if since < 9.0 else (maxf(0.0, 1.0 - (since - 9.0) * 0.09) * (1.0 if fposmod(sin(floorf(since * 13.0) * 7.7) * 931.7, 1.0) > 0.45 else 0.1) if since < 19.0 else 0.0))
			"strike": return hold * (smoothstep(0.0, 1.0, (since - 1.2) / 5.0) if since > 1.2 else (1.0 if fposmod(sin(floorf(since * 17.0) * 3.1) * 517.3, 1.0) > 0.6 else 0.0))
		return hold
	func _process(dt: float) -> void: if on: since += dt; super(dt)
	func set_on(v: bool) -> void: since = 0.0; super(v)
	func _ready() -> void:
		super(); var key := color.to_html()
		if _quad == null: _quad = QuadMesh.new(); _quad.size = Vector2.ONE
		if not _far_mats.has(key): var fm := ShaderMaterial.new(); fm.shader = FAR; fm.set_shader_parameter("tint", color); _far_mats[key] = fm
		_far = MeshInstance3D.new(); _far.mesh = _quad; _far.material_override = _far_mats[key]; _far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _far.extra_cull_margin = 8.0
		_far.visibility_range_begin = 18.0; _far.visibility_range_end = SHOW; _far.set_instance_shader_parameter("power", 0.0); add_child(_far)
	func _show(v: float) -> void:
		if _far and v != _last: _far.set_instance_shader_parameter("power", v)
		super(v)

static func build(s: Node, land: Ground) -> void:
	var plan: Plan = s.plan; var r: RandomNumberGenerator = plan.rng("lamps"); var k := Kit.new(); var spots: Array = []
	for id: String in Plan.ORDER:                                  # hull corners over the lane, and one near every way in
		var q: Rect2 = plan.rect(id); var o: Vector3 = plan.origin(id); var d: float = plan.b[id].front[1].z; var z := (q.end.y if d > 0 else q.position.y) + d * 0.1
		var y := o.y + float(plan.b[id].size.y) * C - 0.35
		spots.append([Vector3(q.position.x + 0.22 if r.randf() < 0.5 else q.end.x - 0.22, y, z), Vector3(0, 0, d), id])
	for i in 6: var x := 4.0 + i * 12.0 + r.randf_range(-2.0, 2.0); spots.append([land.on(x, Plan.PIPE_Z + 0.75, 1.15), Vector3(0, 0, 1), "stake"])
	var order: Array = range(spots.size())
	for i in range(order.size() - 1, 0, -1): var j := r.randi_range(0, i); var v: Variant = order[i]; order[i] = order[j]; order[j] = v
	order.erase(4); order.push_front(4)                            # the power house's own: the first light anyone sees come back
	var modes := ["strike", "flicker", "strike", "dying", "strike", "flicker", "strike"]
	var swinging := false
	for n in order.size():
		var e: Array = spots[order[n]]; var p: Vector3 = e[0]; var d: Vector3 = e[1]; var alive := n < ALIVE
		if e[2] == "stake": k.bar(p + Vector3(0, -1.5, 0), p, 0.03, "steel_dark", 5)
		elif not (alive and not swinging and n > 0): k.bar(p, p + d * 0.42 + Vector3(0, 0.12, 0), 0.025, "steel_dark", 5)
		var at := p + (d * 0.44 + Vector3(0, 0.02, 0) if e[2] != "stake" else Vector3(0, 0.12, 0))
		if not alive:
			if r.randf() < 0.7: k.put(Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.8, 0.8), 0, r.randf_range(-0.8, 0.8))), at), func() -> void: _cage(k))
			continue
		var b := Worn.new(); b.color = TINTS[r.randi_range(0, 3)]; b.pattern = modes[n]; b.period = 3600.0; b.hold = r.randf_range(0.45, 1.0) if n else 1.0
		b.energy = 1.5; b.reach = 11.0; b.halo = r.randf_range(1.6, 2.6); b.power = 1.7; b.lens = 0.075
		if e[2] != "stake" and not swinging and n > 0:             # hangs from its own cable and moves with the water
			swinging = true; var arm := Node3D.new(); arm.name = "swing"; arm.position = (s._sl(Transform3D(Basis.IDENTITY, p + d * 0.5 + Vector3(0, 0.1, 0))) as Transform3D).origin; s.add_child(arm)
			var hk := Kit.new(); hk.bar(Vector3.ZERO, Vector3(0, -1.1, 0), 0.014, "rubber", 4); hk.put(Transform3D(Basis.IDENTITY, Vector3(0, -1.2, 0)), func() -> void: _cage(hk))
			var hm := MeshInstance3D.new(); hm.mesh = hk.bake(); hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; hm.visibility_range_end = 60.0; arm.add_child(hm)
			k.bar(p, p + d * 0.52 + Vector3(0, 0.1, 0), 0.03, "steel_dark", 5); b.position = Vector3(0, -1.2, 0); b.pattern = "strike"; arm.add_child(b); s._swing = arm
		else: k.put(Transform3D(Basis.IDENTITY, at), func() -> void: _cage(k)); b.position = (s._sl(Transform3D(Basis.IDENTITY, at)) as Transform3D).origin; s.add_child(b)
		b.set_on(false); s._posts.append(b)
	var m: Node3D = s.add_kit(k, s._grid(), false, false, 70.0); m.name = "lamp_cages"

static func _cage(k: Kit) -> void:
	k.cyl(0.085, 0.07, Vector3(0, 0.10, 0), "paint_dark", Vector3.ZERO, 8, 0.01)
	for a in 5: var q := Vector3(cos(a * TAU / 5.0), 0, sin(a * TAU / 5.0)) * 0.10; k.tube(PackedVector3Array([q + Vector3(0, 0.08, 0), q * 1.1, q * 0.6 + Vector3(0, -0.13, 0)]), 0.007, "steel_dark", 3, 0.0)
	k.ring(0.108, 0.007, Vector3(0, -0.01, 0), "steel_dark", Vector3.ZERO, 10, 3)
