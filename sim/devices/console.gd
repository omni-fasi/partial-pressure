extends "res://sim/devices/_machine.gd"
## Station console: every room, circuit, pipe and tank of its structure. rooms(), circuits(), pipes() and tanks() give rows for a
## dedicated window; readouts() lists the same as text, after a few numbers programs can use (worst CO2, battery and so on).
const Monitor := preload("res://sim/devices/monitor.gd")
## How a status starts when a machine merely has nothing to do.
const CALM := ["Switched off", "Nothing", "Ready", "Hold", "Slack", "Night", "At ", "Floor is dry", "Water is below", "Warm enough", "Full", "Waiting", "Open the", "Open circuit", "Shut", "Steady",
	"Set to", "Keeping", "Pipe and room", "Rods are in", "Program finished", "Released", "Heating up", "Too thick"]

func demand(port: int) -> float: return super.demand(port) if port == 0 else 0.0
func tick(_dt: float) -> void: status = fault() if fault() != "" else power_fault(); active = status == ""

## [{room: Compartment, name, level 0..2, verdict, pressure, o2, co2, n2, he, h2 (kPa), temp (K), water (m3), depth (m), cells}]
func rooms() -> Array:
	var out := []
	for r in structure.compartments:
		var j: Array = Monitor.judge(r)
		out.append({"room": r, "name": r.name, "level": j[0], "verdict": j[1], "pressure": r.pressure(), "o2": r.partial(Defs.Gas.O2), "co2": r.partial(Defs.Gas.CO2),
			"n2": r.partial(Defs.Gas.N2), "he": r.partial(Defs.Gas.HE), "h2": r.partial(Defs.Gas.H2), "temp": r.temp, "water": r.water, "depth": r.water_depth(), "cells": r.cells.size()})
	return out

## [{net: Net, name, supply, demand, battery (W, + is discharging), stored, stored_max (J), satisfaction, eta (s until batteries are empty or full, INF)}]
func circuits() -> Array:
	var out := []
	for n in structure.nets:
		if n.type != Defs.NET_POWER or n.ports.size() < 2: continue
		var eta := INF
		if n.battery_flow > 1.0: eta = n.stored / n.battery_flow
		elif n.battery_flow < -1.0: eta = (n.stored_max - n.stored) / -n.battery_flow
		out.append({"net": n, "name": "Circuit %d" % (out.size() + 1), "supply": n.supply, "demand": n.demand, "battery": n.battery_flow,
			"stored": n.stored, "stored_max": n.stored_max, "satisfaction": n.satisfaction, "eta": eta, "overload": n.overload > 0.0})
	return out

static func gas_text(m: GasMix) -> String:
	var parts := []
	for i in Defs.GAS_COUNT:
		if m.fraction(i) >= 0.005: parts.append([m.fraction(i), "%s %d%%" % [Defs.GAS_NAMES[i], roundi(m.fraction(i) * 100.0)]])
	parts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return ", ".join(parts.map(func(p: Array) -> String: return p[1])) if m.total() > 1e-3 and parts.size() > 0 else "empty"

## Gas and water nets with at least one pipe: [{net, name, type, pressure, limit (kPa), text, fill 0..1}]
func pipes() -> Array:
	var out := []; var g := 0; var w := 0
	for n in structure.nets:
		if n.lines.is_empty(): continue
		if n.type == Defs.NET_GAS:
			g += 1
			out.append({"net": n, "type": n.type, "name": "Gas pipe %d" % g, "pressure": n.pressure(), "limit": n.capacity(), "text": gas_text(n.mix), "fill": clampf(n.pressure() / n.capacity(), 0.0, 1.0)})
		elif n.type == Defs.NET_WATER:
			w += 1
			out.append({"net": n, "type": n.type, "name": "Water pipe %d" % w, "pressure": 0.0, "limit": 0.0, "text": "%s of %s" % [Fmt.litres(n.water), Fmt.litres(n.volume)], "fill": n.fill()})
	return out

## Every tank: [{device, name, type, pressure, text, fill 0..1}]
func tanks() -> Array:
	var out := []
	for d: Device in structure.devices.values():
		if not d.def.has("volume"): continue
		var n := d.net(int(d.def.get("volume_port", 0)))
		if n == null: continue
		if n.type == Defs.NET_GAS: out.append({"device": d, "name": d.display_name(), "type": n.type, "pressure": n.pressure(), "text": gas_text(n.mix), "fill": clampf(n.pressure() / 20000.0, 0.0, 1.0)})
		else: out.append({"device": d, "name": d.display_name(), "type": n.type, "pressure": 0.0, "text": "%s of %s" % [Fmt.litres(n.fill() * float(d.def.volume)), Fmt.litres(d.def.volume)], "fill": n.fill()})
	return out

## Machines that say they have a problem: [{device, name, text}]
func faults() -> Array:
	var out := []
	for d: Device in structure.devices.values():
		if d.finished() and d.on and d.status != "" and not CALM.any(func(c: String) -> bool: return d.status.begins_with(c)): out.append({"device": d, "name": d.display_name(), "text": d.status})
	return out

func readouts() -> Array:
	var rs := rooms(); var cs := circuits()
	var worst := 0; var co2 := 0.0; var o2 := INF; var water := 0.0; var supply := 0.0; var need := 0.0; var stored := 0.0; var room_for := 0.0
	for r in rs:
		worst = maxi(worst, r.level); water += r.water
		if r.level < 2 or r.pressure > 40.0 and r.water < r.cells * Defs.CELL_VOL * 0.9: co2 = maxf(co2, r.co2); o2 = minf(o2, r.o2)
	for c in cs: supply += c.supply; need += c.demand; stored += c.stored; room_for += c.stored_max
	var bad := faults().size(); var say := "All well"
	for r in rs:
		if r.level == worst and worst > 0: say = "%s: %s" % [r.name, r.verdict]
	if worst == 0 and bad > 0: say = "%d machine%s wanting attention" % [bad, "" if bad == 1 else "s"]
	var out := [
		{"key": "state", "label": "Station", "value": say, "unit": "", "kind": "text", "warn": worst > 0 or bad > 0},
		{"key": "danger", "label": "Worst room", "value": worst, "unit": "", "hidden": true},
		{"key": "co2", "label": "Highest CO2", "value": co2, "unit": "kPa", "kind": "gas", "warn": co2 >= 1.0},
		{"key": "o2", "label": "Lowest oxygen", "value": o2 if o2 < INF else 0.0, "unit": "kPa", "kind": "gas", "warn": o2 < 16.0},
		{"key": "water", "label": "Water aboard", "value": water * 1000.0, "unit": "L"},
		{"key": "supply", "label": "Power made", "value": supply, "unit": "W"},
		{"key": "demand", "label": "Power wanted", "value": need, "unit": "W", "warn": need > supply and stored <= 0.0},
		{"key": "battery", "label": "Batteries", "value": 100.0 * stored / room_for if room_for > 0.0 else 0.0, "unit": "%", "kind": "bar", "min": 0.0, "max": 100.0},
	]
	var next := Forecast.base(structure)
	out.append({"key": "runs_out", "label": "Runs out first", "value": "%s, %s" % [next[0].label, Fmt.time(next[0].eta)] if not next.is_empty() else "Nothing within three days",
		"unit": "", "kind": "text", "warn": not next.is_empty() and next[0].level > 0})
	for r in rs:
		out.append({"key": "room_%d" % (r.room as Compartment).id, "label": r.name, "kind": "text", "unit": "", "warn": r.level > 0,
			"value": "Flooded" if (r.room as Compartment).flooded() else "%s, O2 %.1f, CO2 %.2f, %s. %s" % [Fmt.bar(r.pressure), r.o2, r.co2, Fmt.temp(r.temp), r.verdict]})
	for i in cs.size():
		var c: Dictionary = cs[i]
		out.append({"key": "circuit_%d" % (i + 1), "label": c.name, "kind": "text", "unit": "", "warn": c.satisfaction < 0.99,
			"value": "%s of %s%s" % [Fmt.watts(c.supply), Fmt.watts(c.demand), ", batteries %d%%" % int(100.0 * c.stored / c.stored_max) if c.stored_max > 0.0 else ""]})
	var ps := pipes()
	for p in ps:
		out.append({"key": String(p.name).to_lower().replace(" ", "_"), "label": p.name, "kind": "text", "unit": "", "warn": p.type == Defs.NET_GAS and p.fill > 0.9,
			"value": "%s, %s" % [Fmt.bar(p.pressure), p.text] if p.type == Defs.NET_GAS else p.text})
	var ts := tanks()
	for i in ts.size():
		out.append({"key": "tank_%d" % (i + 1), "label": ts[i].name, "kind": "text", "unit": "",
			"value": "%s, %s" % [Fmt.bar(ts[i].pressure), ts[i].text] if ts[i].type == Defs.NET_GAS else ts[i].text})
	return out
