class_name UIWindow
extends PanelContainer
## Base for every window. Files live in ui/windows/<id>.gd and are opened with Game.ui.open("<id>", {args}).
var window_title := "Window"
var min_size := Vector2(720, 520)
var pauses := false                 ## stop the game while open (menus only; machine windows keep time running)
var esc_closes := true              ## false: Esc does nothing here (death screen, a running wait)
var show_strip := true              ## keep the slim life-support line at the bottom of the screen while this is open
var toggle_action := ""             ## input action that closes this window again; the same key opened it
var content: VBoxContainer          ## put your controls here in `open`
var header: HBoxContainer           ## title row; add small buttons before the last child
var title_label: Label
var root: Node                      ## UIRoot, set before open()
var id := ""                        ## file name without .gd, set by UIRoot
signal closed()
func _init() -> void:
	theme = UITheme.theme()
	add_theme_stylebox_override("panel", UITheme.box2(UITheme.BG, UITheme.LINE.lightened(0.08), 1, 20, 16, 4))
func setup_frame() -> void:         ## called by UIRoot before open()
	custom_minimum_size = min_size
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); add_child(v)
	header = UITheme.hbox(10); v.add_child(header)
	title_label = UITheme.label(window_title, "head", 32); title_label.name = "Title"; title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; header.add_child(title_label)
	var x := UITheme.button("Close", close, "quiet"); x.name = "Close"; x.focus_mode = Control.FOCUS_NONE
	if esc_closes: x.text = "Close  Esc"
	header.add_child(x)
	content = VBoxContainer.new(); content.size_flags_vertical = Control.SIZE_EXPAND_FILL; content.add_theme_constant_override("separation", 12); v.add_child(content)
func set_title(t: String) -> void:
	window_title = t
	if title_label: title_label.text = t
## Puts a control into the title row, left of the close button.
func add_header(c: Control) -> void: header.add_child(c); header.move_child(c, header.get_child_count() - 2)
func open(_args: Dictionary) -> void: pass
func close() -> void:
	if is_queued_for_deletion(): return
	closed.emit(); queue_free()
