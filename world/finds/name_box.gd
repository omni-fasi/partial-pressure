class_name GearNameBox
extends CanvasLayer
## One line of text for naming a marker buoy. The game holds still while it is up: typed letters must not walk the diver,
## switch the lamp or open the map. Enter keeps the name, Escape keeps the old one.

var _done: Callable
var _start := ""
var _edit: LineEdit
var _paused_here := false
var _was_playing := false

## Asks for a name and calls done(text) with it. Does nothing without a screen (tests, headless).
static func ask(current: String, done: Callable) -> GearNameBox:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or DisplayServer.get_name() == "headless": return null
	var b := GearNameBox.new(); b._start = current; b._done = done
	tree.root.add_child(b)                                    # last in the tree: sees keys before the HUD and the player do
	return b

func _ready() -> void:
	layer = 30; process_mode = Node.PROCESS_MODE_ALWAYS
	var mid := CenterContainer.new(); mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mid.theme = UITheme.theme(); add_child(mid)
	var panel := PanelContainer.new(); panel.add_theme_stylebox_override("panel", UITheme.box(UITheme.BG, UITheme.LINE, 2, 4, 16.0)); mid.add_child(panel)
	var v := UITheme.vbox(10); v.custom_minimum_size.x = 380; panel.add_child(v)
	v.add_child(UITheme.label("Name the buoy", "head", 24))
	_edit = LineEdit.new(); _edit.text = _start; _edit.max_length = 20; _edit.select_all_on_focus = true; v.add_child(_edit)
	v.add_child(UITheme.label("Enter to keep it. Escape to leave it as it was.", "body", 15, UITheme.DIM))
	_edit.text_submitted.connect(func(_t: String) -> void: _close(true))
	var tree := get_tree()
	if not tree.paused: tree.paused = true; _paused_here = true
	if Game.state == Game.State.PLAYING: _was_playing = true; Game.state = Game.State.PAUSED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_edit.grab_focus(); _edit.select_all()

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.is_pressed() and not e.is_echo() and (e as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled(); _close(false)

func _close(keep: bool) -> void:
	if is_queued_for_deletion(): return
	if keep and _edit.text.strip_edges() != "" and _done.is_valid(): _done.call(_edit.text)
	if _paused_here: get_tree().paused = false
	if _was_playing and Game.state == Game.State.PAUSED: Game.state = Game.State.PLAYING
	var ui_open: bool = Game.ui != null and is_instance_valid(Game.ui) and Game.ui.has_method("is_open") and Game.ui.is_open()
	if not ui_open and Game.state == Game.State.PLAYING: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()
