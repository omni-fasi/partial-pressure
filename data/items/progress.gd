extends RefCounted
## Progression: the damaged data tape, what each blueprint unlocks and where such things are found, and what the research bench reads
## off a tape next. Registry merges data(); everything else here is static and used by the bench, the journal, the build menu and the
## fabricator windows.
##   data()                       the data_tape item
##   ensure_locks()               gives ids that other files define the blueprint they belong to (LATE), unless they carry one already
##   all_blueprints()             every blueprint that unlocks something that exists, plus every one already known, in table order
##   unlocks(bp)  name_of(bp)  hint_of(bp)  made_at(bp)  hint_for(id)  locked(id)
##   next_research() -> {kind: "blueprint" | "log" | "none", id}       what the next tape will give (does not learn it)
##   research_left() -> int       blueprints and fragments still on tapes
##   read_log(id)  log_entry(id)  tape_logs_read()                     the fragments, through the sites system when it knows them

const TAPE := "data_tape"
const TAPE_FROM := "A data tape"
const TAPE_HINT := "Damaged data tapes hold plans like this. Read one at a research bench."
const SOMEWHERE := "Not found yet. Wrecks, caves and the old town hold plans like this."
## Blueprints of ids that other files define; applied only where the entry has no "blueprint" of its own.
const LATE := {"detector": "bp_detector", "pinger": "bp_pinger", "lift_bag": "bp_lift_bag", "sonar_mast": "bp_sonar_mast",
	"recompression_chamber": "bp_chamber", "rov_dock": "bp_rov", "rov": "bp_rov", "scooter_mk2": "bp_scooter2"}
## Shown name (else the name of the first thing it unlocks) and where such plans are found. Also the order of the journal list.
const INFO := {
	"bp_scooter": {"name": "Sea scooter", "hint": "Cave divers used these. Look at the Sink."},
	"bp_rebreather": {"name": "Rebreather", "hint": "A cave diver cached one deep in the Sink."},
	"bp_detector": {"name": "Metal detector", "hint": "Surveyors carried these. Look for a survey camp on the seabed."},
	"bp_pinger": {"name": "Pinger", "hint": "Research landers carried them. Look for one on the seabed."},
	"bp_lift_bag": {"name": "Lift bag", "hint": "Salvage crews used these. Look for a salvage barge."},
	"bp_sonar_mast": {"name": "Sonar mast", "hint": "The plans were kept at a sonar array."},
	"bp_chamber": {"name": "Recompression chamber", "hint": "The dive support ship carried one."},
	"bp_thermal": {"name": "Heated suit", "hint": "Vent crews wore these. Look in the lava tubes under the vent field."},
	"bp_rov": {"name": "Remote vehicle", "hint": "The workshop in Haldane built them."},
	"bp_reactor": {"name": "Seabed reactor", "hint": "The power house in Haldane ran on one."},
	"bp_composite": {"name": "Syntactic composite", "hint": "The materials lab in Haldane made it."},
	"bp_hardsuit": {"name": "Hard suit", "hint": "The old survey cached one in the Fissure, in the wall."},
	"bp_twin_set": {"name": "Twin set", "hint": TAPE_HINT},
	"bp_cargo_rack": {"name": "Cargo rack", "hint": TAPE_HINT},
	"bp_battery_bank": {"name": "Battery bank", "hint": TAPE_HINT},
	"bp_plasma_cutter": {"name": "Plasma cutter", "hint": TAPE_HINT},
	"bp_amine": {"name": "Amine scrubber", "hint": TAPE_HINT},
	"bp_seabed_miner": {"name": "Seabed miner", "hint": TAPE_HINT},
	"bp_scooter2": {"name": "Sea scooter mk2", "hint": TAPE_HINT},
	"bp_drill_arm": {"name": "Drill arm", "hint": TAPE_HINT},
}
## What tapes hold, easiest first. A tier is read out before the next one starts; plans for things nobody defined are skipped.
const POOL := [["bp_twin_set", "bp_cargo_rack", "bp_battery_bank"], ["bp_plasma_cutter", "bp_amine", "bp_seabed_miner"], ["bp_scooter2", "bp_drill_arm"]]
## Log fragments (data/logs/progress.gd) the tapes give once the pool is read out, in this order.
const TAPE_LOGS := ["tape_payroll", "tape_survey", "tape_powerhouse", "tape_tram", "tape_relay", "tape_blowout"]
const LOGS := preload("res://data/logs/progress.gd")
const STATION_NAMES := {"fabricator": "fabricator", "smelter": "arc smelter", "chem_bench": "chemistry bench", "galley": "galley"}

static func data() -> Dictionary:
	return {
		"data_tape": {"name": "Data tape", "cat": "raw", "stack": 10, "color": "6b5a44",
			"desc": "Half-inch tape on a reel, water in the case. A research bench may still read something off it."},
	}

# ---- locks -----------------------------------------------------------------------------------------------------------
static var _sig := -1
## Cheap to call often: it only walks the tables when the Registry has changed size.
static func ensure_locks() -> void:
	var sig := Registry.items.size() * 7919 + Registry.devices.size() * 131 + Registry.panels.size() * 17 + Registry.recipes.size()
	if sig == _sig: return
	_sig = sig
	for id: String in LATE:
		for table: Dictionary in [Registry.items, Registry.devices, Registry.panels]:
			if table.has(id) and not (table[id] as Dictionary).has("blueprint"): table[id]["blueprint"] = LATE[id]

## Is `id` (item, device, panel, recipe) still locked for the player?
static func locked(id: String) -> bool:
	ensure_locks()
	return not Game.knows(id)

## Blueprint id -> ids it unlocks, for every blueprint whose things exist.
static func table() -> Dictionary:
	ensure_locks()
	return Registry.blueprints()
static func unlocks(bp: String) -> Array:
	return table().get(bp, [])

## Every blueprint worth listing: those that unlock something, and those already learned. INFO order first, then the rest by name.
static func all_blueprints() -> Array[String]:
	var t := table(); var out: Array[String] = []
	for bp: String in INFO:
		if t.has(bp) or Game.known.has(bp): out.append(bp)
	var rest: Array[String] = []
	for bp: String in t: if not out.has(bp): rest.append(bp)
	for bp: String in Game.known: if not out.has(bp) and not rest.has(bp): rest.append(bp)
	rest.sort_custom(func(a: String, b: String) -> bool: return name_of(a) < name_of(b))
	out.append_array(rest)
	return out

static func name_of(bp: String) -> String:
	if INFO.has(bp): return INFO[bp].name
	var u := unlocks(bp)
	if not u.is_empty(): return thing_name(String(u[0]))
	return bp.trim_prefix("bp_").replace("_", " ").capitalize()
static func hint_of(bp: String) -> String: return INFO[bp].hint if INFO.has(bp) else SOMEWHERE
## The hint for a locked thing, by its own id.
static func hint_for(id: String) -> String:
	ensure_locks()
	var bp := Registry.blueprint_of(id)
	return hint_of(bp) if bp != "" else ""
## "Blueprint not found: sea scooter." with the hint after it, for toasts.
static func lock_line(id: String) -> String:
	return "Blueprint not found: %s. %s" % [thing_name(id).to_lower(), hint_for(id)]

static func thing_name(id: String) -> String:
	for table: Dictionary in [Registry.devices, Registry.panels, Registry.items]:
		if table.has(id): return String((table[id] as Dictionary).get("name", id))
	if Registry.recipes.has(id):
		var out: Dictionary = Registry.recipes[id].get("out", {})
		if not out.is_empty(): return Registry.item_name(String(out.keys()[0]))
	return id.replace("_", " ").capitalize()

## Where the things of a blueprint are made, as one short sentence: "Made at the fabricator."
static func made_at(bp: String) -> String:
	var builder := false; var stations: Array[String] = []
	for id: String in unlocks(bp):
		if Registry.devices.has(id) or Registry.panels.has(id): builder = true; continue
		var s := station_of(id)
		if s != "" and not stations.has(s): stations.append(s)
	var at := " and the ".join(PackedStringArray(stations))
	if builder and at != "": return "In the build menu, and made at the %s." % at
	if builder: return "In the build menu."
	if at != "": return "Made at the %s." % at
	return ""
## The machine that makes item or recipe `id`, by name ("fabricator", "precision fabricator"), or "".
static func station_of(id: String) -> String:
	var r: Dictionary = Registry.recipes.get(id, {})
	if r.is_empty() or not r.has("at"):
		r = {}
		for rid: String in Registry.recipes:
			var e: Dictionary = Registry.recipes[rid]
			if (e.get("out", {}) as Dictionary).has(id) and e.has("at"): r = e; break
	if r.is_empty() or String(r.at) == "hand": return ""
	var tier := int(r.get("tier", 0)); var best := ""; var best_tier := 99
	for did: String in Registry.devices:
		var d: Dictionary = Registry.devices[did]
		if String(d.get("station", "")) != String(r.at): continue
		var t := int(d.get("station_tier", 0))
		if t >= tier and t < best_tier: best_tier = t; best = String(d.get("name", did)).to_lower()
	return best if best != "" else String(STATION_NAMES.get(r.at, String(r.at).replace("_", " ")))

# ---- research ---------------------------------------------------------------------------------------------------------
## What the next tape gives. Within a tier the choice is fixed by the world seed, so a reload gives the same plan.
static func next_research() -> Dictionary:
	var t := table()
	for tier: Array in POOL:
		var open: Array[String] = []
		for bp: String in tier:
			if t.has(bp) and not Game.known.has(bp): open.append(bp)
		if not open.is_empty(): return {"kind": "blueprint", "id": open[absi(hash(Game.seed_ * 31 + Game.known.size())) % open.size()]}
	for id: String in TAPE_LOGS:
		if not log_read(id): return {"kind": "log", "id": id}
	return {"kind": "none", "id": ""}
static func research_left() -> int:
	var t := table(); var n := 0
	for tier: Array in POOL:
		for bp: String in tier: n += int(t.has(bp) and not Game.known.has(bp))
	for id: String in TAPE_LOGS: n += int(not log_read(id))
	return n
## Which tier the bench is reading now (0 based), or POOL.size() once only fragments are left.
static func research_tier() -> int:
	var t := table()
	for i in POOL.size():
		for bp: String in POOL[i]: if t.has(bp) and not Game.known.has(bp): return i
	return POOL.size()

# ---- places ------------------------------------------------------------------------------------------------------------
## Readable names of place kinds (the `kind` in pois.list() and caves.list()).
const KIND_NAMES := {"site": "Site", "city": "Town", "town": "Town", "wreck": "Wreck", "habitat": "Habitat", "station": "Station", "landmark": "Landmark", "bell": "Diving bell", "trawler": "Trawler", "aircraft": "Light aircraft", "lifeboat": "Lifeboat", "containers": "Lost containers",
	"survey_camp": "Survey camp", "research_lander": "Research lander", "sonar_array": "Sonar array", "salvage_barge": "Salvage barge", "dive_ship": "Dive support ship",
	"cable_repeater": "Cable repeater", "mooring": "Mooring block", "diver_cache": "Diver's cache", "schooner": "Schooner", "car": "Sunken car", "debris": "Debris field",
	"karst": "Cave", "lava": "Lava tube", "fissure": "Fissure", "cave": "Cave"}
const SYSTEMS := ["sites", "caves", "pois"]
## Every place the sites, caves and pois systems know of: [{id, name, kind, pos, radius, found, heard, system}].
## Places neither found nor heard of are left out unless `hidden`. A system that is missing is skipped.
static func places(hidden := false) -> Array:
	var out: Array = []
	for sys_name: String in SYSTEMS:
		var s := Game.sys(sys_name)
		if s == null or not s.has_method("list"): continue
		var got: Variant = s.call("list")
		if not got is Array: continue
		for x: Variant in got:
			if not x is Dictionary or not (x as Dictionary).get("pos") is Vector3: continue
			var e: Dictionary = x; var found := bool(e.get("found", false)); var heard := bool(e.get("heard", false)) and not found
			if not found and not heard and not hidden: continue
			var kind := String(e.get("kind", "site" if sys_name == "sites" else ("cave" if sys_name == "caves" else "debris")))
			var name_ := String(e.get("name", ""))
			if name_ == "": name_ = "Unknown echo"
			out.append({"id": String(e.get("id", "")), "name": name_, "kind": kind, "pos": e.pos, "radius": float(e.get("radius", 20.0)), "found": found, "heard": heard, "system": sys_name})
	return out
## Lamp colour of a place on the map and in the journal: wrecks and sites amber, small finds brass, caves pale green.
static func place_color(x: Dictionary) -> Color:
	if not x.get("found", false): return UITheme.DIM
	match String(x.get("system", "")):
		"caves": return Color("8fc1a6")
		"pois": return Color("d9c39a")
	return UITheme.WARN

# ---- tape fragments ---------------------------------------------------------------------------------------------------
static func log_entry(id: String) -> Dictionary:
	var s := Game.sys("sites")
	if s and s.has_method("log_entry"):
		var e: Dictionary = s.call("log_entry", id)
		if not e.is_empty(): return e
	return LOGS.data().get(id, {})
static func log_read(id: String) -> bool:
	if (Game.flags.get("tape_logs", {}) as Dictionary).has(id): return true
	var s := Game.sys("sites")
	return s != null and s.has_method("log_read") and bool(s.call("log_read", id))
## Marks a fragment read. The sites system shows it when it knows the id; otherwise it is read out as subtitles.
static func read_log(id: String) -> void:
	if not Game.flags.has("tape_logs"): Game.flags["tape_logs"] = {}
	Game.flags.tape_logs[id] = Sim.time
	var s := Game.sys("sites")
	if s and s.has_method("log_entry") and not (s.call("log_entry", id) as Dictionary).is_empty() and s.has_method("read"): s.call("read", id); return
	var e := log_entry(id)
	if not e.is_empty(): Events.radio.emit(str(e.get("author", "")), str(e.get("text", ""))); Events.discovered.emit("log:" + id)
## Fragments read off tapes, oldest first: [{id, title, author, date, text, site}].
static func tape_logs_read() -> Array:
	var read: Dictionary = Game.flags.get("tape_logs", {}); var ids: Array = read.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return float(read[a]) < float(read[b]))
	var out: Array = []
	for id: String in ids:
		var e := log_entry(id).duplicate(); e["id"] = id
		if not e.has("site"): e["site"] = "tapes"
		out.append(e)
	return out
