class_name MarkerBuoy
extends StaticBody3D
## A marker buoy set on the bottom: a rubber-coated weight, a short line and an orange float with an amber lamp that blinks every
## two seconds. GearWorld lists it for the compass and the map. Take it back with the use key, rename it with the other.

const RISE := 1.7                             ## weight to float
const PERIOD := 2.0
const LIGHT_RANGE := 70.0                     ## beyond this its lamp lights nothing anyone could see

var uid := 0
var title := ""
var _lamp: StandardMaterial3D
var _light: OmniLight3D
var _t := 0.0
var _on := false
var _near_in := 0.0
var _near := true

static func shell(k: MeshKit, m: Callable, lamp: Material, rise: float) -> void:
	k.box(Vector3(0.20, 0.10, 0.20), Vector3(0, 0.05, 0), m.call("rubber"), 0.03).ring(0.026, 0.006, Vector3(0, 0.115, 0), m.call("brass"), Vector3(90, 0, 0), 12, 6)
	k.tube(PackedVector3Array([Vector3(0, 0.12, 0), Vector3(0.01, rise * 0.5, 0.008), Vector3(0, rise - 0.15, 0)]), 0.0045, m.call("tint:rubber:c9c2ad"), 5, 0.0)
	k.capsule(0.15, 0.36, Vector3(0, rise, 0), m.call("paint_orange"), Vector3.ZERO, 18).cyl(0.1515, 0.05, Vector3(0, rise + 0.02, 0), m.call("paint_white"), Vector3.ZERO, 18, 0.0)
	k.cyl(0.02, 0.04, Vector3(0, rise - 0.185, 0), m.call("brass"), Vector3.ZERO, 10, 0.004)
	k.cyl(0.018, 0.12, Vector3(0, rise + 0.22, 0), m.call("paint_dark"), Vector3.ZERO, 10, 0.004).cyl(0.034, 0.03, Vector3(0, rise + 0.29, 0), m.call("black"), Vector3.ZERO, 14, 0.006)
	k.cyl(0.028, 0.05, Vector3(0, rise + 0.33, 0), lamp, Vector3.ZERO, 14, 0.01).cyl(0.034, 0.014, Vector3(0, rise + 0.362, 0), m.call("black"), Vector3.ZERO, 14, 0.004)

func _ready() -> void:
	add_to_group("marker_buoys"); collision_layer = Defs.L_DEVICE; collision_mask = 0
	for e: Array in [[Vector3(0.2, 0.12, 0.2), Vector3(0, 0.06, 0)], [Vector3(0.32, 0.42, 0.32), Vector3(0, RISE + 0.05, 0)]]:
		var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = e[0]; c.shape = b; c.position = e[1]; add_child(c)
	_lamp = Mats.glow(Color(1.0, 0.62, 0.18), 0.3).duplicate()
	var k := MeshKit.new(); shell(k, ToolShapes.world, _lamp, RISE); add_child(k.node(false))
	_light = OmniLight3D.new(); _light.position = Vector3(0, RISE + 0.36, 0); _light.light_color = Color(1.0, 0.64, 0.24); _light.omni_range = 6.0; _light.light_energy = 0.0
	_light.shadow_enabled = false; _light.light_volumetric_fog_energy = 0.8; _light.visible = false; add_child(_light)
	_t = fposmod(uid * 0.73, PERIOD)                          # neighbours do not blink together

func _enter_tree() -> void:
	if GearWorld.it: GearWorld.it.add_buoy(self)
func _exit_tree() -> void:
	if GearWorld.it: GearWorld.it.forget_buoy(self)

func _process(dt: float) -> void:
	_t += dt; _near_in -= dt
	if _near_in <= 0.0:
		_near_in = 0.5; var cam := get_viewport().get_camera_3d()
		_near = cam == null or cam.global_position.distance_to(global_position) < LIGHT_RANGE
	var on := fposmod(_t, PERIOD) < 0.2
	if on == _on: return
	_on = on; _lamp.emission_energy_multiplier = 9.0 if on else 0.3
	_light.visible = on and _near; _light.light_energy = 2.2 if on else 0.0

## Top of the float, where the lamp is: what the compass points at.
func top() -> Vector3: return global_position + Vector3(0, RISE + 0.35, 0)

func rename(t: String) -> void:
	var s := t.strip_edges().left(20)
	if s == "" or s == title: return
	title = s
	if GearWorld.it: GearWorld.it.mark(self)

func interact_info(_p: Node) -> Dictionary:
	return {"title": title, "lines": ["Marker buoy. On the compass and the map while it stands."], "actions": [{"action": "interact", "text": "Take it back"}, {"action": "alt_interact", "text": "Rename"}]}
func interact(p: Node, action: String) -> void:
	if action == "interact":
		if p.has_method("give"): p.give("marker_buoy", 1)
		Sfx.play("pickup", global_position); queue_free()
	elif action == "alt_interact": GearNameBox.ask(title, rename)
func scan_info() -> Dictionary: return {"id": "marker_buoy", "title": title, "lines": ["Marker buoy", "Blinks every two seconds."]}

func to_data() -> Dictionary: return {"uid": uid, "name": title, "pos": global_position}
static func place(parent: Node, at: Vector3, id: int, name_: String) -> MarkerBuoy:
	var b := MarkerBuoy.new(); b.uid = id; b.title = name_; b.name = "Buoy%d" % id
	parent.add_child(b); b.global_position = at
	if GearWorld.it: GearWorld.it.mark(b)
	return b
