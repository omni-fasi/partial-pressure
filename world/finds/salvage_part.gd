extends StaticBody3D
## A salvage part bolted to a find (docs/ROUND4.md 4C): the part, the few pieces of hardware that hold it, and the unbolting.
## The pois system owns what happened to it; this node only shows it and passes the use key on. The hardware stays when the part is
## gone, so a stripped wreck reads as stripped.
const HOLD := 4.0
const NOUNS := {"part_gearbox_trawler": "gearbox", "part_cells_lander": "cell pack", "part_pump_dive": "pump",
	"part_propeller_brass": "propeller", "part_motor_winch": "motor", "part_rotor_aircraft": "propeller"}
const FITS := {"gearbox": "Better in a thruster or a fabricator.", "cells": "Would fit a battery bank.",
	"pump": "Would fit a ballast tank, an electrolyser or a reactor.", "propeller": "Would fit a thruster.",
	"motor": "Better in a thruster or a fabricator.", "rotor": "Would fit a turbine."}

var item := ""
var find_id := ""
var pois: Node
var gone := false
var _model: MeshInstance3D
var _shape: CollisionShape3D
var _loop: Node
var _seen_in := 0.0

## Where the part sits in its find's own frame: axles along the hull for the heavy ones, flat on the deck for the rest. The hull frames
## repeat those of world/pois/ships.gd and craft.gd; move them together.
static func mount(item_id: String, e: Dictionary) -> Transform3D:
	var along := Basis(Vector3.UP, PI * 0.5)                           # a part's axle is Z; a vessel's is X
	var xf := Transform3D.IDENTITY
	match item_id:
		"part_gearbox_trawler", "part_propeller_brass":
			var hull := _trawler(e)
			if item_id == "part_propeller_brass": xf = hull * Transform3D(along, Vector3(-11.62, -0.75, 0.0))
			else: xf = Transform3D(along, hull * Vector3(-9.8, _deck(0.055, 1.7, 3.1, 0.8) + 1.35, 0.7))          # hung level from sheerlegs, over the rail
		"part_pump_dive":
			var hull := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-13.0), 0.0, deg_to_rad(-2.5))), Vector3(0, 2.2, 0))
			xf = hull * Transform3D(Basis(Vector3.UP, 0.5), Vector3(-7.1, _deck(0.3, 2.3, 4.4, 0.95) + 0.3, -0.35))
		"part_motor_winch":
			var hull := Transform3D(Basis.from_euler(Vector3(deg_to_rad(4.0), 0.0, deg_to_rad(-2.0))), Vector3(0, 0.6, 0))
			xf = hull * Transform3D(along, Vector3(-4.6, 1.3 + 0.42, 0.7))
		"part_rotor_aircraft":
			var r := RandomNumberGenerator.new(); r.seed = int(e.seed)       # the airframe's own first roll of the dice (craft.gd)
			var whole := int(e.variant) == 1
			var body := Transform3D(Basis.from_euler(Vector3(deg_to_rad(r.randf_range(-6, 6)), 0, deg_to_rad(-7.0 if not whole else -2.0))), Vector3(0, 0.95 if whole else 0.7, 0))
			xf = body * Transform3D(along, Vector3(3.68, 1.25, 2.45))
		"part_cells_lander":
			# on its own stand clear of the frame; a fallen lander lies along +Z, so beside it then
			var at := Vector3(0.0, 0.0, 1.55) if int(e.variant) == 0 else Vector3(-1.75, 0.0, 0.5)
			var w: Vector3 = (e.pos as Vector3) + Basis(Vector3.UP, float(e.yaw)) * at
			at.y = WorldGen.height(w.x, w.z) - (e.pos as Vector3).y + 0.72
			xf = Transform3D(Basis(Vector3.UP, 0.0 if int(e.variant) == 0 else -PI * 0.5), at)
	# never under the sand: a wreck on a slope may have its stern dug in, and then the part lies on the bottom beside it
	var p := world_xf(e, xf).origin; var floor_y := WorldGen.height(p.x, p.z) + 0.5
	if p.y < floor_y: xf.origin.y += floor_y - p.y
	return xf
static func _trawler(e: Dictionary) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(24.0 if int(e.variant) == 0 else 48.0), 0.0, deg_to_rad(-4.0))), Vector3(0, 2.4 - 0.95, 0))
static func _deck(u: float, s0: float, s1: float, bul: float) -> float: return lerpf(s0, s1, pow(u, 2.4)) - bul
static func world_xf(e: Dictionary, local: Transform3D) -> Transform3D: return Transform3D(Basis(Vector3.UP, float(e.yaw)), e.pos) * local

func setup(pois_: Node, item_id: String, find_: String, at: Transform3D) -> void:
	pois = pois_; item = item_id; find_id = find_; transform = at; name = "Salvage_" + item_id
	collision_layer = Defs.L_DEVICE; collision_mask = 0

func _ready() -> void:
	var k := MeshKit.new(); _hardware(k)
	var h := k.node(); h.visibility_range_end = 90.0; add_child(h)
	_model = MeshInstance3D.new(); _model.mesh = PartArt.mesh(item); _model.visibility_range_end = 90.0; _model.visible = not gone; add_child(_model)
	_shape = CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = _model.mesh.get_aabb().size + Vector3.ONE * 0.12; _shape.shape = b
	_shape.position = _model.mesh.get_aabb().get_center(); add_child(_shape)
	set_process(not gone)

## The bolts, bed and fittings, in the part's own frame (origin at its middle, Z its axle).
func _hardware(k: MeshKit) -> void:
	var s := PartArt.size(item); var low := -s.y * 0.5
	match item:
		"part_propeller_brass":                                      # the tail shaft out of the transom (-Z is forward)
			k.cyl(0.055, 0.72, Vector3(0, 0, -0.36), "steel", Vector3(90, 0, 0), 12, 0.008).cyl(0.11, 0.1, Vector3(0, 0, -0.64), "rust", Vector3(90, 0, 0), 14, 0.015)
			k.box(Vector3(0.09, 0.55, 0.2), Vector3(0, -0.28, -0.6), "rust", 0.012)
			return
		"part_gearbox_trawler": _sheerlegs(k); return
		"part_rotor_aircraft":                                       # the reduction gear's flange on the engine nose
			k.cyl(0.2, 0.07, Vector3(0, 0, -0.14), "steel_dark", Vector3(90, 0, 0), 20, 0.01).cyl(0.07, 0.26, Vector3(0, 0, -0.05), "steel", Vector3(90, 0, 0), 12, 0.01)
			return
	var w := s.x + 0.14; var d := s.z + 0.14
	k.box(Vector3(w, 0.045, d), Vector3(0, low - 0.024, 0), "steel_dark", 0.008)
	for x: float in [-1.0, 1.0]:
		k.box(Vector3(0.07, 0.3, d * 0.9), Vector3(x * (w * 0.5 - 0.09), low - 0.19, 0), "rust", 0.008)
		for z: float in [-1.0, 1.0]: k.cyl(0.022, 0.03, Vector3(x * (w * 0.5 - 0.05), low + 0.008, z * (d * 0.5 - 0.05)), "brass", Vector3.ZERO, 6, 0.004)
	# the yellow survey tag somebody wired to it: the thing an eye finds first
	k.box(Vector3(0.015, 0.11, 0.08), Vector3(w * 0.5 + 0.012, low - 0.075, d * 0.22), "paint_yellow", 0.004)
	match item:
		"part_cells_lander":                                         # a battery tray on legs, its lead still on
			for x: float in [-1.0, 1.0]:
				k.box(Vector3(0.035, 0.11, d), Vector3(x * w * 0.5, low + 0.04, 0), "paint_orange", 0.008)
				for z: float in [-1.0, 1.0]: k.box(Vector3(0.05, 0.62, 0.05), Vector3(x * (w * 0.5 - 0.03), low - 0.34, z * (d * 0.5 - 0.03)), "paint_orange", 0.008)
			k.tube(PackedVector3Array([Vector3(0.1, 0.14, -0.12), Vector3(0.05, 0.3, -0.34), Vector3(0, -0.1, -0.55), Vector3(0, -0.6, -0.75)]), 0.018, "rubber", 8, 0.05)
		"part_pump_dive":                                            # its two hoses and a brass hand wheel
			k.tube(PackedVector3Array([Vector3(0.05, 0.23, 0), Vector3(0.12, 0.36, 0), Vector3(0.4, 0.18, 0.05), Vector3(0.46, low - 0.04, 0.1)]), 0.035, "rubber", 8, 0.04)
			k.ring(0.085, 0.014, Vector3(-0.04, 0.0, 0.21), "brass", Vector3(90, 0, 0), 16, 6)
		"part_motor_winch":                                          # the drum it drove, wire still on it
			k.box(Vector3(w, 0.06, 0.6), Vector3(0, low - 0.04, -d * 0.5 - 0.25), "steel_dark", 0.01)
			k.cyl(0.2, 0.34, Vector3(0, low + 0.2, -d * 0.5 - 0.22), "rust", Vector3(90, 0, 0), 16, 0.015)
			for z: float in [-0.18, 0.18]: k.cyl(0.29, 0.04, Vector3(0, low + 0.2, -d * 0.5 - 0.22 + z), "paint_yellow", Vector3(90, 0, 0), 18, 0.01)

## Somebody had it half out of her: three yellow legs over the open engine hatch, a chain hoist, the gearbox hanging in its slings. It
## shows over the rail from every side. The legs stand on the deck, which lists; the chain hangs straight.
func _sheerlegs(k: MeshKit) -> void:
	var e: Dictionary = pois.find(find_id) if pois else {"variant": 0}
	var here := transform.affine_inverse(); var hull := here * _trawler(e); var d := _deck(0.055, 1.7, 3.1, 0.8); var top := here.basis * Vector3(0, 1.25, 0)
	k.xf = hull
	for x: float in [-1.0, 1.0]: k.box(Vector3(0.07, 0.24, 0.96), Vector3(-9.8 + x * 0.47, d + 0.1, 0.7), "paint_dark", 0.015); k.box(Vector3(0.96, 0.24, 0.07), Vector3(-9.8, d + 0.1, 0.7 + x * 0.47), "paint_dark", 0.015)
	k.box(Vector3(0.9, 0.02, 0.9), Vector3(-9.8, d + 0.03, 0.7), "black", 0.0); k.box(Vector3(0.06, 0.95, 0.92), Vector3(-10.42, d + 0.42, 0.7), "rust", 0.012, Vector3(0, 0, 22))
	k.xf = Transform3D.IDENTITY
	for f: Vector3 in [Vector3(-10.7, d, -0.6), Vector3(-10.7, d, 2.0), Vector3(-8.95, d, 1.1)]:
		var foot := hull * f; var way := top - foot; var o := k.xf
		k.xf = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())), foot); k.cyl(0.05, way.length() + 0.12, Vector3(0, way.length() * 0.5, 0), "paint_yellow", Vector3.ZERO, 10, 0.008); k.cyl(0.11, 0.05, Vector3(0, 0.03, 0), "steel_dark", Vector3.ZERO, 10, 0.006); k.xf = o
	k.box(Vector3(0.2, 0.24, 0.16), top + Vector3(0, -0.2, 0), "paint_orange", 0.03).ring(0.09, 0.02, top + Vector3(0, -0.2, 0.1), "steel", Vector3(90, 0, 0), 14, 5)
	var hook := top + Vector3(0, -0.72, 0)
	k.cyl(0.014, 0.42, top + Vector3(0, -0.52, 0), "steel", Vector3.ZERO, 6, 0.0).ring(0.05, 0.013, hook, "steel", Vector3(90, 0, 0), 12, 5)
	k.tube(PackedVector3Array([top + Vector3(0.09, -0.25, 0.1), top + Vector3(0.12, -0.9, 0.12), top + Vector3(0.05, -1.25, 0.16)]), 0.008, "steel", 5, 0.0)                    # the hand chain
	k.box(Vector3(0.015, 0.13, 0.1), hook + Vector3(0.02, -0.12, 0.05), "paint_yellow", 0.004)

## Off its bolts and swung down: a length of chain holds it to where it was.
func loosen() -> void:
	if item == "part_motor_winch": return
	var k := MeshKit.new(); var up := transform.basis.inverse() * Vector3.UP
	for i in 5: k.ring(0.035, 0.009, up * (0.16 - i * 0.055), "steel", Vector3(90, 0, 0) if i % 2 else Vector3(90, 90, 0), 10, 5)
	var n := k.node(); n.visibility_range_end = 60.0; add_child(n)

# ---- use ---------------------------------------------------------------------------------------------------------------------
func interact_info(_player: Node) -> Dictionary:
	if gone: return {}
	var def := Registry.item(item)
	var lines: Array = [str(FITS.get(def.part, ""))]
	if bool(def.get("heavy", false)): lines.append("Heavy. It will need a lift bag, or a boat with a locker.")
	return {"title": str(def.name), "lines": lines, "actions": [{"action": "interact", "text": "Unbolt", "hold": HOLD}]}
func interact(player: Node, _action: String) -> void:
	if not gone and pois: pois.unbolt(item, player)
func scan_info() -> Dictionary:
	if gone: return {}
	var def := Registry.item(item)
	if pois: pois.discover(find_id)
	return {"id": "part:" + item, "title": str(def.name), "text": "%s %s %s" % [def.name + ".", str(FITS.get(def.part, "")), str(def.get("desc", ""))], "lines": [str(FITS.get(def.part, ""))]}

## The part is off: the fittings stay, nothing left to aim at.
func strip() -> void:
	gone = true; collision_layer = 0; _quiet()
	if _model: _model.visible = false
	set_process(false)

## The ratchet runs while the use key is held on it.
func _process(dt: float) -> void:
	_seen_in -= dt
	if _seen_in > 0.0: return
	_seen_in = 0.1
	var pl: Player = Game.player as Player if is_instance_valid(Game.player) else null
	var turning: bool = pl != null and pl.focus.get("node") == self and float(pl.focus.get("progress", 0.0)) > 0.0
	if turning and _loop == null: _loop = Sfx.attach_loop("unbolt", self)
	elif not turning: _quiet()
func _quiet() -> void:
	if _loop and is_instance_valid(_loop): _loop.queue_free()
	_loop = null

## Four nuts and bolts fall away.
func drop_bolts() -> void:
	if not is_inside_tree(): return
	var k := MeshKit.new(); k.cyl(0.022, 0.05, Vector3.ZERO, "brass", Vector3.ZERO, 6, 0.004).cyl(0.012, 0.09, Vector3(0, -0.04, 0), "steel", Vector3.ZERO, 8, 0.002)
	var m := k.mesh(); var s := PartArt.size(item)
	for i in 4:
		var b := MeshInstance3D.new(); b.mesh = m; get_parent().add_child(b)
		b.global_position = global_position + global_basis * Vector3(s.x * (0.5 if i % 2 else -0.5), -s.y * 0.45, s.z * (0.5 if i / 2 else -0.5))
		var to := b.global_position + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)); to.y = maxf(WorldGen.height(to.x, to.z), to.y - 1.6)
		var t := b.create_tween().set_parallel()
		t.tween_property(b, "global_position", to, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_property(b, "rotation", Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4)), 1.6)
		t.chain().tween_interval(6.0); t.chain().tween_callback(b.queue_free)
