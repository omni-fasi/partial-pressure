class_name Interactor
extends Node
## Finds what the crosshair is on, fills `player.focus` for the HUD and passes the use keys on.
## Something is usable when it, or a parent, has interact_info(player) and interact(player, action); see docs/CONTRACT.md.

const REACH := 3.0
const TOOL_REACH := 5.0
const MASK := Defs.L_TERRAIN | Defs.L_STRUCTURE | Defs.L_DEVICE | Defs.L_ITEM | Defs.L_CREATURE | Defs.L_RESOURCE
const ASSIST_MASK := Defs.L_ITEM | Defs.L_CREATURE | Defs.L_RESOURCE | Defs.L_DEVICE
const ASSIST_RADIUS := 0.16                 ## small loose things do not need a pixel-perfect aim
const INFO_EVERY := 0.1

var player: Player
var hit := {}                               ## intersect_ray result within TOOL_REACH, {} = nothing. Tools read this
var distance := INF                         ## metres to `hit`
var target: Node                            ## node the prompt belongs to

var _info_in := 0.0
var _hold := 0.0
var _hold_action := ""
var _wait_release := ""
var _assist: SphereShape3D
var _skip: Array[RID] = []

func _ready() -> void:
	_assist = SphereShape3D.new(); _assist.radius = ASSIST_RADIUS
	_skip = [player.get_rid()]

func tick(dt: float) -> void:
	if player.dead or player.mode == Player.Mode.LEDGE:
		_clear(); hit = {}; distance = INF; return
	if player.mode == Player.Mode.HELM:                      # the helm's own HUD says how to get up
		_clear(); hit = {}; distance = INF; return
	var from := player.eye_pos(); var dir := player.look_dir()
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * TOOL_REACH, MASK, _skip)
	hit = space.intersect_ray(q)
	distance = from.distance_to(hit.position) if not hit.is_empty() else INF
	var found: Node = null
	if distance <= REACH: found = usable(hit.collider)
	if found == null: found = _near_miss(space, from, dir)
	if found != target:
		target = found; _info_in = 0.0; _hold = 0.0; _hold_action = ""
	if target == null: _clear(); return
	_info_in -= dt
	if _info_in <= 0.0 or player.focus.is_empty(): _info_in = INFO_EVERY; _read_info()
	if not player.focus.is_empty(): _keys(dt)

## First node from `n` upwards that can be used.
static func usable(n: Variant) -> Node:
	var k := n as Node
	while k:
		if k.has_method("interact_info"): return k
		k = k.get_parent()
	return null

## Nothing usable dead ahead: sweep a small ball for loose items and creatures.
## The ball stops a radius short of whatever the ray hit, so it never reaches through a hull plate to the machine behind it.
func _near_miss(space: PhysicsDirectSpaceState3D, from: Vector3, dir: Vector3) -> Node:
	var reach := minf(REACH, distance - ASSIST_RADIUS)
	if reach <= 0.4: return null
	var s := PhysicsShapeQueryParameters3D.new(); s.shape = _assist; s.collision_mask = ASSIST_MASK; s.exclude = _skip
	s.transform = Transform3D(Basis.IDENTITY, from + dir * 0.35); s.motion = dir * maxf(reach - 0.35, 0.0)
	var f := space.cast_motion(s)
	if f[1] >= 1.0: return null
	s.transform.origin += s.motion * f[1] + dir * 0.02; s.motion = Vector3.ZERO
	for r in space.intersect_shape(s, 4):
		var n := usable(r.collider)
		if n: return n
	return null

func _read_info() -> void:
	var info: Variant = target.call("interact_info", player)
	if not (info is Dictionary) or (info as Dictionary).is_empty(): player.focus = {}; return
	var d: Dictionary = info
	var acts: Array = []
	for a: Dictionary in d.get("actions", []):
		if a.get("text", "") == "": continue
		var e := _action(a.get("action", "interact"), a.text)
		e.hold = float(a.get("hold", d.get("hold", 0.0) if e.action == "interact" else 0.0)); acts.append(e)
	player.focus = {"title": d.get("title", ""), "lines": d.get("lines", []), "actions": acts, "hold": float(d.get("hold", 0.0)),
		"progress": player.focus.get("progress", 0.0) if _hold > 0.0 else 0.0, "node": target}
	for k in d:                                              # extra keys (warn, bar...) go through to the HUD
		if not player.focus.has(k): player.focus[k] = d[k]

static func _action(action: String, text: String) -> Dictionary: return {"action": action, "key": InputActions.key_name(action), "text": text, "hold": 0.0}

func _keys(dt: float) -> void:
	if not player.can_act(): _hold = 0.0; _hold_action = ""; return
	if _wait_release != "" and not player.pressed(_wait_release): _wait_release = ""
	for a: Dictionary in player.focus.actions:
		var act: String = a.action; var need: float = a.hold
		if not (act == "interact" or act == "alt_interact"): continue
		if need <= 0.0:
			if player.just_pressed(act): _use(act); return
		elif player.pressed(act) and _wait_release != act:
			_hold = _hold + dt if _hold_action == act else dt
			_hold_action = act; player.focus.progress = clampf(_hold / need, 0.0, 1.0)
			if _hold >= need: _hold = 0.0; _hold_action = ""; _wait_release = act; player.focus.progress = 0.0; _use(act)
			return
	if _hold > 0.0: _hold = 0.0; _hold_action = ""; player.focus.progress = 0.0

func _use(action: String) -> void:
	var n := target
	if n and n.has_method("interact"): player.hands.nudge(); n.call("interact", player, action)
	_info_in = 0.0

func _clear() -> void:
	target = null; _hold = 0.0; _hold_action = ""
	if not player.focus.is_empty(): player.focus = {}
