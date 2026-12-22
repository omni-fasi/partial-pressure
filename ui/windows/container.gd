extends "res://ui/widgets/machine_window.gd"
## Two panes: your pockets and a locker, tray, hopper or crate. args: {device} or {inventory, title}.
const Items := preload("res://ui/widgets/items.gd")
const Grid := preload("res://ui/widgets/slot_grid.gd")
const Card := preload("res://ui/widgets/item_card.gd")
const HOTBAR := 8

var store: Inventory
var _mine: Control
var _theirs: Control
var _card: Control
var _used_mine: Label
var _used_theirs: Label
var _picked: Control
var _take_only := false
var _accept: Array = []
var _locker := false                      ## a locker or rack of the base: can put everything away

func _init() -> void: super(); min_size = Vector2(1160, 0)

func open(args: Dictionary) -> void:
	store = args.get("inventory"); device = args.get("device")
	if device and store == null: store = device.inventory()
	if device:
		var script: String = device.def.get("script", ""); _take_only = script.ends_with("crafter.gd") or script.ends_with("auto_miner.gd") or script.ends_with("algae_tank.gd")
		var c: Dictionary = (device.get_script() as GDScript).get_script_constant_map()
		if c.get("ITEM") is String: _accept = [c.ITEM]               # a scrubber takes cartridges, a reactor pellets
		if Stores.is_rack(device):
			for id: String in Registry.items: if Assembly.part_type(id) != "": _accept.append(id)
	_locker = device != null and device.has_method("on_use") and device in Stores.devices(device.structure)
	super.open(args)
	if device == null: set_title(args.get("title", store.title if store else "Storage"))
	toggle_action = "interact"

func _build() -> void:
	if store == null or pockets() == null: content.add_child(UITheme.text("Nothing in here.", 17, UITheme.INK_DIM)); return
	var cols := UITheme.hbox(28); content.add_child(cols)
	var opts := {"take_only": _take_only, "accept": _accept}
	var a := UITheme.vbox(10); cols.add_child(a); _used_mine = _head(a, "Pockets", [["Put everything away", _stow, "Everything outside the hotbar goes to the locker where it belongs, anywhere in the base."], ["All in here", func() -> void: _store_all(), "Everything except your hotbar goes into this one."]] if _locker else [["Store matching", func() -> void: _all(pockets(), store, true), "Puts away everything this already holds some of."], ["Store all", func() -> void: _store_all(), "Everything except your hotbar."]] if not _take_only else [])
	_mine = Grid.new(); a.add_child(_mine); _mine.setup(pockets(), 8, 66.0)
	for i in HOTBAR: _mine.views[i].key_text = str(i + 1)
	var line := VSeparator.new(); cols.add_child(line)
	var b := UITheme.vbox(10); cols.add_child(b); _used_theirs = _head(b, device.def.get("name", store.title) if device and not _take_only and _accept.is_empty() else store.title, [["Take all", func() -> void: _all(store, pockets()), ""]] + ([["Sort", func() -> void: Items.sort(store); Sfx.play("ui_click"), ""]] if store.slots.size() > 6 else []))
	var n := store.slots.size(); var per := 10 if n > 40 else (6 if n > 12 else mini(n, 4))
	_theirs = Grid.new(); b.add_child(_theirs); _theirs.setup(store, per, 66.0, 0, -1, opts)
	for g: Control in [_mine, _theirs]: g.picked.connect(_pick); g.quick.connect(_send); g.used.connect(_send)
	content.add_child(UITheme.rule())
	var foot := UITheme.hbox(28); foot.custom_minimum_size.y = 150; content.add_child(foot)
	_card = Card.new(); _card.empty_text = "Shift-click or right-click sends a stack across. Drag to place it, hold Ctrl to drag half."; foot.add_child(_card); _card.put({})
	if _locker and not device.controls().is_empty(): foot.add_child(_labels())
	if _locker: content.add_child(footer())
	pockets().changed.connect(_counts); store.changed.connect(_counts); _counts(); _theirs.views[0].grab_focus()

## The painted word on the door, and where "Put everything away" sends that kind of thing.
func _labels() -> Control:
	var v := UITheme.vbox(6); v.custom_minimum_size.x = 500; v.add_child(UITheme.heading("Label on the door"))
	var g := GridContainer.new(); g.columns = 5; g.add_theme_constant_override("h_separation", 5); g.add_theme_constant_override("v_separation", 5); v.add_child(g); var group := ButtonGroup.new(); var now: String = device.get_control("keep")
	for w: String in device.controls()[0].options:
		var b := Button.new(); b.text = w; b.toggle_mode = true; b.button_group = group; b.button_pressed = w == now; b.custom_minimum_size.x = 96; g.add_child(b)
		b.pressed.connect(func() -> void: device.set_control("keep", w); Sfx.play("ui_click"); set_title(device.display_name()))
	return v
func _stow() -> void: device.call("on_use", Game.player, "alt_interact")

func _head(to: Container, title: String, acts: Array) -> Label:
	var h := UITheme.hbox(8); to.add_child(h); h.add_child(UITheme.heading(title))
	var l := UITheme.label("", "mono", 18, UITheme.INK_DIM); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(l)
	for a: Array in acts: h.add_child(UITheme.button(a[0], a[1], "primary" if a[1] == _stow else "normal", a[2]))
	return l
static func _used(inv: Inventory) -> String:
	var n := 0
	for s in inv.slots: n += int(not s.is_empty())
	return "%d/%d" % [n, inv.slots.size()]
func _counts() -> void:
	if not is_instance_valid(_used_mine): return
	_used_mine.text = _used(pockets()); _used_theirs.text = _used(store)
	if _picked and is_instance_valid(_picked): _card.put(_picked.slot())

func _pick(s: Control) -> void:
	if _picked and is_instance_valid(_picked): _picked.selected = false
	_picked = s; s.selected = true; _card.put(s.slot())
func _send(s: Control) -> void:
	var mine: bool = s.inv == pockets(); var it: Dictionary = s.slot()
	if it.is_empty(): return
	if mine and (_take_only or not Items.accepts(it.id, _accept)): _no("It does not go in there."); return
	if Items.send(s.inv, s.index, store if mine else pockets()) > 0: Sfx.play("pickup")
	else: _no("No room left in there." if mine else "Your pockets are full.")
func _no(why: String) -> void:
	Sfx.play("ui_error")
	if root: root.toast(why, "warn")
func _all(from: Inventory, to: Inventory, matching := false) -> void:
	var n := Items.send_all(from, to, matching)
	if n > 0: Sfx.play("pickup")
	elif not from.is_empty(): _no("Nothing in your pockets matches." if matching else "No room.")
func _store_all() -> void:
	var n := 0
	for i in range(HOTBAR, pockets().slots.size()):
		if not pockets().slots[i].is_empty() and Items.accepts(pockets().slots[i].id, _accept): n += Items.send(pockets(), i, store)
	if n > 0: Sfx.play("pickup")
	else: _no("Nothing to put away.")
