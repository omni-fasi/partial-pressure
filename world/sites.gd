extends Node3D
## Places worth the swim: a lost container, a sunk supply boat, a flooded habitat, the shore cable junction, an abandoned bell,
## a vent research rig, a whale fall, a crashed submarine, a listening post, Haldane (the drowned mining town) and Station KESTREL
## at the bottom of the trench. Every position is worked out from the world seed when this node is made, so the terrain can clear
## room for them first.
##   list() -> Array[{id, name, title, kind, pos, radius, found, heard}]   (name is the real title once found or heard, else an echo)
##   site(id) -> Node    owns(structure) -> bool    discover(id)    hear(id)    is_heard(id) -> bool
##   read(log_id)    log_read(id) -> bool    log_entry(id) -> Dictionary    logs_read() -> Array[Dictionary]
## Logs: every data/logs/*.gd file is merged (same format as logs.gd); a log's `site` may name a site, a poi or a cave.
## discover(id) emits Events.discovered("site:" + id) (what the story has always listened for) and Events.discovered(id).
signal log_opened(id: String)
signal site_found(id: String)
signal site_heard(id: String)

const CLEAR_MARGIN := 6.0                 ## m beyond a site's own radius kept free of rock formations, so it can be reached and seen
const IDS := ["container", "supply_boat", "lark", "junction", "bell", "rig", "bones", "wren", "post", "city", "kestrel"]
const LOG_DIR := "res://data/logs/"
## What each place is, for the map (the older site scripts do not say it themselves).
const KINDS := {"container": "container", "supply_boat": "wreck", "lark": "habitat", "junction": "cable_junction", "bell": "bell", "rig": "rig",
	"bones": "whale_fall", "wren": "wreck", "post": "listening_post", "city": "town", "kestrel": "station"}
const NEAR := 380.0                       ## m: sites closer than this to the player get their live() calls
const FOUND_AT := 14.0                    ## m beyond a site's radius at which it counts as seen

var all: Array = []                       ## site nodes in IDS order
var _by_id := {}
var _logs := {}
var _read := {}                           ## log id -> Sim.time it was first read
var _heard := {}                          ## site id -> true once its place is known without having been there
var _t := 0.0

func _ready() -> void:
	_logs = load_logs()
	for n: String in IDS:
		var path := "res://world/sites/%s.gd" % n
		if not ResourceLoader.exists(path): continue
		var s: Node3D = load(path).new()
		s.sites = self; s.name = n; s.setup(); s.kind = KINDS.get(n, s.kind); s.locate()
		all.append(s); _by_id[s.id] = s; add_child(s)
	if _by_id.has("bones") and _by_id.has("city"): _by_id.bones.clear_of(_by_id.city.pos, _by_id.city.radius + _by_id.bones.radius + 10.0)
	Events.game_saving.connect(_save); Events.game_loading.connect(_load)

func start(is_new: bool) -> void:
	for s in all:
		var nm: String = s.structure_name()
		if nm != "":
			if is_new: s.make_structure()
			else:
				for st: Structure in Sim.structures.values(): if st.name == nm and st.kind == "base" and st != Sim.base: s.adopt(st); break
				if s.structure == null: s.make_structure()             # an old save from before the site existed
		s.build_once()
	if is_new: _read.clear(); _heard.clear()

## Every log file in data/logs/, merged. Later files may add logs but never replace one already given.
static func load_logs() -> Dictionary:
	var out := {}
	var files := Array(ResourceLoader.list_directory(LOG_DIR))
	files.sort()
	if files.has("logs.gd"): files.erase("logs.gd"); files.push_front("logs.gd")      # the original logs first, whatever sorts before them
	for f: String in files:
		if not (f.ends_with(".gd") or f.ends_with(".gdc")): continue
		var sc: Variant = load(LOG_DIR + f)
		if sc == null or not (sc as Script).can_instantiate() or not sc.has_method("data"): continue
		var d: Dictionary = sc.data()
		for k: String in d: if not out.has(k): out[k] = d[k]
	return out

func list() -> Array:
	var out: Array = []
	for s in all:
		var known: bool = s.found or _heard.has(s.id)
		out.append({"id": s.id, "name": s.title if known else s.echo(), "title": s.title, "kind": s.kind, "pos": s.pos,
			"found": s.found, "heard": _heard.has(s.id) and not s.found, "radius": s.radius + CLEAR_MARGIN})
	return out
func site(id: String) -> Node: return _by_id.get(id)
func owns(st: Structure) -> bool:
	if st == null: return false
	for s in all: if s.structure == st or s.owns_structure(st): return true
	return false

func discover(id: String) -> void:
	var s: Node = _by_id.get(id)
	if s == null or s.found: return
	s.found = true
	Events.discovered.emit("site:" + id); Events.discovered.emit(id); site_found.emit(id)
	_toast("Found: %s." % s.title, "good")

## The place is known (a log, the radio, a chart, a sonar echo) but nobody has been there: it goes on the map as heard.
func hear(id: String) -> void:
	var s: Node = _by_id.get(id)
	if s == null or s.found or _heard.has(id): return
	_heard[id] = true; site_heard.emit(id)
func is_heard(id: String) -> bool: return _heard.has(id)

# ---- logs -------------------------------------------------------------------------------------------------------------
func log_entry(id: String) -> Dictionary: return _logs.get(id, {})
func log_read(id: String) -> bool: return _read.has(id)
func logs_read() -> Array:
	var ids: Array = _read.keys(); ids.sort_custom(func(a: String, b: String) -> bool: return float(_read[a]) < float(_read[b]))
	var out: Array = []
	for id: String in ids:
		var e: Dictionary = _logs.get(id, {}).duplicate(); e["id"] = id; out.append(e)
	return out
func log_count() -> int: return _logs.size()
func read(id: String) -> void:
	if not _logs.has(id): return
	var first := not _read.has(id)
	if first: _read[id] = Sim.time; Events.discovered.emit("log:" + id)
	Sfx.play("pickup")
	if log_opened.get_connections().is_empty():                    # nobody shows logs: read it out as subtitles
		var e: Dictionary = _logs[id]; Events.radio.emit(str(e.get("author", "")), str(e.get("text", "")))
	else: log_opened.emit(id)

# ---- running ----------------------------------------------------------------------------------------------------------
func _physics_process(dt: float) -> void:
	if Game.state != Game.State.PLAYING and Game.state != Game.State.DEAD: return
	_t -= dt
	if _t > 0.0: return
	_t = 0.5
	var p: Node3D = Game.player as Node3D if is_instance_valid(Game.player) else null
	var at := p.global_position if p and p.is_inside_tree() else Vector3.INF
	for s in all:
		var d: float = at.distance_to(s.pos) if at != Vector3.INF else INF
		if not s.found and d < float(s.radius) + FOUND_AT: discover(s.id)
		if d < NEAR or s.always_live(): s.live(0.5)

func _save(data: Dictionary) -> void:
	var d := {"read": _read.duplicate(), "heard": _heard.duplicate(), "sites": {}}
	for s in all:
		var e := {"found": s.found, "loot": {}, "scrap": {}, "extra": s.save_extra()}
		for k: String in s.loot: e.loot[k] = (s.loot[k] as Props_.Loot).inv.to_data()
		for k: String in s.scrap: e.scrap[k] = (s.scrap[k] as Props_.Scrap).left
		d.sites[s.id] = e
	data["sites"] = d

func _load(data: Dictionary) -> void:
	var d: Dictionary = data.get("sites", {})
	_read = (d.get("read", {}) as Dictionary).duplicate()
	_heard = (d.get("heard", {}) as Dictionary).duplicate()
	var per: Dictionary = d.get("sites", {})
	for s in all:
		var e: Dictionary = per.get(s.id, {})
		if e.is_empty(): continue
		s.found = bool(e.get("found", false))
		var l: Dictionary = e.get("loot", {})
		for k: String in l: if s.loot.has(k): (s.loot[k] as Props_.Loot).inv.from_data(l[k])
		var c: Dictionary = e.get("scrap", {})
		for k: String in c: if s.scrap.has(k): (s.scrap[k] as Props_.Scrap).set_left(int(c[k]))
		s.load_extra(e.get("extra", {}))

const Props_ := preload("res://world/sites/props.gd")

func _toast(text: String, kind: String) -> void:
	if Game.ui and Game.ui.has_method("toast"): Game.ui.toast(text, kind)
	else: Events.toast.emit(text, kind)
