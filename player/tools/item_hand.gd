class_name ItemHand
extends HeldTool
## Any item without a tool of its own: held up in the fist. Food, medicine and gear are used with the trigger.

const SCALE := {"bottle_small": 0.48, "bottle_twin": 0.46, "rebreather": 0.55, "fins": 0.55, "suit_thermal": 0.55, "suit_hard": 0.55, "pipe": 0.62, "steel_plate": 0.62, "titanium_plate": 0.62, "composite": 0.62, "kelp_fiber": 0.6, "data_tape": 0.62, "rov": 0.5}
var _hold := 0.0
var _verb := ""
var _time := 0.7
var _wait := false

func build() -> void:
	rest = Vector3(0.195, -0.215, -0.400); tilt = Vector3(-4, -12, -8)
	var def := Registry.item(item_id); var cat: String = def.get("cat", "")
	match cat:
		"food": _verb = "Drink" if float(def.get("food", 0.0)) <= 0.0 else "Eat"; _time = 0.8
		"medical": _verb = "Use"; _time = 1.2 if item_id == "medkit" else 0.4
		"gas", "gear": if player.suit.slot_for(item_id) != "": _verb = "Fit to suit"; _time = 0.6
	if item_id == "soda_lime": _verb = "Load the rebreather"; _time = 0.8
	var m := ToolShapes.view; var k := MeshKit.new(); ToolShapes.fist(k, Transform3D(Basis.from_euler(Vector3(0.1, 0.25, 0.0)), Vector3(0.0, -0.030, 0.012)), 1.0, m, sleeve, false, 0.022, Vector3(0.20, -0.52, 0.82)); add_model(k)
	var h := Node3D.new(); h.position = Vector3(-0.012, 0.045, -0.028); h.rotation_degrees = Vector3(18, 28, 6); h.scale = Vector3.ONE * float(SCALE.get(item_id, 0.72)); add_child(h)
	var i := MeshKit.new(); ItemModel.build(i, item_id, m); add_model(i, h)

func use(dt: float, primary: bool, _secondary: bool, _just: bool, just2: bool) -> void:
	if just2: player.drop_slot(player.held_slot, 1); return
	if not primary: _hold = 0.0; _wait = false; return
	if _verb == "" or _wait: return
	_hold += dt
	if _hold >= _time: _hold = 0.0; _wait = true; player.use_slot(player.held_slot)

func animate(_dt: float) -> void:
	var t := smoothstep(0.0, 0.5, _hold / _time); position += Vector3(-0.11, 0.06, 0.09) * t; rotation.x += 0.5 * t
func stow() -> void: _hold = 0.0
func info() -> Dictionary:
	var acts: Array = [] if _verb == "" else [act("primary", _verb)]
	acts.append(act("secondary", "Drop one")); return {"title": "", "lines": [], "actions": acts, "progress": clampf(_hold / _time, 0.0, 1.0)}
