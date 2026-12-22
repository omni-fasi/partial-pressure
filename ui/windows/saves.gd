extends UIWindow
## Saved games. args {mode: "load" | "save"}. Newest first, each with a picture, the day, the depth and the time it was written.
const Kit := preload("res://ui/widgets/kit.gd")
const Tube := preload("res://ui/widgets/tube.gd")
const Autosave := preload("res://main/autosave.gd")
const KNOWN := {"quick": "Quick save", "auto": "After sleep", "exit": "Saved on leaving", "auto_1": "Autosave", "auto_2": "Autosave", "auto_3": "Autosave"}
var _mode := "load"
var _list: VBoxContainer
var _name: LineEdit

func _init() -> void:
	super(); window_title = "Load a game"; min_size = Vector2(980, 760); pauses = true; show_strip = false

func open(args: Dictionary) -> void:
	_mode = args.get("mode", "load")
	if _mode == "save":
		set_title("Save the game")
		var why := Autosave.danger() if Game.state == Game.State.PLAYING else ""
		var h := UITheme.hbox(10); content.add_child(h)
		_name = LineEdit.new(); _name.placeholder_text = "Name, if you like"; _name.max_length = 40; Kit.grow(_name); h.add_child(_name)
		_name.text_submitted.connect(func(_t: String) -> void: _save_new())
		h.add_child(UITheme.button("Save as new", _save_new, "primary"))
		if why != "": content.add_child(UITheme.text("Not the best moment: %s. Keep an older save as well." % why.trim_suffix(".").to_lower() if not why.begins_with("CO2") else "Not the best moment: %s. Keep an older save as well." % why, 16, UITheme.INK_WARN))
		_name.grab_focus.call_deferred()
	_list = UITheme.vbox(8); content.add_child(UITheme.scroll(_list))
	_fill()

static func title_of(slot: String, meta: Dictionary) -> String:
	if String(meta.get("title", "")) != "": return meta.title
	if KNOWN.has(slot): return KNOWN[slot]
	return "Save %s" % slot.trim_prefix("save_").lstrip("0") if slot.begins_with("save_") else slot.capitalize()

## "today 14:05" from "2026-12-21 14:05:33".
static func when(text: String) -> String:
	if text.length() < 16: return text
	var day := text.left(10); var clock := text.substr(11, 5); var now := Time.get_unix_time_from_datetime_string(Time.get_datetime_string_from_system())
	if day == Time.get_date_string_from_system(): return "Today, " + clock
	if day == Time.get_date_string_from_unix_time(int(now) - 86400): return "Yesterday, " + clock
	return "%d %s %s, %s" % [day.right(2).to_int(), ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][clampi(day.substr(5, 2).to_int() - 1, 0, 11)], day.left(4), clock]

static func sorted() -> Array:
	var out := Game.list_saves()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.meta.get("when", "")) > String(b.meta.get("when", "")))
	return out

func _fill() -> void:
	UITheme.clear(_list)
	var saves := sorted()
	for s: Dictionary in saves: _list.add_child(_row(s, s == saves[0]))
	if saves.is_empty():
		var l := UITheme.label("No saved games yet.", "body", 18, UITheme.INK_DIM); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.custom_minimum_size.y = 200; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; _list.add_child(l)

func _row(s: Dictionary, newest := false) -> Control:
	var m: Dictionary = s.meta; var slot: String = s.slot
	var p := UITheme.block(10.0); var h := UITheme.hbox(16); p.add_child(h)
	var pic := TextureRect.new(); pic.custom_minimum_size = Vector2(176, 99); pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; pic.clip_contents = true
	var frame := PanelContainer.new(); frame.add_theme_stylebox_override("panel", UITheme.box(Color("05090b"), UITheme.SEAM, 1, 2, 1.0)); frame.add_child(pic); h.add_child(frame)
	var bytes: PackedByteArray = m.get("thumb", PackedByteArray())
	if not bytes.is_empty():
		var img := Image.new()
		if img.load_jpg_from_buffer(bytes) == OK: pic.texture = ImageTexture.create_from_image(img)
	if pic.texture == null:                                    # no picture: its depth on a little screen
		h.remove_child(frame); frame.queue_free(); var t := Tube.make("", 8.0); t.custom_minimum_size = Vector2(180, 102); h.add_child(t); t.body.alignment = BoxContainer.ALIGNMENT_CENTER
		var l := UITheme.label("%d m" % int(m.get("depth", 0)), "mono_bold", 32, UITheme.TUBE); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; t.body.add_child(l)
	var v := UITheme.vbox(5); v.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(Kit.grow(v))
	v.add_child(UITheme.label(title_of(slot, m), "head", 25))
	v.add_child(UITheme.label("Day %d, at %d m. %s" % [int(m.get("day", 1)), int(m.get("depth", 0)), "Creative" if m.get("creative", false) else String(s.get("difficulty", "standard")).capitalize()], "body", 17, UITheme.INK))
	v.add_child(UITheme.label(when(m.get("when", "")), "body", 16, UITheme.INK_DIM))
	var act := UITheme.hbox(8); act.alignment = BoxContainer.ALIGNMENT_END; h.add_child(act)
	if _mode == "load": act.add_child(UITheme.button("Load", _load.bind(slot), "primary" if newest else "normal"))
	elif not KNOWN.has(slot): act.add_child(UITheme.button("Overwrite", _overwrite.bind(slot, m)))
	act.add_child(UITheme.button("Delete", _delete.bind(slot, m), "quiet"))
	for b in act.get_children(): b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p

func _load(slot: String) -> void:
	var go := func() -> void:
		if Game.read_save(slot).is_empty(): root.toast("That save cannot be read.", "bad"); return
		Kit.veil("Going back down", func() -> void: Game.start_load(slot))
	if Game.state == Game.State.PLAYING or Game.state == Game.State.PAUSED:
		var s: float = Autosave.it.since() if Autosave.it else -1.0
		if s < 0.0 or s > 20.0: Kit.ask(self, "Leave this game?", "Everything since the last save is lost.", "Load", go); return
	go.call()

static func free_slot() -> String:
	var i := 1
	while FileAccess.file_exists(Game.save_path("save_%02d" % i)): i += 1
	return "save_%02d" % i
func _save_new() -> void: _write(free_slot(), _name.text.strip_edges())
func _overwrite(slot: String, m: Dictionary) -> void:
	Kit.ask(self, "Overwrite \"%s\"?" % title_of(slot, m), "The game from day %d is replaced by this one." % int(m.get("day", 1)), "Overwrite", func() -> void: _write(slot, m.get("title", "")))
func _write(slot: String, title: String) -> void:
	var ok: bool = Autosave.it.save(slot, title) if Autosave.it else Game.save_game(slot)
	if ok: root.toast("Game saved.", "good"); close()
	else: root.toast("Could not save here.", "bad")
func _delete(slot: String, m: Dictionary) -> void:
	Kit.ask(self, "Delete \"%s\"?" % title_of(slot, m), "It cannot be brought back.", "Delete", func() -> void: DirAccess.remove_absolute(Game.save_path(slot)); _fill())
