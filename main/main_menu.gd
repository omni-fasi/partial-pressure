extends Node
## The title screen: a small habitat on the seabed at night with its windows lit and snow drifting past, and the menu on the left.
## The scene is made by the same systems the game uses (terrain, sea, structures, plants); windows open in a Kit.Host.
const Kit := preload("res://main/menu_kit.gd")
const Saves := preload("res://ui/windows/saves.gd")
const SEED := 1337
const DEPTH := 40.0                       ## the seabed we look for: inside what steel and acrylic hold at one atmosphere
const VERSION := "0.4.1"
const SYSTEMS := [["terrain", "res://world/terrain.gd"], ["env", "res://world/sea_env.gd"], ["flora", "res://world/flora.gd"], ["structures", "res://build/structure_manager.gd"]]

var host: Kit.Host
var world: Backdrop
var cam: Camera3D
var _ui: Control
var _list: VBoxContainer
var _first: Button
var _cover: ColorRect
var _readout: Label
var _focus := Vector3.ZERO               ## the lit window, world space
var _t := 0.0

class Backdrop extends Node3D:
	var sys := {}                         ## same shape as the game scene, so Game.sys() works for the systems in here

func _ready() -> void:
	Settings.apply(); Sfx.music("menu", 4.0)
	Game.state = Game.State.MENU; Sim.running = false; get_tree().paused = false
	Game.player = null; Game.ui = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_world(); _build_ui()
	host = Kit.Host.new(); add_child(host); host.changed.connect(_on_windows)
	_cover = ColorRect.new(); _cover.color = Color(0.006, 0.014, 0.02); _cover.set_anchors_preset(Control.PRESET_FULL_RECT); _cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := CanvasLayer.new(); top.layer = 50; top.add_child(_cover); add_child(top)
	for i in 30:                                                # first ground tiles and shaders, behind the cover
		await get_tree().process_frame
		if not is_inside_tree(): return
	var tw := create_tween(); tw.tween_property(_cover, "modulate:a", 0.0, 1.4); tw.tween_callback(top.queue_free)

func _exit_tree() -> void:
	if Game.world == world: Game.world = null
	if world and Game.env == world.sys.get("env"): Game.env = null

# ------------------------------------------------------------------------------------------------- the scene
## Somewhere flat near the wanted depth, not too far from the start.
static func site() -> Vector3:
	var best := Vector3(0, WorldGen.height(0, 0), 0); var score := INF
	for i in 300:
		var x := -280.0 + (i % 15) * 40.0; var z := 40.0 + (i / 15) * 45.0
		var h := WorldGen.height(x, z); var rough := 0.0
		for d: Vector2 in [Vector2(9, 0), Vector2(-9, 0), Vector2(0, 9), Vector2(0, -9), Vector2(9, 9)]: rough += absf(WorldGen.height(x + d.x, z + d.y) - h)
		var sc := absf(-h - DEPTH) + rough * 4.0 + (1000.0 if -h > DEPTH + 4.0 else 0.0)      # never below what the windows hold
		if sc < score: score = sc; best = Vector3(x, h, z)
	return best

func _build_world() -> void:
	world = Backdrop.new(); world.name = "Backdrop"; add_child(world); Game.world = world
	Game.seed_ = SEED; WorldGen.setup(SEED)
	var at := site()
	Sim.reset(at + Vector3(0, 1.4, 0)); Sim.time = 0.71 * Defs.DAY_LENGTH            # a little after midnight
	cam = Camera3D.new(); cam.near = 0.05; cam.far = 400.0; cam.fov = 62.0; world.add_child(cam); cam.make_current()
	for e: Array in SYSTEMS:
		if not ResourceLoader.exists(e[1]): continue
		var script: GDScript = load(e[1])
		if script == null or not script.can_instantiate(): continue
		var n: Node = script.new(); n.name = String(e[0]).capitalize(); world.sys[e[0]] = n; world.add_child(n)
		if e[0] == "env": Game.env = n
	_habitat(Sim.base)
	var w := Sim.base.to_world(Vector3(2.0 * Defs.CELL, 1.3, 2.0 * Defs.CELL)); _focus = w
	_place_camera(0.0)
	for e: Array in SYSTEMS:
		var n: Node = world.sys.get(e[0])
		if n and n.has_method("start"): n.call("start", true)
	Settings.apply_world()

## One room with two windows, an airlock, lamps and a few machines on a charged battery.
func _habitat(s: Structure) -> void:
	var room: Array[Vector3i] = []
	for x in 3: for z in 2: room.append(Vector3i(x, 0, z))
	for c in room:
		for d in Structure.DIRS:
			if room.has(c + d): continue
			var k := Structure.face_key(c, d)
			s.set_panel(k, "window" if d == Vector3i(0, 0, 1) and c.x >= 1 else ("window" if d == Vector3i.RIGHT and c.z == 1 else "hull"))
	var lock := Vector3i(-1, 0, 0)
	for d in Structure.DIRS: if d != Vector3i.RIGHT: s.set_panel(Structure.face_key(lock, d), "door" if d == Vector3i.LEFT else "hull")
	s.set_panel(Structure.face_key(lock, Vector3i.RIGHT), "door")
	s.rebuild_compartments()
	for c in s.compartments: c.water = 0.0; c.temp = 293.0; c.mix = GasMix.air(Defs.ATM, c.volume, 293.0)
	var put := func(id: String, p: Vector3, yaw := 0.0) -> Device: return s.add_device(id, Transform3D(Basis(Vector3.UP, yaw), p))
	var bat: Device = put.call("battery_small", Vector3(0.6, 0, 0.5))
	var lit: Array[Device] = [put.call("light_wall", Vector3(3.75, 1.9, 0.0)), put.call("light_wall", Vector3(6.3, 1.9, 0.0)), put.call("light_ceiling", Vector3(5.0, 2.5, 3.6))]
	lit.append_array([put.call("scrubber_lime", Vector3(2.4, 1.2, 0.0)), put.call("console", Vector3(5.2, 0, 0.6)), put.call("wall_monitor", Vector3(4.6, 1.5, 0.0))])
	put.call("bed", Vector3(1.4, 0, 3.4), PI * 0.5); put.call("tank_gas", Vector3(6.8, 0, 0.6)); put.call("locker", Vector3(0.6, 0, 2.2), PI * 0.5)
	var sea := func(id: String, x: float, z: float, yaw: float) -> Device:
		var w := s.to_world(Vector3(x, 0, z)); return s.add_device(id, Transform3D(Basis(Vector3.UP, yaw), s.to_local(Vector3(w.x, WorldGen.height(w.x, w.z), w.z))))
	sea.call("turbine_small", -7.0, 6.5, 0.6)
	for d in lit: _wire(s, bat, d)
	s.rebuild_nets(); bat.state.charge = 3.0e6
	for i in 12: Sim.step()
	var man: Node = world.sys.get("structures")
	if man and man.has_method("flush"): man.call("flush")
	for p: Vector3 in [Vector3(2.4, 2.0, 2.2), Vector3(5.6, 2.0, 2.6)]:                       # warm rooms read through the glass from far away
		var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.84, 0.62); l.light_energy = 1.3; l.omni_range = 6.0; l.shadow_enabled = true; world.add_child(l); l.global_position = s.to_world(p)

static func _wire(s: Structure, a: Device, b: Device) -> void:
	var i := -1; var j := -1
	for k in a.ports().size(): if a.port_type(k) == Defs.NET_POWER: i = k
	for k in b.ports().size(): if b.port_type(k) == Defs.NET_POWER: j = k
	if i < 0 or j < 0: return
	s.add_line("power", 0, {"dev": a.uid, "port": i}, {"dev": b.uid, "port": j}, PackedVector3Array([s.port_local(a, i), s.port_local(b, j)]))

## A slow swim past the window: the camera sways a few degrees and breathes up and down.
func _place_camera(t: float) -> void:
	var a := 0.62 + sin(t * 0.045) * 0.11; var r := 10.5 + sin(t * 0.031) * 0.8
	var p := _focus + Vector3(sin(a) * r, 0.4 + sin(t * 0.07) * 0.35, cos(a) * r)
	p.y = maxf(p.y, WorldGen.height(p.x, p.z) + 1.1)
	cam.global_position = p
	var look := _focus + Vector3(-2.6, 0.8, 0.0).rotated(Vector3.UP, a)                    # the base sits right of the title
	cam.look_at(look, Vector3.UP)

func _process(dt: float) -> void:
	_t += dt
	if cam: _place_camera(_t)
	if _readout and Engine.get_process_frames() % 30 == 0: _readout.text = readout()

## What is true where the camera is, in the corner.
func readout() -> String:
	var y := Sim.base.xform.origin.y if Sim.base else 0.0; var h := fposmod(Game.day_phase() * 24.0, 24.0)
	return "Outside  %s   %s   %s   %02d:%02d" % [Fmt.depth(y), Fmt.bar(Ocean.pressure(y)), Fmt.temp(Ocean.temperature(y)), int(h), int(fposmod(h * 60.0, 60.0))]

# ------------------------------------------------------------------------------------------------- the menu
func _build_ui() -> void:
	var layer := CanvasLayer.new(); layer.layer = 5; add_child(layer)
	_ui = Control.new(); _ui.set_anchors_preset(Control.PRESET_FULL_RECT); _ui.theme = UITheme.theme(); _ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(_ui)
	var g := Gradient.new(); g.set_color(0, Color(0.006, 0.02, 0.028, 0.88)); g.set_color(1, Color(0.006, 0.02, 0.028, 0.0)); g.add_point(0.45, Color(0.006, 0.02, 0.028, 0.55))
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill_to = Vector2(1, 0); gt.width = 256; gt.height = 4
	var shade := TextureRect.new(); shade.texture = gt; shade.stretch_mode = TextureRect.STRETCH_SCALE; shade.anchor_bottom = 1.0; shade.offset_right = 1100.0; shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; _ui.add_child(shade)
	var col := UITheme.vbox(0); col.position = Vector2(130, 150); col.custom_minimum_size.x = 640; _ui.add_child(col)
	var title := FontVariation.new(); title.base_font = UITheme.font("head"); title.spacing_glyph = 5
	var name_ := UITheme.vbox(-34); col.add_child(name_)
	for w in ["PARTIAL", "PRESSURE"]:
		var l := Label.new(); l.text = w; l.add_theme_font_override("font", title); l.add_theme_font_size_override("font_size", 128); l.add_theme_color_override("font_color", UITheme.TEXT); name_.add_child(l)
	var bar := ColorRect.new(); bar.color = UITheme.ACCENT; bar.custom_minimum_size = Vector2(150, 5); bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; col.add_child(Kit.pad(14)); col.add_child(bar)
	col.add_child(Kit.pad(14)); col.add_child(UITheme.label("Air is something you make.", "body", 22, UITheme.DIM)); col.add_child(Kit.pad(58))
	_list = UITheme.vbox(4); col.add_child(_list)
	var foot := UITheme.vbox(4); foot.anchor_top = 1.0; foot.anchor_bottom = 1.0; foot.offset_left = 134; foot.offset_top = -96; _ui.add_child(foot)
	_readout = UITheme.label(readout(), "mono", 16, UITheme.TEXT.darkened(0.25)); foot.add_child(_readout); foot.add_child(UITheme.label("Version %s" % VERSION, "body", 15, UITheme.DIM))
	fill()

## The items, again after a save was written or deleted.
func fill() -> void:
	UITheme.clear(_list); _first = null
	var saves := Saves.sorted()
	if saves.size() > 0:
		var s: Dictionary = saves[0]
		_item("Continue", func() -> void: Kit.veil("Going back down", func() -> void: Game.start_load(s.slot)),
			"%s. Day %d, %d m. %s" % [Saves.title_of(s.slot, s.meta), int(s.meta.get("day", 1)), int(s.meta.get("depth", 0)), Saves.when(String(s.meta.get("when", "")))])
	_item("New game", func() -> void: host.open("new_game"))
	if saves.size() > 0: _item("Load", func() -> void: host.open("saves", {"mode": "load"}))
	_item("Settings", func() -> void: host.open("settings"))
	_item("Credits", func() -> void: host.open_window(Credits.new(), "credits"))
	_item("Quit", func() -> void: get_tree().quit())
	if _first and is_inside_tree(): _first.call_deferred("grab_focus")

func _item(text: String, act: Callable, under := "") -> void:
	var b := Button.new(); b.text = text; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(440, 0); b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_override("font", UITheme.font("head")); b.add_theme_font_size_override("font_size", 40)
	for k in ["font_color", "font_pressed_color"]: b.add_theme_color_override(k, UITheme.TEXT)
	for k in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(k, UITheme.ACCENT.lightened(0.1))
	var none := StyleBoxEmpty.new(); none.content_margin_left = 22; none.content_margin_top = 2; none.content_margin_bottom = 2
	var on := StyleBoxFlat.new(); on.bg_color = Color(UITheme.ACCENT, 0.08); on.border_color = UITheme.ACCENT; on.border_width_left = 4; on.content_margin_left = 22; on.content_margin_top = 2; on.content_margin_bottom = 2
	for k in ["normal", "disabled"]: b.add_theme_stylebox_override(k, none)
	for k in ["hover", "pressed", "hover_pressed", "focus"]: b.add_theme_stylebox_override(k, on)
	b.mouse_entered.connect(func() -> void: b.grab_focus())
	b.focus_entered.connect(func() -> void: Sfx.play("ui_hover"))
	b.pressed.connect(func() -> void: Sfx.play("ui_click"); act.call())
	_list.add_child(b)
	if under != "":
		var l := UITheme.label(under, "body", 16, UITheme.DIM); var m := MarginContainer.new(); m.add_theme_constant_override("margin_left", 26); m.add_theme_constant_override("margin_bottom", 10); m.add_child(l); _list.add_child(m)
	if _first == null: _first = b

func _on_windows() -> void:
	_list.visible = not host.is_open()                        # one thing at a time; the scene stays
	if not host.is_open(): fill()

# ------------------------------------------------------------------------------------------------- credits
class Credits extends UIWindow:
	const K := preload("res://ui/widgets/kit.gd")
	const TEXTURES := ["Ground097", "Ground054", "Rock062", "Rock035", "Paint004", "Metal009", "Rust009", "DiamondPlate009", "Rubber001", "Fabric030", "Concrete034"]
	func _init() -> void:
		super(); window_title = "Credits"; min_size = Vector2(820, 0)
	func open(_args: Dictionary) -> void:
		var v := UITheme.vbox(10); content.add_child(v)
		v.add_child(UITheme.text("Partial Pressure is a survival game about keeping one person alive on the seabed. The models, machines, sounds and code were made for it.", 18))
		for part: Array in [
			["Engine", "Godot Engine 4.7, MIT licence. Copyright Juan Linietsky, Ariel Manzur and the Godot contributors."],
			["Textures", "From ambientCG, CC0: %s." % ", ".join(TEXTURES)],
			["Type", "B612 and B612 Mono by Intactile Design for Airbus. Barlow Condensed by Jeremy Tribby. Both under the SIL Open Font License 1.1."]]:
			v.add_child(K.section(part[0])); v.add_child(UITheme.text(part[1], 18, UITheme.INK))
		v.add_child(K.pad(6)); var h := UITheme.hbox(8); v.add_child(h); h.add_child(UITheme.gap()); h.add_child(UITheme.button("Close", close, "primary"))
