class_name ToolBuoy
extends HeldTool
## Marker buoys: set one on the bottom where you look (or below you), with an automatic number or a name you type.
## It stands there blinking and shows on the compass and the map until you take it back.

const REACH := 4.0
const DROP := 40.0
const SOLID := Defs.L_TERRAIN | Defs.L_STRUCTURE | Defs.L_RESOURCE | Defs.L_DEVICE

func build() -> void:
	rest = Vector3(0.170, -0.220, -0.400); tilt = Vector3(-4, -16, -6)
	var m := ToolShapes.view; var k := MeshKit.new()
	ToolShapes.fist(k, Transform3D(Basis.from_euler(Vector3(0.1, 0.25, 0.0)), Vector3(0.0, -0.030, 0.012)), 1.0, m, sleeve, false, 0.022, Vector3(0.20, -0.52, 0.82))
	var h := MeshKit.new(); h.xf = Transform3D(Basis.from_euler(Vector3(0.3, 0.4, 0.1)).scaled(Vector3.ONE * 0.30), Vector3(0.0, 0.0, -0.03))
	MarkerBuoy.shell(h, m, m.call("glow:ffa040:0.3"), 0.32); add_model(k); add_model(h)

## Where a buoy would stand: {pos} or {} with a reason in "why".
func spot() -> Dictionary:
	if player.aboard or player.medium.structure: return {"why": "Set it outside, in the sea."}
	var h := player.interactor.hit
	if not h.is_empty() and player.interactor.distance <= REACH and (h.normal as Vector3).y > 0.55:
		var c := h.collider as CollisionObject3D
		if c and c.collision_layer & SOLID: return {"pos": h.position}
	var from := player.global_position + Vector3(0, 0.3, 0)
	var d := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3(0, DROP, 0), SOLID, [player.get_rid()]))
	if not d.is_empty(): return {"pos": d.position}
	var g := WorldGen.height(from.x, from.z)
	if from.y - g < DROP and not _in_cave(from): return {"pos": Vector3(from.x, g, from.z)}
	return {"why": "No bottom within %d m." % int(DROP)}
static func _in_cave(p: Vector3) -> bool:
	var caves := Game.sys("caves")
	return caves != null and caves.has_method("inside") and bool(caves.inside(p))

## Puts one down. ask: open the name box afterwards.
func set_down(ask := false) -> MarkerBuoy:
	var gw := GearWorld.it; var s := spot()
	if gw == null: return null
	if not s.has("pos"): Events.toast.emit(String(s.get("why", "Nowhere to set it.")), "info"); return null
	var slot := player.held()
	if str(slot.get("id", "")) != "marker_buoy": return null
	slot.count -= 1
	if slot.count <= 0: player.inventory.slots[player.held_slot] = {}
	var b := MarkerBuoy.place(gw, s.pos, gw.take_uid(), gw.buoy_name())
	player.inventory.changed.emit(); Sfx.play("build", b.global_position, -6.0)
	if ask: GearNameBox.ask(b.title, b.rename)
	else: Events.toast.emit("%s set. It is on the compass and the map." % b.title, "info")
	return b

func use(_dt: float, _primary: bool, _secondary: bool, just: bool, just2: bool) -> void:
	if just: set_down(false)
	elif just2: set_down(true)

func info() -> Dictionary:
	var s := spot()
	if not s.has("pos"): return {"title": "", "lines": [String(s.get("why", ""))], "actions": [], "progress": 0.0}
	return {"title": "", "lines": [], "actions": [act("primary", "Set it down"), act("secondary", "Set it down and name it")], "progress": 0.0}
