class_name PartHand
extends HeldTool
## A machine part carried in both hands. At a frame a click pushes it into its socket; at a finished machine a hold changes it for the one inside.
## Which socket, which machine and what comes next are worked out here and in Hands: the diver only has to be there.
const DeviceNode := preload("res://build/device_node.gd")
var _model: Node3D
var _hold := 0.0                              ## seconds into a swap
var _halfway := false
var _cool := 0.0
var _push := 0.0                              ## 1 .. 0 after a part left the hands
var _no := 0.0                                ## 1 .. 0 after a click with the wrong part
var _lit: Node3D                              ## the frame whose sockets this part has lit
var _lit_at := ""
var _gone := false                            ## the part has left, the model hides until there is another

func build() -> void:
	rest = Vector3(0.17, -0.165, -0.66); tilt = Vector3(10, -4, 0)      # clear of the hotbar below and of the frame ahead
	var m := ToolShapes.view; var size := PartArt.size(item_id); var f := 0.205 / size[size.max_axis_index()]
	if Registry.item(item_id).get("heavy", false): f *= 1.35
	_model = Node3D.new(); add_child(_model); var k := MeshKit.new(); k.xf = Transform3D(Basis.from_scale(Vector3.ONE * f), Vector3.ZERO); PartArt.build(k, item_id, m); add_model(k, _model)
	var half := minf(size.x * f * 0.5, 0.115); muzzle = Vector3.ZERO
	for side: float in [1.0, -1.0]:                       # a hand on either side, from below
		var h := MeshKit.new(); var n := Node3D.new(); n.position = Vector3(side * (half + 0.002), -size.y * f * 0.22, 0.03); n.rotation_degrees = Vector3(38, -10 * side, 66 * side); add_child(n)
		ToolShapes.open_hand(h, side, m, sleeve); add_model(h, n)

func equip() -> void: _hold = 0.0; _cool = 0.0; _gone = false; _model.visible = true
func stow() -> void: _hold = 0.0; _dark()
func _dark() -> void:
	if _lit and is_instance_valid(_lit): _lit.call("light", "")
	_lit = null; _lit_at = ""

func use(dt: float, primary: bool, _secondary: bool, just: bool, just2: bool) -> void:
	_cool = maxf(0.0, _cool - dt); var d := player.hands.bench; var n := DeviceNode.of(d) if d else null
	if _gone and _cool <= 0.0 and player.held().get("id", "") == item_id: _gone = false; _model.visible = true
	var sig := "%d %s %s" % [d.uid, d.fit, _no > 0.0] if d and not d.finished() else ""
	if n != _lit or sig != _lit_at:
		_dark()
		if n and sig != "": _lit = n; _lit_at = sig; n.call("light", item_id, _no > 0.0)
	if just2: player.drop_slot(player.held_slot, 1); return
	if not primary or d == null or player.hands.done or player.held().get("id", "") != item_id: _hold = 0.0; _halfway = false; return
	if not d.finished():
		if _cool > 0.0 or (n and n.rising) or not (just or player.hands.run): return
		if Assembly.slot_for(d, item_id) >= 0: _fit(d, n)
		elif just: _no = 1.0; _cool = 0.3; Sfx.play("ui_error")
		return
	if Assembly.swap_slot(d, item_id) < 0: return
	_hold += dt
	if _hold > Assembly.SWAP_TIME * 0.45 and not _halfway: _halfway = true; Sfx.play("part_out", d.world_pos())
	if _hold >= Assembly.SWAP_TIME: _swap(d, n)

func _fit(d: Device, n: Node3D) -> void:
	if n: n.fly_in(Assembly.slot_for(d, item_id), item_id, muzzle_world())
	Assembly.fit(d, item_id)
	_left(); player.hands.run = true
	if Assembly.slot_for(d, player.held().get("id", "")) < 0: player.hands.bring_for(d)      # the next part, or the welder, comes to hand
func _swap(d: Device, n: Node3D) -> void:
	var from := muzzle_world(); var i := Assembly.swap_slot(d, item_id); var old := Assembly.swap(d, item_id)
	_hold = 0.0; _halfway = false; player.hands.done = true
	if n: n.fly_out(i, old, from); n.fly_in(i, item_id, from)
	_left()
	if player.give(old) == 0: Events.toast.emit("%s fitted. The old one is in your pockets." % Registry.item_name(item_id), "good")
func _left() -> void:
	_gone = true; _model.visible = false; _push = 1.0; _cool = DeviceNode.SLIDE; player.hands.use_up()

func animate(dt: float) -> void:
	_push = maxf(0.0, _push - dt / 0.35); _no = maxf(0.0, _no - dt / 0.4)
	position.z -= 0.16 * sin(_push * PI); position.x += sin(_no * 25.0) * 0.012 * _no
	if _hold > 0.0: position += Vector3(sin(_hold * 40.0) * 0.002, 0.0, -0.10 * smoothstep(0.0, 0.5, _hold))
func share() -> float: return clampf(_hold / Assembly.SWAP_TIME, 0.0, 1.0)
func info() -> Dictionary:
	var at := player.hands.bench != null and (not player.hands.bench.finished() or Assembly.swap_slot(player.hands.bench, item_id) >= 0)
	if player.hands.bench == null:                        # a frame that wants it, a little too far off
		var d := ToolAim.device_of(player.interactor.hit.get("collider"))
		if d and not d.finished() and Assembly.slot_for(d, item_id) >= 0: return {"title": d.display_name(), "lines": ["Go closer to fit the %s." % Fmt.low(Registry.item_name(item_id))], "actions": [], "progress": 0.0}
	return {"title": "", "lines": [], "actions": [] if at else [act("secondary", "Drop one")], "progress": share()}
