class_name Hands
extends Node3D
## The view model: shows whatever the held slot contains, feeds it input, and adds lag, bob and recoil around it.
## Everything here renders on its own light layer so the helmet lamp does not burn it out.

const LAYER := 2
const TOOLS := {
	"builder": "res://player/tools/builder_tool.gd", "cutter": "res://player/tools/cutter_tool.gd", "cutter_mk2": "res://player/tools/cutter_tool.gd",
	"welder": "res://player/tools/welder_tool.gd", "scanner": "res://player/tools/scanner_tool.gd", "speargun": "res://player/tools/speargun_tool.gd",
	"flare": "res://player/tools/flare_tool.gd", "scooter": "res://player/tools/scooter_tool.gd", "": "res://player/tools/free_hands.gd",
	"scooter_mk2": "res://player/tools/scooter_tool.gd", "reel": "res://player/tools/reel_tool.gd", "chem_light": "res://player/tools/chem_light_tool.gd",
	"marker_buoy": "res://player/tools/buoy_tool.gd", "pinger": "res://player/tools/pinger_tool.gd", "detector": "res://player/tools/detector_tool.gd",
	"lift_bag": "res://player/tools/lift_bag_tool.gd",
}
const DeviceNode := preload("res://build/device_node.gd")
const CHARGE_W := 1500.0                     ## scooter charging from base batteries, per scooter
const SLEEVES := {"suit_thermal": "tint:insulation:b04a30:2.2", "suit_hard": "paint_yellow"}

var player: Player
var tool: HeldTool
var _id := "-"
var _cache := {}
var _up := 0.0                               ## 0 stowed .. 1 raised
var _next := ""
var _lag := Vector2.ZERO
var _last := Vector2.ZERO
var _nudge := 0.0
var _pull := 0.0
var _pull_len := 1.0
var _push := 0.0
var _bob := Vector2.ZERO
var _fill: OmniLight3D
var _info_in := 0.0
var _sleeve := ""
var _charge_in := 0.0
var bench: Device                            ## the frame or machine the hands are at, within reach; null for tools that have no use for it
var run := false                             ## the button is still down from fitting a part: the next one goes in too
var done := false                            ## the button is still down from a finished job: nothing more until it is let go
var finds: GearWorld                         ## lines, light sticks and buoys the gear leaves in the sea

func _ready() -> void:
	_fill = OmniLight3D.new(); _fill.light_cull_mask = LAYER; _fill.position = Vector3(0.05, 0.30, 0.10); _fill.omni_range = 1.6; _fill.light_energy = 0.10; _fill.light_color = Color(0.82, 0.93, 1.0); _fill.shadow_enabled = false; _fill.light_specular = 0.4; _fill.light_volumetric_fog_energy = 0.0
	add_child(_fill)
	if player and player.is_inside_tree(): finds = GearWorld.ensure(player)

func set_fill(on: bool) -> void: _fill.light_energy = 0.55 if on else 0.10

## Call whenever the held slot may have changed.
func refresh() -> void:
	if player == null or not is_inside_tree(): return
	var want: String = "-" if player.dead or player.mode == Player.Mode.HELM else str(player.held().get("id", ""))
	var s: String = SLEEVES.get(player.suit.gear.body.get("id", ""), ToolShapes.CLOTH)
	if s != _sleeve:                                          # different suit: rebuild gloves as they come up again
		_sleeve = s
		for k in _cache: if _cache[k] != tool: _cache[k].queue_free()
		var keep := tool; _cache = {}
		if keep: _cache["old"] = keep; _id = "?"
	_next = want

func _swap() -> void:
	if tool: tool.stow(); tool.visible = false
	if _cache.has("old"): _cache["old"].queue_free(); _cache.erase("old")
	tool = null; _id = _next; player.tool_info = {}
	if _id == "-": return
	if not _cache.has(_id):
		var path: String = TOOLS.get(_id, "res://player/tools/part_hand.gd" if Assembly.part_type(_id) != "" else "res://player/tools/item_hand.gd")
		var t: HeldTool = load(path).new(); t.player = player; t.item_id = _id; t.sleeve = _sleeve
		if _id == "cutter_mk2": t.mk2 = true
		add_child(t); t.build(); _cache[_id] = t
		if _cache.size() > 14:                                # forget items not held for a while
			for k in _cache.keys():
				if k != _id and not TOOLS.has(k): _cache[k].queue_free(); _cache.erase(k); break
	tool = _cache[_id]; tool.visible = true; tool.equip(); _pose(0.0)

## Physics tick, after movement and aiming.
func tick(dt: float) -> void:
	if _next != _id:
		_up = move_toward(_up, 0.0, dt * 7.0)
		if _up <= 0.0: _swap()
	else: _up = move_toward(_up, 1.0, dt * 5.0)
	if not player.pressed("primary"): run = false; done = false
	var was := bench; bench = null
	if tool == null: return
	var ok := player.can_act() and _next == _id and _up > 0.6 and player.physio.conscious()
	var second := ok and player.just_pressed("secondary")
	if tool is PartHand or tool is ToolWelder or tool is FreeHands:
		_find_bench(ok, was)
		if second and take_out(bench): second = false
	tool.use(dt, ok and player.pressed("primary"), ok and player.pressed("secondary"), ok and player.just_pressed("primary"), second)
	_info_in -= dt
	if _info_in <= 0.0:
		_info_in = 0.1; player.tool_info = tool.info() if ok and tool else {}
		_line_prompt(ok)
	if tool and tool.has_method("share") and not player.tool_info.is_empty(): player.tool_info["progress"] = tool.call("share")      # smooth, the rest ten times a second
	_charge_in -= dt
	if _charge_in <= 0.0: _charge_in = 1.0; charge_scooters(1.0)

# ------------------------------------------------------------------------------------------------- putting machines together
## The crosshair need not be on the frame, near it will do. Then the prompt and the use key are handled here, the interactor saw nothing.
var _near_info := {}
func _find_bench(ok: bool, was: Device) -> void:
	bench = ToolAim.machine(player, Interactor.REACH)
	if bench == null and ok and player.pressed("primary") and ToolAim.still_at(player, was, Interactor.REACH + 1.0): bench = was
	if bench == null or player.interactor.target != null: _near_info = {}; return
	var n := DeviceNode.of(bench)
	if n == null: return
	if _near_info.is_empty() or _info_in <= 0.02: _near_info = _prompt(n)
	player.focus = _near_info
	if ok and player.just_pressed("interact"): nudge(); n.call("interact", player, "interact"); _near_info = {}
func _prompt(n: Node3D) -> Dictionary:
	var i: Dictionary = n.call("interact_info", player); var acts: Array = []
	for a: Dictionary in i.get("actions", []): var e := Interactor._action(a.action, a.text); e["hold"] = float(a.get("hold", 0.0)); acts.append(e)
	return {"title": i.get("title", ""), "lines": i.get("lines", []), "actions": acts, "hold": 0.0, "progress": 0.0, "node": n}

## What a frame wants next and the pockets hold: a part, the best of its kind, or the welder once all are in. "" if there is none.
func next_for(d: Device) -> String:
	if d == null or d.finished(): return ""
	var want := Assembly.missing(d)
	if want.is_empty(): return "welder" if Game.creative or player.inventory.count("welder") > 0 else ""
	for t in want:
		var best := ""
		for s: Dictionary in player.inventory.slots:
			if not s.is_empty() and Assembly.part_type(s.id) == t and (best == "" or _worth(d, s.id) > _worth(d, best)): best = s.id
		if best != "": return best
	return Assembly.standard(want[0]) if Game.creative else ""
## A part from a wreck comes first where it does something, and last where it would be wasted.
func _worth(d: Device, id: String) -> float:
	return 0.0 if not Assembly.is_salvage(id) else (Assembly.quality(id) if DeviceNode.helps(d.def_id, id) else -1.0)
func bring_for(d: Device) -> bool:
	var id := next_for(d)
	return id != "" and bring(id)
## Puts an item from the pockets in hand. From beyond the hotbar it comes to the free hand, a free slot, or changes places with what is held.
func bring(id: String) -> bool:
	var inv := player.inventory
	if Game.creative and inv.count(id) == 0: inv.add(id, 1)
	if player.held().get("id", "") == id: return true
	for i in inv.slots.size():
		if inv.slots[i].get("id", "") != id: continue
		var to := i
		if i >= Player.HOTBAR:
			to = player.held_slot
			if not inv.slots[to].is_empty(): for k in Player.HOTBAR: if inv.slots[k].is_empty(): to = k; break
			inv.move(i, inv, to)
		player.select_slot(to); return player.held_slot == to
	return false
## One item less in the hand.
func use_up() -> void:
	var s := player.held()
	if s.is_empty(): return
	s.count -= 1
	if s.count <= 0: player.inventory.slots[player.held_slot] = {}
	player.inventory.changed.emit()
## Takes the last part out of a frame. False when there is nothing to take, so that the button may mean something else.
func take_out(d: Device) -> bool:
	if d == null or d.finished(): return false
	var n := DeviceNode.of(d); var slot := DeviceNode.last_slot(d)
	if slot < 0 or (n and n.rising): return false
	var was := Assembly.take(d, slot)
	if was == "": return false
	if n: n.fly_out(slot, was, player.eye_pos() + player.look_dir() * 0.5 - player.up_direction * 0.3)
	Sfx.play("part_out", d.world_pos()); nudge(); player.give(was)
	return true

## Beside a guide line with nothing usable in the crosshair: say that the use keys follow it.
func _line_prompt(ok: bool) -> void:
	if not ok or finds == null or not is_instance_valid(finds): return
	var extra := finds.prompt()
	if extra.is_empty(): return
	var t: Dictionary = player.tool_info.duplicate() if not player.tool_info.is_empty() else {"title": "", "lines": [], "actions": [], "progress": 0.0}
	var acts: Array = (t.get("actions", []) as Array).duplicate(); acts.append_array(extra); t["actions"] = acts
	player.tool_info = t

## Scooters in the pockets charge from the batteries of the base or boat the diver is in. Real energy: the batteries run down.
func charge_scooters(dt: float) -> void:
	var s: Structure = player.aboard if player.aboard else (player.medium.structure if player.medium else null)
	if s == null: return
	for slot: Dictionary in player.inventory.slots:
		var id := str(slot.get("id", ""))
		if not SeaScooter.CAPACITY.has(id): continue
		var want := minf(CHARGE_W * dt, SeaScooter.capacity(id) - SeaScooter.charge_of(slot))
		if want <= 1.0: continue
		for d: Device in s.devices.values():
			if want <= 1.0: break
			if not d.has_method("battery_stored") or float(d.call("battery_stored")) < 1.0: continue
			var j := minf(want, float(d.call("battery_max_out", dt)) * dt)
			if j <= 0.0: continue
			d.call("battery_apply", -j); SeaScooter.set_charge(slot, SeaScooter.charge_of(slot) + j); want -= j

## Every frame.
func animate(dt: float) -> void:
	if tool == null: return
	var look := Vector2(player.rotation.y, player._pitch); var d := Vector2(wrapf(look.x - _last.x, -PI, PI), look.y - _last.y); _last = look
	_lag = (_lag + d * 0.55).limit_length(0.10) * exp(-9.0 * dt)
	var v := player.velocity.length(); var want := Vector2.ZERO
	if player.mode == Player.Mode.WALK and player.is_on_floor(): want = Vector2(cos(player._bob) * 0.007, -absf(sin(player._bob)) * 0.010) * clampf(v / 4.0, 0.0, 1.0)
	elif player.swimming: want = Vector2(sin(player._cam_t * 0.9) * 0.004, sin(player._cam_t * 1.3) * 0.006)
	_bob = _bob.lerp(want * player.motion_scale, 1.0 - exp(-14.0 * dt))
	_nudge = maxf(0.0, _nudge - dt * 4.5); _pull = maxf(0.0, _pull - dt / _pull_len)
	var wall := 0.0 if player.interactor.distance > 0.75 else (0.75 - player.interactor.distance) / 0.75
	_push = lerpf(_push, wall, 1.0 - exp(-10.0 * dt))
	_pose(dt)

func _pose(dt: float) -> void:
	var e := 1.0 - pow(1.0 - _up, 3.0); var down := 1.0 - e + sin(_pull * PI) * 0.9; var hand := not (tool is FreeHands)
	tool.position = tool.rest + Vector3(_lag.x * 0.35 + _bob.x, -_lag.y * 0.25 + _bob.y, 0.0)
	tool.rotation = tool.tilt * (PI / 180.0) + Vector3(-_lag.y * 0.8, _lag.x * 0.9, _lag.x * 0.5)
	if hand:
		tool.position += Vector3(0.02, -0.34, 0.10) * down + Vector3(0, -0.02, 0.09) * _push + Vector3(-0.02, 0.01, -0.05) * sin(_nudge * PI)
		tool.rotation += Vector3(-0.9, 0.0, 0.0) * down * 0.6 + Vector3(0.22, 0, 0) * _push
	tool.animate(dt)

func nudge() -> void: _nudge = 1.0
func pull_up(duration: float) -> void: _pull = 1.0; _pull_len = duration
func effort() -> float: return tool.effort if tool else 0.0
func loudness() -> float: return tool.loud if tool else 0.0
func scooter_active() -> bool: return tool is SeaScooter and (tool as SeaScooter).running
