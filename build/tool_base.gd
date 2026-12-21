extends RefCounted
## One job of the builder (plates, machines, lines, removal). The builder feeds it the aim and the buttons every physics tick.
const Kit := preload("res://build/panel_kit.gd")
const Art := preload("res://build/panel_art.gd")
const LineArt := preload("res://build/line_art.gd")
const DeviceNode := preload("res://build/device_node.gd")
const NO := StructureView.NO_KEY
enum { OK, WARN, BAD }

var b: Node3D                                    ## the builder
var id := ""
var tier := 0

func start() -> void: pass
func stop() -> void: pass                        ## remove everything drawn
func tick(_aim: Dictionary, _in: Dictionary, _dt: float) -> void: pass
func back() -> bool: return false                ## right mouse button; false = nothing to undo, put the part away

## Buttons as short lines for the HUD.
static func key(action: String, text: String) -> String: return "%s  %s" % [InputActions.key_name(action), text]

## What is on one side of a plate: {comp, p (kPa at that height), wet, name}.
static func side_of(s: Structure, k: Vector4i, cell: Vector3i) -> Dictionary:
	var at := Structure.face_center(k); var c: Compartment = s.cell_comp.get(cell)
	if c == null: return {"comp": null, "p": s.sea_pressure_local(at), "wet": s.to_world(at).y < 0.0, "name": "the sea"}
	return {"comp": c, "p": c.pressure_at(at.y), "wet": c.flooded() or c.is_wet_at(at.y - (1.1 if k.w != 1 else -0.05 if cell.y > k.y else 0.05)), "name": c.name}

## Text when opening this face for good would let water or gas through; "" when nothing would happen.
static func flood_risk(s: Structure, k: Vector4i, downward_ok := false) -> String:
	var p: Panel3 = s.panels.get(k)
	if p == null or not p.seals() or p.open_area() > 0.5: return ""
	var c := Structure.face_cells(k); var x := side_of(s, k, c[0]); var y := side_of(s, k, c[1])
	if x.comp == y.comp: return ""
	if x.wet == y.wet: return "" if x.wet or absf(x.p - y.p) < 8.0 else "Pressure differs by %s." % Fmt.bar(absf(x.p - y.p))
	var dry := y if x.wet else x; var wet := x if x.wet else y
	if downward_ok and x.wet and dry.p > wet.p - 3.0: return ""       # open floor, the air in the room holds the water down
	if dry.p < wet.p - 3.0: return "%s is at %s, %s at %s. It will flood." % [_cap(dry.name), Fmt.bar(dry.p), wet.name, Fmt.bar(wet.p)]
	return "It holds the water out of %s." % dry.name
static func _cap(t: String) -> String: return t.left(1).to_upper() + t.substr(1)

## Machines that sit on this plate (on either side).
static func riders(s: Structure, k: Vector4i) -> Array[Device]:
	var out: Array[Device] = []; var c := Structure.face_center(k)
	for d: Device in s.devices.values():
		var q := d.xform.origin - c
		if absf(q[k.w]) > 0.2 or absf(q[(k.w + 1) % 3]) > 1.26 or absf(q[(k.w + 2) % 3]) > 1.26: continue
		var out_dir := d.xform.basis.z if d.def.get("mount", "floor") == "wall" else (-d.xform.basis.y if d.def.get("mount", "floor") == "ceiling" else d.xform.basis.y)
		if absf(out_dir[k.w]) > 0.7: out.append(d)
	return out
