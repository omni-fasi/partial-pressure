extends CanvasLayer
## A big, dry plate across the upper middle of the screen for a few seconds when a blueprint is learned:
##   BLUEPRINT FOUND / Sea scooter / Made at the fabricator. / Read off a data tape. In the journal: N
## UIRoot makes one per game. It also keeps the few records the journal reads and nobody else keeps, in Game.flags (saved with the game):
##   flags.scanned {id: Sim.time} from Events.scanned, flags.seen_tape (the first tape picked up says what it is for, once).
##   queue(bp, from)   showing: the blueprint on the plate now, "" when none
const Progress := preload("res://data/items/progress.gd")
const HOLD := 5.5                         ## s the plate stays up
const FADE_IN := 0.3
const FADE_OUT := 0.8
const ENAMEL := Color(0.90, 0.88, 0.81, 0.97)
const INK := Color(0.07, 0.07, 0.07)
const INK_SOFT := Color(0.22, 0.21, 0.19)
const INK_DIM := Color(0.40, 0.37, 0.32)
const RUST := Color(0.55, 0.24, 0.06)

var showing := ""
var _queue: Array = []                    ## [[bp, from], ...]
var _t := 0.0
var _box: Control
var _plate: PanelContainer
var _kind: Label
var _title: Label
var _made: Label
var _from: Label

func _init() -> void:
	layer = 12; process_mode = Node.PROCESS_MODE_ALWAYS; name = "FindsBanner"

func _ready() -> void:
	_build()
	Progress.ensure_locks()
	Events.learned.connect(queue)
	Events.scanned.connect(_on_scanned)
	Events.item_gained.connect(_on_item)

func _build() -> void:
	_box = MarginContainer.new(); _box.mouse_filter = Control.MOUSE_FILTER_IGNORE; _box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_box.anchor_top = 0.2; _box.anchor_bottom = 0.2; _box.grow_horizontal = Control.GROW_DIRECTION_BOTH; _box.theme = UITheme.theme(); add_child(_box)
	_plate = PanelContainer.new(); _plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := UITheme.box2(ENAMEL, Color(0.16, 0.15, 0.13), 2, 0, 0, 3); s.content_margin_right = 34; _plate.add_theme_stylebox_override("panel", s); _box.add_child(_plate)
	var h := UITheme.hbox(26); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; _plate.add_child(h)
	var band := Band.new(); band.custom_minimum_size = Vector2(22, 0); h.add_child(band)
	var v := UITheme.vbox(2); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(v)
	var top := Control.new(); top.custom_minimum_size.y = 14; top.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(top)
	_kind = UITheme.label("BLUEPRINT FOUND", "label", 20, RUST); v.add_child(_kind)
	_title = UITheme.label("", "head", 50, INK); _title.custom_minimum_size.x = 520; v.add_child(_title)
	_made = UITheme.label("", "body", 20, INK_SOFT); v.add_child(_made)
	_from = UITheme.label("", "body", 16, INK_DIM); v.add_child(_from)
	var low := Control.new(); low.custom_minimum_size.y = 16; low.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(low)
	_box.visible = false

## Puts a blueprint on the plate after the ones already waiting.
func queue(bp: String, from := "") -> void:
	for q: Array in _queue: if q[0] == bp: return
	if bp == showing: return
	_queue.append([bp, from])
	if showing == "": _next()

func _next() -> void:
	if _queue.is_empty(): showing = ""; _box.visible = false; return
	var q: Array = _queue.pop_front(); showing = q[0]; _t = 0.0
	_title.text = Progress.name_of(showing)
	var made := Progress.made_at(showing); _made.text = made; _made.visible = made != ""
	var from := String(q[1]); var key := InputActions.key_name("journal") if InputMap.has_action("journal") else ""
	var where := "Read off a data tape." if from == Progress.TAPE_FROM else ("Found: %s." % from.trim_suffix(".") if from != "" else "")
	_from.text = (where + ("  In the journal: %s" % key if key != "" and key != "?" else "")).strip_edges()
	_box.visible = true; _box.modulate.a = 0.0; _box.reset_size()
	Sfx.play("ui_good")

func _process(dt: float) -> void:
	if showing == "": return
	var paused := get_tree().paused
	_box.visible = not paused
	if paused: return
	_t += dt
	var a := clampf(_t / FADE_IN, 0.0, 1.0) * clampf((HOLD + FADE_OUT - _t) / FADE_OUT, 0.0, 1.0)
	_box.modulate.a = a; _plate.position.y = (1.0 - clampf(_t / FADE_IN, 0.0, 1.0)) * -14.0
	if _t >= HOLD + FADE_OUT: _next()

# ---- records for the journal ------------------------------------------------------------------------------------------
func _on_scanned(id: String) -> void:
	if id == "": return
	if not Game.flags.has("scanned"): Game.flags["scanned"] = {}
	if not (Game.flags.scanned as Dictionary).has(id): Game.flags.scanned[id] = Sim.time
func _on_item(id: String, _n: int) -> void:
	if id != Progress.TAPE or Game.flags.get("seen_tape", false): return
	Game.flags["seen_tape"] = true
	Events.toast.emit("Data tape. A research bench at home can read what is left on it.", "info")

## The safety-orange band down the left edge, black hazard stripes at its foot.
class Band extends Control:
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; clip_contents = true
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), UITheme.ACCENT)
		var foot := minf(42.0, size.y * 0.4); var y0 := size.y - foot; var k := size.x * 0.8
		draw_rect(Rect2(0, y0, size.x, foot), Color(0.08, 0.08, 0.08))
		var y := y0 + 4.0
		while y < size.y + k:                                  # orange on orange above the foot, so only the foot shows stripes
			draw_line(Vector2(0, y), Vector2(size.x, y - k), UITheme.ACCENT, 5.0, true); y += 12.0
	func _notification(what: int) -> void: if what == NOTIFICATION_RESIZED: queue_redraw()
