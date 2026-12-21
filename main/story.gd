extends Node
## The thread through the game. First it teaches one system at a time by having you do it, then it follows the trail of
## papers down the canyon to Station KESTREL. Every step is read off the simulation or off Events, so whatever was done early
## or out of order counts the moment the list reaches it. Lessons can be skipped at the checklist by the moon pool.
## The surface tender Marigold talks on the radio until the weather takes her home on the second afternoon.
##   current: {id, title, text, progress, goal, pos?}   radio_up() -> bool   skip_tutorial()   ending: "" | "radio" | "open"
##   read_logs() -> Array of {id, title, author, date, text}   show_log(id)
const Starter := preload("res://main/starter_base.gd")
const Rec := preload("res://main/recorder.gd")
const V := preload("res://build/structure_view.gd")
const TICK := 0.5
const HINT_AFTER := 210.0
const SPEAKER := "Marigold"
const SAFE_TOO_LONG := 150.0                      ## s a message waits for a quiet moment before it is dropped

var current := {}
var ending := ""
var done := {}                                    ## objective id -> true
var facts := {}                                   ## things seen at least once, latched
var tutorial_skipped := false
var _since := 0.0                                 ## seconds on the current objective
var _hinted := {}
var _said := {}                                   ## radio lines already delivered or dropped
var _queue: Array = []                            ## [id, text, not_before, give_up]
var _t := 0.0
var _focus_t := 0.0
var _sea_t := 0.0
var _elec_t := 0.0
var _room_ok_t := 0.0
var _deep_at := 0.0
var _objectives: Array = []
var _sig := ""
var _card: CanvasLayer
var _card_box: Control
var _card_title: Label
var _card_meta: Label
var _card_text: Label
var _card_foot: Label
var _card_left := 0.0
var _card_at := Vector3.ZERO
var _end: CanvasLayer
var _checklist: Node3D
var _contact_end := 1857.0

func _ready() -> void:
	_objectives = _table()
	Events.game_saving.connect(_save); Events.game_loading.connect(_load)
	Events.device_used.connect(_on_device_used)
	Events.crafted.connect(func(id: String, _n: int) -> void: facts["crafted_" + id] = true)
	Events.item_gained.connect(_on_item)
	Events.built.connect(_on_built)
	Events.discovered.connect(_on_discovered)
	Events.docked.connect(func(_sub: Node, s: Structure) -> void: facts["docked_" + s.name] = true)

func start(is_new: bool) -> void:
	var h := Game.sys("hazards")
	if h and "storms" in h and not (h.storms as Array).is_empty(): _contact_end = float(h.storms[0][0])
	var sites := Game.sys("sites")
	if sites:
		if sites.has_signal("log_opened") and not sites.log_opened.is_connected(show_log): sites.log_opened.connect(show_log)
		var k: Node = sites.site("kestrel") if sites.has_method("site") else null
		if k and k.has_signal("ended") and not k.ended.is_connected(_on_ended): k.ended.connect(_on_ended)
	if is_new:
		done.clear(); facts.clear(); _said.clear(); _queue.clear(); _hinted.clear(); ending = ""; tutorial_skipped = false; _since = 0.0
		if Game.creative or Game.flags.get("skip_tutorial", false): skip_tutorial(false)
		else: _say("hello", "Marigold to lander. You are down and level at %d metres, pool open. Your air monitor is on the wall by the locker. Read it before anything else." % roundi(-WorldGen.height(0.0, 0.0)), 5.0)
	_make_checklist()
	_t = 0.0

# ---- the list -----------------------------------------------------------------------------------------------------------
## Each step: id, title, text (String or Callable -> String), check (Callable -> bool). Optional: lesson (skippable), when (Callable -> bool, skipped if false),
## count (Callable -> [now, goal]), pos (Callable -> Vector3), hint, after (seconds before the hint).
func _table() -> Array:
	var k := func(a: String) -> String: return InputActions.key_name(a)
	return [
		{"id": "gauge", "lesson": true, "title": "Read the air", "text": "The air monitor is the small screen on the long wall, above the battery. Look at it, or open it with %s. Done this before? The checklist by the pool skips the lessons." % k.call("interact"),
			"hint": "Oxygen, carbon dioxide and pressure are the three numbers that matter in here.", "after": 45.0, "check": func() -> bool: return facts.has("gauge")},
		{"id": "air", "lesson": true, "title": "Keep the air", "text": func() -> String: return "Plain air at this depth would hold %d kPa of oxygen, and above 50 the lungs slowly burn. The oxygen feed by the pool keeps the room at %d kPa from the tank in the workshop. Open the feed with %s and look at how it is set." % [roundi(_lander_kpa() * 0.21), roundi(Starter.PP_O2), k.call("interact")],
			"hint": "The feed is on Hold oxygen at 35 kPa: it only adds oxygen, the scrubber takes the CO2. The tank must stay above the room's pressure, so watch its gauge.", "after": 60.0,
			"check": func() -> bool: return facts.has("feed")},
		{"id": "helmet", "lesson": true, "title": "Helmet on", "text": "The pool is open to the sea. Put the helmet on before you go in: %s." % k.call("helmet"),
			"check": func() -> bool: return facts.has("helmet")},
		{"id": "dive", "lesson": true, "title": "Into the water", "text": "Drop through the moon pool and swim out under the lander.",
			"hint": "The pool is the square of water at the window end. Walk into it.", "after": 60.0, "check": func() -> bool: return facts.has("dived")},
		{"id": "ore", "lesson": true, "title": "Cut ore", "text": "Iron and copper ore crop out of the reef near the lander. The scanner points to the nearest; the cutter takes it out.",
			"hint": "Hold the scanner and use its ping. Ore glints on the rock faces.", "check": func() -> bool: return facts.has("ore")},
		{"id": "smelt", "lesson": true, "title": "Smelt it", "text": "The arc smelter turns ore into steel plate and copper wire. It draws 2.4 kW while it works, and the battery is small.",
			"check": func() -> bool: return facts.has("crafted_steel_plate") or facts.has("crafted_copper_wire") or facts.has("crafted_glass") or facts.has("crafted_titanium_plate")},
		{"id": "turbine", "lesson": true, "title": "Build a turbine", "text": "The battery runs the lander for about half an hour. A current turbine on the seabed makes power whenever the tide runs. Build menu: %s." % k.call("build_menu"),
			"hint": "Turbine: 4 steel plate, 8 copper wire, 2 mechanical parts. Put it where the current is strong, clear of the reef.", "check": func() -> bool: return _any_device(["turbine_small", "turbine_large"]) != null},
		{"id": "wire", "lesson": true, "title": "Wire it in", "text": "Run a cable from the turbine to the lander's battery. It charges whenever the tide runs.",
			"hint": "Cables cost copper wire per metre. Start the cable at the turbine's port and end it at the battery.", "check": func() -> bool: return facts.has("wired")},
		{"id": "room", "lesson": true, "title": "A room of your own", "text": "Build a room against the lander: plates on every side and a door through. A closed room fills with sea water while you build it.",
			"hint": "Hull plates seal a cell face. Replace one lander wall with a pressure door to join the rooms.", "check": func() -> bool: return not _own_rooms().is_empty()},
		{"id": "drain", "lesson": true, "title": "Drain it", "text": "Push the water out. A room vent filling the room from a gas pipe drives it out through a hatch or pool below; a bilge pump does it without a hole.",
			"check": func() -> bool: return facts.has("drained")},
		{"id": "breathe", "lesson": true, "title": "Make it breathable", "text": "Bring the new room's oxygen to 16 kPa or more and its carbon dioxide under 1 kPa.",
			"check": func() -> bool: return facts.has("breathable")},
		{"id": "pressure", "lesson": true, "title": "Choose a pressure", "text": "Left at sea pressure the hull carries nothing, but you breathe deep gas. Brought down to one atmosphere there is no narcosis and no bends, but every plate carries the whole sea. A room vent on Empty room does it, with an overboard vent on its pipe to take the gas.",
			"check": func() -> bool: return facts.has("choice")},
		{"id": "bends", "lesson": true, "title": "Coming up slowly", "when": func() -> bool: return facts.get("choice", "") == "one",
			"text": "Going from the sea into one atmosphere is a decompression. Watch the ceiling on the HUD and wait it out before the inner door opens.",
			"check": func() -> bool: return facts.has("decompressed")},
		{"id": "airlock", "lesson": true, "title": "An airlock", "when": func() -> bool: return facts.get("choice", "") == "one",
			"text": "A small room with two doors and an airlock controller passes you between sea pressure and one atmosphere without flooding anything.",
			"check": func() -> bool: return _any_device(["airlock_panel"]) != null},
		{"id": "electrolyser", "lesson": true, "title": "Make oxygen", "text": "An electrolyser splits water into oxygen and hydrogen. The lander has no floor to spare, so it goes in your room. Pipe the oxygen into the lander's tank and the hydrogen overboard. Hydrogen kept indoors burns.",
			"hint": "Oxygen port to the tank pipe, hydrogen port to an overboard vent on the outside wall.", "check": func() -> bool: return facts.has("electrolysis")},
		{"id": "lime", "lesson": true, "title": "Soda lime", "text": "Every breath and every smelt adds CO2. The scrubber uses a cartridge per 90 mol. Bake coral lime into more at a chemistry bench.",
			"check": func() -> bool: return facts.has("crafted_soda_lime")},
		{"id": "trimix", "lesson": true, "title": "Deep gas", "text": "Past 50 m nitrogen makes you slow and stupid; past 60 m the oxygen in air starts to poison. Fill a bottle with a helium mix and go below 60 m on it.",
			"hint": "The lander's bottle station fills from the room, and the room gas is a third helium.", "check": func() -> bool: return facts.has("trimix")},
		{"id": "titanium", "lesson": true, "title": "Titanium", "text": "Ilmenite is the black sand below 120 m. Smelted, it makes hull plate good for 260 m at one atmosphere.",
			"check": func() -> bool: return facts.has("crafted_titanium_plate") or _has_item("titanium_plate")},
		{"id": "vents", "lesson": true, "title": "The vent field", "text": "Hot water and gas come out of the plain below 200 m: heat for a vent generator, helium for deep gas.",
			"pos": func() -> Vector3: return _nearest_vent(), "check": func() -> bool: return facts.has("vents")},
		{"id": "sub", "lesson": true, "title": "A boat", "text": "A submarine goes where a diver cannot. Put down the drydock marker, close a hull round it, and give it a helm, thrusters, ballast and a battery.",
			"check": func() -> bool: return facts.has("sub")},
		{"id": "logs", "title": "What happened here", "text": "There are wrecks along the canyon, and papers in them. Read what they left.",
			"count": func() -> Array: return [_logs_read(), 6], "check": func() -> bool: return _logs_read() >= 6 or _log("wren_letter") or _log("post_tape")},
		{"id": "junction", "title": "The shore cable", "text": func() -> String: return "The power cable to KESTREL was isolated at a junction %d m down the canyon. Close the breaker." % _site_depth("junction"),
			"pos": func() -> Vector3: return _site_pos("junction"), "check": func() -> bool: return _site_get("junction", "closed") == true},
		{"id": "reach", "title": "KESTREL", "text": func() -> String: return "The station is at the bottom of the trench, %d m down. A diver needs heliox and days of decompression. A one-atmosphere boat with a docking collar does not. Its strobe still flashes." % _site_depth("kestrel"),
			"pos": func() -> Vector3: return _site_pos("kestrel"), "check": func() -> bool: return _site_get("kestrel", "reached") == true},
		{"id": "restore", "title": "Power and air", "text": "With power, KESTREL's scrubber and oxygen feed clean the hall by themselves. The shore cable, a docked boat or anything you build will do it.",
			"pos": func() -> Vector3: return _site_pos("kestrel"), "check": func() -> bool: return facts.has("restored")},
		{"id": "choose", "title": "Your call", "text": "Call the shore on the handset in the radio room, or knock three times on the pot and let them out.",
			"pos": func() -> Vector3: return _site_pos("kestrel"), "check": func() -> bool: return ending != ""},
	]

func _physics_process(dt: float) -> void:
	_tick_card(dt)
	if Game.state != Game.State.PLAYING: return
	_t -= dt; _since += dt
	_watch(dt)
	if _t > 0.0: return
	_t = TICK
	_latch()
	_advance()
	_radio()

## Looks at the world and remembers what has happened at least once.
func _latch() -> void:
	var p := Game.player
	if p == null or not is_instance_valid(p): return
	var m: Medium = p.get("medium"); var suit: Suit = p.get("suit"); var body: Physiology = p.get("physio")
	if suit and suit.helmet: facts["helmet"] = true
	if m and m.comp == null and m.wet: _sea_t += TICK
	else: _sea_t = 0.0
	if _sea_t >= 3.0: facts["dived"] = true
	if not facts.has("wired"):
		for d in _devices(["turbine_small", "turbine_large"]):
			var n: Net = d.net(0)
			if n == null: continue
			for e: Array in n.ports:
				if (e[0] as Device).is_battery(e[1]) and n.supply > 1.0: facts["wired"] = true
	if not facts.has("electrolysis"):
		for d in _devices(["electrolyzer"]): if d.active and not d.get("leaking"): _elec_t += TICK         # hydrogen into the room is not the lesson
		if _elec_t >= 10.0: facts["electrolysis"] = true
	var rooms := _own_rooms(); var at_sea := false
	for c: Compartment in rooms:
		if not c.flooded() and c.water < c.volume * 0.05: facts["drained"] = true
		var ok := not c.flooded() and c.water < c.volume * 0.2 and c.partial(Defs.Gas.O2) >= 16.0 and c.partial(Defs.Gas.O2) <= 60.0 and c.partial(Defs.Gas.CO2) < 1.0
		if ok: facts["breathable"] = true
		if ok and c.pressure() < 150.0 and not facts.has("choice"): facts["choice"] = "one"
		if ok and c.pressure() > 0.9 * Ocean.pressure(Sim.base.to_world(Structure.cell_center(c.cells[0])).y): at_sea = true
	if facts.has("breathable") and not facts.has("choice"):
		_room_ok_t = _room_ok_t + TICK if at_sea else 0.0          # a room on its way down to one atmosphere is not left at sea pressure
		if _room_ok_t > 75.0 and done.has("breathe"): facts["choice"] = "ambient"
	if m:
		if m.pressure > 300.0: _deep_at = Sim.time
		if m.comp and m.pressure < 160.0 and Sim.time - _deep_at < 900.0 and body and body.bends < 0.05 and body.supersaturation(m.pressure) <= 1.0 and _deep_at > 0.0: facts["decompressed"] = true
		if m.wet and m.comp == null and -(p as Node3D).global_position.y > 60.0 and suit and suit.gear.get(suit.active_tank, {}).has("id") and suit.bottle_share(suit.active_tank, Defs.Gas.HE) > 0.1: facts["trimix"] = true
	if not facts.has("vents"):
		var v := _nearest_vent()
		if v != Vector3.INF and v.distance_to((p as Node3D).global_position) < 28.0: facts["vents"] = true
	if not facts.has("sub"):
		for s: Structure in Sim.structures.values():
			if s.kind != "sub": continue
			var helm := false; var push := false
			for d: Device in s.devices.values(): helm = helm or d.def_id == "helm"; push = push or d.def_id.begins_with("thruster")
			if helm and push: facts["sub"] = true
	var k := _site("kestrel")
	if k and not facts.has("restored") and k.has_method("powered") and k.powered() and k.air_good(): facts["restored"] = true

## Steps that need watching every frame rather than every half second.
func _watch(dt: float) -> void:
	var p := Game.player
	if p == null or not is_instance_valid(p) or facts.has("gauge"): return
	var f: Dictionary = p.get("focus") if p.get("focus") is Dictionary else {}
	var n: Variant = f.get("node")
	if n is Node and is_instance_valid(n) and "device" in n and n.device is Device and (n.device as Device).def_id == "wall_monitor": _focus_t += dt
	else: _focus_t = maxf(0.0, _focus_t - dt)
	if _focus_t > 1.4: facts["gauge"] = true

## Walks the list: everything already true is ticked off, the first open step becomes the objective.
## Steps done ahead of the list are ticked off quietly the moment they become true.
func _advance() -> void:
	var now := {}
	for o: Dictionary in _objectives:
		var id: String = o.id
		if done.has(id): continue
		if o.has("when") and not (o.when as Callable).call(): continue
		if (o.check as Callable).call():
			done[id] = true; _on_done(id, o, now.is_empty())
			continue
		if now.is_empty(): now = o
	_set_current(now)

func _set_current(o: Dictionary) -> void:
	var id: String = o.get("id", "")
	if id != current.get("id", ""): _since = 0.0
	var c := {}
	if not o.is_empty():
		var text: String = (o.text as Callable).call() if o.text is Callable else o.text
		c = {"id": id, "title": o.title, "text": text, "progress": 0.0, "goal": 0.0}
		if o.has("count"): var n: Array = (o.count as Callable).call(); c.progress = float(n[0]); c.goal = float(n[1])
		if o.has("pos"):
			var at: Vector3 = (o.pos as Callable).call()
			if at != Vector3.INF: c["pos"] = at
		if o.has("hint") and _since > float(o.get("after", HINT_AFTER)):
			c.text = text + " " + o.hint
			if not _hinted.has(id) and _safe(): _hinted[id] = true; _toast(o.hint, "info")
	current = c
	var sig := "%s|%s|%s" % [id, c.get("text", ""), c.get("progress", 0.0)]
	if sig != _sig: _sig = sig; Events.objective_changed.emit(current)

func _on_done(id: String, o: Dictionary, in_turn: bool) -> void:
	if in_turn and (not o.get("lesson", false) or not tutorial_skipped): _toast("Done: %s." % o.title, "good")
	match id:
		"gauge": _say("gauge", "Thirty-five kPa of oxygen and a third helium. Do not take that mix to the surface. The battery is small: half an hour of lamp and scrubber. Get a turbine in.", 2.0)
		"air": _say("air", "That tank is all the oxygen you have until you make your own. Weeks of breathing if nothing leaks.", 2.0)
		"dive": _say("dive", "Ore is on the reef you can see from the window. The smelter eats power, so smelt in batches.", 3.0)
		"wire": _say("wire", "Power on the turbine. It stops at slack water, four times a day. Keep some battery for those.", 2.0)
		"electrolyser": _say("electrolyser", "Oxygen of your own. That is the lander paid for.", 2.0)
		"room": _say("room", "Bigger than the lander already.", 2.0)
	if id == "titanium" or id == "sub": _toast_once("trail", "The wrecks along the canyon may hold what you need. The supply boat went down at the shelf edge.")

func skip_tutorial(tell := true) -> void:
	tutorial_skipped = true
	for o: Dictionary in _objectives: if o.get("lesson", false): done[o.id] = true
	_queue = _queue.filter(func(q: Array) -> bool: return q[0] == "hello")
	if tell: _toast("Lessons skipped. The lander, the canyon and KESTREL are yours.", "info")
	if _checklist and is_instance_valid(_checklist): _checklist.queue_free(); _checklist = null
	_advance()

# ---- radio --------------------------------------------------------------------------------------------------------------
func radio_up() -> bool: return Sim.time < _contact_end

func _say(id: String, text: String, delay := 0.0) -> void:
	if _said.has(id) or not radio_up(): return
	_said[id] = true; _queue.append([id, text, Sim.time + delay, Sim.time + delay + SAFE_TOO_LONG])

func _radio() -> void:
	var t := Sim.time
	if t > 1440.0 + 70.0: _say("recall", "Northline wants us back in port ahead of the weather. They say a boat will come out for you next week. Keep the lander charged.")
	if t > _contact_end - 200.0: _say("leaving", "Weather is coming early. We are leaving station now. The buoy will warn you before it reaches you. Marigold out.")
	if t >= _contact_end and not _said.has("gone"):
		_said["gone"] = true; _queue.clear(); Events.radio.emit("", "[Static. Marigold is gone from the channel.]")
	if _queue.is_empty(): return
	var q: Array = _queue[0]
	if t < float(q[2]): return                                  # q[1] is the text
	if t > float(q[3]) or not radio_up(): _queue.pop_front(); return
	if not _safe(): return
	_queue.pop_front(); Events.radio.emit(SPEAKER, q[1])            # Sfx clicks the radio open itself

## Quiet enough to talk: alive, not short of breath or gas, nothing red on the body.
func _safe() -> bool:
	var p := Game.player
	if p == null or not is_instance_valid(p) or p.get("dead"): return false
	var body: Physiology = p.get("physio")
	if body:
		for w: Dictionary in body.warnings(): if int(w.get("level", 0)) >= 2: return false
	var m: Medium = p.get("medium"); var suit: Suit = p.get("suit")
	if m and suit and m.comp == null and suit.gas_minutes(m) < 4.0: return false
	return true

func _on_discovered(id: String) -> void:
	if id == "knocks" and radio_up(): _say("knocks", "We have that on our hydrophone too, every evening at six. The office says it is machinery on the old KESTREL cable.", 4.0)
	if id == "site:supply_boat": _toast_once("corrie", "Her wheelhouse is open. Papers keep under water for a long time in a sleeve.")

func _on_item(id: String, _n: int) -> void:
	if id.begins_with("ore_") or id in ["quartz_sand", "coral_lime", "sulfide_chunk"]: facts["ore"] = true
func _on_device_used(d: Device) -> void:
	if d and d.def_id == "wall_monitor": facts["gauge"] = true
	if d and d.structure == Sim.base and d.def_id in ["room_vent", "tank_gas", "gas_regulator"]: facts["feed"] = true
func _on_built(kind: String, id: String, _s: Structure) -> void:
	if kind == "sub": facts["sub"] = true
	if kind == "device" and id == "chem_bench": facts["bench"] = true

# ---- logs ---------------------------------------------------------------------------------------------------------------
func read_logs() -> Array:
	var s := Game.sys("sites")
	return s.logs_read() if s and s.has_method("logs_read") else []

## Shows a log on a card at the side of the screen. It goes away when you swim off or after a while.
func show_log(id: String) -> void:
	var s := Game.sys("sites")
	if s == null or not s.has_method("log_entry"): return
	var e: Dictionary = s.log_entry(id)
	if e.is_empty(): return
	if _card == null: _make_card()
	_card_title.text = e.get("title", ""); _card_meta.text = "%s  ·  %s" % [e.get("author", ""), e.get("date", "")]; _card_text.text = e.get("text", "")
	var where: Node = s.site(str(e.get("site", ""))) if s.has_method("site") else null
	_card_foot.text = "Found at %s.   %d of %d read." % [where.title, read_logs().size(), int(s.log_count())] if where else ""
	_card_left = clampf(9.0 + str(e.get("text", "")).length() * 0.07, 12.0, 40.0)
	_card_at = (Game.player as Node3D).global_position if Game.player else Vector3.ZERO
	_card.visible = true; _card_box.modulate.a = 1.0

func _make_card() -> void:
	_card = CanvasLayer.new(); _card.layer = 9; add_child(_card)
	var anchor := MarginContainer.new(); anchor.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT); anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.offset_left = -640; anchor.offset_right = -48; anchor.offset_top = -230; anchor.offset_bottom = 230; anchor.grow_horizontal = Control.GROW_DIRECTION_BEGIN; _card.add_child(anchor)
	var panel := PanelContainer.new(); panel.add_theme_stylebox_override("panel", UITheme.box(Color(0.93, 0.91, 0.84, 0.97), Color(0.55, 0.5, 0.4), 1, 2, 26.0)); panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER; anchor.add_child(panel); _card_box = panel
	var v := UITheme.vbox(10); panel.add_child(v)
	_card_title = UITheme.label("", "head", 26, Color(0.1, 0.1, 0.1)); v.add_child(_card_title)
	_card_meta = UITheme.label("", "body", 15, Color(0.32, 0.3, 0.26)); v.add_child(_card_meta)
	var rule := ColorRect.new(); rule.color = Color(0.3, 0.27, 0.22, 0.4); rule.custom_minimum_size = Vector2(0, 1); v.add_child(rule)
	_card_text = UITheme.text("", 18, Color(0.12, 0.12, 0.12)); _card_text.custom_minimum_size.x = 540; _card_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(_card_text)
	_card_foot = UITheme.label("", "body", 14, Color(0.4, 0.38, 0.33)); v.add_child(_card_foot)

func _tick_card(dt: float) -> void:
	if _card == null or not _card.visible: return
	var gone: bool = Game.ui != null and Game.ui.has_method("is_open") and Game.ui.is_open()
	if Game.player and (Game.player as Node3D).global_position.distance_to(_card_at) > 4.5: _card_left = minf(_card_left, 0.4)
	if Game.state == Game.State.PLAYING: _card_left -= dt
	_card_box.modulate.a = clampf(_card_left / 0.4, 0.0, 1.0)
	if _card_left <= 0.0 or gone: _card.visible = false

# ---- the end ------------------------------------------------------------------------------------------------------------
func _on_ended(kind: String) -> void:
	if ending != "":
		_toast("The shore answers. A saturation ship will be over KESTREL in six days." if kind == "radio" else "Ruth and Dag are out of the pot.", "good")
		return
	ending = kind; done["choose"] = true; _advance()
	await get_tree().create_timer(3.5).timeout
	_show_end(kind)

func _show_end(kind: String) -> void:
	var title := "Ring the surface" if kind == "radio" else "Three knocks"
	var body := ("The set hums, finds the shore frequency and holds it. A coast station answers on the second call. You read out the depth, the pressure in the hall and two names. There is a long gap on the line.\n\nA saturation ship can be over KESTREL in six days. Somebody at Northline will have to explain the last three months.\n\nSix days. You have the power to give them that."
		if kind == "radio" else
		"The pot door swings into the hall. Ruth Okafor comes out first, slowly, holding the frame. Dag Ruud sits down on his bunk and says nothing for a while.\n\nNobody on the surface knows yet. That can wait for the radio, or a boat, or for you.\n\nAt six that evening Ruth knocks on the hull out of habit. Three knocks.")
	var rec: Node = Rec.it
	var sites := Game.sys("sites")
	var stats := "Day %d   ·   deepest %d m   ·   %d of %d logs" % [Game.day(), int(rec.get("deepest")) if rec else 0, read_logs().size(), int(sites.log_count()) if sites and sites.has_method("log_count") else 0]
	_end = CanvasLayer.new(); _end.layer = 30; _end.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(_end)
	var shade := ColorRect.new(); shade.color = Color(0.0, 0.02, 0.03, 0.0); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _end.add_child(shade)
	var mid := CenterContainer.new(); mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _end.add_child(mid)
	var v := UITheme.vbox(18); v.custom_minimum_size.x = 720; v.modulate.a = 0.0; mid.add_child(v)
	v.add_child(UITheme.label(title, "head", 46, UITheme.TEXT))
	var t := UITheme.text(body, 20, UITheme.TEXT); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size.x = 720; v.add_child(t)
	v.add_child(UITheme.label(stats, "body", 16, UITheme.DIM))
	var gap := Control.new(); gap.custom_minimum_size.y = 8; v.add_child(gap)
	var b := UITheme.button("Carry on", _close_end); b.custom_minimum_size = Vector2(220, 46); b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; v.add_child(b)
	var tw := _end.create_tween(); tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(shade, "color:a", 0.9, 2.5); tw.tween_property(v, "modulate:a", 1.0, 1.5)
	get_tree().paused = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; b.grab_focus()

func _close_end() -> void:
	if _end: _end.queue_free(); _end = null
	get_tree().paused = false
	if Game.ui and Game.ui.has_method("is_open") and not Game.ui.is_open(): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_toast("KESTREL is yours to keep running.", "info")

func _exit_tree() -> void:
	if _end and get_tree(): get_tree().paused = false

# ---- the checklist by the pool --------------------------------------------------------------------------------------------
func _make_checklist() -> void:
	if _checklist and is_instance_valid(_checklist): _checklist.queue_free(); _checklist = null
	if tutorial_skipped or Sim.base == null or _lessons_left() == 0: return
	var key := Structure.face_key(Starter.CELLS[0], Vector3i(0, 0, -1))
	if not Sim.base.panels.has(key): return
	var c := Checklist.new(); c.story = self; c.collision_layer = Defs.L_DEVICE; c.collision_mask = 0
	var k := MeshKit.new()
	k.box(Vector3(0.3, 0.4, 0.014), Vector3(0, 0, 0.007), Mats.tint("paint_white", Color(0.42, 0.3, 0.2)), 0.004)
	k.box(Vector3(0.25, 0.33, 0.004), Vector3(0, -0.02, 0.016), "paint_white", 0.0)
	for i in 6: k.box(Vector3(0.17 if i % 2 else 0.2, 0.008, 0.002), Vector3(-0.01, 0.09 - i * 0.04, 0.019), "paint_dark", 0.0)
	k.box(Vector3(0.1, 0.03, 0.02), Vector3(0, 0.19, 0.02), "steel", 0.004)
	var mi := MeshInstance3D.new(); mi.mesh = k.mesh(); c.add_child(mi)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(0.36, 0.46, 0.12); cs.shape = bs; c.add_child(cs)
	c.transform = Sim.base.xform * V.mount(key, 1, 0.11, 0.45)
	add_child(c); _checklist = c

func _lessons_left() -> int:
	var n := 0
	for o: Dictionary in _objectives: if o.get("lesson", false) and not done.has(o.id): n += 1
	return n

class Checklist extends StaticBody3D:
	var story: Node
	func interact_info(_player: Node) -> Dictionary:
		return {"title": "Lander checklist", "lines": ["Lessons left: %d" % story._lessons_left()], "actions": [{"action": "interact", "text": "Read"}, {"action": "alt_interact", "text": "Skip the lessons", "hold": 1.5}]}
	func interact(_player: Node, action: String) -> void:
		if action == "alt_interact": story.skip_tutorial(); return
		story._toast("Air, the oxygen feed, helmet, water. Ore, smelter, turbine. A room of your own. Then oxygen and lime.", "info")

# ---- helpers ------------------------------------------------------------------------------------------------------------
func _site(id: String) -> Node:
	var s := Game.sys("sites")
	return s.site(id) if s and s.has_method("site") else null
func _site_pos(id: String) -> Vector3:
	var n := _site(id)
	return n.get("pos") if n else Vector3.INF
## Rounded to ten metres, the way a chart gives it.
func _site_depth(id: String) -> int:
	var at := _site_pos(id)
	return 0 if at == Vector3.INF else int(snappedf(-at.y, 10.0))
func _site_get(id: String, prop: String) -> Variant:
	var n := _site(id)
	return n.get(prop) if n else null
func _log(id: String) -> bool:
	var s := Game.sys("sites")
	return s != null and s.has_method("log_read") and s.log_read(id)
func _logs_read() -> int: return read_logs().size()
## Pressure in the lander's room, or what the sea gives at its floor.
func _lander_kpa() -> float:
	var c: Compartment = Sim.base.cell_comp.get(Starter.CELLS[0]) if Sim.base else null
	if c and not c.flooded(): return c.pressure()
	return Ocean.pressure(Sim.base.to_world(Vector3(0, Starter.CELLS[0].y * Defs.CELL, 0)).y) if Sim.base else Ocean.pressure(WorldGen.START_Y)
func _has_item(id: String) -> bool:
	var p := Game.player
	var inv: Inventory = p.get("inventory") if p else null
	return inv != null and inv.count(id) > 0
func _nearest_vent() -> Vector3:
	var p := Game.player as Node3D
	var from := p.global_position if p else Vector3.ZERO
	var best := Vector3.INF
	for v: Vector3 in WorldGen.vents(): if best == Vector3.INF or from.distance_squared_to(v) < from.distance_squared_to(best): best = v
	return best
## Player-built structures: the base grid and any other base or boat that is not a site.
func _mine() -> Array:
	var out: Array = []; var sites := Game.sys("sites")
	for s: Structure in Sim.structures.values():
		if sites and sites.has_method("owns") and sites.owns(s): continue
		out.append(s)
	return out
func _devices(ids: Array) -> Array:
	var out: Array = []
	for s: Structure in _mine():
		for d: Device in s.devices.values(): if ids.has(d.def_id): out.append(d)
	return out
func _any_device(ids: Array) -> Device:
	var l := _devices(ids)
	return l[0] if not l.is_empty() else null
## Rooms on the base grid with cells the player built: separate rooms, or the lander made bigger.
func _own_rooms() -> Array:
	var out: Array = []
	if Sim.base == null: return out
	for c: Compartment in Sim.base.compartments:
		var lander := 0
		for cell in Starter.CELLS: if c.cells.has(cell): lander += 1
		if c.cells.size() > lander: out.append(c)                # new cells, on their own or knocked through into the lander
	return out

func _toast(text: String, kind: String) -> void:
	if Game.ui and Game.ui.has_method("toast"): Game.ui.toast(text, kind)
	else: Events.toast.emit(text, kind)
func _toast_once(id: String, text: String) -> void:
	if _hinted.has("once_" + id): return
	_hinted["once_" + id] = true; _toast(text, "info")

# ---- saving -------------------------------------------------------------------------------------------------------------
func _save(data: Dictionary) -> void:
	data["story"] = {"done": done.duplicate(), "facts": facts.duplicate(), "skipped": tutorial_skipped, "said": _said.duplicate(), "hinted": _hinted.duplicate(), "ending": ending, "since": _since, "queue": _queue.duplicate(true)}      # queued lines are already in _said

func _load(data: Dictionary) -> void:
	var d: Dictionary = data.get("story", {})
	done = (d.get("done", {}) as Dictionary).duplicate(); facts = (d.get("facts", {}) as Dictionary).duplicate()
	tutorial_skipped = bool(d.get("skipped", false)); _said = (d.get("said", {}) as Dictionary).duplicate(); _hinted = (d.get("hinted", {}) as Dictionary).duplicate()
	ending = str(d.get("ending", "")); _queue = (d.get("queue", []) as Array).duplicate(true)
	_make_checklist(); _sig = ""; _advance()
	_since = float(d.get("since", 0.0))                       # after _advance(): it starts the clock again for a "new" objective
