extends Node
## The thread through the game, in five chapters. 1 Survive teaches one system at a time by having you do it; 2 Look around sends
## you to the Sink, the journal and the research bench; 3 Deeper adds deep gas, titanium, the vents, a boat and the lava tubes;
## 4 Haldane lights the drowned town and takes its drawings; 5 KESTREL follows the papers down the canyon to the station.
## Every step is read off the simulation or off Events, so whatever was done early or out of order counts the moment the list
## reaches it. A step whose system is missing (no caves, no town, no research bench) skips itself. Reaching a later chapter's
## place (Haldane, KESTREL) closes what was left of the earlier chapters except the lessons, so the goal always follows the diver.
## Lessons can be skipped at the checklist by the moon pool.
## The surface tender Marigold talks on the radio until the weather takes her home on the second afternoon; after that the first
## time something happens gets one short note instead, and never while the diver is in danger.
##   current: {id, title, text, progress, goal, chapter, chapter_title, pos?}   chapter: int   chapter_title() -> String
##   radio_up() -> bool   skip_tutorial()   ending: "" | "radio" | "open"   read_logs() -> Array of {id, title, author, date, text}   show_log(id)
const Starter := preload("res://main/starter_base.gd")
const Rec := preload("res://main/recorder.gd")
const Progress := preload("res://data/items/progress.gd")
const V := preload("res://build/structure_view.gd")
const TICK := 0.5
const VERSION := 4                                  ## of the objective list, for old saves
const TURBINES := ["turbine_small", "turbine_large"]
const HOME_REACH := 25.0                           ## m from the lander's pool that counts as home
const END_CARD := 60.0                            ## s the last page stays up
const HINT_AFTER := 210.0
const SPEAKER := "Marigold"
const SAFE_TOO_LONG := 150.0                      ## s a message waits for a quiet moment before it is dropped
const CHAPTERS := ["Survive", "Look around", "Deeper", "Haldane", "KESTREL"]
## The canyon sites whose papers tell what happened to KESTREL (the town and the caves have papers of their own).
const TRAIL := ["container", "supply_boat", "lark", "junction", "bell", "rig", "bones", "wren", "post", "kestrel"]
const TOWN_PLANS := ["bp_reactor", "bp_rov", "bp_composite"]
const NEAR_PLANS := ["bp_detector", "bp_pinger"]  ## wrecks with drawings, a short swim out: marked while the tapes are being looked for
const DEEPER_PLANS := ["bp_lift_bag", "bp_chamber"]
const TAPE_FROM := "A data tape"                  ## what the research bench passes to Game.learn
const POINTS := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]

var current := {}
var chapter := 1
var ending := ""
var done := {}                                    ## objective id -> true
var facts := {}                                   ## things seen at least once, latched
var tutorial_skipped := false
var _since := 0.0                                 ## seconds on the current objective
var _hinted := {}
var _said := {}                                   ## radio lines and notes already delivered or dropped
var _queue: Array = []                            ## [id, text, not_before, give_up]
var _notes: Array = []                            ## [id, text, give_up]: first-time lines once the radio is gone, shown as notes
var _chapter_told := 1                            ## highest chapter announced
var _t := 0.0
var _focus_t := 0.0
var _sea_t := 0.0
var _elec_t := 0.0
var _room_ok_t := 0.0
var _deep_at := 0.0
var _objectives: Array = []
var _sig := ""
var _lists := {}                                  ## system name -> its list(), fresh for each pass over the objectives
var _placed := {}                                 ## "system:id" already put on the map by an objective this session
var _card: CanvasLayer
var _card_box: Control
var _card_title: Label
var _card_meta: Label
var _card_text: Label
var _card_foot: Label
var _card_left := 0.0
var _card_at := Vector3.ZERO
var _card_leash := 4.5                            ## m the diver may move before the card goes away
var _checklist: Node3D
var _contact_end := 1857.0

func _ready() -> void:
	_objectives = _table()
	Events.game_saving.connect(_save); Events.game_loading.connect(_load)
	Events.device_used.connect(_on_device_used)
	Events.stowed.connect(func(_n: int, _l: int) -> void: facts["stowed"] = true)
	Events.boat_started.connect(func(_s: Structure, _first: bool) -> void: facts["started"] = true)
	Events.trial_done.connect(func(_s: Structure, _sheet: Dictionary) -> void: facts["trial"] = true)
	Events.crafted.connect(func(id: String, _n: int) -> void: facts["crafted_" + id] = true)
	Events.item_gained.connect(_on_item)
	Events.built.connect(_on_built)
	Events.discovered.connect(_on_discovered)
	Events.learned.connect(_on_learned)
	Events.docked.connect(func(_sub: Node, s: Structure) -> void: facts["docked_" + s.name] = true)

func start(is_new: bool) -> void:
	var h := Game.sys("hazards")
	if h and "storms" in h and not (h.storms as Array).is_empty(): _contact_end = float(h.storms[0][0])
	var sites := Game.sys("sites")
	if sites:
		if sites.has_signal("log_opened") and not sites.log_opened.is_connected(show_log): sites.log_opened.connect(show_log)
		var k: Node = sites.site("kestrel") if sites.has_method("site") else null
		if k and k.has_signal("ended") and not k.ended.is_connected(_on_ended): k.ended.connect(_on_ended)
	if Game.ui and Game.ui.has_signal("changed") and not Game.ui.changed.is_connected(_on_ui_changed): Game.ui.changed.connect(_on_ui_changed)
	if is_new:
		done.clear(); facts.clear(); _said.clear(); _queue.clear(); _notes.clear(); _hinted.clear(); _placed.clear()
		ending = ""; tutorial_skipped = false; _since = 0.0; chapter = 1; _chapter_told = 1
		if Game.creative or Game.flags.get("skip_tutorial", false): skip_tutorial(false)
		else: _say("hello", "Marigold to lander. You are down and level, seabed at %d metres, pool open. Your air monitor is on the wall by the locker. Read it before anything else." % roundi(-WorldGen.height(0.0, 0.0)), 5.0)
	_make_checklist()
	_t = 0.0

func chapter_title() -> String: return CHAPTERS[clampi(chapter, 1, CHAPTERS.size()) - 1]

# ---- the list -----------------------------------------------------------------------------------------------------------
## Each step: id, title, text (String or Callable -> String), check (Callable -> bool); `ch` (chapter) is added here.
## Optional: lesson (skippable), when (Callable -> bool, skipped while false: a missing system, a choice not made),
## brief (String or Callable: the text for the card on the HUD, one or two short sentences; without it the text),
## count (Callable -> [now, goal]), pos (Callable -> Vector3), hear ([system, id]: put on the map when the step comes up),
## drawings (blueprints whose wrecks are put on the map when the step comes up), lifts (once done, the unfinished steps of earlier chapters are left behind, lessons excepted), hint, after (seconds before the hint).
func _table() -> Array:
	var out: Array = []
	var parts: Array = [_survive(), _look_around(), _deeper(), _haldane(), _kestrel()]
	for i in parts.size():
		for o: Dictionary in parts[i]: o["ch"] = i + 1; out.append(o)
	return out

func _survive() -> Array:
	var k := func(a: String) -> String: return InputActions.key_name(a)
	return [
		{"id": "gauge", "brief": "Look at the air monitor, the small screen above the battery, or open it with %s." % k.call("interact"), "lesson": true, "pos": _home_if_out, "title": "Read the air", "text": "The air monitor is the small screen on the long wall, above the battery. Look at it, or open it with %s. Done this before? The checklist by the pool skips the lessons." % k.call("interact"),
			"hint": "Oxygen, carbon dioxide and pressure are the three numbers that matter in here.", "after": 45.0, "check": func() -> bool: return facts.has("gauge")},
		{"id": "air", "brief": "Open the oxygen feed by the pool with %s. It keeps the air in here fit to breathe." % k.call("interact"), "lesson": true, "pos": _home_if_out, "title": "Keep the air", "text": func() -> String: return "Plain air at this depth would hold %d kPa of oxygen, and above 50 the lungs slowly burn. The oxygen feed by the pool keeps the room at %d kPa from the tank in the workshop. Open the feed with %s and look at how it is set." % [roundi(_lander_kpa() * 0.21), roundi(Starter.PP_O2), k.call("interact")],
			"hint": "The feed is on Hold oxygen at 35 kPa: it only adds oxygen, the scrubber takes the CO2. The tank must stay above the room's pressure, so watch its gauge.", "after": 60.0,
			"check": func() -> bool: return facts.has("feed")},
		{"id": "helmet", "lesson": true, "title": "Helmet on", "text": "The pool is open to the sea. Put the helmet on before you go in: %s." % k.call("helmet"),
			"check": func() -> bool: return facts.has("helmet")},
		{"id": "dive", "lesson": true, "title": "Into the water", "text": "Drop through the moon pool and swim out under the lander.",
			"hint": "The pool is the square of water at the window end. Walk into it.", "after": 60.0, "check": func() -> bool: return facts.has("dived")},
		{"id": "ore", "lesson": true, "title": "Cut ore", "pos": func() -> Vector3: return _ore_pos(["ore_iron", "ore_copper"], 70.0),
			"text": "Take the cutter in hand and hold %s on the marked rock. Iron makes steel, copper makes wire. Bring as much as you like, the pockets are deep." % k.call("primary"),
			"hint": "The mark on the compass is the nearest iron or copper. The scanner finds the next one: press %s with it in hand." % k.call("secondary"), "after": 90.0, "check": func() -> bool: return facts.has("ore")},
		{"id": "smelt", "brief": "Turn ore into steel plate or copper wire at the arc smelter.", "lesson": true, "title": "Smelt it", "pos": _home_if_out,
			"text": "Back up through the pool. The arc smelter at the far end turns ore into steel plate and copper wire: open it with %s. A few pieces are enough for now, the battery is small." % k.call("interact"),
			"check": func() -> bool: return facts.has("crafted_steel_plate") or facts.has("crafted_copper_wire") or facts.has("crafted_glass") or facts.has("crafted_titanium_plate")},
		{"id": "stow", "brief": "Look at locker 04 and press %s. Everything off the hotbar goes in." % k.call("alt_interact"), "lesson": true, "title": "Put it away", "pos": _home_if_out, "text": "Look at locker 04, by the air monitor, and press %s. Everything off the hotbar goes away at once." % k.call("alt_interact"),
			"hint": "The hotbar and what you wear stay with you. The builder and the fabricator take what they need from the lockers.", "after": 60.0,
			"check": func() -> bool: return facts.has("stowed")},
		{"id": "frame", "brief": "Open the build menu with %s and put a current turbine on the seabed by the lander." % k.call("build_menu"), "lesson": true, "title": "A turbine frame", "text": "The battery lasts about half an hour. Open the build menu with %s, pick the current turbine and put its frame on the seabed close to the lander." % k.call("build_menu"),
			"hint": func() -> String: return "The frame takes %s. Close to the lander it comes straight from locker 04. Pick flat ground clear of the reef." % _cost_words(Assembly.frame_cost("turbine_small")),
			"check": func() -> bool: return _turbine() != null},
		{"id": "fit", "lesson": true, "title": "Fit the turbine", "text": _fit_text, "count": _fit_count, "pos": _turbine_pos,
			"hint": "The amber shapes in the frame are the parts it wants. Any order. A part never gets lost.", "after": 90.0,
			"check": func() -> bool: var t := _turbine(); return t != null and Assembly.missing(t).is_empty()},
		{"id": "spin", "brief": "Hold the welder on the frame until the casing closes.", "lesson": true, "title": "Weld it shut", "pos": _turbine_pos, "text": "Both parts are in. With the welder in hand, look at the frame and hold the button until the casing closes.",
			"check": func() -> bool: return _any_device(TURBINES) != null},
		{"id": "wire", "lesson": true, "title": "Wire it in", "pos": _turbine_pos, "text": "Run a cable from the turbine to the lander's battery: build menu, %s, power cable. Click the turbine's socket, swim in, click the battery." % k.call("build_menu"),
			"hint": "Cable costs a wire per metre. If the wire runs out, smelt copper ore. The turbine rests at slack water, so give it a minute.", "after": 120.0, "check": func() -> bool: return facts.has("wired")},
		{"id": "room", "lesson": true, "title": "A room of your own", "text": _room_text, "count": _room_count, "pos": _room_pos,
			"hint": "Quicker still: the build menu's Ready-made page has a Dry room: two cells with door, lamp and vent, already dry, with good air.", "check": func() -> bool: return not _own_rooms().is_empty()},
		{"id": "drain", "lesson": true, "title": "Drain it", "text": func() -> String: return _drain().text, "count": func() -> Array: return [_drain().done, 5], "pos": func() -> Vector3: return _drain().pos,
			"check": func() -> bool: return facts.has("drained")},
		{"id": "breathe", "lesson": true, "pos": _room_if_out, "title": "Make it breathable", "text": _breathe_text,
			"check": func() -> bool: return facts.has("breathable")},
		{"id": "pressure", "brief": "Sea pressure suits most rooms: do nothing and it counts in a minute. The journal tells what one atmosphere takes.", "lesson": true, "title": "Choose a pressure", "text": "The room is at sea pressure now: the hull carries nothing, and you breathe deep gas. If that suits you, do nothing, it counts in a minute. For one atmosphere, with no bends but the whole sea on the plates, close the doors, set the vent to Empty room and put an overboard vent on its pipe.",
			"check": func() -> bool: return facts.has("choice")},
		{"id": "bends", "brief": "Wait out the ceiling before the inner door opens. An airlock controller does it for you.", "lesson": true, "title": "Coming up slowly", "when": func() -> bool: return facts.get("choice", "") == "one",
			"text": "Going from the sea into one atmosphere is a decompression. Watch the ceiling on the HUD and wait it out before the inner door opens. An airlock controller does the waiting for you.",
			"check": func() -> bool: return facts.has("decompressed")},
		{"id": "airlock", "lesson": true, "title": "An airlock", "when": func() -> bool: return facts.get("choice", "") == "one",
			"text": "A small room with two doors and an airlock controller passes you between sea pressure and one atmosphere without flooding anything.",
			"check": func() -> bool: return _any_device(["airlock_panel"]) != null},
		{"id": "electrolyser", "brief": "Build an electrolyser in your room. Oxygen to the tank, hydrogen overboard.", "lesson": true, "pos": _room_if_out, "title": "Make oxygen", "text": "An electrolyser splits water into oxygen and hydrogen. The lander has no floor to spare, so it goes in your room. Pipe the oxygen into the lander's tank and the hydrogen overboard. Hydrogen kept indoors burns.",
			"hint": "Oxygen outlet to the lander's oxygen tank, hydrogen outlet to an overboard vent on an outside wall. It needs power as well.", "after": 120.0, "check": func() -> bool: return facts.has("electrolysis")},
		{"id": "lime", "brief": "Bake coral lime into scrubber cartridges at a chemistry bench.", "lesson": true, "title": "Soda lime", "text": "The scrubber eats a cartridge every two hours or so. Bake your own: two coral lime make one at a chemistry bench, and the bench goes in your room.",
			"pos": func() -> Vector3: return Vector3.INF if _stock("coral_lime") >= 2 else _ore_pos(["coral_lime"], 90.0),
			"hint": "The bench takes glass, smelted from quartz sand. Drinking water runs out as well: a desalinator makes it from the sea.", "after": 120.0,
			"check": func() -> bool: return facts.has("crafted_soda_lime")},
	]

func _look_around() -> Array:
	var k := func(a: String) -> String: return InputActions.key_name(a)
	var sink := func() -> Vector3: return _cave_pos("sink")
	return [
		{"id": "journal", "brief": "Open it with %s. Goals, places, plans and logs are kept there." % k.call("journal"), "lesson": true, "title": "The journal", "when": func() -> bool: return _ui_has("journal"),
			"text": func() -> String: return "Open the journal with %s. It keeps the goal, the places you have heard of, the plans you have found and the logs you have read.%s" % [k.call("journal"), " The Sink is on its Places page." if _has_cave("sink") else ""],
			"check": func() -> bool: return facts.has("journal")},
		{"id": "sink", "brief": func() -> String: return "Dive to the blue hole on the shelf, %s, %d\u00a0m down." % [_where(_cave_pos("sink")), _depth_of(_cave_pos("sink"))], "title": "The Sink", "when": func() -> bool: return _has_cave("sink"), "pos": sink, "hear": ["caves", "sink"],
			"text": func() -> String: return "A blue hole on the shelf, %s, %d\u00a0m down. A cave team dived it in 1975 and one of them never came up. Their line still runs down from the rim." % [_where(_cave_pos("sink")), _depth_of(_cave_pos("sink"))],
			"hint": "The rim is a ring of pale sand round a dark hole. The compass shows the way.", "check": func() -> bool: return _cave_found("sink")},
		{"id": "diver", "brief": "Find the diver's remains by the line at the rim, and the case on the belt.", "title": "The diver", "when": func() -> bool: return _has_cave("sink"), "pos": _sink_spot.bind("remains"),
			"text": "The diver's remains lie by the line at the rim. Cave divers carried their drawings with them, in a case on the belt.",
			"hint": "Search along the fixed line where it goes over the edge.", "check": func() -> bool: return _has_bp("bp_scooter")},
		{"id": "reel", "brief": "Tie a guide reel to the rock outside the cave and run the line in with you.", "lesson": true, "title": "A line home", "when": func() -> bool: return _has_cave("sink") and Registry.items.has("reel"), "pos": _sink_spot.bind("stake"),
			"text": "Inside a cave there is no straight up, and kicked silt hides the way back. Tie a guide reel off on the rock outside and run it in with you. Reels are made at the fabricator.",
			"hint": "Use the reel on rock to tie off. Its option key winds the line in and pulls you home along it.", "check": func() -> bool: return facts.has("reel")},
		{"id": "salvage", "title": "A better part", "when": _salvage_exists, "pos": _salvage_pos,
			"text": func() -> String: return _salvage_text(k.call("interact")),
			"hint": "A small part goes in your pockets. A heavy one needs a lift bag.",
			"check": _salvage_home},
		{"id": "bench", "brief": "Build a research bench. It reads damaged data tapes into plans.", "pos": _home_if_out, "title": "A research bench", "when": func() -> bool: return Registry.devices.has("research_bench"),
			"text": "Damaged data tapes turn up in crates, wrecks and caves. A research bench at home reads them into plans. Build one: build menu, %s." % k.call("build_menu"), "drawings": NEAR_PLANS,
			"check": func() -> bool: return _any_device(["research_bench"]) != null},
		{"id": "tape", "title": "Read a tape", "when": func() -> bool: return Registry.devices.has("research_bench"),
			"drawings": NEAR_PLANS, "pos": func() -> Vector3: return Vector3.INF if _has_item("data_tape") else _near_find().get("pos", Vector3.INF),
			"text": func() -> String: return _tape_text(k.call("alt_interact")),
			"hint": "The journal counts the tapes you carry.", "check": func() -> bool: return facts.has("tape")},
	]

func _deeper() -> Array:
	var sink := func() -> Vector3: return _cave_pos("sink")
	return [
		{"id": "trimix", "brief": "Fill a bottle with a helium mix and go below 60 m on it.", "lesson": true, "title": "Deep gas", "text": "Past 50 m nitrogen makes you slow and stupid; past 60 m the oxygen in air starts to poison. Fill a bottle with a helium mix and go below 60 m on it.",
			"hint": "The lander's bottle station fills from the room, and the room gas is a third helium: enough for the Sink, not for the vents. Cave divers left leaner bottles in boxes near the caves. A bottle's card says how deep it is good for.", "check": func() -> bool: return facts.has("trimix")},
		{"id": "deep_room", "brief": func() -> String: return "Fetch the rebreather from the deepest gallery of the Sink, about %d\u00a0m down." % _depth_of(_sink_cache()), "title": "The deep room", "when": func() -> bool: return _has_cave("sink"), "pos": sink,
			"text": func() -> String: return "The Sink team left a rebreather in the deepest gallery, about %d m down, with its drawings in the lid. Take deep gas, a light and a line." % _depth_of(_sink_cache()),
			"check": func() -> bool: return _has_bp("bp_rebreather")},
		{"id": "titanium", "brief": "Cut ilmenite, the heavy black sand on the slope, and smelt it.", "lesson": true, "title": "Titanium", "pos": _titanium_pos, "text": "Ilmenite is the heavy black sand on the slope south of the lander, from about 60 m down. It needs a cutter. Smelted, it makes hull plate good for 260 m at one atmosphere.",
			"check": func() -> bool: return facts.has("crafted_titanium_plate") or _has_item("titanium_plate")},
		{"id": "hull", "brief": "Put down the drydock marker and have a boat assembled there, or close a hull yourself.", "lesson": true, "title": "A hull in the yard", "text": "The vents are too deep and too cold to swim to in a plain suit. Go in a boat: put down the drydock marker, then let the yard assemble a design or close a hull round it yourself.",
			"hint": "Give it a small lock with an airlock controller. It lets the pressure off as fast as your blood allows and shows the time. A cabin at the pressure you dived to needs no wait until you leave it.",
			"check": _has_hull},
		{"id": "drive", "brief": "Put a thruster on the stern, fit its parts and weld it shut.", "lesson": true, "title": "Build the drive", "text": "A boat is pushed by thrusters. Put one on the stern, fit its motor, gearbox and propeller, then weld it shut.", "count": _drive_count, "pos": _boat_pos,
			"hint": "Parts are made at the fabricator. Or hold the button when placing, and it is built whole.", "after": 90.0,
			"check": func() -> bool: return _boat_device("thruster") != null},
		{"id": "start", "lesson": true, "title": "First start", "text": _start_text, "pos": _boat_pos,
			"hint": "The board on the drydock marker shows a lamp for each thing the boat needs. All green, then launch.",
			"check": func() -> bool: return facts.has("started")},
		{"id": "trial", "lesson": true, "title": "Sea trial", "text": "Drive her: full ahead, half a turn, ten metres down, then stop. The helm says what is wrong, if anything.",
			"hint": "The helm's window has Run a sea trial if you want it again.",
			"check": func() -> bool: return facts.has("trial") or facts.has("vents")},
		{"id": "vents", "brief": "Take the boat to the vent field below 200 m. The water there is too cold to swim.", "lesson": true, "title": "The vent field", "text": "Hot water and gas come out of the plain below 200 m: heat for a vent generator, helium for deep gas. Take the boat: the water there drains a plain suit in minutes.",
			"pos": func() -> Vector3: return _nearest_vent(), "check": func() -> bool: return facts.has("vents")},
		{"id": "tubes", "brief": func() -> String: return "Fetch the heated suit drawings from the lava tube, %s, %d\u00a0m down. Keep the helmet on." % [_where(_cave_pos("tubes")), _depth_of(_cave_pos("tubes"))], "title": "The lava tubes", "when": func() -> bool: return _has_cave("tubes"), "pos": func() -> Vector3: return _cave_pos("tubes"), "hear": ["caves", "tubes"],
			"text": func() -> String: return "A lava tube runs into the rock under the vent field, %s, %d\u00a0m down. Haldane's power house crew surveyed it in 1973 and left the heated suit drawings in a warm room off a side branch. The high chamber holds vent gas: keep the helmet on. Park at the mouth, breathe lean gas on the rebreather, and be back aboard before the cold sets in. The water by the glowing seeps is warm: recover there." % [_where(_cave_pos("tubes")), _depth_of(_cave_pos("tubes"))],
			"check": func() -> bool: return _has_bp("bp_thermal")},
	]

func _haldane() -> Array:
	var town := func() -> Vector3: return _site_pos("city")
	var is_town := func() -> bool: return _site("city") != null
	return [
		{"id": "haldane", "brief": func() -> String: return "Go to the mining town at the foot of the slope, %s, %d\u00a0m down." % [_where(_site_pos("city")), _site_depth("city")], "title": "Haldane", "when": is_town, "pos": town, "hear": ["sites", "city"], "lifts": true,
			"text": func() -> String: return "Northline's mining town lies on the plain at the foot of the slope, %s, %d\u00a0m down. It was shut after a gas blowout in 1976. KESTREL's crew used it for spares." % [_where(_site_pos("city")), _site_depth("city")],
			"check": func() -> bool: return _site_get("city", "found") == true},
		{"id": "power", "title": "Power for Haldane", "when": is_town, "pos": town, "count": func() -> Array: return [_town_steps(), 4],
			"text": func() -> String: return _town_power_text(),
			"check": func() -> bool: return facts.has("haldane_power") or _town_running()},
		{"id": "plans", "brief": "Open three plan chests: power house, workshop and materials lab.", "title": "The town's drawings", "when": is_town, "pos": town, "count": func() -> Array: return [_town_plans(), TOWN_PLANS.size()],
			"text": "Three plan chests: the seabed reactor in the power house, the remote vehicle in the workshop, syntactic composite in the materials lab. The lab door is held by its actuator until the lab has power.",
			"hint": "Each building has a breaker beside its way in. If a closed breaker stays dead, the main cable is cut somewhere.", "check": func() -> bool: return _town_plans() >= TOWN_PLANS.size()},
	]

func _kestrel() -> Array:
	return [
		{"id": "logs", "title": "What happened here", "text": "There are wrecks along the canyon, and papers in them. Read what they left.", "pos": _trail_pos,
			"count": func() -> Array: return [_trail_read(), 6], "check": func() -> bool: return _trail_read() >= 6 or _log("wren_letter") or _log("post_tape")},
		{"id": "junction", "brief": func() -> String: return "Close the breaker at the cable junction, %d\u00a0m down the canyon." % _site_depth("junction"), "title": "The shore cable", "text": func() -> String: return "The power cable to KESTREL was isolated at a junction %d m down the canyon. Close the breaker." % _site_depth("junction"),
			"pos": func() -> Vector3: return _site_pos("junction"), "check": func() -> bool: return _site_get("junction", "closed") == true},
		{"id": "reach", "brief": func() -> String: return "Reach the station at the bottom of the trench, %d\u00a0m down. A one-atmosphere boat is the easy way." % _site_depth("kestrel"), "title": "KESTREL", "lifts": true, "text": func() -> String: return "The station is at the bottom of the trench, %d m down. A diver needs heliox and a slow way up. A one-atmosphere boat with a docking collar does not, but only composite hull holds a dry room that deep. Its strobe still flashes." % _site_depth("kestrel"),
			"pos": func() -> Vector3: return _site_pos("kestrel"), "check": func() -> bool: return _site_get("kestrel", "reached") == true},
		{"id": "restore", "brief": "Bring power to KESTREL: the shore cable, a docked boat or a machine of your own.", "title": "Power and air", "text": "With power, KESTREL's scrubber and oxygen feed clean the hall by themselves. The shore cable, a docked boat or anything you build will do it.",
			"pos": func() -> Vector3: return _site_pos("kestrel"), "check": func() -> bool: return facts.has("restored")},
		{"id": "choose", "brief": "Call the shore from the radio room, or knock three times on the pot and let them out.", "title": "Your call", "text": "Call the shore on the handset in the radio room, or knock three times on the pot and let them out.",
			"pos": func() -> Vector3: return _site_pos("kestrel"), "check": func() -> bool: return ending != ""},
		{"id": "after", "brief": "Some drawings are still out there. The journal's Blueprints page says where.", "title": "Still out there", "when": func() -> bool: return ending != "", "text": "The hall is safe and the sea is still there. Some drawings have not been found: the journal's Blueprints page says where people last had them.",
			"count": func() -> Array: return _plans_known(), "check": func() -> bool: var n := _plans_known(); return int(n[0]) >= int(n[1])},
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
	_lists.clear()
	_latch_world()
	var p := Game.player
	if p == null or not is_instance_valid(p): return
	var m: Medium = p.get("medium"); var suit: Suit = p.get("suit"); var body: Physiology = p.get("physio")
	var at := (p as Node3D).global_position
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
		if m.wet and m.comp == null and -at.y > 60.0 and suit and suit.gear.get(suit.active_tank, {}).has("id") and suit.bottle_share(suit.active_tank, Defs.Gas.HE) > 0.1: facts["trimix"] = true
		if not facts.has("pocket") and m.in_pocket() and not m.wet:
			facts["pocket"] = true
			_moment("pocket", "Trapped gas. Old pockets go stale: read the oxygen and CO2 before the helmet comes off.")
	if not facts.has("vents"):
		var v := _nearest_vent()
		if v != Vector3.INF and v.distance_to(at) < 28.0: facts["vents"] = true
	var k := _site("kestrel")
	if k and not facts.has("restored") and k.has_method("powered") and k.powered() and k.air_good(): facts["restored"] = true
	var caves := Game.sys("caves")
	if caves and caves.has_method("inside"):
		if not facts.has("cave_in") and caves.inside(at):
			facts["cave_in"] = true
			_moment("cave", "No daylight in there and no straight up. Turn back when a third of your gas is gone.")
		if not facts.has("reel") and _reel_in_cave(caves): facts["reel"] = true

## What can be read off the world wherever the diver is: a tape read at the bench, the town's lights.
func _latch_world() -> void:
	if not facts.has("tape"):
		for d in _devices(["research_bench"]): if int(d.state.get("read", 0)) > 0: facts["tape"] = true
	if not facts.has("town_lit"):
		var town := _site("city")
		if town and town.get("found") == true and town.has_method("lit_count") and int(town.lit_count()) > 0:
			facts["town_lit"] = true; Sfx.music("town_lights", 4.0)
			_moment("lights", "Haldane has lights again, for the first time since 1976.")

## A guide line laid at least ten metres, its free end inside a cave.
func _reel_in_cave(caves: Node) -> bool:
	var gw: Node = Game.world.get_node_or_null("GearWorld") if Game.world and is_instance_valid(Game.world) else null
	var lines: Variant = gw.get("lines") if gw else null
	if not lines is Array: return false
	for l: Variant in lines:
		if not (l is Object and is_instance_valid(l)): continue
		var e: Variant = (l as Object).get("end"); var pts: Variant = (l as Object).get("points")
		if e is Vector3 and pts is PackedVector3Array and (pts as PackedVector3Array).size() > 0 and (pts as PackedVector3Array)[0].distance_to(e) > 10.0 and caves.inside(e): return true
	return false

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
	_lists.clear()
	_set_current(_walk())

func _walk() -> Dictionary:
	var lift := _lift()
	var now := {}
	for o: Dictionary in _objectives:
		var id: String = o.id
		if done.has(id): continue
		if o.has("when") and not (o.when as Callable).call(): continue
		var behind: bool = int(o.ch) < lift and not o.get("lesson", false)
		if (o.check as Callable).call():
			done[id] = true; _on_done(id, o, now.is_empty() and not behind)
			continue
		if now.is_empty() and not behind: now = o
	if _lift() > lift: return _walk()                # a place of a later chapter was just reached: choose again
	return now

## The highest chapter whose place the diver has reached (Haldane, KESTREL). Steps of earlier chapters, lessons excepted, are left behind.
## After the ending nothing is: what was passed by on the way comes back as the goal, and there is still something to do.
func _lift() -> int:
	var n := 0
	if ending != "": return n
	for o: Dictionary in _objectives: if o.get("lifts", false) and done.has(o.id): n = maxi(n, int(o.ch))
	return n

func _set_current(o: Dictionary) -> void:
	var id: String = o.get("id", "")
	if id != current.get("id", ""): _since = 0.0
	var c := {}
	if not o.is_empty():
		chapter = int(o.get("ch", chapter))
		if o.has("hear"): _put_on_map(o.hear)
		if o.has("drawings"): _mark_wrecks(o.drawings)
		var text: String = (o.text as Callable).call() if o.text is Callable else o.text
		c = {"id": id, "title": o.title, "text": text, "progress": 0.0, "goal": 0.0, "chapter": chapter, "chapter_title": chapter_title()}
		if o.has("brief"): c["brief"] = (o.brief as Callable).call() if o.brief is Callable else o.brief
		if o.has("count"): var n: Array = (o.count as Callable).call(); c.progress = float(n[0]); c.goal = float(n[1])
		if o.has("pos"):
			var at: Vector3 = (o.pos as Callable).call()
			if at != Vector3.INF: c["pos"] = at
		if o.has("hint") and _since > float(o.get("after", HINT_AFTER)):
			var hint: String = (o.hint as Callable).call() if o.hint is Callable else o.hint
			c.text = text + " " + hint
			if c.has("brief"): c.brief += " " + hint
			if not _hinted.has(id) and _safe(): _hinted[id] = true; _toast(hint, "info")
	current = c
	if chapter > _chapter_told: _begin_chapter(chapter)
	var sig := "%s|%s|%s|%d" % [id, c.get("text", ""), c.get("progress", 0.0), chapter]
	if sig != _sig: _sig = sig; Events.objective_changed.emit(current)

## A new chapter: one line to say so, and what it needs on the map.
func _begin_chapter(n: int) -> void:
	_chapter_told = n
	_toast("Chapter %d: %s." % [n, chapter_title()], "info")
	match n:
		2:
			_tell_sink()
			if _has_cave("sink"): _put_on_map(["caves", "sink"])
		3: _mark_wrecks(DEEPER_PLANS)
		4: _moment("haldane", "Northline's old mining town is down on the plain at the foot of the slope. Shut since seventy-six. Your KESTREL people used it for spares.", true)

func _on_done(id: String, o: Dictionary, in_turn: bool) -> void:
	if in_turn and (not o.get("lesson", false) or not tutorial_skipped): _toast("Done: %s." % o.title, "good")
	match id:
		"gauge": _say("gauge", "Thirty-five kPa of oxygen and a third helium. Do not take that mix to the surface. The battery is small: half an hour of lamp and scrubber. Get a turbine in.", 2.0)
		"air": _say("air", "That tank is all the oxygen you have until you make your own. Weeks of breathing if nothing leaks.", 2.0)
		"dive": _say("dive", "Ore is on the reef you can see from the window. The smelter eats power, so smelt in batches.", 3.0)
		"wire": _say("wire", "Power on the turbine. It stops at slack water, four times a day. Keep some battery for those.", 2.0)
		"spin": _say("spin", "There it goes. That is the first machine down here you built yourself. Now run a cable to the battery.", 2.0)
		"salvage": _moment("salvage", "A part you could not have made. Hold it up to a finished machine that takes one, and swap it in.")
		"electrolyser": _say("electrolyser", "Oxygen of your own. That is the lander paid for.", 2.0)
		"room": _say("room", "Bigger than the lander already.", 2.0)
	if id == "titanium" or id == "hull": _toast_once("trail", "The wrecks along the canyon may hold what you need. The supply boat went down at the shelf edge.")

func skip_tutorial(tell := true) -> void:
	tutorial_skipped = true
	for o: Dictionary in _objectives: if o.get("lesson", false): done[o.id] = true
	_queue = _queue.filter(func(q: Array) -> bool: return q[0] in ["hello", "sink"])
	if tell: _toast("Lessons skipped. The lander, the canyon and KESTREL are yours.", "info")
	if _checklist and is_instance_valid(_checklist): _checklist.queue_free(); _checklist = null
	_advance()

# ---- radio --------------------------------------------------------------------------------------------------------------
func radio_up() -> bool: return Sim.time < _contact_end

func _say(id: String, text: String, delay := 0.0) -> void:
	if _said.has(id) or not radio_up(): return
	_said[id] = true; _queue.append([id, text, Sim.time + delay, Sim.time + delay + SAFE_TOO_LONG])

## The first time something happens: a line on the radio while Marigold is there, else a short note at a quiet moment.
## `radio_only` lines are Marigold's own and are not said at all once she has gone.
func _moment(id: String, text: String, radio_only := false) -> void:
	if _said.has(id): return
	if radio_up(): _say(id, text, 1.5); return
	if radio_only: return
	_said[id] = true; _notes.append([id, text, Sim.time + SAFE_TOO_LONG * 2.0])

## Marigold's story of the Sink: the first place worth the swim, told while there is still someone on the radio.
func _tell_sink() -> void:
	if _said.has("sink") or not radio_up() or not _has_cave("sink"): return
	var opener := "One more thing, for later." if _said.has("hello") else "Marigold to lander."
	_say("sink", "%s There is a blue hole on the shelf: the Sink. A cave team dived it in seventy-five. One of them went in on the last dive and never came up. Their line is still in it. It is on your map now." % opener, 3.0)

func _radio() -> void:
	var t := Sim.time
	if t > 1440.0 + 70.0: _say("recall", "Northline wants us back in port ahead of the weather. They say a boat will come out for you next week. Keep the lander charged.")
	if t > _contact_end - 200.0: _say("leaving", "Weather is coming early. We are leaving station now. The buoy will warn you before it reaches you. Marigold out.")
	if t >= _contact_end and not _said.has("gone"):
		_said["gone"] = true; _queue.clear(); Events.radio.emit("", "[Static. Marigold is gone from the channel.]")
	if t > 600.0 and radio_up() and done.has("dive") and not _said.has("sink"): _tell_sink()     # a quiet moment in the first hour
	if not _notes.is_empty():
		var n: Array = _notes[0]
		if t > float(n[2]): _notes.pop_front()
		elif _safe(): _notes.pop_front(); _toast(n[1], "info"); return
	if _queue.is_empty(): return
	var q: Array = _queue[0]
	if t < float(q[2]): return                                  # q[1] is the text
	if t > float(q[3]) or not radio_up(): _queue.pop_front(); return
	if not _safe(): return
	_queue.pop_front(); Events.radio.emit(SPEAKER, q[1])            # Sfx clicks the radio open itself
	if q[0] == "sink": _put_on_map(["caves", "sink"])

## Quiet enough to talk: alive, not short of breath or gas, nothing red on the body.
func _safe() -> bool:
	var p := Game.player
	if p == null or not is_instance_valid(p) or p.get("dead"): return false
	var body: Physiology = p.get("physio")
	if body:
		for w: Dictionary in body.warnings(): if int(w.get("level", 0)) >= 2: return false
	var m: Medium = p.get("medium"); var suit: Suit = p.get("suit")
	if m and suit and (m.comp == null or m.in_pocket()) and suit.gas_minutes(m) < 4.0: return false
	return true

func _on_discovered(id: String) -> void:
	if id == "knocks" and radio_up(): _say("knocks", "We have that on our hydrophone too, every evening at six. The office says it is machinery on the old KESTREL cable.", 4.0)
	if id == "site:supply_boat": _toast_once("corrie", "Her wheelhouse is open. Papers keep under water for a long time in a sleeve.")
	if id == "haldane_power": facts["haldane_power"] = true
	if id == "haldane_lit": _moment("all_lit", "All of Haldane, lit. You can see it from the slope now, if you ever need the way back.")
	if id == "haldane_base": _moment("town_base", "A dry floor at the bottom of the slope. Put a bed and a bottle station in it and the deep is a short swim.")
	if id.begins_with("log:"):
		_hears_from_log(id.trim_prefix("log:"))
		if id.begins_with("log:tape_"): facts["tape"] = true                 # a fragment read off a tape at the bench
	for c: String in ["sink", "tubes", "fissure"]:
		if id == c or id == "cave:" + c: facts["found_" + c] = true

func _on_learned(bp: String, from: String) -> void:
	if from == TAPE_FROM: facts["tape"] = true
	_moment("blueprint", "Drawings keep for years in a sleeve. Whatever they show can be made at home now, given the parts.", true)
	if bp == "bp_composite": _moment("composite", "Composite hull keeps a room dry at a thousand metres. KESTREL is at %d." % _site_depth("kestrel"))

func _on_ui_changed() -> void:
	var ui := Game.ui
	if ui == null or not ui.has_method("top"): return
	var w: Variant = ui.call("top")
	if w is Object and is_instance_valid(w): if str((w as Object).get("id")) == "journal": facts["journal"] = true
	elif w == null: _objectives = _table()             # the keys named in the texts may have been changed in the settings

func _on_item(id: String, _n: int) -> void:
	if id.begins_with("ore_") or id in ["quartz_sand", "coral_lime", "sulfide_chunk"]: facts["ore"] = true
func _on_device_used(d: Device) -> void:
	if d and d.def_id == "wall_monitor": facts["gauge"] = true
	if d and d.def_id.begins_with("locker") and _pockets_bare(): facts["stowed"] = true     # nothing to put away counts as put away
	if d and d.structure == Sim.base and d.def_id in ["room_vent", "tank_gas", "gas_regulator"]: facts["feed"] = true
func _on_built(kind: String, id: String, _s: Structure) -> void:
	if kind == "device" and id == "chem_bench": facts["bench"] = true

# ---- built by hand ------------------------------------------------------------------------------------------------------
## Saves from before the assemblies: one step became several, and what was done stays done.
func _from_before_hands() -> void:
	if done.has("turbine"): for id in ["stow", "frame", "fit", "spin"]: done[id] = true
	if done.has("sub"): for id in ["hull", "drive", "start", "trial"]: done[id] = true
	if done.has("tape"): done["salvage"] = true
	if _boat_device("helm") != null: facts["started"] = true              # their boats load already started

## The diver's turbine, a finished one if there is one, else the frame with the most in it. null when there is none.
func _turbine() -> Device:
	var best: Device = null; var score := -1
	for s: Structure in _mine():
		for d: Device in s.devices.values():
			if not TURBINES.has(d.def_id): continue
			var n := 100 if d.finished() else d.fit.size() - Assembly.missing(d).size()
			if n > score: score = n; best = d
	return best
func _fit_count() -> Array:
	var t := _turbine()
	if t == null: return [0, 2]
	var want := Assembly.slots(t.def_id).size()
	return [want - Assembly.missing(t).size(), want]
## The next thing to do with the parts, wherever they are now. A part anywhere in the pockets is one key from the hand.
func _fit_text() -> String:
	var t := _turbine()
	if t == null: return "Put the turbine frame down again: build menu, %s." % InputActions.key_name("build_menu")
	var need := Assembly.missing(t)
	if need.is_empty(): return "Every part is in."
	var p := Game.player
	var inv: Inventory = p.get("inventory") if p and is_instance_valid(p) else null
	var held := "" if inv == null else str(p.held().get("id", "")) if p.has_method("held") else ""
	var carried := PackedStringArray(); var away := PackedStringArray(); var gone := PackedStringArray()
	var stores: Array = Stores.of(Sim.base)
	for type: String in need:
		var word := Registry.item_name(Assembly.standard(type)).to_lower()
		if Assembly.part_type(held) == type: return "Look into the frame and click to fit the %s." % word
		if inv and _holds_part(inv, type): carried.append(word)
		elif stores.any(func(v: Inventory) -> bool: return _holds_part(v, type)): away.append(word)
		else: gone.append(word)
	if not carried.is_empty(): return "Look at the frame and press %s to take the %s in hand." % [InputActions.key_name("interact"), carried[0]]
	if not away.is_empty(): return "Take the %s out of locker 04, by the air monitor." % " and the ".join(away)
	return "Make a %s at the fabricator." % gone[0]
static func _holds_part(inv: Inventory, type: String) -> bool:
	return inv.slots.any(func(s: Dictionary) -> bool: return not s.is_empty() and Assembly.part_type(s.id) == type)
static func _cost_words(cost: Dictionary) -> String:
	var out := PackedStringArray()
	for id: String in cost: out.append("%d %s" % [int(cost[id]), Registry.item_name(id).to_lower()])
	return ", ".join(out)
func _pockets_bare() -> bool:
	var p := Game.player
	var inv: Inventory = p.get("inventory") if p and is_instance_valid(p) else null
	if inv == null: return false
	for i in range(Stores.FIRST_SLOT, inv.slots.size()): if not inv.slots[i].is_empty(): return false
	return true

# ---- the first room -----------------------------------------------------------------------------------------------------
## What two cells against the lander take, with the door and the way out for the water.
const ROOM_STEEL := 23
const ROOM_PARTS := 2
const BUOY := "snorkel_buoy"

func _stock(id: String) -> int:
	var p := Game.player
	return Stores.count(p.get("inventory") if p and is_instance_valid(p) else null, Stores.of(Sim.base), id)
## What lies in the trays of the base's machines, finished or still being made.
func _in_trays(id: String) -> int:
	var n := 0
	for d: Device in Sim.base.devices.values() if Sim.base else []:
		if not d.state.get("queue") is Array: continue
		var tray := d.inventory(); if tray: n += tray.count(id)
		for job: Dictionary in d.state.queue: n += int((Registry.recipes.get(job.id, {}) as Dictionary).get("out", {}).get(id, 0)) * int(job.n)
	return n
func _room_short() -> int: return maxi(0, ROOM_STEEL - _stock("steel_plate"))
func _room_text() -> String:
	if facts.has("room_ready"): return "Go outside to the lander's pool end. Pick steel hull plate, press %s for a whole room and drag two cells out from the window. Then put a pressure door where the window is." % InputActions.key_name("alt_interact")
	var short := _room_short(); var tray := _in_trays("steel_plate"); var ore := maxi(0, short - tray - _stock("ore_iron"))
	if ore > 0: return "Two cells of hull with a door and a hatch take %d steel plate. You are %d short: cut %d more iron ore." % [ROOM_STEEL, short, ore]
	if short > 0 and short <= tray: return "The steel for the room is in the smelter. Take it out of the tray."
	if short > 0: return "Enough iron for a room of two cells. Smelt it to steel plate, %d more, a few at a time so the battery keeps up." % (short - tray)
	if _stock("mechanical_parts") < ROOM_PARTS: return "Steel enough. The door and the hatch take %d mechanical parts: make them at the fabricator from steel and wire." % ROOM_PARTS
	facts["room_ready"] = true                         # from here on the builder says what is missing: every plate laid is one less in the pockets
	return _room_text()
## Iron, steel, parts, and then the room itself.
func _room_count() -> Array:
	if facts.has("room_ready"): return [3, 4]
	var short := _room_short()
	return [0 if short > _stock("ore_iron") + _in_trays("steel_plate") else 1 if short > 0 else 2, 4]
func _room_pos() -> Vector3:
	return Vector3.INF if facts.has("room_ready") or _room_short() == 0 else _ore_pos(["ore_iron"], 90.0) if _room_short() > _stock("ore_iron") + _in_trays("steel_plate") else _home_if_out()

## The player's room that is still wet, and what draining it wants next: {done: 0..5, text, pos}.
func _drain() -> Dictionary:
	var r: Compartment = null
	for c: Compartment in _own_rooms(): if c.water >= c.volume * 0.05: r = c; break
	if r == null: return {"done": 0, "text": "Close the room again: hull plate on every open face.", "pos": Vector3.INF}
	var s := Sim.base; var at := s.to_world(Structure.cell_center(r.cells[0])); var use := InputActions.key_name("interact")
	var vent: Device = null; var buoy: Device = null; var pump := false
	for d: Device in s.devices.values():
		if not d.finished(): continue
		if d.def_id == "room_vent" and d.room() == r and (vent == null or _on_net(vent, 1, BUOY) == null): vent = d
		elif d.def_id == BUOY: buoy = d
		elif d.def_id == "bilge_pump" and d.room() == r: pump = true
	var way := _way_out(r)                             # 0 none, 1 shut, 2 open
	if pump: way = 2
	var wired := vent != null and _on_net(vent, 0, "battery") != null; var piped := vent != null and buoy != null and _on_net(vent, 1, BUOY) == buoy
	var aired := piped and _on_net(buoy, 0, "battery") != null
	var out := {"done": int(way > 0) + int(wired) + int(buoy != null) + int(piped) + int(aired), "text": "", "pos": at if _out_of(at) else Vector3.INF}
	var sea := ceili(Ocean.pressure(s.to_world(Vector3(0, r.y_min * Defs.CELL, 0)).y)) + 4
	if way == 0: out.text = "A new room is full of sea water, and the water needs a way out. Swap a floor plate for a floor hatch."
	elif vent == null: out.text = "Next, something to blow the water out with. Open the hatch from below with %s, swim in and hang an active vent on a wall." % use if way == 1 else "Hang an active vent on a wall in there. It blows air in and the water out."
	elif not wired: out.text = "Run a power cable from the vent to the lander's battery, or to any machine in there that has power."
	elif buoy == null:
		var need := 3 - _stock("polymer"); var crate := _polymer_crate()
		if need > 0 and crate: out.pos = crate.global_position; out.text = "The air comes from a surface buoy, and that takes 3 polymer. The supply boat has some in a crate on deck, %s, %d\u00a0m down." % [_where(out.pos), _depth_of(out.pos)]
		elif need > 0: out.text = "The air comes from a surface buoy. It takes %d more polymer: cook kelp at a chemistry bench." % need
		else: out.text = "Put a surface buoy on the seabed beside the room. It sends down plain air."
	elif not piped: out.text = "Run a gas pipe from the buoy's air outlet to the vent." if _on_net(vent, 1, "tank_gas") == null else "The vent is on the lander's oxygen, and that is too little to fill a room. Give it a pipe from the buoy instead."
	elif not aired: out.text = "The buoy has a compressor. Run a power cable from it to the vent."
	elif way == 1: out.text = "All joined up. Open the floor hatch, that is where the water leaves."
	elif vent.settings.mode != "Fill room" or float(vent.settings.target) < sea - 6: out.text = "Open the vent's window: Fill room, up to %.2f bar. That is a little more than the sea." % (sea / 100.0)
	elif not buoy.on or not vent.on or vent.powered < 0.3: out.text = "Everything is joined up, but there is no power. Look at the battery and the turbine. A crank helps at slack water."
	elif buoy.status.begins_with("Storm"): out.text = "The buoy is under in the storm. It goes on by itself when the weather is over."
	else: out.text = "Air goes in, water goes out: %d%% dry. It takes a few minutes. Good time to cut some quartz sand and coral lime." % (roundi((1.0 - r.water / r.volume) * 10.0) * 10)
	return out
## The first machine on `d`'s port `port` net whose id begins with `prefix`, or null.
static func _on_net(d: Device, port: int, prefix: String) -> Device:
	var n := d.net(port)
	if n: for e: Array in n.ports: if (e[0] as Device).def_id.begins_with(prefix): return e[0]
	return null
## Can water leave this room downwards? 0 no, 1 through a hatch that is shut, 2 now. An open door to the lander counts: its pool is a way out.
func _way_out(r: Compartment) -> int:
	var best := 0; var s := Sim.base
	for c: Vector3i in r.cells:
		for d: Vector3i in Structure.DIRS:
			var p: Panel3 = s.panels.get(Structure.face_key(c, d)); var other: Compartment = s.cell_comp.get(c + d)
			if p == null or other == r: continue
			if d == Vector3i.DOWN and other == null and (p.def.get("operable", false) or p.def.get("always_open", false)): best = maxi(best, 2 if p.open_area() > 0.1 else 1)
			elif other and p.open_area() > 0.1 and other.cells.has(Starter.CELLS[0]): best = 2
	return best
## The supply boat's crate that still holds polymer, or null.
func _polymer_crate() -> Node3D:
	var boat := _site("supply_boat")
	if boat and boat.get("loot") is Dictionary:
		for box: Variant in (boat.loot as Dictionary).values():
			if box is Node3D and is_instance_valid(box) and box.get("inv") is Inventory and (box.inv as Inventory).count("polymer") > 0: return box
	return null
## The new room is dry; why the monitor does not call it breathable yet.
func _breathe_text() -> String:
	var door := "Open the door to the lander and the two airs mix."
	for c: Compartment in _own_rooms():
		if c.water >= c.volume * 0.2: continue
		var o2 := c.partial(Defs.Gas.O2)
		if o2 > 60.0: return "Dry. But plain air is too rich this deep: %d kPa of oxygen, and 60 is the most. Switch the vent off. %s" % [roundi(o2), door]
		if o2 < 16.0: return "Dry, but there are only %d kPa of oxygen in there, and you need 16. %s" % [roundi(o2), door]
		if c.partial(Defs.Gas.CO2) >= 1.0: return "The air in there is stale: %.1f kPa of CO2, and 1 is the most. %s The scrubber does the rest." % [c.partial(Defs.Gas.CO2), door]
	return "The room needs 16 to 60 kPa of oxygen and under 1 kPa of CO2. %s" % door

# ---- marks ---------------------------------------------------------------------------------------------------------------
var _ore_at := {}                                 ## asked-for ores -> [Sim.time, pos]: the field is searched every few seconds, not twice a second
func _ore_pos(ids: Array, radius: float) -> Vector3:
	var key := str(ids); var last: Array = _ore_at.get(key, [])
	if not last.is_empty() and absf(Sim.time - float(last[0])) < 3.0: return last[1]
	var field := Game.sys("resources"); var p := Game.player as Node3D; var best := Vector3.INF
	if field and field.has_method("nearest") and p and is_instance_valid(p):
		for id: String in ids:
			var e: Dictionary = field.nearest(p.global_position, radius, id)
			if not e.is_empty() and p.global_position.distance_to(e.pos) < p.global_position.distance_to(best): best = e.pos
	_ore_at[key] = [Sim.time, best]
	return best
## Is the diver far enough from `at` for a mark to be of use?
func _out_of(at: Vector3, near := 8.0) -> bool:
	var p := Game.player as Node3D
	return p != null and is_instance_valid(p) and p.global_position.distance_to(at) > near
func _home_if_out() -> Vector3: return _home() if _out_of(_home(), 10.0) else Vector3.INF
## The room the player built, for goals that are done in it.
func _room_if_out() -> Vector3:
	var own := _own_rooms()
	if own.is_empty(): return _home_if_out()
	var at := Sim.base.to_world(Structure.cell_center((own[0] as Compartment).cells[0]))
	return at if _out_of(at) else Vector3.INF
func _turbine_pos() -> Vector3: var t := _turbine(); return t.world_pos() if t and _out_of(t.world_pos(), 6.0) else Vector3.INF
func _boat_pos() -> Vector3:
	for s: Structure in _boats(): if _out_of(s.xform.origin, 10.0): return s.xform.origin
	return Vector3.INF
## The nearest ilmenite once the diver is on the slope, else the place where the slope reaches 65 m.
func _titanium_pos() -> Vector3:
	var near := _ore_pos(["ore_titanium"], 60.0)
	if near != Vector3.INF: return near
	if not _ore_at.has("slope"):
		var at := _home()
		for i in 80:
			at.z += 10.0; at.y = WorldGen.height(at.x, at.z)
			if at.y < -65.0: break
		_ore_at["slope"] = at
	return _ore_at.slope
## The nearest canyon wreck not visited yet.
func _trail_pos() -> Vector3:
	var best := Vector3.INF; var home := _home()
	for id: String in TRAIL:
		if id == "kestrel" or _site(id) == null or _site_get(id, "found") == true: continue
		if home.distance_to(_site_pos(id)) < home.distance_to(best): best = _site_pos(id)
	return best

# ---- the boat -----------------------------------------------------------------------------------------------------------
func _boats() -> Array: return _mine().filter(func(s: Structure) -> bool: return s.kind == "sub")
func _has_hull() -> bool: return _boats().any(func(s: Structure) -> bool: return s.panels.size() >= 6)
## A finished machine aboard a boat whose id begins with `prefix`, or null.
func _boat_device(prefix: String) -> Device:
	for s: Structure in _boats():
		for d: Device in s.devices.values(): if d.def_id.begins_with(prefix) and d.finished(): return d
	return null
## Parts fitted in the best thruster frame, of how many.
func _drive_count() -> Array:
	var best: Array = [0, 3]
	for s: Structure in _boats():
		for d: Device in s.devices.values():
			if not d.def_id.begins_with("thruster") or d.finished(): continue
			var want := Assembly.slots(d.def_id).size(); var n := want - Assembly.missing(d).size()
			if n >= int(best[0]): best = [n, want]
	return best
func _start_text() -> String:
	var helm := _boat_device("helm")
	if helm == null: return "Give her a helm, ballast tanks and a battery, then launch her from the drydock marker."
	var b := SubBody.of(helm.structure)
	if b and b.clamped: return "Read the board on the drydock marker. When every lamp is green, launch her."
	return "Go aboard, sit down at the helm and hold %s to start her." % InputActions.key_name("primary")

# ---- salvage ------------------------------------------------------------------------------------------------------------
static func _is_salvage(id: String) -> bool: var t := Assembly.part_type(id); return t != "" and id != Assembly.standard(t)
## The nearest part still on its wreck that fits in the pockets, as the pois system knows it. {} when there is none.
func _nearest_part() -> Dictionary:
	var pois := Game.sys("pois")
	return pois.nearest_salvage(_home(), true) if pois and pois.has_method("nearest_salvage") else {}
func _salvage_exists() -> bool: return not _nearest_part().is_empty() or _salvage_home()
func _salvage_pos() -> Vector3:
	var part := _nearest_part()
	if part.is_empty(): return Vector3.INF
	_put_on_map(["pois", str(part.find_id)])
	return part.pos
## A salvage part brought home: in a locker, in a machine, or in the pockets back at the lander.
func _salvage_home() -> bool:
	for s: Structure in _mine():
		for d: Device in s.devices.values():
			for part: String in d.fit: if _is_salvage(part): return true
			var box := d.inventory()
			if box: for slot: Dictionary in box.slots: if not slot.is_empty() and _is_salvage(slot.id): return true
	var p := Game.player as Node3D
	if p == null or not is_instance_valid(p) or p.global_position.distance_to(_home()) > HOME_REACH: return false
	for slot: Dictionary in (p.get("inventory") as Inventory).slots: if not slot.is_empty() and _is_salvage(slot.id): return true
	return false

func _salvage_text(key: String) -> String:
	var text := "Wrecks hold parts nobody can make any more. Hold %s on one to unbolt it and bring it home" % key
	var part := _nearest_part()
	if part.is_empty(): return text + "."
	return "%s; the nearest is %s, %d\u00a0m down." % [text, _where(part.pos), _depth_of(part.pos)]

# ---- logs ---------------------------------------------------------------------------------------------------------------
func read_logs() -> Array:
	var s := Game.sys("sites")
	return s.logs_read() if s and s.has_method("logs_read") else []

## A log that names a place (`hears` in its entry) puts it on the map.
func _hears_from_log(id: String) -> void:
	var s := Game.sys("sites")
	if s == null or not s.has_method("log_entry"): return
	var e: Dictionary = s.log_entry(id)
	var names: Variant = e.get("hears", [])
	if not names is Array: return
	for x: Variant in names:
		var place := str(x)
		if _site(place) != null: _put_on_map(["sites", place])
		elif _has_cave(place): _put_on_map(["caves", place])
		else: _put_on_map(["pois", place])

## Shows a log on a card at the side of the screen. It goes away when you swim off or after a while.
func show_log(id: String) -> void:
	var s := Game.sys("sites")
	if s == null or not s.has_method("log_entry"): return
	var e: Dictionary = s.log_entry(id)
	if e.is_empty(): return
	var where: Node = s.site(str(e.get("site", ""))) if s.has_method("site") else null
	var from: String = where.title if where else _place_name(str(e.get("site", "")))
	var foot := "%s%d of %d read." % ["Found at %s.   " % from if from != "" else "", read_logs().size(), int(s.log_count())]
	var text := str(e.get("text", ""))
	_show_card(e.get("title", ""), "%s  ·  %s" % [e.get("author", ""), e.get("date", "")], text, foot, clampf(9.0 + text.length() * 0.07, 12.0, 40.0), 4.5)

## The name of a cave or a find, "" when it is neither.
func _place_name(id: String) -> String:
	var c := _cave(id)
	if not c.is_empty(): return str(c.get("title", c.get("name", "")))
	for e: Variant in _list("pois"): if e is Dictionary and str(e.get("id", "")) == id: return str(e.get("name", ""))
	return ""

func _show_card(title: String, meta: String, text: String, foot: String, seconds: float, leash: float) -> void:
	if _card == null: _make_card()
	_card_title.text = title; _card_meta.text = meta; _card_text.text = text; _card_foot.text = foot
	_card_left = seconds; _card_leash = leash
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
	if Game.player and (Game.player as Node3D).global_position.distance_to(_card_at) > _card_leash: _card_left = minf(_card_left, 0.4)
	if Game.state == Game.State.PLAYING: _card_left -= dt
	_card_box.modulate.a = clampf(_card_left / 0.4, 0.0, 1.0)
	if _card_left <= 0.0 or gone: _card.visible = false

# ---- the end ------------------------------------------------------------------------------------------------------------
func _on_ended(kind: String) -> void:
	if ending != "":
		_toast("The shore answers. A saturation ship will be over KESTREL in six days." if kind == "radio" else "Ruth and Dag are out of the pot.", "good")
		return
	ending = kind; done["choose"] = true; _advance(); Sfx.music("ending", 5.0)
	await get_tree().create_timer(3.5).timeout
	_show_end(kind)

## The last page: a paper card like any log, beside the diver. The game does not stop for it.
func _show_end(kind: String) -> void:
	var title := "Ring the surface" if kind == "radio" else "Three knocks"
	var body := ("The set hums, finds the shore frequency and holds it. A coast station answers on the second call. You read out the depth, the pressure in the hall and two names. There is a long gap on the line.\n\nA saturation ship can be over KESTREL in six days. Somebody at Northline will have to explain the last three months.\n\nSix days. You have the power to give them that."
		if kind == "radio" else
		"The pot door swings into the hall. Ruth Okafor comes out first, slowly, holding the frame. Dag Ruud sits down on his bunk and says nothing for a while.\n\nNobody on the surface knows yet. That can wait for the radio, or a boat, or for you.\n\nAt six that evening Ruth knocks on the hull out of habit. Three knocks.")
	var rec: Node = Rec.it
	var sites := Game.sys("sites")
	var stats := "Day %d   ·   deepest %d m   ·   %d of %d logs" % [Game.day(), int(rec.get("deepest")) if rec else 0, read_logs().size(), int(sites.log_count()) if sites and sites.has_method("log_count") else 0]
	_show_card(title, "KESTREL, %d m" % _site_depth("kestrel"), body, stats, END_CARD, 12.0)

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
		story._toast("Air, the oxygen feed, helmet, water. Ore, smelter, locker. A turbine: frame, parts, weld, cable. A room of your own, then oxygen and lime. Later: the journal, a guide reel, salvage, deep gas, titanium, a boat and the vents.", "info")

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
## Papers read at the canyon sites: what the KESTREL trail counts.
func _trail_read() -> int:
	var n := 0
	for e: Dictionary in read_logs(): if TRAIL.has(str(e.get("site", ""))): n += 1
	return n

## A system's list() of places, asked once per pass. [] when the system is missing.
func _list(sys_name: String) -> Array:
	if _lists.has(sys_name): return _lists[sys_name]
	var out: Array = []
	var s := Game.sys(sys_name)
	if s and s.has_method("list"):
		var got: Variant = s.call("list")
		if got is Array: out = got
	_lists[sys_name] = out
	return out
func _cave(id: String) -> Dictionary:
	for e: Variant in _list("caves"): if e is Dictionary and str((e as Dictionary).get("id", "")) == id: return e
	return {}
func _has_cave(id: String) -> bool: return not _cave(id).is_empty()
func _cave_pos(id: String) -> Vector3:
	var at: Variant = _cave(id).get("pos")
	return at if at is Vector3 else Vector3.INF
## Where the case with the rebreather lies: the Sink's deepest gallery.
## A place of the Sink on the map: the mark goes on the thing itself, not over the middle of the hole.
static func _sink_spot(id: String) -> Vector3: return (WorldGen.cave("sink").get("spots", {}) as Dictionary).get(id, Vector3.INF)
static func _sink_cache() -> Vector3: return (WorldGen.cave("sink").get("spots", {}) as Dictionary).get("cache", Vector3.INF)
func _cave_found(id: String) -> bool: return facts.has("found_" + id) or bool(_cave(id).get("found", false))
## Puts a place named by [system, id] on the map as heard of (once per session; hear() is harmless again after a load).
func _put_on_map(place: Array) -> void:
	var key := "%s:%s" % [place[0], place[1]]
	if _placed.has(key): return
	var s := Game.sys(str(place[0]))
	if s == null or not s.has_method("hear"): return
	_placed[key] = true; s.call("hear", str(place[1]))

## Wrecks known to hold drawings the diver does not have yet go on the map, with one short note.
func _mark_wrecks(plans: Array) -> void:
	var pois := Game.sys("pois")
	if pois == null or not pois.has_method("holding"): return
	var n := 0
	for bp: String in plans:
		if _has_bp(bp): continue
		var id := str(pois.holding(bp))
		if id == "" or _placed.has("pois:" + id): continue
		_put_on_map(["pois", id]); n += int(_placed.has("pois:" + id))
	if n > 0: _toast_once("wrecks_" + str(plans[0]), "New on your map: %s with drawings aboard." % ("a wreck" if n == 1 else "%d wrecks" % n))
## The nearest place on the map worth searching: heard of, not visited, no deeper than 100 m. {} when there is none.
func _near_find() -> Dictionary:
	var home := _home(); var best := {}; var far := INF
	for e: Variant in _list("pois"):
		if not e is Dictionary or not e.get("heard", false) or e.get("found", false) or not e.get("pos") is Vector3: continue
		var at: Vector3 = e.pos
		if at.y > -100.0 and home.distance_to(at) < far: far = home.distance_to(at); best = e
	return best
func _tape_text(key: String) -> String:
	if _has_item("data_tape"): return "Load a data tape into the bench with %s. It reads one tape in three minutes, on power." % key
	var e := _near_find()
	var where := "" if e.is_empty() else " Try %s, %s, %d\u00a0m down." % [str(e.get("name", "the nearest wreck")), _where(e.pos), _depth_of(e.pos)]
	return "Find a data tape and load it into the bench with %s. Crates and lockers in wrecks often hold one.%s" % [key, where]
## [blueprints known, blueprints there are].
func _plans_known() -> Array:
	var all: Array = Progress.all_blueprints(); var n := 0
	for bp: String in all: n += int(_has_bp(bp))
	return [n, all.size()]

## A blueprint found (creative knows everything already).
func _has_bp(bp: String) -> bool: return Game.creative or Game.known.has(bp)
func _ui_has(window: String) -> bool: return Game.ui != null and Game.ui.has_method("has_window") and bool(Game.ui.call("has_window", window))

# ---- Haldane ---------------------------------------------------------------------------------------------------------
## Turbine stages mended, plus the well valve: 0 to 4.
func _town_steps() -> int:
	var town := _site("city")
	if town == null: return 0
	var n := 0
	var fixed: Variant = town.get("fixed")
	if fixed is Dictionary: for st: Variant in fixed: n += int(bool(fixed[st]))
	if town.get("bore_open") == true: n += 1
	return mini(n, 4)
func _town_running() -> bool:
	var town := _site("city")
	return town != null and town.has_method("generator_on") and bool(town.generator_on())
## What the turbine set still wants, read off the town itself: "Next: fit an exciter board (2 electronics)."
func _town_power_text() -> String:
	var town := _site("city")
	var next := str(town.next_stage()) if town and town.has_method("next_stage") else ""
	var do_: Variant = town.get("DO") if town else null; var needs: Variant = town.get("NEEDS") if town else null
	var want := "It needs a bearing, an exciter board and new windings."
	if next == "": want = "It is whole again."
	elif do_ is Dictionary and needs is Dictionary and (do_ as Dictionary).has(next) and (needs as Dictionary).get(next) is Dictionary:
		var parts := PackedStringArray(); var n: Dictionary = needs[next]
		for id: String in n: parts.append("%d %s" % [int(n[id]), Registry.item_name(id).to_lower()])
		want = "Next: %s (%s)." % [str(do_[next]).to_lower(), ", ".join(parts)]
	var valve := " The south well valve outside is open." if town and town.get("bore_open") == true else " Then open the south well valve outside to drive it."
	return "The turbine set in the power house was stripped for KESTREL's pumps. %s%s" % [want, valve]
func _town_plans() -> int:
	var n := 0
	for bp: String in TOWN_PLANS: n += int(_has_bp(bp))
	return n

# ---- where things are --------------------------------------------------------------------------------------------------
## The lander's pool: the fixed point every objective's directions are given from.
func _home() -> Vector3:
	return Sim.base.to_world(Structure.cell_center(Starter.CELLS[0])) if Sim.base else Vector3(0.0, WorldGen.START_Y, 0.0)
## "about 420 m north-east of the lander, bearing 045", rounded the way a chart gives it.
func _where(at: Vector3) -> String:
	if at == Vector3.INF: return "somewhere out there"
	var home := _home(); var d := Vector2(at.x - home.x, at.z - home.z)
	if d.length() < 60.0: return "close by the lander"
	var b := fposmod(rad_to_deg(atan2(d.x, -d.y)), 360.0)
	return "about %d\u00a0m %s of the lander, bearing %03d" % [int(snappedf(d.length(), 10.0)), POINTS[roundi(b / 45.0) % 8], roundi(b) % 360]
func _depth_of(at: Vector3) -> int: return 0 if at == Vector3.INF else int(snappedf(-at.y, 5.0))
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
	var p: Node3D = Game.player as Node3D if is_instance_valid(Game.player) else null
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
		for d: Device in s.devices.values(): if ids.has(d.def_id) and d.finished(): out.append(d)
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
	data["story"] = {"done": done.duplicate(), "facts": facts.duplicate(), "skipped": tutorial_skipped, "said": _said.duplicate(), "hinted": _hinted.duplicate(), "ending": ending, "since": _since,
		"queue": _queue.duplicate(true), "notes": _notes.duplicate(true), "chapter_told": _chapter_told, "v": VERSION}      # queued lines are already in _said

func _load(data: Dictionary) -> void:
	var d: Dictionary = data.get("story", {})
	done = (d.get("done", {}) as Dictionary).duplicate(); facts = (d.get("facts", {}) as Dictionary).duplicate()
	tutorial_skipped = bool(d.get("skipped", false)); _said = (d.get("said", {}) as Dictionary).duplicate(); _hinted = (d.get("hinted", {}) as Dictionary).duplicate()
	ending = str(d.get("ending", "")); _queue = (d.get("queue", []) as Array).duplicate(true); _notes = (d.get("notes", []) as Array).duplicate(true)
	_chapter_told = int(d.get("chapter_told", CHAPTERS.size()))     # a save from before the chapters: nothing to announce
	_placed.clear()
	if int(d.get("v", 0)) < VERSION and not d.is_empty(): _from_before_hands()
	_make_checklist(); _sig = ""; _advance()
	if not d.has("chapter_told"): _chapter_told = chapter
	_since = float(d.get("since", 0.0))                       # after _advance(): it starts the clock again for a "new" objective
