extends UIWindow
## The bunk: how long you would sleep, and whether the room will still be fit to live in when you wake. args {device: the bed}
const Kit := preload("res://ui/widgets/kit.gd")
const Pilot := preload("res://ui/widgets/lamp.gd")
const Tube := preload("res://ui/widgets/tube.gd")
var _bed: Device
var _rows := {}
var _go: Button
var _say: Label
var _clock: Label
var _co2_was := -1.0
var _rate := 0.0                         ## CO2 kPa per second, measured while the window is open

func _init() -> void:
	super(); window_title = "Bunk"; min_size = Vector2(820, 600)

func open(args: Dictionary) -> void:
	_bed = args.get("device") as Device
	if _bed == null: _bed = find_bed()
	if _bed: set_title(_bed.display_name())
	var tube := Tube.make("", 12.0); content.add_child(tube); _clock = UITheme.label("", "mono_bold", 40, UITheme.TUBE); _clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; tube.body.add_child(_clock)
	_say = UITheme.text("", 17, UITheme.INK_DIM); content.add_child(_say)
	content.add_child(Kit.section("While you are asleep"))
	var block := UITheme.block(14.0); content.add_child(block); var rows := UITheme.vbox(4); block.add_child(rows)
	for k: Array in [["air", "Oxygen"], ["co2", "CO2"], ["power", "Power"], ["water", "Water"], ["warm", "Temperature"]]:
		var h := UITheme.hbox(12); h.custom_minimum_size.y = 40; rows.add_child(h)
		var lamp := Pilot.make(26.0); h.add_child(Kit.pad(2)); h.add_child(lamp); h.add_child(Kit.cell(k[1], 140, "body", 18)); var v := Kit.cell("", 150, "mono", 18); h.add_child(v); var t := UITheme.text("", 16, UITheme.INK_DIM); h.add_child(t); _rows[k[0]] = [lamp, v, t]
	content.add_child(Kit.grow(Kit.pad(2), false, true))
	content.add_child(UITheme.text("Bad air, water or an alarm wakes you. The game is saved in the morning.", 16, UITheme.INK_DIM))
	var b := UITheme.hbox(10); b.alignment = BoxContainer.ALIGNMENT_END; content.add_child(b)
	_go = UITheme.button("Sleep", _sleep, "primary"); _go.custom_minimum_size = Vector2(260, 50); b.add_child(_go)
	_refresh(); Sim.stepped.connect(_on_step)
func _exit_tree() -> void:
	if Sim.stepped.is_connected(_on_step): Sim.stepped.disconnect(_on_step)
var _t := 0.0
func _on_step(dt: float) -> void:
	_t += dt
	if _t >= 0.5: _measure(_t); _t = 0.0; _refresh()

static func find_bed() -> Device:
	for s: Structure in Sim.structures.values():
		for d: Device in s.devices.values():
			if d.def_id == "bed": return d
	return null
func _measure(dt: float) -> void:
	var r := _bed.room() if _bed and _bed.structure else null
	if r == null: return
	var now := r.partial(Defs.Gas.CO2)
	if _co2_was >= 0.0: _rate = lerpf(_rate, (now - _co2_was) / dt, 0.15)
	_co2_was = now

func _put(id_: String, level: int, value: String, text: String) -> void:
	var r: Array = _rows[id_]; r[0].put(level); Kit.put(r[1], value); Kit.put(r[2], text, UITheme.INK_DIM if level == 0 else UITheme.ink_level(level))

func _refresh() -> void:
	if _bed == null or _bed.structure == null: _go.disabled = true; Kit.put(_say, "There is no bunk here."); return
	var long := float(_bed.call("duration")) if _bed.has_method("duration") else 360.0
	var hours := long / (Defs.DAY_LENGTH / 24.0); var now := Game.day_phase() * 24.0; var then := fposmod(now + hours, 24.0)
	Kit.put(_clock, "%02d:%02d   to   %02d:%02d" % [int(now), int(fposmod(now, 1.0) * 60.0), int(then), int(fposmod(then, 1.0) * 60.0)], UITheme.TUBE)
	_go.text = "Sleep %d hours" % roundi(hours) if hours >= 1.5 else "Sleep an hour"
	var why := String(_bed.call("unsafe")) if _bed.has_method("unsafe") else ""
	_go.disabled = why != ""
	Kit.put(_say, why + "." if why != "" else "%d minutes pass for you and for every machine in the base." % maxi(1, roundi(long / 60.0)), UITheme.INK_WARN if why != "" else UITheme.INK_DIM)
	var r := _bed.room()
	if r == null: return
	var o2 := r.partial(Defs.Gas.O2); var co2 := r.partial(Defs.Gas.CO2); var later := co2 + maxf(_rate, 0.0) * long
	_put("air", 2 if o2 < 16.0 or o2 > 140.0 else (1 if o2 < 18.0 or o2 > 50.0 else 0), "%.1f kPa" % o2, "Enough" if o2 >= 18.0 and o2 <= 50.0 else ("Too little" if o2 < 18.0 else "Too rich for a whole night"))
	var bad := co2 >= 1.0 or later >= 2.0
	_put("co2", 2 if co2 >= 1.0 else (1 if later >= 1.0 else 0), "%.2f kPa" % co2, "Holding steady" if _rate <= 0.00002 else ("Reaches %.1f kPa by the end. It will wake you" % minf(later, 99.0) if bad else "Reaches %.1f kPa by the end" % later))
	var n := _supply(); var flow := n.battery_flow if n else 0.0
	if n == null: _put("power", 1, "None", "No machine in this room is on a circuit")
	elif n.satisfaction < 0.98: _put("power", 2, "%d%%" % int(n.satisfaction * 100.0), "Already short")
	elif flow > 1.0:
		var left := n.stored / flow
		_put("power", 1 if left < long else 0, "%d%%" % int(100.0 * n.stored / maxf(n.stored_max, 1.0)), "Batteries last %s at this rate" % Fmt.time(left) + (", not the night" if left < long else ""))
	else: _put("power", 0, "%d%%" % int(100.0 * n.stored / n.stored_max) if n.stored_max > 0.0 else "OK", "Covered. The tide goes slack four times a day" if n.stored_max > 0.0 else "Covered for now, with no battery behind it")
	var deep := r.water_depth()
	_put("water", 2 if deep > 0.3 else (1 if deep > 0.02 else 0), "%d cm" % int(deep * 100.0), "Dry" if deep <= 0.02 else "Find the leak first")
	_put("warm", 1 if r.temp < 283.0 or r.temp > 308.0 else 0, Fmt.temp(r.temp), "Comfortable" if r.temp >= 283.0 and r.temp <= 308.0 else ("You will wake up cold" if r.temp < 283.0 else "Too hot to rest well"))

## The circuit the machines of this room hang on; the one with a battery wins.
func _supply() -> Net:
	var best: Net = null
	for n in _bed.structure.nets:
		if n.type != Defs.NET_POWER or n.ports.size() < 2: continue
		if best == null or n.stored_max > best.stored_max or n.stored_max == best.stored_max and n.demand > best.demand: best = n
	return best

func _sleep() -> void:
	var b := _bed; close()
	if b and b.has_method("on_use"): b.on_use(Game.player, "interact")
