extends UIWindow
## Pockets, suit and body. Drag things about; number keys put the thing under the mouse on the hotbar.
const Items := preload("res://ui/widgets/items.gd")
const Show := preload("res://ui/widgets/show.gd")
const Slot := preload("res://ui/widgets/slot.gd")
const Grid := preload("res://ui/widgets/slot_grid.gd")
const Card := preload("res://ui/widgets/item_card.gd")
const Figure := preload("res://ui/widgets/figure.gd")
const Glyph := preload("res://ui/widgets/glyph.gd")
const HOTBAR := 8
const GHOST := {"tank": "bottle", "tank2": "bottle", "breather": "gas", "body": "warmth", "feet": "water"}

var player: Node
var _worn := {}                            ## gear slot -> {slot, name, text}
var _grid: Control
var _hot: Control
var _card: Control
var _acts: HFlowContainer
var _acts_sig := ""
var _sel: Control
var _helmet: Button
var _breathe: Button
var _body := {}
var _tick := 0.0

func _init() -> void: super(); window_title = "Pockets and suit"; min_size = Vector2(1500, 0); toggle_action = "inventory"

func open(_args: Dictionary) -> void:
	player = Game.player
	if player == null: return
	var cols := UITheme.hbox(26); content.add_child(cols)
	_build_suit(cols); cols.add_child(VSeparator.new()); _build_pockets(cols); cols.add_child(VSeparator.new()); _build_card(cols)
	_grid.picked.connect(_pick); _hot.picked.connect(_pick)
	for g: Control in [_grid, _hot]: g.quick.connect(_quick); g.used.connect(_use)
	player.inventory.changed.connect(_changed); player.suit.changed.connect(_changed)
	_pick(_hot.views[player.held_slot]); _hot.views[player.held_slot].grab_focus(); _refresh()

func _build_suit(cols: Container) -> void:
	var v := UITheme.vbox(12); v.custom_minimum_size.x = 500; cols.add_child(v); v.add_child(UITheme.heading("Suit"))
	var h := UITheme.hbox(14); v.add_child(h); var fig := Figure.new(); fig.put(player.suit); h.add_child(fig)
	var list := UITheme.vbox(10); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; list.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(list)
	for g: String in Suit.SLOTS:
		var row := UITheme.hbox(10); list.add_child(row); var s := Slot.worn(player.suit, g, 66.0); s.ghost = GHOST[g]; row.add_child(s); s.picked.connect(_pick); s.quick.connect(_quick); s.used.connect(_quick)
		var t := UITheme.vbox(0); t.alignment = BoxContainer.ALIGNMENT_CENTER; t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(t); t.add_child(UITheme.label(Suit.SLOT_NAMES[g], "body", 15, UITheme.INK_DIM)); var l := UITheme.text("", 15); t.add_child(l)
		_worn[g] = {"slot": s, "text": l}
	var b := UITheme.hbox(8); v.add_child(b)
	_helmet = UITheme.button("", func() -> void: player.toggle_helmet(); _refresh()); _helmet.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_child(_helmet)
	_breathe = UITheme.button("", func() -> void: player.switch_gas(); _refresh()); _breathe.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_child(_breathe)

func _build_pockets(cols: Container) -> void:
	var v := UITheme.vbox(10); cols.add_child(v)
	var h := UITheme.hbox(8); v.add_child(h); h.add_child(UITheme.heading("Pockets")); h.add_child(UITheme.gap()); h.add_child(UITheme.button("Sort", func() -> void: Items.sort(player.inventory, HOTBAR); Sfx.play("ui_click")))
	_grid = Grid.new(); v.add_child(_grid); _grid.setup(player.inventory, 8, 70.0, HOTBAR)
	var t := UITheme.label("In reach, keys 1 to 8", "body", 15, UITheme.INK_DIM); v.add_child(t)
	_hot = Grid.new(); v.add_child(_hot); _hot.setup(player.inventory, 8, 70.0, 0, HOTBAR)
	for i in HOTBAR: _hot.views[i].key_text = str(i + 1)
	v.add_child(UITheme.rule())
	var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 26); g.add_theme_constant_override("v_separation", 10); v.add_child(g)
	for e: Array in [["health", "heart", "Health"], ["food", "food", "Food"], ["water", "water", "Water"], ["warmth", "warmth", "Warmth"], ["rest", "rest", "Rest"], ["blood", "gas", "Gas in blood"]]:
		var b := BodyRow.new(); b.setup(e[1], e[2]); g.add_child(b); _body[e[0]] = b

func _build_card(cols: Container) -> void:
	var v := UITheme.vbox(14); v.custom_minimum_size.x = 320; v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cols.add_child(v)
	_card = Card.new(); v.add_child(_card); _acts = HFlowContainer.new(); _acts.add_theme_constant_override("h_separation", 8); _acts.add_theme_constant_override("v_separation", 8); v.add_child(_acts)
	var fill := Control.new(); fill.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(fill)
	v.add_child(UITheme.text("Right-click uses. Shift-click moves to and from the hotbar. Ctrl-drag takes half. Drag it out of the window to drop it.", 15, UITheme.INK_DIM))

# ---- what the clicks do ---------------------------------------------------------------------------------------------------
func _pick(s: Control) -> void:
	if _sel and is_instance_valid(_sel): _sel.selected = false
	_sel = s; s.selected = true; _changed()
func _use(s: Control) -> void:
	if s.slot().is_empty(): return
	if Items.verb(s.slot()) == "" or not player.use_slot(s.index): Sfx.play("ui_error")
	else: Sfx.play("ui_click")
	_changed()
func _quick(s: Control) -> void:
	var inv: Inventory = player.inventory
	if s.slot().is_empty(): return
	if s.suit: _take_off(s); return
	if player.suit.slot_for(s.slot().id) != "" and s.index >= HOTBAR and s.slot().id != "scooter": player.equip_slot(s.index); _changed(); return
	var to := -1
	if s.index < HOTBAR: to = Items.first_free(inv, HOTBAR)
	else:
		for i in HOTBAR:
			if inv.slots[i].is_empty(): to = i; break
	if to >= 0: inv.move(s.index, inv, to); Sfx.play("ui_click")
	else: Sfx.play("ui_error")
func _take_off(s: Control) -> void:
	var to := Items.first_free(player.inventory, HOTBAR)
	if to < 0: to = Items.first_free(player.inventory)
	if to < 0: Sfx.play("ui_error"); root.toast("Your pockets are full.", "warn"); return
	player.inventory.slots[to] = player.suit.unequip(s.gear); player.inventory.changed.emit(); Sfx.play("helmet_off")
func _drop(n: int) -> void:
	if _sel == null or _sel.slot().is_empty(): return
	if _sel.suit: _take_off(_sel); return
	player.drop_slot(_sel.index, n); Sfx.play("ui_click"); _changed()
func _split() -> void:
	if _sel == null or _sel.suit or int(_sel.slot().get("count", 0)) < 2: return
	var to := Items.first_free(player.inventory, HOTBAR)
	if to < 0: to = Items.first_free(player.inventory)
	if to < 0: Sfx.play("ui_error"); root.toast("No free slot to split into.", "warn"); return
	Items.split_to(player.inventory, _sel.index, player.inventory, to, int(_sel.slot().count) / 2); Sfx.play("ui_click"); _changed()
## Something was dragged out of the window (UIRoot's backdrop calls this).
func dropped_outside(data: Dictionary) -> void:
	var s: Control = data.from
	if s.suit: _take_off(s); return
	player.drop_slot(s.index, int(s.slot().count) / 2 if data.half and int(s.slot().count) > 1 else 0); Sfx.play("ui_click"); _changed()

func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not e.is_pressed() or e.is_echo(): return
	for i in HOTBAR:
		if e.is_action_pressed("slot_%d" % (i + 1)):
			var h := get_viewport().gui_get_hovered_control(); var s := h if h is Slot else _sel
			if s and s.inv and not s.slot().is_empty() and s.index != i: player.inventory.move(s.index, player.inventory, i); Sfx.play("ui_click"); _pick(_hot.views[i])
			get_viewport().set_input_as_handled(); return

# ---- showing it -----------------------------------------------------------------------------------------------------------
func _changed() -> void:
	if _card == null or not is_inside_tree(): return
	var s: Dictionary = _sel.slot() if _sel else {}; _card.put(s)
	var sig := "%s%s%s" % [s.get("id", ""), int(s.get("count", 0)) > 1, _sel.suit != null if _sel else false]
	if sig != _acts_sig:
		_acts_sig = sig; UITheme.clear(_acts)
		if not s.is_empty():
			if _sel.suit: _acts.add_child(UITheme.button("Take off", func() -> void: _take_off(_sel); _changed()))
			else:
				var v := Items.verb(s)
				if v != "": _acts.add_child(UITheme.button(v, func() -> void: _use(_sel), "primary"))
				if int(s.count) > 1: _acts.add_child(UITheme.button("Split", _split)); _acts.add_child(UITheme.button("Drop one", _drop.bind(1)))
				_acts.add_child(UITheme.button("Drop all" if int(s.count) > 1 else "Drop", _drop.bind(0)))
	_refresh()

func _process(dt: float) -> void:
	_tick -= dt
	if _tick <= 0.0: _tick = 0.25; _refresh()
func _refresh() -> void:
	if player == null or not is_instance_valid(player) or _body.is_empty(): return
	var st: Suit = player.suit; var m: Medium = player.medium
	for g: String in _worn:
		var s: Dictionary = st.gear[g]; var l: Label = _worn[g].text; var t := "Empty"
		if g.begins_with("tank") and not s.is_empty():
			var mins := st.gas_minutes(m) if st.active_tank == g else st.spare_minutes(m)
			t = "%s, %d bar\n%s" % [st.bottle_name(g), int(st.bottle_kpa(g) / 100.0), ("In use, %s min" if st.active_tank == g else "%s min spare") % Show.minutes(mins)]
		elif g == "breather" and not s.is_empty(): t = "Soda lime %d%%" % int(100.0 * st.lime() / Suit.LIME_MOL)
		elif not s.is_empty(): t = Registry.item_name(s.id)
		elif g == "body": t = "Plain suit"
		l.text = t; l.add_theme_color_override("font_color", UITheme.INK_DIM if s.is_empty() else UITheme.INK)
	_helmet.text = "Open helmet" if st.helmet else "Close helmet"; _breathe.text = "Breathe from %s" % ("B" if st.active_tank == "tank" else "A"); _breathe.disabled = (st.gear[st.other_tank()] as Dictionary).is_empty()
	var b: Physiology = player.physio
	_body.health.put(b.health / 100.0, "%d" % int(b.health), 0 if b.health > 60.0 else (1 if b.health > 30.0 else 2))
	_body.food.put(b.food / 100.0, "%d" % int(b.food), 0 if b.food > 30.0 else (1 if b.food > 10.0 else 2)); _body.water.put(b.water / 100.0, "%d" % int(b.water), 0 if b.water > 30.0 else (1 if b.water > 10.0 else 2))
	var c := Defs.k_to_c(b.core_temp); _body.warmth.put(clampf((c - 32.0) / 5.0, 0.0, 1.0), "%.1f °C" % c, 0 if c > 36.0 and c < 38.0 else (1 if c > 34.5 and c < 39.0 else 2))
	_body.rest.put(1.0 - b.fatigue, "%d" % int((1.0 - b.fatigue) * 100.0), 0 if b.fatigue < 0.65 else 1)
	var ceil_m := b.ceiling_depth(); var wait := b.wait_until_safe() if ceil_m > 0.0 else 0.0
	_body.blood.put(clampf(b.supersaturation(Defs.ATM) / 1.6, 0.0, 1.0), "Clear" if ceil_m <= 0.0 else ("Loaded" if wait < 0.0 else Fmt.time(wait)), 0 if ceil_m <= 0.0 else 1)
	_body.blood.tooltip_text = "You can go to surface pressure at any time." if ceil_m <= 0.0 else ("The gas in your blood allows you up to %d m now.%s" % [ceili(ceil_m), " You keep taking it up at this pressure." if wait < 0.0 else " Time until surface pressure is safe is shown."])

class BodyRow extends VBoxContainer:
	var _v: Label
	var _name: Label
	var _part := 0.0
	var _col := UITheme.INK_OK
	var _bar: Control
	func setup(glyph: String, name_: String) -> void:
		custom_minimum_size.x = 176; add_theme_constant_override("separation", 5); mouse_filter = Control.MOUSE_FILTER_STOP
		var h := UITheme.hbox(7); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(h); h.add_child(Glyph.make(glyph, 17, UITheme.INK_DIM)); _name = UITheme.label(name_, "body", 16); _name.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(_name)
		_v = UITheme.label("", "mono", 16); h.add_child(_v); _bar = Control.new(); _bar.custom_minimum_size.y = 6; _bar.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_bar)
		_bar.draw.connect(func() -> void: _bar.draw_rect(Rect2(Vector2.ZERO, _bar.size), UITheme.FACE_3); _bar.draw_rect(Rect2(0, 0, _bar.size.x * _part, _bar.size.y), _col))
	func put(p: float, t: String, level: int) -> void:
		_v.text = t; _v.add_theme_color_override("font_color", UITheme.ink_level(level)); var c := UITheme.ink_level(level, UITheme.INK_OK)
		if absf(p - _part) > 0.004 or c != _col: _part = p; _col = c; _bar.queue_redraw()
