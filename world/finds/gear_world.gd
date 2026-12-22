class_name GearWorld
extends Node3D
## What the diver's exploration gear leaves in the sea: guide lines, light sticks and marker buoys, plus what happened to heavy crates.
## One per game scene, made by Hands (GearWorld.ensure). Saved under "gear". It also runs line follow mode (hold the use key by a line:
## it pulls you towards the tie-off; the other use key, towards the free end) and the light budget: every stick glows, only the
## LIGHTS nearest the camera cast real light. In group "markers": list() -> [{id, name, pos, kind}] for the map and the HUD.

const Recorder := preload("res://main/recorder.gd")
static var it: GearWorld

const LIGHTS := 4
const LIGHT_RANGE := 6.0
const FOLLOW_REACH := 2.5                    ## metres from a line at which the use keys follow it
const FOLLOW_SPEED := 2.1

var player: Player
var lines: Array[GuideLine] = []
var sticks: Array[ChemLight] = []
var buoys: Array[MarkerBuoy] = []
var crates := {}                             ## crate_id -> HeavyCrate.to_state(), for crates out of the tree and for loading
var next_uid := 1
var near_line: GuideLine                    ## a line within FOLLOW_REACH of the diver (not the one their own reel is laying)
var near_dist := INF
var following := 0                           ## -1 towards the tie-off, 1 towards the free end, 0 not following
var _pool: Array[OmniLight3D] = []
var _best: Array[ChemLight] = []
var _best_d := PackedFloat32Array()
var _near_in := 0.0
var _budget_in := 0.0

## The manager for this scene: under the game world, or beside the player when there is none (tests).
static func ensure(p: Player) -> GearWorld:
	var want: Node = Game.world if Game.world != null and is_instance_valid(Game.world) and Game.world.is_inside_tree() else p.get_parent()
	if it != null and is_instance_valid(it) and not it.is_queued_for_deletion():
		if it.get_parent() == want: it.player = p; return it
		it.queue_free()                                                     # left over from another scene
	var g := GearWorld.new(); g.name = "GearWorld"; g.player = p
	want.add_child(g)
	return g

func _enter_tree() -> void: it = self
func _exit_tree() -> void:
	if it == self: it = null

func _ready() -> void:
	add_to_group("markers"); top_level = true
	Events.game_saving.connect(_on_saving); Events.game_loading.connect(_on_loading)
	_best.resize(LIGHTS); _best_d.resize(LIGHTS)
	for i in LIGHTS:
		var l := OmniLight3D.new(); l.omni_range = LIGHT_RANGE; l.omni_attenuation = 1.3; l.light_energy = 0.0; l.visible = false; l.shadow_enabled = false
		l.light_volumetric_fog_energy = 0.12; l.light_specular = 0.25; l.light_cull_mask = 0xFFFFF & ~Hands.LAYER; l.name = "StickLight%d" % i
		add_child(l); _pool.append(l)

func take_uid() -> int:
	next_uid += 1
	return next_uid - 1

# ---- lines -----------------------------------------------------------------------------------------------------------
func add_line(at: Vector3) -> GuideLine:
	var l := GuideLine.make(take_uid(), at); add_child(l); lines.append(l)
	return l
func remove_line(l: GuideLine) -> void:
	lines.erase(l)
	if near_line == l: near_line = null
	if is_instance_valid(l): l.queue_free()
func line_by_uid(id: int) -> GuideLine:
	for l in lines: if l.uid == id: return l
	return null

# ---- buoys -----------------------------------------------------------------------------------------------------------
func add_buoy(b: MarkerBuoy) -> void:
	if not buoys.has(b): buoys.append(b)
func forget_buoy(b: MarkerBuoy) -> void:
	buoys.erase(b)
	var i := _map_mark(b.uid)
	if i >= 0: Recorder.it.markers.remove_at(i)
	if Game.ui and is_instance_valid(Game.ui) and Game.ui.has_method("clear_mark"): Game.ui.clear_mark("buoy_%d" % b.uid)
## Index of the buoy among the player's own map marks (Recorder.markers), or -1.
static func _map_mark(uid: int) -> int:
	if Recorder.it == null or not is_instance_valid(Recorder.it): return -1
	for i in Recorder.it.markers.size(): if int(Recorder.it.markers[i].get("buoy", 0)) == uid: return i
	return -1
## Puts the buoy on the map and the compass (again, after a rename): as one of the player's own map marks, which the compass shows too.
func mark(b: MarkerBuoy) -> void:
	if Recorder.it != null and is_instance_valid(Recorder.it):
		var i := _map_mark(b.uid); var at := b.top()
		if i < 0: Recorder.it.markers.append({"name": b.title, "x": at.x, "z": at.z, "kind": 0, "buoy": b.uid})
		else: Recorder.it.markers[i].name = b.title
		return
	if Game.ui and is_instance_valid(Game.ui) and Game.ui.has_method("add_mark"): Game.ui.add_mark("buoy_%d" % b.uid, b.top(), b.title, "dot", UITheme.WARN)
## Next automatic name: Buoy 1, Buoy 2... never one that is standing.
func buoy_name() -> String:
	var n := 1
	while buoys.any(func(b: MarkerBuoy) -> bool: return b.title == "Buoy %d" % n): n += 1
	return "Buoy %d" % n

## Every marker the gear has put out, for the map and the compass: [{id, name, pos, kind}].
func list() -> Array:
	var out := []
	for b in buoys: out.append({"id": "buoy_%d" % b.uid, "name": b.title, "pos": b.top(), "kind": "buoy"})
	return out

# ---- every tick ------------------------------------------------------------------------------------------------------
func _physics_process(dt: float) -> void:
	if player == null or not is_instance_valid(player) or not player.is_inside_tree(): return
	_near_in -= dt
	if _near_in <= 0.0: _near_in = 0.1; _find_near()
	_follow(dt)
	_budget_in -= dt
	if _budget_in <= 0.0: _budget_in = 0.2; light_budget()

func _body() -> Vector3: return player.global_position + player.up_direction * 0.35
func _find_near() -> void:
	near_line = null; near_dist = INF
	if lines.is_empty(): return
	var at := _body()
	for l in lines:
		if l.laying and l.holder == player: continue          # your own reel: wind it in instead
		var r := l.nearest(at); var d: float = r.dist
		if d < near_dist: near_dist = d; near_line = l
	if near_dist > FOLLOW_REACH: near_line = null

## Hold the use key by a line and it pulls you gently along it; the other use key goes the other way. Not while the crosshair is on
## something usable: that key belongs to it.
func _follow(dt: float) -> void:
	var way := 0
	if near_line and is_instance_valid(near_line) and player.swimming and player.aboard == null and player.focus.is_empty() and player.can_act():
		if player.pressed("interact"): way = -1
		elif player.pressed("alt_interact"): way = 1
	following = way
	if way == 0: return
	var at := _body(); var r := near_line.nearest(at); var to_line: Vector3 = (r.point as Vector3) - at
	var goal := to_line * 2.2
	if not near_line.at_end(r, way): goal += near_line.along(int(r.seg), way) * FOLLOW_SPEED
	player.velocity = player.velocity.lerp(goal.limit_length(FOLLOW_SPEED * 1.2), 1.0 - exp(-5.0 * dt))

## Actions for the HUD while the diver is beside a line with nothing else in hand.
func prompt() -> Array:
	if near_line == null or player == null or not player.swimming or not player.focus.is_empty(): return []
	var a := HeldTool.act("interact", "Follow the line home"); a.hold = 0.5
	var b := HeldTool.act("alt_interact", "Follow it out"); b.hold = 0.5
	return [a, b]

## The LIGHTS lit sticks nearest the camera get a real lamp each. No allocation: a fixed insertion list.
func light_budget() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var at := cam.global_position if cam else (player.global_position if player and is_instance_valid(player) else Vector3.ZERO)
	for i in LIGHTS: _best[i] = null; _best_d[i] = INF
	for s in sticks:
		if not s.lit(): continue
		var d := s.global_position.distance_squared_to(at)
		if d > 3600.0 or d >= _best_d[LIGHTS - 1]: continue
		var j := LIGHTS - 1
		while j > 0 and _best_d[j - 1] > d: _best_d[j] = _best_d[j - 1]; _best[j] = _best[j - 1]; j -= 1
		_best_d[j] = d; _best[j] = s
	for i in LIGHTS:
		var l := _pool[i]; var s := _best[i]
		if s == null: l.visible = false; continue
		l.visible = true; l.global_position = s.global_position + Vector3(0, 0.12, 0); l.light_color = s.light_color(); l.light_energy = 0.7 * s.brightness()
## How many sticks have a real lamp right now (tests).
func lamps_lit() -> int:
	var n := 0
	for l in _pool: if l.visible: n += 1
	return n

# ---- saving ----------------------------------------------------------------------------------------------------------
func clear() -> void:
	for l in lines: if is_instance_valid(l): l.queue_free()
	for s in sticks: if is_instance_valid(s): s.queue_free()
	for b in buoys.duplicate(): if is_instance_valid(b): forget_buoy(b); b.queue_free()
	lines.clear(); sticks.clear(); buoys.clear(); crates.clear(); near_line = null

func _on_saving(d: Dictionary) -> void:
	var ls := []; var ss := []; var bs := []; var cs := crates.duplicate(true)
	for b in buoys:                                          # renamed on the map: the buoy takes the new name
		var i := _map_mark(b.uid)
		if i >= 0: b.title = String(Recorder.it.markers[i].name)
	for l in lines: ls.append(l.to_data())
	for s in sticks: if s.get_parent() == self: ss.append(s.to_data())          # sticks aboard a boat are not kept
	for b in buoys: bs.append(b.to_data())
	for n in get_tree().get_nodes_in_group("liftable"):
		if n is HeavyCrate and (n as HeavyCrate).crate_id != "": cs[(n as HeavyCrate).crate_id] = (n as HeavyCrate).to_state()
	d["gear"] = {"uid": next_uid, "lines": ls, "sticks": ss, "buoys": bs, "crates": cs}

func _on_loading(d: Dictionary) -> void:
	clear()
	var g: Dictionary = d.get("gear", {})
	next_uid = int(g.get("uid", 1))
	for e: Dictionary in g.get("lines", []): var l := GuideLine.from_data(e); add_child(l); lines.append(l)
	for e: Dictionary in g.get("sticks", []): ChemLight.from_data(e, self)
	for e: Dictionary in g.get("buoys", []): MarkerBuoy.place(self, e.get("pos", Vector3.ZERO), int(e.get("uid", take_uid())), String(e.get("name", "Buoy")))
	crates = (g.get("crates", {}) as Dictionary).duplicate(true)
	for n in get_tree().get_nodes_in_group("liftable"):
		var c := n as HeavyCrate
		if c == null or c.is_queued_for_deletion(): continue
		if crates.has(c.crate_id): c.apply_state(crates[c.crate_id])
		elif c.crate_id != "": c.apply_state({"pos": c.home_pos})      # never touched in this save
	for id: String in crates:                                # raised or towed away: back in the water now, not when their old place streams in
		var s: Dictionary = crates[id]
		if s.has("loot") and int(s.get("state", 0)) != HeavyCrate.GONE and HeavyCrate.live(id) == null:
			HeavyCrate.place(self, (s.home as Vector3) - Vector3(0, HeavyCrate.SIZE.y * 0.5, 0), s.loot, id, String(s.get("title", "")))
