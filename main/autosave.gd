extends Node
## Saves the running game every five minutes into three slots in turn, but never while something is about to go wrong: a save made
## ten seconds before drowning is worse than none. Also adds a picture and the title to every save. Started by Settings.apply().
const EVERY := 300.0
const RETRY := 10.0
const SLOTS: Array[String] = ["auto_1", "auto_2", "auto_3"]
const CALM := 20.0                        ## s without danger before a save is made

static var it: Node                       ## the one running instance, or null
var last_saved := -1                      ## ticks_msec of the last save of any kind this session, -1 = none
var last_slot := ""
var held_back := ""                       ## why the last attempt was postponed
var every := EVERY
var _t := EVERY
var _calm := 0.0
var _title := ""
var _thumb := PackedByteArray()
var _thumb_at := -100000

func _init() -> void: process_mode = Node.PROCESS_MODE_PAUSABLE
func _enter_tree() -> void: it = self
func _exit_tree() -> void: if it == self: it = null
## Closing the window is not a way to lose an hour.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and it == self and Game.state in [Game.State.PLAYING, Game.State.PAUSED] and is_instance_valid(Game.player) and Game.player.get("dead") != true: save("exit")
func _ready() -> void:
	Events.game_saving.connect(_on_saving)
	Events.game_started.connect(_on_started)
	Events.alarm.connect(func(_id: String, _text: String, level: int) -> void: if level >= 2: _calm = 0.0)
	for s: Signal in [Events.panel_breached, Events.panel_ruptured, Events.explosion]: s.connect(func(_a: Variant, _b: Variant) -> void: _calm = 0.0)

func _on_started(is_new: bool) -> void:
	_t = every; _calm = 0.0; held_back = ""
	last_saved = -1 if is_new else Time.get_ticks_msec(); last_slot = ""

func _process(dt: float) -> void:
	if Game.state != Game.State.PLAYING or not Sim.running: return
	_calm = _calm + dt if danger() == "" else 0.0
	_t -= dt
	if _t > 0.0:
		if _t < 1.5 and _calm > CALM - 1.5 and Time.get_ticks_msec() - _thumb_at > 30000: snapshot()     # its own frame: the read-back stalls
		return
	if _calm < CALM: held_back = danger(); _t = RETRY; return
	held_back = ""; _t = every
	save(next_slot(), "")

## What makes this a bad moment to save, or "".
static func danger() -> String:
	var p := Game.player
	if p == null or not is_instance_valid(p): return "Nobody aboard"
	if p.get("dead") == true: return "Dead"
	var body := p.get("physio") as Physiology
	if body == null: return ""
	if body.health < 45.0: return "Badly hurt"
	for w: Dictionary in body.warnings():
		if int(w.level) >= 2: return w.text
	return ""

## The empty or oldest of the three.
static func next_slot() -> String:
	var best := SLOTS[0]; var oldest := INF
	for s in SLOTS:
		var f := Game.save_path(s)
		if not FileAccess.file_exists(f): return s
		var t := float(FileAccess.get_modified_time(f))
		if t < oldest: oldest = t; best = s
	return best

## Use this instead of Game.save_game to give the save a title.
func save(slot: String, title := "") -> bool:
	_title = title
	var ok := Game.save_game(slot)
	_title = ""
	if ok: last_slot = slot
	return ok

func _on_saving(d: Dictionary) -> void:
	last_saved = Time.get_ticks_msec()
	var m: Dictionary = d.get("meta", {})
	if _title != "": m["title"] = _title
	m["creative"] = Game.creative; m["seed"] = Game.seed_; m["played"] = Sim.time
	if Time.get_ticks_msec() - _thumb_at > 60000: snapshot()
	if not _thumb.is_empty(): m["thumb"] = _thumb
	d["meta"] = m

## Takes the picture for the next save. The pause menu calls it before it covers the view.
func snapshot() -> void:
	if DisplayServer.get_name() == "headless": return
	var tex := get_viewport().get_texture()
	var img := tex.get_image() if tex else null
	if img == null or img.is_empty(): return
	var h := int(img.get_width() * 9.0 / 16.0)
	if h < img.get_height(): img = img.get_region(Rect2i(0, (img.get_height() - h) / 2, img.get_width(), h))
	img.convert(Image.FORMAT_RGB8); img.resize(320, 180, Image.INTERPOLATE_BILINEAR)
	_thumb = img.save_jpg_to_buffer(0.8); _thumb_at = Time.get_ticks_msec()

## Seconds of real time since the last save, or -1.
func since() -> float: return -1.0 if last_saved < 0 else (Time.get_ticks_msec() - last_saved) / 1000.0
