extends HFlowContainer
## A cost as pictures with "have / need". Red numbers are what is still missing.
const IconView := preload("res://ui/widgets/icon_view.gd")
var icon_px := 34.0
var dark := false                      ## on a black HUD plate instead of enamel
var names := false                     ## write the item names too
var _chips := {}
var _sig := ""

func _init() -> void:
	add_theme_constant_override("h_separation", 16); add_theme_constant_override("v_separation", 8); mouse_filter = Control.MOUSE_FILTER_IGNORE
## `have`: Callable(id) -> int, or an Inventory, or null to show only what is needed.
func put(cost: Dictionary, have: Variant) -> void:
	var sig := str(cost.keys()) + str(names)
	if sig != _sig: _sig = sig; _build(cost)
	for id: String in cost:
		var n := int(cost[id]); var l: Label = _chips[id][0]
		if have == null: l.text = str(n); l.remove_theme_color_override("font_color"); continue
		var k: int = have.call(id) if have is Callable else (have as Inventory).count(id)
		var t := "%d / %d" % [k, n]
		if l.text != t: l.text = t; l.add_theme_color_override("font_color", (UITheme.TEXT if dark else UITheme.INK) if k >= n else (UITheme.BAD if dark else UITheme.INK_BAD))
func _build(cost: Dictionary) -> void:
	UITheme.clear(self); _chips.clear()
	for id: String in cost:
		var h := UITheme.hbox(7); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(IconView.make("item", id, icon_px))
		var v := UITheme.vbox(0); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(v)
		if names: v.add_child(UITheme.label(Registry.item_name(id), "body", 18))
		var l := UITheme.label("", "bold", 18); v.add_child(l)
		add_child(h); _chips[id] = [l]
