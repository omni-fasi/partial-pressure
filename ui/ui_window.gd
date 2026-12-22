class_name UIWindow
extends PanelContainer
## Base for every window: a cream enamel panel with an orange trim, screwed to the wall. Files live in ui/windows/<id>.gd and are
## opened with Game.ui.open("<id>", {args}). Labels inside are dark ink by themselves; see docs/round4/UI_KIT.md for the parts.
const TRIM := 13.0                  ## height of the orange strip
const SIDE := 24.0
const ENAMEL := preload("res://ui/shaders/enamel.gdshader")
var window_title := "Window"
var min_size := Vector2(720, 520)
var tall := 0.0                    ## windows with pages: height of the longest one, so that all hang from the same line
var pauses := false                 ## stop the game while open (menus only; machine windows keep time running)
var esc_closes := true              ## false: Esc does nothing here (death screen, a running wait)
var show_strip := true              ## leave room for the warning line at the bottom of the screen while this is open
var toggle_action := ""             ## input action that closes this window again; the same key opened it
var content: VBoxContainer          ## put your controls here in `open`
var header: HBoxContainer           ## title row; add small buttons before the last child
var title_label: Label
var root: Node                      ## UIRoot, set before open()
var id := ""                        ## file name without .gd, set by UIRoot
signal closed()
static var _panel: StyleBox
func _init() -> void:
	theme = UITheme.enamel(); add_theme_stylebox_override("panel", panel_box())
	var m := ShaderMaterial.new(); m.shader = ENAMEL; material = m       # only what this node draws itself, not its children
	resized.connect(func() -> void: m.set_shader_parameter("size", size))
static func panel_box() -> StyleBox:
	if _panel == null:
		var b := UITheme.Bevel.make(UITheme.Bevel.PLATE, UITheme.FACE, SIDE, 0, 11); b.strip = TRIM; b.strip_color = UITheme.ACCENT; b.screws = 6.5; b.screw_in = Vector2(20, 20)
		b.content_margin_top = TRIM + 13.0; b.content_margin_bottom = 28.0; _panel = b
	return _panel
func setup_frame() -> void:         ## called by UIRoot before open()
	custom_minimum_size = min_size; (material as ShaderMaterial).set_shader_parameter("seed", float(id.hash() % 13))
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); add_child(v)
	var m := MarginContainer.new(); m.add_theme_constant_override("margin_left", 16); m.add_theme_constant_override("margin_right", 16); v.add_child(m)      # clear of the screws
	header = UITheme.hbox(10); m.add_child(header)
	title_label = UITheme.nameplate(window_title, 30); title_label.name = "Title"; header.add_child(title_label); title_label.visible = window_title != ""
	header.add_child(UITheme.gap())
	var x := UITheme.button("Close", close); x.name = "Close"; x.focus_mode = Control.FOCUS_NONE; x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if esc_closes: x.text = "Close  Esc"
	header.add_child(x)
	content = VBoxContainer.new(); content.size_flags_vertical = Control.SIZE_EXPAND_FILL; content.add_theme_constant_override("separation", 12); v.add_child(content)
func set_title(t: String) -> void:
	window_title = t
	if title_label: title_label.text = t; title_label.visible = t != ""
## Puts a control into the title row, left of the close button.
func add_header(c: Control) -> void: header.add_child(c); header.move_child(c, header.get_child_count() - 2)
func open(_args: Dictionary) -> void: pass
func close() -> void:
	if is_queued_for_deletion(): return
	closed.emit(); queue_free()
