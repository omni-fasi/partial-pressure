extends PanelContainer
## What the builder is about to do: the part, whether it can go there, what it costs, which keys help.
const CostRow := preload("res://ui/widgets/cost_row.gd")
const Prompt := preload("res://ui/widgets/prompt.gd")
var _title: Label
var _count: Label
var _reason: Label
var _note: Label
var _cost: Control
var _keys: HFlowContainer
var _hold: ProgressBar
var _sig := ""

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; add_theme_stylebox_override("panel", UITheme.plate()); custom_minimum_size.x = 580; size_flags_horizontal = Control.SIZE_SHRINK_CENTER; visible = false
	var v := UITheme.vbox(7); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(v); var h := UITheme.hbox(12); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(h)
	_title = UITheme.label("", "head", 27); h.add_child(_title); _count = UITheme.label("", "mono", 19, UITheme.DIM); h.add_child(_count); var g := UITheme.gap(); h.add_child(g)
	_cost = CostRow.new(); _cost.dark = true; _cost.icon_px = 34.0; _cost.size_flags_horizontal = Control.SIZE_SHRINK_END; _cost.custom_minimum_size.x = 0; h.add_child(_cost)
	_reason = UITheme.text("", 18); v.add_child(_reason); _note = UITheme.text("", 18, UITheme.DIM); v.add_child(_note); _hold = ProgressBar.new(); _hold.show_percentage = false; _hold.max_value = 1.0; _hold.custom_minimum_size.y = 10; _hold.theme = UITheme.theme(); v.add_child(_hold)
	_keys = HFlowContainer.new(); _keys.mouse_filter = Control.MOUSE_FILTER_IGNORE; _keys.add_theme_constant_override("h_separation", 18); _keys.add_theme_constant_override("v_separation", 6); v.add_child(_keys)

func put(h: Dictionary, have: Callable) -> void:
	visible = not h.is_empty()
	if h.is_empty(): _sig = ""; return
	var state: int = h.get("state", 0 if h.get("valid", true) else 2); var cost: Dictionary = h.get("cost_items", h.cost if h.get("cost") is Dictionary else {}); var n: int = h.get("count", 1)
	_title.text = h.get("title", ""); _count.text = "× %d" % n if n > 1 else ""; var why: String = h.get("reason", ""); _reason.text = why; _reason.visible = why != ""; _reason.add_theme_color_override("font_color", UITheme.level_color(state))
	_cost.visible = not cost.is_empty(); _cost.custom_minimum_size.x = mini(cost.size(), 6) * 132.0; _cost.put(cost, have)
	var held: float = h.get("hold", 0.0); _hold.visible = held > 0.01; _hold.value = held
	var lines: Array = h.get("lines", []); var sig := str(lines)
	if sig == _sig: return
	_sig = sig; UITheme.clear(_keys); var said := PackedStringArray()
	for t: Variant in lines:                              # "LMB  Place" is a key and what it does
		var s := str(t); var cut := s.find("  ")
		if cut > 0 and cut < 12: _keys.add_child(Prompt.key_row(s.left(cut), s.substr(cut).strip_edges()))
		else: said.append(s)
	_keys.visible = _keys.get_child_count() > 0; _note.text = "  ".join(said); _note.visible = not said.is_empty()
