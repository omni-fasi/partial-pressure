extends RefCounted
## Logic: rules, the chip language, examples, and the machines that sense and act.
static func _examples() -> String:
	var b := "Programs that work as they are. Copy one, change the names to match your machines, put it on a controller.\n\n"
	for e: Dictionary in LogicVM.EXAMPLES:
		b += "[b]%s[/b]\n" % e.title
		if e.get("note", "") != "": b += "%s\n" % e.note
		b += "[code]%s[/code]\n\n" % String(e.source).strip_edges()
	return b

static func data() -> Dictionary:
	var o := {}
	o["logic_rules"] = {"title": "Logic rules", "cat": "Logic", "order": 10, "links": ["dev_logic_chip", "logic_chip_language", "logic_examples", "dev_wall_monitor", "dev_alarm", "program_words"], "body": """Rules are the easy half of logic. If this, then that. Most bases never need more.

A [url=dev_logic_chip]logic controller[/url] has a list of rows. Each row has:
[ul]
When: one or more conditions. All must be true.
Then: what to set when they are.
Else: what to set when they are not (optional).
[/ul]
A condition is a machine, a value, a comparison and a number: "Air monitor, CO2, above, 0.6". An action is a machine, a value and a number: "Lime scrubber, On, 1".

[b]Hysteresis.[/b] Every condition has a Band. "CO2 above 1.0, band 0.3" switches on above 1.0 and off again only below 0.7. Without a band a rule chatters around its threshold. Use one on everything.

[b]Timing.[/b] A row acts the moment its truth changes, then re-asserts its outputs once a second. Rows run top to bottom, so a row lower down wins. A row with no conditions never fires.

[b]Reach.[/b] A controller sees every machine on its data cable and on its own power circuit, the power circuits of everything on the data cable, and whatever shares a pipe with any of those. A transformer or breaker ends a circuit; a data cable bridges it. If a rule names a machine out of reach the controller says so in its status.

[b]What can be read.[/b] Every machine has On, Active and Power. The rest are the readouts and controls in its window: the same names. A monitor gives pressure, o2, co2, n2, he, h2, temp, water, sea. A battery gives charge. A vent gives target and mode. Text readouts cannot be compared.

[b]A dead sensor reads as no number.[/b] A monitor with no power gives nan, not zero, and every comparison with it is false. Design for it: a rule that only turns the scrubber off when the CO2 is low will leave it on when the monitor dies.

[b]Examples worth copying.[/b]
[ul]
CO2 above 0.6, band 0.3: Lime scrubber On 1. Else On 0.
Battery charge under 25, band 10: Fabricator On 0, Heater On 0.
Water on the floor above 5 cm: Alarm trip 2.
[/ul]

When a rule cannot say it, write a program. See [url=logic_chip_language]the chip language[/url]."""}
	o["logic_chip_language"] = {"title": "The chip language", "cat": "Logic", "order": 20, "links": ["logic_rules", "logic_examples", "program_words", "dev_logic_chip"], "body": """One instruction per line. 128 lines at most. 16 registers. Everything is a number.

[b]Shape of a program.[/b] The program runs from the top and starts again when it reaches the end, at most once every tenth of a second. It does up to 120 units of work in that time. Most instructions cost 1. Reading or writing a machine costs 4, and a group instruction costs 4 for every machine in it. Use [code]sleep[/code] to wait longer between passes.

[b]Registers.[/b] r0 to r15. Give them names:
[code]alias co2 r0
alias mon "Air monitor"
define LIMIT 0.6[/code]
[code]alias[/code] names a register or a machine. [code]define[/code] names a number. [code]#[/code] starts a comment.

[b]Machines.[/b] A machine is known by its label (set in its window) or by its type: [code]air_monitor[/code], [code]lime_scrubber[/code]. Two of one type are [code]active_vent[/code] and [code]active_vent_2[/code].
[code]read r0 mon co2[/code] puts the monitor's CO2 in r0.
[code]write vent target r1[/code] sets the vent's target.
[code]mean r0 battery charge[/code] averages the charge of every battery in reach. Also [code]total[/code], [code]least[/code], [code]most[/code].
[code]writeall lime_scrubber On 1[/code] switches every lime scrubber on.
On and Active and Power exist on everything. Modes count from 0. A button (an action, such as Restart) is pressed when you write a value above 0.5.

[b]nan.[/b] No reading is not a number. Every comparison with nan is false and writing nan does nothing. [code]jnan r0 label[/code] jumps when there is no reading.

[b]Maths.[/b] [code]move[/code] puts a value in a register. Then add sub mul div mod min max pow abs floor round sqrt sin clamp select. Comparisons give 1 or 0: gt lt ge le eq ne and or not isnan. Dividing by zero gives nan.

[b]Flow.[/b] Labels end with a colon. [code]jump[/code], [code]jgt r0 5 label[/code] (and jlt jle jge jeq jne), [code]jz[/code], [code]jnz[/code], [code]call[/code] and [code]ret[/code] for subroutines (16 deep). [code]sleep 2[/code] waits two seconds. [code]yield[/code] waits for the next tick. [code]halt[/code] stops.

[b]Time.[/b] [code]clock r0[/code] is seconds since the start. [code]hour r0[/code] is the time of day, 0 to 24. [code]rand r0[/code] is 0 to 1.

[b]Talking to people.[/b] [code]read r0 self dial[/code] reads the dial on the controller: a number you set in its window. [code]write self out r0[/code] shows a number on the controller and to other controllers.

[b]Errors.[/b] A mistake at compile time names the line. A runtime fault stops the program and it restarts itself after three seconds. The status line says which: "no device 'vent' in reach", "'mon' has no 'co2'".

[b]Reading an example.[/b] A cut-down "Scrub CO2 on demand":
[code]alias mon air_monitor
define START 0.6
define STOP 0.25
  read r0 mon co2
  jnan r0 run
  jgt r0 START run
  jge r0 STOP wait
  writeall lime_scrubber On 0
  jump wait
run:
  writeall lime_scrubber On 1
wait:
  sleep 1[/code]
Read the CO2. If there is no reading, run. If it is over 0.6, run. If it is between 0.25 and 0.6, do nothing: that is the hysteresis. If it is under 0.25, switch off. Wait a second. The program restarts. Every path ends at wait.

The complete word list is in [url=program_words]program words[/url]. The editor on the chip shows the line it is on and the work it spends."""}
	o["logic_examples"] = {"title": "Logic examples", "cat": "Logic", "order": 30, "links": ["logic_chip_language", "logic_rules", "dev_logic_chip", "dev_wall_monitor", "dev_room_vent", "dev_scrubber_lime"], "body": _examples() + """Each of these is also in the editor on the controller. Put the controller on the same data cable as the machines it names."""}
	o["dev_wall_monitor"] = {"title": "Air monitor", "cat": "Logic", "order": 100, "device": "wall_monitor", "links": ["partial_pressure", "co2_first", "dev_alarm", "logic_rules", "moon_pools"], "body": """Shows and reports pressure, gases, water and temperature of the room.

{key:interact} opens it. It shows a verdict first, in words, and the numbers under it.

[b]The verdict.[/b] The one place that says what air is safe.
[table=3]
[cell][b]Level[/b]   [/cell][cell][b]Words[/b]   [/cell][cell][b]When[/b][/cell]
[cell]Danger   [/cell][cell]Flooded; almost no pressure   [/cell][cell]Room flooded; under 40 kPa[/cell]
[cell]   [/cell][cell]Oxygen, CO2, toxic   [/cell][cell]Oxygen under 12 or over 140 kPa; CO2 over 4 kPa[/cell]
[cell]   [/cell][cell]Hydrogen, nitrogen   [/cell][cell]Hydrogen over 4%; nitrogen over 470 kPa[/cell]
[cell]Caution   [/cell][cell]CO2 high   [/cell][cell]CO2 over 1 kPa[/cell]
[cell]   [/cell][cell]Oxygen low or high   [/cell][cell]Under 16 or over 50 kPa[/cell]
[cell]   [/cell][cell]Nitrogen narcotic   [/cell][cell]Over 320 kPa[/cell]
[cell]   [/cell][cell]Water on the floor   [/cell][cell]Over 5 cm[/cell]
[cell]   [/cell][cell]Cold, hot   [/cell][cell]Under 5 C or over 38 C[/cell]
[cell]OK   [/cell][cell]Breathable   [/cell][cell][/cell]
[/table]

[b]Numbers.[/b] Pressure, oxygen, CO2, nitrogen, helium, hydrogen (all kPa), temperature, water on the floor (cm), and Sea at floor level (kPa): what the room must hold for a moon pool to stay put.

[b]Data port.[/b] Hang it on a data cable and a logic controller can read all of this. With no power it gives nan, never zero. In open water it reads the sea.

10 W. Priority 0, life support."""}
	o["dev_alarm"] = {"title": "Alarm", "cat": "Logic", "order": 101, "device": "alarm", "links": ["dev_wall_monitor", "em_co2", "em_flooding", "logic_rules"], "body": """Shouts when the air goes bad or the floor gets wet.

It watches its own room against the limits you set and tells the whole base through the HUD. Each kind of trouble has its own alarm, so several can be up at once.

[table=2]
[cell][b]Setting[/b]   [/cell][cell][b]Default[/b][/cell]
[cell]Low oxygen   [/cell][cell]17 kPa[/cell]
[cell]High oxygen   [/cell][cell]50 kPa[/cell]
[cell]High CO2   [/cell][cell]1.0 kPa[/cell]
[cell]Water on the floor   [/cell][cell]on[/cell]
[cell]Pressure change   [/cell][cell]10 kPa from the average of the last 40 seconds. 0 turns it off.[/cell]
[/table]

It also watches for hydrogen in the room and raises a caution at 2%, a danger at 3.4%.

[b]Raise from a controller.[/b] The control "trip" takes 0, 1 or 2. A logic rule can set it: "writeall alarm trip 2" is a danger. That is how you make an alarm for anything.

[b]Silence.[/b] Silence for a minute. Danger alarms come back when something worse happens. An alarm needs 3 seconds of good values to stop.

15 W. Put one in every room you sleep in."""}
	o["dev_door_actuator"] = {"title": "Door actuator", "cat": "Logic", "order": 102, "device": "door_actuator", "links": ["panel_door", "panel_hatch", "airlocks", "logic_examples"], "body": """Lets logic open and close the nearest door or hatch.

Within 4 m. Commands act once: a door moved by hand afterwards stays where it was put until the next command. 60 W.

[b]Interlock.[/b] On by default. It refuses to open against more than 6 kPa across the door, or when one side has water at door height and the other does not. The status says: "Interlock: 142 kPa across the door" or "Interlock: water behind the door". Switch it off if you know better.

[b]Status.[/b] "No door or hatch within 4 m". "The door is locked". "The door is gone". "No power".

Use it with a flood alarm: close the door when the floor is wet. See "Airlock safety" in [url=logic_examples]the examples[/url]."""}
	o["dev_logic_chip"] = {"title": "Logic controller", "cat": "Logic", "order": 103, "device": "logic_chip", "links": ["logic_rules", "logic_chip_language", "logic_examples", "program_words", "circuits"], "body": """Rules and small programs for everything on the data cable.

It holds a list of rules and one program. Both run all the time. See [url=logic_rules]logic rules[/url] for the table editor and [url=logic_chip_language]the chip language[/url] for programs.

[b]Controls.[/b] Run program. A dial (a number your programs can read). Restart program.

[b]Readouts.[/b] Machines in reach, rules, program line, output.

[b]Status.[/b] "Nothing to run". "Program finished". "no device 'vent' in reach". "A machine in a rule is out of reach". "No power".

20 W. Priority 0, life support: when power is short it is served first, so the rules that shed load keep running. A program that stops on an error starts again after three seconds.

Its work is limited: 120 units every tenth of a second."""}
	o["dev_console"] = {"title": "Station console", "cat": "Logic", "order": 104, "device": "console", "links": ["reading_networks", "power_budget", "dev_wall_monitor", "em_not_working"], "body": """Every room, circuit and tank on one screen.

It lists each room with its verdict, pressure, oxygen, CO2, temperature and water. Every circuit with supply, demand, battery and time until the batteries are empty. Every pipe and tank with pressure and fill. And every machine that says it has a problem, with the reason.

For programs: Highest CO2, Lowest oxygen, Water aboard, Power made, Power wanted, Batteries, and the worst room's level.

80 W. Start here when something is wrong and you do not know what. See [url=em_not_working]why is my machine not working[/url]."""}
	o["dev_airlock_panel"] = {"title": "Airlock controller", "cat": "Pressure", "order": 70, "device": "airlock_panel", "links": ["airlocks", "bends", "panel_door", "panel_hatch", "em_flooding"], "body": """Runs a small room as an airlock: closes doors, floods or drains, matches pressure, opens the other side.

Hang it inside a sealed room of up to four cells with at least two doors or hatches. "Inside" is the side with lower pressure (your base). "Outside" is the sea or a deeper room. It works out which door is which once. The control "Swap inside and outside" flips it.

[b]Using it.[/b] Open its window. Go in or Go out. It shows the step: Shutting doors, Flooding, Draining, Matching pressure, Ready.

[b]Going to a wet side[/b]: a valve lets in water until both sides push equally. The gas in the room is squeezed, not lost.
[b]Going to a dry side[/b]: a pump throws the water overboard, lets gas in from that side, and any excess goes back to where you came from. A one-atmosphere base to the sea and an ambient base to a deeper room are the same machine.

[b]Loaded blood.[/b] If you are inside and your blood holds too much gas, it lets the pressure off slowly: "Easing the pressure for your blood, 1:50. Stay on your bottle". A higher pressure in the cabin or base makes that shorter. If your bottle runs dry: "Nothing to breathe. Use the emergency release". Letting yourself in by hand before the time is up gives you the bends.

[b]It will not.[/b]
[ul]
Open onto water with your helmet off.
Open two doors at once, if the interlock is on.
[/ul]

[b]Settings.[/b] One door at a time. Shut and drain itself when empty: it waits 12 s on the inside and 45 s on the sea side, then tidies up.

[b]Emergency release.[/b] Frees every lock and works with no power. The doors stay where they are.

[b]Status.[/b] "Needs a sealed room". "Room is too big, 4 cells at most". "Needs two doors or hatches, one to each side". "This room is always open on one side". "A wall is gone". "Not getting anywhere. Look for a leak". "Low power".

40 W, plus a 1200 W pump while it works."""}
	return o
