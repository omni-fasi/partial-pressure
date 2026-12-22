class_name ChemLight
extends RigidBody3D
## A snapped light stick: glows green or amber for ten game minutes and sticks where it lands. The stick itself always glows;
## real light comes from GearWorld's small pool of lamps, which go to the sticks nearest the camera.

const LIFE := 600.0
const LITTER := 120.0                         ## a dead stick lies about this long before it is gone
const COLORS: Array[Color] = [Color(0.42, 1.0, 0.40), Color(1.0, 0.62, 0.16)]
const GROUND_MASK := Defs.L_TERRAIN | Defs.L_STRUCTURE | Defs.L_DEVICE | Defs.L_RESOURCE

var tint := 0                                 ## index into COLORS
var born := 0.0                               ## Sim.time when snapped
var stuck := false
var _glow: StandardMaterial3D
var _check := 0.0
var _ground_in := 0.0
var _shown := -1.0

## A fresh stick at `at`, already lit, flying with `vel`. Goes into GearWorld (or `parent` when given).
static func throw(at: Vector3, vel: Vector3, colour: int, parent: Node = null) -> ChemLight:
	var s := ChemLight.new(); s.tint = clampi(colour, 0, COLORS.size() - 1); s.born = Sim.time
	var home: Node = parent if parent else GearWorld.it
	if home == null: return null
	home.add_child(s); s.global_position = at; s.linear_velocity = vel
	s.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	return s

static func shell(k: MeshKit, m: Callable, glow: Material) -> void:
	k.capsule(0.0095, 0.150, Vector3.ZERO, glow, Vector3.ZERO, 12)
	k.cyl(0.0115, 0.026, Vector3(0, -0.070, 0), m.call("black"), Vector3.ZERO, 12, 0.003).ring(0.0075, 0.0022, Vector3(0, -0.090, 0), m.call("black"), Vector3(90, 0, 0), 10, 5)
	k.cyl(0.0102, 0.010, Vector3(0, 0.066, 0), m.call("black"), Vector3.ZERO, 12, 0.002)

func _ready() -> void:
	add_to_group("chem_lights"); collision_layer = Defs.L_ITEM; collision_mask = GROUND_MASK
	mass = 0.1; gravity_scale = 0.22; linear_damp = 1.4; angular_damp = 2.5; continuous_cd = true
	contact_monitor = true; max_contacts_reported = 1; body_entered.connect(_landed)
	var c := CollisionShape3D.new(); var sh := CapsuleShape3D.new(); sh.radius = 0.012; sh.height = 0.16; c.shape = sh; add_child(c)
	var col := COLORS[tint]
	_glow = StandardMaterial3D.new(); _glow.albedo_color = Color(col.r * 0.5, col.g * 0.5, col.b * 0.5, 0.9); _glow.emission_enabled = true; _glow.emission = col
	_glow.roughness = 0.2; _glow.emission_energy_multiplier = 4.0
	var k := MeshKit.new(); shell(k, ToolShapes.world, _glow); var n := k.node(false); add_child(n)
	if stuck: freeze = true
	_refresh()

func _enter_tree() -> void:
	if GearWorld.it and not GearWorld.it.sticks.has(self): GearWorld.it.sticks.append(self)
func _exit_tree() -> void:
	if GearWorld.it: GearWorld.it.sticks.erase(self)

func left() -> float: return LIFE - (Sim.time - born)
func lit() -> bool: return left() > 0.0
func light_color() -> Color: return COLORS[tint]
## 0..1: chemical light starts bright, sags slowly, and dies over the last minute.
func brightness() -> float:
	var l := left()
	if l <= 0.0: return 0.0
	return (0.65 + 0.35 * l / LIFE) * clampf(l / 60.0, 0.0, 1.0)

func _landed(_body: Node) -> void:
	if stuck: return
	stuck = true; linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO; set_deferred("freeze", true)

func _physics_process(dt: float) -> void:
	if stuck: set_physics_process(false); return
	_ground_in -= dt
	if _ground_in > 0.0: return
	_ground_in = 0.1
	# far from the diver the terrain has no collision yet: never sink through the sand
	var caves := Game.sys("caves")
	if caves and caves.has_method("inside") and caves.inside(global_position): return
	var g := WorldGen.height(global_position.x, global_position.z) + 0.012
	if global_position.y < g: global_position.y = g; _landed(null)

func _process(dt: float) -> void:
	_check -= dt
	if _check > 0.0: return
	_check = 0.5
	if left() < -LITTER: queue_free(); return
	_refresh()

func _refresh() -> void:
	var b := brightness()
	if absf(b - _shown) < 0.01: return
	_shown = b; _glow.emission_energy_multiplier = 0.1 + 2.4 * b if b > 0.0 else 0.0

func interact_info(_p: Node) -> Dictionary:
	return {"title": "Light stick", "lines": ["%d minutes left" % ceili(left() / 60.0) if lit() else "Spent"], "actions": [{"action": "interact", "text": "Pick it up"}]}
func interact(_p: Node, action: String) -> void:
	if action == "interact": Sfx.play("pickup", global_position); queue_free()

func to_data() -> Dictionary: return {"pos": global_position, "tint": tint, "left": left(), "stuck": stuck}
static func from_data(d: Dictionary, parent: Node) -> ChemLight:
	var s := ChemLight.new(); s.tint = int(d.get("tint", 0)); s.born = Sim.time - (LIFE - float(d.get("left", LIFE))); s.stuck = bool(d.get("stuck", true))
	parent.add_child(s); s.global_position = d.get("pos", Vector3.ZERO)
	return s
