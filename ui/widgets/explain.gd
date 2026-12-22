extends RefCounted
## Says in one plain sentence why a machine is not doing its job and what to do about it.
const Show := preload("res://ui/widgets/show.gd")

## Status text (beginning is enough) -> [level, what to do]. level: 0 it is fine like this, 1 it waits for something, 2 it needs you.
const WHY := [
	["Switched off", 1, "Turn it on with the switch above."],
	["Broken", 2, "Hold the welder on it until it is whole again."], ["Burst", 2, "Weld it. The pipe leaks until you do."], ["Core is ruined", 2, "Weld it, and find out why it had no coolant."],
	["Under water", 2, "The water in this room covers it. Seal the leak, then run a bilge pump."], ["Needs a dry room", 2, "It has to stand inside a sealed room with air in it."], ["Needs a sealed, dry room", 2, "Close the room and pump the water out."],
	["Needs open water", 2, "Build it outside, not in a room."], ["Room is flooded", 2, "Seal the leak and pump the water out."],
	["No power cable", 2, "Run a cable from its power socket to your circuit."], ["No cable on the input", 2, "Run a cable from your main circuit to its input."], ["No cable on the output", 1, "Run a cable from its output to the circuit it should feed."], ["No cable", 2, "Run a cable to it."],
	["No power. The release", 1, "The emergency release still opens the doors."], ["Input side has no power", 2, "The circuit it takes from is dead."], ["Tripped", 2, "More was drawn than its limit. Switch something off, then turn it on again."],
	["No light. No power", 2, "Its lamp has no power. Algae do nothing in the dark."], ["No light", 1, "Too little light reaches it."], ["Open circuit", 1, "The switch is open. Turn it on to join the two sides."], ["No seabed", 2, "It has to stand right on the seabed."], ["Night", 0, "It starts again in the morning."], ["Too deep for daylight", 2, "Light mats need less than about 40 m of water above them."],
	["Slack water", 0, "The tide is turning. The current comes back within a few minutes."], ["In the wake", 1, "Another turbine takes its current. Keep them 8 m apart."],
	["No vent under it", 2, "It only works standing on a hydrothermal vent."], ["Sharing the vent", 1, "Two machines split what this vent gives."],
	["No gas pipe", 2, "Run a pipe to its gas port."], ["No oxygen pipe", 2, "Run a pipe from an oxygen source to its O2 port."], ["No hydrogen pipe", 2, "Run a pipe from the electrolyser to its H2 port."],
	["No hydrogen", 1, "The hydrogen pipe is empty."], ["No oxygen in the pipe", 1, "What is in the pipe holds no oxygen. Check where it comes from."], ["No oxygen", 1, "The oxygen pipe is empty."],
	["No pipe on inlet", 2, "Both inlets need a pipe."], ["No pipe on the inlet", 2, "Nothing can reach it. Run a pipe to the inlet."], ["No pipe on the CO2", 1, "Captured CO2 has nowhere to go. Pipe it to an overboard vent."], ["No pipe on the", 2, "Whatever comes out has nowhere to go. Run a pipe from that port."], ["No pipe", 1, "Run a pipe to it."],
	["Pipe on one side only", 1, "It needs a pipe on both sides to join them."], ["Same pipe on both sides", 2, "Its two ports lead to one pipe. Take out the piece that goes around it."], ["Same circuit on both sides", 2, "A cable goes around it. Take that out."],
	["Outlet runs back", 2, "What leaves comes in again. Separate the two pipes."], ["Both inlets are the same", 2, "Both inlets are fed from one pipe. They need two different gases."],
	["Pipe is full", 1, "The pressure limit is reached. Use some gas or add a tank."], ["Oxygen pipe is full", 0, "Nothing to do until somebody breathes. It starts again by itself."], ["Hydrogen pipe is full", 1, "Burn it in a fuel cell, store it in a tank or vent it overboard."], ["CO2 pipe is full", 1, "Vent it overboard."], ["Filtered pipe is full", 1, "Use the gas or add a tank."],
	["Pipe is empty", 1, "Nothing is coming through the pipe. Follow it back to its source."], ["Nothing in the pipe", 1, "Follow the pipe back to its source."], ["Inlet A is empty", 1, "No gas on inlet A."], ["Inlet B is empty", 1, "No gas on inlet B."], ["Waiting for gas", 1, "The inlet pipe is empty."],
	["Inlet pressure is too low", 1, "The inlet has less pressure than the outlet. A pump can push it uphill."], ["Waiting for pressure", 1, "The pipe is not at the pressure it waits for yet."], ["Waiting. The sea pushes", 1, "The pipe needs more pressure than the water outside."],
	["Gas is escaping", 2, "The room is full and gas bubbles out through an opening. Lower the target pressure."], ["Hydrogen is going into the room", 2, "The hydrogen outlet has no pipe. Above 4% the first spark sets it off."], ["Hydrogen in the room", 2, "Stop everything that sparks and change the air."],
	["Over its rated pressure", 2, "It will burst. Let gas out now."],
	["Low power", 1, ""], ["No power", 2, ""],
	["No cartridge", 2, "Put a soda lime cartridge in."], ["Cartridge spent", 2, "Put in a new soda lime cartridge. The chemistry bench makes them."], ["Cartridge nearly spent", 1, "Have the next one ready."],
	["Tray is full", 2, "Take the finished parts out."], ["Hopper is full", 1, "Take the ore out."], ["Nothing queued", 0, "Pick a recipe."],
	["No water tank", 2, "Make water needs somewhere to go. Put a water tank on the pipe."], ["Full tanks", 0, "All the water tanks are full."], ["Full. Disconnect", 0, "Take the cylinder off, or it stays on the hose."], ["Full", 0, "No room left inside."], ["No water in the pipe", 1, "The tanks are empty. A desalinator fills them."],
	["Water comes in as fast", 2, "The leak is as big as the pump. Find it and weld it."], ["Not getting anywhere", 2, "Something lets water in faster than it leaves."], ["Water is below", 0, "What is left does not reach the pump."], ["Floor is dry", 0, "It starts by itself when water comes in."],
	["No fuel", 2, "Load a fuel pellet."], ["No coolant", 2, "The coolant pipe is dry. Refill the water tank before it melts."], ["Core is overheating", 2, "Lower the rods or get water to it."], ["Scrammed. Cooling", 1, "The rods dropped. Wait until it is cool."], ["Scrammed. Ready", 1, "Switch the scram off to start it again."], ["Rods are in", 0, "Raise the rod limit to start it."],
	["Starved of CO2", 0, "The algae need CO2. Good sign for you."], ["Too cold for algae", 1, "Warm the room above 6 °C."], ["Too hot for algae", 1, "Cool the room."], ["Too thick", 1, "Harvest it, or it stops growing."],
	["No door", 2, "Mount it within 4 m of a door or hatch."], ["The door is gone", 2, "The door it worked has been removed."], ["The door is locked", 1, "An airlock controller holds that door."], ["Interlock", 1, "It will not open a door against water or pressure."],
	["No sea behind", 2, "It needs an outer wall with open water behind it."], ["Hose does not reach", 2, "Too deep for the hose. Build it in shallower water."], ["Storm", 1, "The float is under water until the storm has passed."], ["Nothing to carry", 0, "Nothing on the output side asks for power."],
	["Nothing flows", 0, "Both sides are at the same pressure."], ["Nothing moves", 1, "Pressure is equal, or the source is empty."], ["Starved", 1, ""], ["Empty", 1, "Nothing in it yet."], ["Set to zero", 1, "Raise the setting."],
	["Shutter is closed", 1, "Open it in the settings."], ["Shut", 1, "Open it to let gas through."], ["At its limit", 1, "It passes as much as you allowed."],
]
const FINE := ["Holding", "Ready", "At temperature", "Warm enough", "At its set pressure", "Already open", "Heating up", "Pipe and room are even", "Program finished", "Steady", "Rough surface", "Waiting for the batteries", "Released", "Nothing to run", "Nothing to charge"]

## {level: 0..2, text: headline, detail: sentence}
static func why(d: Device) -> Dictionary:
	var st := d.status
	if d.hp <= 0.0 and st == "": st = "Broken. Weld it."
	if not d.on: st = "Switched off" if st == "" or st == "Switched off" else st
	if st == "":
		var t := "Running" if d.active else ("Idle" if float(d.def.get("watts", 0.0)) > 0.0 else "Ready")
		if d.hp < 0.6: return {"level": 1, "text": t + ", damaged", "detail": "It works at reduced strength. Weld it."}
		return {"level": 0, "text": t, "detail": ""}
	if st.begins_with("No power") and not st.begins_with("No power cable") and not st.begins_with("No power."): return {"level": 2, "text": st, "detail": power_reason(d, st)}
	if st == "Low power": return {"level": 1, "text": st, "detail": power_reason(d, st)}
	for f: String in FINE:
		if st.begins_with(f): return {"level": 0, "text": st, "detail": ""}
	for w: Array in WHY:
		if st.begins_with(w[0]): return {"level": w[1], "text": st, "detail": w[2]}
	return {"level": 0 if d.active else 1, "text": st, "detail": ""}

static func power_reason(d: Device, st: String) -> String:
	for i in d.ports().size():
		if d.port_type(i) != Defs.NET_POWER: continue
		var n := d.net(i)
		if n == null or n.lines.is_empty(): return "Run a cable from its power socket to your circuit."
		if n.overload > 1.0: return "The cable carries %s and no more. Run heavy cable, or run fewer machines at once." % Fmt.watts(n.capacity())
		if n.sparing and d.priority == 2: return "What is left in the battery is kept for the air and the lamps. Make more power, or wait for the tide."
		if n.supply + maxf(n.battery_flow, 0.0) < 1.0: return "Nothing feeds this circuit right now%s." % (" and its batteries are flat" if n.stored_max > 0.0 else ". It has no battery")
		return "The circuit wants %s and gets %s. Make more power, or let something else go first." % [Fmt.watts(n.demand), Fmt.watts(n.delivered)]
	return "" if st != "" else ""
