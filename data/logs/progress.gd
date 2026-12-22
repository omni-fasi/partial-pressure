extends RefCounted
## Fragments read off damaged data tapes at the research bench once their plans are all known. Same format as logs.gd;
## `site` is "tapes", so the journal files them under Data tapes.
static func data() -> Dictionary:
	return {
		"tape_payroll": {"title": "Payroll run, March 1974", "author": "Haldane Mining Company", "date": "Mar 1974", "site": "tapes",
			"text": "Haldane, seabed works. Shift divers 22, plant hands 14, power house 6, tram 3, galley 4. Depth bonus paid on all saturation hours. Deduction: two days, one diver, for sleeping in the tram tube."},
		"tape_survey": {"title": "Survey grid 7, returns", "author": "Haldane survey office", "date": "Aug 1972", "site": "tapes",
			"text": "Strong echoes along the wall at 400 to 700 m: a crack system, open, with current through it. Too narrow for the boat. A diver could go through. Cache left at the second chamber with spare gas and a suit."},
		"tape_powerhouse": {"title": "Power house, shift log", "author": "Night shift, Haldane power house", "date": "Feb 1976", "site": "tapes",
			"text": "Vent pressure up again on the north well. Bled it off twice. Turbine two vibrating. Asked the office for a shutdown. Office says production first. Logged at 03:10."},
		"tape_tram": {"title": "Tram tube, maintenance card", "author": "Haldane tram crew", "date": "Nov 1975", "site": "tapes",
			"text": "Car 2 off the rail at the dormitory end. Seal on door B weeping. Lights out between the mess and the workshop. Walk it with a lamp until the new cable comes."},
		"tape_relay": {"title": "Relay test, KESTREL", "author": "R. Okafor", "date": "Jan", "site": "tapes",
			"text": "Recorded over an old Haldane reel. Test, test. Northline wants a tape of the hall readings every week. Hall at 91 bar, oxygen 42 kPa, CO2 under half. The amine bed is fine. The old town is good for spares if you know where to look."},
		"tape_blowout": {"title": "Incident report, draft", "author": "Haldane site manager", "date": "Apr 1976", "site": "tapes",
			"text": "At 04:40 the north well blew through the power house floor. Gas reached the dormitories by the tram tube before the doors were shut. Eleven men taken up in the bell. The works are closed. The power house is to be left as it is."},
	}
