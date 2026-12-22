extends VBoxContainer
## Picture, name, text and facts of one slot. Buttons are added by the window underneath.
const Items := preload("res://ui/widgets/items.gd")
const IconView := preload("res://ui/widgets/icon_view.gd")
var empty_text := "Select something to see what it is."
var _sig := ""
func _init() -> void: add_theme_constant_override("separation", 10); size_flags_horizontal = Control.SIZE_EXPAND_FILL
func put(s: Dictionary) -> void:
	var rows := Items.facts(s); var sig := "%s %s" % [s.get("id", ""), rows]
	if sig == _sig: return
	_sig = sig; UITheme.clear(self)
	if s.is_empty(): add_child(UITheme.text(empty_text, 18, UITheme.INK_DIM)); return
	var d := Registry.item(s.id); var h := UITheme.hbox(14); add_child(h); h.add_child(IconView.make("item", s.id, 76))
	var v := UITheme.vbox(2); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(v)
	v.add_child(UITheme.text(d.get("name", s.id), 24, UITheme.INK, "head")); v.add_child(UITheme.label(Items.CAT_NAMES.get(d.get("cat", ""), ""), "body", 18, UITheme.INK_DIM))
	add_child(UITheme.text(d.get("desc", ""), 18))
	if rows.is_empty(): return
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 18); g.add_theme_constant_override("v_separation", 5); add_child(g)
	for r: Array in rows: g.add_child(UITheme.label(r[0], "body", 18, UITheme.INK_DIM)); g.add_child(UITheme.label(r[1], "body", 18, UITheme.ink_level(r[2])))
