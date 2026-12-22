class_name AssemblyView
extends Node3D
## An unfinished machine: angle-iron cage of the machine's size, fitted parts as real models, empty sockets as dim ghosts of the part that goes
## in, a seam that brightens under the welder. Two meshes plus one per socket (at most six), no light. DeviceNode calls refresh() on every change.
const GHOST := Color("e8a13a")
const TINT := {0: Color("58d07a"), 2: Color("e0503c")}         ## highlight states; anything else is the dim amber
var device: Device
var sockets: Array[MeshInstance3D] = []
var _seam: MeshInstance3D
var _shown: Array[String] = []                                  ## what each socket shows now, "" = ghost
var _lit := {}                                                  ## slot -> highlight state

func setup(d: Device) -> void:
	device = d; name = "Frame"
	var s: Vector3 = d.def.get("size", Vector3.ONE); var mid := Assembly.middle(d.def); var h := s * 0.5
	var w := clampf(s[s.min_axis_index()] * 0.09, 0.02, 0.07); var k := MeshKit.new()
	for ax in 3:
		var u := (ax + 1) % 3; var v := (ax + 2) % 3; var bar := Vector3.ONE * w; bar[ax] = s[ax]
		for a: float in [-1.0, 1.0]: for b: float in [-1.0, 1.0]:
			var at := Vector3.ZERO; at[u] = (h[u] - w * 0.5) * a; at[v] = (h[v] - w * 0.5) * b
			k.box(bar, mid + at, "hazard" if ax != 1 and at.y < 0.0 else "steel", w * 0.12)
	add_child(k.node())
	k = MeshKit.new(); var glow := Mats.glow(GHOST, 1.6)          # the seam runs round the middle of the casing
	for a: float in [-1.0, 1.0]:
		k.box(Vector3(s.x, w * 0.3, w * 0.3), mid + Vector3(0, 0, h.z * a), glow, 0.0).box(Vector3(w * 0.3, w * 0.3, s.z), mid + Vector3(h.x * a, 0, 0), glow, 0.0)
	_seam = k.node(false); add_child(_seam)
	var room := Assembly.slot_room(d.def); var types := Assembly.slots(d.def_id)
	for i in types.size():
		var m := MeshInstance3D.new(); m.transform = Assembly.slot_xform(d.def, i); m.set_meta(&"room", room); add_child(m); sockets.append(m); _shown.append("?")
	refresh()

## Cheap when nothing changed: the welder calls it every frame.
func refresh() -> void:
	var full := true
	for i in sockets.size():
		var id := device.fit[i]; full = full and id != ""
		if id == _shown[i]: continue
		_shown[i] = id; var m := sockets[i]; var show := id if id != "" else Assembly.standard(Assembly.slots(device.def_id)[i])
		m.mesh = PartArt.mesh(show); var big := PartArt.size(show); var f := minf(1.0, float(m.get_meta(&"room")) / big[big.max_axis_index()])
		m.basis = Assembly.slot_xform(device.def, i).basis.scaled(Vector3.ONE * f); _paint(i)
	_seam.visible = full; _seam.transparency = 0.6 * (1.0 - device.weld)

## state: -1 none, 0 this part fits here, 2 wrong part. Shown on empty sockets only.
func highlight(slot: int, state: int) -> void:
	if slot < 0 or slot >= sockets.size() or int(_lit.get(slot, -1)) == state: return
	_lit[slot] = state; _paint(slot)
func _paint(slot: int) -> void:
	var m := sockets[slot]; var ghost := _shown[slot] == ""
	m.material_override = _ghost(TINT.get(int(_lit.get(slot, -1)), GHOST), _lit.get(slot, -1) in TINT) if ghost else null
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if ghost else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

static var _mats := {}
static func _ghost(c: Color, strong: bool) -> StandardMaterial3D:
	var key := [c, strong]
	if not _mats.has(key):
		var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(c, 0.4 if strong else 0.2)
		m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = 0.9 if strong else 0.35; m.roughness = 0.9; _mats[key] = m
	return _mats[key]
